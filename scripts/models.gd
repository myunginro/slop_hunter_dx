class_name Models
## 3D models assembled in code. Each bakes to one mesh, so a horde of 100 is about 100 draws.
## Human things: hard edges, flat colors. Slop: smooth, fused shapes with the slop shader.

static var _cache := {}
static var _human_mat: StandardMaterial3D
static var _slop_mat: ShaderMaterial


static func human_mat() -> StandardMaterial3D:
	if _human_mat == null:
		_human_mat = StandardMaterial3D.new()
		_human_mat.vertex_color_use_as_albedo = true
		_human_mat.vertex_color_is_srgb = true
		_human_mat.roughness = 1.0
	return _human_mat


static func slop_mat() -> ShaderMaterial:
	if _slop_mat == null:
		_slop_mat = ShaderMaterial.new()
		_slop_mat.shader = load("res://shaders/slop.gdshader")
	return _slop_mat


## parts: [Mesh, Transform3D, Color]. flat = one normal per triangle, for the low-poly look.
static func bake(parts: Array, mat: Material, flat: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for part: Array in parts:
		var src: Array = (part[0] as PrimitiveMesh).get_mesh_arrays()
		var xf: Transform3D = part[1]
		var nb := xf.basis.inverse().transposed()
		var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
		var si: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		for t in range(0, si.size(), 3):
			var a := xf * sv[si[t]]
			var b := xf * sv[si[t + 1]]
			var c := xf * sv[si[t + 2]]
			var fn := (c - a).cross(b - a).normalized()
			verts.append_array([a, b, c])
			for j in 3:
				norms.append(fn if flat else (nb * sn[si[t + j]]).normalized())
				cols.append(part[2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m


static func _box(size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> Array:
	var m := BoxMesh.new()
	m.size = size
	return [m, Transform3D(Basis.from_euler(rot * PI / 180.0), pos), color]


static func _ball(size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO, detail := 12) -> Array:
	var m := SphereMesh.new()
	m.radius = .5
	m.height = 1.0
	m.radial_segments = detail
	@warning_ignore("integer_division")
	m.rings = detail / 2
	return [m, Transform3D(Basis.from_euler(rot * PI / 180.0) * Basis.from_scale(size), pos), color]


static func enemy(kind: int) -> ArrayMesh:
	if not _cache.has(kind):
		var parts: Array = [_slopling(), _climber(), _cherub()][kind]
		_cache[kind] = bake(parts, slop_mat(), false)
	return _cache[kind]


## An airbrushed grin with far too many teeth.
static func _face(p: Array, at: Vector3, s: float) -> void:
	var white := Color(.95, .95, .92)
	var dark := Color(.02, .02, .05)
	p.append(_ball(Vector3(.17, .2, .1) * s, at + Vector3(-.12, .08, 0) * s, white))
	p.append(_ball(Vector3(.22, .15, .1) * s, at + Vector3(.13, .11, 0) * s, white))
	p.append(_ball(Vector3(.08, .1, .06) * s, at + Vector3(-.09, .08, -.05) * s, dark, Vector3.ZERO, 8))
	p.append(_ball(Vector3(.07, .07, .06) * s, at + Vector3(.17, .09, -.05) * s, dark, Vector3.ZERO, 8))
	p.append(_ball(Vector3(.4, .15, .1) * s, at + Vector3(0, -.12, 0) * s, Color(.3, .03, .1)))
	for i in 9:
		var x := (i - 4) * .043
		p.append(_ball(Vector3(.045, .085, .05) * s, at + Vector3(x, -.1 + absf(x) * .15, -.045) * s, white, Vector3.ZERO, 6))


static func _hand(p: Array, at: Vector3, color: Color, fingers: int) -> void:
	p.append(_ball(Vector3(.16, .16, .16), at, color, Vector3.ZERO, 8))
	for i in fingers:
		var a := lerpf(-1.1, 1.1, float(i) / (fingers - 1))
		p.append(_ball(Vector3(.05, .05, .2), at + Vector3(sin(a) * .13, 0, -cos(a) * .13), color, Vector3(0, -rad_to_deg(a), 0), 6))


static func _slopling() -> Array:
	var skin := Color(.95, .5, .42)
	var p := [
		_ball(Vector3(.75, .95, .62), Vector3(0, .62, 0), Color(.45, .22, .75)),
		_ball(Vector3(.6, .6, .55), Vector3(.03, 1.2, -.03), skin),
		_ball(Vector3(.62, .3, .58), Vector3(.02, 1.42, .06), Color(.95, .72, .2)),
		_ball(Vector3(.3, .5, .3), Vector3(-.18, .2, 0), Color(.2, .5, .8)),
		_ball(Vector3(.3, .5, .3), Vector3(.18, .2, .04), Color(.2, .5, .8)),
		_ball(Vector3(.17, .17, .6), Vector3(-.38, .85, -.22), skin, Vector3(8, 10, 0)),
		_ball(Vector3(.17, .17, .7), Vector3(.38, .8, -.24), skin, Vector3(-6, -8, 0)),
	]
	_face(p, Vector3(.02, 1.2, -.29), 1.0)
	_hand(p, Vector3(-.42, .9, -.5), skin, 7)
	_hand(p, Vector3(.42, .78, -.56), skin, 6)
	return p


## The Ladder Climber: a networking professional with one arm per opportunity.
static func _climber() -> Array:
	var skin := Color(.9, .62, .48)
	var suit := Color(.07, .2, .5)
	var p := [
		_ball(Vector3(.62, .95, .45), Vector3(0, .95, 0), suit),
		_ball(Vector3(.2, .6, .1), Vector3(0, 1.0, -.2), Color(.93, .95, 1)),
		_ball(Vector3(.09, .45, .08), Vector3(.02, .98, -.25), Color(.85, .1, .2)),
		_ball(Vector3(.44, .5, .44), Vector3(0, 1.6, 0), skin),
		_ball(Vector3(.48, .24, .5), Vector3(0, 1.8, .04), Color(.2, .1, .05)),
		_ball(Vector3(.22, .65, .22), Vector3(-.15, .3, 0), suit),
		_ball(Vector3(.22, .65, .22), Vector3(.15, .3, 0), suit),
	]
	_face(p, Vector3(0, 1.6, -.22), .85)
	for s: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.16, .16, .65), Vector3(s * .36, 1.3, -.25), suit, Vector3(25, -s * 12, 0)))
		p.append(_ball(Vector3(.16, .16, .6), Vector3(s * .36, .85, -.22), suit, Vector3(-10, -s * 15, 0)))
		_hand(p, Vector3(s * .42, 1.46, -.55), skin, 6)
		_hand(p, Vector3(s * .44, .8, -.5), skin, 5)
	return p


## Flyer: a stock-art cherub nobody asked for. Wing count varies by opinion.
static func _cherub() -> Array:
	var skin := Color(1, .66, .58)
	var p := [
		_ball(Vector3(.6, .6, .55), Vector3(0, .4, 0), skin),
		_ball(Vector3(.5, .48, .48), Vector3(0, .85, -.05), skin),
		_ball(Vector3(.54, .26, .5), Vector3(0, 1.03, .02), Color(1, .85, .4)),
		_ball(Vector3(.2, .4, .2), Vector3(-.15, .08, .1), skin, Vector3(35, 0, 0)),
		_ball(Vector3(.2, .4, .2), Vector3(.15, .08, .1), skin, Vector3(35, 0, 0)),
	]
	_face(p, Vector3(0, .83, -.28), .85)
	for s: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.9, .3, .07), Vector3(s * .55, .75, .2), Color(.9, .95, 1), Vector3(0, s * 15, s * 25)))
		p.append(_ball(Vector3(.7, .24, .07), Vector3(s * .5, .45, .22), Color(.8, .85, 1), Vector3(0, s * 15, -s * 8)))
	p.append(_ball(Vector3(.6, .2, .07), Vector3(.12, 1.15, .25), Color(.95, .8, 1), Vector3(0, 20, 70)))
	return p


static func human(shirt: Color) -> ArrayMesh:
	var skin := Color("d9a27c")
	var jeans := Color("35507a")
	return bake([
		_box(Vector3(.5, .62, .28), Vector3(0, 1.0, 0), shirt),
		_box(Vector3(.52, .08, .3), Vector3(0, 1.12, 0), shirt.darkened(.45)),
		_box(Vector3(.52, .08, .3), Vector3(0, .88, 0), shirt.darkened(.45)),
		_box(Vector3(.36, .36, .34), Vector3(0, 1.5, 0), skin, Vector3(0, 4, 0)),
		_box(Vector3(.4, .14, .38), Vector3(0, 1.7, .01), Color("3b3b44"), Vector3(0, 0, 4)),
		_box(Vector3(.13, .1, .04), Vector3(-.09, 1.53, -.18), Color("1c1c20")),
		_box(Vector3(.13, .1, .04), Vector3(.09, 1.53, -.18), Color("1c1c20")),
		_box(Vector3(.4, .45, .2), Vector3(0, 1.05, .23), Color("7a6a3a"), Vector3(0, 0, -3)),
		_box(Vector3(.2, .7, .24), Vector3(-.13, .36, 0), jeans),
		_box(Vector3(.2, .7, .24), Vector3(.13, .36, 0), jeans),
		_box(Vector3(.22, .1, .34), Vector3(-.13, .05, -.04), Color("e8e4d8")),
		_box(Vector3(.22, .1, .34), Vector3(.13, .05, -.04), Color("d8402f")),
		_box(Vector3(.15, .15, .55), Vector3(-.3, 1.15, -.25), skin),
		_box(Vector3(.15, .15, .55), Vector3(.3, 1.15, -.25), skin),
	], human_mat(), true)


