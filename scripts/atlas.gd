class_name Atlas
## The lie of the land: where everything is, and how high the ground is there.
## These are the numbers before the finished map is turned (see World._quarter). The seed changes the hills,
## which buildings stand on the lots, and what stands alone between the landmarks.
## x grows east, z grows south, and the book tower stands in the middle.

const MID := Vector2i(256, 256)
const DOWNTOWN := Rect2i(392, 206, 100, 116)
const SUBURB := Rect2i(350, 372, 120, 90)
const PLANT := Rect2i(382, 70, 90, 76)
const MESA := Rect2i(14, 176, 92, 154) # the high plateau
const RED_ROCK := Rect2i(44, 384, 98, 102)
const PIT := Vector2i(262, 436)
const PIT_R := 46.0
const HILL := Vector2i(95, 88)
const WOODS := Rect2i(24, 24, 150, 136)
const LAKE := 31.0 # water level behind the dam
const LAKE_MID := Vector2(257, 57)
const DAM := Rect2i(222, 90, 70, 8)
const DAM_TOP := 35
const RIVER_Y := 10.6
const RIVER: Array[Vector2] = [Vector2(257, 99), Vector2(238, 124), Vector2(205, 148), Vector2(165, 175), Vector2(138, 215), Vector2(136, 290), Vector2(146, 345), Vector2(165, 400), Vector2(170, 455)]
const POND := Vector2(170, 462)
const BRIDGE_Z := 252
const BRIDGE := Vector2i(106, 166) # from x, to x
const BRIDGE_TOP := 37
const DEEP := 9.0 # soil on the hills that are all dirt. Everywhere else rock starts a metre or two down
## Roads: x, height, z.
const ROADS := [
	[Vector3(302, 16, 262), Vector3(345, 16, 262), Vector3(396, 16, 264)],
	[Vector3(345, 16, 262), Vector3(352, 17, 205), Vector3(372, 16, 152), Vector3(396, 15, 124)],
	[Vector3(345, 16, 262), Vector3(350, 17, 330), Vector3(366, 18, 384), Vector3(356, 18, 418)],
	[Vector3(356, 18, 418), Vector3(330, 18, 426), Vector3(309, 18, 436)],
	[Vector3(352, 17, 205), Vector3(338, 24, 150), Vector3(318, 35, 104), Vector3(294, 35, 94)],
	[Vector3(208, 17, 256), Vector3(190, 30, 255), Vector3(178, 37, 252), Vector3(160, 37, 252)],
	[Vector3(112, 37, 252), Vector3(96, 38, 252)],
	[Vector3(70, 38, 322), Vector3(72, 37, 334), Vector3(84, 27, 356), Vector3(112, 18, 374), Vector3(130, 17, 374)],
]
## Slot canyons: winding cuts through the red rock, 3 or 4 m wide and 18 m deep.
const SLOTS := [
	[Vector2(98, 374), Vector2(94, 392), Vector2(106, 402), Vector2(92, 414), Vector2(97, 428), Vector2(84, 438), Vector2(90, 452), Vector2(76, 464), Vector2(66, 458)],
	[Vector2(97, 428), Vector2(110, 422), Vector2(118, 433), Vector2(130, 426), Vector2(150, 432)],
	[Vector2(92, 414), Vector2(76, 408), Vector2(70, 420), Vector2(58, 414), Vector2(60, 432), Vector2(66, 444), Vector2(66, 458)],
]
const SLOT_ROOMS := [Vector3(66, 458, 8), Vector3(118, 433, 6), Vector3(58, 414, 6)] # x, z, radius

static var spin := 0 # quarter turns of the map we are on

var _hills := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _rough := FastNoiseLite.new()


func _init(world_seed: int) -> void:
	_hills.seed = world_seed
	_hills.frequency = .017
	_hills.fractal_octaves = 3
	_ridges.seed = world_seed + 1
	_ridges.frequency = .006
	_ridges.fractal_octaves = 2
	_rough.seed = world_seed + 2
	_rough.frequency = .05


