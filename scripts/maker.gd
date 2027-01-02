class_name Maker
extends RefCounted
## Makes up a whole building: give it a lot, how many storeys, a style, how good the loot is and where it should hide.
## Everything else follows from the style, so the outside, the rooms and what lies in them belong together.
## The same seed always gives the same building. Try it in the sandbox with B.
##
## Works on a plan seen from the front door: a runs along the longer side, b runs away from the street if it can.

## What to ask for. Only lot and y are needed.
const DEFAULTS := {
	style = "office",
	storeys = 3,
	front = 2, # the street side: 0 north, 1 east, 2 south, 3 west
	shape = "any", # box, notch (a corner gone), court (a bay in the front), step (gets narrower going up), or an Array of Rect2i inside the lot
	quality = 1.0, # 0 junk to 3 the good stuff
	amount = 1.0, # how much loot, 1 is normal
	spread = "even", # where it is: see SPREADS
	mix = {}, # more or less of a kind of loot: {tech = 3.0, fuel = 0.0}
	wear = .35, # 0 as good as new, 1 falling down
	seed = 0,
}
const SPREADS := {
	"even": "a little everywhere",
	"climb": "better the higher you go",
	"deep": "far from the front door",
	"hoard": "most of it in one strongroom",
}
const SHAPES := ["box", "notch", "court", "step"]
const LOOT := ["supply", "scrap", "fuel", "tech", "gear", "chest"]

## looks: [walls, ground floor walls, corners]. rooms: how long a room may get before it is split.
## ground, mid, top: what rooms to have, the first being the one you walk into.
const STYLES := {
	"office": {name = "Offices", h = 4, looks = [[World.OFFICE, World.OFFICE_DARK, World.OFFICE_DARK], [World.OFFICE_DARK, World.OFFICE_DARK, World.OFFICE], [World.OFFICE_TAN, World.OFFICE_DARK, World.OFFICE_TAN]],
		floor = World.TILE, win = "band", low = "shop", roof = "flat", rooms = 9, door = 3, shapes = ["box", "step", "step", "notch", "court"], escape = .3,
		ground = ["lobby", "office", "kitchen", "storage"], mid = ["office", "office", "meeting", "office", "server", "kitchen"], top = ["boss", "meeting", "server", "office"]},
	"flats": {name = "Flats", h = 4, looks = [[World.OLD_BRICK, World.OLD_BRICK, World.ASHLAR], [World.OLD_BRICK, World.OFFICE_TAN, World.OLD_BRICK], [World.OFFICE_TAN, World.OLD_BRICK, World.OFFICE_TAN]],
		floor = World.BOARDS, win = "pairs", low = "pairs", roof = "flat", rooms = 7, door = 2, shapes = ["box", "notch", "court"], escape = .9,
		ground = ["lobby", "storage", "living", "kitchen"], mid = ["living", "bedroom", "kitchen", "bedroom"], top = ["living", "bedroom", "study", "kitchen"]},
	"house": {name = "House", h = 3, looks = [[World.SIDING, World.SIDING, World.SIDING], [World.SIDING_BLUE, World.SIDING_BLUE, World.SIDING_BLUE], [World.SIDING_GREEN, World.SIDING_GREEN, World.SIDING_GREEN], [World.SIDING_RED, World.SIDING_RED, World.SIDING_RED], [World.SIDING, World.OLD_BRICK, World.SIDING]],
		floor = World.BOARDS, win = "pairs", low = "pairs", roof = "gable", rooms = 6, door = 1, shapes = ["box", "step"], escape = 0.0,
		ground = ["living", "kitchen", "storage"], mid = ["bedroom", "bedroom", "study"], top = ["bedroom", "study", "bedroom"]},
	"shop": {name = "Shops", h = 4, looks = [[World.OLD_BRICK, World.OLD_BRICK, World.OFFICE_TAN], [World.OFFICE, World.OFFICE, World.OFFICE_DARK], [World.SIDING_RED, World.SIDING_RED, World.SIDING]],
		floor = World.TILE, win = "pairs", low = "shop", roof = "flat", rooms = 14, door = 3, shapes = ["box", "notch"], escape = .3,
		ground = ["shop", "storage", "shop"], mid = ["shop", "storage", "office"], top = ["storage", "office", "kitchen"]},
	"library": {name = "Library", h = 5, looks = [[World.ASHLAR, World.ASHLAR, World.OFFICE_TAN], [World.OLD_BRICK, World.ASHLAR, World.ASHLAR]],
		floor = World.BOARDS, win = "tall", low = "tall", roof = "flat", rooms = 13, door = 3, shapes = ["box", "court"], escape = 0.0,
		ground = ["reading", "stacks", "study"], mid = ["stacks", "study", "stacks"], top = ["study", "stacks", "archive"]},
	"arcade": {name = "Arcade", h = 5, looks = [[World.SIDING_RED, World.SIDING_RED, World.SIDING_BLUE], [World.SIDING_BLUE, World.SIDING_BLUE, World.SIDING_RED]],
		floor = World.TILE, win = "none", low = "shop", roof = "flat", rooms = 18, door = 3, shapes = ["box", "notch"], escape = .3,
		ground = ["games", "storage"], mid = ["games", "office", "kitchen"], top = ["games", "boss", "storage"]},
	"works": {name = "Workshop", h = 6, looks = [[World.SHEET, World.OLD_BRICK, World.SHEET], [World.SHEET, World.SHEET, World.COLUMN], [World.OLD_BRICK, World.OLD_BRICK, World.SHEET]],
		floor = World.TILE, win = "high", low = "high", roof = "flat", rooms = 20, door = 4, shapes = ["box", "notch"], escape = .6,
		ground = ["works", "storage", "works"], mid = ["storage", "office", "works"], top = ["office", "storage"]},
	"barracks": {name = "Barracks", h = 4, looks = [[World.SIDING_GREEN, World.SIDING_GREEN, World.COLUMN], [World.OFFICE_DARK, World.MASS, World.MASS]],
		floor = World.TILE, win = "slits", low = "slits", roof = "flat", rooms = 11, door = 2, shapes = ["box", "notch"], escape = .3,
		ground = ["bunks", "armory", "kitchen", "bunks"], mid = ["bunks", "office", "armory"], top = ["boss", "server", "armory"]},
	"cabin": {name = "Cabin", h = 3, looks = [[World.SIDING_RED, World.SIDING_RED, World.SIDING_RED], [World.SIDING_GREEN, World.SIDING_GREEN, World.SIDING_GREEN]],
		floor = World.BOARDS, win = "punched", low = "punched", roof = "gable", rooms = 8, door = 1, shapes = ["box"], escape = 0.0,
		ground = ["den", "storage"], mid = ["bedroom", "storage"], top = ["bedroom", "storage"]},
	"school": {name = "School", h = 4, looks = [[World.OLD_BRICK, World.OLD_BRICK, World.ASHLAR], [World.OFFICE_TAN, World.OLD_BRICK, World.OLD_BRICK]],
		floor = World.TILE, win = "band", low = "pairs", roof = "flat", rooms = 10, door = 3, shapes = ["box", "court", "notch"], escape = .5,
		ground = ["lobby", "class", "canteen", "class"], mid = ["class", "study", "class", "storage"], top = ["class", "stacks", "office"]},
	"gameshop": {name = "Game store", h = 4, looks = [[World.SIDING_BLUE, World.OFFICE_DARK, World.SIDING_RED], [World.OFFICE_DARK, World.SIDING_RED, World.OFFICE_DARK]],
		floor = World.TILE, win = "pairs", low = "shop", roof = "flat", rooms = 12, door = 2, shapes = ["box", "notch"], escape = .3,
		ground = ["cartridges", "games", "storage"], mid = ["cartridges", "storage", "games"], top = ["games", "office", "storage"]},
	"cinema": {name = "Cinema", h = 6, looks = [[World.SIDING_RED, World.OFFICE_DARK, World.OFFICE_TAN], [World.OLD_BRICK, World.OFFICE_DARK, World.SIDING_RED]],
		floor = World.TILE, win = "none", low = "shop", roof = "flat", rooms = 18, door = 4, shapes = ["box"], escape = .6,
		ground = ["lobby", "screen", "kitchen"], mid = ["screen", "storage"], top = ["projection", "office"]},
	"museum": {name = "Museum", h = 5, looks = [[World.ASHLAR, World.ASHLAR, World.COLUMN], [World.OFFICE_TAN, World.ASHLAR, World.ASHLAR]],
		floor = World.TILE, win = "tall", low = "tall", roof = "flat", rooms = 12, door = 3, shapes = ["box", "court"], escape = 0.0,
		ground = ["lobby", "gallery", "gallery"], mid = ["gallery", "study", "gallery"], top = ["archive", "gallery", "boss"]},
	"clinic": {name = "Clinic", h = 4, looks = [[World.OFFICE, World.OFFICE_TAN, World.OFFICE], [World.SIDING, World.OFFICE, World.SIDING_GREEN]],
		floor = World.TILE, win = "band", low = "pairs", roof = "flat", rooms = 8, door = 2, shapes = ["box", "notch"], escape = .3,
		ground = ["lobby", "ward", "kitchen", "ward"], mid = ["ward", "office", "ward"], top = ["office", "ward", "server"]},
	"motel": {name = "Motel", h = 4, looks = [[World.SIDING_RED, World.SIDING, World.OFFICE_DARK], [World.SIDING_BLUE, World.SIDING, World.SIDING_BLUE]],
		floor = World.BOARDS, win = "pairs", low = "pairs", roof = "flat", rooms = 6, door = 2, shapes = ["box", "notch"], escape = .5,
		ground = ["lobby", "bedroom", "bedroom", "kitchen"], mid = ["bedroom", "bedroom", "storage"], top = ["bedroom", "bedroom", "boss"]},
	"barn": {name = "Barn", h = 6, looks = [[World.SIDING_RED, World.SIDING_RED, World.SIDING_RED], [World.SIDING, World.SIDING_RED, World.SIDING]],
		floor = World.BOARDS, win = "high", low = "high", roof = "gable", rooms = 20, door = 4, shapes = ["box"], escape = 0.0,
		ground = ["works", "storage"], mid = ["storage"], top = ["storage"]},
}
## rows: stands in aisles. mid: in the middle. edge: along the walls, in this order. fill: how crowded. worth: how much loot likes it.
const ROOMS := {
	"hall": {edge = ["locker", "barrels"], fill = .15, worth = .1, loot = {scrap = 3, supply = 1}},
	"lobby": {edge = ["couch", "counter", "couch", "tv"], fill = .6, worth = .2, loot = {scrap = 2, supply = 2}},
	"office": {rows = "desk", edge = ["locker", "shelf", "couch"], fill = .5, worth = .5, loot = {tech = 3, supply = 2, scrap = 2, gear = 1}},
	"meeting": {mid = "table", edge = ["tv", "couch", "shelf"], fill = .4, worth = .3, loot = {supply = 2, gear = 1, scrap = 1}},
	"server": {rows = "rack", edge = ["rack", "desk"], fill = .8, worth = .9, loot = {tech = 8, scrap = 2}},
	"kitchen": {mid = "table", edge = ["fridge", "counter", "shelf"], fill = .8, worth = .4, loot = {supply = 7, scrap = 1}},
	"boss": {mid = "desk", edge = ["couch", "shelf", "tv", "shelf"], fill = .7, worth = 1.0, loot = {gear = 4, tech = 2}},
	"living": {mid = "table", edge = ["couch", "tv", "shelf", "couch"], fill = .7, worth = .4, loot = {supply = 2, gear = 2, scrap = 1}},
	"bedroom": {edge = ["bed", "locker", "desk", "bed", "tv"], fill = .7, worth = .5, loot = {gear = 2, supply = 2}},
	"study": {mid = "desk", edge = ["shelf", "shelf", "couch", "shelf"], fill = .8, worth = .7, loot = {gear = 3, tech = 2}},
	"storage": {edge = ["crates", "shelf", "barrels", "crates"], fill = .8, worth = .6, loot = {scrap = 3, fuel = 3, supply = 2, gear = 1}},
	"shop": {rows = "shelf", edge = ["counter", "fridge", "fridge", "shelf"], fill = .5, worth = .5, loot = {supply = 4, gear = 2, scrap = 1}},
	"reading": {rows = "table", edge = ["counter", "shelf", "couch", "shelf"], fill = .7, worth = .3, loot = {supply = 2, scrap = 1, gear = 1}},
	"stacks": {rows = "shelf", edge = ["shelf", "table"], fill = .6, worth = .5, loot = {gear = 3, supply = 1}},
	"archive": {rows = "shelf", edge = ["crates", "locker"], fill = .8, worth = .9, loot = {gear = 3, tech = 3}},
	"games": {rows = "arcade", edge = ["arcade", "arcade", "counter"], fill = .8, worth = .5, loot = {tech = 2, gear = 2, scrap = 2}},
	"works": {rows = "crates", edge = ["barrels", "locker", "crates", "table"], fill = .5, worth = .5, loot = {fuel = 4, scrap = 4, gear = 1, tech = 1}},
	"bunks": {edge = ["bunk", "bunk", "locker"], fill = 1.0, worth = .4, loot = {supply = 3, gear = 2}},
	"armory": {rows = "crates", edge = ["locker", "locker", "crates"], fill = .8, worth = 1.0, loot = {gear = 6, supply = 3}},
	"den": {mid = "table", edge = ["bed", "fridge", "shelf", "couch", "crates"], fill = .9, worth = .5, loot = {supply = 3, gear = 2, fuel = 1}},
	"class": {rows = "desk", edge = ["shelf", "counter", "shelf"], fill = .6, worth = .4, loot = {supply = 2, scrap = 2, gear = 1}},
	"canteen": {rows = "table", edge = ["counter", "fridge", "counter"], fill = .6, worth = .4, loot = {supply = 6}},
	"cartridges": {rows = "shelf", edge = ["counter", "tv", "arcade", "shelf"], fill = .6, worth = .8, loot = {gear = 4, tech = 4}},
	"screen": {rows = "couch", edge = ["tv", "locker"], fill = .7, worth = .4, loot = {supply = 2, scrap = 2, gear = 1}},
	"projection": {mid = "rack", edge = ["shelf", "crates", "locker"], fill = .6, worth = .9, loot = {tech = 5, gear = 2}},
	"gallery": {rows = "counter", edge = ["couch", "shelf"], fill = .3, worth = .7, loot = {gear = 4, tech = 1}},
	"ward": {edge = ["bed", "locker", "bed", "counter"], fill = .7, worth = .5, loot = {supply = 7, gear = 1}},
	"vault": {edge = ["locker", "crates", "rack"], fill = .4, worth = 2.0, loot = {gear = 4, tech = 4}},
	"roof": {edge = [], fill = 0.0, worth = .8, loot = {gear = 2, supply = 1}},
}

const _OUT := -1 # not part of this storey
const _SKIN := -2 # outer wall
const _WALL := -3
const _WAY := -4 # a doorway between rooms

var _arch: Architect
var _rng := RandomNumberGenerator.new()
var _o := {}
var _s := {} # the style
var _y := 0
var _h := 4
var _n := 1
var _la := 0 # length of the plan
var _lb := 0
var _from := Vector2i.ZERO # where plan cell 0,0 is in the world
var _ea := Vector2i.RIGHT
var _eb := Vector2i.DOWN
var _front := Vector2i.ZERO # into the building, on the plan
var _bites: Array[Rect2i] = []
var _steps := [] # [from storey, Rect2i that is left]
var _core := {} # {kind "stairs" or "ladder", a, b, wide, hall: first row of the passage, walk, flights}
var _plans: Array[PackedInt32Array] = [] # per storey: room number, or one of the above
var _rooms := [] # per storey: number -> {kind, cells, depth, links, k}
var _used: Array[Dictionary] = [] # per storey: cells with something on them
var _keep: Array[Dictionary] = [] # per storey: cells to leave clear
var _report := {}


func _init(arch: Architect) -> void:
	_arch = arch


## Builds it and returns what was made: {style, shape, storeys, rooms, spots, door, climb}.
func make(o: Dictionary) -> Dictionary:
	_o = DEFAULTS.duplicate()
	_o.merge(o, true)
	_rng.seed = hash([_o.seed, _o.style])
	_s = STYLES[_o.style]
	_y = _o.y
	_h = _s.h
	@warning_ignore("integer_division")
	_n = clampi(_o.storeys, 1, maxi(1, (World.SY - 6 - _y) / _h))
	_face()
	_lay_core()
	_massing()
	_settle_core()
	var typical := _rng.randi()
	for k in _n:
		if k == 0 or k == _n - 1 or _rng.randf() < .3: # most middle storeys share a plan, like real ones
			typical = _rng.randi()
		_plan(k, typical)
	_name_rooms()
	_raise()
	var door := _entrances()
	for k in _n:
		_furnish(k)
	_top()
	_report = {style = _o.style, shape = _o.shape, storeys = _n, rooms = [], spots = 0, door = door, climb = _climb()}
	for k in _n:
		for r: Dictionary in _rooms[k].values():
			_report.rooms.append({storey = k, kind = r.kind, area = r.cells.size(), depth = r.depth})
	_report.spots = _loot()
	if _o.wear > .85 and _n > 2:
		_collapse()
	return _report


# --- Plan coordinates -----------------------------------------------------------

func _face() -> void:
	var lot: Rect2i = _o.lot
	var street: Vector2i = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][_o.front]
	var along_x := lot.size.x > lot.size.y or lot.size.x == lot.size.y and street.x == 0
	_ea = Vector2i.RIGHT if along_x else Vector2i.DOWN
	_eb = Vector2i.DOWN if along_x else Vector2i.RIGHT
	_la = maxi(lot.size.x, lot.size.y)
	_lb = mini(lot.size.x, lot.size.y)
	if (street.x == 0) == along_x: # the long side faces the street
		_eb = -street
		_front = Vector2i.DOWN
		if _rng.randf() < .5:
			_ea = -_ea
	else:
		_ea = -street
		_front = Vector2i.RIGHT
		if _rng.randf() < .5:
			_eb = -_eb
	_from = lot.position
	for e: Array in [[_ea, _la], [_eb, _lb]]:
		if e[0].x + e[0].y < 0:
			_from -= e[0] * (e[1] - 1)


func _at(c: Vector2i) -> Vector2i:
	return _from + _ea * c.x + _eb * c.y


func _dir(d: Vector2i) -> Vector2i:
	return _ea * d.x + _eb * d.y


static func _turn(v: Vector2i) -> int:
	return 0 if v.y < 0 else (1 if v.x > 0 else (2 if v.y > 0 else 3))


func _block(c: Vector2i, y: int, b: int) -> void:
	var p := _at(c)
	_arch._put(p.x, y, p.y, b)


func _get_cell(c: Vector2i, y: int) -> int:
	var p := _at(c)
	return _arch._cell(p.x, y, p.y)


func _in(k: int, c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= _la or c.y >= _lb or k < 0 or k >= _n:
		return false
	for r in _bites:
		if r.has_point(c):
			return false
	for s: Array in _steps:
		if k >= s[0] and not s[1].has_point(c):
			return false
	if _o.shape is Array:
		var p := _at(c)
		return _o.shape.any(func(r: Rect2i) -> bool: return r.has_point(p))
	return true


func _code(k: int, c: Vector2i) -> int:
	if k < 0 or k >= _n or c.x < 0 or c.y < 0 or c.x >= _la or c.y >= _lb:
		return _OUT
	return _plans[k][c.x + c.y * _la]


# --- Layout ---------------------------------------------------------------------

## Where the stairs and the passage past them go, before anything else.
func _lay_core() -> void:
	_core = {kind = "none", flights = 0, a = 0, b = 0, wide = 1, hall = 1, walk = 0, deep = 0, strip = 0}
	if _n < 2:
		return
	var ia := _la - 2
	var ib := _lb - 2
	_core.flights = _n if _s.roof == "flat" else _n - 1
	var wide := 2 if ib >= 10 and ia >= 13 else 1
	var walk := 2 if ib >= 8 else 1
	var spare := ib - walk - wide * 2
	if spare < 0 or ia < _h + 2:
		_core.kind = "ladder"
		return
	_core.kind = "stairs"
	_core.wide = wide
	_core.walk = walk
	var behind := 0
	if spare >= 4:
		@warning_ignore("integer_division")
		behind = (spare - 1) / 2 if spare >= 10 else 0
		_core.strip = spare - 1 - behind
		_core.hall = _core.strip + 2
	else:
		behind = spare
	_core.deep = wide * 2 + behind # from the passage to the back wall
	_core.b = _core.hall + walk
	_core.a = _rng.randi_range(1, _la - 1 - (_h + 2))
	if ia > 16: # not in the very corner of something big
		_core.a = _rng.randi_range(4, _la - 4 - (_h + 2))


func _massing() -> void:
	if _o.shape is Array:
		return
	if _o.shape == "any":
		_o.shape = _s.shapes[_rng.randi() % _s.shapes.size()]
	var a0: int = _core.a - 1
	var a1: int = _core.a + _h + 2
	var stairs: bool = _core.kind == "stairs"
	var done := false
	match _o.shape:
		"notch":
			var left := a0 - 1 if stairs else _la - 7
			var right := _la - 2 - a1 if stairs else _la - 7
			var from_left := left > right or left == right and _rng.randf() < .5
			@warning_ignore("integer_division")
			var long := mini(maxi(left, right), _la / 2)
			@warning_ignore("integer_division")
			var deep: int = mini(_core.deep if stairs else _lb - 7, _lb / 2)
			if long >= 3 and deep >= 3:
				long = _rng.randi_range(3, long)
				deep = _rng.randi_range(3, deep)
				_bites.append(Rect2i(0 if from_left else _la - long, _lb - deep, long, deep))
				done = true
		"court":
			@warning_ignore("integer_division")
			var deep: int = mini(_core.hall - 1 if stairs else _lb - 7, _lb / 3)
			if deep >= 2 and _la >= 15:
				@warning_ignore("integer_division")
				var long := _la / 3
				@warning_ignore("integer_division")
				_bites.append(Rect2i((_la - long) / 2, 0, long, deep))
				done = true
		"step":
			var left := Rect2i(0, 0, _la, _lb)
			var level := 1 if _n < 5 else _rng.randi_range(2, 3)
			while level < _n and stairs:
				var sides := [[a0 - left.position.x, 0], [left.end.x - 1 - a1, 1], [_core.hall - 1 - left.position.y, 2]]
				sides = sides.filter(func(x: Array) -> bool: return x[0] >= 3)
				if sides.is_empty():
					break
				var pick: Array = sides[_rng.randi() % sides.size()]
				var cut := mini(pick[0], _rng.randi_range(3, 5))
				if pick[0] - cut < 4: # no room worth keeping: go back to the next wall
					cut = pick[0]
				match pick[1]:
					0: left = Rect2i(left.position.x + cut, left.position.y, left.size.x - cut, left.size.y)
					1: left.size.x -= cut
					2: left = Rect2i(left.position.x, left.position.y + cut, left.size.x, left.size.y - cut)
				_steps.append([level, left])
				done = true
				level += _rng.randi_range(2, 3)
	if not done:
		_o.shape = "box"


## With an odd footprint the stairs may not fit where they were meant to go.
func _settle_core() -> void:
	if _core.kind == "none":
		return
	var roomy := func(a: int, b: int, long: int, deep: int) -> bool:
		for k in _n:
			for db in range(-1, deep + 1):
				for da in range(-1, long + 1):
					if not _in(k, Vector2i(a + da, b + db)):
						return false
		return true
	if _core.kind == "stairs":
		var long := _h + 2
		var deep: int = _core.walk + _core.wide * 2
		if roomy.call(_core.a, _core.hall, long, deep):
			return
		for b in range(1, _lb - deep):
			for a in range(1, _la - long):
				if roomy.call(a, b, long, deep):
					_core.a = a
					_core.b = b + _core.walk
					_core.hall = b
					_core.strip = b - 2 if b >= 5 else 0
					_core.deep = _lb - 1 - _core.b
					return
		_core.kind = "ladder"
	# A ladder up through the corner farthest from the street.
	for b in range(_lb - 2, 0, -1):
		for a in range(1, _la - 1):
			if roomy.call(a, b, 1, 1):
				_core.a = a
				_core.b = b
				return
	_core.kind = "none"
	_core.flights = 0
	_n = 1


## The cells no one can stand on, or that have a hole above them.
func _on_stairs(c: Vector2i) -> bool:
	match _core.kind:
		"stairs": return c.x > _core.a and c.x <= _core.a + _h and c.y >= _core.b and c.y < _core.b + _core.wide * 2
		"ladder": return c == Vector2i(_core.a, _core.b)
	return false


func _plan(k: int, cuts: int) -> void:
	var g := PackedInt32Array()
	g.resize(_la * _lb)
	for b in _lb:
		for a in _la:
			var c := Vector2i(a, b)
			var code := _WALL
			if not _in(k, c):
				code = _OUT
			else:
				for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
					if not _in(k, c + d):
						code = _SKIN
						break
			g[a + b * _la] = code
	var dice := RandomNumberGenerator.new()
	dice.seed = cuts
	var regions: Array[Rect2i] = []
	var whole := Rect2i(1, 1, _la - 2, _lb - 2)
	var id := 1
	if _core.kind != "stairs":
		_split(whole, dice, regions)
	else:
		var a0: int = _core.a
		var a1: int = _core.a + _h + 2 # one past the landings
		var hall: int = _core.hall
		var back: int = _core.b
		if _core.strip >= 3:
			_split(Rect2i(1, 1, _la - 2, _core.strip), dice, regions)
		var corridor: bool = _la > _h + 14
		var side_from: int = back + 1 if corridor else hall
		var passage := Rect2i(1, hall, _la - 2, _core.walk) if corridor else Rect2i(a0, hall, a1 - a0, _core.walk)
		var open: Array[Rect2i] = [passage, Rect2i(a0, back, a1 - a0, _core.wide * 2)]
		for side: Rect2i in [Rect2i(1, side_from, a0 - 2, _lb - 1 - side_from), Rect2i(a1 + 1, side_from, _la - 2 - a1, _lb - 1 - side_from)]:
			if side.size.x >= 3 and side.size.y >= 3:
				_split(side, dice, regions)
			elif side.size.x >= 0: # too narrow for a room: part of the hall
				open.append(Rect2i(1 if side.position.x == 1 else a1, hall, side.size.x + 1, _lb - 1 - hall))
		var behind := Rect2i(a0, back + _core.wide * 2 + 1, a1 - a0, _lb - 2 - back - _core.wide * 2)
		if behind.size.y >= 3:
			_split(behind, dice, regions)
		elif behind.size.y >= 0:
			open.append(Rect2i(a0, back, a1 - a0, _lb - 1 - back))
		for r in open:
			_paint(g, r, 0)
	for r in regions:
		_paint(g, r, id)
		id += 1
	# An odd outline can cut a room in two. Number every connected piece by itself.
	var rooms := {}
	var seen := {}
	var next := 0
	for start in g.size():
		if g[start] < 0 or seen.has(start):
			continue
		var was := g[start]
		var cells: Array[Vector2i] = []
		var open := [start]
		seen[start] = true
		while not open.is_empty():
			var i: int = open.pop_back()
			@warning_ignore("integer_division")
			cells.append(Vector2i(i % _la, i / _la))
			for d: int in [1, -1, _la, -_la]: # the outer wall always stops this at the edges
				if g[i + d] == was and not seen.has(i + d):
					seen[i + d] = true
					open.append(i + d)
		if cells.size() < 4:
			for c in cells:
				g[c.x + c.y * _la] = _WALL
			continue
		rooms[next] = {kind = "", cells = cells, depth = 99, links = [], k = k, hall = was == 0 and _core.kind == "stairs"}
		next += 1
	for n: int in rooms:
		for c: Vector2i in rooms[n].cells:
			g[c.x + c.y * _la] = n
	_plans.append(g)
	_rooms.append(rooms)
	_used.append({})
	_keep.append({})
	_doors(k)


func _paint(g: PackedInt32Array, r: Rect2i, id: int) -> void:
	for b in range(maxi(r.position.y, 1), mini(r.end.y, _lb - 1)):
		for a in range(maxi(r.position.x, 1), mini(r.end.x, _la - 1)):
			if g[a + b * _la] == _WALL:
				g[a + b * _la] = id


## Halves a space until every room is a sensible size, with a wall at each cut.
func _split(r: Rect2i, dice: RandomNumberGenerator, out: Array[Rect2i]) -> void:
	var most: int = _s.rooms
	var along := r.size.x >= r.size.y
	var long := maxi(r.size.x, r.size.y)
	if long <= most or long < 8:
		out.append(r)
		return
	@warning_ignore("integer_division")
	var cut := clampi(long / 2 + dice.randi_range(-2, 2), 3, long - 4)
	if along:
		_split(Rect2i(r.position, Vector2i(cut, r.size.y)), dice, out)
		_split(Rect2i(r.position.x + cut + 1, r.position.y, long - cut - 1, r.size.y), dice, out)
	else:
		_split(Rect2i(r.position, Vector2i(r.size.x, cut)), dice, out)
		_split(Rect2i(r.position.x, r.position.y + cut + 1, r.size.x, long - cut - 1), dice, out)


## Every room opens onto the hall if it touches it. The rest open onto each other until all of them can be reached.
func _doors(k: int) -> void:
	var rooms: Dictionary = _rooms[k]
	var spots := {} # pair of rooms -> wall cells with both on either side
	for b in range(1, _lb - 1):
		for a in range(1, _la - 1):
			var c := Vector2i(a, b)
			if _code(k, c) != _WALL:
				continue
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var p := _code(k, c - d)
				var q := _code(k, c + d)
				if p >= 0 and q >= 0 and p != q and not _on_stairs(c - d) and not _on_stairs(c + d):
					var pair := Vector2i(mini(p, q), maxi(p, q))
					if not spots.has(pair):
						spots[pair] = []
					spots[pair].append([c, d])
	var group := {}
	for n: int in rooms:
		group[n] = n
	var pairs := spots.keys()
	for i in range(pairs.size() - 1, 0, -1): # the dice decide, not the order they were found in
		var j := _rng.randi() % (i + 1)
		var t: Vector2i = pairs[i]
		pairs[i] = pairs[j]
		pairs[j] = t
	var halls := pairs.filter(func(p: Vector2i) -> bool: return rooms[p.x].hall or rooms[p.y].hall)
	var others := pairs.filter(func(p: Vector2i) -> bool: return not (rooms[p.x].hall or rooms[p.y].hall))
	for p: Vector2i in halls + others:
		if group[p.x] == group[p.y] and _rng.randf() > .2: # now and then a second way through
			continue
		var was: int = group[p.y]
		for n: int in group:
			if group[n] == was:
				group[n] = group[p.x]
		rooms[p.x].links.append(p.y)
		rooms[p.y].links.append(p.x)
		var run: Array = spots[p]
		@warning_ignore("integer_division")
		var pick: Array = run[run.size() / 4 + _rng.randi() % maxi(1, run.size() / 2)]
		_open(k, pick[0], pick[1])


func _open(k: int, c: Vector2i, d: Vector2i) -> void:
	_plans[k][c.x + c.y * _la] = _WAY
	for deep: int in [-2, -1, 1, 2]:
		_keep[k][c + d * deep] = true


## How many doors each room is from where you come in, and what it is for.
func _name_rooms() -> void:
	for k in _n:
		var rooms: Dictionary = _rooms[k]
		if rooms.is_empty():
			continue
		var first := 0
		if k == 0:
			first = _code(0, _way_in(_front, true)[1])
		else:
			for n: int in rooms:
				if rooms[n].hall or _core.kind == "ladder" and _code(k, Vector2i(_core.a, _core.b)) == n:
					first = n
		if not rooms.has(first):
			first = rooms.keys()[0]
		rooms[first].depth = 0
		var open := [first]
		while not open.is_empty():
			var n: int = open.pop_front()
			for m: int in rooms[n].links:
				if rooms[m].depth == 99:
					rooms[m].depth = rooms[n].depth + 1
					open.append(m)
		var list: Array = _s.ground if k == 0 else (_s.top if k == _n - 1 else _s.mid)
		var order := rooms.keys().filter(func(n: int) -> bool: return not rooms[n].hall)
		order.sort_custom(func(p: int, q: int) -> bool: return rooms[p].depth < rooms[q].depth or rooms[p].depth == rooms[q].depth and rooms[p].cells.size() > rooms[q].cells.size())
		var turn := 0
		for n: int in order:
			rooms[n].kind = "storage" if turn and rooms[n].cells.size() < 9 and "storage" in list else list[turn % list.size()]
			turn += 1
		for n: int in rooms:
			if rooms[n].hall:
				# With nothing but a hall, it has to be the room as well.
				rooms[n].kind = list[0] if order.is_empty() else ("lobby" if k == 0 and "lobby" in list and n == first else "hall")
	if _o.spread == "hoard":
		var best := {}
		var score := -1.0
		for k in _n:
			for r: Dictionary in _rooms[k].values():
				if r.depth == 99 or r.hall or r.cells.size() < 6 or r.links.size() > 1:
					continue
				var s: float = r.depth * 2.0 + k - absf(r.cells.size() - 18) * .12
				if s > score or best.is_empty():
					score = s
					best = r
		if best:
			best.kind = "vault"


# --- Walls and floors -------------------------------------------------------------

## Is this stretch of outer wall a window? Counted from the middle, so both halves match, and every storey lines up.
func _window(k: int, c: Vector2i) -> String:
	var out := Vector2i.ZERO
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not _in(k, c + d):
			if out != Vector2i.ZERO:
				return "" # a corner
			out = d
	if out == Vector2i.ZERO or _code(k, c - out) < 0 or _on_stairs(c - out) and _core.kind == "ladder":
		return ""
	if _rooms[k][_code(k, c - out)].kind == "vault":
		return ""
	@warning_ignore("integer_division")
	var u := absi(2 * c.x - (_la - 1)) / 2 if out.x == 0 else absi(2 * c.y - (_lb - 1)) / 2
	var style: String = _s.low if k == 0 else _s.win
	var on := false
	match style:
		"band": on = u % 5 != 3
		"shop": on = u % 6 != 4
		"pairs": on = u % 4 in [1, 2]
		"punched": on = u % 3 == 1
		"tall", "slits": on = u % 3 == 1
		"high": on = u % 5 != 2
	return style if on else ""


func _skin(k: int, c: Vector2i) -> int:
	var look: Array = _o.look
	var sides := 0
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		sides += int(not _in(k, c + d))
	return look[2] if sides > 1 else (look[1] if k == 0 else look[0])


func _sill() -> int:
	match int(_o.look[0]):
		World.OLD_BRICK: return World.SILL_BRICK
		World.SIDING, World.SIDING_BLUE, World.SIDING_GREEN, World.SIDING_RED: return World.SILL_WOOD
	return World.SILL


func _raise() -> void:
	if not _o.has("look"):
		_o.look = _s.looks[_rng.randi() % _s.looks.size()]
	var sill := _sill()
	for k in _n:
		var y := _y + k * _h
		for b in _lb:
			for a in _la:
				var c := Vector2i(a, b)
				var code := _code(k, c)
				if code == _OUT:
					continue
				if k == 0:
					_block(c, y - 1, _s.floor)
				var win := _window(k, c) if code == _SKIN else ""
				var pane := World.AIR if _rng.randf() < _o.wear else World.GLASS
				for q in _h:
					var top := q == _h - 1
					var block := World.AIR
					if code == _SKIN:
						block = World.ASHLAR if _touches(k, c, "vault") else _skin(k, c)
						if not top:
							match win:
								"band", "pairs", "punched": block = pane if q else sill
								"shop": block = pane
								"tall": block = pane if q else block
								"slits": block = pane if q == 1 else block
								"high": block = pane if q >= _h - 3 else block
					elif top: # the next floor, or the roof
						block = World.BOARDS if _s.floor == World.BOARDS else World.TILE
						if _s.roof == "gable" and k == _n - 1:
							block = World.AIR
					elif code == _WALL or code == _WAY and q > 1:
						block = World.PLASTER
						if _touches(k, c, "vault"):
							block = World.ASHLAR
					_block(c, y + q, block)
				if k == _n - 1 and _s.roof == "gable" and code in [_WALL, _WAY]:
					_block(c, y + _h - 1, World.PLASTER)
	_stairs()


func _touches(k: int, c: Vector2i, kind: String) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := _code(k, c + d)
		if n >= 0 and _rooms[k][n].kind == kind:
			return true
	return false


func _stairs() -> void:
	for k: int in _core.flights:
		var y := _y + k * _h
		if _core.kind == "ladder":
			var c := Vector2i(_core.a, _core.b)
			var p := _at(c)
			var wall := Vector2i.ZERO
			for d: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				if _code(k, c + d) < 0:
					wall = d
					break
			for q in _h:
				_arch._ladder(Vector3i(p.x, y + q, p.y), _turn(_dir(wall)))
			if k == _core.flights - 1:
				_arch._ladder(Vector3i(p.x, y + _h, p.y), _turn(_dir(wall)))
			_keep[k][c] = true
			continue
		var back := k % 2 == 1
		for q in _h:
			var a: int = _core.a + 1 + (_h - 1 - q if back else q)
			for lane: int in _core.wide:
				var c := Vector2i(a, _core.b + lane + (_core.wide if back else 0))
				_block(c, y + q, World.STEP0 + _turn(_dir(Vector2i.LEFT if back else Vector2i.RIGHT)))
				if q < _h - 1 and (q > 0 or _h < 4): # the top step sits in the hole itself
					_block(c, y + _h - 1, World.AIR)
	if _core.kind == "stairs":
		for k in _n:
			for b in range(_core.hall, _core.b + _core.wide * 2):
				for a in range(_core.a, _core.a + _h + 2):
					_keep[k][Vector2i(a, b)] = true


## Where to walk from the ground to the top, in the world. For tests, and for anyone placing things.
func _climb() -> PackedVector3Array:
	var out := PackedVector3Array()
	if _core.kind != "stairs":
		return out
	for k: int in _core.flights:
		var back := k % 2 == 1
		var b: float = _core.b + (_core.wide - 1) * .5 + (_core.wide if back else 0)
		for a: float in ([_core.a + _h + 1, _core.a] if back else [_core.a, _core.a + _h + 1]):
			var p := Vector2(_from) + Vector2(_ea) * a + Vector2(_eb) * b + Vector2(.5, .5)
			out.append(Vector3(p.x, _y + _h * (k + (1 if out.size() % 2 else 0)), p.y))
	return out


## Finds a stretch of wall on one side to put a door in: [wall cell, cell inside]. into points into the building.
func _way_in(into: Vector2i, middle: bool) -> Array:
	for wide in range(mini(_s.door, (_la if into.x == 0 else _lb) - 4), 0, -1):
		var found := _gap(into, middle, wide)
		if found[2]:
			return found
	return [Vector2i(-1, -1), Vector2i.ZERO, 0]


func _gap(into: Vector2i, middle: bool, wide: int) -> Array:
	var long := _la if into.x == 0 else _lb
	var good := []
	for t in range(1, long - wide):
		var deep := -1
		var fine := true
		for w in wide:
			var c := _edge(into, t + w)
			if c.x < 0:
				fine = false
				break
			var d := c.y if into.x == 0 else c.x
			var inside := c + into
			if deep >= 0 and d != deep or _code(0, inside) < 0 or _on_stairs(inside):
				fine = false
				break
			deep = d
		if fine:
			good.append(t)
	if good.is_empty():
		return [Vector2i(-1, -1), Vector2i.ZERO, 0]
	var at: int = good[_rng.randi() % good.size()]
	if middle:
		good.sort_custom(func(p: int, q: int) -> bool: return absi(p * 2 + wide - long) < absi(q * 2 + wide - long))
		at = good[0]
	var c := _edge(into, at)
	return [c, c + into, wide]


## The outer wall at t along a side, looking in from outside.
func _edge(into: Vector2i, t: int) -> Vector2i:
	var c := Vector2i(t, 0) if into.x == 0 else Vector2i(0, t)
	if into.x < 0:
		c.x = _la - 1
	if into.y < 0:
		c.y = _lb - 1
	while c.x >= 0 and c.y >= 0 and c.x < _la and c.y < _lb:
		if _code(0, c) != _OUT:
			return c if _code(0, c) == _SKIN else Vector2i(-1, -1)
		c += into
	return Vector2i(-1, -1)


## The front door with a canopy, a plain one somewhere else, and perhaps a ladder up the back.
func _entrances() -> Vector3:
	var door := Vector3.ZERO
	var sides: Array = [_front, -_front]
	if _la * _lb > 250:
		sides.append(Vector2i(_front.y, _front.x) * (1 if _rng.randf() < .5 else -1))
	for n in sides.size():
		var into: Vector2i = sides[n]
		var w := _way_in(into, n == 0)
		if w[0].x < 0:
			continue
		var step := Vector2i.RIGHT if into.x == 0 else Vector2i.DOWN
		var wide: int = w[2] if n == 0 else mini(w[2], 2)
		for t in wide:
			var c: Vector2i = w[0] + step * t
			for q in mini(3, _h - 1):
				_block(c, _y + q, World.AIR)
			for deep in range(1, 4):
				_keep[0][c + into * deep] = true
		if n == 0:
			var p := _at(w[0] - into)
			door = Vector3(p.x + .5, _y, p.y + .5)
			if _h > 3:
				for t in range(-1, wide + 1):
					for deep in [1, 2]:
						var c: Vector2i = w[0] + step * t - into * deep
						if _code(0, c) == _OUT and _get_cell(c, _y + 3) == World.AIR:
							_block(c, _y + 3, World.GRATE)
	if _n > 2 and _s.roof == "flat" and _rng.randf() < _s.escape:
		_escape(-_front)
	if _n * _h >= 12 and _s.roof == "flat":
		_escape(Vector2i(_front.y, _front.x) * (1 if _rng.randf() < .5 else -1), true)
	return door


## A ladder up the outside, all the way to the roof. Or a rope somebody left hanging from it.
func _escape(into: Vector2i, rope := false) -> void:
	var long := _la if into.x == 0 else _lb
	for attempt in 24:
		var c := _edge(into, _rng.randi_range(2, long - 3))
		if c.x < 0:
			continue
		var fine := _get_cell(c, _y) != World.AIR and (rope or _window(0, c) == "")
		for k in _n: # flush all the way up, and clear of windows
			fine = fine and _code(k, c) == _SKIN and _code(k, c - into) == _OUT and (rope or _window(k, c) == "")
		var p := _at(c - into)
		fine = fine and _arch._cell(p.x, _y, p.y) == World.AIR and _arch._cell(p.x, _y - 1, p.y) != World.AIR
		for q in range(1, _n * _h + 2 if rope else 0):
			fine = fine and _arch._cell(p.x, _y + q, p.y) == World.AIR
		if fine and rope:
			for q in range(1, _n * _h + 1):
				_arch._ladder(Vector3i(p.x, _y + q, p.y), _turn(_dir(into)), World.ROPE)
			_o.rope = c
			return
		if fine:
			for q in _n * _h + 1:
				_arch._ladder(Vector3i(p.x, _y + q, p.y), _turn(_dir(into)))
			_o.escape = c
			return


# --- Roofs ------------------------------------------------------------------------

func _top() -> void:
	var sill := _sill()
	for k in range(1, _n + 1): # every ledge, and the roof itself
		var last := k == _n
		if last and _s.roof == "gable":
			var left := Rect2i(0, 0, _la, _lb)
			for s: Array in _steps:
				left = s[1]
			var p := _at(left.position)
			var q := _at(left.end - Vector2i.ONE)
			_arch._gable(Rect2i(Vector2i(mini(p.x, q.x), mini(p.y, q.y)), (q - p).abs() + Vector2i.ONE), _y + _n * _h, _o.look[0])
			break
		var ledge: Array[Vector2i] = []
		for b in _lb:
			for a in _la:
				var c := Vector2i(a, b)
				if _code(k - 1, c) == _OUT or _code(k, c) != _OUT:
					continue
				if _code(k - 1, c) == _SKIN:
					if c != _o.get("escape", Vector2i(-1, -1)) and c != _o.get("rope", Vector2i(-1, -1)):
						_block(c, _y + k * _h, sill)
				elif not _on_stairs(c):
					ledge.append(c)
		if not last and not ledge.is_empty():
			_step_out(k, ledge)
		for n in (_rng.randi_range(1, 3) if last else 1): # what people leave on roofs
			if ledge.size() < 24:
				break
			var c: Vector2i = ledge[_rng.randi() % ledge.size()]
			if absi(c.x - _core.a - 2) > _h + 2 or _core.kind == "none":
				var p := _at(c)
				_arch._prop(["dish", "crates", "barrels", "tent"][_rng.randi() % 4] if last else "barrels", p.x, _y + k * _h, p.y, _rng.randi() % 4, 1)


## A door onto a ledge where a storey steps back.
func _step_out(k: int, ledge: Array[Vector2i]) -> void:
	var good := []
	for c in ledge:
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var inside := c + d * 2
			if _code(k, c + d) == _SKIN and _code(k, inside) >= 0 and not _on_stairs(inside) and not _used[k].has(inside) and _get_cell(c, _y + k * _h) == World.AIR:
				good.append(c + d)
	if good.is_empty():
		return
	var c: Vector2i = good[_rng.randi() % good.size()]
	for q in 2:
		_block(c, _y + k * _h + q, World.AIR)


# --- Furniture ----------------------------------------------------------------------

func _free(k: int, c: Vector2i) -> bool:
	return (_code(k, c) >= 0 or _code(k, c) == _WAY) and not _used[k].has(c)


## Whether filling these cells leaves everything around them connected. Checked for each thing put down,
## so no room, door or stair can ever be cut off.
func _harmless(k: int, r: Rect2i) -> bool:
	for b in range(r.position.y, r.end.y):
		for a in range(r.position.x, r.end.x):
			var c := Vector2i(a, b)
			if _code(k, c) < 0 or _used[k].has(c) or _keep[k].has(c):
				return false
	var ring: Array[bool] = []
	for a in range(r.position.x - 1, r.end.x + 1):
		ring.append(_free(k, Vector2i(a, r.position.y - 1)))
	for b in range(r.position.y, r.end.y + 1):
		ring.append(_free(k, Vector2i(r.end.x, b)))
	for a in range(r.end.x - 1, r.position.x - 2, -1):
		ring.append(_free(k, Vector2i(a, r.end.y)))
	for b in range(r.end.y - 1, r.position.y - 1, -1):
		ring.append(_free(k, Vector2i(r.position.x - 1, b)))
	var runs := 0
	for i in ring.size():
		runs += int(ring[i] and not ring[i - 1])
	return runs == 1 or not false in ring # out in the open is fine too


## Puts something down with its back toward a side, its corner cell at c.
func _stand(k: int, kind: String, c: Vector2i, back: Vector2i) -> bool:
	var size: Vector3i = Decor.KINDS[kind]
	if size.y > _h - 1:
		return false
	var side := Vector2i(absi(back.y), absi(back.x))
	var far := c + side * (size.x - 1) - back * (size.z - 1)
	var r := Rect2i(Vector2i(mini(c.x, far.x), mini(c.y, far.y)), (far - c).abs() + Vector2i.ONE)
	if not _harmless(k, r):
		return false
	var p := _at(r.position)
	var q := _at(r.end - Vector2i.ONE)
	if not _arch._prop(kind, mini(p.x, q.x), _y + k * _h, mini(p.y, q.y), _turn(_dir(-back)), _rng.randi() % 6):
		return false
	for b in range(r.position.y, r.end.y):
		for a in range(r.position.x, r.end.x):
			_used[k][Vector2i(a, b)] = true
	return true


func _furnish(k: int) -> void:
	if _o.wear > .5: # rot first: holes you can fall or jump through, never where they would cut anything off
		for n in int((_o.wear - .5) * 5 if k else 0.0):
			var r := Rect2i(_rng.randi_range(2, _la - 4), _rng.randi_range(2, _lb - 4), 2, 2)
			if _harmless(k, r):
				for c: Vector2i in [r.position, r.position + Vector2i(1, 0), r.position + Vector2i(0, 1), r.position + Vector2i(1, 1)]:
					_used[k][c] = true
					_block(c, _y + k * _h - 1, World.AIR)
	for r: Dictionary in _rooms[k].values():
		var plan: Dictionary = ROOMS[r.kind]
		var box := Rect2i(r.cells[0], Vector2i.ONE)
		for c: Vector2i in r.cells:
			box = box.expand(c).expand(c + Vector2i.ONE)
		if plan.has("rows") and mini(box.size.x, box.size.y) >= 5:
			_aisles(k, plan.rows, box)
		if plan.has("mid"):
			_stand(k, plan.mid, box.get_center(), Vector2i.DOWN if box.size.x >= box.size.y else Vector2i.RIGHT)
		var want: float = r.cells.size() * plan.fill * .28
		var next := 0
		for attempt in int(want * 5):
			if want <= 0 or plan.edge.is_empty():
				break
			var c: Vector2i = r.cells[_rng.randi() % r.cells.size()]
			var back: Vector2i = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][_rng.randi() % 4]
			if _code(k, c + back) not in [_WALL, _SKIN]:
				continue
			var kind: String = plan.edge[next % plan.edge.size()]
			if Decor.KINDS[kind].y > 1 and _code(k, c + back) == _SKIN and _window(k, c + back) != "" and _s.win != "high":
				continue # not in front of the window
			if _stand(k, kind, c, back):
				want -= Decor.KINDS[kind].x * Decor.KINDS[kind].z
				next += 1


## Rows with room to walk between them.
func _aisles(k: int, kind: String, box: Rect2i) -> void:
	var size: Vector3i = Decor.KINDS[kind]
	var along := box.size.x >= box.size.y
	var long := maxi(box.size.x, box.size.y)
	var deep := mini(box.size.x, box.size.y)
	var row := 2
	while row + size.z <= deep - 1:
		var t := 1
		while t + size.x <= long - 1:
			if _rng.randf() > _o.wear * .35:
				var c := box.position + (Vector2i(t, row + size.z - 1) if along else Vector2i(row + size.z - 1, t))
				_stand(k, kind, c, Vector2i.DOWN if along else Vector2i.RIGHT)
			t += size.x + int(t % 7 > 4) # a gap now and then
		row += size.z + 2


# --- Loot ---------------------------------------------------------------------------

func _loot() -> int:
	var rooms := []
	var area := 0
	for k in _n:
		for r: Dictionary in _rooms[k].values():
			if r.depth < 99:
				rooms.append(r)
				r.count = 0
				area += r.cells.size()
	if rooms.is_empty() or _o.amount <= 0:
		return 0
	var count := maxi(1, roundi(pow(area, .62) / 8.0 * _o.amount))
	var chests := maxi(1, roundi(count * .18)) if _o.mix.get("chest", 1.0) > 0 else 0
	var placed := 0
	for n in count:
		var best := {}
		var total := 0.0
		for r: Dictionary in rooms: # a weighted draw
			var w: float = (.15 + ROOMS[r.kind].worth) * sqrt(r.cells.size())
			match _o.spread:
				"climb": w *= pow((r.k + 1.0) / _n, 2)
				"deep": w *= pow(1.0 + r.depth + r.k * .5, 2)
				"hoard": w *= 1.0 if r.kind != "vault" else (1000.0 if n < ceili(count * .6) else 0.0)
			if n < chests: # the best of it goes where it is hardest to get
				w *= (1.0 + r.depth) * (1.0 + r.k) * (.2 + ROOMS[r.kind].worth)
			if r.kind != "vault":
				w /= 1.0 + r.count * r.count * 2.0
			total += w
			if _rng.randf() * total < w:
				best = r
		if best and _lay(best, "chest" if n < chests else _kind_in(best)):
			best.count += 1
			placed += 1
	if _n > 2 and _s.roof == "flat" and _core.flights == _n and _o.wear <= .85: # worth the climb
		for attempt in 30:
			var c := Vector2i(_rng.randi_range(1, _la - 2), _rng.randi_range(1, _lb - 2))
			if _code(_n - 1, c) in [_WALL, _WAY] or _code(_n - 1, c) >= 0 and not _on_stairs(c):
				if _get_cell(c, _y + _n * _h) == World.AIR:
					_note(c, _n, "chest" if chests else _kind_in({kind = "roof"}), 1.0)
					placed += 1
					break
	return placed


func _kind_in(r: Dictionary) -> String:
	var pool: Dictionary = ROOMS[r.kind].loot.duplicate()
	for kind: String in _o.mix:
		if kind != "chest":
			pool[kind] = pool.get(kind, .5) * _o.mix[kind]
	var total := 0.0
	var best := "scrap"
	for kind: String in pool:
		total += pool[kind]
		if pool[kind] > 0 and _rng.randf() * total < pool[kind]:
			best = kind
	return best


## On a free bit of floor, rather by a wall than in the doorway.
func _lay(r: Dictionary, kind: String) -> bool:
	var best := Vector2i(-1, -1)
	var score := -1.0
	for attempt in 14:
		var c: Vector2i = r.cells[_rng.randi() % r.cells.size()]
		if _used[r.k].has(c) or _on_stairs(c) or _get_cell(c, _y + r.k * _h) != World.AIR or _get_cell(c, _y + r.k * _h - 1) == World.AIR:
			continue
		var s := _rng.randf() - (2.0 if _keep[r.k].has(c) else 0.0)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			s += .5 * float(not _free(r.k, c + d))
		if s > score:
			score = s
			best = c
	if best.x < 0:
		return false
	_used[r.k][best] = true
	_note(best, r.k, kind, (1.0 if r.kind == "vault" else 0.0) + (.5 if kind == "chest" else 0.0) + (.5 * r.k / _n if _o.spread == "climb" else 0.0))
	return true


func _note(c: Vector2i, k: int, kind: String, better: float) -> void:
	var p := _at(c)
	_arch._here.spots.append({at = Vector3(p.x + .5, _y + k * _h, p.y + .5), kind = kind, tier = clampi(floori(_o.quality + better + _rng.randf()), 1 if kind == "tech" else 0, 3)})


# --- Ruin ---------------------------------------------------------------------------

## The top comes off, more on one side than on the other.
func _collapse() -> void:
	var ragged := FastNoiseLite.new()
	ragged.seed = _rng.randi()
	ragged.frequency = .11
	var left: float = (_n * _h) * (1.25 - _o.wear * .75)
	var lean := Vector2.from_angle(_rng.randf() * TAU) * .5
	for b in _lb:
		for a in _la:
			var c := Vector2i(a, b)
			var most := maxf(3, left + ragged.get_noise_2d(a, b) * 9 + lean.dot(Vector2(a - _la * .5, b - _lb * .5)))
			for y in range(_y + int(most), _y + _n * _h + 5):
				_block(c, y, World.AIR)
	_arch._here.spots = _arch._here.spots.filter(func(s: Dictionary) -> bool: return _arch.w.block(Vector3i((s.at as Vector3 + Vector3.UP * .1).floor()) + Vector3i.DOWN) != World.AIR)
