class_name World
extends Node3D
## The world is a 1 m logic grid that is never drawn as cubes.
## Terrain: a density field, meshed as a smooth surface you walk on with real slopes.
## Built pieces and tree trunks: grid cells with their own meshes and materials.

const SX := 256
const SY := 32
const SZ := 256
const LAYER := SX * SZ
const CHUNK := 16
const SOLID_D := 128 # density at or above this is ground
const DENS_K := 50.0 # density change per metre of height
const PATHS := 50 # walkers path-find this close to the tower; farther out they just head for it
const EDGE_H := 8.0 # terrain flattens to this at the border, meeting the far plane

## Order matters: ground up to BEDROCK, then TRUNK, then walls up to RUIN, then things with models.
enum {
	AIR, GRASS, DIRT, STONE, JUNK, TAR, RELIC, BEDROCK, TRUNK,
	PLANK, BRICK, PLATE, FIREWALL, RUIN,
	GATE, LADDER, PAD, SPIKES, MINE, GLUE, BANANA, LAVA, SHOCK, BOMB,
	GEN, BATTERY, SOLAR, BIKE, REACTOR, GPU,
	SENTRY, TENNIS, GLOBE, CRT, FLAMER, SPRINKLER, LASER, MICROWAVE, DISCO,
	LIGHT, JUKEBOX, VENDING, PRESS, DECOY, JAMMER, RADIO, POTATO, LOBBER, HORN, FILL,
}
const FOR_SLOP := 1
const FOR_PLAYERS := 2

## Per-block tables, filled from Builds.
static var hp_of := PackedInt32Array()
static var solid_of := PackedByteArray()
static var breach_of := PackedInt32Array() # extra path cost to chew through or step in

var vox := PackedByteArray()
var den := PackedByteArray() # terrain density, sampled at cell centres
var next_cell := PackedInt32Array() # flow field: cell index -> next cell toward the Box, or -1
var ruins: Array[Vector3i] = [] # host only: ruin centres, for loot
var ruin_tier: Array[int] = [] # 0 near, 2 far: better loot
var hit_wall := false
var hit_floor := false
var hit_ceil := false
var flow_ms := 0.0
var mesh_ms := 0.0

var _chunks := {} # chunk -> [MeshInstance3D, MultiMeshInstance3D]
var _dirty := {}
var _jobs := {} # chunk -> [task id, output array]
var _trees := {} # trunk cell index -> tree node
var _mats: Array[Material] = []
var _flow_task := -1
var _flow_dirty := false
var _flow_goals := {} # cell index -> starting cost
var _flow_out := PackedInt32Array()
var _flow_time := 0.0


static func _tables() -> void:
	hp_of = PackedInt32Array([0, 40, 40, 75, 75, 75, 75, 0, 50])
	breach_of = PackedInt32Array([0, 80, 80, 100, 100, 100, 100, 130, 80])
	solid_of = PackedByteArray([0, 3, 3, 3, 3, 3, 3, 3, 3])
	for b in range(PLANK, FILL + 1):
		var d := Builds.of(b) # only RUIN has no entry
		hp_of.append(d.get("hp", 60))
		breach_of.append(d.get("path", 45))
		solid_of.append(d.get("solid", 3))


func _init() -> void:
	if hp_of.is_empty():
		_tables()
	vox.resize(LAYER * SY)
	den.resize(LAYER * SY)
	next_cell.resize(LAYER * SY)
	next_cell.fill(-1)
	_mats = [Looks.terrain(), Looks.plywood(), Looks.brick(), Looks.plating(), Looks.firewall(), Looks.concrete()]


func _exit_tree() -> void:
	if _flow_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_flow_task)
	for j: Array in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(j[0])


static func idx(x: int, y: int, z: int) -> int:
	return x + z * SX + y * LAYER


static func cell_of(i: int) -> Vector3i:
	@warning_ignore("integer_division")
	return Vector3i(i % SX, i / LAYER, (i % LAYER) / SX)


