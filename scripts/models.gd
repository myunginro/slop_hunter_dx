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
		if kind == Foes.DEEPFAKE:
			_cache[kind] = bake(_human_parts(Color("4a7ac0")), slop_mat(), false)
			return _cache[kind]
		var makers: Array[Callable] = [_slopling, _climber, _cherub, _unicorn, _hyperscaler, _leader, _scammer, _app, _trial, _slopling,
			_miner, _rsa, _tunneler, _treb, _scraper, _zeroday, _influencer, _spam, _engineer, _cannon, _tower, _mill,
			_video, _titan, _ceo, _brag, _consent, _spyware, _tokens,
			_shambler, _swiper, _pentest, _consultant, _rack]
		_cache[kind] = bake(makers[kind].call(), slop_mat(), false)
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


## The Burn-Rate Startup: a unicorn, technically.
static func _unicorn() -> Array:
	var hide := Color(1, .8, .95)
	var p := [
		_ball(Vector3(.7, .7, 1.0), Vector3(0, .65, .1), hide),
		_ball(Vector3(.45, .7, .45), Vector3(0, 1.0, -.3), hide, Vector3(25, 0, 0)),
		_ball(Vector3(.45, .42, .6), Vector3(0, 1.25, -.45), hide),
		_ball(Vector3(.1, .6, .1), Vector3(.02, 1.62, -.6), Color(1, .8, .2), Vector3(-25, 0, 5)),
		_ball(Vector3(.2, .7, .3), Vector3(0, 1.2, -.05), Color(.3, .7, 1), Vector3(25, 0, 0)),
		_ball(Vector3(.2, .55, .25), Vector3(.1, .95, .02), Color(.8, .3, 1), Vector3(25, 0, 0)),
		_ball(Vector3(.2, .2, .7), Vector3(0, .8, .7), Color(.3, 1, .7), Vector3(-35, 0, 0)),
	]
	for i in 5: # investors asked for more legs
		p.append(_ball(Vector3(.18, .6, .18), Vector3(-.28 + i * .14, .25, -.2 + (i % 2) * .6), hide))
	_face(p, Vector3(0, 1.25, -.75), .7)
	return p


## A body, a head and two legs: the base most corporate slop is generated from.
static func _suit(body: Color, skin: Color, arms: int, reach: float) -> Array:
	var p := [
		_ball(Vector3(.6, .95, .45), Vector3(0, .95, 0), body), _ball(Vector3(.45, .5, .44), Vector3(0, 1.6, 0), skin),
		_ball(Vector3(.22, .65, .22), Vector3(-.15, .3, 0), body.darkened(.3)), _ball(Vector3(.22, .65, .22), Vector3(.15, .3, 0), body.darkened(.3)),
	]
	_face(p, Vector3(0, 1.6, -.22), .85)
	for i in arms:
		var s := -1.0 if i % 2 == 0 else 1.0
		p.append(_ball(Vector3(.16, .16, reach), Vector3(s * .36, 1.2 - i * .1, -reach * .4), body, Vector3(10, -s * 10, 0)))
		_hand(p, Vector3(s * .42, 1.25 - i * .1, -reach * .85), skin, 6)
	return p


static func _leader() -> Array:
	var p := _suit(Color(.25, .3, .4), Color(.95, .75, .6), 2, .5)
	p.append(_ball(Vector3(.5, .2, .48), Vector3(0, 1.82, .03), Color(.6, .6, .62)))
	p.append(_ball(Vector3(1.0, .6, .06), Vector3(0, 2.4, 0), Color(.95, .97, 1))) # a permanent speech bubble
	for i in 3:
		p.append(_ball(Vector3(.6, .05, .05), Vector3(0, 2.52 - i * .12, -.04), Color(.1, .4, .75)))
	return p


static func _scammer() -> Array:
	var p := _suit(Color(.55, .5, .2), Color(.8, .6, .5), 2, .6)
	p.append(_ball(Vector3(.14, .4, .14), Vector3(.3, 1.6, -.05), Color(.05, .05, .08))) # headset
	p.append(_ball(Vector3(.55, .1, .5), Vector3(0, 1.85, 0), Color(.05, .05, .08)))
	return p


static func _app() -> Array:
	var p := [_ball(Vector3(1.0, 1.8, .4), Vector3(0, .95, 0), Color(.1, .1, .14)), _ball(Vector3(.85, 1.55, .3), Vector3(0, .95, -.09), Color(.55, .3, 1))]
	_face(p, Vector3(0, 1.2, -.22), 1.2)
	for i in 6:
		p.append(_ball(Vector3(.18, .18, .08), Vector3((i % 3 - 1) * .24, .62 - (i / 3) * .24, -.2), Color.from_hsv(i / 6.0, .8, 1)))
	p.append(_ball(Vector3(.3, .3, .2), Vector3(.45, 1.75, -.1), Color(1, .1, .1))) # notification
	return p


static func _trial() -> Array:
	var p := [_ball(Vector3(.45, .55, .4), Vector3(0, .32, 0), Color(.4, 1, .6))]
	_face(p, Vector3(0, .38, -.18), .7)
	return p


static func _miner() -> Array:
	var p := [_ball(Vector3(.8, .8, 1.1), Vector3(0, .5, 0), Color(.5, .4, .55)), _ball(Vector3(.5, .22, .5), Vector3(0, .95, -.2), Color(1, .8, .1))]
	_face(p, Vector3(0, .6, -.52), .9)
	_hand(p, Vector3(-.5, .35, -.55), Color(1, .6, .6), 8)
	_hand(p, Vector3(.5, .35, -.55), Color(1, .6, .6), 7)
	return p


static func _rsa() -> Array:
	var p := [_ball(Vector3(1.7, 1.5, 2.2), Vector3(0, 1.2, .1), Color(.35, .4, .5), Vector3.ZERO, 20), _ball(Vector3(.9, .9, 1.5), Vector3(0, 1.1, -1.3), Color(.8, .7, .3))]
	_face(p, Vector3(0, 1.75, -.95), 1.5)
	for i in 6:
		p.append(_ball(Vector3(.35, .8, .35), Vector3(-.6 + (i % 3) * .6, .35, -.5 + (i / 3) * 1.0), Color(.2, .22, .3)))
	p.append(_ball(Vector3(.2, .7, .2), Vector3(0, 2.2, .3), Color(1, .85, .2))) # a key, sort of
	p.append(_ball(Vector3(.55, .5, .15), Vector3(0, 2.6, .3), Color(1, .85, .2)))
	return p


static func _tunneler() -> Array:
	var p := []
	for i in 3: # three overlapping states
		p.append(_ball(Vector3(.7, 1.7, .6), Vector3((i - 1) * .28, 1.0, (i % 2) * .15), [Color(.2, .9, 1), Color(.6, .3, 1), Color(1, .3, .8)][i]))
	_face(p, Vector3(-.2, 1.5, -.3), 1.0)
	_face(p, Vector3(.25, 1.2, -.28), .8)
	return p


static func _treb() -> Array:
	var p := [_ball(Vector3(1.6, .7, 1.9), Vector3(0, .7, 0), Color(.25, .5, .3), Vector3.ZERO, 16), _ball(Vector3(.3, .3, 2.6), Vector3(0, 1.8, .2), Color(.2, .3, .25), Vector3(-35, 0, 0)), _ball(Vector3(.7, .3, .5), Vector3(0, 2.5, 1.1), Color(.1, .9, .4))]
	_face(p, Vector3(0, .85, -.92), 1.3)
	for i in 4:
		p.append(_ball(Vector3(.3, .7, .7), Vector3(-.8 if i % 2 == 0 else .8, .4, -.6 + (i / 2) * 1.2), Color(.1, .12, .12)))
	return p


