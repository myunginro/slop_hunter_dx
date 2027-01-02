class_name Looks
## Materials, foliage and lighting. Aiming for early Source engine: worn, muted, overcast.
## Textures are painted in code at startup.

static var _grass: ArrayMesh
static var _trees := {}
static var _bark: StandardMaterial3D
static var _leaves: StandardMaterial3D
static var _needles: StandardMaterial3D
static var _sun: DirectionalLight3D
static var _sky: ProceduralSkyMaterial
static var _env: Environment


static func _noise(freq: float, noise_seed := 1) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = noise_seed
	n.frequency = freq
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.generate_mipmaps = true
	t.width = 256
	t.height = 256
	return t


static func terrain() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain.gdshader")
	m.set_shader_parameter("fine", _noise(.05, 3))
	m.set_shader_parameter("broad", _noise(.012, 8))
	return m


static var _world_mats: Array[Material] = []


## What the chunk meshes are made of, in the Mesher's order.
static func world_mats() -> Array[Material]:
	if _world_mats.is_empty():
		_world_mats = [terrain(), concrete(), concrete(), _old("poured"), _old("bricks"), _old("boards"), _old("sheet"), _old("ashlar"), _old("plaster"), _old("tiles"), _old("metal"), _old("mesh"), _old("glass")]
	return _world_mats.duplicate()


## Pale textures, tinted by vertex colour.
static func _old(kind: String) -> StandardMaterial3D:
	var m: StandardMaterial3D
	match kind:
		"glass":
			m = StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = .1
			m.metallic_specular = .8
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"mesh": # chain link
			var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for y in 64:
				for x in 64:
					var wire := (x + y) % 16 < 3 or posmod(x - y, 16) < 3
					img.set_pixel(x, y, Color(.9, .9, .9, 1 if wire else 0))
			img.generate_mipmaps()
			m = StandardMaterial3D.new()
			m.albedo_texture = ImageTexture.create_from_image(img)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = .3
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
		_:
			m = _painted(_coat.bind(kind), 3.0)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


static func _coat(x: int, y: int, g: float, kind: String) -> Array:
	var tone := .84 + g * .24
	var wear := smoothstep(.72, 1.0, g) * .7 # soft edged, and only in places
	var high := .6
	var line := false
	var c := Color.WHITE
	match kind:
		"poured":
			line = y % 64 < 1 or Vector2(x % 64 - 32, y % 64 - 20).length() < 1.6
			c = c.lerp(Color("a3927c"), smoothstep(.3, .0, g) * .45) # damp
		"bricks":
			@warning_ignore("integer_division")
			var row := y / 8
			line = y % 8 < 1 or (x + (row % 2) * 8) % 16 < 1
			@warning_ignore("integer_division")
			tone *= .85 + .3 * float((((x + (row % 2) * 8) % 128) / 16 * 37 + row * 61) % 11) / 11.0
		"boards":
			line = y % 16 < 2
			high = .9 - (y % 16) * .03
			tone += sin(y * 1.7 + g * 12.0) * .03
			c = c.lerp(Color("9a8870"), wear * .8) # paint worn off
		"sheet":
			high = .5 + .5 * sin(x * TAU / 16.0)
			tone *= .8 + high * .25
			c = c.lerp(Color("b06a3e"), wear)
		"ashlar":
			@warning_ignore("integer_division")
			var row := y / 32
			line = y % 32 < 2 or (x + (row % 2) * 32) % 64 < 2
			@warning_ignore("integer_division")
			tone *= .88 + .2 * float((((x + (row % 2) * 32) % 128) / 64 * 5 + row * 3) % 7) / 7.0
		"plaster":
			c = c.lerp(Color("a8927a"), wear)
		"tiles":
			line = x % 32 < 1 or y % 32 < 1
			@warning_ignore("integer_division")
			if (x / 32 + y / 32) % 2:
				tone *= .86
		"metal":
			line = x % 16 < 2 or y % 32 < 2
			c = c.lerp(Color("a8683e"), wear)
	c = c * tone
	return [c.darkened(.45) if line else c, .15 if line else clampf(high, 0, 1)]


## Still water: a dull mirror with a slow ripple.
static func water() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("ripple", _noise(.03, 12))
	return m


## Sandbox floors and platforms.
static func grid(base: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/grid.gdshader")
	m.set_shader_parameter("base", base)
	return m


## The far ground and the sun, dressed for the sandbox or back to normal. set_night() restores the sun.
static func studio(parent: Node, on: bool) -> void:
	for far: MeshInstance3D in parent.get_tree().get_nodes_in_group("far"):
		far.material_override = grid(Color("2b2e31")) if on else null
	if on:
		_sun.light_color = Color.WHITE
		_sun.light_energy = 1.1


## paint(x, y, noise) returns [color, height 0..1]. One texture spans two metres.
static func _painted(paint: Callable, bump: float) -> StandardMaterial3D:
	const N := 128
	var n := FastNoiseLite.new()
	n.frequency = .06
	n.fractal_octaves = 4
	var grain := n.get_seamless_image(N, N)
	var img := Image.create(N, N, true, Image.FORMAT_RGB8)
	var hgt := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var r: Array = paint.call(x, y, grain.get_pixel(x, y).r)
			img.set_pixel(x, y, r[0])
			hgt.set_pixel(x, y, Color(r[1], r[1], r[1]))
	img.generate_mipmaps()
	hgt.bump_map_to_normal_map(bump)
	hgt.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(hgt)
	m.roughness = .92
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * .5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func plywood() -> StandardMaterial3D:
	return _painted(func(x: int, y: int, g: float) -> Array:
		var seam := x % 64 < 2 or y % 64 < 2
		var nail := Vector2(x % 32 - 8, y % 64 - 8).length() < 1.6
		var streak := sin(y * .9 + g * 14.0) * .06
		var c := Color("937650") * (.72 + g * .5 + streak)
		if seam or nail:
			c = c.darkened(.55)
		return [c, .2 if seam or nail else .7 + streak], 3.0)


static func brick() -> StandardMaterial3D:
	return _painted(func(x: int, y: int, g: float) -> Array:
		@warning_ignore("integer_division")
		var row := y / 8
		var bx := (x + (row % 2) * 8) % 128
		var mortar := y % 8 < 1 or bx % 16 < 1
		@warning_ignore("integer_division")
		var tone := float((bx / 16 * 37 + row * 61) % 11) / 11.0
		var c := Color("7a4436").lerp(Color("5f3a33"), tone) * (.65 + g * .7)
		if mortar:
			c = Color("7d776c") * (.7 + g * .4)
		return [c, .25 if mortar else .6 + g * .4], 4.0)


static func concrete() -> StandardMaterial3D:
	return _painted(func(x: int, y: int, g: float) -> Array:
		var seam := y % 64 < 2
		var hole := Vector2(x % 64 - 32, y % 64 - 32).length() < 2.5
		var c := Color("8b877d") * (.6 + g * .65)
		if g < .36:
			c = c.lerp(Color("5d4a38"), .5) # damp stains
		if seam or hole:
			c = c.darkened(.45)
		return [c, .2 if seam or hole else .5 + g * .5], 3.0)


static func plating() -> StandardMaterial3D:
	return _painted(func(x: int, y: int, g: float) -> Array:
		@warning_ignore("integer_division")
		var tone: Color = [Color("5f6f7a"), Color("7a4a3a"), Color("8a8262"), Color("4f5a4a")][(x / 64 + (y / 64) * 2) % 4]
		var seam := x % 64 < 2 or y % 64 < 2
		var bolt := Vector2(x % 64 - 7, y % 64 - 7).length() < 2.5 or Vector2(x % 64 - 57, y % 64 - 57).length() < 2.5
		var c := tone * (.6 + g * .7)
		if g > .6:
			c = c.lerp(Color("6b3f22"), .6) # rust
		return [c.darkened(.5) if seam else (c.lightened(.25) if bolt else c), .1 if seam else (1.0 if bolt else .6)], 3.0)


static func firewall() -> StandardMaterial3D:
	return _painted(func(x: int, y: int, g: float) -> Array:
		@warning_ignore("integer_division")
		var row := y / 16
		var mortar := y % 16 < 2 or (x + (row % 2) * 16) % 32 < 2
		var c := Color("3a2a2a") * (.7 + g * .6)
		return [Color("ff7a2a") * (.6 + g * .6) if mortar else c, .2 if mortar else .7], 4.0)


static func _card(verts: PackedVector3Array, uvs: PackedVector2Array, norms: PackedVector3Array, xf: Transform3D, w: float, h: float, up_normal: Variant) -> void:
	var c := [Vector3(-w, h, 0), Vector3(w, h, 0), Vector3(w, 0, 0), Vector3(-w, 0, 0)]
	var u := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for j: int in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = xf * c[j]
		verts.append(p)
		uvs.append(u[j])
		norms.append(up_normal if up_normal != null else (p - Vector3(0, 3.6, 0)).normalized())


static func _surface(mesh: ArrayMesh, verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, mat: Material) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


static func grass() -> ArrayMesh:
	if _grass:
		return _grass
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(.4, .4, .24, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		var x := rng.randf_range(12, 52)
		var lean := rng.randf_range(-.35, .35)
		var tall := rng.randi_range(26, 62)
		var c := Color("6f6d3c").lerp(Color("98874f"), rng.randf())
		for y in tall:
			var px := x + lean * y
			for w in (2 if y < tall * .6 else 1):
				if px + w >= 0 and px + w < 64:
					var shade := c * (.55 + .5 * y / tall)
					img.set_pixel(int(px) + w, 63 - y, Color(shade.r, shade.g, shade.b, 1))
	img.generate_mipmaps()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	mat.set_shader_parameter("tex", ImageTexture.create_from_image(img))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	for i in 2:
		_card(v, u, n, Transform3D(Basis(Vector3.UP, i * PI * .5), Vector3(0, -.05, 0)), .38, .55, Vector3.UP)
	_grass = ArrayMesh.new()
	_surface(_grass, v, n, u, mat)
	return _grass


static func _tree_materials() -> void:
	_bark = StandardMaterial3D.new()
	_bark.albedo_color = Color("5a4c3e")
	_bark.albedo_texture = _noise(.08, 4)
	_bark.uv1_scale = Vector3(1, .35, 1)
	_bark.roughness = 1.0
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(.33, .36, .2, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 230:
		var at := Vector2(64, 64) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 56
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var c := Color("4a5530").lerp(Color("7f7a42"), rng.randf() * .8)
		for a in range(-5, 6):
			var w := int(3.0 * (1.0 - absf(a) / 6.0))
			for b in range(-w, w + 1):
				var p := Vector2i(at + dir * a + dir.orthogonal() * b)
				if p.x >= 0 and p.y >= 0 and p.x < 128 and p.y < 128:
					img.set_pixelv(p, c)
	img.generate_mipmaps()
	_leaves = StandardMaterial3D.new()
	_leaves.albedo_texture = ImageTexture.create_from_image(img)
	_leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_leaves.alpha_scissor_threshold = .4
	_leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leaves.roughness = 1.0
	_needles = _leaves.duplicate()
	_needles.albedo_color = Color(.55, .74, .62)


static func _limb(v: PackedVector3Array, n: PackedVector3Array, u: PackedVector2Array, from: Vector3, to: Vector3, r0: float, r1: float) -> void:
	var axis := (to - from).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.z) < .9 else Vector3.RIGHT).normalized()
	const N := 7
	for i in N:
		var a := side.rotated(axis, TAU * i / N)
		var b := side.rotated(axis, TAU * (i + 1) / N)
		var ua := float(i) / N
		var ub := float(i + 1) / N
		var h := from.distance_to(to)
		v.append_array([from + a * r0, to + b * r1, to + a * r1, from + a * r0, from + b * r0, to + b * r1])
		n.append_array([a, b, a, a, b, b])
		u.append_array([Vector2(ua, 0), Vector2(ub, h), Vector2(ua, h), Vector2(ua, 0), Vector2(ub, 0), Vector2(ub, h)])


## Variant 3 is a bare dead tree. 4 and up are pines.
static func tree(variant: int) -> ArrayMesh:
	if _trees.has(variant):
		return _trees[variant]
	if _bark == null:
		_tree_materials()
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 77 + 3
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var lv := PackedVector3Array()
	var ln := PackedVector3Array()
	var lu := PackedVector2Array()
	if variant > 3:
		var tall := 9.0 + variant - 4
		_limb(v, n, u, Vector3.ZERO, Vector3(0, tall, 0), .3, .04)
		for k in 9:
			var y := lerpf(2.2, tall - .5, k / 8.0)
			var far := lerpf(2.3, .5, k / 8.0)
			for b in 7:
				var turn := Basis(Vector3.UP, TAU * b / 7 + k * .7) * Basis(Vector3.RIGHT, deg_to_rad(112))
				_card(lv, lu, ln, Transform3D(turn, Vector3(0, y, 0)), far * .5, far, null)
		var pine := ArrayMesh.new()
		_surface(pine, v, n, u, _bark)
		_surface(pine, lv, ln, lu, _needles)
		_trees[variant] = pine
		return pine
	var p := Vector3.ZERO
	var r := .3
	for i in 5:
		var q := p + Vector3(rng.randf_range(-.18, .18), .95, rng.randf_range(-.18, .18))
		_limb(v, n, u, p, q, r, r * .8)
		p = q
		r *= .8
		if i < 1:
			continue
		for b in 2:
			var a := rng.randf() * TAU
			var tip := p + Vector3(cos(a), rng.randf_range(.35, .9), sin(a)) * rng.randf_range(.9, 1.7)
			_limb(v, n, u, p, tip, r * .55, .025)
			if variant == 3:
				_limb(v, n, u, p.lerp(tip, .6), tip + Vector3(rng.randf_range(-.6, .6), .4, rng.randf_range(-.6, .6)), r * .25, .015)
				continue
			for c in 5:
				var at := tip + Vector3(rng.randf_range(-.5, .5), rng.randf_range(-.9, 0), rng.randf_range(-.5, .5))
				var turn := Basis.from_euler(Vector3(rng.randf_range(-.6, .6), rng.randf() * TAU, rng.randf_range(-.5, .5)))
				_card(lv, lu, ln, Transform3D(turn, at), .8, 1.6, null)
	var m := ArrayMesh.new()
	_surface(m, v, n, u, _bark)
	if not lv.is_empty():
		_surface(m, lv, ln, lu, _leaves)
	_trees[variant] = m
	return m


static func scenery(parent: Node3D) -> void:
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-34, -50, 0)
	_sun.light_color = Color("ffdcae")
	_sun.light_energy = 1.5
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_max_distance = 80
	parent.add_child(_sun)
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_top_color = Color("6d7f8f")
	_sky.sky_horizon_color = Color("b9af9b")
	_sky.ground_horizon_color = Color("b9af9b")
	_sky.ground_bottom_color = Color("57544c")
	_sky.sky_cover = _noise(.008, 21)
	_sky.sky_cover_modulate = Color(.55, .52, .48, .5)
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = _sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = .9
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.ssao_enabled = true
	_env.ssao_intensity = 2.5
	_env.glow_enabled = true
	_env.glow_intensity = .35
	_env.fog_enabled = true
	_env.fog_light_color = Color("b3aa97")
	_env.fog_density = .0042
	_env.fog_sky_affect = .45
	_env.adjustment_enabled = true
	_env.adjustment_saturation = .92
	_env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = _env
	parent.add_child(we)
	# Far ground: four slabs around the map, flush with its flattened border.
	var mat := terrain()
	mat.set_shader_parameter("plain", 1.0)
	const FAR := 400.0
	var w := float(World.SX)
	var d := float(World.SZ)
	for r: Rect2 in [
		Rect2(-FAR, -FAR, w + FAR * 2, FAR + .6), Rect2(-FAR, d - .6, w + FAR * 2, FAR),
		Rect2(-FAR, 0, FAR + .6, d), Rect2(w - .6, 0, FAR, d),
	]:
		var far := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = r.size
		plane.material = mat
		far.mesh = plane
		far.position = Vector3(r.get_center().x, World.EDGE_H - .02, r.get_center().y)
		far.add_to_group("far")
		parent.add_child(far)


## 0 = hazy afternoon, 1 = slop o'clock.
static func set_night(n: float) -> void:
	_dark = n
	_sun.light_energy = lerpf(1.5, .22, n)
	_sun.light_color = Color("ffdcae").lerp(Color("8fa8d8"), n)
	_sky.sky_top_color = Color("6d7f8f").lerp(Color("0d1220"), n)
	_sky.sky_horizon_color = Color("b9af9b").lerp(Color("2b2438"), n)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color("57544c").lerp(Color("0c0c12"), n)
	_env.fog_light_color = Color("b3aa97").lerp(Color("1d1a2a"), n)
	_env.ambient_light_energy = lerpf(.9, 1.4, n) * (1.0 - _shade * .82)


static var _dark := 0.0
static var _shade := 0.0


## Underground, daylight does not reach. 0 outside, 1 deep in a cave.
static func set_shade(s: float) -> void:
	if absf(s - _shade) > .01:
		_shade = s
		_env.ambient_light_energy = lerpf(.9, 1.4, _dark) * (1.0 - _shade * .82)


## Debris color when something is placed or broken.
static func dust(block: int) -> Color:
	match World.tier_of[block]:
		1: return Color("b08a58")
		2, 4: return Color("9a5340")
		3: return Color("8a5a40")
	match block:
		World.PLANK, World.TRUNK, World.LADDER: return Color("b08a58")
		World.BRICK, World.FIREWALL: return Color("9a5340")
		World.PLATE: return Color("8a5a40")
		World.RUIN: return Color("a8a294")
	if block >= World.OLD and Mesher.SKINS.has(block):
		return Color(Mesher.SKINS[block][1], 1)
	if block == World.PROP:
		return Color("7d6140")
	return Color("8b9098")
