class_name Architect
## Puts up everything people left behind: buildings with real rooms, floors and stairs, and the loot in them.
## Runs once, on the host, while the map is made.

enum { NORTH, EAST, SOUTH, WEST }
const GLASS_WALLS := [World.OFFICE, World.OFFICE_DARK, World.OFFICE_TAN]
const OFFICE_STUFF := ["desk", "desk", "shelf", "couch", "rack", "table"]
const WORKSHOP := ["barrels", "crates", "shelf", "locker"]

## For the content list.
const ABOUT := {
	"Old Downtown": "Streets of stuck traffic between six climbable towers, 6 to 10 storeys, one of which lost its top, a parking garage, a square, and four of the buildings below. Every run deals them out to different lots. Better loot higher up, a chest on most roofs, and ropes down the sides",
	"Cul-de-Sac Acres": "Two-storey houses with attics, back fences and a corner shop. One family dug a bunker behind the house",
	"The Unplugged Station": "Turbine hall with a gallery around it, control rooms, a fenced switchyard, and two cooling towers you can walk into between the legs",
	"Silent Mode Penitentiary": "Stone walls 7 m high, four ladder towers, three floors of cells, and a vault under the yard",
	"Fort Deprecated": "Fenced army base: hangar, barracks, headquarters, lookouts, trucks and containers",
	"Floodgate Dam": "Three dark galleries inside, joined by stairs from the powerhouse at its foot to the road along the top. A lake behind it, with a jetty",
	"The Long Arch": "The bridge between the hills and the high plateau. The quick way to the prison and the base",
	"The Data Mine": "A terraced pit with a ramp spiralling down to old workings, which come out again by the road",
	"Hollow Hill": "Caves with four ways in, and a lookout on top",
	"Offline Woods": "Dense pines with four cabins",
	"Cartridge Slots": "Red canyons 18 m deep and 3 or 4 m wide, with dead ends worth finding. Plank bridges cross the top",
	"The Last Commute": "A pile-up at the crossroads: trucks, a bus and cars. The closest place to home",
	"Last Chance Gas": "Two pumps and a shop",
}

var w: World
var rng: RandomNumberGenerator
var _here := {} # the place being built


## Buildings worth a detour. Each run has some of them downtown, and others out on their own.
## size, storeys, what only this kind of place has for the pile, and what is parked outside.
const SPECIALS: Array[Dictionary] = [
	{name = "Overdue Library", style = "library", size = Vector2i(22, 16), n = 2, holds = [Items.BOOKS, Items.BOOKS, Items.BOOKS], more = {spread = "deep"}, yard = ["lamp", "car"]},
	{name = "Pen & Paper School", style = "school", size = Vector2i(23, 19), n = 2, holds = [Items.BOOKS, Items.BOOKS, Items.EXPERT], more = {}, yard = ["bus", "lamp"]},
	{name = "The Cartridge Exchange", style = "gameshop", size = Vector2i(18, 14), n = 1, holds = [Items.GPU, Items.RAM], more = {amount = 1.3}, yard = ["car", "billboard"]},
	{name = "Insert Coin Arcade", style = "arcade", size = Vector2i(22, 14), n = 1, holds = [Items.RAM, Items.TUBE], more = {amount = 1.1}, yard = ["van", "car"]},
	{name = "The Last Picture House", style = "cinema", size = Vector2i(23, 18), n = 2, holds = [Items.ART, Items.TUBE, Items.TUBE], more = {}, yard = ["billboard", "car"]},
	{name = "Museum of Buttons", style = "museum", size = Vector2i(22, 18), n = 2, holds = [Items.ART, Items.ART, Items.EXPERT], more = {spread = "hoard"}, yard = ["statue", "lamp"]},
	{name = "Second Opinion Clinic", style = "clinic", size = Vector2i(20, 15), n = 2, holds = [Items.EXPERT], more = {mix = {supply = 2.0}}, yard = ["van", "van"]},
	{name = "Mall of Yesterday", style = "shop", size = Vector2i(23, 18), n = 2, holds = [Items.ART], more = {shape = "box", amount = 1.0}, yard = ["car", "wreck"]},
	{name = "Hot Type Printworks", style = "works", size = Vector2i(20, 15), n = 1, holds = [Items.BOOKS, Items.EXPERT], more = {amount = 1.2}, yard = ["truck", "crates"]},
	{name = "B-Side Records", style = "shop", size = Vector2i(14, 11), n = 2, holds = [Items.ART, Items.TUBE], more = {amount = 1.3}, yard = ["car", "lamp"]},
]
const LONERS: Array[Dictionary] = [
	{name = "No Vacancy Motel", style = "motel", size = Vector2i(24, 11), n = 2, holds = [], more = {shape = "box"}, yard = ["car", "billboard", "wreck"]},
	{name = "Free-Range Farm", style = "barn", size = Vector2i(16, 12), n = 1, holds = [Items.EXPERT], more = {amount = 1.3}, yard = ["barrels", "digger", "crates"]},
	{name = "Radio Static", style = "office", size = Vector2i(12, 11), n = 3, holds = [Items.TUBE, Items.EXPERT], more = {mix = {tech = 3.0}, shape = "box"}, yard = ["dish", "van"]},
	{name = "Grandpa's Workshop", style = "works", size = Vector2i(14, 11), n = 1, holds = [Items.TUBE], more = {amount = 1.5}, yard = ["truck", "barrels", "crates"]},
	{name = "Bottomless Diner", style = "shop", size = Vector2i(16, 9), n = 1, holds = [], more = {shape = "box", mix = {supply = 2.0}}, yard = ["truck", "car", "billboard"]},
	{name = "The Unfinished Condos", style = "flats", size = Vector2i(18, 15), n = 5, holds = [Items.DRIVE], more = {wear = .9, spread = "climb"}, yard = ["digger", "container"]},
]
var _left: Array = [] # specials nobody has used yet this run


func _init(world: World, dice: RandomNumberGenerator) -> void:
	w = world
	rng = dice


func build() -> void:
	_downtown()
	_suburb()
	_power_station()
	_prison()
	_base()
	_dam()
	_bridge()
	_quarry()
	_woods()
	_canyon()
	_wrecks()
	_loners()
	w.decor.prune(w)
	_tidy()
	w.decor.landmark("river", Vector3.ZERO)


## Loot that ended up inside something moves to the nearest free bit of floor.
func _tidy() -> void:
	for p in w.places:
		for s: Dictionary in p.spots.duplicate():
			var c := Vector3i((s.at + Vector3.UP * .6).floor()) # smooth ground can lie a little below its cell
			if w.block(c) == World.AIR:
				continue
			p.spots.erase(s)
			for off: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(2, 0, 0), Vector3i(-2, 0, 0), Vector3i(0, 0, 2), Vector3i(0, 0, -2), Vector3i(3, 0, 0), Vector3i(0, 0, 3), Vector3i(-3, 0, 0), Vector3i(0, 0, -3)]:
				if w.block(c + off) == World.AIR and w.block(c + off + Vector3i.DOWN) != World.AIR:
					s.at += Vector3(off)
					p.spots.append(s)
					break


# --- Tools --------------------------------------------------------------------

## r is half the width and half the depth. tier 0 to 3: how good the loot gets, and how far it is to carry it home.
func _place(name: String, at: Vector3, r: Vector2, tier: int) -> void:
	_here = {name = name, at = at, r = r, tier = tier, spots = []}
	w.places.append(_here)