## 1 inside a rectangle, easing to 0 over the margin around it.
static func _in(r: Rect2i, x: float, z: float, margin: float) -> float:
	var out := maxf(maxf(r.position.x - x, x - r.end.x), maxf(r.position.y - z, z - r.end.y))
	return 1.0 - smoothstep(0.0, margin, out)


static func _to_line(p: Vector2, line: Array) -> float:
	var best := INF
	for k in line.size() - 1:
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])))
	return sqrt(best)


## Everything about one row of the map: [heights, what the ground is made of, lowest, highest, how deep the soil is]. Safe on any thread.
func row(z: int) -> Array:
	var h := PackedFloat32Array()
	var skin := PackedByteArray()
	h.resize(World.SX)
	skin.resize(World.SX)
	skin.fill(World.GRASS)
	var soil := h.duplicate()
	var low := INF
	var high := -INF
	# Only the roads and river bends that come near this row.
	var near := []
	for road: Array in ROADS:
		for k in road.size() - 1:
			if z > minf(road[k].z, road[k + 1].z) - 12 and z < maxf(road[k].z, road[k + 1].z) + 12:
				near.append([road[k], road[k + 1]])
	var bends := []
	for k in RIVER.size() - 1:
		if z > minf(RIVER[k].y, RIVER[k + 1].y) - 36 and z < maxf(RIVER[k].y, RIVER[k + 1].y) + 36:
			bends.append([RIVER[k], RIVER[k + 1]])
	var gorge := smoothstep(190.0, 215.0, z) * (1.0 - smoothstep(305.0, 330.0, z))
	for x in World.SX:
		var at := Vector2(x + .5, z + .5)
		var r := at.distance_to(MID)
		var wild := _ridges.get_noise_2d(x - 128, z - 128)
		var y := 16.0 + _hills.get_noise_2d(x - 128, z - 128) * 11.0 * smoothstep(9.0, 26.0, r) + wild * 16.0 * smoothstep(40.0, 90.0, r)
		y = clampf(y, 11.0, 30.0)
		var kind := World.GRASS
		var even := true # ease toward whole metres
		# Woods and the hollow hill.
		if x < 200 and z < 190:
			y += _in(WOODS, x, z, 20) * absf(_rough.get_noise_2d(x * .5, z * .5)) * 6.0
			var up := 1.0 - smoothstep(8.0, 40.0, at.distance_to(HILL) + wild * 8)
			y = lerpf(y, 39.0, up)
		# High ground around the lake.
		if z < 125 and x > 160 and x < 350:
			y = lerpf(y, 36.5 + _hills.get_noise_2d(x, z) * 3, _in(Rect2i(198, 4, 122, 88), x, z, 22))
			var bowl := clampf((Vector2((x - 257) / 60.0, (z - 57) / 35.0).length() - .7) / .3, 0, 1)
			bowl = minf(bowl, 1.0 - _in(Rect2i(238, 60, 38, 32), x, z, 7))
			y = lerpf(16.0, y, smoothstep(0.0, 1.0, bowl))
			if bowl < .3:
				kind = World.DIRT
		# The plateau, and the ridge facing it across the gorge.
		if x < 220 and z > 160 and z < 345:
			var edge := _rough.get_noise_2d(x, z) * 5.0
			y = lerpf(y, 38.0, _in(MESA, x + edge, z + edge, 5))
			y = lerpf(y, 37.0, 1.0 - smoothstep(15.0, 39.0, Vector2(at.x - 176, (at.y - BRIDGE_Z) * .8).length()))
		for p: Array in [[DOWNTOWN, 16.0, 26.0], [SUBURB, 18.0, 20.0], [PLANT, 15.0, 18.0]]:
			var w := _in(p[0], x, z, p[2])
			if w > 0:
				y = lerpf(y, p[1], w)
				if w >= 1 and p[0] != SUBURB:
					kind = World.ASPHALT
		# Red rock and its slots.
		if x < 165 and z > 364:
			var w := _in(RED_ROCK, x, z, 7.0 + _rough.get_noise_2d(x, z) * 3)
			if w > 0:
				y = lerpf(y, 33.0 + _rough.get_noise_2d(x * .7, z * .7) * 2.5, w)
				kind = World.SAND if w > .25 else kind
			if w > 0 or z < 384 or x > 140:
				var d := INF
				for s: Array in SLOTS:
					d = minf(d, _to_line(at, s) - 1.7 - _rough.get_noise_2d(x * 1.6, z * 1.6) * .9)
				for room: Vector3 in SLOT_ROOMS:
					d = minf(d, at.distance_to(Vector2(room.x, room.y)) - room.z)
				if d < 2.0 and y > 16:
					y = lerpf(16.0, y, smoothstep(.0, 1.3, d))
					kind = World.SAND
					even = false
		# The pit: benches 4 m high with a ramp spiralling down.
		var pit := at.distance_to(PIT)
		if pit < PIT_R + 16:
			y = lerpf(18.0, y, smoothstep(PIT_R, PIT_R + 15, pit))
			if pit < PIT_R:
				var turn := (at - Vector2(PIT)).angle() / TAU + .5
				var step := (PIT_R - pit) / 8.0
				var bench := floorf(step - turn)
				var ease := smoothstep(.0, .14, step - turn - bench) # a steep face, not a sheer one
				y = 18.0 - clampf((bench - 1 + ease + turn) * 4.0, 0, 14)
				kind = World.STONE
				even = false
		for s: Array in near:
			var a := Vector2(s[0].x, s[0].z)
			var b := Vector2(s[1].x, s[1].z)
			var q := Geometry2D.get_closest_point_to_segment(at, a, b)
			var d := at.distance_to(q)
			if d < 12:
				y = lerpf(lerpf(s[0].y, s[1].y, a.distance_to(q) / a.distance_to(b)), y, smoothstep(4.0, 12.0, d))
				if d < 3.2:
					kind = World.ASPHALT
					even = false
		# The river cuts through whatever is in its way. Between the cliffs it is a gorge.
		if not bends.is_empty():
			var d := INF
			for s: Array in bends:
				d = minf(d, at.distance_to(Geometry2D.get_closest_point_to_segment(at, s[0], s[1])))
			d = minf(d, at.distance_to(POND) - 11) + wild * 3
			d = maxf(0, d - 12.0 * gorge) if d > 5.5 else d # room for a valley floor between the cliffs
			var bank := 9.0 + maxf(0, d - 5.5) * lerpf(.75, 1.55, gorge)
			if d < 5.5:
				bank = 8.6 + .4 * d / 5.5
			if bank < y and z > 97:
				y = bank
				even = false
				if y < 11.5:
					kind = World.SAND
		var border := minf(minf(x, World.SX - 1 - x), minf(z, World.SZ - 1 - z))
		if border < 14:
			y = lerpf(World.EDGE_H, y, smoothstep(0.0, 14.0, border))
		y = clampf(y, 2.2, 46.0)
		if even:
			y = floorf(y) + smoothstep(.14, .86, y - floorf(y))
		h[x] = y
		skin[x] = kind
		soil[x] = 1.9 + _rough.get_noise_2d(x * .8 + 900, z * .8) * 1.6
		if _hills.get_noise_2d(x - 128, z - 128) > .2 and kind == World.GRASS: # a bump that is dirt all through
			soil[x] = DEEP
		low = minf(low, y)
		high = maxf(high, y)
	return [h, skin, low, high, soil]


