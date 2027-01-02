class_name World
extends Node3D
## The world is a 1 m logic grid that is never drawn as cubes.
## Terrain: a density field, meshed as a smooth surface you walk on with real slopes.
## Built pieces and tree trunks: grid cells with their own meshes and materials.

const SX := 512
const SY := 64
const SZ := 512
const LAYER := SX * SZ
const CHUNK := 16
const SOLID_D := 128 # density at or above this is ground
const DENS_K := 50.0 # density change per metre of height
const PATHS := 54 # walkers path-find this close to the base; farther out they just head for it
const WINDOW := PATHS * 2 + 6 # the flow field only covers this many cells each way, around the base
const EDGE_H := 16.0 # terrain flattens to this at the border, meeting the far plane

## Order matters: ground up to BEDROCK, then TRUNK, then walls up to RUIN, then things with models.
enum {
	AIR, GRASS, DIRT, STONE, ASPHALT, SAND, JUNK, TAR, RELIC, BEDROCK, TRUNK,
	PLANK, BRICK, PLATE, FIREWALL, CONCRETE, RUIN,
	GATE, DOOR, LADDER, ROPE, PAD, SPIKES, MINE, GLUE, GARDEN, BANANA, LAVA, SHOCK, BOMB,
	GEN, BATTERY, SOLAR, BIKE, REACTOR, GPU, WINDMILL, STEAM, POLE, CACHE,
	SENTRY, TENNIS, GLOBE, CRT, FLAMER, SPRINKLER, LASER, MICROWAVE, DISCO, MGUN, BOLTER, PLASMA, TESLA,
	LIGHT, JUKEBOX, VENDING, PRESS, DECOY, JAMMER, RADIO, POTATO, LOBBER, HORN,
	ROUTER, WAF, FRIDGE, DISH, ZAPPER, DOME, COINS, COPIER, ESPRESSO, FILL,
	SITE, SLAB, # placed but not built yet; sandbox platforms
	PORT0, PORT1, PORT2, PORT3, PORT4, RAMP0, RAMP1, RAMP2, RAMP3, RAMP4, STAIR0, STAIR1, STAIR2, STAIR3, STAIR4, # one per tier
	DECK0, DECK1, DECK2, DECK3, DECK4, FLOOR0, FLOOR1, FLOOR2, FLOOR3, FLOOR4, HALF0, HALF1, HALF2, HALF3, HALF4,
	PILLAR0, PILLAR1, PILLAR2, BEAM0, BEAM1, ROOF,
	BOLLARD, HEDGEHOG, JERSEY, SANDBAG,
	# The old world. Chunk meshes draw these, and they were built well enough never to fall.
	OFFICE, OFFICE_DARK, OFFICE_TAN, OLD_BRICK, SIDING, SIDING_BLUE, SIDING_GREEN, SIDING_RED, SHEET, ASHLAR, PLASTER, GLASS,
	SILL, SILL_BRICK, SILL_WOOD, TILE, BOARDS, GRATE, STEP0, STEP1, STEP2, STEP3, TILT0, TILT1, TILT2, TILT3,
	COLUMN, FENCE, RAIL, MASS, PROP, SHELL, LAST,
}
const OLD := OFFICE
const FOR_SLOP := 1
const FOR_PLAYERS := 2

## Per-block tables, filled from Builds.
static var hp_of := PackedInt32Array()
static var solid_of := PackedByteArray()
static var shape_of := PackedByteArray() # which Fort shape, 0 for whole cells
static var tier_of := PackedByteArray() # 1 scrappy, 2 brick, 3 car door and steel, 4 firewall, 5 concrete
static var turn_of := PackedByteArray() # old stairs and roofs: which way they climb
static var breach_of := PackedInt32Array() # extra path cost to chew through or step in

var vox := PackedByteArray()
var den := PackedByteArray() # terrain density, sampled at cell centres
var _next := PackedInt32Array() # flow field inside the window: cell -> next cell toward the Box, or -1
var places: Array[Dictionary] = [] # {name, at, r, tier, spots}. Only the host has the spots
var decor := Decor.new()
var made := PackedInt32Array() # cells of machines that were there before anyone arrived
var _peak := PackedByteArray() # nothing in a column is higher than this
var ruins: Array[Vector3i] = [] # host only: the crumbled walls near home
var face := {} # cell -> which way a piece was turned, 0 to 3
var welds := {} # cell -> true
var touched := {} # cells whose look may have changed, for Fort
var shaken := {} # cell whose support may have changed -> true if something was added, for Fort
var version := 0
var hit_wall := false
var hit_floor := false
var hit_ceil := false
@warning_ignore("integer_division")
var around := Vector2i((SX - WINDOW) / 2, (SZ - WINDOW) / 2) # the corner of the flow field
var flow_ms := 0.0
var mesh_ms := 0.0