## Somewhere loot can turn up. kind: chest, gear, tech, supply, fuel, scrap.
func _spot(x: float, y: float, z: float, kind: String, better := 0) -> void:
	_here.spots.append({at = Vector3(x + .5, y, z + .5), kind = kind, tier = mini(_here.tier + better, 3)})


func _put(x: int, y: int, z: int, b: int) -> void:
	if x < 2 or z < 2 or y < 1 or x > World.SX - 3 or z > World.SZ - 3 or y > World.SY - 4:
		return
	var i := World.idx(x, y, z)
	w.vox[i] = b
	w.den[i] = mini(w.den[i], 50 if b == World.AIR else 120)


func _fill(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, b: int) -> void:
	for y in range(y0, y1 + 1):
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				_put(x, y, z, b)


func _cell(x: int, y: int, z: int) -> int:
	return w.block(Vector3i(x, y, z))


## Levels the ground under something, easing into what is around it.
func _pad(r: Rect2i, y: int, skin: int, ease := 4) -> void:
	for z in range(r.position.y - ease, r.end.y + ease):
		for x in range(r.position.x - ease, r.end.x + ease):
			var out := Atlas._in(r, x, z, ease)
			if out <= 0 or x < 2 or z < 2 or x > World.SX - 3 or z > World.SZ - 3:
				continue
			w._column(x, z, lerpf(w.ground(x + .5, z + .5), y, out) if out < 1 else float(y), skin if out >= 1 else World.DIRT)


## Props, if they fit.
func _prop(kind: String, x: int, y: int, z: int, turn := 0, look := -1) -> bool:
	return w.decor.add(w, kind, Vector3i(x, y, z), turn, look if look >= 0 else rng.randi() % 6)


## On whatever ground is there, if it is level enough.
func _drop(kind: String, x: int, z: int, turn := 0, look := -1) -> bool:
	return _prop(kind, x, w.top_y(x, z), z, turn, look)


## A building. o: r (outer walls), y, n storeys, h storey height, wall, floor, win ("band", "holes", "shop", "none"),
## doors [[side, offset, width]], roof ("flat", "gable", "open"), stuff, rooms (how wide), loot [kinds], chance, cut (crumbles above this height).
func _house(o: Dictionary) -> void:
	o.merge({n = 1, h = 4, floor = World.TILE, win = "holes", doors = [[SOUTH, 3, 2]], roof = "flat", stuff = OFFICE_STUFF, rooms = 7, loot = ["supply", "scrap", "gear"], chance = .5, cut = 99.0, gone = .3})
	var r: Rect2i = o.r
	var y0: int = o.y
	var h: int = o.h
	var x1 := r.end.x - 1
	var z1 := r.end.y - 1
	var sill: int = {World.OLD_BRICK: World.SILL_BRICK, World.SIDING: World.SILL_WOOD, World.SIDING_BLUE: World.SILL_WOOD, World.SIDING_GREEN: World.SILL_WOOD, World.SIDING_RED: World.SILL_WOOD}.get(o.wall, World.SILL)
	# Floors: one under everything, one on top of every storey.
	for k in range(o.n + 1):
		if k == o.n and o.roof != "flat" and o.h > 3:
			break
		for z in range(r.position.y, z1 + 1):
			for x in range(r.position.x, x1 + 1):
				if k == 0 or (x > r.position.x and z > r.position.y and x < x1 and z < z1):
					_put(x, y0 + k * h - 1, z, o.floor)
	# Outer walls.
	for k in o.n:
		for side in 4:
			var long := r.size.x if side % 2 == 0 else r.size.y
			for t in long:
				var x: int = [r.position.x + t, x1, r.position.x + t, r.position.x][side]
				var z: int = [r.position.y, r.position.y + t, z1, r.position.y + t][side]
				var hole := false
				if t > 0 and t < long - 1:
					match o.win:
						"band": hole = t % 5 != 0
						"shop": hole = k == 0 and t % 6 != 0 or k > 0 and t % 3 == 1
						"holes": hole = t % 4 == 2 or (t % 4 == 1 and long > 9)
				for q in h:
					var b: int = o.wall
					if hole and q < h - 1:
						var pane := World.AIR if rng.randf() < o.gone else World.GLASS
						if q > 0:
							b = pane
						elif o.win != "shop" or k > 0:
							b = sill
						else:
							b = pane
					_put(x, y0 + k * h + q, z, b)
	for d: Array in o.doors:
		for t in int(d[2]):
			var x: int = [r.position.x + d[1] + t, x1, r.position.x + d[1] + t, r.position.x][d[0]]
			var z: int = [r.position.y, r.position.y + d[1] + t, z1, r.position.y + d[1] + t][d[0]]
			for q in (d[3] if d.size() > 3 else mini(3, h - 1)):
				_put(x, y0 + q, z, World.AIR)
	# Stairs: two flights side by side, turning back on each other.
	var keep := {} # cells of the plan that must stay clear
	var wide := 2 if r.size.x > 13 and r.size.y > 9 else 1
	var sx := r.position.x + 2
	var sz := r.position.y + 1
	if o.doors.any(func(d: Array) -> bool: return d[0] == NORTH):
		sz = r.end.y - 1 - wide * 2
	var flights: int = o.n if o.roof == "flat" and o.n > 1 else o.n - 1
	if o.has("up"): # always or never a way onto the roof
		flights = o.n if o.up else o.n - 1
	if flights > 0:
		for x in range(sx - 1, sx + h + 2):
			for z in range(sz - 1, sz + wide * 2 + 1):
				keep[Vector2i(x, z)] = true
	for k in flights:
		var back := k % 2 == 1
		for q in h:
			var x := sx + (h - 1 - q if back else q)
			for lane in wide:
				var z := sz + lane + (wide if back else 0)
				_put(x, y0 + k * h + q, z, World.STEP3 if back else World.STEP1)
				if q > 0 and q < h - 1: # the top step sits in the hole itself
					_put(x, y0 + (k + 1) * h - 1, z, World.AIR)
	for d: Array in o.doors: # nothing in the doorway
		for t in range(-1, d[2] + 1):
			for deep in 4:
				var x: int = [r.position.x + d[1] + t, x1 - deep, r.position.x + d[1] + t, r.position.x + deep][d[0]]
				var z: int = [r.position.y + deep, r.position.y + d[1] + t, z1 - deep, r.position.y + d[1] + t][d[0]]
				keep[Vector2i(x, z)] = true
	# Rooms, furniture, and things worth climbing for.
	for k in o.n:
		var y: int = y0 + k * h
		var taken := keep.duplicate()
		var bays: Array = [r.position.x]
		if o.rooms > 0:
			var x: int = r.position.x + o.rooms
			while x < x1 - 2:
				bays.append(x)
				var gap := rng.randi_range(r.position.y + 2, z1 - 3)
				if flights > 0 and x < sx + h + 2: # the way past the stairs
					gap = z1 - 2 if sz < r.get_center().y else r.position.y + 1
				for z in range(r.position.y + 1, z1):
					if keep.has(Vector2i(x, z)):
						continue
					taken[Vector2i(x, z)] = true
					for q in h:
						if (q > 1 or z < gap or z > gap + 1) and not _cell(x, y + q, z) >= World.STEP0:
							if q < h - 1 or _cell(x, y + q, z) == World.AIR:
								_put(x, y + q, z, World.PLASTER)
				for dx in [-1, 0, 1]:
					for dz in 2:
						taken[Vector2i(x + dx, gap + dz)] = true
				x += o.rooms
		bays.append(x1)
		for b in bays.size() - 1:
			var room := Rect2i(bays[b] + 1, r.position.y + 1, bays[b + 1] - bays[b] - 1, r.size.y - 2)
			for n in maxi(1, room.get_area() / 15):
				_furnish(room, y, taken, o.stuff)
			for n in maxi(1, room.get_area() / 60):
				if rng.randf() < o.chance:
					_hide(room, y, taken, o.loot, int(k >= 3) + int(k >= 6))
	var top: int = y0 + o.n * h
	match o.roof:
		"flat":
			for x in range(r.position.x, x1 + 1):
				for z in range(r.position.y, z1 + 1):
					if x == r.position.x or z == r.position.y or x == x1 or z == z1:
						_put(x, top, z, sill)
			if flights == o.n and o.n > 2:
				var taken := keep.duplicate()
				_hide(r.grow(-2), top, taken, ["chest"], 1)
		"gable": _gable(r, top, o.wall)
	if o.cut < 99:
		var ragged := FastNoiseLite.new()
		ragged.seed = rng.randi()
		ragged.frequency = .11
		for y in range(y0 + 3, top + 2):
			for z in range(r.position.y, z1 + 1):
				for x in range(r.position.x, x1 + 1):
					if y > y0 + o.cut + ragged.get_noise_2d(x, z) * 9 + (x - r.position.x) * .7:
						_put(x, y, z, World.AIR)
		_here.spots = _here.spots.filter(func(s: Dictionary) -> bool: return w.block(Vector3i((s.at as Vector3).floor()) + Vector3i.DOWN) != World.AIR)