static func inside(c: Vector3i) -> bool:
	return c.x >= 0 and c.z >= 0 and c.y >= 0 and c.x < SX and c.z < SZ and c.y < SY


func block(c: Vector3i) -> int:
	return vox[idx(c.x, c.y, c.z)] if inside(c) else AIR


## Built pieces only: terrain and trunks have their own collision. The map edge is a wall.
func built(x: int, y: int, z: int, who: int) -> bool:
	if x < 0 or z < 0 or x >= SX or z >= SZ or y < 0:
		return true
	if y >= SY:
		return false
	var b := vox[x + z * SX + y * LAYER]
	return b > TRUNK and solid_of[b] & who


func top_y(x: int, z: int) -> int:
	for y in range(SY - 1, -1, -1):
		if vox[idx(x, y, z)] != AIR:
			return y + 1
	return 1


## Terrain density at any point (trilinear). At or above SOLID_D is underground.
func density(p: Vector3) -> float:
	var qx := clampf(p.x - .5, 0, SX - 1.001)
	var qy := clampf(p.y - .5, 0, SY - 1.001)
	var qz := clampf(p.z - .5, 0, SZ - 1.001)
	var x := int(qx)
	var y := int(qy)
	var z := int(qz)
	var fx := qx - x
	var fz := qz - z
	var i := x + z * SX + y * LAYER
	var a := lerpf(lerpf(den[i], den[i + 1], fx), lerpf(den[i + SX], den[i + SX + 1], fx), fz)
	i += LAYER
	var b := lerpf(lerpf(den[i], den[i + 1], fx), lerpf(den[i + SX], den[i + SX + 1], fx), fz)
	return lerpf(a, b, qy - y)


## Points out of the ground.
func terrain_normal(p: Vector3) -> Vector3:
	const E := .3
	return Vector3(
		density(p - Vector3(E, 0, 0)) - density(p + Vector3(E, 0, 0)),
		density(p - Vector3(0, E, 0)) - density(p + Vector3(0, E, 0)),
		density(p - Vector3(0, 0, E)) - density(p + Vector3(0, 0, E))).normalized()


## Height of the ground surface at or just above p.
func _lift(p: Vector3) -> float:
	for i in 8:
		var d := density(p)
		if d < SOLID_D + .5:
			break
		var low := p.y
		p.y += maxf((d - SOLID_D) / DENS_K, .01)
		if density(p) < SOLID_D - 4: # stepped clean over a sharp edge, as dug ground has: close in on it
			var high := p.y
			for k in 6:
				p.y = (low + high) * .5
				if density(p) > SOLID_D:
					low = p.y
				else:
					high = p.y
			return high
	return p.y


func ground(x: float, z: float) -> float:
	return _lift(Vector3(x, top_y(int(x), int(z)) - .7, z))


# --- Generation ------------------------------------------------------------

