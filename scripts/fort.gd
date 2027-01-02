class_name Fort
extends Node3D
## Fort pieces: thin walls that join up, ramps, scaffolds, bollards and barricades.
## Also building sites (placed, but not hammered together yet), wear, and the placement preview.
## The World stores which block is where; this decides what it looks like and where it may go.

enum { NONE, WALL, PORT, RAMP, STAIR, DECK, FLOOR, PILLAR, BEAM, POST, HOG, JERSEY, BAGS, HALF, ROOF }
const JOINED := [WALL, PORT, RAMP, STAIR, DECK, FLOOR, PILLAR, BEAM, HALF, ROOF] # these hold on to each other
const SLOPED := [RAMP, STAIR, ROOF]
const THIN := [WALL, PORT, HALF] # these turn to meet their neighbours
const HANGS := [FLOOR, BEAM] # these sit at the top of their cell, so only their sides hold them
const GRACE := 2.6 # seconds of creaking before something you just built comes down

const THICK := .34
const AHEAD: Array[Vector3i] = [Vector3i(0, 0, -1), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0)] # by facing
const RIGHT: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
const E := 1
const W := 2
const S := 4
const N := 8
const TIERS := ["Scrappy", "Brick", "Car Door", "Firewall", "Concrete"]

static var _meshes := {}
static var _mats := {}

var world: World
var sites := {} # cell -> job id
var jobs := {} # job id -> {cells: {cell: block}, face, done, need}
var creaking := {} # host: cell -> true, about to come down
var wear := {} # cell -> percent of health left, only when damaged

var _nodes := {} # cell -> MeshInstance3D, for finished pieces
var _plans := {} # cell -> [see-through node, the part hammered so far]
var _ghosts: Array[MeshInstance3D] = []
var _ghost_key := ""
var _shaking := {} # cell -> seconds
var _welds := {} # cell -> brackets
var _wait := 0.0
var _doom := 0.0
var _tinted := [] # nodes showing their strain
var _tint_key := ""


# --- Rules --------------------------------------------------------------------

## Can something stand on top of this?
static func holds(b: int) -> bool:
	if b == World.AIR or b == World.TRUNK or b == World.SITE:
		return false
	if b <= World.BEDROCK:
		return true
	var s := World.shape_of[b]
	return s in [WALL, PORT, DECK, FLOOR, PILLAR, BEAM] or (s == NONE and World.solid_of[b] & World.FOR_PLAYERS != 0)


## Where a piece would go if aimed at cell c: {cells, blocks, why}. why is empty when it fits.
## Rows follow the ground column by column. Ramps, scaffolds and machines stay level and the ground meets them.
static func plan(w: World, c: Vector3i, item: int, face: int) -> Dictionary:
	var info: Dictionary = Builds.LIST[item]
	var cells := PackedInt32Array()
	var blocks := PackedByteArray()
	var why := ""
	var piece: Array = info.piece if info.piece else [[Vector3i.ZERO, info.block]]
	var base := {} # column -> height, for rows
	var mine := {}
	var touching: bool = info.row or World.shape_of[piece[0][1]] not in HANGS
	for p: Array in piece:
		var o: Vector3i = p[0]
		var at := c + RIGHT[face] * o.x + AHEAD[face] * o.z
		if info.row:
			var col := Vector2i(o.x, o.z)
			if not base.has(col):
				base[col] = _foot(w, at)
			if base[col] < 0:
				continue
			at.y = base[col]
		at.y += o.y
		if not World.inside(at) or at.y < 1 or at.y > World.SY - 4 or at.x < 2 or at.z < 2 or at.x > World.SX - 3 or at.z > World.SZ - 3:
			why = "Out of bounds"
			continue
		var b := w.block(at)
		if b != World.AIR:
			if info.row or b > World.BEDROCK or b == World.BEDROCK:
				if not info.row and why == "":
					why = "No room"
				continue # rows fill in whatever is missing
			var over := w.block(at + Vector3i.UP)
			if over != World.AIR and not mine.has(at + Vector3i.UP): # a lip of earth gets shaved off, a hillside does not
				why = "The ground is in the way"
				continue
		if o.y == 0 and not info.row:
			var under := w.block(at + Vector3i.DOWN)
			if under == World.SITE:
				why = "Finish what is underneath first"
			elif World.shape_of[p[1]] in [RAMP, STAIR, DECK]:
				if not holds(under) and not _fills(w, at): # prop it up from below
					var props: Array[Vector3i] = []
					for down in range(1, 10):
						var q := at + Vector3i.DOWN * down
						if w.block(q) != World.AIR:
							break
						props.append(q)
					if props.size() < 9 and holds(w.block(at + Vector3i.DOWN * (props.size() + 1))):
						props.reverse()
						for q in props:
							if not mine.has(q):
								mine[q] = true
								cells.append(World.idx(q.x, q.y, q.z))
								blocks.append(World.DECK0)
					else:
						why = "Needs ground or floor under it"
			elif World.shape_of[p[1]] in JOINED:
				touching = touching or _beside(w, at) or (World.shape_of[p[1]] not in [FLOOR, BEAM] and holds(under))
			elif not holds(under) and not _fills(w, at):
				why = "Needs something under it"
		mine[at] = true
		cells.append(World.idx(at.x, at.y, at.z))
		blocks.append(p[1])
	if why == "No room" and info.join: # floors and beams fill in around what is there
		why = ""
	if cells.is_empty() and why == "":
		why = "No room"
	if why == "" and not touching:
		why = "Needs something to hold on to"
	return {cells = cells, blocks = blocks, why = why}


## The height a row's column starts at, or -1.
static func _foot(w: World, c: Vector3i) -> int:
	var b := w.block(c)
	if b > World.BEDROCK:
		return c.y # part of something already built
	for up in 3:
		if b == World.AIR:
			break
		c.y += 1
		b = w.block(c)
	if b != World.AIR:
		return -1
	for down in 4:
		if holds(w.block(c + Vector3i.DOWN)):
			return c.y
		c.y -= 1
		if w.block(c) != World.AIR:
			return -1
	return -1