var _hit := AABB() # what box_hits ran into
var _boxes := {} # cell -> its solid boxes
var _chunks := {} # chunk -> [MeshInstance3D, MultiMeshInstance3D]
var _shapes := PackedByteArray() # a copy for the meshing threads
var _dirty := {}
var _jobs := {} # chunk -> [task id, output array]
var _trees := {} # trunk cell index -> [MultiMesh, instance, variant]
var _mats: Array[Material] = []
var _flow_task := -1
var _flow_dirty := false
var _flow_goals := {} # cell index -> starting cost
var _flow_out := [] # [field, sly field], from the worker
var _next_sly := PackedInt32Array() # the same, but keeping out of sight of turrets
var _at := Vector2i.ZERO # the corner _next was made for
var _flow_at := Vector2i.ZERO
var risky := PackedByteArray() # per column of the window: what being seen there costs. Empty when nobody cares
var _flow_time := 0.0


static func _tables() -> void:
	hp_of = PackedInt32Array([0, 40, 40, 75, 75, 40, 75, 75, 75, 0, 50])
	breach_of = PackedInt32Array([0, 80, 80, 100, 100, 80, 100, 100, 100, 130, 80])
	solid_of = PackedByteArray([0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3])
	for b in range(PLANK, LAST):
		var d := Builds.of(b) # only RUIN has no entry
		hp_of.append(d.get("hp", 60))
		breach_of.append(d.get("path", 45))
		solid_of.append(d.get("solid", 3))
	solid_of[SITE] = 0
	breach_of[SITE] = 0
	hp_of[SITE] = 25
	shape_of.resize(LAST)
	tier_of.resize(LAST)
	for run: Array in [[PLANK, Fort.WALL, 5], [PORT0, Fort.PORT, 5], [RAMP0, Fort.RAMP, 5], [STAIR0, Fort.STAIR, 5], [DECK0, Fort.DECK, 5], [FLOOR0, Fort.FLOOR, 5], [HALF0, Fort.HALF, 5]]:
		for t: int in run[2]:
			shape_of[run[0] + t] = run[1]
			tier_of[run[0] + t] = t + 1
	for one: Array in [[PILLAR0, Fort.PILLAR, 1], [PILLAR1, Fort.PILLAR, 3], [PILLAR2, Fort.PILLAR, 5], [ROOF, Fort.ROOF, 1], [BEAM0, Fort.BEAM, 1], [BEAM1, Fort.BEAM, 3], [BOLLARD, Fort.POST, 0], [HEDGEHOG, Fort.HOG, 0], [JERSEY, Fort.JERSEY, 0], [SANDBAG, Fort.BAGS, 0]]:
		shape_of[one[0]] = one[1]
		tier_of[one[0]] = one[2]
	turn_of.resize(LAST)
	for old: Array in [ # first, last, shape, health, how much slop avoids it
		[OFFICE, OFFICE_TAN, Fort.WALL, 420, 90], [OLD_BRICK, OLD_BRICK, Fort.WALL, 260, 90], [SIDING, SIDING_RED, Fort.WALL, 110, 45], [SHEET, SHEET, Fort.WALL, 220, 70],
		[ASHLAR, ASHLAR, Fort.WALL, 900, 150], [PLASTER, PLASTER, Fort.WALL, 70, 30], [GLASS, GLASS, Fort.WALL, 12, 10], [SILL, SILL_WOOD, Fort.HALF, 140, 50],
		[TILE, TILE, Fort.FLOOR, 320, 0], [BOARDS, BOARDS, Fort.FLOOR, 90, 0], [GRATE, GRATE, Fort.FLOOR, 200, 0], [STEP0, STEP3, Fort.STAIR, 320, 60], [TILT0, TILT3, Fort.ROOF, 90, 40],
		[COLUMN, COLUMN, Fort.PILLAR, 700, 100], [FENCE, FENCE, Fort.WALL, 60, 30], [RAIL, RAIL, Fort.HALF, 60, 20], [MASS, MASS, Fort.NONE, 1600, 300], [PROP, PROP, Fort.NONE, 45, 40], [SHELL, SHELL, Fort.NONE, 1 << 30, 300]]:
		for b: int in range(old[0], old[1] + 1):
			shape_of[b] = old[2]
			hp_of[b] = old[3]
			breach_of[b] = old[4]
	for t in 4:
		turn_of[STEP0 + t] = t
		turn_of[TILT0 + t] = t


func _init() -> void:
	if hp_of.is_empty():
		_tables()
	vox.resize(LAYER * SY)
	den.resize(LAYER * SY)
	_peak.resize(LAYER)
	_peak.fill(SY - 1)
	_shapes = shape_of.duplicate()
	_mats = Looks.world_mats()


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
	for y in range(_peak[x + z * SX], -1, -1):
		if vox[idx(x, y, z)] != AIR:
			_peak[x + z * SX] = y
			return y + 1
	return 1


## Left over from the old world: it holds itself up, and it is not ours.
static func is_old(b: int) -> bool:
	return b >= OLD or b == RUIN


## How little daylight gets here: 1 under rock or a dam, a third indoors, 0 outside.
func shade(p: Vector3) -> float:
	var c := Vector3i((p + Vector3.UP * 1.7).floor())
	if not inside(c):
		return 0.0
	var indoors := 0.0
	for y in range(c.y + 1, _peak[c.x + c.z * SX] + 1):
		var b := vox[idx(c.x, y, c.z)]
		if b == MASS or b != AIR and b <= BEDROCK:
			return 1.0
		if b >= OLD and b != PROP and b != SHELL:
			indoors = .35
	return indoors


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


