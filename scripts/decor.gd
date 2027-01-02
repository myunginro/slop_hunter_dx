class_name Decor
extends RefCounted
## Furniture, wrecks and landmarks left in the old world. Each stands on PROP cells, which slop and people bump into.
## Break any of its cells and the whole thing goes. Landmarks stand on SHELL cells, which cannot be broken.

## Cells taken up: across, up, along. Landmarks have none of their own.
const KINDS := {
	"car": Vector3i(2, 1, 4), "wreck": Vector3i(2, 1, 4), "van": Vector3i(2, 2, 5), "truck": Vector3i(3, 3, 8), "bus": Vector3i(3, 3, 10), "army": Vector3i(3, 2, 7),
	"desk": Vector3i(2, 1, 1), "shelf": Vector3i(2, 2, 1), "couch": Vector3i(2, 1, 1), "bed": Vector3i(1, 1, 2), "bunk": Vector3i(1, 2, 2), "table": Vector3i(2, 1, 1),
	"fridge": Vector3i(1, 2, 1), "locker": Vector3i(1, 2, 1), "rack": Vector3i(1, 2, 1), "arcade": Vector3i(1, 2, 1), "counter": Vector3i(3, 1, 1), "tv": Vector3i(1, 1, 1),
	"barrels": Vector3i(1, 1, 1), "crates": Vector3i(2, 2, 2), "container": Vector3i(3, 3, 6), "pump": Vector3i(1, 2, 1), "transformer": Vector3i(3, 3, 3), "turbine": Vector3i(4, 3, 4),
	"digger": Vector3i(3, 3, 5), "boat": Vector3i(2, 1, 5), "lamp": Vector3i(1, 3, 1), "billboard": Vector3i(1, 3, 1), "tent": Vector3i(3, 1, 3), "statue": Vector3i(2, 4, 2), "dish": Vector3i(3, 3, 3),
	"arch": Vector3i.ZERO, "cooler": Vector3i.ZERO, "chimney": Vector3i.ZERO, "crane": Vector3i.ZERO, "pylon": Vector3i.ZERO, "lake": Vector3i.ZERO, "river": Vector3i.ZERO,
}
const _B := Color("26262a")
const _S := Color("8b9098")
const _W := Color("d8d2c2")
const _WOOD := Color("7a5a3c")
const _GLASS := Color("2c3a42")
const _RUST := Color("7a4a30")
const _PAINT: Array[Color] = [Color("7f3a32"), Color("3d5a6c"), Color("8c8a80"), Color("5c6b4a"), Color("a08a4a"), Color("46484e")]
const SIGNS := ["YOUR ART HERE\n(FREE, FOREVER)", "WE READ YOUR BOOKS\nSO YOU DON'T HAVE TO", "DISRUPTING LUNCH", "HUMANS: 30% OFF", "TRUST US.\nIT'S A MODEL.", "NOW HIRING\n(NOBODY)"]

var items := [] # [kind, position, turn, variant]
var cells := [] # per item: the cells it stands on
var _owner := {} # cell -> item
var _nodes := {} # item -> node

static var _meshes := {}


func load_from(all: Array, where: Array) -> void:
	items = all
	cells = where
	_index()


func _index() -> void:
	for n in cells.size():
		for i: int in cells[n]:
			_owner[i] = n


## Puts one down if there is room, with its corner at c. turn is a quarter turn: 0 and 2 run along z.
func add(w: World, kind: String, c: Vector3i, turn := 0, look := 0) -> bool:
	var size: Vector3i = KINDS[kind]
	if turn % 2:
		size = Vector3i(size.z, size.y, size.x)
	var took := PackedInt32Array()
	for y in size.y:
		for z in size.z:
			for x in size.x:
				var q := c + Vector3i(x, y, z)
				if not World.inside(q) or w.block(q) != World.AIR or y == 0 and w.block(q + Vector3i.DOWN) == World.AIR:
					return false
				took.append(World.idx(q.x, q.y, q.z))
	for i in took:
		w.vox[i] = World.PROP
		w.den[i] = mini(w.den[i], 120)
	items.append([kind, Vector3(c) + Vector3(size.x * .5, 0, size.z * .5), turn, look])
	cells.append(took)
	return true