## A gap this small gets packed with earth.
static func _fills(w: World, c: Vector3i) -> bool:
	var deeper := w.block(c + Vector3i.DOWN * 2)
	return w.block(c + Vector3i.DOWN) == World.AIR and deeper != World.AIR and deeper <= World.BEDROCK


static func _beside(w: World, c: Vector3i) -> bool:
	for d in AHEAD:
		if w.block(c + d) == World.RUIN or World.shape_of[w.block(c + d)] in JOINED:
			return true
	return false


## What a player can turn this block into with the blueprints the team has, or -1.
static func better(b: int, known: Array) -> int:
	var t := World.tier_of[b]
	if World.shape_of[b] in [PILLAR, BEAM, ROOF]: # wood, then steel, then concrete
		if b == World.PILLAR1 and known.any(func(i: int) -> bool: return Builds.LIST[i].block == World.CONCRETE):
			return World.PILLAR2
		return b + 1 if t == 1 and b != World.ROOF else -1
	if t == 0:
		return -1
	for i in Builds.LIST.size():
		if Builds.LIST[i].upgrade >= t and i in known:
			return b - t + 1 + Builds.LIST[i].upgrade
	return -1


## Hammer blows needed: bigger jobs take longer.
static func effort(item: int) -> int:
	var total := 0
	for n: int in Builds.LIST[item].cost.values():
		total += n
	return clampi(ceili(total / 3.0), 1, 6)


# --- Shapes -------------------------------------------------------------------

## Which sides a wall reaches toward. Lone walls follow the way they were placed.
func joins(c: Vector3i) -> int:
	return joins_at(world, c, _kind)


static func joins_at(w: World, c: Vector3i, kind: Callable) -> int:
	var m := 0
	for d: Array in [[Vector3i(1, 0, 0), E], [Vector3i(-1, 0, 0), W], [Vector3i(0, 0, 1), S], [Vector3i(0, 0, -1), N]]:
		var b: int = kind.call(c + d[0])
		if b == World.RUIN or b == World.GATE or b == World.DOOR or World.shape_of[b] in [WALL, PORT, HALF, PILLAR]:
			m |= d[1]
	if m == 0:
		m = E | W if w.face_at(c) % 2 == 0 else N | S
	elif m & (N | S) == 0:
		m = E | W # an end still fills its cell
	elif m & (E | W) == 0:
		m = N | S
	return m


## [turn, from x, to x] for each straight run in a wall cell.
static func _runs(m: int) -> Array:
	if m == E | W:
		return [[0.0, -.5, .5]]
	if m == N | S:
		return [[-PI / 2, -.5, .5]]
	var out := []
	var half := THICK * .5
	if m & (E | W):
		out.append([0.0, -.5 if m & W else -half, .5 if m & E else half])
	if m & (N | S):
		out.append([-PI / 2, -.5 if m & N else -half, .5 if m & S else half])
	return out


## Solid boxes inside a cell. Ramps are handled by their slope instead, except for shots.
static func boxes(shape: int, m: int, face: int) -> Array[AABB]:
	var out: Array[AABB] = []
	match shape:
		WALL, PORT, HALF:
			for r: Array in _runs(m):
				for part: Vector2 in ([Vector2(0, .35), Vector2(.85, 1)] if shape == PORT else [Vector2(0, 1 if shape == WALL else .5)]):
					var size := Vector3(r[2] - r[1], part.y - part.x, THICK)
					var pos := Vector3(.5 + r[1], part.x, .5 - THICK * .5)
					if r[0] != 0.0:
						size = Vector3(size.z, size.y, size.x)
						pos = Vector3(pos.z, pos.y, pos.x)
					out.append(AABB(pos, size))
		RAMP, STAIR:
			for i in 4:
				var t := i * .25
				var step := AABB(Vector3(0, 0, .75 - t), Vector3(1, t + .125, .25)) # climbs toward -z
				match face:
					1: step = AABB(Vector3(t, 0, 0), Vector3(.25, t + .125, 1))
					2: step = AABB(Vector3(0, 0, t), Vector3(1, t + .125, .25))
					3: step = AABB(Vector3(.75 - t, 0, 0), Vector3(.25, t + .125, 1))
				out.append(step)
		ROOF:
			for i in 4:
				var t := i * .25
				var step := AABB(Vector3(0, t, .75 - t), Vector3(1, .2, .25))
				match face:
					1: step = AABB(Vector3(t, t, 0), Vector3(.25, .2, 1))
					2: step = AABB(Vector3(0, t, t), Vector3(1, .2, .25))
					3: step = AABB(Vector3(.75 - t, t, 0), Vector3(.25, .2, 1))
				out.append(step)
		FLOOR: out.append(AABB(Vector3(0, .86, 0), Vector3(1, .14, 1)))
		PILLAR: out.append(AABB(Vector3(.35, 0, .35), Vector3(.3, 1, .3)))
		BEAM: out.append(AABB(Vector3(.35, .7, 0), Vector3(.3, .3, 1)) if face % 2 == 0 else AABB(Vector3(0, .7, .35), Vector3(1, .3, .3)))
		POST: out.append(AABB(Vector3(.37, 0, .37), Vector3(.26, .95, .26)))
		HOG: out.append(AABB(Vector3(.1, 0, .1), Vector3(.8, .9, .8)))
		JERSEY, BAGS:
			var h := .85 if shape == JERSEY else .72
			out.append(AABB(Vector3(0, 0, .25), Vector3(1, h, .5)) if face % 2 == 0 else AABB(Vector3(.25, 0, 0), Vector3(.5, h, 1)))
		_: out.append(AABB(Vector3.ZERO, Vector3.ONE))
	return out


## Height of a ramp's surface at a spot inside its cell.
static func slope(face: int, x: float, z: float) -> float:
	match face:
		0: return clampf(1.0 - z, 0, 1)
		1: return clampf(x, 0, 1)
		2: return clampf(z, 0, 1)
	return clampf(1.0 - x, 0, 1)