## How likely a tree is to grow here.
func woods(x: int, z: int) -> float:
	var r := Vector2(x, z).distance_to(MID)
	if r < 15:
		return 0.0
	if _in(WOODS, x, z, 14) > .3:
		return .55 if _rough.get_noise_2d(x * .4, z * .4) > -.25 else .05
	if z > 480 or x > 484 or (x > 300 and x < 350 and z > 290 and z < 360):
		return .22 # smaller woods between places
	return .035 if r > 60 or _hills.get_noise_2d(x, z) > 0 else .022


## Where this spot of the finished map was before it was turned.
static func _back(p: Vector2) -> Vector2:
	for n in spin:
		p = Vector2(p.y, World.SX - p.x)
	return p


## Pines in the old woods and by the lake, oaks and dead trees elsewhere.
static func tree_kind(x: int, z: int, i: int) -> int:
	var p := _back(Vector2(x + .5, z + .5))
	if _in(WOODS, p.x, p.y, 14) > .3 or p.y < 110:
		return 4 + i % 3 if i % 11 else 3
	return i % 4


## Height of the water here, or -99 where there is none.
static func water(x: float, z: float) -> float:
	var p := _back(Vector2(x, z))
	x = p.x
	z = p.y
	if ((p - LAKE_MID) / Vector2(58, 34)).length() < 1 and z < 90 or Rect2(238, 60, 38, 30).has_point(p):
		return LAKE
	if z < 98 or x < 110 or x > 290 or z > 486:
		return -99.0
	return RIVER_Y if p.distance_to(POND) < 22 or _to_line(p, RIVER) < 22 else -99.0