static func _scraper() -> Array:
	var p := [_ball(Vector3(.6, .5, .9), Vector3(0, .7, 0), Color(.9, .5, .1))]
	_face(p, Vector3(0, .8, -.42), .9)
	for i in 8: # it is a crawler, after all
		var s := -1.0 if i < 4 else 1.0
		p.append(_ball(Vector3(.7, .09, .09), Vector3(s * .5, .55, -.3 + (i % 4) * .22), Color(.4, .2, .05), Vector3(0, 0, s * 35)))
		p.append(_ball(Vector3(.08, .6, .08), Vector3(s * .78, .28, -.3 + (i % 4) * .22), Color(.4, .2, .05)))
	return p


static func _zeroday() -> Array:
	var p := [_ball(Vector3(2.0, 1.5, 2.0), Vector3(0, .75, 0), Color(.1, .5, .2), Vector3.ZERO, 24)]
	for i in 12: # pop-ups and stolen passwords, half digested
		var a := i * 2.4
		p.append(_ball(Vector3(.5, .35, .2), Vector3(cos(a) * .75, .4 + (i % 4) * .3, sin(a) * .75), Color.from_hsv(fmod(i * .23, 1.0), .7, 1), Vector3(0, -rad_to_deg(a) + 90, 0)))
	_face(p, Vector3(0, 1.0, -.95), 1.6)
	_face(p, Vector3(.6, 1.35, -.5), .7)
	return p


static func _influencer() -> Array:
	var p := _suit(Color(1, .5, .75), Color(1, .78, .66), 2, .75)
	for i in 14: # ring light halo
		var a := TAU * i / 14
		p.append(_ball(Vector3(.16, .16, .1), Vector3(cos(a) * .5, 1.65 + sin(a) * .5, .15), Color(1, 1, .9), Vector3.ZERO, 6))
	p.append(_ball(Vector3(.6, .5, .5), Vector3(0, 1.75, .08), Color(.95, .85, .5)))
	return p


static func _engineer() -> Array:
	var p := _suit(Color(1, .5, .1), Color(.95, .75, .62), 2, .55)
	p.append(_ball(Vector3(.56, .32, .58), Vector3(0, 1.84, 0), Color(1, .85, .1))) # hard hat
	p.append(_ball(Vector3(.64, .1, .5), Vector3(0, .95, 0), Color(.85, 1, .3)))
	p.append(_ball(Vector3(.1, .1, .9), Vector3(.45, 1.35, -.5), Color(.6, .62, .68), Vector3(50, 0, 0))) # a wrench, generated
	p.append(_ball(Vector3(.3, .22, .1), Vector3(.45, 1.75, -.85), Color(.6, .62, .68)))
	return p


static func _cannon() -> Array:
	var p := [
		_ball(Vector3(1.9, .9, 2.0), Vector3(0, .6, .1), Color(.5, .25, .75), Vector3.ZERO, 20), _ball(Vector3(.95, .95, 2.9), Vector3(0, 1.45, -.5), Color(.95, .6, .75), Vector3(18, 0, 0), 20),
		_ball(Vector3(.8, .8, .3), Vector3(0, 1.87, -1.8), Color(.08, .02, .1), Vector3(18, 0, 0))]
	_face(p, Vector3(0, .75, -.92), 1.7)
	for i in 5: # wheels, roughly
		p.append(_ball(Vector3(.3, .95, .95), Vector3(-1.0 if i % 2 == 0 else 1.0, .45, -.55 + i * .32), Color(.25, .12, .35)))
	for i in 7: # the lips have fingers
		var a := TAU * i / 7
		p.append(_ball(Vector3(.12, .12, .5), Vector3(cos(a) * .42, 1.85 + sin(a) * .42, -1.85), Color(.98, .7, .6), Vector3(18, 0, 0), 6))
	return p


static func _tower() -> Array:
	var p := []
	for i in 5:
		p.append(_ball(Vector3(2.3 - i * .12, 1.35, 2.2 - i * .1), Vector3(sin(i * 2.0) * .1, .7 + i * .95, 0), Color.from_hsv(.52 + i * .05, .45, .85), Vector3.ZERO, 18))
		if i % 2 == 0:
			_face(p, Vector3(.15 - i * .1, .8 + i * .95, -1.02 + i * .05), 1.6)
	for i in 9: # a ladder nobody checked
		p.append(_ball(Vector3(1.0, .12, .12), Vector3(0, .4 + i * .5, 1.12 - i * .03), Color(.95, .8, .3), Vector3(0, 0, sin(i * 3.0) * 14), 6))
	p.append(_ball(Vector3(1.6, .18, 1.5), Vector3(0, 5.0, -1.0), Color(.95, .8, .3)))
	for i in 4:
		p.append(_ball(Vector3(.4, .9, .9), Vector3(-1.1 if i % 2 == 0 else 1.1, .4, -.6 + (i / 2) * 1.2), Color(.15, .2, .3)))
	return p


static func _mill() -> Array:
	var p := [
		_ball(Vector3(2.4, 2.0, 2.0), Vector3(0, 1.0, 0), Color(.95, .95, 1.0), Vector3.ZERO, 22), _ball(Vector3(1.3, .9, 1.3), Vector3(0, 2.1, .1), Color(.3, .5, 1)),
		_ball(Vector3(1.5, .6, .5), Vector3(0, .65, -.85), Color(.08, .05, .12))]
	_face(p, Vector3(0, 1.45, -.88), 2.0)
	for i in 8: # drafts falling out of its mouth
		p.append(_ball(Vector3(.5, .05, .65), Vector3(sin(i * 2.1) * .5, .1 + i * .07, -1.2 - (i % 3) * .2), Color.from_hsv(i / 8.0, .25, 1), Vector3(i * 9 - 30, i * 40, 0), 6))
	return p


static func _spam() -> Array:
	var p := [_ball(Vector3(.6, .4, .12), Vector3(0, .25, 0), Color(.98, .97, .9)), _ball(Vector3(.14, .14, .1), Vector3(0, .28, -.06), Color(.9, .1, .1), Vector3.ZERO, 6)]
	for s: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.5, .16, .05), Vector3(s * .42, .35, .05), Color(.8, .9, 1), Vector3(0, 0, s * 25), 6))
	return p


## The boss: a data centre that grew a face and got up.
static func _hyperscaler() -> Array:
	var shell := Color(.75, .8, .9)
	var p := [
		_ball(Vector3(3.8, 4.2, 3.0), Vector3(0, 3.6, 0), shell, Vector3.ZERO, 24),
		_ball(Vector3(2.6, 1.6, 2.4), Vector3(0, 5.6, 0), Color(.6, .7, .9), Vector3.ZERO, 20),
		_ball(Vector3(1.1, .7, 1.1), Vector3(-.8, 6.4, .2), Color(.9, .95, 1)), _ball(Vector3(1.1, .7, 1.1), Vector3(.8, 6.3, .3), Color(.9, .95, 1)),
	]
	for i in 6: # server lights, airbrushed
		for s: float in [-1.0, 1.0]:
			p.append(_ball(Vector3(.9, .16, .3), Vector3(s * 1.0, 2.0 + i * .28, -1.28 - sin(i * .6) * .2), [Color(.1, 1, .5), Color(.1, .6, 1), Color(1, .2, .7)][i % 3]))
	for s: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(1.2, 2.4, 1.3), Vector3(s * 1.0, 1.0, 0), Color(.4, .45, .6)))
		p.append(_ball(Vector3(.7, .7, 3.0), Vector3(s * 2.1, 3.4, -1.0), shell, Vector3(12, -s * 10, 0)))
		for f in 7:
			p.append(_ball(Vector3(.2, .2, .8), Vector3(s * 2.3 + (f - 3) * .16, 3.7, -2.6), Color(1, .7, .6), Vector3(0, (3 - f) * 12, 0), 8))
	_face(p, Vector3(0, 4.7, -1.55), 3.4)
	return p


## Vertical video with legs. The captions are wrong.
static func _video() -> Array:
	var p := [_ball(Vector3(.85, 1.5, .22), Vector3(0, .95, 0), Color(.05, .05, .08)), _ball(Vector3(.74, 1.3, .18), Vector3(0, .97, -.06), Color(.95, .3, .75)), _ball(Vector3(.7, .6, .18), Vector3(0, .6, -.07), Color(.2, .8, 1))]
	_face(p, Vector3(0, 1.15, -.17), 1.25)
	p.append(_ball(Vector3(.3, .3, .08), Vector3(0, .66, -.18), Color(1, 1, 1))) # play button, always on
	p.append(_ball(Vector3(.6, .07, .06), Vector3(0, .42, -.17), Color(1, .9, .1)))
	p.append(_ball(Vector3(.45, .07, .06), Vector3(-.04, .33, -.16), Color(1, 1, 1)))
	for side: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.16, .4, .16), Vector3(side * .2, .16, 0), Color(.95, .6, .5)))
		_hand(p, Vector3(side * .55, .95, -.2), Color(.95, .6, .5), 7)
	return p


## A suit so large it has its own gravity. The vest is load-bearing.
static func _titan() -> Array:
	var skin := Color(.95, .72, .6)
	var p := [
		_ball(Vector3(1.7, 1.9, 1.3), Vector3(0, 1.5, 0), Color(.3, .55, .75), Vector3.ZERO, 18), _ball(Vector3(1.8, 1.5, 1.2), Vector3(0, 1.65, .1), Color(.2, .22, .28), Vector3.ZERO, 18),
		_ball(Vector3(.8, .8, .75), Vector3(0, 2.75, -.05), skin), _ball(Vector3(.82, .3, .8), Vector3(0, 3.08, .05), Color(.75, .75, .78)),
		_ball(Vector3(.5, .9, .5), Vector3(-.4, .4, 0), Color(.75, .68, .5)), _ball(Vector3(.5, .9, .5), Vector3(.4, .4, 0), Color(.75, .68, .5)),
	]
	_face(p, Vector3(0, 2.72, -.42), 1.5)
	for side: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.4, .4, 1.3), Vector3(side * 1.0, 1.9, -.4), Color(.3, .55, .75), Vector3(15, -side * 10, 0)))
		_hand(p, Vector3(side * 1.1, 1.75, -1.1), skin, 8)
		for i in 4: # term sheets
			p.append(_ball(Vector3(.34, .06, .2), Vector3(side * 1.1, 1.95 + i * .07, -1.15), Color(.45, .85, .5), Vector3(0, i * 20, 0), 6))
	return p


## The AI CEO: one enormous plain grey t-shirt, a headset mic and a very sincere expression.
static func _ceo() -> Array:
	var skin := Color(1, .78, .68)
	var shirt := Color(.42, .44, .48)
	var p := [
		_ball(Vector3(2.9, 3.0, 2.0), Vector3(0, 3.3, 0), shirt, Vector3.ZERO, 22), _ball(Vector3(1.7, 1.9, 1.6), Vector3(0, 5.6, -.1), skin, Vector3.ZERO, 20),
		_ball(Vector3(1.8, .8, 1.75), Vector3(.05, 6.35, .1), Color(.35, .22, .12)), _ball(Vector3(.1, .1, 1.0), Vector3(.75, 5.2, -.6), Color(.05, .05, .06), Vector3(0, 30, 0)),
		_ball(Vector3(.2, .16, .2), Vector3(.45, 5.05, -1.0), Color(.05, .05, .06)),
	]
	_face(p, Vector3(0, 5.6, -.95), 3.0)
	for side: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(1.0, 2.3, 1.0), Vector3(side * .7, 1.2, 0), Color(.15, .2, .35)))
		p.append(_ball(Vector3(1.2, .5, 1.8), Vector3(side * .7, .25, -.2), Color(.95, .95, .95))) # very expensive plain trainers
		p.append(_ball(Vector3(.7, .7, 2.4), Vector3(side * 1.75, 3.7, -.9), shirt, Vector3(20, -side * 12, 0)))
		p.append(_ball(Vector3(.8, .7, .8), Vector3(side * 2.0, 4.0, -2.1), skin))
		for f in 8: # explaining hands
			p.append(_ball(Vector3(.17, .17, .75), Vector3(side * 2.0 + (f - 3.5) * .15, 4.15, -2.6), skin, Vector3(15, (3.5 - f) * 12, 0), 8))
	return p


static func _brag() -> Array:
	var p := [_ball(Vector3(1.1, 1.2, .2), Vector3(0, .95, 0), Color(.96, .97, 1)), _ball(Vector3(1.0, .5, .16), Vector3(0, .62, -.06), Color(.2, .5, .85))]
	_face(p, Vector3(-.22, 1.25, -.12), .7)
	for i in 4:
		p.append(_ball(Vector3(.4 if i else .5, .055, .05), Vector3(.24, 1.38 - i * .11, -.1), Color(.15, .2, .3), Vector3.ZERO, 6))
	for i in 3: # thumbs up, heart, clap
		p.append(_ball(Vector3(.17, .17, .1), Vector3(-.3 + i * .2, .5, -.16), [Color(.2, .6, 1), Color(1, .25, .3), Color(.3, .85, .4)][i], Vector3.ZERO, 8))
	for side: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.16, .42, .16), Vector3(side * .22, .2, 0), Color(.1, .25, .5)))
	_hand(p, Vector3(.6, .95, -.25), Color(.95, .75, .6), 6)
	return p


static func _consent() -> Array:
	var p := [_ball(Vector3(.85, .85, .5), Vector3(0, .6, 0), Color(.97, .97, 1)), _ball(Vector3(.66, .66, .3), Vector3(0, .6, -.14), Color(.2, .5, 1))]
	_face(p, Vector3(0, .52, -.3), .85)
	p.append(_ball(Vector3(.12, .4, .1), Vector3(-.16, .98, -.2), Color(.2, .9, .4), Vector3(0, 0, 40))) # pre-ticked for your convenience
	p.append(_ball(Vector3(.12, .7, .1), Vector3(.14, 1.06, -.2), Color(.2, .9, .4), Vector3(0, 0, -35)))
	for side: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.14, .3, .14), Vector3(side * .2, .13, 0), Color(.95, .6, .5)))
	return p


static func _spyware() -> Array:
	var p := [_ball(Vector3(.75, .75, .75), Vector3(0, .85, 0), Color(.95, .95, .92)), _ball(Vector3(.45, .45, .2), Vector3(0, .85, -.31), Color(.9, .15, .2)), _ball(Vector3(.2, .24, .12), Vector3(0, .85, -.4), Color(.02, .02, .04))]
	for i in 7:
		var a := TAU * i / 7
		p.append(_ball(Vector3(.1, .75, .1), Vector3(cos(a) * .35, .32, sin(a) * .35), Color(.3, .1, .35), Vector3(sin(a) * 30, 0, -cos(a) * 30), 6))
	return p


## A coin-operated problem.
static func _tokens() -> Array:
	var gold := Color(1, .78, .2)
	var p := [_ball(Vector3(1.0, .9, .9), Vector3(0, .6, 0), Color(.15, .6, .4))]
	_face(p, Vector3(0, .65, -.43), 1.1)
	for i in 6:
		p.append(_ball(Vector3(.5, .12, .5), Vector3(sin(i * 2.0) * .1, 1.08 + i * .1, cos(i * 1.7) * .08), gold.darkened(.12 * (i % 2)), Vector3(sin(i * 3.0) * 12, 0, 0), 10))
	for side: float in [-1.0, 1.0]:
		_hand(p, Vector3(side * .58, .55, -.35), Color(.15, .6, .4), 6)
		p.append(_ball(Vector3(.2, .3, .2), Vector3(side * .25, .12, 0), Color(.1, .4, .3)))
	return p


## Bent over a phone that lights up what is left of the face.
static func _shambler() -> Array:
	var skin := Color(.66, .7, .62)
	var p := [
		_ball(Vector3(.58, .78, .5), Vector3(0, .95, .02), Color(.36, .38, .48), Vector3(-18, 0, 0)), _ball(Vector3(.42, .44, .42), Vector3(0, 1.42, -.24), skin),
		_ball(Vector3(.5, .3, .42), Vector3(0, 1.56, -.14), Color(.2, .17, .16)), _ball(Vector3(.2, .32, .04), Vector3(.02, 1.08, -.62), Color(.55, .95, 1), Vector3(-50, 0, 0)),
		_ball(Vector3(.3, .2, .12), Vector3(0, 1.36, -.42), Color(.6, .95, 1)), _ball(Vector3(.16, .5, .16), Vector3(-.16, .3, .05), Color(.25, .26, .34), Vector3(10, 0, 0)), _ball(Vector3(.16, .5, .16), Vector3(.17, .3, -.05), Color(.25, .26, .34), Vector3(-14, 0, 0))]
	for side: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.15, .6, .15), Vector3(side * .3, 1.06, -.3), skin, Vector3(62, side * 24, 0)))
		_hand(p, Vector3(side * .12, 1.04, -.58), skin, 6)
	return p


## Mostly ears, teeth and a sack.
static func _swiper() -> Array:
	var skin := Color(.45, .78, .35)
	var p := [_ball(Vector3(.44, .5, .4), Vector3(0, .42, 0), skin), _ball(Vector3(.5, .42, .42), Vector3(0, .76, -.08), skin.lightened(.1)), _ball(Vector3(.5, .6, .5), Vector3(0, .62, .34), Color(.72, .6, .42))]
	_face(p, Vector3(0, .74, -.28), .9)
	for side: float in [-1.0, 1.0]:
		p.append(_ball(Vector3(.5, .18, .08), Vector3(side * .42, .88, 0), skin, Vector3(0, side * 20, side * 24)))
		p.append(_ball(Vector3(.13, .3, .2), Vector3(side * .13, .12, -.03), skin.darkened(.3)))
		_hand(p, Vector3(side * .34, .5, -.25), skin, 7)
	return p


## A hood with nothing much in it.
static func _pentest() -> Array:
	var cloth := Color(.1, .11, .16)
	var p := _suit(cloth, Color(.12, .9, .45), 2, .5)
	p.append(_ball(Vector3(.56, .6, .56), Vector3(0, 1.68, .06), cloth))
	p.append(_ball(Vector3(.36, .38, .1), Vector3(0, 1.64, -.23), Color(.02, .05, .03)))
	for i in 5: # characters drifting where the eyes should be
		p.append(_ball(Vector3(.05, .05, .04), Vector3(-.12 + i * .06, 1.68 - (i % 3) * .07, -.28), Color(.3, 1, .5), Vector3.ZERO, 6))
	p.append(_ball(Vector3(.5, .04, .34), Vector3(0, 1.12, -.5), Color(.25, .27, .3)))
	p.append(_ball(Vector3(.5, .34, .04), Vector3(0, 1.28, -.68), Color(.2, .9, .5), Vector3(-14, 0, 0)))
	return p


static func _consultant() -> Array:
	var p := _suit(Color(.16, .22, .42), Color(.94, .78, .68), 4, .6)
	p.append(_ball(Vector3(.5, .22, .5), Vector3(0, 1.86, .03), Color(.35, .24, .14)))
	p.append(_ball(Vector3(.14, .5, .06), Vector3(0, 1.15, -.3), Color(.9, .25, .2)))
	p.append(_ball(Vector3(1.1, .75, .05), Vector3(0, 2.5, .1), Color(.97, .97, 1))) # the deck
	for i in 4: # every chart goes up
		p.append(_ball(Vector3(.13, .14 + i * .12, .05), Vector3(-.3 + i * .2, 2.3 + i * .06, .06), Color(.1, .75, .4)))
	return p


## Four storeys of somebody else's computer, hanging in the air.
static func _rack() -> Array:
	var shell := Color(.13, .14, .2)
	var p := [_box(Vector3(4.4, 6.6, 3.0), Vector3(0, 4.0, 0), shell), _box(Vector3(4.8, .5, 3.4), Vector3(0, 7.3, 0), shell.lightened(.12)), _box(Vector3(4.8, .5, 3.4), Vector3(0, .75, 0), shell.lightened(.12)),
		_ball(Vector3(3.2, 1.1, 2.4), Vector3(0, .5, 0), Color(.35, .95, 1))]
	for side: float in [-1.0, 1.0]:
		for y in 9:
			p.append(_box(Vector3(3.9, .46, .08), Vector3(0, 1.4 + y * .68, side * 1.52), Color(.24, .25, .34)))
			for x in 7:
				p.append(_box(Vector3(.16, .12, .06), Vector3(-1.6 + x * .36, 1.4 + y * .68, side * 1.58), [Color(.25, 1, .5), Color(.3, .8, 1), Color(1, .3, .8), Color(.1, .12, .16)][(x * 5 + y * 3) % 4]))
		p.append(_ball(Vector3(.9, 2.6, .9), Vector3(side * 2.5, 1.2, 0), Color(.5, .55, .68), Vector3(0, 0, side * 16)))
		p.append(_ball(Vector3(.7, .7, .7), Vector3(side * 2.9, .0, 0), Color(1, .45, .9)))
	_face(p, Vector3(0, 4.6, -1.62), 4.2)
	for i in 9: # what hangs out of the bottom
		p.append(_ball(Vector3(.16, 1.5 + (i % 3) * .5, .16), Vector3(-1.5 + i * .37, -.1, sin(i * 2.4) * .8), Color.from_hsv(.55 + i * .04, .6, .8), Vector3(sin(i * 1.7) * 14, 0, cos(i * 2.9) * 14), 6))
	return p


## What cloaked slop looks like: a smear in the air with a bright rim.
static func ghost_mat() -> StandardMaterial3D:
	if _ghost == null:
		_ghost = StandardMaterial3D.new()
		_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost.albedo_color = Color(.8, .9, 1, .07)
		_ghost.roughness = .05
		_ghost.rim_enabled = true
		_ghost.rim = 1.0
		_ghost.metallic_specular = 1.0
	return _ghost


static func _baked(key: String, parts: Array) -> ArrayMesh:
	if not _cache.has(key):
		_cache[key] = bake(parts, human_mat(), true)
	return _cache[key]


static func _cyl(r: float, h: float, pos: Vector3, color: Color, rot := Vector3.ZERO) -> Array:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 10
	m.rings = 0
	return [m, Transform3D(Basis.from_euler(rot * PI / 180.0), pos), color]


## Builds from the compact part lists in Items and Builds.
static func from_parts(key: String, list: Array) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var parts: Array = []
	for p: Array in list:
		var rot: Vector3 = p[4] if p.size() > 4 else Vector3.ZERO
		match p[0]:
			0: parts.append(_box(p[1], p[2], p[3], rot))
			1: parts.append(_cyl(p[1].x, p[1].y, p[2], p[3], rot))
			2: parts.append(_ball(p[1], p[2], p[3], rot, 8))
	return _baked(key, parts)


static func machine(kind: int) -> ArrayMesh:
	var info := Builds.of(kind)
	if not info.parts.is_empty():
		return from_parts("m%d" % kind, info.parts)
	var steel := Color("6d7076")
	var black := Color("26262a")
	match kind:
		World.GEN: return _baked("gen", [
			_box(Vector3(.85, .08, .65), Vector3(0, .1, 0), black), _box(Vector3(.6, .4, .5), Vector3(-.05, .35, 0), Color("a33b2a")),
			_box(Vector3(.7, .16, .5), Vector3(0, .64, 0), Color("b8482f")), _cyl(.05, .1, Vector3(.1, .77, 0), black),
			_cyl(.16, .3, Vector3(.33, .35, 0), steel, Vector3(0, 0, 90)), _cyl(.05, .45, Vector3(-.38, .75, .15), steel),
			_box(Vector3(.05, .05, .7), Vector3(.42, .8, 0), black), _box(Vector3(.05, .7, .05), Vector3(.42, .45, .3), black),
			_box(Vector3(.05, .7, .05), Vector3(.42, .45, -.3), black), _box(Vector3(.2, .12, .02), Vector3(-.1, .4, .26), Color("e8dfc0"), Vector3(0, 0, 4))])
		World.BATTERY: return _baked("battery", [
			_box(Vector3(.7, .45, .45), Vector3(0, .25, 0), black), _box(Vector3(.72, .08, .47), Vector3(0, .5, 0), Color("c9a227")),
			_cyl(.06, .12, Vector3(-.22, .58, 0), Color("b03a2e")), _cyl(.06, .12, Vector3(.22, .58, 0), steel),
			_box(Vector3(.4, .2, .01), Vector3(0, .25, .23), Color("e8dfc0"), Vector3(0, 0, -3))])
		World.LIGHT: return _baked("light", [
			_cyl(.03, 1.4, Vector3(0, .7, 0), black), _box(Vector3(.7, .04, .06), Vector3(0, .03, 0), black, Vector3(0, 30, 0)),
			_box(Vector3(.7, .04, .06), Vector3(0, .03, 0), black, Vector3(0, -30, 0)), _box(Vector3(.4, .28, .14), Vector3(0, 1.45, 0), Color("c9a227")),
			_box(Vector3(.32, .2, .02), Vector3(0, 1.45, -.08), Color("fff3cf")), _box(Vector3(.32, .2, .02), Vector3(0, 1.45, .08), Color("fff3cf"))])
	return _baked("sentry", [
		_box(Vector3(.1, .75, .1), Vector3(.2, .35, .2), steel, Vector3(18, 0, -18)), _box(Vector3(.1, .75, .1), Vector3(-.2, .35, .2), steel, Vector3(18, 0, 18)),
		_box(Vector3(.1, .75, .1), Vector3(0, .35, -.25), steel, Vector3(-20, 0, 0)), _cyl(.14, .12, Vector3(0, .72, 0), black)])


static func sentry_head() -> ArrayMesh:
	return _baked("head", [
		_box(Vector3(.34, .28, .5), Vector3(0, .08, .05), Color("6f7a45")), _cyl(.045, .5, Vector3(-.09, .08, -.4), Color("26262a"), Vector3(90, 0, 0)),
		_cyl(.045, .5, Vector3(.09, .08, -.4), Color("26262a"), Vector3(90, 0, 0)), _box(Vector3(.2, .18, .26), Vector3(.27, .02, .1), Color("a8823a")),
		_box(Vector3(.1, .06, .02), Vector3(0, .26, -.18), Color("ff4030"))])


static func prop(kind: int) -> ArrayMesh:
	var black := Color("26262a")
	match kind:
		Items.ROCK: return _baked("rock", [
			_ball(Vector3(.7, .5, .6), Vector3(0, .18, 0), Color("77736a"), Vector3(10, 20, 5), 6), _ball(Vector3(.45, .4, .4), Vector3(.35, .12, .2), Color("67635b"), Vector3(0, 50, 20), 6),
			_ball(Vector3(.35, .25, .4), Vector3(-.3, .1, .25), Color("85817a"), Vector3(20, 0, 0), 6)])
		Items.SCRAP: return _baked("scrap", [
			_box(Vector3(.5, .45, .45), Vector3(0, .22, 0), Color("cfc7ab"), Vector3(0, 20, 0)), _box(Vector3(.38, .32, .02), Vector3(-.08, .24, -.22), Color("2f4a44"), Vector3(0, 20, 0)),
			_box(Vector3(.6, .1, .25), Vector3(.35, .06, -.25), Color("bdb594"), Vector3(0, -35, 0)), _box(Vector3(.2, .45, .42), Vector3(.42, .2, .15), Color("a8a088"), Vector3(0, 10, 12)),
			_box(Vector3(.3, .02, .3), Vector3(-.4, .03, .2), Color("2f6b3c"), Vector3(0, 40, 0))])
		Items.FUEL: return _baked("fuel", [
			_box(Vector3(.38, .5, .2), Vector3(0, .26, 0), Color("a3302a")), _box(Vector3(.24, .05, .06), Vector3(0, .57, 0), black), _cyl(.04, .12, Vector3(.15, .55, 0), black, Vector3(0, 0, -30))])
		Items.AMMO: return _baked("ammo", [
			_box(Vector3(.45, .26, .24), Vector3(0, .14, 0), Color("5c6636")), _box(Vector3(.47, .06, .26), Vector3(0, .28, 0), Color("4a522c")), _box(Vector3(.25, .1, .01), Vector3(0, .14, -.125), Color("e8d27a"))])
		Items.MEDKIT: return _baked("med", [
			_box(Vector3(.45, .3, .2), Vector3(0, .16, 0), Color("e8e4d8")), _box(Vector3(.2, .06, .01), Vector3(0, .16, -.105), Color("3f9a55")), _box(Vector3(.06, .2, .01), Vector3(0, .16, -.105), Color("3f9a55"))])
		Items.RAM: return _baked("ram", [
			_box(Vector3(.62, .2, .03), Vector3(0, .16, 0), Color("2f6b3c"), Vector3(-12, 0, 0)), _box(Vector3(.58, .03, .035), Vector3(0, .07, .02), Color("d9b52e"), Vector3(-12, 0, 0)),
			_box(Vector3(.1, .11, .06), Vector3(-.22, .18, 0), black, Vector3(-12, 0, 0)), _box(Vector3(.1, .11, .06), Vector3(-.075, .18, 0), black, Vector3(-12, 0, 0)),
			_box(Vector3(.1, .11, .06), Vector3(.075, .18, 0), black, Vector3(-12, 0, 0)), _box(Vector3(.1, .11, .06), Vector3(.22, .18, 0), black, Vector3(-12, 0, 0))])
		Items.TUBE: return _baked("tube", [
			_cyl(.13, .12, Vector3(0, .06, 0), Color("6a4a30")), _cyl(.12, .28, Vector3(0, .26, 0), Color("ffd9a0")), _ball(Vector3(.24, .2, .24), Vector3(0, .4, 0), Color("ffe6bd"), Vector3.ZERO, 8),
			_cyl(.03, .08, Vector3(0, .52, 0), Color("8b9098")), _box(Vector3(.26, .05, .04), Vector3(0, .26, 0), Color("ff8a3a"))])
		Items.DRIVE: return _baked("drive", [
			_box(Vector3(.42, .12, .56), Vector3(0, .08, 0), Color("8b9098"), Vector3(0, 12, 0)), _box(Vector3(.36, .02, .34), Vector3(0, .15, -.06), Color("e8e4d8"), Vector3(0, 12, 0)),
			_box(Vector3(.3, .025, .06), Vector3(0, .152, -.14), Color("2f58a9"), Vector3(0, 12, 0)), _cyl(.06, .03, Vector3(.03, .15, .18), black)])
		Items.GPU: return _baked("gpu", [
			_box(Vector3(.78, .3, .12), Vector3(0, .2, 0), black, Vector3(-10, 0, 0)), _cyl(.11, .03, Vector3(-.19, .21, -.08), Color("8b9098"), Vector3(80, 0, 0)), _cyl(.11, .03, Vector3(.17, .21, -.08), Color("8b9098"), Vector3(80, 0, 0)),
			_box(Vector3(.78, .03, .13), Vector3(0, .36, .03), Color("4ad67a"), Vector3(-10, 0, 0)), _box(Vector3(.03, .38, .16), Vector3(.4, .18, 0), Color("c9ccd2"), Vector3(-10, 0, 0)), _box(Vector3(.4, .05, .03), Vector3(-.1, .035, .03), Color("d9b52e"))])
		Items.ART: return _baked("art", [
			_box(Vector3(.66, .84, .05), Vector3(0, .44, 0), Color("b8923f"), Vector3(-10, 0, 0)), _box(Vector3(.54, .72, .06), Vector3(0, .44, 0), Color("e8dfc8"), Vector3(-10, 0, 0)),
			_box(Vector3(.5, .26, .065), Vector3(0, .24, .035), Color("4a6a5a"), Vector3(-10, 0, 0)), _ball(Vector3(.2, .2, .07), Vector3(.1, .56, -.03), Color("d9602e"), Vector3.ZERO, 8),
			_box(Vector3(.16, .34, .07), Vector3(-.12, .42, 0), Color("2f58a9"), Vector3(-10, 0, 14)), _box(Vector3(.05, .5, .05), Vector3(0, .3, .2), Color("7a5a38"), Vector3(24, 0, 0))])
		Items.EXPERT: return _baked("expert", _human_parts(Color("8a6a4a")) + [_box(Vector3(.3, .03, .2), Vector3(0, 1.02, -.28), Color("e8e4d8"), Vector3(-30, 0, 0)), _ball(Vector3(.34, .2, .34), Vector3(0, 1.72, .02), Color("d8d4cc"), Vector3.ZERO, 8)])
	if kind == Items.LOOT:
		return _baked("loot", [_box(Vector3(.4, .3, .4), Vector3(0, .16, 0), Color("cbb58a"), Vector3(0, 15, 0)), _box(Vector3(.42, .04, .1), Vector3(0, .31, 0), Color("e8e4d8"), Vector3(0, 15, 0))])
	return _baked("crate", _crate_body() + _crate_lid(Vector3(0, .46, .28)))


## What a loot code looks like, on the ground and in the HUD.
@warning_ignore("integer_division")
static func loot(code: int) -> ArrayMesh:
	var i := code % 1000
	var c := Color.from_hsv(fmod(i * .381, 1.0), .45, .75)
	var black := Color("26262a")
	match code / 1000:
		Items.WEAPON: return tool(i)
		Items.PLAN: return tool(100 + i)
		Items.WEAR:
			match Items.GEAR[i].slot:
				"head": return _baked("g%d" % i, [
					_ball(Vector3(.6, .55, .65), Vector3(0, .2, 0), c, Vector3.ZERO, 10), _box(Vector3(.66, .07, .8), Vector3(0, .1, -.06), c.darkened(.3)), _box(Vector3(.12, .1, .04), Vector3(0, .3, -.33), Color("e8e4d8"))])
				"body": return _baked("g%d" % i, [
					_box(Vector3(.56, .66, .3), Vector3(0, .33, 0), c), _box(Vector3(.2, .3, .28), Vector3(-.36, .52, 0), c.darkened(.15), Vector3(0, 0, 24)), _box(Vector3(.2, .3, .28), Vector3(.36, .52, 0), c.darkened(.15), Vector3(0, 0, -24)),
					_box(Vector3(.04, .6, .02), Vector3(0, .33, -.16), black), _box(Vector3(.58, .07, .32), Vector3(0, .1, 0), black)])
				"feet": return _baked("g%d" % i, [
					_box(Vector3(.2, .34, .24), Vector3(-.16, .25, .08), c), _box(Vector3(.2, .18, .46), Vector3(-.16, .14, -.06), c), _box(Vector3(.22, .07, .5), Vector3(-.16, .04, -.06), Color("e8e4d8")),
					_box(Vector3(.2, .34, .24), Vector3(.16, .25, .02), c), _box(Vector3(.2, .18, .46), Vector3(.16, .14, -.12), c), _box(Vector3(.22, .07, .5), Vector3(.16, .04, -.12), Color("e8e4d8"))])
			return _baked("g%d" % i, [
				_box(Vector3(.36, .6, .16), Vector3(0, .3, 0), c, Vector3(-8, 0, 0)), _box(Vector3(.28, .22, .02), Vector3(0, .42, -.1), Color("bfe8d8"), Vector3(-8, 0, 0)), _cyl(.02, .35, Vector3(.13, .72, 0), black),
				_box(Vector3(.07, .07, .03), Vector3(-.08, .18, -.07), Color("a3302a")), _box(Vector3(.07, .07, .03), Vector3(.06, .18, -.07), Color("d9b52e"))])
	match i % 3:
		0: return _baked("k%d" % i, [_cyl(.17, .45, Vector3(0, .24, 0), c), _cyl(.175, .14, Vector3(0, .26, 0), c.lightened(.5)), _cyl(.15, .03, Vector3(0, .48, 0), Color("b9b9bf"))])
		1: return _baked("k%d" % i, [_box(Vector3(.42, .58, .05), Vector3(0, .3, 0), Color("e8e4d8"), Vector3(0, 0, 6)), _box(Vector3(.34, .3, .06), Vector3(0, .37, 0), c, Vector3(0, 0, 6)), _box(Vector3(.3, .05, .06), Vector3(.02, .12, 0), black, Vector3(0, 0, 6))])
	return _baked("k%d" % i, [_ball(Vector3(.45, .45, .45), Vector3(0, .24, 0), c, Vector3(20, 10, 0), 10), _box(Vector3(.47, .08, .47), Vector3(0, .24, 0), c.darkened(.4), Vector3(20, 10, 0))])


static func crate_body() -> ArrayMesh:
	return _baked("crate_body", _crate_body() + [_box(Vector3(.7, .02, .45), Vector3(0, .41, 0), Color("1a1410"))])


## Its origin is the hinge.
static func crate_lid() -> ArrayMesh:
	return _baked("crate_lid", _crate_lid(Vector3.ZERO))


static func _crate_lid(hinge: Vector3) -> Array:
	return [_box(Vector3(.86, .14, .6), hinge + Vector3(0, .05, -.28), Color("7a5c38")), _box(Vector3(.16, .16, .04), hinge + Vector3(0, 0, -.6), Color("c9a227"))]


static func _crate_body() -> Array:
	return [
		_box(Vector3(.8, .42, .55), Vector3(0, .21, 0), Color("8a6a42")), _box(Vector3(.84, .08, .59), Vector3(0, .12, 0), Color("6b4f30")), _box(Vector3(.84, .08, .59), Vector3(0, .38, 0), Color("6b4f30")),
		_box(Vector3(.26, .2, .01), Vector3(0, .24, -.28), Color("e8c93a"), Vector3(0, 0, 8))]


## A little glowing arrow over supplies.
static func marker(color: Color, rare: bool) -> CylinderMesh:
	var key := "marker%s%s" % [color.to_html(), rare]
	if not _cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = .2 if rare else .11
		m.bottom_radius = 0
		m.height = .4 if rare else .22
		m.radial_segments = 4
		m.rings = 0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		m.material = mat
		_cache[key] = m
	return _cache[key]


## A soft column of light over loot. Rarer is taller.
static func beam(color: Color, height: float) -> CylinderMesh:
	var key := "beam%s%s" % [color.to_html(), height]
	if not _cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = .01
		m.bottom_radius = .09
		m.height = height
		m.radial_segments = 8
		m.rings = 0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(color, .45)
		m.material = mat
		_cache[key] = m
	return _cache[key]


static func vines() -> ArrayMesh:
	var parts: Array = []
	for i in 14:
		var a := i * 2.4
		var r := .7 + (i % 5) * .5
		var green := Color("4f8a3a").darkened(.1 * (i % 3))
		parts.append(_box(Vector3(.07, .07, r), Vector3(cos(a) * r * .5, .06, sin(a) * r * .5), green, Vector3(0, 90 - rad_to_deg(a), 0)))
		for k in 3: # curling up
			parts.append(_box(Vector3(.06, .4, .06), Vector3(cos(a + k * .12) * r, .2 + k * .34, sin(a + k * .12) * r), green, Vector3(k * 14, i * 30, k * 18 - 10)))
		parts.append(_box(Vector3(.22, .03, .14), Vector3(cos(a) * r, .7, sin(a) * r), Color("7ab84a"), Vector3(25, i * 50, 10)))
	return _baked("vines", parts)


static func disc() -> ArrayMesh:
	return _baked("disc", [_cyl(.2, .02, Vector3.ZERO, Color("dfe8f2")), _cyl(.12, .025, Vector3.ZERO, Color("3a62b8")), _cyl(.04, .03, Vector3.ZERO, Color("f5f5f5"))])


static func cables(points: PackedVector3Array) -> ArrayMesh:
	var parts: Array = []
	for i in range(0, points.size(), 2):
		var d := points[i + 1] - points[i]
		var m := BoxMesh.new()
		m.size = Vector3(.035, .035, d.length() + .02)
		var up := Vector3.UP if absf(d.normalized().y) < .95 else Vector3.RIGHT
		parts.append([m, Transform3D(Basis.looking_at(d, up), (points[i] + points[i + 1]) * .5), Color("1b1b1e")])
	return bake(parts, human_mat(), true)


static func human(shirt: Color) -> ArrayMesh:
	return bake(_human_parts(shirt), human_mat(), true)


static func _human_parts(shirt: Color) -> Array:
	var skin := Color("d9a27c")
	var jeans := Color("35507a")
	return [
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
	]


static var _ghost: StandardMaterial3D


## Held items. Below 100: weapon index. From 100: build index.
static func tool(kind: int) -> ArrayMesh:
	if kind >= 100:
		var block: int = Builds.LIST[kind - 100].block
		if Builds.LIST[kind - 100].tool == "weld":
			return torch()
		if not Builds.LIST[kind - 100].piece.is_empty() and World.shape_of[block] != Fort.NONE:
			return Fort.portrait(kind - 100)
		match block:
			World.BRICK: return _baked("brick", [_box(Vector3(.2, .12, .4), Vector3(0, -.05, -.25), Color("8f4a38"), Vector3(0, 20, 0))])
			World.PLATE: return _baked("plate", [_box(Vector3(.6, .45, .06), Vector3(0, 0, -.35), Color("5f6f7a"), Vector3(0, 15, 5))])
			World.FIREWALL: return _baked("fwall", [_box(Vector3(.3, .18, .45), Vector3(0, -.05, -.3), Color("5a2a22"), Vector3(0, 20, 0))])
			World.FILL: return _baked("fill", [_ball(Vector3(.4, .28, .4), Vector3(0, -.02, -.3), Color("80593a"), Vector3.ZERO, 6)])
		return Fort.portrait(kind - 100) if World.shape_of[block] != Fort.NONE else machine(block)
	if kind in [Items.PICKAXE, Items.PISTOL, Items.BOOMSTICK, Items.FOLDING_CHAIR]:
		var key := "display%d" % kind
		if not _cache.has(key):
			_cache[key] = preload("res://scripts/arsenal_view.gd").display_mesh(kind)
		return _cache[key]
	if kind > Items.DISCS:
		return from_parts("w%d" % kind, Items.WEAPONS[kind].parts)
	var parts: Array = []
	var black := Color("26262a")
	match kind:
		Items.PORT_ONE:
			var plum := Color("5a4a9a")
			parts = [
				_box(Vector3(.42, .14, .22), Vector3(0, .1, -.4), plum), _box(Vector3(.14, .13, .32), Vector3(-.2, .07, -.3), plum, Vector3(-12, 14, 0)),
				_box(Vector3(.14, .13, .32), Vector3(.2, .07, -.3), plum, Vector3(-12, -14, 0)), _cyl(.05, .1, Vector3(-.17, .2, -.42), Color("b9b9bf")),
				_cyl(.04, .08, Vector3(.07, .2, -.32), Color("d9b52e")), _cyl(.05, .05, Vector3(.18, .19, -.42), Color("3f9a6a")),
				_cyl(.03, .05, Vector3(.1, .19, -.38), Color("b03a3a")), _box(Vector3(.09, .03, .03), Vector3(-.08, .18, -.31), Color("9a9aa2")),
				_box(Vector3(.03, .03, .03), Vector3(0, .18, -.42), Color("9a9aa2"))]
			for i in 7: # the cord it swings from
				parts.append(_box(Vector3(.03, .03, .1), Vector3(sin(i * .9) * .05, .06 - i * .05, -.24 + i * .07), black, Vector3(30, 0, 0)))
		Items.DISCS:
			parts = [
				_box(Vector3(.46, .1, .5), Vector3(0, .02, -.3), Color("b9b19a")), _box(Vector3(.42, .03, .1), Vector3(0, .02, -.56), black),
				_cyl(.19, .02, Vector3(0, .09, -.34), Color("dfe8f2")), _box(Vector3(.09, .22, .12), Vector3(0, -.13, -.1), black, Vector3(-12, 0, 0)),
				_box(Vector3(.1, .04, .02), Vector3(.14, .03, -.56), Color("3fae5a"))]
	return _baked("tool%d" % kind, parts)


## A cardboard box of real books. Everything left that was never digitised.
static func planks() -> ArrayMesh:
	var p: Array = []
	for i in 4:
		p.append(_box(Vector3(.16, .04, 1.0), Vector3((i % 2) * .05, -.1 + i * .045, -.25), Color("b08a58").darkened(.1 * (i % 3)), Vector3(0, i * 3 - 4, 0)))
	return _baked("planks", p)


## An open-ended spanner as long as your forearm.
static func wrench() -> ArrayMesh:
	var steel := Color("8d949b")
	return _baked("wrench", [
		_box(Vector3(.07, .045, .62), Vector3(0, 0, -.2), steel), _box(Vector3(.04, .05, .44), Vector3(0, 0, -.18), steel.darkened(.25)),
		_box(Vector3(.2, .055, .12), Vector3(0, 0, -.55), steel), _box(Vector3(.065, .055, .17), Vector3(-.075, 0, -.67), steel, Vector3(0, -10, 0)), _box(Vector3(.065, .055, .17), Vector3(.075, 0, -.67), steel, Vector3(0, 10, 0)),
		_box(Vector3(.085, .06, .24), Vector3(0, 0, .04), Color("a3302a")), _cyl(.06, .05, Vector3(0, 0, .17), steel)])


static func torch() -> ArrayMesh:
	var brass := Color("b8923f")
	return _baked("torch", [
		_cyl(.085, .34, Vector3(0, -.2, .05), Color("3a62b8")), _cyl(.05, .07, Vector3(0, 0, .05), brass), _box(Vector3(.05, .05, .34), Vector3(0, .05, -.12), brass),
		_cyl(.025, .26, Vector3(0, .0, -.38), brass, Vector3(65, 0, 0)), _cyl(.035, .05, Vector3(0, -.06, -.5), Color("26262a"), Vector3(65, 0, 0)), _ball(Vector3(.05, .05, .12), Vector3(0, -.09, -.56), Color("8fe0ff"), Vector3(-25, 0, 0))])


static func book_box() -> ArrayMesh:
	var card := Color("b98a55")
	var parts := [
		_box(Vector3(.76, .5, .62), Vector3(0, .25, 0), card), _box(Vector3(.78, .02, .14), Vector3(0, .5, 0), Color("d9c9a0")), _box(Vector3(.14, .3, .01), Vector3(0, .36, -.315), Color("d9c9a0")),
		_box(Vector3(.4, .12, .01), Vector3(-.12, .16, -.315), Color("2a2622"), Vector3(0, 0, 4)),
		_box(Vector3(.76, .02, .3), Vector3(0, .52, .42), card.lightened(.12), Vector3(-30, 0, 0)), _box(Vector3(.76, .02, .3), Vector3(0, .52, -.42), card.darkened(.1), Vector3(30, 0, 0))]
	var spines: Array[Color] = [Color("a3302a"), Color("2f58a9"), Color("3f7a4a"), Color("d9b52e"), Color("5a3f7a"), Color("e8e4d8")]
	for i in 6:
		parts.append(_box(Vector3(.085, .2 + (i * 7 % 3) * .05, .4), Vector3(-.27 + i * .108, .56, .02), spines[i], Vector3(0, 0, (i * 5 % 7) - 3)))
	return _baked("books", parts)


## What the book tower stands on: a pallet, an iron stove on the left and an old computer on the right.
## alone: just the stove, for its HUD picture.
static func stove(alone := false) -> ArrayMesh:
	var iron := Color("34343a")
	var beige := Color("cfc7ab")
	var wood := Color("7a5a38")
	var parts := []
	for i in 5:
		if alone:
			break
		parts.append(_box(Vector3(.26, .05, 1.5), Vector3(-.72 + i * .36, .02, 0), wood.lightened(i % 2 * .08), Vector3(0, i * 3 % 4 - 1.5, 0)))
	parts.append_array([
		_box(Vector3(.6, .62, .56), Vector3(-1.3, .47, -.25), iron), _box(Vector3(.68, .06, .64), Vector3(-1.3, .8, -.25), iron.lightened(.1)),
		_box(Vector3(.36, .3, .02), Vector3(-1.3, .45, -.54), Color("ff8a3a") if alone else Color("1a1614")), _box(Vector3(.4, .04, .03), Vector3(-1.3, .45, -.55), iron), _box(Vector3(.04, .34, .03), Vector3(-1.3, .45, -.55), iron),
		_cyl(.08, .5 if alone else 1.3, Vector3(-1.3, 1.05 if alone else 1.45, -.25), iron.lightened(.06))])
	if not alone:
		parts.append(_cyl(.14, .06, Vector3(-1.3, 2.1, -.25), iron))
	for x in [-1.53, -1.07]:
		for z in [-.46, -.04]:
			parts.append(_box(Vector3(.07, .18, .07), Vector3(x, .08, z), iron))
	if alone:
		return _baked("stove1", parts)
	parts.append_array([
		_box(Vector3(.62, .2, .6), Vector3(1.27, .12, -.05), beige), _box(Vector3(.3, .03, .02), Vector3(1.12, .15, -.36), Color("2a2622")), _box(Vector3(.05, .05, .02), Vector3(1.48, .15, -.36), Color("4ad67a")),
		_box(Vector3(.56, .48, .46), Vector3(1.27, .68, -.1), beige.lightened(.05)), _box(Vector3(.42, .32, .02), Vector3(1.27, .69, -.332), Color("16261c")),
		_box(Vector3(.34, .3, .2), Vector3(1.27, .66, .2), beige.darkened(.12)), _box(Vector3(.5, .03, .18), Vector3(1.27, .03, -.55), beige.darkened(.05), Vector3(-6, 4, 0)),
		_box(Vector3(.16, .1, .01), Vector3(1.43, .5, -.335), Color("e8d27a"), Vector3(0, 0, 7)), _cyl(.025, 2.0, Vector3(0, .05, .55), Color("26262a"), Vector3(0, 0, 90))])
	return _baked("stove", parts)


## One more cabinet on a tree's stack. Filing cabinet, tool drawer, card catalogue: whatever was lying around.
static func cabinet(tree: int, level: int) -> ArrayMesh:
	var trim: Color = Stacks.TREES[tree].color
	var body: Color = [Color("6f6a5e"), Color("8a6a42"), Color("5c6636"), Color("cfc7ab"), Color("3a3d44")][(tree + level) % 5]
	var parts := [
		_box(Vector3(.5, .29, .4), Vector3(0, .16, 0), body), _box(Vector3(.44, .2, .02), Vector3(0, .16, -.205), body.lightened(.12)),
		_box(Vector3(.16, .03, .03), Vector3(0, .2, -.225), Color("c9ccd2")), _box(Vector3(.5, .03, .41), Vector3(0, .295, 0), trim)]
	for i in level + 1:
		parts.append(_box(Vector3(.03, .03, .02), Vector3(-.17 + i * .06, .1, -.222), trim))
	return _baked("cab%d_%d" % [tree, level], parts)


## Builds every model up front. Baking an enemy takes long enough to drop frames mid-fight.
static func warm_up() -> void:
	for k in Foes.LIST.size():
		enemy(k)
	for i in Items.WEAPONS.size():
		tool(i)
	vines()
	for i in Builds.LIST.size():
		tool(100 + i)
	for b: Dictionary in Builds.LIST:
		if b.block >= World.ROPE and b.block < World.FILL:
			machine(b.block)