# --- Drawing ------------------------------------------------------------------

func model(i: int) -> MeshInstance3D:
	return _nodes.get(i)


func _process(dt: float) -> void:
	for i: int in _shaking.keys(): # about to give way
		_shaking[i] -= dt
		if _nodes.has(i):
			var n: Node3D = _nodes[i]
			n.rotation.z = sin(_shaking[i] * 41 + i) * .03 if _shaking[i] > 0 else 0.0
		if _shaking[i] <= 0:
			_shaking.erase(i)
	if Game.inst.hosting:
		_settle(dt)
	if world.touched.is_empty():
		return
	var todo := {}
	for i: int in world.touched:
		for d in [0, 1, -1, World.SX, -World.SX, World.LAYER, -World.LAYER]: # neighbours may join up differently now
			todo[i + d] = true
	world.touched.clear()
	for i: int in todo:
		if i >= 0 and i < world.vox.size():
			_redraw(i)


# --- Gravity ------------------------------------------------------------------

## Host: after any change, see what still stands. Trouble creaks first, then falls.
func _settle(dt: float) -> void:
	if _doom > 0:
		_doom -= dt
		if _doom <= 0:
			_drop(Stress.solve(world, creaking.keys()).falls)
			creaking.clear()
	_wait -= dt
	if world.shaken.is_empty() or _wait > 0:
		return
	_wait = .15
	var seeds := {}
	var fresh := false
	for i: int in world.shaken:
		fresh = fresh or world.shaken[i] # something was added, so give people a moment
		for d in [0, 1, -1, World.SX, -World.SX, World.LAYER, -World.LAYER]:
			seeds[i + d] = true
	world.shaken.clear()
	var falls: Array = Stress.solve(world, seeds.keys()).falls
	if falls.is_empty():
		return
	var cells := PackedInt32Array()
	for f: Dictionary in falls:
		cells.append_array(f.cells)
	for i in cells:
		creaking[i] = true
	if _doom <= 0:
		_doom = GRACE if fresh else .55
	Game.inst.creak.rpc(cells, _doom)


func _drop(falls: Array) -> void:
	var gone := {}
	for f: Dictionary in falls:
		var cells := PackedInt32Array()
		for i: int in f.cells:
			if not gone.has(i) and world.vox[i] > World.TRUNK:
				gone[i] = true
				cells.append(i)
		if not cells.is_empty():
			Game.inst.collapse.rpc(cells, f.lean, f.pivot)


func shake(cells: PackedInt32Array, secs: float) -> void:
	for i in cells:
		_shaking[i] = secs


## Everything joined to this cell, colored from green to red by how close it is to giving way.
func show_strain(i: int) -> void:
	var key := "%d %d" % [i, world.version]
	if key == _tint_key:
		return
	_tint_key = key
	for n: Variant in _tinted:
		if is_instance_valid(n):
			n.material_overlay = null
	_tinted.clear()
	if i < 0:
		return
	var s: Dictionary = Stress.solve(world, [i]).strain
	for j: int in s:
		if _nodes.has(j):
			var t := snappedf(clampf(s[j], 0, 1), .2)
			_nodes[j].material_overlay = tint(Color(.2, .9, .35, .3).lerp(Color(1, .15, .1, .55), t))
			_tinted.append(_nodes[j])


func set_weld(i: int, on: bool) -> void:
	if on == _welds.has(i):
		return
	if not on:
		_welds[i].queue_free()
		_welds.erase(i)
		return
	var c := World.cell_of(i)
	var shape := World.shape_of[_kind(c)]
	var key := "weld%d" % shape
	if not _meshes.has(key):
		var out := []
		const STEEL := Color("7f858c")
		match shape:
			PILLAR:
				for y: float in [.09, .9]:
					_box(out, "flat", Vector3(.37, .09, .37), Vector3(0, y, 0), STEEL)
			FLOOR, BEAM:
				for side: float in [-.44, .44]:
					_box(out, "flat", Vector3(.3, .05, .1), Vector3(0, .99, side), STEEL)
					if shape == FLOOR:
						_box(out, "flat", Vector3(.1, .05, .3), Vector3(side, .99, 0), STEEL)
			_:
				for x: float in [-.44, .44]:
					for y: float in [.08, .92]:
						_box(out, "flat", Vector3(.13, .13, .42), Vector3(x, y, 0), STEEL, Vector3(0, 0, 45))
		_meshes[key] = _bake(out)
	var n := MeshInstance3D.new()
	n.mesh = _meshes[key]
	n.position = Vector3(c) + Vector3(.5, 0, .5)
	n.rotation.y = -world.face_at(c) * PI / 2
	if shape in THIN:
		n.rotation.y = PI / 2 if joins(c) == (N | S) else 0.0
	add_child(n)
	_welds[i] = n


func _kind(c: Vector3i) -> int:
	var b := world.block(c)
	if b == World.SITE:
		var i := World.idx(c.x, c.y, c.z)
		return jobs[sites[i]].cells[i] if sites.has(i) else World.AIR
	return b


func _redraw(i: int) -> void:
	var b := world.vox[i]
	var have: bool = _nodes.has(i)
	if World.shape_of[b] == NONE or World.is_old(b):
		if have:
			_nodes[i].queue_free()
			_nodes.erase(i)
	else:
		if not have:
			_nodes[i] = MeshInstance3D.new()
			add_child(_nodes[i])
		_dress(_nodes[i], i, b)
		_sag(i)
	if _plans.has(i) and sites.has(i):
		for n: MeshInstance3D in _plans[i]:
			_dress(n, i, jobs[sites[i]].cells[i])


func _dress(n: MeshInstance3D, i: int, b: int) -> void:
	var c := World.cell_of(i)
	n.position = Vector3(c) + Vector3(.5, 0, .5)
	n.rotation = Vector3.ZERO
	var s := World.shape_of[b]
	if s == NONE:
		n.mesh = Models.machine(b)
		n.rotation.y = -world.face_at(c) * PI / 2
		return
	var m := joins(c) if s in THIN else 0
	n.mesh = mesh(b, m, _kind(c + Vector3i.UP) if s in THIN else 0, world.block(c + Vector3i.DOWN) <= World.BEDROCK, (c.x * 7 + c.y * 3 + c.z * 5) % 3)
	if s not in THIN:
		n.rotation.y = -world.face_at(c) * PI / 2