## Caves and mine tunnels. Every system has more than one way in.
func hollow(w: World, rng: RandomNumberGenerator) -> void:
	var room := func(x: float, y: float, z: float, r: float) -> void: w.bore(Vector3(x, y, z), Vector3(x, y, z), r, r)
	var run := func(points: Array, r: float) -> void:
		for k in points.size() - 1:
			w.bore(points[k], points[k + 1], r, r * rng.randf_range(.85, 1.15))
	var mouth := func(x: float, z: float) -> Vector3: return Vector3(x, w.ground(x, z) + 1.3, z)
	# Hollow Hill: a big hall, a gallery above it and a long way round.
	room.call(95, 24, 88, 9.0)
	room.call(77, 21, 74, 6.0)
	room.call(112, 28, 74, 5.5)
	room.call(88, 19, 106, 5.0)
	run.call([mouth.call(138, 94), Vector3(122, 20, 96), Vector3(108, 22, 92), Vector3(95, 22, 88)], 2.3)
	run.call([mouth.call(86, 134), Vector3(90, 18, 118), Vector3(88, 18, 106), Vector3(93, 21, 95)], 2.2)
	run.call([mouth.call(52, 66), Vector3(64, 19, 70), Vector3(77, 20, 74), Vector3(88, 22, 82)], 2.1)
	run.call([Vector3(98, 24, 82), Vector3(106, 27, 76), Vector3(112, 27, 74), Vector3(122, 30, 66), mouth.call(133, 58)], 2.0)
	# The pit's old workings go north, then climb out by the road.
	var floor_y := w.ground(PIT.x, PIT.y - 6)
	run.call([Vector3(PIT.x, floor_y + 1.4, PIT.y - 8), Vector3(262, 6, 400), Vector3(258, 6.5, 380), Vector3(272, 8, 366), Vector3(296, 12, 362), mouth.call(322, 368)], 2.3)
	run.call([Vector3(262, 6, 400), Vector3(240, 5.5, 392), Vector3(228, 5.5, 404)], 2.0)
	room.call(228, 7, 404, 5.0)
	room.call(258, 8, 380, 4.5)
	# A smugglers' path through the plateau: in at the gorge, out below the prison yard.
	run.call([mouth.call(118, 290), Vector3(104, 20, 286), Vector3(86, 23, 278), Vector3(74, 27, 262), Vector3(66, 32, 250)], 2.1)
	room.call(86, 24, 278, 4.5)