func generate(world_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var hills := FastNoiseLite.new()
	hills.seed = world_seed
	hills.frequency = .017
	hills.fractal_octaves = 3
	var ridges := FastNoiseLite.new() # valleys and ridges too big for the old map
	ridges.seed = world_seed + 1
	ridges.frequency = .006
	ridges.fractal_octaves = 2
	vox.fill(AIR)
	for z in SZ:
		for x in SX:
			var r := Vector2(x + .5 - SX * .5, z + .5 - SZ * .5).length()
			var h := 9.0 + hills.get_noise_2d(x, z) * 11.0 * smoothstep(9.0, 26.0, r) + ridges.get_noise_2d(x, z) * 17.0 * smoothstep(32.0, 75.0, r)
			var border := minf(minf(x, SX - 1 - x), minf(z, SZ - 1 - z))
			_column(x, z, lerpf(EDGE_H, clampf(h, 3.5, 23.0), smoothstep(0.0, 12.0, border)))
	# Ruins in three rings. Farther ones are bigger and hold better loot.
	for ring: Array in [[5, 31, 0], [8, 64, 1], [11, 100, 2]]:
		for i: int in ring[0]:
			var a: float = TAU * i / ring[0] + rng.randf() * .5
			var far: float = ring[1] + rng.randf_range(-6, 6) * ring[2]
			_ruin(int(SX * .5 + cos(a) * far), int(SZ * .5 + sin(a) * far), ring[2], rng)
	for i in 270: # buried treasure: circuit boards, tar and relics
		var x := rng.randi_range(8, SX - 9)
		var z := rng.randi_range(8, SZ - 9)
		if i < 40: # enough within reach of home
			x = clampi(int(SX * .5) + rng.randi_range(-42, 42), 8, SX - 9)
			z = clampi(int(SZ * .5) + rng.randi_range(-42, 42), 8, SZ - 9)
		var kind: int = [JUNK, JUNK, JUNK, TAR, TAR, RELIC][i % 6]
		var r := 1.2 if kind == RELIC else rng.randf_range(1.6, 2.6)
		var c := Vector3(x, top_y(x, z) - rng.randf_range(1.0, 6.0), z)
		_vein(c, r, kind)
	for i in 480:
		var x := rng.randi_range(4, SX - 5)
		var z := rng.randi_range(4, SZ - 5)
		var y := top_y(x, z)
		if y < SY - 6 and Vector2(x - SX * .5, z - SZ * .5).length() > 15 and vox[idx(x, y - 1, z)] == GRASS:
			for dy in 4:
				vox[idx(x, y + dy, z)] = TRUNK
	rebuild_all()


func _vein(c: Vector3, r: float, kind: int) -> void:
	var n := ceili(r)
	for y in range(-n, n + 1):
		for z in range(-n, n + 1):
			for x in range(-n, n + 1):
				var q := Vector3i(c) + Vector3i(x, y, z)
				if Vector3(x, y * 1.4, z).length() <= r and inside(q) and block(q) in [GRASS, DIRT, STONE]:
					vox[idx(q.x, q.y, q.z)] = kind


func _column(x: int, z: int, h: float) -> void:
	for y in SY:
		var i := idx(x, y, z)
		var above := h - (y + .5)
		den[i] = 255 if y == 0 else clampi(int(SOLID_D + above * DENS_K), 0, 255)
		if den[i] >= SOLID_D:
			vox[i] = BEDROCK if y == 0 else (GRASS if above < 1.0 else (DIRT if above < 3.0 else STONE))
		else:
			vox[i] = AIR


func _ruin(cx: int, cz: int, tier: int, rng: RandomNumberGenerator) -> void:
	var base := top_y(cx, cz)
	var hx := 4 + tier * 2 + rng.randi_range(0, tier)
	var hz := 3 + tier * 2
	ruins.append(Vector3i(cx, base, cz))
	ruin_tier.append(tier)
	for dx in range(-hx - 3, hx + 4):
		for dz in range(-hz - 3, hz + 4):
			var x := cx + dx
			var z := cz + dz
			var out := maxf(absi(dx) - hx - 1, absi(dz) - hz - 1) # blend the pad into the hillside
			var here := ground(x + .5, z + .5)
			_column(x, z, lerpf(base, here, clampf(out / 3.0, 0, 1)))
			if out <= 0:
				vox[idx(x, base - 1, z)] = STONE
			var wall := (absi(dx) == hx and absi(dz) <= hz) or (absi(dz) == hz and absi(dx) <= hx)
			if tier > 0 and dx == 1 and absi(dz) > 1 and absi(dz) <= hz: # big ones have rooms
				wall = true
			if wall and not (absi(dz) == hz and absi(dx + 2) < 2):
				for y in rng.randi_range(1, 4 + tier):
					if base + y < SY - 1:
						vox[idx(x, base + y, z)] = RUIN


func pack() -> PackedByteArray:
	return (vox + den).compress(FileAccess.COMPRESSION_ZSTD)


func unpack(data: PackedByteArray) -> void:
	var all := data.decompress(LAYER * SY * 2, FileAccess.COMPRESSION_ZSTD)
	vox = all.slice(0, LAYER * SY)
	den = all.slice(LAYER * SY)
	rebuild_all()


# --- Editing ---------------------------------------------------------------

func set_block(i: int, b: int) -> void:
	var old := vox[i]
	vox[i] = b
	if b == AIR and den[i] >= SOLID_D:
		den[i] = 50
	elif b > TRUNK:
		den[i] = mini(den[i], SOLID_D - 8) # built cells never hold ground
	if old == TRUNK and b != TRUNK:
		_fell(i)
	var c := cell_of(i)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var x := c.x + dx
			var z := c.z + dz
			if x >= 0 and z >= 0 and x < SX and z < SZ:
				@warning_ignore("integer_division")
				_dirty[Vector2i(x / CHUNK, z / CHUNK)] = true
	_flow_dirty = true


## Brush digging. Positive amounts remove ground, negative amounts pile it up.
## Runs identically on every peer. Returns how many cells of each kind were cleared.
func carve(p: Vector3, r: float, amount: float) -> Dictionary:
	var got := {}
	var lo := Vector3i((p - Vector3.ONE * r).floor())
	var hi := Vector3i((p + Vector3.ONE * r).floor())
	for y in range(maxi(1, lo.y), mini(SY - 2, hi.y) + 1):
		for z in range(maxi(1, lo.z), mini(SZ - 2, hi.z) + 1):
			for x in range(maxi(1, lo.x), mini(SX - 2, hi.x) + 1):
				var q := (Vector3(x + .5, y + .5, z + .5) - p).length_squared() / (r * r)
				if q >= 1:
					continue
				var i := idx(x, y, z)
				var b := vox[i]
				var change := amount * (1.0 - q * .7)
				if b == STONE or b == RELIC:
					change *= .7
				if amount < 0 and b > BEDROCK:
					continue
				den[i] = clampi(int(den[i] - change), 0, 255)
				if den[i] < SOLID_D and b != AIR and b < BEDROCK:
					vox[i] = AIR
					got[b] = got.get(b, 0) + 1
					if vox[i + LAYER] == TRUNK:
						vox[i + LAYER] = AIR
						_fell(i + LAYER)
				elif den[i] >= SOLID_D and b == AIR:
					vox[i] = DIRT
	@warning_ignore("integer_division")
	for cz in range(maxi(0, lo.z - 1) / CHUNK, mini(SZ - 1, hi.z + 1) / CHUNK + 1):
		@warning_ignore("integer_division")
		for cx in range(maxi(0, lo.x - 1) / CHUNK, mini(SX - 1, hi.x + 1) / CHUNK + 1):
			_dirty[Vector2i(cx, cz)] = true
	_flow_dirty = true
	return got


## Cutting any part of a trunk brings the whole tree down.
func _fell(i: int) -> void:
	for d: int in [LAYER, -LAYER]:
		var j := i + d
		while j >= 0 and j < vox.size() and vox[j] == TRUNK:
			vox[j] = AIR
			j += d
	var root := i
	while root >= 0:
		if _trees.has(root):
			var t: Node3D = _trees[root]
			_trees.erase(root)
			var tw := t.create_tween()
			tw.tween_property(t, "rotation:x", PI * .48, .9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.tween_interval(.5)
			tw.tween_property(t, "scale", Vector3.ONE * .01, .3)
			tw.tween_callback(t.queue_free)
			return
		root -= LAYER


func rebuild_all() -> void:
	var order: Array[Vector2i] = []
	@warning_ignore("integer_division")
	for cz in SZ / CHUNK:
		@warning_ignore("integer_division")
		for cx in SX / CHUNK:
			order.append(Vector2i(cx, cz))
	@warning_ignore("integer_division")
	var mid := Vector2i(SX, SZ) / CHUNK / 2
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(mid) < b.distance_squared_to(mid))
	for k in order: # what you can see first
		_dirty[k] = true
	_flow_dirty = true
	for i in range(LAYER, vox.size()):
		if vox[i] == TRUNK and vox[i - LAYER] != TRUNK:
			var c := cell_of(i)
			var t := MeshInstance3D.new()
			t.mesh = Looks.tree(i % 4)
			t.position = Vector3(c.x + .5, ground_at_foot(c), c.z + .5)
			t.rotation.y = i * 2.4
			t.visibility_range_end = 150
			t.scale = Vector3.ONE * (.85 + .35 * float(i * 7919 % 101) / 100.0)
			add_child(t)
			_trees[i] = t


func ground_at_foot(c: Vector3i) -> float:
	return _lift(Vector3(c.x + .5, c.y - .6, c.z + .5)) - .1


func _process(dt: float) -> void:
	var applied := 0
	for k: Vector2i in _jobs.keys():
		var j: Array = _jobs[k]
		if applied < 4 and WorkerThreadPool.is_task_completed(j[0]):
			WorkerThreadPool.wait_for_task_completion(j[0])
			_jobs.erase(k)
			_apply_chunk(k, j[1])
			applied += 1
	for k: Vector2i in _dirty.keys():
		if not _jobs.has(k):
			_dirty.erase(k)
			var out := []
			_jobs[k] = [WorkerThreadPool.add_task(Mesher.run.bind(k, vox, den, out), true), out]
	_flow_time += dt
	if _flow_task >= 0 and WorkerThreadPool.is_task_completed(_flow_task):
		WorkerThreadPool.wait_for_task_completion(_flow_task)
		_flow_task = -1
		next_cell = _flow_out
	if _flow_task < 0 and _flow_dirty and not _flow_goals.is_empty() and _flow_time > .4:
		_flow_dirty = false
		_flow_time = 0.0
		_flow_task = WorkerThreadPool.add_task(_flow_job.bind(vox.duplicate(), _flow_goals.duplicate(), breach_of.duplicate(), solid_of.duplicate()))


func _apply_chunk(k: Vector2i, out: Array) -> void:
	if not _chunks.has(k):
		var mi := MeshInstance3D.new()
		var gi := MultiMeshInstance3D.new()
		gi.visibility_range_end = 75
		gi.visibility_range_end_margin = 10
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		add_child(gi)
		_chunks[k] = [mi, gi]
	var mesh := ArrayMesh.new()
	for s in _mats.size():
		var arr: Array = out[s]
		if not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[s])
	_chunks[k][0].mesh = mesh
	var tufts: PackedVector3Array = out[6]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Looks.grass()
	mm.instance_count = tufts.size()
	for i in tufts.size():
		var p := tufts[i]
		var r := fposmod(p.x * 12.9 + p.z * 78.2, 1.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r * TAU).scaled(Vector3.ONE * (.6 + r * .6)), p))
	_chunks[k][1].multimesh = mm
	mesh_ms = out[7]