## Battered pieces lean.
func _sag(i: int) -> void:
	if _nodes.has(i):
		var gone: float = 1.0 - wear.get(i, 100) / 100.0
		_nodes[i].rotation.z = gone * .09 * (1 if i % 2 else -1)
		_nodes[i].rotation.x = gone * .07 * (1 if i % 3 else -1)


func set_wear(i: int, pct: int) -> void:
	if pct >= 100:
		wear.erase(i)
	else:
		wear[i] = pct
	_sag(i)


## Settles into place: something was just finished or upgraded.
func pop(i: int) -> void:
	_redraw(i)
	if _nodes.has(i):
		var n: Node3D = _nodes[i]
		n.scale = Vector3(1.06, .9, 1.06)
		n.create_tween().tween_property(n, "scale", Vector3.ONE, .3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# --- Building sites -------------------------------------------------------------

func open_site(cells: PackedInt32Array, blocks: PackedByteArray, face: int, need: int, done := 0) -> void:
	var id := cells[0]
	var job := {cells = {}, face = face, need = need, done = done}
	jobs[id] = job
	for n in cells.size():
		var i := cells[n]
		job.cells[i] = blocks[n]
		sites[i] = id
		var plan_node := MeshInstance3D.new()
		plan_node.material_override = tint(Color(.45, .75, 1, .3))
		plan_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var built_node := MeshInstance3D.new()
		add_child(plan_node)
		add_child(built_node)
		_plans[i] = [plan_node, built_node]
		world.touched[i] = true
	work(id, done)


func work(id: int, done: int) -> void:
	if not jobs.has(id):
		return
	var job: Dictionary = jobs[id]
	job.done = done
	for i: int in job.cells:
		var n: MeshInstance3D = _plans[i][1]
		var part := maxf(.02, float(done) / job.need)
		n.visible = done > 0
		n.create_tween().tween_property(n, "scale", Vector3(1, part, 1), .15).from(Vector3(1.05, part * .8, 1.05)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One cell of a site is finished or gone.
func close_site(i: int) -> void:
	if not sites.has(i):
		return
	var id: int = sites[i]
	sites.erase(i)
	jobs[id].cells.erase(i)
	if jobs[id].cells.is_empty():
		jobs.erase(id)
	for n: Node in _plans[i]:
		n.queue_free()
	_plans.erase(i)
	world.touched[i] = true


func pack() -> Dictionary:
	var open := []
	for job: Dictionary in jobs.values():
		open.append([PackedInt32Array(job.cells.keys()), PackedByteArray(job.cells.values()), job.face, job.need, job.done])
	return {face = world.face, wear = wear, sites = open, welds = world.welds, machines = PackedInt32Array(Game.inst.power.machines.keys())}


func unpack(d: Dictionary) -> void:
	for s: Array in d.get("sites", []):
		open_site(s[0], s[1], s[2], s[3], s[4])
	wear = d.get("wear", {})
	for i: int in world.welds:
		set_weld(i, true)


# --- Preview --------------------------------------------------------------------

## Shows where the held piece would go. mood: 0 cannot go there, 1 would fall, 2 fine. An empty plan hides it.
func preview(p: Dictionary, face: int, mood: int) -> void:
	var key := str(p.get("cells", ""), p.get("blocks", ""), face, mood)
	if key == _ghost_key:
		return
	_ghost_key = key
	var cells: PackedInt32Array = p.get("cells", PackedInt32Array())
	while _ghosts.size() < cells.size():
		var n := MeshInstance3D.new()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_ghosts.append(n)
	var kinds := {}
	for k in cells.size():
		kinds[World.cell_of(cells[k])] = p.blocks[k]
	var look := func(c: Vector3i) -> int: return kinds.get(c, _kind(c))
	for k in _ghosts.size():
		var n := _ghosts[k]
		n.visible = k < cells.size()
		if not n.visible:
			continue
		var c := World.cell_of(cells[k])
		var b := p.blocks[k] as int
		var s := World.shape_of[b]
		n.position = Vector3(c) + Vector3(.5, .01, .5)
		n.rotation.y = 0.0 if s in THIN else -face * PI / 2
		n.material_override = tint([Color(.9, .25, .2, .35), Color(.9, .65, .12, .35), Color(.4, .85, .5, .35)][mood])
		if s == NONE:
			n.mesh = Models.machine(b)
			continue
		var m := joins_at(world, c, look) if s in THIN else 0
		if s in THIN and cells.size() == 1 and m == (E | W):
			m = E | W if face % 2 == 0 else N | S
		n.mesh = mesh(b, m, look.call(c + Vector3i.UP) if s in THIN else 0, true, 0)


static func tint(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = Color(c, 1)
		m.emission_energy_multiplier = .12
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_mats[key] = m
	return _mats[key]


# --- Models ---------------------------------------------------------------------

static func mat(key: String) -> Material:
	if key == "flat":
		return Models.human_mat()
	if not _mats.has(key):
		match key:
			"brick": _mats[key] = Looks.brick()
			"plating": _mats[key] = Looks.plating()
			"firewall": _mats[key] = Looks.firewall()
			"concrete": _mats[key] = Looks.concrete()
	return _mats[key]


## A whole piece as one mesh, for icons.
static func portrait(item: int) -> ArrayMesh:
	var key := "portrait%d" % item
	if not _meshes.has(key):
		var info: Dictionary = Builds.LIST[item]
		var parts := []
		var piece: Array = info.piece if info.piece else [[Vector3i.ZERO, info.block]]
		var spots := {}
		for p: Array in piece:
			spots[p[0]] = p[1]
		for p: Array in piece:
			for part: Array in _parts(p[1], E | W, spots.get(p[0] + Vector3i.UP, 0), false, absi(p[0].x + p[0].y) % 3):
				var at: Transform3D = part[2]
				at.origin += Vector3(p[0].x, p[0].y, -p[0].z)
				parts.append([part[0], part[1], at, part[3]])
		_meshes[key] = _bake(parts)
	return _meshes[key]


static func mesh(b: int, m: int, above: int, grounded: bool, look: int) -> ArrayMesh:
	var capped := above == 0 or World.shape_of[above] not in THIN
	var key := b + (m << 8) + (int(capped) << 12) + (int(grounded) << 13) + (look << 14)
	if not _meshes.has(key):
		_meshes[key] = _bake(_parts(b, m, 0 if capped else World.PLANK, grounded, look))
	return _meshes[key]


## Parts are [material, mesh, transform, color].
static func _parts(b: int, m: int, above: int, grounded: bool, look: int) -> Array:
	var out := []
	var tier := World.tier_of[b] - 1
	var rng := RandomNumberGenerator.new()
	rng.seed = b * 131 + look * 17 + m
	match World.shape_of[b]:
		WALL, PORT, HALF:
			for r: Array in _runs(m):
				var run := []
				if World.shape_of[b] == HALF:
					_low(run, tier, r[1], r[2], -.3 if grounded else 0.0, rng)
				else:
					_panel(run, tier, r[1], r[2], World.shape_of[b] == PORT, above == 0, -.3 if grounded else 0.0, rng)
				var turn := Transform3D(Basis(Vector3.UP, r[0]), Vector3.ZERO)
				for p: Array in run:
					out.append([p[0], p[1], turn * (p[2] as Transform3D), p[3]])
		RAMP: _ramp(out, tier, rng)
		STAIR: _stairs(out, tier, rng)
		FLOOR: _floor(out, tier, rng)
		PILLAR: _pillar(out, tier, -.35 if grounded else 0.0, rng)
		BEAM: _beam(out, tier)
		ROOF: _roof(out, rng)
		DECK: _deck(out, tier, -.3 if grounded else 0.0, rng)
		POST:
			_cyl(out, .17, .12, Vector3(0, .02, 0), Color("8b877d"))
			_cyl(out, .115, 1.15, Vector3(0, .3, 0), Color("d9a81e"), Vector3(0, 0, rng.randf_range(-3, 3)))
			for y: float in [.42, .68]:
				_cyl(out, .12, .1, Vector3(0, y, 0), Color("26262a"))
			_ball(out, Vector3(.23, .16, .23), Vector3(0, .87, 0), Color("d9a81e"))
		HOG:
			for d: Vector3 in [Vector3(1, .95, .55), Vector3(-1, .95, .55), Vector3(0, .95, -1.1)]:
				var along := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < .9 else Vector3.RIGHT)
				for flange: Array in [[Vector3(.17, .035, 1.35), .07], [Vector3(.17, .035, 1.35), -.07], [Vector3(.035, .14, 1.35), 0.0]]:
					_add(out, "flat", _boxmesh(flange[0]), Transform3D(along, Vector3(0, .46, 0) + along.y * flange[1]), Color("6b4a38") if flange[1] == 0.0 else Color("7d5a42"))
			_box(out, "flat", Vector3(.26, .2, .26), Vector3(0, .46, 0), Color("4c3a30"), Vector3(0, 20, 0))
		JERSEY:
			_add(out, "concrete", _extrude(PackedVector2Array([Vector2(-.3, -.2), Vector2(-.3, .1), Vector2(-.13, .36), Vector2(-.09, .85), Vector2(.09, .85), Vector2(.13, .36), Vector2(.3, .1), Vector2(.3, -.2)]), .485), Transform3D.IDENTITY, Color.WHITE)
			for side: float in [-1, 1]:
				_box(out, "flat", Vector3(.3, .09, .01), Vector3(rng.randf_range(-.15, .15), .66, side * .113), Color("c98a1e"), Vector3(side * -4, 0, 0))
				_box(out, "flat", Vector3(.02, .14, .05), Vector3(side * .47, .5, 0), Color("6b4a38"))
		BAGS:
			for row in 3:
				var n := 3 - int(row == 1)
				for k in n:
					var x := (k - (n - 1) * .5) * .36
					var c := Color("a08a5e").darkened(rng.randf() * .2)
					_ball(out, Vector3(.42, .29, .46 - row * .05), Vector3(x + rng.randf_range(-.02, .02), .1 + row * .24, rng.randf_range(-.03, .03)), c, Vector3(0, rng.randf_range(-9, 9), rng.randf_range(-4, 4)))
			_box(out, "flat", Vector3(.95, .3, .36), Vector3(0, 0, 0), Color("7d6a48")) # packed dirt between them
	return out


## A straight run of wall along x.
static func _panel(out: Array, tier: int, x0: float, x1: float, slit: bool, top: bool, foot: float, rng: RandomNumberGenerator) -> void:
	var w := x1 - x0
	var mid := (x0 + x1) * .5
	var low := .35 if slit else 1.0
	match tier:
		0: # planks, doors and whatever was in the shed
			const WOODS: Array[Color] = [Color("93754c"), Color("7d6140"), Color("a68a5e"), Color("6a5a48"), Color("8a8272"), Color("5f7468")]
			var n := maxi(1, roundi(w / .19))
			for k in n:
				var x := x0 + (k + .5) * w / n
				var tall := low - foot + (rng.randf_range(-.07, .16) if top and not slit else 0.0)
				_box(out, "flat", Vector3(w / n * rng.randf_range(.86, 1.0), tall, .05), Vector3(x, foot + tall * .5, (.04 if k % 2 else -.03) + rng.randf_range(-.01, .01)),
					WOODS[rng.randi() % 6].darkened(rng.randf() * .18), Vector3(0, rng.randf_range(-3, 3), rng.randf_range(-2.5, 2.5) if top else rng.randf_range(-1, 1)))
			for y: float in ([.16] if slit else [.24, .74]):
				_box(out, "flat", Vector3(w, .11, .06), Vector3(mid, y + rng.randf_range(-.03, .03), .105), Color("6a5136"), Vector3(0, 0, rng.randf_range(-3, 3)))
				for k in maxi(1, int(w * 3)):
					_box(out, "flat", Vector3(.025, .025, .02), Vector3(x0 + (k + .5) * w / maxi(1, int(w * 3)), y, .142), Color("9a9a9e"))
			if not slit and w > .8:
				match rng.randi() % 3:
					0: _box(out, "flat", Vector3(.95, .1, .05), Vector3(mid, .5, .15), Color("a68a5e"), Vector3(0, 0, 38)) # a brace
					1: # half a door
						_box(out, "flat", Vector3(.62, .78, .05), Vector3(mid + .05, .42, -.1), Color("7d8f8a"), Vector3(0, 0, 5))
						_box(out, "flat", Vector3(.42, .26, .02), Vector3(mid + .05, .6, -.13), Color("657873"), Vector3(0, 0, 5))
						_ball(out, Vector3(.07, .07, .07), Vector3(mid + .28, .38, -.15), Color("c9a227"))
					2: # a road sign
						_cyl(out, .24, .025, Vector3(mid, .55, -.1), Color("a3302a"), Vector3(90, 0, 0))
						_box(out, "flat", Vector3(.3, .08, .01), Vector3(mid, .55, -.118), Color("e8e4d8"), Vector3(0, 0, 8))
			if slit:
				_box(out, "flat", Vector3(w, .2, .06), Vector3(mid, .92, .02), Color("7d6140"), Vector3(0, 0, rng.randf_range(-2, 2)))
				for x: float in [x0 + .05, x1 - .05]:
					_box(out, "flat", Vector3(.1, 1, .1), Vector3(x, .5, .05), Color("6a5136"))
		1, 3:
			var skin := "brick" if tier == 1 else "firewall"
			var deep := THICK if tier == 1 else THICK + .04
			_box(out, skin, Vector3(w, low - foot, deep), Vector3(mid, (low + foot) * .5, 0))
			if slit:
				_box(out, skin, Vector3(w, .15, deep), Vector3(mid, .925, 0))
				for x: float in [x0 + .07, x1 - .07]:
					_box(out, skin, Vector3(.14, .5, deep), Vector3(x, .6, 0))
				_box(out, "concrete", Vector3(w, .05, deep + .1), Vector3(mid, .36, 0))
			if top:
				_box(out, "concrete", Vector3(w, .09, deep + .1), Vector3(mid, 1.0, 0))
				if tier == 3: # exhaust along the top
					for k in maxi(1, int(w * 3)):
						_box(out, "flat", Vector3(.16, .1, .2), Vector3(x0 + (k + .5) * w / maxi(1, int(w * 3)), 1.08, 0), Color("3a3634"))
			elif tier == 1: # proud bricks break up the face
				for k in 3:
					_box(out, skin, Vector3(.2, .065, deep + .05), Vector3(rng.randf_range(x0 + .1, x1 - .1), rng.randf_range(.1, low - .1), 0))
		2: # car doors bolted to a steel frame
			for x: float in [x0 + .04, x1 - .04]:
				_box(out, "flat", Vector3(.08, 1.0 - foot, .2), Vector3(x, (1 + foot) * .5, 0), Color("4c5054"))
			_box(out, "plating", Vector3(w, low - foot, .1), Vector3(mid, (low + foot) * .5, .02))
			var paint: Color = [Color("4f7a80"), Color("a8563a"), Color("c9bd94")][rng.randi() % 3]
			if slit:
				_box(out, "plating", Vector3(w, .16, .14), Vector3(mid, .92, 0))
				_box(out, "flat", Vector3(w * .8, .06, .05), Vector3(mid, .28, -.08), paint)
			elif w > .8:
				_box(out, "flat", Vector3(.82, .44, .09), Vector3(mid, .28, -.08), paint, Vector3(0, 0, rng.randf_range(-3, 3)))
				_box(out, "flat", Vector3(.7, .07, .05), Vector3(mid, .32, -.13), paint.darkened(.3))
				_box(out, "flat", Vector3(.14, .03, .03), Vector3(mid + .26, .44, -.135), Color("c9ccd2"))
				for side: Array in [[Vector3(.66, .05, .06), Vector3(0, .88, 0)], [Vector3(.05, .38, .06), Vector3(-.36, .7, 0)], [Vector3(.05, .38, .06), Vector3(.33, .7, 0)]]:
					_box(out, "flat", side[0], Vector3(mid, 0, -.08) + side[1], paint)
				_box(out, "flat", Vector3(.66, .36, .02), Vector3(mid, .69, -.06), Color("1e262c"))
			if top:
				_box(out, "flat", Vector3(w, .08, .24), Vector3(mid, 1.0, 0), Color("4c5054"))


		4: # poured concrete, with the marks of the boards it was poured between
			_box(out, "concrete", Vector3(w, low - foot, THICK + .08), Vector3(mid, (low + foot) * .5, 0))
			for x: float in ([x0 + .04, x1 - .04] if w > .8 else [mid]):
				_box(out, "concrete", Vector3(.08, low - foot, THICK + .16), Vector3(x, (low + foot) * .5, 0))
			if slit:
				_box(out, "concrete", Vector3(w, .15, THICK + .08), Vector3(mid, .925, 0))
				for x: float in [x0 + .09, x1 - .09]:
					_box(out, "concrete", Vector3(.18, .5, THICK + .08), Vector3(x, .6, 0))
			if top:
				_box(out, "concrete", Vector3(w, .12, THICK + .2), Vector3(mid, 1.0, 0))
				for k in maxi(1, int(w * 3)): # rebar
					_box(out, "flat", Vector3(.03, rng.randf_range(.1, .28), .03), Vector3(x0 + (k + .5) * w / maxi(1, int(w * 3)), 1.14, .1 if k % 2 else -.1), Color("7a4a30"), Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-14, 14)))


## Waist-high: battlements, balconies, window sills.
static func _low(out: Array, tier: int, x0: float, x1: float, foot: float, rng: RandomNumberGenerator) -> void:
	var w := x1 - x0
	var mid := (x0 + x1) * .5
	if tier == 0:
		for k in maxi(1, roundi(w / .24)):
			_box(out, "flat", Vector3(.16, .46 - foot, .05), Vector3(x0 + (k + .5) * w / maxi(1, roundi(w / .24)), (.46 + foot) * .5, 0), Color("93754c").darkened(rng.randf() * .25), Vector3(0, 0, rng.randf_range(-3, 3)))
		_box(out, "flat", Vector3(w, .08, .2), Vector3(mid, .48, 0), Color("6a5136"))
		return
	_box(out, ["", "brick", "plating", "firewall", "concrete"][tier], Vector3(w, .44 - foot, THICK), Vector3(mid, (.44 + foot) * .5, 0))
	_box(out, "flat" if tier == 2 else "concrete", Vector3(w, .09, THICK + .1), Vector3(mid, .47, 0), Color("4c5054") if tier == 2 else Color.WHITE)


## Shingles on battens, climbing toward -z.
static func _roof(out: Array, rng: RandomNumberGenerator) -> void:
	for x: float in [-.35, .35]:
		_box(out, "flat", Vector3(.08, .1, 1.41), Vector3(x, .44, 0), Color("6a5136"), Vector3(45, 0, 0))
	for k in 5:
		for j in 4:
			_box(out, "flat", Vector3(.27, .035, .34), Vector3(-.375 + j * .25, .13 + k * .2, .41 - k * .2), Color("5b4a42").darkened(rng.randf() * .3), Vector3(41, rng.randf_range(-2, 2), 0))