## Is there room to stand or lie here? p is at floor height.
func open(p: Vector3) -> bool:
	var c := Vector3i((p + Vector3.UP * .6).floor())
	return inside(c) and (vox[idx(c.x, c.y, c.z)] == AIR or solid_of[vox[idx(c.x, c.y, c.z)]] == 0)


## The first floor or ground below p. Unlike ground(), it does not care about roofs overhead.
func floor_under(p: Vector3) -> float:
	var c := Vector3i((p + Vector3.UP * .6).floor()).clamp(Vector3i.ZERO, Vector3i(SX - 1, SY - 1, SZ - 1))
	for y in range(c.y, 0, -1):
		var b := vox[idx(c.x, y, c.z)]
		if b == AIR or b == TRUNK or solid_of[b] & FOR_PLAYERS == 0:
			continue
		return _lift(Vector3(p.x, y + .3, p.z)) if b <= BEDROCK else y + 1.0
	return 1.0


# --- Generation ------------------------------------------------------------

## Heights come from the Atlas, then the Architect puts up everything people left behind.
## spin: quarter turns the finished map gets, so that north is never where you remember it.
func generate(world_seed: int, spin := 0) -> void:
	Atlas.spin = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var atlas := Atlas.new(world_seed)
	var rows := []
	rows.resize(SZ)
	_all_cores(func(z: int) -> void: rows[z] = atlas.row(z), SZ)
	var levels := []
	levels.resize(SY)
	_all_cores(func(y: int) -> void: levels[y] = _layer(y, rows), SY)
	vox = PackedByteArray()
	den = PackedByteArray()
	for l: Array in levels:
		vox.append_array(l[0])
		den.append_array(l[1])
	_peak.fill(SY - 1)
	for i: int in 5: # crumbled walls within sight of home
		var a: float = TAU * i / 5 + rng.randf() * .5
		_ruin(int(SX * .5 + cos(a) * 31), int(SZ * .5 + sin(a) * 31), 0, rng)
	atlas.hollow(self, rng)
	for i in 900: # buried treasure: circuit boards, tar and relics
		var x := rng.randi_range(8, SX - 9)
		var z := rng.randi_range(8, SZ - 9)
		if i < 40: # enough within reach of home
			x = clampi(int(SX * .5) + rng.randi_range(-42, 42), 8, SX - 9)
			z = clampi(int(SZ * .5) + rng.randi_range(-42, 42), 8, SZ - 9)
		elif i < 110: # the quarry was dug for a reason
			x = Atlas.PIT.x + rng.randi_range(-40, 40)
			z = Atlas.PIT.y + rng.randi_range(-40, 40)
		var kind: int = [JUNK, JUNK, JUNK, TAR, TAR, RELIC][i % 6]
		_vein(Vector3(x, top_y(x, z) - rng.randf_range(1.0, 6.0), z), 1.2 if kind == RELIC else rng.randf_range(1.6, 2.6), kind)
	Architect.new(self, rng).build()
	for i in 40000:
		var x := rng.randi_range(4, SX - 5)
		var z := rng.randi_range(4, SZ - 5)
		if rng.randf() < atlas.woods(x, z):
			var y := top_y(x, z)
			if y < SY - 6 and vox[idx(x, y - 1, z)] == GRASS and Atlas.water(x, z) < y:
				for dy in 4:
					vox[idx(x, y + dy, z)] = TRUNK
	for n in spin:
		_quarter()
	Atlas.spin = spin
	_peak.fill(SY - 1)
	rebuild_all()


## Turns everything a quarter: x becomes what z was, counted from the far side.
func _quarter() -> void:
	for first: int in [STEP0, TILT0]: # these face a way of their own
		var found := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for k in 4:
			var i := vox.find(first + k)
			while i >= 0:
				found[k].append(i)
				i = vox.find(first + k, i + 1)
		for k in 4:
			for i: int in found[k]:
				vox[i] = first + (k + 1) % 4
	var turn := func(all: PackedByteArray) -> PackedByteArray:
		var out := []
		out.resize(SY)
		_all_cores(func(y: int) -> void:
			var img := Image.create_from_data(SX, SZ, false, Image.FORMAT_R8, all.slice(y * LAYER, (y + 1) * LAYER))
			img.rotate_90(CLOCKWISE)
			out[y] = img.get_data(), SY)
		var whole := PackedByteArray()
		for l: PackedByteArray in out:
			whole.append_array(l)
		return whole
	vox = turn.call(vox)
	den = turn.call(den)
	var cell := func(i: int) -> int:
		var c := cell_of(i)
		return idx(SX - 1 - c.z, c.y, c.x)
	var spot := func(p: Vector3) -> Vector3: return Vector3(SX - p.z, p.y, p.x)
	var faces := {}
	for i: int in face:
		faces[cell.call(i)] = (face[i] + 1) % 4
	face = faces
	for k in made.size():
		made[k] = cell.call(made[k])
	for k in ruins.size():
		ruins[k] = Vector3i(SX - 1 - ruins[k].z, ruins[k].y, ruins[k].x)
	for p in places:
		p.at = spot.call(p.at)
		p.r = Vector2(p.r.y, p.r.x)
		for s: Dictionary in p.spots:
			s.at = spot.call(s.at)
	for n in decor.items.size():
		decor.items[n][1] = spot.call(decor.items[n][1])
		decor.items[n][2] = (decor.items[n][2] + 1) % 4
		var moved := PackedInt32Array()
		for i: int in decor.cells[n]:
			moved.append(cell.call(i))
		decor.cells[n] = moved