## Several targets at once: walkers pick whichever is cheapest to reach.
func set_goals(goals: Dictionary) -> void:
	if goals != _flow_goals:
		_flow_goals = goals
		_flow_dirty = true


func _flow_job(v: PackedByteArray, goals: Dictionary, breach: PackedInt32Array, sol: PackedByteArray) -> void:
	var t := Time.get_ticks_usec()
	_flow_out = _flow(v, goals, breach, sol)
	flow_ms = (Time.get_ticks_usec() - t) / 1000.0


## Dijkstra outward from the Box over every standable cell, using cost buckets.
## Solid blocks can be entered for a price, so sealed forts still have a route: through the wall.
@warning_ignore("integer_division")
static func _flow(v: PackedByteArray, goals: Dictionary, breach: PackedInt32Array, sol: PackedByteArray) -> PackedInt32Array:
	# breach and sol are thread-local copies: sharing arrays with the main thread slows both down.
	var nxt := PackedInt32Array()
	nxt.resize(v.size())
	nxt.fill(-1)
	var dist := PackedInt32Array()
	dist.resize(v.size())
	var done := PackedByteArray()
	done.resize(v.size())
	var buckets: Array = []
	for i in 512:
		buckets.append([])
	var pending := 0
	for goal: int in goals: # starting costs must stay under 512
		buckets[goals[goal]].append(goal)
		dist[goal] = maxi(1, goals[goal])
		pending += 1
	var cost := 0
	while pending > 0:
		var bk: Array = buckets[cost & 511]
		while not bk.is_empty():
			var c: int = bk.pop_back()
			pending -= 1
			if done[c]:
				continue
			done[c] = 1
			var x := c % SX
			@warning_ignore("integer_division")
			var y := c / LAYER
			@warning_ignore("integer_division")
			var z := (c % LAYER) / SX
			for side in 4:
				var off := 0
				match side:
					0:
						if x <= SX / 2 - PATHS: continue
						off = -1
					1:
						if x >= SX / 2 + PATHS: continue
						off = 1
					2:
						if z <= SZ / 2 - PATHS: continue
						off = -SX
					3:
						if z >= SZ / 2 + PATHS: continue
						off = SX
				for dy in range(-1, 4):
					var py := y + dy
					if py < 1 or py >= SY - 5:
						continue
					var p := c + off + dy * LAYER
					if done[p] or not sol[v[p - LAYER]] & 1:
						continue
					var feet := v[p]
					var step := 10 + breach[feet] + breach[v[p + LAYER]]
					if sol[feet] & 1 and sol[v[p + 4 * LAYER]] & 1:
						continue # too deep underground to bother
					if dy == -1:
						step += 4 + breach[v[p + 2 * LAYER]]
					elif dy > 0:
						var blocked := false
						for k in range(2, dy + 2):
							if sol[v[c + k * LAYER]] & 1:
								blocked = true
								break
						if blocked:
							continue
					var nd := cost + step
					if dist[p] == 0 or nd < dist[p]:
						dist[p] = nd
						nxt[p] = c
						buckets[nd & 511].append(p)
						pending += 1
		cost += 1
	return nxt