## Climbs toward -z.
static func _ramp(out: Array, tier: int, rng: RandomNumberGenerator) -> void:
	if tier == 0:
		for k in 5:
			_box(out, "flat", Vector3(.19, .05, 1.44), Vector3((k - 2) * .2, .475, 0), Color("93754c").darkened(rng.randf() * .25), Vector3(45, 0, 0))
		for k in 4:
			_box(out, "flat", Vector3(.9, .035, .05), Vector3(0, .15 + k * .25, .36 - k * .25), Color("6a5136"), Vector3(45, 0, 0))
		for x: float in [-.44, .44]:
			_box(out, "flat", Vector3(.08, 1.2, .08), Vector3(x, .3, -.44), Color("6a5136"))
			_box(out, "flat", Vector3(.07, .75, .07), Vector3(x, .1, -.05), Color("6a5136"))
			_box(out, "flat", Vector3(.06, .1, .95), Vector3(x, .16, -.02), Color("7d6140"))
		return
	var skin: String = ["", "brick", "plating", "firewall", "concrete"][tier]
	var wedge := PackedVector2Array([Vector2(.5, -.3), Vector2(.5, -.02), Vector2(-.5, .98), Vector2(-.5, -.3)])
	_add(out, skin, _extrude(wedge, .5), Transform3D.IDENTITY, Color.WHITE)
	_box(out, "concrete" if tier != 2 else "flat", Vector3(.98, .05, 1.41), Vector3(0, .48, 0), Color("5b6066") if tier == 2 else Color.WHITE, Vector3(45, 0, 0))
	for k in 4:
		_box(out, "flat", Vector3(.8, .03, .05), Vector3(0, .16 + k * .25, .375 - k * .25), Color("c98a1e") if tier == 2 else Color("57544c"), Vector3(45, 0, 0))


