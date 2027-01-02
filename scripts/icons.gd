class_name Icons
## HUD pictures, photographed from the real 3D models the first time each one is needed.
## Keys: a loot code, "b<block>" for a buildable, "e<kind>" for an enemy, or a supply name.

const SIZE := 128
static var _made := {}


static func of(key: Variant) -> Texture2D:
	if not _made.has(key) or not is_instance_valid(_made[key]):
		_made[key] = _photo(_mesh(key), Vector3(.6, .35, -1) if str(key).begins_with("e") else (Vector3(1, .4, -.5) if key is int and key < 2000 else Vector3(.7, .55, -1)))
	return _made[key].get_texture()


static func _mesh(key: Variant) -> Mesh:
	if key is int:
		return Models.loot(key)
	match key:
		"wood": return Models.planks()
		"stone": return Models.prop(Items.ROCK)
		"dirt": return Models.tool(Player.BUILD + 2)
		"scrap": return Models.prop(Items.SCRAP)
		"fuel": return Models.prop(Items.FUEL)
		"ammo": return Models.prop(Items.AMMO)
		"hp": return Models.prop(Items.MEDKIT)
		"power": return Models.machine(World.GEN)
		"books": return Models.book_box()
		"ram": return Models.prop(Items.RAM)
		"tube": return Models.prop(Items.TUBE)
		"drive": return Models.prop(Items.DRIVE)
		"gpu": return Models.prop(Items.GPU)
		"art": return Models.prop(Items.ART)
		"expert": return Models.prop(Items.EXPERT)
		"stove": return Models.stove(true)
		"wrench": return Models.wrench()
		"crate": return Models.prop(Items.CRATE)
		"loot": return Models.prop(Items.LOOT)
	var n := int(key.substr(1))
	if key.begins_with("k"):
		return Models.tool(Player.BUILD + n)
	if key.begins_with("e"):
		return Models.enemy(n)
	for i in Builds.LIST.size():
		if Builds.LIST[i].block == n:
			return Models.tool(Player.BUILD + i)
	return Models.prop(Items.LOOT)


static func _photo(mesh: Mesh, from: Vector3) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var m := MeshInstance3D.new()
	m.mesh = mesh
	vp.add_child(m)
	var box := mesh.get_aabb()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var mid := box.get_center()
	cam.look_at_from_position(mid + from.normalized() * 20, mid)
	var span := 0.0
	for i in 8:
		var c := box.get_endpoint(i) - mid
		span = maxf(span, maxf(absf(c.dot(cam.basis.x)), absf(c.dot(cam.basis.y))))
	cam.size = span * 2.1
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d4ff")
	env.ambient_light_energy = .7
	cam.environment = env
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-.8, 2.6, 0)
	sun.light_energy = 1.5
	vp.add_child(sun)
	Game.inst.add_child(vp)
	cam.make_current()
	return vp