static func _all_cores(job: Callable, n: int) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, n, -1, true))


## One flat slice of the whole map, from rows of [heights, surface kinds].
static func _layer(y: int, rows: Array) -> Array:
	var v := PackedByteArray()
	var d := PackedByteArray()
	var air := PackedByteArray()
	air.resize(SX)
	var rock := air.duplicate()
	rock.fill(BEDROCK if y == 0 else STONE)
	var full := air.duplicate()
	full.fill(255)
	var vr := air.duplicate()
	var dr := air.duplicate()
	for row: Array in rows:
		if y == 0 or row[2] - y > Atlas.DEEP + 1.0:
			v.append_array(rock)
			d.append_array(full)
			continue
		if row[3] - y < -4.0:
			v.append_array(air)
			d.append_array(air)
			continue
		var h: PackedFloat32Array = row[0]
		var skin: PackedByteArray = row[1]
		for x in SX:
			var above := h[x] - (y + .5)
			var n := clampi(int(SOLID_D + above * DENS_K), 0, 255)
			dr[x] = n
			if n < SOLID_D:
				vr[x] = AIR
			elif above < 1.0:
				vr[x] = skin[x]
			elif above > row[4][x] or skin[x] == STONE:
				vr[x] = STONE
			else:
				vr[x] = SAND if skin[x] == SAND else DIRT
		v.append_array(vr)
		d.append_array(dr)
	return [v, d]


## The sandbox: a flat grid with platforms, given as cells around the middle.
func flat(platforms: Array[Vector3i]) -> void:
	_mats[0] = Looks.grid(Color("2b2e31"))
	_mats[2] = Looks.grid(Color("4a4f54"))
	vox = PackedByteArray()
	den = PackedByteArray()
	var layer := PackedByteArray()
	layer.resize(LAYER)
	for y in SY:
		layer.fill(BEDROCK if y == 0 else (STONE if y < EDGE_H else AIR))
		vox.append_array(layer)
		layer.fill(255 if y == 0 else clampi(int(SOLID_D + (EDGE_H - y - .5) * DENS_K), 0, 255))
		den.append_array(layer)
	@warning_ignore("integer_division")
	var mid := Vector3i(SX / 2, int(EDGE_H), SZ / 2)
	for c in platforms:
		vox[idx(mid.x + c.x, mid.y + c.y, mid.z + c.z)] = SLAB
	rebuild_all()


## Back to bare grid, for the sandbox.
func restore(r: Rect2i) -> void:
	for y in range(1, SY):
		var b := STONE if y < EDGE_H else AIR
		var d := clampi(int(SOLID_D + (EDGE_H - y - .5) * DENS_K), 0, 255)
		for z in range(r.position.y, r.end.y):
			var i := idx(r.position.x, y, z)
			for x in r.size.x:
				vox[i + x] = b
				den[i + x] = d
	redraw(r)


## After cells were changed behind set_block's back.
func redraw(r: Rect2i) -> void:
	version += 1
	_boxes.clear()
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_peak[x + z * SX] = SY - 1
			@warning_ignore("integer_division")
			_dirty[Vector2i(x / CHUNK, z / CHUNK)] = true