static func _stairs(out: Array, tier: int, rng: RandomNumberGenerator) -> void:
	var skin: String = ["flat", "brick", "plating", "firewall", "concrete"][tier]
	for k in 4:
		var h := .25 * (k + 1)
		var z := .375 - k * .25
		if tier == 0:
			_box(out, "flat", Vector3(.98, .06, .29), Vector3(0, h - .03, z), Color("a68a5e").darkened(rng.randf() * .2), Vector3(0, rng.randf_range(-1, 1), 0))
			for x: float in [-.42, .42]:
				_box(out, "flat", Vector3(.07, h, .07), Vector3(x, h * .5 - .03, z), Color("6a5136"))
		else:
			_box(out, skin, Vector3(1, h + .2, .25), Vector3(0, h * .5 - .1, z))
			_box(out, "concrete" if tier != 2 else "flat", Vector3(1.0, .04, .28), Vector3(0, h - .01, z + .01), Color("5b6066") if tier == 2 else Color.WHITE)
	if tier == 0:
		for x: float in [-.47, .47]:
			_box(out, "flat", Vector3(.05, .16, 1.36), Vector3(x, .42, 0), Color("7d6140"), Vector3(45, 0, 0))


static func _floor(out: Array, tier: int, rng: RandomNumberGenerator) -> void:
	if tier == 0:
		for k in 5:
			_box(out, "flat", Vector3(.19, .06, 1.0), Vector3((k - 2) * .2, .965, 0), Color("93754c").darkened(rng.randf() * .28), Vector3(0, rng.randf_range(-.8, .8), 0))
		for z: float in [-.3, .3]:
			_box(out, "flat", Vector3(1, .08, .08), Vector3(0, .9, z), Color("6a5136"))
		return
	_box(out, ["", "concrete", "plating", "firewall", "concrete"][tier], Vector3(1, .14, 1), Vector3(0, .93, 0))
	if tier == 2:
		for x: float in [-.35, .35]:
			_box(out, "flat", Vector3(.06, .07, 1), Vector3(x, .84, 0), Color("4c5054"))


static func _pillar(out: Array, tier: int, foot: float, rng: RandomNumberGenerator) -> void:
	if tier == 0: # a lashed trunk
		_cyl(out, .14, 1.0 - foot, Vector3(0, (1 + foot) * .5, 0), Color("7d6140").darkened(rng.randf() * .15), Vector3(0, rng.randf() * 90, 0))
		for y: float in [.06, .94]:
			_cyl(out, .16, .07, Vector3(0, y, 0), Color("b5a27a"))
	elif tier == 4:
		_box(out, "concrete", Vector3(.42, 1.0 - foot, .42), Vector3(0, (1 + foot) * .5, 0))
	else: # an I-beam on end
		for z: float in [-.13, .13]:
			_box(out, "flat", Vector3(.28, 1.0 - foot, .035), Vector3(0, (1 + foot) * .5, z), Color("8a4a34"))
		_box(out, "flat", Vector3(.04, 1.0 - foot, .25), Vector3(0, (1 + foot) * .5, 0), Color("753d2b"))
		_box(out, "flat", Vector3(.34, .04, .34), Vector3(0, .98, 0), Color("5b6066"))
	if foot < 0:
		_box(out, "concrete", Vector3(.5, .24, .5), Vector3(0, -.06, 0))


static func _beam(out: Array, tier: int) -> void:
	if tier == 0:
		_box(out, "flat", Vector3(.24, .28, 1.0), Vector3(0, .86, 0), Color("7d6140"))
		_box(out, "flat", Vector3(.26, .3, .06), Vector3(0, .86, .47), Color("b5a27a"))
		return
	for y: float in [.72, .98]:
		_box(out, "flat", Vector3(.28, .035, 1.0), Vector3(0, y, 0), Color("8a4a34"))
	_box(out, "flat", Vector3(.04, .25, 1.0), Vector3(0, .85, 0), Color("753d2b"))


static func _deck(out: Array, tier: int, foot: float, rng: RandomNumberGenerator) -> void:
	var skin: String = ["flat", "brick", "plating", "firewall", "concrete"][tier]
	var leg := .1 if tier == 0 else .26
	for x: float in [-.5 + leg * .5, .5 - leg * .5]:
		for z: float in [-.5 + leg * .5, .5 - leg * .5]:
			_box(out, skin, Vector3(leg, .9 - foot, leg), Vector3(x, (.9 + foot) * .5, z), Color("6a5136") if tier == 0 else Color.WHITE)
	if tier == 0:
		for k in 5:
			_box(out, "flat", Vector3(.19, .07, 1.0), Vector3((k - 2) * .2, .965, 0), Color("93754c").darkened(rng.randf() * .25), Vector3(0, rng.randf_range(-1, 1), 0))
		for side: float in [-.45, .45]:
			_box(out, "flat", Vector3(.05, .08, 1.25), Vector3(side, .46, 0), Color("7d6140"), Vector3(42 * signf(side), 0, 0))
			_box(out, "flat", Vector3(1.25, .08, .05), Vector3(0, .46, side), Color("7d6140"), Vector3(0, 0, 42 * signf(side)))
			_box(out, "flat", Vector3(.06, .1, 1.0), Vector3(side, .87, 0), Color("6a5136"))
			_box(out, "flat", Vector3(1.0, .1, .06), Vector3(0, .87, side), Color("6a5136"))
		return
	_box(out, "concrete" if tier != 2 else "plating", Vector3(1, .14, 1), Vector3(0, .93, 0))
	_box(out, skin, Vector3(.9, .9 - foot, .9), Vector3(0, (.9 + foot) * .5, 0))


static func _add(out: Array, material: String, m: Mesh, at: Transform3D, color: Color) -> void:
	out.append([material, m, at, color])


static func _boxmesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _box(out: Array, material: String, size: Vector3, pos: Vector3, color := Color.WHITE, rot := Vector3.ZERO) -> void:
	_add(out, material, _boxmesh(size), Transform3D(Basis.from_euler(rot * PI / 180.0), pos), color)


static func _cyl(out: Array, r: float, h: float, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 0
	_add(out, "flat", m, Transform3D(Basis.from_euler(rot * PI / 180.0), pos), color)


static func _ball(out: Array, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var m := SphereMesh.new()
	m.radius = .5
	m.height = 1
	m.radial_segments = 10
	m.rings = 5
	_add(out, "flat", m, Transform3D(Basis.from_euler(rot * PI / 180.0) * Basis.from_scale(size), pos), color)


## A convex outline in z and y, pulled along x to both sides.
static func _extrude(outline: PackedVector2Array, half: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := outline.size()
	var middle := Vector3.ZERO
	for p in outline:
		middle += Vector3(0, p.y, p.x) / n
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void: # clockwise seen from outside
		v.append_array([a, b, c] if (c - a).cross(b - a).dot((a + b + c) / 3 - middle) > 0 else [a, c, b])
	for k in n:
		var a := outline[k]
		var b := outline[(k + 1) % n]
		tri.call(Vector3(-half, a.y, a.x), Vector3(half, a.y, a.x), Vector3(half, b.y, b.x))
		tri.call(Vector3(-half, a.y, a.x), Vector3(half, b.y, b.x), Vector3(-half, b.y, b.x))
		if k > 0 and k < n - 1:
			for x: float in [-half, half]:
				tri.call(Vector3(x, outline[0].y, outline[0].x), Vector3(x, a.y, a.x), Vector3(x, b.y, b.x))
	var ids := PackedInt32Array(range(v.size()))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _bake(parts: Array) -> ArrayMesh:
	var verts := {}
	var norms := {}
	var cols := {}
	for p: Array in parts:
		var k: String = p[0]
		if not verts.has(k):
			verts[k] = PackedVector3Array()
			norms[k] = PackedVector3Array()
			cols[k] = PackedColorArray()
		var src: Array = (p[1] as Mesh).surface_get_arrays(0)
		var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var si: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		var at: Transform3D = p[2]
		for t in range(0, si.size(), 3):
			var a := at * sv[si[t]]
			var b := at * sv[si[t + 1]]
			var c := at * sv[si[t + 2]]
			var n := (c - a).cross(b - a).normalized()
			verts[k].append_array([a, b, c])
			norms[k].append_array([n, n, n])
			cols[k].append_array([p[3], p[3], p[3]])
	var m := ArrayMesh.new()
	for k: String in verts:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts[k]
		arr[Mesh.ARRAY_NORMAL] = norms[k]
		arr[Mesh.ARRAY_COLOR] = cols[k]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, mat(k))
	return m
