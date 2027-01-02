class_name Mesher
## Builds one chunk's geometry on a worker thread. Touches only its arguments and locals.

const SX := World.SX
const SY := World.SY
const SZ := World.SZ
const LAYER := World.LAYER
const CHUNK := World.CHUNK


## out receives: surface arrays for the terrain and then each kind of masonry, grass positions, milliseconds.
static func run(k: Vector2i, v: PackedByteArray, d: PackedByteArray, shapes: PackedByteArray, out: Array) -> void:
	var t := Time.get_ticks_usec()
	var tufts := PackedVector3Array()
	var terrain := _terrain(k, v, d, tufts)
	var built := _built(k, v, shapes)
	out.append(terrain)
	out.append_array(built)
	out.append(tufts)
	out.append((Time.get_ticks_usec() - t) / 1000.0)


## Surface nets: one vertex per mixed cube of density samples, one quad per surface crossing.
static func _terrain(k: Vector2i, v: PackedByteArray, d: PackedByteArray, tufts: PackedVector3Array) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array() # more material weights: asphalt, red sand
	var ids := PackedInt32Array()
	var vert_of := {} # cube index -> vertex
	var x0 := k.x * CHUNK
	var z0 := k.y * CHUNK
	var c := PackedInt32Array()
	c.resize(8)
	var off := PackedInt32Array([0, 1, SX, SX + 1, LAYER, LAYER + 1, LAYER + SX, LAYER + SX + 1])
	# Most rows are all rock or all air, and cost nothing.
	var wide := mini(x0 + CHUNK, SX - 1) + 1 - maxi(x0 - 1, 0)
	var deep := mini(z0 + CHUNK, SZ - 1) + 1 - maxi(z0 - 1, 0)
	var air := PackedByteArray()
	air.resize(wide)
	var full := air.duplicate()
	full.fill(255)
	var state := PackedByteArray() # per row: 1 air, 2 rock, 0 mixed
	state.resize(SY * deep)
	for y in SY:
		for r in deep:
			var from := maxi(x0 - 1, 0) + (maxi(z0 - 1, 0) + r) * SX + y * LAYER
			var line := d.slice(from, from + wide)
			state[y * deep + r] = 1 if line == air else (2 if line == full else 0)
	for y in SY - 1:
		for z in range(maxi(z0 - 1, 0), mini(z0 + CHUNK, SZ - 1)):
			var r := y * deep + z - maxi(z0 - 1, 0)
			if state[r] & state[r + 1] & state[r + deep] & state[r + deep + 1]:
				continue
			var i := maxi(x0 - 1, 0) + z * SX + y * LAYER - 1
			for x in range(maxi(x0 - 1, 0), mini(x0 + CHUNK, SX - 1)):
				i += 1
				var solid := 0
				for j in 8:
					var s := d[i + off[j]]
					c[j] = s
					if s >= 128:
						solid += 1
				if solid == 0 or solid == 8:
					continue
				# Average the crossing point of every cube edge that changes sign.
				var sum := Vector3.ZERO
				var n := 0
				for j in 8:
					for bit in 3:
						var o := j | (1 << bit)
						if o == j or (c[j] >= 128) == (c[o] >= 128):
							continue
						var p := Vector3(j & 1, (j >> 2) & 1, (j >> 1) & 1)
						var f := (127.5 - c[j]) / float(c[o] - c[j])
						match bit:
							0: p.x = f
							1: p.z = f
							2: p.y = f
						sum += p
						n += 1
				vert_of[i] = verts.size()
				verts.append(Vector3(x + .5, y + .5, z + .5) + sum / n)
				norms.append(Vector3(
					c[0] + c[2] + c[4] + c[6] - c[1] - c[3] - c[5] - c[7],
					c[0] + c[1] + c[2] + c[3] - c[4] - c[5] - c[6] - c[7],
					c[0] + c[1] + c[4] + c[5] - c[2] - c[3] - c[6] - c[7]).normalized())
				# Colour carries material weights: r = rock, g = bare dirt.
				var rock := 0.0
				var dirt := 0.0
				var junk := 0.0
				var tar := 0.0
				var road := 0.0
				var sand := 0.0
				for j in 8:
					if c[j] >= 128:
						var b := v[i + off[j]]
						rock += float(b == World.STONE or b == World.BEDROCK)
						dirt += float(b == World.DIRT)
						junk += float(b == World.JUNK or b == World.RELIC) # both at once = relic
						tar += float(b == World.TAR or b == World.RELIC)
						road += float(b == World.ASPHALT)
						sand += float(b == World.SAND)
				uvs.append(Vector2(road, sand) / solid)
				cols.append(Color(rock / solid, dirt / solid, junk / solid, tar / solid))
	for y in range(1, SY - 1):
		for z in range(maxi(z0, 1), mini(z0 + CHUNK, SZ - 1)):
			var r := y * deep + z - maxi(z0 - 1, 0)
			if state[r] & state[r + 1] & state[r + deep]:
				continue
			var i := maxi(x0, 1) + z * SX + y * LAYER - 1
			for x in range(maxi(x0, 1), mini(x0 + CHUNK, SX - 1)):
				i += 1
				var here := d[i] >= 128
				for axis in 3:
					var ahead := 1
					var du := LAYER
					var dv := SX
					if axis == 1:
						ahead = LAYER
						du = SX
						dv = 1
					elif axis == 2:
						ahead = SX
						du = 1
						dv = LAYER
					if here == (d[i + ahead] >= 128):
						continue
					if not vert_of.has_all([i - du - dv, i - dv, i, i - du]):
						continue # dug up while we were at it. That marked this chunk for another go
					var a: int = vert_of[i - du - dv]
					var b: int = vert_of[i - dv]
					var e: int = vert_of[i]
					var f: int = vert_of[i - du]
					if here: # clockwise is front-facing
						ids.append_array([a, f, e, a, e, b])
					else:
						ids.append_array([a, b, e, a, e, f])
					if axis == 1 and here and v[i] == World.GRASS and v[i + LAYER] == World.AIR:
						for g in 2:
							var h := float((i * 7919 + g * 5003) % 997) / 997.0
							if h < .62:
								var side := verts[a].lerp(verts[b], fposmod(h * 17.3, 1.0))
								tufts.append(side.lerp(verts[f].lerp(verts[e], fposmod(h * 17.3, 1.0)), fposmod(h * 41.7, 1.0)))
	return _pack(verts, norms, ids, cols, uvs)