## Cuts a tunnel with a flat floor between two points. Only while making the map.
func bore(a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var r := maxf(ra, rb) + 1.6
	var lo := Vector3i((a.min(b) - Vector3.ONE * r).floor()).clamp(Vector3i.ONE, Vector3i(SX - 2, SY - 2, SZ - 2))
	var hi := Vector3i((a.max(b) + Vector3.ONE * r).floor()).clamp(Vector3i.ONE, Vector3i(SX - 2, SY - 2, SZ - 2))
	var along := (b - a).length_squared()
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				var i := idx(x, y, z)
				if den[i] == 0 or vox[i] >= BEDROCK:
					continue
				var p := Vector3(x + .5, y + .5, z + .5)
				var t := clampf((p - a).dot(b - a) / along, 0, 1) if along > 0 else 0.0
				var mid := a.lerp(b, t)
				var size := lerpf(ra, rb, t) + sin(x * .9 + z * .7) * .25
				var out := maxf(p.distance_to(mid) - size, mid.y - minf(1.3, size * .55) - p.y)
				var d := int(SOLID_D + out * DENS_K)
				if d < den[i]:
					den[i] = maxi(d, 0)
					if d < SOLID_D:
						vox[i] = AIR


func _vein(c: Vector3, r: float, kind: int) -> void:
	var n := ceili(r)
	for y in range(-n, n + 1):
		for z in range(-n, n + 1):
			for x in range(-n, n + 1):
				var q := Vector3i(c) + Vector3i(x, y, z)
				if Vector3(x, y * 1.4, z).length() <= r and inside(q) and block(q) in [GRASS, DIRT, STONE]:
					vox[idx(q.x, q.y, q.z)] = kind


func _column(x: int, z: int, h: float, skin := GRASS) -> void:
	for y in SY:
		var i := idx(x, y, z)
		var above := h - (y + .5)
		den[i] = 255 if y == 0 else clampi(int(SOLID_D + above * DENS_K), 0, 255)
		if den[i] >= SOLID_D:
			vox[i] = BEDROCK if y == 0 else (skin if above < 1.0 else (DIRT if above < 2.0 and skin != STONE else STONE))
		else:
			vox[i] = AIR


func _ruin(cx: int, cz: int, tier: int, rng: RandomNumberGenerator) -> void:
	var base := top_y(cx, cz)
	var hx := 4 + tier * 2 + rng.randi_range(0, tier)
	var hz := 3 + tier * 2
	ruins.append(Vector3i(cx, base, cz))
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
	var known := places.map(func(p: Dictionary) -> Dictionary: return {name = p.name, at = p.at, r = p.r, tier = p.tier, minor = p.get("minor", false)})
	return var_to_bytes([(vox + den).compress(FileAccess.COMPRESSION_ZSTD), known, decor.items, decor.cells, Atlas.spin])


func unpack(data: PackedByteArray) -> void:
	var parts: Array = bytes_to_var(data)
	places.assign(parts[1])
	Atlas.spin = parts[4]
	decor.load_from(parts[2], parts[3])
	var all := (parts[0] as PackedByteArray).decompress(LAYER * SY * 2, FileAccess.COMPRESSION_ZSTD)
	vox = all.slice(0, LAYER * SY)
	den = all.slice(LAYER * SY)
	rebuild_all()


# --- Editing ---------------------------------------------------------------

func set_block(i: int, b: int, turned := 0) -> void:
	var old := vox[i]
	vox[i] = b
	if b > TRUNK:
		face[i] = turned
	else:
		face.erase(i)
		welds.erase(i)
	version += 1
	touched[i] = true
	if b != AIR:
		_peak[i % LAYER] = maxi(_peak[i % LAYER], i / LAYER)
	if old == PROP and b != PROP:
		decor.smash(self, i)
	shaken[i] = b > TRUNK
	for d: int in [0, 1, -1, SX, -SX]:
		_boxes.erase(i + d)
	if b == AIR and den[i] >= SOLID_D:
		den[i] = 50
	elif b > TRUNK:
		den[i] = mini(den[i], SOLID_D - 8) # built cells never hold ground
		if old <= BEDROCK:
			_level(cell_of(i), shape_of[b] not in [Fort.FLOOR, Fort.BEAM])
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


## A cell was emptied without going through set_block.
func forget(i: int) -> void:
	version += 1
	for d: int in [0, 1, -1, SX, -SX]:
		_boxes.erase(i + d)
	_flow_dirty = true


## Brings the ground to the floor of a new piece, and eases the ground around it to match.
func _level(c: Vector3i, pack_under: bool) -> void:
	var below := block(c + Vector3i.DOWN)
	if pack_under and below == AIR and c.y > 2:
		var deep := block(c + Vector3i.DOWN * 2)
		if deep != AIR and deep <= BEDROCK:
			below = deep
	if below == AIR or below > BEDROCK:
		return
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var x := c.x + dx
			var z := c.z + dz
			if x < 1 or z < 1 or x > SX - 2 or z > SZ - 2:
				continue
			var mid := dx == 0 and dz == 0
			var h := float(c.y)
			if not mid:
				var busy := false
				for y in range(maxi(c.y - 1, 1), c.y + 3):
					busy = busy or vox[idx(x, y, z)] >= TRUNK
				if busy:
					continue
				h = _surface(x, z, c.y)
				if absf(h - c.y) > 1.3:
					continue
				h = lerpf(h, c.y, .7)
			for y in range(maxi(1, c.y - 1), c.y + 3):
				var i := idx(x, y, z)
				if vox[i] > BEDROCK:
					if mid and y == c.y: # the surface lies exactly on this cell's floor
						den[i] = int(SOLID_D - DENS_K * .5)
					continue
				var above := h - (y + .5)
				den[i] = clampi(int(SOLID_D + above * DENS_K), 0, 255)
				if den[i] < SOLID_D:
					vox[i] = AIR
				elif vox[i] == AIR:
					vox[i] = GRASS if above < 1 else DIRT


## Height of the ground in one column, looking close to y.
func _surface(x: int, z: int, y: int) -> float:
	for yy in range(mini(y + 1, SY - 2), maxi(y - 3, 0), -1):
		var a := den[idx(x, yy, z)]
		var b := den[idx(x, yy + 1, z)]
		if a >= SOLID_D and b < SOLID_D:
			return yy + .5 + float(a - SOLID_D) / (a - b)
	return -99.0


func face_at(c: Vector3i) -> int:
	var b := block(c)
	return turn_of[b] if b >= OLD else face.get(idx(c.x, c.y, c.z), 0)


enum { BRUTE, SHOVEL, PICK } # what is doing the digging
const SOFT := [GRASS, DIRT, SAND, JUNK, TAR, RELIC] # a shovel goes through these
const HARD := [STONE, JUNK, TAR, RELIC] # and a pickaxe through these. Nothing you can hold breaks a road


## Why a hand tool gets nowhere with this, or "".
static func digs(b: int, with: int, soil: bool) -> String:
	if soil:
		if b == BEDROCK or not (b in SOFT or b in HARD):
			return "That does not give. Not with hand tools"
		if with == SHOVEL and b in HARD:
			return "Rock. That takes a pickaxe, and patience"
		if with == PICK and b in SOFT:
			return "Loose dirt. That takes a shovel"
	elif with == SHOVEL:
		return "A shovel is for dirt"
	elif b in [OFFICE, OFFICE_DARK, MASS, COLUMN] or b >= STEP0 and b < STEP0 + 4 or b == TILE:
		return "Solid concrete. Not with a pickaxe"
	return ""


## Brush digging. Positive amounts remove ground, negative amounts pile it up.
## Runs identically on every peer. Returns how many cells of each kind were cleared.
func carve(p: Vector3, r: float, amount: float, with := BRUTE) -> Dictionary:
	var takes: Array = [[], SOFT, HARD][with]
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
				if with != BRUTE and not takes.has(b if b != AIR else vox[i - LAYER]) and (b != AIR or vox[i - LAYER] != AIR):
					continue
				var change := amount * (1.0 - q * .7)
				if b == STONE or b == RELIC:
					change *= .7
				if amount < 0 and b > BEDROCK:
					continue
				var footing := amount > 0 and b != AIR and b < BEDROCK and vox[i + LAYER] > TRUNK
				if footing and den[i] - change >= SOLID_D:
					continue # ground under a building gives way all at once, never halfway
				den[i] = clampi(int(den[i] - change), 0, 255)
				if footing:
					shaken[i + LAYER] = false
				if den[i] < SOLID_D and b != AIR and b < BEDROCK:
					vox[i] = AIR
					got[b] = got.get(b, 0) + 1
					if vox[i + LAYER] == TRUNK:
						vox[i + LAYER] = AIR
						_fell(i + LAYER)
				elif den[i] >= SOLID_D and b == AIR:
					vox[i] = DIRT
					_peak[i % LAYER] = maxi(_peak[i % LAYER], y)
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
			var was: Array = _trees[root]
			_trees.erase(root)
			var t := MeshInstance3D.new()
			t.mesh = Looks.tree(was[2])
			t.transform = (was[0] as MultiMesh).get_instance_transform(was[1])
			(was[0] as MultiMesh).set_instance_transform(was[1], Transform3D(Basis.from_scale(Vector3.ONE * .001), t.position))
			add_child(t)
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
	_plant()
	decor.show(self)


## Trees are drawn in batches of one kind per 64 m square.
func _plant() -> void:
	var batches := {}
	var i := vox.find(TRUNK, LAYER)
	while i >= 0:
		if vox[i - LAYER] != TRUNK:
			var c := cell_of(i)
			@warning_ignore("integer_division")
			var key := Vector3i(c.x / 64, c.z / 64, Atlas.tree_kind(c.x, c.z, i))
			if not batches.has(key):
				batches[key] = PackedInt32Array()
			batches[key].append(i)
		i = vox.find(TRUNK, i + 1)
	for key: Vector3i in batches:
		var roots: PackedInt32Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Looks.tree(key.z)
		mm.instance_count = roots.size()
		for n in roots.size():
			var c := cell_of(roots[n])
			var size := .85 + .35 * float(roots[n] * 7919 % 101) / 100.0
			mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, roots[n] * 2.4).scaled(Vector3.ONE * size), Vector3(c.x + .5, ground_at_foot(c), c.z + .5)))
			_trees[roots[n]] = [mm, n, key.z]
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.visibility_range_end = 260
		add_child(node)