# --- Collision -------------------------------------------------------------

func box_hits(p: Vector3, hw: float, h: float, who := FOR_SLOP) -> bool:
	for y in range(floori(p.y), floori(p.y + h) + 1):
		for z in range(floori(p.z - hw), floori(p.z + hw) + 1):
			for x in range(floori(p.x - hw), floori(p.x + hw) + 1):
				if built(x, y, z, who):
					return true
	return false


## Moves a box (origin at the feet). Results land in the hit_* flags.
func move_box(p: Vector3, hw: float, h: float, motion: Vector3, who := FOR_SLOP) -> Vector3:
	const EPS := .001
	const STEP := .6 # ledges this low are walked over
	hit_wall = false
	hit_floor = false
	hit_ceil = false
	motion = motion.clamp(Vector3.ONE * -.9, Vector3.ONE * .9)
	if box_hits(p, hw, h, who) or density(p) > SOLID_D + 25: # something was placed on us: float out
		p.y += .15
		return p
	var start := p
	# Built pieces, one axis at a time.
	for a: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		if motion[a] == 0:
			continue
		var from := p[a]
		p[a] += motion[a]
		if box_hits(p, hw, h, who):
			var up := p + Vector3.UP * STEP
			if motion.y <= 0 and motion.y > -.15 and not box_hits(up, hw, h, who):
				p.y = floorf(up.y) + EPS
				continue
			hit_wall = true
			p[a] = floorf(p[a] + hw) - hw - EPS if motion[a] > 0 else floorf(p[a] - hw) + 1 + hw + EPS
			if absf(p[a] - from) > 1.0:
				p[a] = from
	# Tree trunks are round posts.
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector3i(floori(p.x) + dx, floori(p.y + .6), floori(p.z) + dz)
			if block(c) == TRUNK:
				var d := Vector2(p.x - c.x - .5, p.z - c.z - .5)
				var gap := hw + .22
				if d.length_squared() < gap * gap and d != Vector2.ZERO:
					d = d.normalized() * gap
					p.x = c.x + .5 + d.x
					p.z = c.z + .5 + d.y
	# Terrain slopes: walk up gentle ones, slide along steep ones.
	var run := Vector2(p.x - start.x, p.z - start.z).length()
	if run > 0 and _too_steep(p, start, run, hw, h):
		hit_wall = true
		var n := terrain_normal(p + Vector3.UP * .4)
		n.y = 0
		n = n.normalized()
		var m := Vector3(p.x - start.x, 0, p.z - start.z)
		m -= n * minf(0, m.dot(n))
		var q := Vector3(start.x + m.x, p.y, start.z + m.z)
		if _too_steep(q, start, m.length(), hw, h) or box_hits(q, hw, h, who):
			q = Vector3(start.x, p.y, start.z)
		p = q
	p.y = _lift(p)
	# Vertical.
	p.y += motion.y
	if box_hits(p, hw, h, who):
		if motion.y > 0:
			hit_ceil = true
			p.y = floorf(p.y + h) - h - EPS
		else:
			hit_floor = true
			p.y = floorf(p.y) + 1 + EPS
	if motion.y > 0:
		if density(p + Vector3.UP * h) > SOLID_D:
			hit_ceil = true
			p.y -= motion.y
	elif density(p) >= SOLID_D:
		hit_floor = true
		p.y = _lift(p)
	elif not hit_floor and motion.y > -.15: # stay glued to the ground when walking downhill
		var probe := p + Vector3.DOWN * (run + .03)
		if density(probe) >= SOLID_D:
			hit_floor = true
			p.y = _lift(probe)
	return p


func _too_steep(p: Vector3, start: Vector3, run: float, hw: float, h: float) -> bool:
	var dir := Vector3(p.x - start.x, 0, p.z - start.z).normalized()
	return _lift(p) - p.y > run * 1.5 + .04 or density(p + dir * hw + Vector3.UP * .95) > SOLID_D \
		or density(p + dir * hw * .5 + Vector3.UP * (h - .1)) > SOLID_D + 12


## Returns {} on a miss, else {cell, prev, dist}. prev is the empty cell in front of the hit.
## all: also hit traps, ladders and gates, for building and digging. Shots pass through those.
func raycast(from: Vector3, dir: Vector3, reach: float, all := false) -> Dictionary:
	var best := _ray_built(from, dir, reach, all)
	if best:
		reach = best.dist
	var t := 0.0
	while t < reach:
		var p := from + dir * t
		if density(p) >= SOLID_D and p.y > 0:
			var n := terrain_normal(p)
			var c := Vector3i((p - n * .5).floor())
			if block(c) == AIR or block(c) > BEDROCK:
				c = Vector3i((p + Vector3.DOWN * .5).floor())
			var prev := Vector3i((p + n * .5).floor())
			while block(prev) != AIR and prev.y < SY - 1:
				prev.y += 1
			return {cell = c, prev = prev, dist = t, normal = n, ground = true}
		t += .2
	return best