## One surface per material after the terrain. Colours are multiplied in.
enum { RUBBLE, GRID, CONCRETE, BRICK, BOARD, SHEET, ASHLAR, PLASTER, TILES, METAL, MESH, GLASS, KINDS }
const SKINS := {
	World.RUIN: [RUBBLE, Color.WHITE], World.SLAB: [GRID, Color.WHITE],
	World.OFFICE: [CONCRETE, Color("b9b6ad")], World.OFFICE_DARK: [CONCRETE, Color("6c7278")], World.OFFICE_TAN: [CONCRETE, Color("b39c7c")],
	World.OLD_BRICK: [BRICK, Color("a5685a")], World.SIDING: [BOARD, Color("cfc8b4")], World.SIDING_BLUE: [BOARD, Color("7f97a6")],
	World.SIDING_GREEN: [BOARD, Color("8a9a78")], World.SIDING_RED: [BOARD, Color("a2604e")], World.SHEET: [SHEET, Color("8f979b")],
	World.ASHLAR: [ASHLAR, Color("a39c8c")], World.PLASTER: [PLASTER, Color("c4bda6")], World.GLASS: [GLASS, Color(.42, .55, .58, .38)],
	World.SILL: [CONCRETE, Color("aaa79e")], World.SILL_BRICK: [BRICK, Color("a5685a")], World.SILL_WOOD: [BOARD, Color("cfc8b4")],
	World.TILE: [TILES, Color("a8a294")], World.BOARDS: [BOARD, Color("94724c")], World.GRATE: [METAL, Color("5d6367")],
	World.STEP0: [CONCRETE, Color("9a968c")], World.STEP1: [CONCRETE, Color("9a968c")], World.STEP2: [CONCRETE, Color("9a968c")], World.STEP3: [CONCRETE, Color("9a968c")],
	World.TILT0: [BOARD, Color("5a4a44")], World.TILT1: [BOARD, Color("5a4a44")], World.TILT2: [BOARD, Color("5a4a44")], World.TILT3: [BOARD, Color("5a4a44")],
	World.COLUMN: [CONCRETE, Color("8d8a82")], World.FENCE: [MESH, Color("9aa0a4")], World.RAIL: [METAL, Color("8a7a3a")], World.MASS: [CONCRETE, Color("a29e94")],
}
const DIRS: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
const STEPS: Array[int] = [LAYER, -LAYER, 1, -1, SX, -SX]