func ground_at_foot(c: Vector3i) -> float:
	return _lift(Vector3(c.x + .5, c.y - .6, c.z + .5)) - .1


func _process(dt: float) -> void:
	var applied := 0
	for k: Vector2i in _jobs.keys():
		var j: Array = _jobs[k]
		if applied < 4 and WorkerThreadPool.is_task_completed(j[0]):
			WorkerThreadPool.wait_for_task_completion(j[0])
			_jobs.erase(k)
			if j[1].size() < _mats.size() + 2: # the ground changed under it
				_dirty[k] = true
				continue
			_apply_chunk(k, j[1])
			applied += 1
	for k: Vector2i in _dirty.keys():
		if not _jobs.has(k):
			_dirty.erase(k)
			var out := []
			_jobs[k] = [WorkerThreadPool.add_task(Mesher.run.bind(k, vox, den, _shapes, out), true), out]
	_flow_time += dt
	if _flow_task >= 0 and WorkerThreadPool.is_task_completed(_flow_task):
		WorkerThreadPool.wait_for_task_completion(_flow_task)
		_flow_task = -1
		_next = _flow_out[0]
		_next_sly = _flow_out[1]
		_at = _flow_at
	if _flow_task < 0 and _flow_dirty and not _flow_goals.is_empty() and _flow_time > .4:
		_flow_dirty = false
		_flow_time = 0.0
		_flow_at = around
		_flow_task = WorkerThreadPool.add_task(_flow_job.bind(vox.duplicate(), _flow_goals.duplicate(), breach_of.duplicate(), solid_of.duplicate(), around, risky.duplicate()))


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
	var tufts: PackedVector3Array = out[_mats.size()]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Looks.grass()
	mm.instance_count = tufts.size()
	for i in tufts.size():
		var p := tufts[i]
		var r := fposmod(p.x * 12.9 + p.z * 78.2, 1.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r * TAU).scaled(Vector3.ONE * (.6 + r * .6)), p))
	_chunks[k][1].multimesh = mm
	mesh_ms = out[_mats.size() + 1]