## Held items: 0 pickaxe, 1 pistol, 2 plank, 3 brick.
static func tool(kind: int) -> ArrayMesh:
	var parts: Array = []
	match kind:
		0:
			for i in 8:
				parts.append(_box(Vector3.ONE * .075, Vector3(0, -.2 + i * .07, .05 - i * .045), Color("6b4a2c").lightened(.08 * (i % 2))))
			for i in range(-3, 4):
				parts.append(_box(Vector3.ONE * .08, Vector3(0, .36 - absi(i) * .035 + i * .05, -.3 + i * .075), Color("4f9c96").darkened(.12 * (absi(i) % 2))))
		1:
			parts = [
				_box(Vector3(.09, .12, .5), Vector3(0, .02, -.22), Color("b9bec6")),
				_box(Vector3(.1, .05, .52), Vector3(0, .09, -.22), Color("7e858f")),
				_box(Vector3(.05, .05, .08), Vector3(0, .03, -.5), Color("22242a")),
				_box(Vector3(.085, .26, .13), Vector3(0, -.15, 0), Color("3a3d45"), Vector3(-14, 0, 0)),
				_box(Vector3(.06, .07, .16), Vector3(0, .15, -.1), Color("2d5f8a")),
				_box(Vector3(.005, .06, .1), Vector3(-.05, .02, -.15), Color("ffd23c")),
			]
		2:
			for i in 4:
				parts.append(_box(Vector3(.16, .04, 1.0), Vector3((i % 2) * .05, -.1 + i * .045, -.25), Color("b08a58").darkened(.1 * (i % 3)), Vector3(0, i * 3 - 4, 0)))
		3: parts = [_box(Vector3(.2, .12, .4), Vector3(0, -.05, -.25), Color("8f4a38"), Vector3(0, 20, 0))]
	return bake(parts, human_mat(), true)


## The Box: everything left that was never digitised.
static func the_box() -> ArrayMesh:
	var card := Color("b98a55")
	return bake([
		_box(Vector3(1.0, .08, .8), Vector3(0, .04, 0), card),
		_box(Vector3(1.0, .6, .06), Vector3(0, .3, .4), card),
		_box(Vector3(1.0, .6, .06), Vector3(0, .3, -.4), card.darkened(.08)),
		_box(Vector3(.06, .6, .8), Vector3(.5, .3, 0), card.darkened(.05)),
		_box(Vector3(.06, .6, .8), Vector3(-.5, .3, 0), card.darkened(.05)),
		_box(Vector3(1.0, .04, .34), Vector3(0, .62, .54), card.lightened(.1), Vector3(25, 0, 0)),
		_box(Vector3(1.0, .04, .34), Vector3(0, .62, -.54), card.lightened(.1), Vector3(-25, 0, 0)),
		_box(Vector3(.12, .5, .36), Vector3(-.32, .5, .1), Color("1d1d22"), Vector3(0, 0, 6)),
		_box(Vector3(.125, .2, .3), Vector3(-.32, .55, .1), Color("f0ead8"), Vector3(0, 0, 6)),
		_box(Vector3(.1, .55, .4), Vector3(-.14, .5, .05), Color("d8402f"), Vector3(0, 0, -5)),
		_box(Vector3(.5, .5, .02), Vector3(.18, .6, .22), Color("2f58c9"), Vector3(-10, 0, 8)),
		_box(Vector3(.42, .42, .03), Vector3(.2, .58, .08), Color("f2d24a"), Vector3(-14, 0, -7)),
		_box(Vector3(.2, .3, .2), Vector3(.25, .5, -.18), Color("8d8d95"), Vector3(0, 30, 0)),
	], human_mat(), true)