func _ray_built(from: Vector3, dir: Vector3, reach: float, all: bool) -> Dictionary:
	var c := Vector3i(from.floor())
	var step := Vector3i(dir.sign())
	var delta := Vector3.INF
	var side := Vector3.INF
	for a in 3:
		if dir[a] != 0:
			delta[a] = absf(1.0 / dir[a])
			side[a] = (c[a] + (1 if step[a] > 0 else 0) - from[a]) / dir[a]
	var prev := c
	var t := 0.0
	while t <= reach:
		var b := block(c)
		var stops := b > TRUNK and solid_of[b] & FOR_PLAYERS != 0
		if all and b > TRUNK and not stops: # floor traps only fill the bottom of their cell
			var low := minf(from.y + dir.y * t, from.y + dir.y * side[side.min_axis_index()])
			stops = b == GATE or b == LADDER or low < c.y + .3
		if stops or (b == TRUNK and _ray_near_trunk(from, dir, c)):
			return {cell = c, prev = prev, dist = t, normal = Vector3(prev - c) if prev != c else -dir, ground = false}
		prev = c
		var a := side.min_axis_index()
		t = side[a]
		side[a] += delta[a]
		c[a] += step[a]
	return {}


func _ray_near_trunk(from: Vector3, dir: Vector3, c: Vector3i) -> bool:
	var d := Vector2(dir.x, dir.z)
	return d.length() < .01 or absf(d.normalized().cross(Vector2(c.x + .5 - from.x, c.z + .5 - from.z))) < .3