## Several targets at once: walkers pick whichever is cheapest to reach.
func set_goals(goals: Dictionary) -> void:
	if goals != _flow_goals:
		_flow_goals = goals
		_flow_dirty = true


## Path-find around here from now on.
@warning_ignore("integer_division")
func focus(p: Vector3) -> void:
	around = (Vector2i(int(p.x), int(p.z)) - Vector2i(WINDOW, WINDOW) / 2).clamp(Vector2i.ZERO, Vector2i(SX - WINDOW, SZ - WINDOW))
	_flow_goals = {}
	_next = PackedInt32Array()
	_next_sly = PackedInt32Array()


func set_risk(r: PackedByteArray) -> void:
	if r != risky:
		risky = r
		_flow_dirty = true


func _flow_job(v: PackedByteArray, goals: Dictionary, breach: PackedInt32Array, sol: PackedByteArray, corner: Vector2i, risk: PackedByteArray) -> void:
	var t := Time.get_ticks_usec()
	var none := PackedByteArray()
	_flow_out = [_flow(v, goals, breach, sol, corner, none), PackedInt32Array() if risk.is_empty() else _flow(v, goals, breach, sol, corner, risk)]
	flow_ms = (Time.get_ticks_usec() - t) / 1000.0


## Where a walker in this cell should go next, or -1. sly: by the way the fewest turrets can see.
@warning_ignore("integer_division")
func next_of(i: int, sly := false) -> int:
	var field := _next_sly if sly and not _next_sly.is_empty() else _next
	if field.is_empty() or i < 0 or i >= vox.size():
		return -1
	var x := i % SX - _at.x
	var z := (i % LAYER) / SX - _at.y
	if x < 0 or z < 0 or x >= WINDOW or z >= WINDOW:
		return -1
	var n := field[x + z * WINDOW + i / LAYER * WINDOW * WINDOW]
	if n < 0:
		return -1
	return idx(n % WINDOW + _at.x, n / (WINDOW * WINDOW), n / WINDOW % WINDOW + _at.y)


## Dijkstra outward from the Box over every standable cell near it, using cost buckets.
## Solid blocks can be entered for a price, so sealed forts still have a route: through the wall.
@warning_ignore("integer_division")
static func _flow(all: PackedByteArray, goals: Dictionary, breach: PackedInt32Array, sol: PackedByteArray, corner: Vector2i, risk: PackedByteArray) -> PackedInt32Array:
	# breach and sol are thread-local copies: sharing arrays with the main thread slows both down.
	const W := WINDOW
	const LEVEL := WINDOW * WINDOW
	var ox := corner.x
	var oz := corner.y
	var v := PackedByteArray()
	for y in SY:
		for z in W:
			var from := idx(ox, y, oz + z)
			v.append_array(all.slice(from, from + W))
	var wary := not risk.is_empty()
	var nxt := PackedInt32Array()
	nxt.resize(v.size())
	nxt.fill(-1)
	var dist := PackedInt32Array()
	dist.resize(v.size())
	var done := PackedByteArray()
	done.resize(v.size())
	var buckets: Array = []
	for i in 1024:
		buckets.append([])
	var pending := 0
	for goal: int in goals: # starting costs must stay under 1024
		var g := cell_of(goal) - Vector3i(ox, 0, oz)
		if g.x < 1 or g.z < 1 or g.x >= W - 1 or g.z >= W - 1:
			continue
		var at := g.x + g.z * W + g.y * LEVEL
		buckets[goals[goal]].append(at)
		dist[at] = maxi(1, goals[goal])
		pending += 1
	var cost := 0
	while pending > 0:
		var bk: Array = buckets[cost & 1023]
		while not bk.is_empty():
			var c: int = bk.pop_back()
			pending -= 1
			if done[c]:
				continue
			done[c] = 1
			var x := c % W
			var y := c / LEVEL
			var z := (c % LEVEL) / W
			for side in 4:
				var off := 0
				match side:
					0:
						if x <= 1: continue
						off = -1
					1:
						if x >= W - 2: continue
						off = 1
					2:
						if z <= 1: continue
						off = -W
					3:
						if z >= W - 2: continue
						off = W
				for dy in range(-1, 4):
					var py := y + dy
					if py < 1 or py >= SY - 5:
						continue
					var p := c + off + dy * LEVEL
					if done[p] or not sol[v[p - LEVEL]] & 1:
						continue
					var feet := v[p]
					var step := 10 + breach[feet] + breach[v[p + LEVEL]]
					if sol[feet] & 1 and sol[v[p + 4 * LEVEL]] & 1:
						continue # too deep underground to bother
					if dy == -1:
						step += 4 + breach[v[p + 2 * LEVEL]]
					elif dy > 0:
						var blocked := false
						for k in range(2, dy + 2):
							if sol[v[c + k * LEVEL]] & 1:
								blocked = true
								break
						if blocked:
							continue
					if wary:
						step += risk[p % LEVEL]
					var nd := cost + step
					if dist[p] == 0 or nd < dist[p]:
						dist[p] = nd
						nxt[p] = c
						buckets[nd & 1023].append(p)
						pending += 1
		cost += 1
	return nxt