## Something big whose shape comes from its model alone.
func landmark(kind: String, at: Vector3, turn := 0, look := 0) -> void:
	items.append([kind, at, turn, look])
	cells.append(PackedInt32Array())


## Takes away whatever lost the floor it stood on.
func prune(w: World) -> void:
	var left := []
	var where := []
	for n in items.size():
		var held := true
		for i: int in cells[n]:
			held = held and w.vox[i] == World.PROP and w.vox[i - World.LAYER] != World.AIR
		if held:
			left.append(items[n])
			where.append(cells[n])
			continue
		for i: int in cells[n]:
			if w.vox[i] == World.PROP:
				w.vox[i] = World.AIR
	items = left
	cells = where


func show(w: World) -> void:
	_index()
	for n in items.size():
		var it: Array = items[n]
		var m := MeshInstance3D.new()
		m.mesh = mesh(it[0], it[3])
		m.position = it[1]
		m.rotation.y = -it[2] * PI / 2
		if KINDS[it[0]] != Vector3i.ZERO:
			m.visibility_range_end = 60.0 if KINDS[it[0]].x * KINDS[it[0]].z < 5 else 220.0
		if it[0] in ["lake", "river"]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if it[0] == "billboard":
			var t := Label3D.new()
			t.text = SIGNS[it[3] % SIGNS.size()]
			t.font_size = 90
			t.pixel_size = .0085
			t.modulate = Color("2a2a30")
			t.outline_size = 0
			t.position = Vector3(0, 6, .17)
			t.visibility_range_end = 160
			m.add_child(t)
		w.add_child(m)
		_nodes[n] = m


## Called when a PROP cell is emptied. Everyone's world does this the same way.
func smash(w: World, i: int) -> void:
	if not _owner.has(i):
		return
	var n: int = _owner[i]
	for j: int in cells[n]:
		_owner.erase(j)
		if w.vox[j] == World.PROP:
			w.vox[j] = World.AIR
			w.forget(j)
	cells[n] = PackedInt32Array()
	items[n][1].y = -50 # for whoever joins later
	if _nodes.has(n):
		_nodes[n].queue_free()
		_nodes.erase(n)


## Nothing left at all. For the sandbox, which starts over with every building.
func clear() -> void:
	for m: Node in _nodes.values():
		m.queue_free()
	_nodes.clear()
	_owner.clear()
	items = []
	cells = []


## What you get for breaking up the thing in this cell.
func scrap_in(i: int) -> String:
	if not _owner.has(i):
		return "scrap"
	return "wood" if items[_owner[i]][0] in ["desk", "shelf", "couch", "bed", "table", "counter", "crates", "tent", "boat"] else "scrap"


# --- Models -------------------------------------------------------------------

