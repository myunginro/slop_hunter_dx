class_name Mesher
## Builds one chunk's geometry on a worker thread. Touches only its arguments and locals.

const SX := World.SX
const SY := World.SY
const SZ := World.SZ
const LAYER := World.LAYER
const CHUNK := World.CHUNK


## out receives: [terrain, plywood, brick, plating, firewall, concrete] surface arrays, grass positions, milliseconds.
static func run(k: Vector2i, v: PackedByteArray, d: PackedByteArray, out: Array) -> void:
	var t := Time.get_ticks_usec()
	var tufts := PackedVector3Array()
	var terrain := _terrain(k, v, d, tufts)
	var built := _built(k, v)
	out.append(terrain)
	out.append_array(built)
	out.append(tufts)
	out.append((Time.get_ticks_usec() - t) / 1000.0)


## Surface nets: one vertex per mixed cube of density samples, one quad per surface crossing.
static func _terrain(k: Vector2i, v: PackedByteArray, d: PackedByteArray, tufts: PackedVector3Array) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var ids := PackedInt32Array()
	var vert_of := {} # cube index -> vertex
	var x0 := k.x * CHUNK
	var z0 := k.y * CHUNK
	var c := PackedInt32Array()
	c.resize(8)
	var off := PackedInt32Array([0, 1, SX, SX + 1, LAYER, LAYER + 1, LAYER + SX, LAYER + SX + 1])
	for y in SY - 1:
		for z in range(maxi(z0 - 1, 0), mini(z0 + CHUNK, SZ - 1)):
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
				for j in 8:
					if c[j] >= 128:
						var b := v[i + off[j]]
						rock += float(b == World.STONE or b == World.BEDROCK)
						dirt += float(b == World.DIRT)
						junk += float(b == World.JUNK or b == World.RELIC) # both at once = relic
						tar += float(b == World.TAR or b == World.RELIC)
				cols.append(Color(rock / solid, dirt / solid, junk / solid, tar / solid))
	for y in range(1, SY - 1):
		for z in range(maxi(z0, 1), mini(z0 + CHUNK, SZ - 1)):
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
	return _pack(verts, norms, ids, cols)


static func _built(k: Vector2i, v: PackedByteArray) -> Array:
	var verts: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var norms: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var ids: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var dirs: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	for y in range(1, SY - 1):
		for z in range(k.y * CHUNK, (k.y + 1) * CHUNK):
			var i := k.x * CHUNK + z * SX + y * LAYER - 1
			for x in range(k.x * CHUNK, (k.x + 1) * CHUNK):
				i += 1
				var b := v[i]
				if b <= World.TRUNK or b > World.RUIN: # machines have their own models
					continue
				var s := b - World.PLANK
				var broken := b == World.RUIN and v[i + LAYER] <= World.TRUNK
				# Foundations reach down to meet sloped ground.
				var foot := -.6 if v[i - LAYER] != World.AIR and v[i - LAYER] < World.TRUNK else 0.0
				for f in 6:
					var n := dirs[f]
					var nx := x + int(n.x)
					var nz := z + int(n.z)
					if nx >= 0 and nz >= 0 and nx < SX and nz < SZ and not (b == World.RUIN and f > 1):
						var nb := v[nx + nz * SX + (y + int(n.y)) * LAYER]
						if nb > World.TRUNK and nb <= World.RUIN:
							continue
					var up := Vector3.UP if f > 1 else (Vector3.FORWARD if f == 0 else Vector3.BACK)
					var r := (-n).cross(up) * .5
					var mid := Vector3.ONE * .5 + n * .5
					var base := verts[s].size()
					for q: Vector3 in [mid - r + up * .5, mid + r + up * .5, mid + r - up * .5, mid - r - up * .5]:
						if q.y < .5:
							q.y = foot
						elif broken: # crumbled tops, matching along shared corners
							q.y = .3 + .7 * float(((x + int(q.x)) * 73 + (z + int(q.z)) * 151 + y * 31) % 17) / 16.0
						verts[s].append(Vector3(x, y, z) + q)
						norms[s].append(n)
					ids[s].append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var out := []
	for s in 5:
		out.append(_pack(verts[s], norms[s], ids[s], PackedColorArray()))
	return out


static func _pack(verts: PackedVector3Array, norms: PackedVector3Array, ids: PackedInt32Array, cols: PackedColorArray) -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = ids
	if not cols.is_empty():
		arr[Mesh.ARRAY_COLOR] = cols
	return arr