## A made-up building, different inside every run. Its loot is as good as the place it stands in, unless told otherwise. See Maker.
func _make(lot: Rect2i, y: int, storeys: int, style: String, front: int, more := {}) -> Dictionary:
	var o := {lot = lot, y = y, storeys = storeys, style = style, front = front, seed = rng.randi(), quality = _here.tier - .4, amount = .7}
	o.merge(more, true)
	return Maker.new(self).make(o)


func _furnish(room: Rect2i, y: int, taken: Dictionary, stuff: Array) -> void:
	for attempt in 8 if not stuff.is_empty() else 0:
		var kind: String = stuff[rng.randi() % stuff.size()]
		var turn := rng.randi() % 4
		var size: Vector3i = Decor.KINDS[kind]
		if turn % 2:
			size = Vector3i(size.z, size.y, size.x)
		if size.x > room.size.x or size.z > room.size.y:
			continue
		# Backs go against a wall.
		var x := rng.randi_range(room.position.x, room.end.x - size.x)
		var z := rng.randi_range(room.position.y, room.end.y - size.z)
		match turn:
			0: z = room.end.y - size.z
			1: x = room.position.x
			2: z = room.position.y
			3: x = room.end.x - size.x
		var free := true
		for dz in size.z:
			for dx in size.x:
				free = free and not taken.has(Vector2i(x + dx, z + dz))
		if free and _prop(kind, x, y, z, turn):
			for dz in size.z:
				for dx in size.x:
					taken[Vector2i(x + dx, z + dz)] = true
			return


func _hide(room: Rect2i, y: int, taken: Dictionary, loot: Array, better := 0) -> void:
	for attempt in 12:
		var c := Vector2i(rng.randi_range(room.position.x, room.end.x - 1), rng.randi_range(room.position.y, room.end.y - 1))
		if not taken.has(c) and _cell(c.x, y, c.y) == World.AIR and _cell(c.x, y - 1, c.y) != World.AIR:
			taken[c] = true
			_spot(c.x, y, c.y, loot[rng.randi() % loot.size()], better)
			return


## A pitched roof over r, its ridge along the longer side.
func _gable(r: Rect2i, y: int, wall: int) -> void:
	var along := r.size.x >= r.size.y # ridge runs along x
	var deep := r.size.y if along else r.size.x
	var long := r.size.x if along else r.size.y
	for k in ceili(deep * .5):
		for t in range(-1, long + 1):
			for side in 2:
				var d := k if side == 0 else deep - 1 - k
				var x := r.position.x + (t if along else d)
				var z := r.position.y + (d if along else t)
				if k == deep - 1 - k: # the ridge itself
					_put(x, y + k - 1, z, World.BOARDS)
					break
				if along:
					_put(x, y + k, z, World.TILT2 if side == 0 else World.TILT0)
				else:
					_put(x, y + k, z, World.TILT1 if side == 0 else World.TILT3)
		for d in range(k + 1, deep - 1 - k): # the gable ends
			for t: int in [0, long - 1]:
				_put(r.position.x + (t if along else d), y + k, r.position.y + (d if along else t), wall)


## A wall around an area, with gaps for gates: [side, offset, width].
func _ring(r: Rect2i, y: int, high: int, b: int, gates: Array, on_ground := false) -> void:
	for side in 4:
		var long := r.size.x if side % 2 == 0 else r.size.y
		for t in long:
			if gates.any(func(g: Array) -> bool: return g[0] == side and t >= g[1] and t < g[1] + g[2]):
				continue
			var x: int = [r.position.x + t, r.end.x - 1, r.position.x + t, r.position.x][side]
			var z: int = [r.position.y, r.position.y + t, r.end.y - 1, r.position.y + t][side]
			var base := w.top_y(x, z) if on_ground else y
			for q in high:
				if _cell(x, base + q, z) == World.AIR:
					_put(x, base + q, z, b)