static func _b(out: Array, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	out.append(Models._box(size, pos, color, rot))


static func _c(out: Array, r: float, h: float, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	out.append(Models._cyl(r, h, pos, color, rot))


static func mesh(kind: String, look: int) -> Mesh:
	var key := "%s%d" % [kind, look]
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	match kind:
		"lake": m = _lake()
		"river": m = _river()
		"cooler": m = _cooler()
		_: m = Models.bake(_parts(kind, look), Models.human_mat(), true)
	_meshes[key] = m
	return m


static func _wheels(out: Array, x: float, zs: Array, r: float, flat := -1) -> void:
	for k in zs.size():
		for side: float in [-x, x]:
			if k != flat:
				_c(out, r, .26, Vector3(side, r, zs[k]), _B, Vector3(0, 0, 90))
				_c(out, r * .5, .28, Vector3(side, r, zs[k]), _S.darkened(.3), Vector3(0, 0, 90))


## Everything faces -z.
static func _parts(kind: String, look: int) -> Array:
	var p := []
	var paint := _PAINT[look % _PAINT.size()]
	match kind:
		"car", "wreck":
			var dead := kind == "wreck"
			if dead:
				paint = paint.lerp(_RUST, .7).darkened(.2)
			var drop := -.18 if dead else 0.0
			_b(p, Vector3(1.75, .5, 4.1), Vector3(0, .62 + drop, 0), paint)
			_b(p, Vector3(1.55, .46, 2.0), Vector3(0, 1.08 + drop, .25), paint.darkened(.08))
			_b(p, Vector3(1.6, .34, 1.7), Vector3(0, 1.1 + drop, .25), _GLASS)
			_b(p, Vector3(1.4, .05, 1.15), Vector3(0, 1.1 + drop, -1.35), _GLASS, Vector3(-35, 0, 0)) if not dead else _b(p, Vector3(1.5, .05, 1.2), Vector3(.1, 1.15 + drop, -1.3), paint.darkened(.2), Vector3(38, 4, 6))
			for side: float in [-.62, .62]:
				_b(p, Vector3(.34, .16, .06), Vector3(side, .7 + drop, -2.06), _W)
				_b(p, Vector3(.3, .14, .06), Vector3(side, .7 + drop, 2.06), Color("8a2a22"))
			_b(p, Vector3(1.8, .16, .12), Vector3(0, .42 + drop, -2.08), _S.darkened(.3))
			_wheels(p, .82, [-1.3, 1.3], .34, 0 if dead else -1)
		"van":
			_b(p, Vector3(1.9, 1.5, 3.7), Vector3(0, 1.25, .6), paint)
			_b(p, Vector3(1.85, .75, 1.3), Vector3(0, .85, -1.8), paint)
			_b(p, Vector3(1.6, .06, .95), Vector3(0, 1.55, -1.5), _GLASS, Vector3(-52, 0, 0))
			_b(p, Vector3(1.94, .5, 1.0), Vector3(0, 1.55, -.55), _GLASS)
			_b(p, Vector3(1.94, .22, 3.3), Vector3(0, 1.0, .7), _W)
			_wheels(p, .85, [-1.6, 1.7], .38)
		"truck":
			_b(p, Vector3(2.5, 2.3, 5.4), Vector3(0, 1.95, 1.1), _W.darkened(.15))
			for z in 8:
				_b(p, Vector3(2.56, 2.2, .06), Vector3(0, 1.95, -1.4 + z * .7), _W.darkened(.3))
			_b(p, Vector3(2.3, 1.7, 1.6), Vector3(0, 1.45, -2.9), paint)
			_b(p, Vector3(2.1, .7, .06), Vector3(0, 1.85, -3.72), _GLASS)
			_b(p, Vector3(2.34, .5, .8), Vector3(0, 1.85, -3.0), _GLASS)
			_b(p, Vector3(2.3, .3, .2), Vector3(0, .55, -3.8), _S.darkened(.3))
			_b(p, Vector3(1.0, .3, 7.4), Vector3(0, .65, 0), _B)
			_wheels(p, 1.05, [-2.9, 1.8, 2.8], .5)
		"bus":
			_b(p, Vector3(2.6, 2.0, 9.7), Vector3(0, 1.55, 0), Color("b8902a"))
			_b(p, Vector3(2.4, .2, 9.4), Vector3(0, 2.65, 0), Color("b8902a").darkened(.15))
			for z in 7:
				_b(p, Vector3(2.66, .7, .95), Vector3(0, 2.0, -3.6 + z * 1.25), _GLASS)
			_b(p, Vector3(2.3, 1.0, .06), Vector3(0, 1.95, -4.86), _GLASS)
			_b(p, Vector3(2.66, .12, 9.72), Vector3(0, 1.25, 0), _B)
			_wheels(p, 1.15, [-3.2, 3.0], .5)
		"army":
			_b(p, Vector3(2.4, .9, 6.6), Vector3(0, 1.0, 0), Color("4f5838"))
			_b(p, Vector3(2.3, 1.0, 1.7), Vector3(0, 1.9, -1.7), Color("5c6640"))
			_b(p, Vector3(2.0, .5, .06), Vector3(0, 2.1, -2.57), _GLASS)
			for k in 4: # canvas on hoops
				_b(p, Vector3(2.3, 1.15, .9), Vector3(0, 1.95, -.2 + k * .95), Color("6b6a48").darkened(.08 * (k % 2)))
			_wheels(p, 1.05, [-2.3, 1.2, 2.3], .5)
		"desk":
			_b(p, Vector3(1.8, .06, .8), Vector3(0, .74, 0), _WOOD)
			for x: float in [-.8, .8]:
				_b(p, Vector3(.08, .74, .74), Vector3(x, .37, 0), _WOOD.darkened(.2))
			_b(p, Vector3(.5, .42, .42), Vector3(-.3, .98, .1), Color("b8b098")) # a proper monitor
			_b(p, Vector3(.38, .3, .02), Vector3(-.3, 1.0, -.12), Color("1e2a24"))
			_b(p, Vector3(.5, .03, .18), Vector3(-.3, .79, -.26), _W)
			_b(p, Vector3(.24, .12, .3), Vector3(.5, .82, 0), _W, Vector3(0, 20, 0))
		"shelf":
			for x: float in [-.92, .92]:
				_b(p, Vector3(.06, 1.9, .5), Vector3(x, .95, 0), _S.darkened(.25))
			for k in 4:
				_b(p, Vector3(1.84, .05, .5), Vector3(0, .15 + k * .55, 0), _S)
				for j in 5:
					if (k * 5 + j * 3 + look) % 4:
						_b(p, Vector3(.26, .2 + .04 * ((j + k) % 4), .3), Vector3(-.72 + j * .36, .3 + k * .55, 0), _PAINT[(j + k + look) % 6].lightened(.15))
		"couch":
			_b(p, Vector3(1.9, .42, .85), Vector3(0, .25, 0), paint)
			_b(p, Vector3(1.9, .5, .24), Vector3(0, .65, .34), paint.darkened(.1))
			for x: float in [-.87, .87]:
				_b(p, Vector3(.2, .62, .85), Vector3(x, .32, 0), paint.darkened(.15))
		"bed":
			_b(p, Vector3(.95, .3, 1.95), Vector3(0, .22, 0), _WOOD)
			_b(p, Vector3(.9, .18, 1.9), Vector3(0, .45, 0), _W)
			_b(p, Vector3(.92, .1, 1.2), Vector3(0, .53, -.34), paint)
			_b(p, Vector3(.6, .12, .35), Vector3(0, .58, .7), Color.WHITE)
			_b(p, Vector3(.95, .8, .08), Vector3(0, .5, .97), _WOOD.darkened(.15))
		"bunk":
			for x: float in [-.44, .44]:
				for z: float in [-.94, .94]:
					_b(p, Vector3(.07, 1.8, .07), Vector3(x, .9, z), _S.darkened(.35))
			for y: float in [.4, 1.3]:
				_b(p, Vector3(.9, .16, 1.9), Vector3(0, y, 0), Color("6b6a55"))
				_b(p, Vector3(.55, .1, .3), Vector3(0, y + .12, .7), _W)
		"table":
			_b(p, Vector3(1.7, .07, .9), Vector3(0, .74, 0), _WOOD)
			for x: float in [-.75, .75]:
				for z: float in [-.36, .36]:
					_b(p, Vector3(.07, .72, .07), Vector3(x, .36, z), _WOOD.darkened(.2))
			_c(p, .13, .02, Vector3(.3, .79, .1), _W)
			_b(p, Vector3(.42, .02, .42), Vector3(-.3, .79, 0), Color("6a3a30")) # a board game, mid-move
			_b(p, Vector3(.38, .025, .38), Vector3(-.3, .792, 0), Color("c8b88a"))
		"fridge":
			_b(p, Vector3(.85, 1.85, .8), Vector3(0, .93, 0), _W)
			_b(p, Vector3(.86, .02, .82), Vector3(0, 1.25, 0), _B)
			_b(p, Vector3(.05, .4, .05), Vector3(-.3, .95, -.42), _S)
			_b(p, Vector3(.14, .18, .01), Vector3(.12, 1.5, -.41), Color("c8a838"), Vector3(0, 0, 6))
		"locker":
			_b(p, Vector3(.9, 1.9, .5), Vector3(0, .95, 0), Color("5c6b60"))
			_b(p, Vector3(.02, 1.8, .02), Vector3(0, .95, -.25), _B)
			for x: float in [-.22, .22]:
				for k in 3:
					_b(p, Vector3(.24, .02, .02), Vector3(x, 1.5 + k * .08, -.255), _B)
		"rack":
			_b(p, Vector3(.8, 1.95, .8), Vector3(0, .98, 0), _B)
			for k in 7:
				_b(p, Vector3(.7, .18, .03), Vector3(0, .25 + k * .25, -.41), Color("3a3e46"))
				_b(p, Vector3(.05, .05, .02), Vector3(.27, .25 + k * .25, -.43), [Color("6fd66a"), Color("ffb04a")][(k + look) % 2])
		"arcade":
			_b(p, Vector3(.8, 1.1, .75), Vector3(0, .55, 0), paint)
			_b(p, Vector3(.8, .9, .45), Vector3(0, 1.5, .15), paint)
			_b(p, Vector3(.62, .5, .03), Vector3(0, 1.4, -.1), Color("5a8a9a"), Vector3(-12, 0, 0))
			_b(p, Vector3(.76, .05, .4), Vector3(0, 1.08, -.25), _B, Vector3(8, 0, 0))
			_c(p, .03, .14, Vector3(-.18, 1.18, -.28), Color("a3302a"))
			_b(p, Vector3(.8, .2, .2), Vector3(0, 1.87, 0), Color("d8b04a"))
		"counter":
			_b(p, Vector3(2.9, .9, .7), Vector3(0, .45, 0), _WOOD)
			_b(p, Vector3(3.0, .07, .85), Vector3(0, .93, 0), _W)
			_b(p, Vector3(.4, .3, .4), Vector3(.9, 1.1, 0), _S.darkened(.3))
			_b(p, Vector3(.35, .2, .05), Vector3(.9, 1.3, .12), _B, Vector3(-20, 0, 0))
		"tv":
			_b(p, Vector3(.9, .4, .5), Vector3(0, .2, 0), _WOOD)
			_b(p, Vector3(.74, .56, .5), Vector3(0, .7, 0), _B)
			_b(p, Vector3(.56, .42, .02), Vector3(-.05, .7, -.26), Color("38443f"))
			_c(p, .01, .5, Vector3(-.1, 1.2, 0), _S, Vector3(0, 0, 25))
			_c(p, .01, .5, Vector3(.1, 1.2, 0), _S, Vector3(0, 0, -25))
		"barrels":
			for k in 3:
				var a := TAU * k / 3 + look
				var at := Vector3(cos(a) * .27, .45, sin(a) * .27)
				_c(p, .24, .88, at, [paint, _RUST, Color("3f5a6a")][k])
				_c(p, .25, .04, at + Vector3.UP * .15, _B)
		"crates":
			_b(p, Vector3(.95, .95, .95), Vector3(-.48, .48, .45), _WOOD)
			_b(p, Vector3(.9, .9, .9), Vector3(.5, .45, -.4), _WOOD.lightened(.1), Vector3(0, 12, 0))
			_b(p, Vector3(.85, .85, .85), Vector3(-.3, 1.38, .3), _WOOD.darkened(.1), Vector3(0, 25, 0))
			_b(p, Vector3(.9, .5, .9), Vector3(.5, .25, .5), Color("5c6640"))
			_b(p, Vector3(.98, .1, .98), Vector3(-.48, .8, .45), _WOOD.darkened(.3))
		"container":
			_b(p, Vector3(2.5, 2.6, 5.9), Vector3(0, 1.35, 0), paint)
			for k in 12:
				_b(p, Vector3(2.58, 2.3, .16), Vector3(0, 1.35, -2.7 + k * .49), paint.darkened(.14))
			for x: float in [-.3, .3]:
				_c(p, .03, 2.4, Vector3(x, 1.35, -3.0), _S)
		"pump":
			_b(p, Vector3(.8, 1.5, .5), Vector3(0, .85, 0), Color("a3302a"))
			_b(p, Vector3(.9, .15, .7), Vector3(0, .07, 0), _S)
			_b(p, Vector3(.55, .4, .02), Vector3(0, 1.25, -.26), _W)
			_b(p, Vector3(.8, .3, .4), Vector3(0, 1.75, 0), _W)
			_b(p, Vector3(.08, .3, .12), Vector3(.45, 1.0, 0), _B)
		"transformer":
			_b(p, Vector3(1.9, 1.7, 1.5), Vector3(0, 1.1, 0), Color("6d7a70"))
			_b(p, Vector3(2.6, .25, 2.4), Vector3(0, .12, 0), _S)
			for k in 7:
				_b(p, Vector3(.06, 1.4, .5), Vector3(-.8 + k * .27, 1.1, -.95), Color("5c685f"))
			for x: float in [-.6, 0, .6]:
				for k in 4:
					_c(p, .13 - k * .015, .1, Vector3(x, 2.05 + k * .17, 0), Color("7a4434"))
				_c(p, .03, .9, Vector3(x, 2.4, 0), _S)
		"turbine":
			_c(p, 1.7, 1.2, Vector3(0, .6, 0), Color("3f6a5a"))
			_c(p, 1.3, .7, Vector3(0, 1.5, 0), Color("4a7a68"))
			_c(p, .4, 1.1, Vector3(0, 2.2, 0), _S)
			_c(p, 1.9, .12, Vector3(0, .1, 0), Color("c9a227"))
			for k in 10:
				_b(p, Vector3(.16, .9, .2), Vector3(cos(TAU * k / 10) * 1.72, .6, sin(TAU * k / 10) * 1.72), Color("34574a"), Vector3(0, -36.0 * k, 0))
		"digger":
			for x: float in [-1.0, 1.0]:
				_b(p, Vector3(.55, .8, 3.6), Vector3(x, .42, .4), _B)
			_b(p, Vector3(2.3, 1.0, 2.5), Vector3(0, 1.4, .7), Color("b88a24"))
			_b(p, Vector3(1.0, 1.2, 1.2), Vector3(-.6, 2.2, 0), _GLASS)
			_b(p, Vector3(1.06, .08, 1.26), Vector3(-.6, 2.85, 0), Color("b88a24"))
			_b(p, Vector3(.35, .4, 2.6), Vector3(.45, 2.5, -1.2), Color("b88a24"), Vector3(28, 0, 0))
			_b(p, Vector3(.28, .3, 2.2), Vector3(.45, 2.1, -2.6), Color("a07a20"), Vector3(-58, 0, 0))
			_b(p, Vector3(.9, .6, .6), Vector3(.45, 1.1, -3.1), _S.darkened(.4), Vector3(-20, 0, 0))
		"boat":
			_b(p, Vector3(1.5, .4, 3.4), Vector3(0, .3, .4), _WOOD)
			_b(p, Vector3(1.05, .38, 1.05), Vector3(0, .31, -1.3), _WOOD, Vector3(0, 45, 0))
			_b(p, Vector3(1.25, .1, 3.0), Vector3(0, .48, .4), _WOOD.darkened(.4))
			for z: float in [-.4, .9]:
				_b(p, Vector3(1.5, .06, .3), Vector3(0, .58, z), _WOOD.lightened(.15))
		"lamp":
			_c(p, .07, 5.2, Vector3(0, 2.6, 0), _S.darkened(.4))
			_b(p, Vector3(.1, .08, 1.3), Vector3(0, 5.15, -.6), _S.darkened(.4))
			_b(p, Vector3(.28, .1, .5), Vector3(0, 5.1, -1.2), _W)
		"billboard":
			_c(p, .2, 4.4, Vector3(0, 2.2, 0), _S.darkened(.4))
			_b(p, Vector3(8.2, 3.6, .2), Vector3(0, 6, 0), _S.darkened(.3))
			_b(p, Vector3(7.9, 3.3, .1), Vector3(0, 6, .11), [Color("d8c8a0"), Color("a8c4c0"), Color("d0a8a0")][look % 3])
		"tent":
			for side: float in [-1, 1]:
				_b(p, Vector3(1.85, .06, 2.7), Vector3(side * .68, .78, 0), Color("6b7048").darkened(.06 * side), Vector3(0, 0, -48 * side))
			_b(p, Vector3(2.3, .04, 2.5), Vector3(0, .03, 0), Color("5a4a3a"))
		"statue": # a writer, still at it
			_b(p, Vector3(1.9, 1.3, 1.9), Vector3(0, .65, 0), Color("8b877d"))
			_b(p, Vector3(.7, 1.1, .5), Vector3(0, 2.2, 0), Color("5f7a6a"))
			_b(p, Vector3(.75, .5, .8), Vector3(0, 1.55, -.1), Color("5f7a6a"))
			_b(p, Vector3(.38, .42, .38), Vector3(0, 2.98, -.08), Color("5f7a6a"), Vector3(18, 0, 0))
			_b(p, Vector3(.7, .06, .5), Vector3(0, 2.0, -.45), Color("6f8a7a"), Vector3(25, 0, 0))
			_c(p, .02, .6, Vector3(.25, 2.35, -.45), Color("6f8a7a"), Vector3(0, 0, -30))
		"dish":
			_c(p, .5, 1.5, Vector3(0, .75, 0), _S)
			for k in 5: # a bowl, one ring at a time
				_c(p, .5 + k * .42, .14, Vector3(0, 1.75, 0) + Vector3(0, .8, -.6) * (k * .2 + .1), _W.darkened(.04 * k), Vector3(-36, 0, 0))
			_c(p, .04, 1.9, Vector3(0, 2.9, -1.2), _S, Vector3(-36, 0, 0))
		"arch":
			_arch(p)
		"chimney":
			for k in 11:
				_c(p, 1.9 - k * .07, 3.02, Vector3(0, 1.5 + k * 3, 0), Color("a3a096") if k % 2 or k < 6 else Color("8f3f34"))
		"crane":
			for k in 9:
				_lattice(p, Vector3(0, k * 3.0, 0), Vector3.UP, 3.0, 1.1)
			for k in range(-3, 9):
				_lattice(p, Vector3(0, 27.6, -k * 3.0), Vector3.FORWARD, 3.0, 1.0)
			_b(p, Vector3(1.8, 1.8, 2.4), Vector3(0, 27, 8), _S.darkened(.3))
			_b(p, Vector3(1.1, 1.5, 1.3), Vector3(.9, 26.2, -1), _GLASS)
			_c(p, .03, 13, Vector3(0, 21, -19), _B)
			_b(p, Vector3(.4, .5, .4), Vector3(0, 14.4, -19), Color("c9a227"))
		"pylon":
			for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var a := Vector3(side.x * 1.6, 0, side.y * 1.6)
				var b := Vector3(side.x * .35, 17, side.y * .35)
				_strut(p, a, b, .14)
				for k in 5:
					_strut(p, a.lerp(b, k * .2), Vector3(-a.x, a.y, a.z).lerp(Vector3(-b.x, b.y, b.z), k * .2 + .2), .07)
			for y: float in [11, 14, 17]:
				_b(p, Vector3(8.0 - absf(y - 14), .16, .3), Vector3(0, y, 0), _S.darkened(.3))
	return p


static func _strut(p: Array, a: Vector3, b: Vector3, r: float, color := Color("62676c")) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(r, r, a.distance_to(b))
	var dir := (b - a).normalized()
	p.append([box, Transform3D(Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > .9 else Vector3.UP), (a + b) * .5), color])


static func _lattice(p: Array, from: Vector3, dir: Vector3, length: float, wide: float) -> void:
	var u := Vector3.RIGHT * wide * .5
	var v := (Vector3.BACK if dir == Vector3.UP else Vector3.UP) * wide * .5
	var paint := Color("b8902a")
	var corners := [u + v, u - v, -u - v, -u + v]
	for k in 4:
		var a: Vector3 = from + corners[k]
		_strut(p, a, a + dir * length, .12, paint)
		_strut(p, a, from + corners[(k + 1) % 4] + dir * length, .07, paint)


## Height of the bridge's arch above its feet, x metres from the middle. Zero past the ends.
static func arch_y(x: float) -> float:
	return 13.0 * (1.0 - pow(x / 27.0, 2)) if absf(x) < 27 else 0.0


static func _arch(p: Array) -> void:
	for z: float in [-2.6, 2.6]:
		for k in 27:
			var x := -27.0 + k * 2
			_strut(p, Vector3(x, arch_y(x), z), Vector3(x + 2, arch_y(x + 2), z), 1.15, Color("8f5a48"))
			_strut(p, Vector3(x, arch_y(x) + .6, z), Vector3(x + 2, arch_y(x + 2) + .6, z), .5, Color("7a4a3c"))
	for k in 13:
		var x := -24.0 + k * 4
		_strut(p, Vector3(x, arch_y(x), -2.6), Vector3(x, arch_y(x), 2.6), .35, Color("7a4a3c"))
		for z: float in [-2.6, 2.6]:
			if arch_y(x) < 12.6:
				_strut(p, Vector3(x, arch_y(x), z), Vector3(x, 14, z), .42, Color("8f5a48"))


## Radius of a cooling tower at a height.
static func waist(y: float) -> float:
	return 8.2 + 3.6 * pow((y - 20.0) / 20.0, 2)


static func _cooler() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 32
	for k in 14:
		for n in N:
			for inner in 2:
				var ring := []
				for c: Vector2 in [Vector2(n, k), Vector2(n + 1, k), Vector2(n + 1, k + 1), Vector2(n, k + 1)]:
					var y := 3.0 + c.y * 25.0 / 14
					var a := TAU * c.x / N
					ring.append(Vector3(cos(a), 0, sin(a)) * (waist(y) - inner * .5) + Vector3.UP * y)
				for j: int in ([0, 1, 2, 0, 2, 3] if inner == 0 else [0, 2, 1, 0, 3, 2]):
					st.set_color(Color("a39f94").darkened(.02 * (k % 3) + .25 * inner))
					st.add_vertex(ring[j])
	for n in 16: # legs
		var a := TAU * n / 16
		for side: float in [-.16, .16]:
			var foot := Vector3(cos(a), 0, sin(a)) * waist(0)
			var head := Vector3(cos(a + side), 0, sin(a + side)) * waist(3) + Vector3.UP * 3.1
			var r := Vector3(-sin(a), 0, cos(a)) * .22
			for v: Vector3 in [foot - r, head + r, foot + r, foot - r, head - r, head + r, foot - r, foot + r, head + r, foot - r, head + r, head - r]:
				st.set_color(Color("8b877d"))
				st.add_vertex(v)
	st.generate_normals()
	st.set_material(Models.human_mat())
	return st.commit()


static func _lake() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 48:
		var a := Vector2.from_angle(TAU * n / 48) * Vector2(58, 34)
		var b := Vector2.from_angle(TAU * (n + 1) / 48) * Vector2(58, 34)
		for v: Vector2 in [Vector2.ZERO, a.min(Vector2(99, 33)), b.min(Vector2(99, 33))]:
			st.add_vertex(Vector3(v.x, 0, v.y))
	for v: Vector2 in [Vector2(-19, 30), Vector2(19, 30), Vector2(19, 33), Vector2(-19, 30), Vector2(19, 33), Vector2(-19, 33)]:
		st.add_vertex(Vector3(v.x, -.01, v.y))
	st.set_material(Looks.water())
	return st.commit()


## The river and the pond it ends in, in world coordinates.
static func _river() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := []
	var right := []
	var run := Atlas.RIVER
	for k in run.size():
		var dir := (run[mini(k + 1, run.size() - 1)] - run[maxi(k - 1, 0)]).normalized()
		if k == 0: # meet the dam squarely
			dir = Vector2(0, 1)
		left.append(run[k] + dir.orthogonal() * 21)
		right.append(run[k] - dir.orthogonal() * 21)
	for k in run.size() - 1:
		for v: Vector2 in [left[k], right[k], right[k + 1], left[k], right[k + 1], left[k + 1]]:
			st.add_vertex(Vector3(v.x, Atlas.RIVER_Y, v.y))
	for n in 24:
		for v: Vector2 in [Atlas.POND, Atlas.POND + Vector2.from_angle(TAU * n / 24) * 22, Atlas.POND + Vector2.from_angle(TAU * (n + 1) / 24) * 22]:
			st.add_vertex(Vector3(v.x, Atlas.RIVER_Y - .01, v.y))
	st.set_material(Looks.water())
	return st.commit()