# --- Collision -------------------------------------------------------------

func box_hits(p: Vector3, hw: float, h: float, who := FOR_SLOP) -> bool:
	for y in range(floori(p.y), floori(p.y + h) + 1):
		for z in range(floori(p.z - hw), floori(p.z + hw) + 1):
			for x in range(floori(p.x - hw), floori(p.x + hw) + 1):
				if not built(x, y, z, who):
					continue
				var s := shape_of[vox[x + z * SX + y * LAYER]] if x >= 0 and z >= 0 and y >= 0 and x < SX and z < SZ else 0
				_hit = AABB(Vector3(x, y, z), Vector3.ONE)
				if s == Fort.NONE or s == Fort.DECK:
					return true
				if s in Fort.SLOPED: # you only bump into the part that is too high to walk up
					var f := face_at(Vector3i(x, y, z))
					var hi := maxf(Fort.slope(f, p.x - hw - x, p.z - hw - z), Fort.slope(f, p.x + hw - x, p.z + hw - z))
					_hit.size.y = hi
					if p.y < y + hi - .45 and p.y + h > y:
						return true
					continue
				for a in _solid_boxes(idx(x, y, z)):
					var q := a.position + Vector3(x, y, z)
					if p.x + hw > q.x and p.x - hw < q.x + a.size.x and p.z + hw > q.z and p.z - hw < q.z + a.size.z and p.y + h > q.y and p.y < q.y + a.size.y:
						_hit = AABB(q, a.size)
						return true
	return false


func _solid_boxes(i: int) -> Array[AABB]:
	if not _boxes.has(i):
		var c := cell_of(i)
		var s := shape_of[vox[i]]
		_boxes[i] = Fort.boxes(s, Fort.joins_at(self, c, block) if s in Fort.THIN else 0, face_at(c))
	return _boxes[i]


## Height of a ramp or stair surface close to p, or -99.
func _incline(p: Vector3) -> float:
	for y in range(floori(p.y + .7), floori(p.y - .5) - 1, -1):
		var c := Vector3i(floori(p.x), y, floori(p.z))
		if shape_of[block(c)] in Fort.SLOPED:
			return y + Fort.slope(face_at(c), p.x - c.x, p.z - c.z)
	return -99.0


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
			var up := Vector3(p.x, _hit.end.y + EPS, p.z)
			if motion.y <= 0 and motion.y > -.15 and up.y - p.y <= STEP and not box_hits(up, hw, h, who):
				p.y = up.y
				continue
			hit_wall = true
			for tries in 3:
				if not box_hits(p, hw, h, who):
					break
				p[a] = _hit.position[a] - hw - EPS if motion[a] > 0 else _hit.end[a] + hw + EPS
			if absf(p[a] - from) > 1.0 or box_hits(p, hw, h, who):
				p[a] = from
	# Tree trunks are round posts.
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector3i(floori(p.x) + dx, floori(p.y + .6), floori(p.z) + dz)
			if block(c) == TRUNK:
				var d := Vector2(p.x - c.x - .5, p.z - c.z - .5)
				var gap := hw + .22
				if d.length_squared() < gap * gap and d != Vector2.ZERO:
					d = d.normalized()
					if d.dot(Vector2(motion.x, motion.z).normalized()) < -.99: # dead centre: go round it
						d = d.rotated(.12)
					d *= gap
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
	var slope := _incline(p)
	if slope > p.y and slope < p.y + .7:
		p.y = slope
	# Vertical.
	p.y += motion.y
	slope = _incline(p) if motion.y <= 0 else -99.0
	if slope > -99 and p.y - slope < (run * 1.3 + .03 if motion.y > -.15 else 0.0) and p.y - slope > -1:
		hit_floor = true
		p.y = slope
	elif box_hits(p, hw, h, who):
		if motion.y > 0:
			hit_ceil = true
			p.y = _hit.position.y - h - EPS
		else:
			hit_floor = true
			for tries in 3:
				p.y = _hit.end.y + EPS
				if not box_hits(p, hw, h, who):
					break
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
			if n.y > .6: # on a slope, build where you point rather than downhill of it
				prev = Vector3i(floori(p.x), prev.y, floori(p.z))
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
			stops = b == GATE or b == LADDER or b == SITE or low < c.y + .3
		var shape := shape_of[b]
		if stops and shape != Fort.NONE and shape != Fort.DECK: # does it really touch the piece in this cell?
			stops = false
			var near := reach
			for a in _solid_boxes(idx(c.x, c.y, c.z)):
				var q := AABB(a.position + Vector3(c), a.size)
				var at: Variant = q.intersects_ray(from, dir)
				if at != null and from.distance_to(at) <= near:
					near = from.distance_to(at)
					stops = true
					var out := ((at as Vector3) - q.get_center()) / (q.size * .5)
					var ax := out.abs().max_axis_index()
					prev = c
					prev[ax] += int(signf(out[ax]))
			if stops:
				return {cell = c, prev = prev, dist = near, normal = Vector3(prev - c), ground = false}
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