static func _built(k: Vector2i, v: PackedByteArray, shapes: PackedByteArray) -> Array:
	var bags := [] # per surface: vertices, normals, colours, indices
	for s in KINDS:
		bags.append([PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()])
	var x0 := k.x * CHUNK
	var nothing := PackedByteArray()
	nothing.resize(CHUNK)
	var rock := nothing.duplicate()
	rock.fill(World.STONE)
	for y in range(1, SY - 1):
		for z in range(k.y * CHUNK, (k.y + 1) * CHUNK):
			var from := x0 + z * SX + y * LAYER
			var line := v.slice(from, from + CHUNK)
			if line == nothing or line == rock:
				continue
			for dx in CHUNK:
				var b := line[dx]
				if b != World.RUIN and b != World.SLAB and (b < World.OLD or b == World.PROP or b == World.SHELL):
					continue # everything else has its own models
				var x := x0 + dx
				var i := from + dx
				if x < 1 or z < 1 or x > SX - 2 or z > SZ - 2:
					continue
				var skin: Array = SKINS[b]
				if b == World.RUIN or b == World.SLAB or b == World.MASS:
					_block(bags[skin[0]], skin[1], v, i, Vector3(x, y, z), b)
				else:
					_piece(bags, skin, v, shapes, i, Vector3(x, y, z), b)
	var out := []
	for g: Array in bags:
		out.append(_pack(g[0], g[1], g[3], g[2]))
	return out


## A whole cell.
static func _block(bag: Array, tint: Color, v: PackedByteArray, i: int, at: Vector3, b: int) -> void:
	var broken := b == World.RUIN and v[i + LAYER] <= World.TRUNK
	# Foundations reach down to meet sloped ground.
	var foot := -.6 if v[i - LAYER] != World.AIR and v[i - LAYER] < World.TRUNK else 0.0
	for f in 6:
		var n := DIRS[f]
		if not (b == World.RUIN and f > 1):
			var nb := v[i + STEPS[f]]
			if nb == World.RUIN or nb == World.SLAB or nb == World.MASS:
				continue
		var up := Vector3.UP if f > 1 else (Vector3.FORWARD if f == 0 else Vector3.BACK)
		var r := (-n).cross(up) * .5
		var mid := Vector3.ONE * .5 + n * .5
		var base: int = bag[0].size()
		for q: Vector3 in [mid - r + up * .5, mid + r + up * .5, mid + r - up * .5, mid - r - up * .5]:
			if q.y < .5:
				q.y = foot
			elif broken: # crumbled tops, matching along shared corners
				q.y = .3 + .7 * float(((int(at.x) + int(q.x)) * 73 + (int(at.z) + int(q.z)) * 151 + int(at.y) * 31) % 17) / 16.0
			bag[0].append(at + q)
			bag[1].append(n)
			bag[2].append(tint)
		bag[3].append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## skip: one bit per direction whose face nobody can see.
static func _box(bag: Array, tint: Color, a: Vector3, size: Vector3, skip := 0) -> void:
	var mid := a + size * .5
	for f in 6:
		if skip >> f & 1:
			continue
		var n := DIRS[f]
		var up := Vector3.UP if f > 1 else (Vector3.FORWARD if f == 0 else Vector3.BACK)
		var r := (-n).cross(up)
		var base: int = bag[0].size()
		for q: Vector3 in [n - r + up, n + r + up, n + r - up, n - r - up]:
			bag[0].append(mid + q * size * .5)
			bag[1].append(n)
			bag[2].append(tint)
		bag[3].append_array([base, base + 1, base + 2, base, base + 2, base + 3])