## A lookout on legs, with a ladder up the middle of one side.
func _lookout(x: int, z: int, y: int, high: int, post := World.COLUMN, deck := World.BOARDS, loot := "gear") -> void:
	for c: Vector2i in [Vector2i(0, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(4, 4)]:
		for q in high + 3:
			_put(x + c.x, y + q, z + c.y, post)
	for dz in 5:
		for dx in 5:
			if dx != 2 or dz != 0:
				_put(x + dx, y + high - 1, z + dz, deck)
			_put(x + dx, y + high + 3, z + dz, deck)
			if (dx == 0 or dz == 0 or dx == 4 or dz == 4) and _cell(x + dx, y + high, z + dz) == World.AIR and not (dx == 2 and dz == 0):
				_put(x + dx, y + high, z + dz, World.RAIL)
	for q in high + 1:
		_ladder(Vector3i(x + 2, y + q, z), 0)
		if q < high:
			_put(x + 2, y + q, z + 1, post if q % 3 == 1 else _cell(x + 2, y + q, z + 1))
	_spot(x + 2, y + high, z + 2, loot, 1)


func _ladder(c: Vector3i, turn: int, b := World.LADDER) -> void:
	_put(c.x, c.y, c.z, b)
	var i := World.idx(c.x, c.y, c.z)
	w.face[i] = turn
	w.made.append(i)


# --- Places -------------------------------------------------------------------

func _downtown() -> void:
	const Y := 16
	var at := Atlas.DOWNTOWN.position
	_place("Old Downtown", Vector3(442, Y, 264), Vector2(52, 60), 2)
	var lots := []
	for row: int in [3, 32, 61, 90]:
		for col: int in [4, 36, 68]:
			lots.append(Rect2i(at + Vector2i(col, row), Vector2i(24, 22)))
	# Which building stands on which lot is different every run.
	_left = SPECIALS.duplicate()
	_deal(_left)
	var deck: Array = ["office", "office", "office", "flats", "flats", "ruin", "garage", "square"]
	for n in 4:
		deck.append(_left.pop_back())
	_deal(deck)
	var town := _here
	var square := Rect2i()
	for n in 12:
		@warning_ignore("integer_division")
		var row := n / 3
		var front: int = [SOUTH, [NORTH, SOUTH][rng.randi() % 2], [NORTH, SOUTH][rng.randi() % 2], NORTH][row]
		var lot: Rect2i = lots[n]
		if deck[n] is Dictionary:
			var it: Dictionary = deck[n]
			var size: Vector2i = it.size
			var r := Rect2i(lot.position + Vector2i((24 - size.x) / 2, 0 if front == NORTH else 21 - size.y), size)
			_special(it, r, Y, it.n, front, 2)
			_here = town
			continue
		match deck[n]:
			"office": _make(Rect2i(lot.position + Vector2i(1, 1), Vector2i(20 + rng.randi() % 3, 19)), Y, rng.randi_range(8, 10), "office", front, {spread = ["climb", "climb", "hoard"][rng.randi() % 3], mix = {tech = 1.7}})
			"flats": _make(Rect2i(lot.position + Vector2i(1, 1), Vector2i(18 + rng.randi() % 3, 19)), Y, rng.randi_range(6, 8), "flats", front, {spread = ["deep", "climb"][rng.randi() % 2]})
			"ruin": # it lost an argument with a data centre
				_make(Rect2i(lot.position, Vector2i(23, 21)), Y, 9, "office", front, {wear = .95, shape = "box", look = [World.OFFICE_TAN, World.OFFICE_TAN, World.OFFICE_TAN]})
			"garage": _garage(lot)
			"square": square = lot
	# A square with a statue, and a lot nobody built on.
	for z in range(square.position.y, square.end.y):
		for x in range(square.position.x, square.end.x):
			w.vox[World.idx(x, Y - 1, z)] = World.GRASS if (x + z) % 11 and Vector2(x - square.get_center().x, z - square.get_center().y).length() > 5 else World.STONE
	_prop("statue", square.get_center().x - 1, Y, square.get_center().y - 1, 2)
	_spot(square.get_center().x + 3, Y, square.get_center().y, "chest")
	_prop("tent", square.position.x + 3, Y, square.position.y + 3, 1)
	_spot(square.position.x + 7, Y, square.position.y + 4, "supply")
	for side: Array in [[401, 233, 0], [425, 300, 2], [457, 232, 0], [457, 264, 1], [425, 264, 3], [401, 264, 1], [480, 264, 3], [425, 206, 0], [457, 300, 2]]:
		_prop("lamp", side[0], Y, side[1], side[2])
	for k in 26: # traffic that never cleared
		var along := rng.randi() % 2 == 0
		var x: int = rng.randi_range(at.x, at.x + 96) if along else at.x + [30, 62][rng.randi() % 2] + rng.randi_range(-1, 2)
		var z: int = at.y + [27, 56, 85][rng.randi() % 3] + rng.randi_range(-1, 2) if along else rng.randi_range(at.y, at.y + 110)
		_prop(["car", "car", "wreck", "van", "wreck"][rng.randi() % 5], x, Y, z, (1 if along else 0) + 2 * (rng.randi() % 2))
	_prop("bus", 424, Y, 285, 0)
	_prop("truck", 440, Y, 262, 1)
	_drop("billboard", 389, 250, 3, 0)


## Like Array.shuffle(), but the same for the same seed.
func _deal(all: Array) -> void:
	for n in range(all.size() - 1, 0, -1):
		var k := rng.randi() % (n + 1)
		var was: Variant = all[n]
		all[n] = all[k]
		all[k] = was


## A named building that is a place of its own.
func _special(it: Dictionary, r: Rect2i, y: int, n: int, front: int, tier: int) -> void:
	_place(it.name, Vector3(r.get_center().x, y, r.get_center().y), Vector2(r.size) * .5 + Vector2(3, 3), tier)
	_here.minor = true
	_here.holds = it.holds
	_make(r, y, n, it.style, front, it.more)


## Buildings on their own, somewhere new every run: wherever the land is level and nothing else is near.
func _loners() -> void:
	var deck: Array = _left.slice(0, 4) + LONERS
	_deal(deck)
	var mine: Array[Vector2] = []
	for it: Dictionary in deck.slice(0, 8):
		for attempt in 160:
			var turned := rng.randi() % 2 == 1
			var size: Vector2i = Vector2i(it.size.y, it.size.x) if turned else it.size
			var r := Rect2i(Vector2i(rng.randi_range(34, World.SX - 60), rng.randi_range(34, World.SZ - 60)), size)
			var mid := Vector2(r.get_center())
			if mid.distance_to(Vector2(Atlas.MID)) < 50 or mine.any(func(q: Vector2) -> bool: return q.distance_to(mid) < 62):
				continue
			if w.places.any(func(p: Dictionary) -> bool: return absf(p.at.x - mid.x) < p.r.x + 17 and absf(p.at.z - mid.y) < p.r.y + 17):
				continue
			var low := 99
			var high := 0
			var fine := true
			for z in range(r.position.y - 5, r.end.y + 6, 3):
				for x in range(r.position.x - 5, r.end.x + 6, 3):
					var top := w.top_y(x, z)
					low = mini(low, top)
					high = maxi(high, top)
					fine = fine and w.block(Vector3i(x, top - 1, z)) in [World.GRASS, World.DIRT, World.SAND, World.STONE] and Atlas.water(x, z) < top - 1
			if not fine or high - low > 4:
				continue
			@warning_ignore("integer_division")
			var y := (low + high) / 2
			_pad(r.grow(4), y, World.DIRT, 5)
			var front: int = ([EAST, WEST] if turned else [NORTH, SOUTH])[rng.randi() % 2]
			_special(it, r, y, it.n, front, 1)
			mine.append(mid)
			for kind: String in it.yard:
				for nudge in 6:
					var side := rng.randi() % 4
					var along := rng.randf()
					var at := Vector2i(lerpf(r.position.x, r.end.x - 4, along), [r.position.y - 8, 0, r.end.y + 3, 0][side]) if side % 2 == 0 else Vector2i([0, r.end.x + 3, 0, r.position.x - 9][side], lerpf(r.position.y, r.end.y - 4, along))
					if side != front and _drop(kind, at.x, at.y, rng.randi() % 4, 5 if kind == "billboard" else -1):
						break
			break


## Ramps between open decks, full of cars.
func _garage(lot: Rect2i) -> void:
	const Y := 16
	var r := Rect2i(lot.position, Vector2i(24, 20))
	for k in 4:
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				_put(x, Y - 1 + k * 4, z, World.MASS if k else World.TILE)
				if k and (x == r.position.x or z == r.position.y or x == r.end.x - 1 or z == r.end.y - 1):
					_put(x, Y + k * 4, z, World.SILL)
		if k < 3:
			for z in range(r.position.y, r.end.y, 6):
				for x in range(r.position.x, r.end.x, 6):
					_fill(x, Y + k * 4, z, x, Y + k * 4 + 2, z, World.COLUMN)
	for k in 3:
		var x0: int = r.position.x + (8 if k % 2 == 0 else 15)
		var dir := 1 if k % 2 == 0 else -1
		for q in 4:
			for dz in 4:
				_put(x0 + q * dir, Y + k * 4 + q, r.position.y + 1 + dz, World.STEP1 if dir > 0 else World.STEP3)
				if q and q < 3:
					_put(x0 + q * dir, Y + 3 + k * 4, r.position.y + 1 + dz, World.AIR)
		for n in 4:
			_prop(["car", "wreck", "car", "van"][rng.randi() % 4], r.position.x + 2 + n * 5 + rng.randi() % 2, Y + k * 4, r.position.y + 12 + rng.randi() % 3, rng.randi() % 2 * 2)
		_spot(r.position.x + 21, Y + k * 4, r.position.y + 9, ["fuel", "scrap", "gear"][k])
	_spot(r.position.x + 20, Y + 12, r.position.y + 15, "chest", 1)


func _suburb() -> void:
	const Y := 18
	_place("Cul-de-Sac Acres", Vector3(410, Y, 417), Vector2(60, 45), 1)
	for x in range(352, 466): # the street, and its round end
		for z in range(414, 421):
			w.vox[World.idx(x, w.top_y(x, z) - 1, z)] = World.ASPHALT
	for z in range(405, 430):
		for x in range(450, 470):
			if Vector2(x - 460, z - 417).length() < 9.5:
				w.vox[World.idx(x, w.top_y(x, z) - 1, z)] = World.ASPHALT
	var paints := [World.SIDING, World.SIDING_BLUE, World.SIDING_GREEN, World.SIDING_RED]
	for k in 10:
		var north := k < 5
		var x := 358 + (k % 5) * 20 + rng.randi() % 3
		var size := Vector2i(12 + rng.randi() % 3, 9 + rng.randi() % 2)
		var r := Rect2i(Vector2i(x, 402 - size.y if north else 433), size)
		if k == 9:
			_prop("container", x, Y, 436, 0)
			_spot(x + 5, Y, 438, "gear")
			continue
		var paint: int = paints[(k * 3 + rng.randi() % 2) % 4]
		_make(r, Y, 2, "house", SOUTH if north else NORTH, {look = [paint, paint if k % 3 else World.OLD_BRICK, paint], amount = 1.0, wear = .45})
		var yard := 404 if north else 427
		_prop("car" if k % 3 else "wreck", x + 9, Y, yard, 0)
		for fx in range(r.position.x - 2, r.end.x + 3): # back fences
			var fz := r.position.y - 9 if north else r.end.y + 8
			if rng.randf() < .8 and _cell(fx, Y, fz) == World.AIR and _cell(fx, Y - 1, fz) != World.AIR:
				_put(fx, Y, fz, World.SIDING)
		if k == 2: # one family saw it coming
			var bx := r.position.x + 4
			var bz := r.position.y - 7
			_fill(bx, Y - 6, bz, bx + 6, Y - 2, bz + 5, World.MASS)
			_fill(bx + 1, Y - 5, bz + 1, bx + 5, Y - 3, bz + 4, World.AIR)
			_fill(bx + 1, Y - 2, bz + 1, bx + 1, Y - 1, bz + 1, World.AIR)
			for q in 5:
				_ladder(Vector3i(bx + 1, Y - 5 + q, bz + 1), 3)
			_spot(bx + 4, Y - 5, bz + 2, "chest", 2)
			_spot(bx + 3, Y - 5, bz + 4, "supply", 1)
	_make(Rect2i(444, 388, 18, 10), Y, 1, ["shop", "gameshop", "clinic"][rng.randi() % 3], SOUTH, {amount = 1.3, shape = "box"}) # the corner shop
	for x: int in [372, 398, 424]:
		_prop("lamp", x, w.top_y(x, 412), 412, 2)
	_drop("billboard", 346, 404, 3, 1)


func _power_station() -> void:
	const Y := 15
	_place("The Unplugged Station", Vector3(427, Y, 108), Vector2(46, 39), 2)
	for c: Vector3 in [Vector3(400, Y, 88), Vector3(426, Y, 88)]:
		w.decor.landmark("cooler", c)
		for n in 40: # the shell is solid, apart from the gaps between its legs
			var a := TAU * n / 40
			for y in range(0, 28):
				if y > 2 or n % 5 < 2:
					var far := Decor.waist(y) - .3
					_put(floori(c.x + cos(a) * far), Y + y, floori(c.z + sin(a) * far), World.SHELL)
		_spot(c.x, Y, c.z, "chest", 1)
		_spot(c.x + 3, Y, c.z - 2, "scrap")
	w.decor.landmark("chimney", Vector3(450, Y, 86))
	_fill(448, Y, 84, 451, Y + 30, 87, World.SHELL)
	# The turbine hall, with a gallery all the way around.
	var r := Rect2i(392, 112, 50, 24)
	_house({r = r, y = Y, n = 1, h = 14, wall = World.SHEET, win = "none", doors = [[SOUTH, 10, 5, 4], [SOUTH, 34, 5, 4], [EAST, 10, 3]], rooms = 0, stuff = WORKSHOP, loot = ["scrap", "fuel", "tech"], chance = .9})
	for x in range(r.position.x + 1, r.end.x - 1):
		for z in range(r.position.y + 1, r.end.y - 1):
			var d := mini(mini(x - r.position.x, r.end.x - 1 - x), mini(z - r.position.y, r.end.y - 1 - z))
			if d < 4:
				_put(x, Y + 5, z, World.GRATE)
			if d == 3:
				_put(x, Y + 6, z, World.RAIL)
			if d == 3 and (x + z) % 8 == 0:
				_fill(x, Y, z, x, Y + 4, z, World.COLUMN)
	for q in 6:
		for lane in 2:
			_put(r.position.x + 12 + q, Y + q, r.position.y + 2 + lane, World.STEP1)
			if q and q < 5:
				_put(r.position.x + 12 + q, Y + 5, r.position.y + 2 + lane, World.AIR)
	_put(r.position.x + 18, Y + 6, r.position.y + 3, World.AIR)
	for x in range(r.position.x + 2, r.end.x - 2): # a strip of windows up high
		if x % 4:
			for z: int in [r.position.y, r.end.y - 1]:
				_fill(x, Y + 9, z, x, Y + 10, z, World.GLASS if rng.randf() < .6 else World.AIR)
	for x: int in [406, 417, 428]:
		_prop("turbine", x, Y, 122)
	_spot(r.position.x + 2, Y + 6, r.end.y - 3, "chest", 1)
	_spot(r.end.x - 3, Y + 6, r.position.y + 2, "tech", 1)
	_spot(414, Y, 130, "fuel")
	# Control rooms.
	_make(Rect2i(447, 114, 20, 16), Y, 3, "office", WEST, {shape = "box", mix = {tech = 3.0}, look = [World.OFFICE_TAN, World.OFFICE_DARK, World.OFFICE_TAN]})
	# The switchyard.
	_ring(Rect2i(438, 92, 32, 18), Y, 3, World.FENCE, [[SOUTH, 14, 4]])
	for x: int in [442, 449, 456, 463]:
		_prop("transformer", x, Y, 97)
	w.decor.landmark("pylon", Vector3(461, Y, 82))
	w.decor.landmark("pylon", Vector3(474, w.ground(474, 150), 150), 1)
	_spot(452, Y, 104, "scrap", 1)
	_spot(466, Y, 104, "tech")
	_drop("truck", 400, 138, 1)
	_drop("barrels", 445, 133)


func _prison() -> void:
	const Y := 38
	_place("Silent Mode Penitentiary", Vector3(52, Y, 212), Vector2(33, 31), 3)
	var yard := Rect2i(21, 184, 62, 56)
	_pad(yard.grow(1), Y, World.DIRT, 5)
	_ring(yard, Y, 7, World.ASHLAR, [[EAST, 44, 5], [SOUTH, 50, 4]])
	_ring(yard.grow(-1), Y, 6, World.ASHLAR, [[EAST, 43, 5], [SOUTH, 49, 4]])
	for z in range(yard.position.y + 1, yard.end.y - 1): # a walk along the top of the wall
		for x: int in [yard.position.x + 2, yard.end.x - 3]:
			_put(x, Y + 5, z, World.BOARDS)
	for c: Vector2i in [yard.position, Vector2i(yard.end.x - 6, yard.position.y), Vector2i(yard.position.x, yard.end.y - 6), yard.end - Vector2i(6, 6)]:
		var t := Rect2i(c, Vector2i(6, 6))
		_fill(t.position.x, Y, t.position.y, t.end.x - 1, Y + 12, t.end.y - 1, World.AIR)
		_ring(t, Y, 12, World.ASHLAR, [])
		var ladder := Vector3i(t.position.x + 2, Y, t.position.y + 2)
		var x_in := t.end.x - 1 if c.x == yard.position.x else t.position.x
		_fill(x_in, Y, t.position.y + 2, x_in, Y + 1, t.position.y + 3, World.AIR)
		_fill(x_in, Y + 6, t.position.y + 2, x_in, Y + 7, t.position.y + 3, World.AIR)
		for level: int in [5, 11]:
			_fill(t.position.x + 1, Y + level, t.position.y + 1, t.end.x - 2, Y + level, t.end.y - 2, World.TILE)
		_fill(ladder.x, Y, ladder.z - 1, ladder.x, Y + 11, ladder.z - 1, World.ASHLAR)
		for q in 13:
			_ladder(ladder + Vector3i.UP * q, 0)
		_ring(t, Y + 12, 1, World.SILL, [])
		_spot(t.position.x + 4, Y + 12, t.position.y + 4, "gear")
	# Three floors of cells facing a hall.
	var b := Rect2i(28, 190, 44, 22)
	_house({r = b, y = Y, n = 3, wall = World.ASHLAR, win = "none", doors = [[SOUTH, 20, 3], [EAST, 10, 2]], rooms = 0, stuff = [], loot = ["supply", "gear"], chance = .6})
	for k in 3:
		var y := Y + k * 4
		for x in range(b.position.x + 13, b.end.x - 1):
			for z: int in [b.position.y + 5, b.end.y - 6]:
				if z == b.end.y - 6 and x > b.position.x + 17 and x < b.position.x + 26 and k == 0:
					continue # the way in
				var door := (x - b.position.x) % 5 == 2
				for q in 3:
					if not door or q > 1:
						_put(x, y + q, z, World.FENCE)
				_put(x, y + 3, z, World.ASHLAR)
			if (x - b.position.x) % 5 == 4:
				for z in range(b.position.y + 1, b.position.y + 5):
					_fill(x, y, z, x, y + 3, z, World.ASHLAR)
				if k or x < b.position.x + 18 or x > b.position.x + 25:
					for z in range(b.end.y - 5, b.end.y - 1):
						_fill(x, y, z, x, y + 3, z, World.ASHLAR)
			if (x - b.position.x) % 5 == 0 and x < b.end.x - 2:
				_prop("bunk", x, y, b.position.y + 1, 0)
				if k or x > b.position.x + 26:
					_prop("bunk", x, y, b.end.y - 3, 0)
				if rng.randf() < .35:
					_spot(x + 2, y, b.position.y + 2, ["supply", "gear", "tech", "chest"][rng.randi() % 4])
	for x: int in [44, 58, 64]:
		_prop("table", x, Y, 200)
	# The warden's office, and what the warden kept under it.
	_make(Rect2i(28, 218, 18, 13), Y, 2, "office", NORTH, {shape = "box", spread = "deep", look = [World.OLD_BRICK, World.OLD_BRICK, World.ASHLAR]})
	_fill(49, Y - 7, 218, 62, Y - 2, 230, World.MASS)
	_fill(50, Y - 6, 219, 61, Y - 3, 229, World.AIR)
	_fill(52, Y - 2, 220, 58, Y - 1, 221, World.AIR)
	for q in 6:
		for lane in 2:
			_put(52 + q, Y - 6 + q, 220 + lane, World.STEP1)
	_spot(60, Y - 6, 228, "chest", 1)
	_spot(51, Y - 6, 228, "tech", 1)
	_spot(55, Y - 6, 227, "gear", 1)
	_prop("rack", 58, Y - 6, 228)
	_prop("rack", 53, Y - 6, 228)
	_drop("bus", 70, 219, 0)
	_drop("table", 53, 234)
	_drop("barrels", 76, 190)


func _base() -> void:
	const Y := 38
	_place("Fort Deprecated", Vector3(59, Y, 292), Vector2(41, 30), 3)
	var yard := Rect2i(20, 262, 78, 58)
	_pad(yard, Y, World.DIRT, 5)
	_ring(yard, Y, 3, World.FENCE, [[NORTH, 62, 7], [SOUTH, 47, 7]])
	for x in range(yard.position.x + 2, yard.end.x - 2): # the parade ground
		for z in range(286, 296):
			w.vox[World.idx(x, Y - 1, z)] = World.ASPHALT
	_lookout(22, 264, Y, 8)
	_lookout(91, 312, Y, 8)
	# A hangar with one enormous door.
	_house({r = Rect2i(28, 298, 28, 20), y = Y, h = 9, wall = World.SHEET, win = "none", doors = [[NORTH, 6, 16, 7], [EAST, 9, 1]], rooms = 0, stuff = WORKSHOP, loot = ["fuel", "scrap", "gear", "tech"], chance = 1.0})
	_prop("army", 34, Y, 305, 0)
	_prop("army", 40, Y, 306, 2)
	_spot(52, Y, 313, "chest", 1)
	for k in 3:
		_make(Rect2i(28 + k * 13, 266, 9, 17), Y, 1, "barracks", SOUTH, {shape = "box", look = [World.SIDING_GREEN, World.SIDING_GREEN, World.COLUMN]})
	# Headquarters: thick walls, thin slits, and a strongroom.
	var hq := Rect2i(64, 298, 20, 16)
	_make(hq, Y, 2, "barracks", NORTH, {shape = "box", spread = "hoard", look = [World.OFFICE_DARK, World.MASS, World.MASS]})
	_drop("dish", 74, 279)
	_drop("army", 66, 288, 1)
	_drop("army", 30, 289, 1)
	for c: Vector2i in [Vector2i(86, 268), Vector2i(90, 268), Vector2i(87, 277)]:
		_drop("container", c.x, c.y, 0)
	_fill(86, Y + 3, 268, 92, Y + 3, 273, World.AIR)
	_spot(88, Y, 276, "gear")
	_drop("crates", 58, 300)
	_drop("crates", 60, 268)
	_spot(61, Y, 272, "supply")
	_drop("tent", 88, 300)
	_spot(86, Y, 302, "fuel")


func _dam() -> void:
	var d := Atlas.DAM
	const TOP := Atlas.DAM_TOP
	_place("Floodgate Dam", Vector3(257, TOP, 97), Vector2(38, 18), 3)
	w.decor.landmark("lake", Vector3(Atlas.LAKE_MID.x, Atlas.LAKE, Atlas.LAKE_MID.y))
	_fill(d.position.x, 5, d.position.y, d.end.x - 1, TOP - 1, d.end.y - 1, World.MASS)
	for x in range(d.position.x, d.end.x): # the road along the crest
		for y in range(TOP, TOP + 5):
			for z in range(d.position.y - 1, d.end.y + 1):
				_put(x, y, z, World.AIR)
		_put(x, TOP, d.position.y, World.SILL)
		_put(x, TOP, d.end.y - 1, World.SILL)
		if x % 9 == 0 and x > 228 and x < 288: # buttresses down the face
			for y in range(6, TOP - 2):
				_put(x, y, d.end.y, World.MASS)
				if y < 24:
					_put(x, y, d.end.y + 1, World.MASS)
	# Three galleries inside, one above the other.
	for level: int in [11, 19, 27]:
		_fill(228, level, 92, 286, level + 3, 95, World.AIR)
		for x in range(234, 284, 8):
			if level > 11:
				_put(x, level + 1, 96, World.GLASS)
				_put(x, level + 1, 97, World.AIR)
	var flights := [[232, 1, 11], [282, -1, 19], [232, 1, 27]]
	for f: Array in flights:
		for q in 8:
			var x: int = f[0] + q * f[1]
			for z: int in [92, 93]:
				_put(x, f[2] + q, z, World.STEP1 if f[1] > 0 else World.STEP3)
				for up in range(1, 4):
					if f[2] + q + up < TOP + 2:
						_put(x, f[2] + q + up, z, World.AIR)
	for x in range(231, 241): # the stairwell's hut on the crest
		_put(x, TOP, 94, World.RAIL)
	for x in range(250, 275, 6):
		_prop("barrels" if x % 4 else "locker", x, 19, 95)
	_prop("rack", 246, 27, 95)
	_prop("rack", 247, 27, 95)
	_prop("rack", 248, 27, 95)
	_prop("desk", 252, 27, 95)
	_prop("shelf", 268, 11, 95)
	_prop("crates", 276, 11, 94)
	for s: Array in [[284, 11, 94, "chest"], [230, 19, 94, "tech"], [258, 19, 94, "gear"], [284, 27, 93, "chest"], [255, 27, 94, "tech"], [262, 27, 95, "tech"], [244, 11, 95, "fuel"], [270, 27, 94, "supply"]]:
		_spot(s[0], s[1], s[2], s[3])
	# The powerhouse at its foot, where the river comes out.
	_pad(Rect2i(238, 98, 38, 16), 11, World.STONE, 2)
	_house({r = Rect2i(240, 98, 34, 14), y = 11, n = 1, h = 8, wall = World.OFFICE_TAN, win = "none", doors = [[SOUTH, 15, 4, 4], [EAST, 9, 2]], rooms = 0, stuff = WORKSHOP, loot = ["fuel", "tech", "scrap"], chance = 1.0})
	for x in range(243, 272):
		if x % 4:
			_fill(x, 15, 111, x, 16, 111, World.GLASS if rng.randf() < .7 else World.AIR)
	for x: int in [245, 252, 260, 267]:
		_prop("turbine", x, 11, 103)
	for x: int in [243, 256, 270]: # through the dam's own wall
		_fill(x, 11, 96, x + 1, 13, 98, World.AIR)
	_pad(Rect2i(276, 100, 7, 8), 11, World.STONE, 3)
	# A way down from the road, for people in a hurry.
	for y in range(w.top_y(293, 99), TOP):
		_ladder(Vector3i(291, y, 98), 0)
	# The boat landing.
	for x in range(192, 234):
		for z: int in [62, 63]:
			if _cell(x, int(Atlas.LAKE) - 1, z) == World.AIR:
				_put(x, int(Atlas.LAKE) - 1, z, World.BOARDS)
	_spot(231, Atlas.LAKE, 62, "gear")
	_drop("billboard", 300, 86, 1, 4)


func _bridge() -> void:
	const TOP := Atlas.BRIDGE_TOP
	_place("The Long Arch", Vector3(136, TOP, Atlas.BRIDGE_Z + .5), Vector2(36, 9), 1)
	for x in range(97, 176):
		for z in range(249, 256):
			if _cell(x, TOP - 1, z) == World.AIR or _cell(x, TOP, z) == World.AIR and _cell(x, TOP - 1, z) <= World.BEDROCK and absi(x - 136) < 33:
				_put(x, TOP - 1, z, World.MASS)
			for y in range(TOP, TOP + 5):
				if absi(x - 136) < 34 and _cell(x, y, z) != World.AIR:
					_put(x, y, z, World.AIR)
		if absi(x - 136) < 34:
			_put(x, TOP, 249, World.RAIL)
			_put(x, TOP, 255, World.RAIL)
	w.decor.landmark("arch", Vector3(136, 22, Atlas.BRIDGE_Z + .5))
	for z: int in [249, 255]: # solid where the ribs are
		for x in range(109, 163):
			var y := 22 + int(Decor.arch_y(x + .5 - 136))
			for q: int in [0, -1]:
				if _cell(x, y + q, z) == World.AIR:
					_put(x, y + q, z, World.SHELL)
	_prop("wreck", 121, TOP, 250, 1)
	_prop("van", 142, TOP, 252, 1)
	_prop("car", 152, TOP, 250, 3)
	_spot(128, TOP, 253, "supply")
	_spot(147, TOP, 250, "gear")
	_spot(136, w.top_y(130, 252), 252, "chest", 1)


func _quarry() -> void:
	var c := Atlas.PIT
	var deep := w.top_y(c.x, c.y)
	_place("The Data Mine", Vector3(c.x, deep, c.y), Vector2(47, 47), 2)
	w.decor.landmark("crane", Vector3(c.x + 38, w.ground(c.x + 38, c.y + 30), c.y + 30), 3)
	_drop("digger", c.x + 4, c.y + 6, 1)
	_drop("digger", c.x - 9, c.y + 3, 2)
	_drop("truck", c.x - 2, c.y + 11, 1)
	_spot(c.x + 9, deep, c.y + 2, "scrap", 1)
	_spot(c.x - 4, deep, c.y - 2, "gear")
	# The crusher shed on the rim.
	var y := w.top_y(c.x + 50, c.y - 4)
	_pad(Rect2i(c.x + 45, c.y - 14, 14, 20), y, World.STONE, 4)
	_house({r = Rect2i(c.x + 46, c.y - 13, 12, 18), y = y, h = 7, wall = World.SHEET, win = "none", doors = [[WEST, 6, 5, 4]], rooms = 0, stuff = WORKSHOP, loot = ["fuel", "scrap", "gear"], chance = 1.0})
	# Site offices.
	y = w.top_y(c.x - 52, c.y)
	_pad(Rect2i(c.x - 60, c.y - 6, 12, 11), y, World.DIRT, 4)
	_make(Rect2i(c.x - 59, c.y - 5, 10, 9), y, 2, "cabin", EAST, {look = [World.SIDING, World.SIDING, World.SIDING]})
	# Old workings underneath. Someone else has been digging for training data.
	for s: Array in [[228, 404, "chest", 1], [226, 407, "tech", 1], [258, 380, "chest", 0], [256, 383, "fuel", 0], [296, 362, "scrap", 0], [240, 392, "gear", 0], [262, 400, "supply", 0]]:
		_cave_spot(s[0], s[1], 7, s[2], s[3])
	for p: Array in [[262, 420], [262, 408], [259, 390], [268, 370], [284, 364], [246, 394]]: # pit props
		var floor_y := _cave_floor(p[0], p[1], 7)
		if floor_y > 0:
			for side: int in [-1, 1]:
				for q in 3:
					if _cell(p[0] + side, floor_y + q, p[1]) == World.AIR:
						_put(p[0] + side, floor_y + q, p[1], World.COLUMN)


## The floor of a cave near this height, or -1.
func _cave_floor(x: int, z: int, y: int) -> int:
	for off: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5]:
		if _cell(x, y + off, z) == World.AIR and _cell(x, y + off - 1, z) != World.AIR and _cell(x, y + off - 1, z) <= World.BEDROCK:
			return y + off
	return -1


func _cave_spot(x: int, z: int, y: int, kind: String, better := 0) -> void:
	var at := _cave_floor(x, z, y)
	if at > 0:
		_spot(x, w._lift(Vector3(x + .5, at - .4, z + .5)), z, kind, better)


func _woods() -> void:
	var h := Atlas.HILL
	_place("Hollow Hill", Vector3(h.x, 24, h.y), Vector2(42, 40), 2)
	for s: Array in [[95, 84, 22, "chest", 1], [99, 92, 21, "gear", 0], [90, 92, 21, "tech", 0], [77, 72, 19, "chest", 0], [74, 76, 19, "supply", 0], [112, 73, 27, "chest", 1], [114, 76, 27, "tech", 1], [88, 107, 18, "fuel", 0], [86, 105, 18, "scrap", 0]]:
		_cave_spot(s[0], s[1], s[2], s[3], s[4])
	var camp := _cave_floor(96, 90, 21)
	if camp > 0:
		_prop("tent", 96, camp, 89)
	_lookout(h.x - 2, h.y - 2, w.top_y(h.x, h.y), 9, World.COLUMN, World.BOARDS, "chest")
	_place("Offline Woods", Vector3(70, 20, 130), Vector2(50, 30), 1)
	for c: Vector3i in [Vector3i(46, 128, 0), Vector3i(140, 44, 1), Vector3i(36, 44, 2), Vector3i(122, 138, 3)]:
		var y := w.top_y(c.x + 5, c.y + 4)
		_pad(Rect2i(c.x - 2, c.y - 2, 14, 12), y, World.DIRT, 4)
		_make(Rect2i(c.x, c.y, 10, 8), y, 1 + c.z % 2, "cabin", SOUTH, {amount = 1.2})
		_spot(c.x + 11, y, c.y + 3, "fuel")
		_drop("crates", c.x - 2, c.y + 1)
	_drop("tent", 64, 152, 1)
	_spot(68, w.ground(68.5, 153.5), 153, "supply")


func _canyon() -> void:
	_place("Cartridge Slots", Vector3(94, 16, 430), Vector2(52, 54), 2)
	for s: Array in [[66, 458, "chest", 1], [63, 455, "tech", 0], [70, 461, "gear", 0], [118, 433, "chest", 0], [121, 430, "supply", 0], [58, 414, "tech", 1], [55, 412, "gear", 0], [92, 414, "scrap", 0], [90, 452, "fuel", 0], [130, 426, "scrap", 0]]:
		_spot(s[0], w.ground(s[0] + .5, s[1] + .5), s[1], s[2], s[3])
	_drop("tent", 64, 451, 1)
	_drop("crates", 114, 436)
	for c: Array in [[96, 420, 0], [80, 440, 1], [104, 400, 0]]: # planks across the top, for the brave
		var y := w.top_y(c[0] + 6, c[1]) if c[2] == 0 else w.top_y(c[0], c[1] + 6)
		for t in range(-7, 8):
			for side in 2:
				var x: int = c[0] + (t if c[2] == 0 else side)
				var z: int = c[1] + (side if c[2] == 0 else t)
				if _cell(x, y - 1, z) == World.AIR:
					_put(x, y - 1, z, World.BOARDS)
	for c: Vector2i in [Vector2i(52, 436), Vector2i(126, 410)]:
		_spot(c.x, w.ground(c.x + .5, c.y + .5), c.y, "chest")


func _wrecks() -> void:
	_place("The Last Commute", Vector3(345, 16, 262), Vector2(26, 26), 1)
	var pile_up := [["truck", 336, 259, 1], ["bus", 348, 264, 1], ["wreck", 330, 262, 3], ["wreck", 346, 250, 0], ["car", 342, 274, 2], ["wreck", 350, 284, 0], ["van", 360, 260, 3], ["wreck", 368, 264, 1], ["car", 347, 240, 0], ["wreck", 320, 261, 1], ["barrels", 340, 267, 0], ["car", 356, 268, 1]]
	var kinds := pile_up.map(func(s: Array) -> String: return s[0])
	_deal(kinds)
	for n in pile_up.size():
		pile_up[n][0] = kinds[n]
	for s: Array in pile_up:
		for nudge in 5:
			if _drop(s[0], s[1] + nudge, s[2], s[3]):
				break
	for s: Array in [[344, 259, "fuel"], [334, 265, "scrap"], [352, 262, "gear"], [347, 271, "supply"], [326, 259, "scrap"], [363, 264, "chest"]]:
		var at := Vector3(s[0] + .5, 0, s[1] + .5)
		if w.block(Vector3i(s[0], w.top_y(s[0], s[1]) - 1, s[1])) <= World.BEDROCK:
			_spot(s[0], w.ground(at.x, at.z), s[1], s[2])
	_drop("billboard", 312, 254, 3, 2)
	_drop("billboard", 205, 246, 1, 5)
	_place("Last Chance Gas", Vector3(364, 17, 206), Vector2(14, 12), 1)
	_pad(Rect2i(356, 197, 22, 20), 17, World.ASPHALT, 5)
	_make(Rect2i(366, 199, 11, 15), 17, 1, "shop", WEST, {amount = 1.3, shape = "box", look = [World.SIDING, World.SIDING, World.SIDING_RED]})
	for z: int in [200, 211]:
		for x: int in [357, 363]:
			_fill(x, 17, z, x, 20, z, World.COLUMN)
	_fill(355, 21, 198, 365, 21, 213, World.GRATE)
	for z: int in [203, 207]:
		_prop("pump", 360, 17, z)
	_spot(358, 17, 205, "fuel")
	_spot(361, 17, 209, "fuel")
	_drop("car", 357, 206, 0)