static func _piece(bags: Array, skin: Array, v: PackedByteArray, shapes: PackedByteArray, i: int, at: Vector3, b: int) -> void:
	var bag: Array = bags[skin[0]]
	var tint: Color = skin[1]
	match shapes[b]:
		Fort.WALL, Fort.HALF:
			var m := 0
			for d: Array in [[1, Fort.E], [-1, Fort.W], [SX, Fort.S], [-SX, Fort.N]]:
				var nb := v[i + int(d[0])]
				if nb == World.RUIN or nb == World.GATE or nb == World.DOOR or shapes[nb] in [Fort.WALL, Fort.PORT, Fort.HALF, Fort.PILLAR]:
					m |= d[1]
				elif shapes[nb] == Fort.FLOOR and nb >= World.OLD and v[i + LAYER] >= World.OLD: # the floor runs on under the wall above
					m |= 16
			if m & 16:
				_box(bags[CONCRETE], Color("8d8a82"), at + Vector3(0, .86, 0), Vector3(1, .14, 1))
			m &= 15
			if m == 0 or m & (Fort.N | Fort.S) == 0:
				m = Fort.E | Fort.W
			elif m & (Fort.E | Fort.W) == 0:
				m = Fort.N | Fort.S
			var foot := .6 if v[i - LAYER] != World.AIR and v[i - LAYER] < World.TRUNK else 0.0
			var skip := int(v[i + LAYER] == b) | int(v[i - LAYER] == b) << 1
			for a in Fort.boxes(shapes[b], m, 0):
				var along := a.size.x > a.size.z
				var ends := skip
				if a.size.x > .98 and v[i + 1] == b: ends |= 4
				if a.size.x > .98 and v[i - 1] == b: ends |= 8
				if a.size.z > .98 and v[i + SX] == b: ends |= 16
				if a.size.z > .98 and v[i - SX] == b: ends |= 32
				var thin := .05 if b == World.GLASS or b == World.FENCE else (.08 if b == World.RAIL else Fort.THICK)
				if thin != Fort.THICK:
					var trim := Vector3(0, 0, (Fort.THICK - thin) * .5) if along else Vector3((Fort.THICK - thin) * .5, 0, 0)
					a.position += trim
					a.size -= trim * 2
				if b == World.RAIL:
					for h: float in [.22, .46]:
						_box(bag, tint, at + a.position + Vector3.UP * h, Vector3(a.size.x, .05, a.size.z))
					_box(bag, tint, at + Vector3(.46, -.1, .46), Vector3(.08, .6, .08))
					continue
				if foot > 0:
					a.position.y -= foot
					a.size.y += foot
				_box(bag, tint, at + a.position, a.size, ends)
				if b == World.FENCE and (int(at.x) + int(at.z)) % 3 == 0:
					_box(bags[METAL], Color("6d7275"), at + Vector3(.46, -foot, .46), Vector3(.08, 1 + foot, .08))
				if shapes[b] == Fort.HALF and v[i + LAYER] == World.GLASS:
					_box(bags[GLASS], SKINS[World.GLASS][1], at + Vector3(a.position.x if along else .475, .5, .475 if along else a.position.z), Vector3(a.size.x if along else .05, .5, .05 if along else a.size.z), ends | 3)
		Fort.FLOOR:
			var skip := 0
			for f in range(2, 6):
				if shapes[v[i + STEPS[f]]] == Fort.FLOOR:
					skip |= 1 << f
			_box(bag, tint, at + Vector3(0, .86, 0), Vector3(1, .14, 1), skip)
		Fort.PILLAR:
			_box(bag, tint, at + Vector3(.28, -.3, .28), Vector3(.44, 1.3, .44), 3 if v[i + LAYER] == b else 2)
		Fort.STAIR:
			for a in Fort.boxes(Fort.STAIR, 0, b - World.STEP0):
				a.size.y -= .125 # the collision is a little generous
				_box(bag, tint, at + a.position, a.size)
		Fort.ROOF:
			var turn := b - World.TILT0
			var low := [Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)]
			var high := [Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 1, 0)]
			var a: Vector3 = low[turn]
			var c: Vector3 = high[turn]
			var n := Vector3(-Fort.AHEAD[turn].x, 1, -Fort.AHEAD[turn].z).normalized()
			var side := Vector3(Fort.RIGHT[turn])
			for s: float in [.1, -.04]:
				var base: int = bag[0].size()
				for q: Vector3 in [c - side, c, a + side, a]:
					bag[0].append(at + q + n * s)
					bag[1].append(n * signf(s))
					bag[2].append(tint)
				bag[3].append_array([base, base + 1, base + 2, base, base + 2, base + 3] if s > 0 else [base, base + 2, base + 1, base, base + 3, base + 2])


static func _pack(verts: PackedVector3Array, norms: PackedVector3Array, ids: PackedInt32Array, cols: PackedColorArray, uvs := PackedVector2Array()) -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = ids
	if not cols.is_empty():
		arr[Mesh.ARRAY_COLOR] = cols
	if not uvs.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr
