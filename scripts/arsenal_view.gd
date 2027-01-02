extends Node3D
## First-person posing stays on the local player and uses the actual attack cooldown.

enum Motion { STRIKE, RECOIL, THROW, PULSE, LIFT }

# Motion, peak rotation in degrees, peak translation, optional moving part offset and rotation.
const POSES := {
	0: [Motion.STRIKE, Vector3(-33, 13, 10), Vector3(-.093, -.054, -.12)],
	2: [Motion.RECOIL, Vector3(32, -4, 7), Vector3(0, .035, .177), Vector3(0, 0, .107)],
	3: [Motion.RECOIL, Vector3(36, -3, 7), Vector3(-.018, .043, .22)],
	4: [Motion.RECOIL, Vector3(9, 3, -7), Vector3(.033, .01, .071), Vector3(), Vector3(0, 220, 0)],
	5: [Motion.STRIKE, Vector3(-30, 48, 17), Vector3(-.19, -.08, -.10), Vector3(), Vector3(16, 0, -19)],
	6: [Motion.STRIKE, Vector3(-43, 24, 14), Vector3(-.18, -.072, -.15)],
	7: [Motion.STRIKE, Vector3(-12, 65, 38), Vector3(-.27, .02, -.20), Vector3(0, 0, -.053)],
	8: [Motion.THROW, Vector3(-40, 15, 21), Vector3(-.05, .12, -.11)],
	9: [Motion.PULSE, Vector3(11, 6, -7), Vector3(.014, .028, .075), Vector3(0, 0, -.043)],
	10: [Motion.STRIKE, Vector3(-16, 68, 26), Vector3(-.30, -.10, -.09)],
	11: [Motion.THROW, Vector3(-57, 13, -34), Vector3(-.05, .12, -.15)],
	12: [Motion.PULSE, Vector3(4, -1, 3), Vector3(0, 0, .018), Vector3(0, 0, .093)],
	13: [Motion.RECOIL, Vector3(25, -9, 11), Vector3(.055, .048, .15)],
	14: [Motion.RECOIL, Vector3(15, 1, 3), Vector3(0, .039, .19)],
	15: [Motion.RECOIL, Vector3(7, -2, 4), Vector3(-.014, 0, .061)],
	16: [Motion.RECOIL, Vector3(23, 5, -9), Vector3(-.022, .034, .18), Vector3(0, 0, -.09)],
	17: [Motion.STRIKE, Vector3(-8, 13, 20), Vector3(-.035, .015, -.022), Vector3(0, 0, -.95), Vector3(580, 0, 0)],
	18: [Motion.STRIKE, Vector3(-12, 2, 23), Vector3(-.11, -.08, -.05), Vector3(0, -.014, 0)],
	19: [Motion.PULSE, Vector3(-6, 3, 2), Vector3(-.036, .008, -.074), Vector3(0, 0, -.039)],
	20: [Motion.PULSE, Vector3(5, -3, 8), Vector3(-.025, .012, -.027), Vector3(0, .047, -.036)],
	21: [Motion.RECOIL, Vector3(5, -1, 5), Vector3(-.013, .009, .084), Vector3(0, 0, -.53)],
	22: [Motion.STRIKE, Vector3(-5, 3, 3), Vector3(-.037, .023, -.43)],
	23: [Motion.THROW, Vector3(-24, 26, 46), Vector3(-.082, .076, -.08), Vector3(0, 0, -.081), Vector3(0, 580, 0)],
	24: [Motion.RECOIL, Vector3(11, -14, 14), Vector3(-.055, .033, .13)],
	25: [Motion.PULSE, Vector3(2, -1, 2), Vector3(-.022, 0, .021), Vector3(0, -.022, 0)],
	28: [Motion.PULSE, Vector3(4, 0, 3), Vector3(-.027, 0, .032), Vector3(-.037, 0, 0)],
	29: [Motion.STRIKE, Vector3(-14, 22, 19), Vector3(-.15, -.031, -.083), Vector3(), Vector3(0, 290, 0)],
	30: [Motion.RECOIL, Vector3(6, -2, -3), Vector3(-.043, .057, .064)],
	31: [Motion.STRIKE, Vector3(-23, 54, 27), Vector3(-.21, -.075, -.12)],
	32: [Motion.STRIKE, Vector3(-19, 58, 31), Vector3(-.24, .025, -.135)],
	33: [Motion.LIFT, Vector3(21, 10, -18), Vector3(-.19, .16, .19)],
}

const HOLD_OFFSETS := {0: Vector3(-.025, .050, -.045), 3: Vector3(-.022, .024, -.123), 6: Vector3(-.068, .065, -.14)}

const MAGNUM_FLASH_TIME := .073
const SHELL_EJECT_PHASE := .19
const ViewHands := preload("res://scripts/view_hands.gd")
# Palm positions in the weapon scene. Two entries mark a supported grip.
const GRIPS := {
	0: [Vector3(.03, -.11, .003)],
	2: [Vector3(.053, -.141, -.024), Vector3(-.061, -.172, -.10)],
	3: [Vector3(.096, -.093, .000), Vector3(-.096, -.047, -.47)],
	4: [Vector3(.057, -.146, -.046), Vector3(-.17, -.046, -.36)],
	5: [Vector3(.22, .083, -.23), Vector3(-.23, .068, -.27)],
	6: [Vector3(.066, -.09, -.035), Vector3(-.19, .002, -.32)],
	7: [Vector3(.025, -.042, -.08)],
	8: [Vector3(.029, -.055, -.17)],
	9: [Vector3(.16, -.066, -.15), Vector3(-.17, -.046, -.33)],
	10: [Vector3(.39, -.02, -.31), Vector3(-.39, -.02, -.32)],
	11: [Vector3(.048, -.044, -.28)],
	12: [Vector3(.052, -.115, -.08), Vector3(-.075, -.048, -.36)],
	13: [Vector3(.115, -.08, -.05), Vector3(-.092, -.023, -.45)],
	14: [Vector3(.049, -.142, .052), Vector3(-.069, -.048, -.52)],
	15: [Vector3(.052, -.183, -.09), Vector3(-.08, -.096, -.29)],
	16: [Vector3(.145, -.072, -.08), Vector3(-.145, -.103, -.46)],
	17: [Vector3(.018, -.033, -.038)],
	18: [Vector3(.09, .068, -.15), Vector3(-.048, -.022, -.61)],
	19: [Vector3(.11, -.037, -.039), Vector3(-.09, .123, -.215)],
	20: [Vector3(.053, -.052, -.25), Vector3(-.16, .042, -.38)],
	21: [Vector3(.045, -.052, -.044), Vector3(-.053, -.029, -.38)],
	22: [Vector3(.039, -.04, .035)],
	23: [Vector3(.035, -.053, -.30)],
	24: [Vector3(.207, -.045, -.37), Vector3(-.13, -.034, -.41)],
	25: [Vector3(.175, .045, -.36), Vector3(-.39, .077, -.34)],
	28: [Vector3(.16, .124, -.20), Vector3(-.16, .124, -.22)],
	29: [Vector3(.21, -.027, -.19), Vector3(-.23, -.024, -.27)],
	30: [Vector3(.173, .064, -.29), Vector3(-.133, -.072, -.35)],
	31: [Vector3(.019, .135, -.071)],
	32: [Vector3(.132, .018, -.38)],
	33: [Vector3(.034, -.056, -.32)],
}
const LOCAL_MODELS := {
	Items.FOLDING_CHAIR: "res://assets/arsenal/local/cgtrader_chair.glb",
}
const FITTED_PISTOL := preload("res://assets/arsenal/fitted_pistol.glb")
const SETS := preload("res://assets/arsenal/arsenal.glb")

var _hands: ViewHands
var _ejected_shells: Array[Node3D] = []
var _model: Node3D
var _actuator: Node3D
var _actuator_rest := Vector3.ZERO
var _boomstick_shells: Array[Node3D] = []
var _boomstick_shell_rests: Array[Vector3] = []
var _magnum_flash: Node3D
var _flash_light: OmniLight3D
var _magazine: Node3D
var _magazine_rest := Vector3.ZERO
var _pistol_grip_right: Node3D
var _pistol_grip_left: Node3D
var _id := -1
var _duration := .25
var _time := 1.0
var _equip := 1.0
var _side := 1.0
var _power := 1.0
var _developing := false


func _ready() -> void:
	add_child(_instantiate_arsenal())
	for id: int in POSES:
		_find_weapon(id).hide()
	_build_magnum_flash()
	var shells := _find_weapon(Items.BOOMSTICK).find_child("ReloadShells", true, false)
	for child in shells.get_children():
		var shell := child as Node3D
		_boomstick_shells.append(shell)
		_boomstick_shell_rests.append(shell.position)
		shell.hide()
		var ejected := shell.duplicate() as Node3D
		add_child(ejected)
		_ejected_shells.append(ejected)
	_hands = ViewHands.new()
	add_child(_hands)


func _find_weapon(id: int) -> Node3D:
	return find_child("W%02d" % id, true, false) as Node3D


static func _instantiate_arsenal(only_id := -1) -> Node3D:
	var scene := SETS.instantiate() as Node3D
	if only_id < 0 or only_id == Items.PISTOL:
		scene.find_child("W02", true, false).free()
		scene.add_child(FITTED_PISTOL.instantiate())
	if not OS.is_debug_build():
		return scene
	for id: int in LOCAL_MODELS:
		var path: String = LOCAL_MODELS[id]
		if (only_id >= 0 and id != only_id) or not ResourceLoader.exists(path, "PackedScene"):
			continue
		var local_model := ResourceLoader.load(path, "PackedScene") as PackedScene
		if local_model:
			scene.find_child("W%02d" % id, true, false).free()
			scene.add_child(local_model.instantiate())
	return scene


static func display_mesh(id: int) -> ArrayMesh:
	var scene := _instantiate_arsenal(id)
	var weapon := scene.find_child("W%02d" % id, true, false)
	var animation_props := [
		weapon.find_child("ReloadHand", true, false),
		weapon.find_child("ReloadShells", true, false),
	]
	var merged := ArrayMesh.new()
	for child in weapon.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if animation_props.any(func(prop: Node) -> bool: return prop != null and prop.is_ancestor_of(part)):
			continue
		var transform := part.transform
		var parent := part.get_parent() as Node3D
		while parent != weapon:
			transform = parent.transform * transform
			parent = parent.get_parent() as Node3D
		for i in part.mesh.get_surface_count():
			var surface := SurfaceTool.new()
			surface.append_from(part.mesh, i, transform)
			surface.set_material(part.mesh.surface_get_material(i))
			surface.commit(merged)
	scene.free()
	return merged


func equip(id: int) -> bool:
	if id == _id:
		return _model != null
	if _actuator:
		_actuator.position = _actuator_rest
		_actuator.rotation_degrees = Vector3.ZERO
	if _magazine:
		_magazine.position = _magazine_rest
	if _model:
		_model.hide()
	for shell in _ejected_shells:
		shell.hide()
	_model = _find_weapon(id) if POSES.has(id) else null
	visible = _model != null
	if _model == null:
		_id = -1
		_actuator = null
		_magazine = null
		return false
	_id = id
	_model.show()
	_actuator = _model.find_child("Actuator%02d" % id, true, false) as Node3D
	_actuator_rest = Vector3.ZERO if _actuator == null else _actuator.position
	_magazine = _model.find_child("Magazine", true, false) as Node3D
	_magazine_rest = Vector3.ZERO if _magazine == null else _magazine.position
	if id == Items.PISTOL:
		_pistol_grip_right = _model.find_child("PistolGripRight", true, false) as Node3D
		_pistol_grip_left = _model.find_child("PistolGripLeft", true, false) as Node3D
	var legacy_hand := _model.find_child("ReloadHand", true, false) as Node3D
	if legacy_hand:
		legacy_hand.hide()
	_time = 1.0
	_magnum_flash.hide()
	_equip = 0.0
	_developing = false
	return true


func play(interval: float, strength := 1.0, develop := false) -> void:
	if not visible:
		return
	_time = 0.0
	_duration = clampf(interval, .045, .94)
	_side = -_side
	_power = strength
	_developing = develop
	if _id == Items.PISTOL:
		_equip = .20
		_magnum_flash.rotation.z = fposmod(_magnum_flash.rotation.z + 2.39996, TAU)
		_update_magnum_flash(-1.0)


func advance(dt: float, reload_phase: float, loaded := 0, incoming := 0, spent := 0) -> void:
	if not visible:
		return
	_time += dt
	_equip += dt
	var t := clampf(_time / _duration, 0.0, 1.0)
	var pose: Array = POSES[_id]
	var weight := 0.0
	match pose[0]:
		Motion.STRIKE:
			weight = -0.32 * sin(PI * clampf(t / .14, 0.0, 1.0))
			weight += smoothstep(.07, .25, t) * (1.0 - smoothstep(.28, .94, t))
		Motion.RECOIL:
			weight = (1.0 - t) * (1.0 - t)
		Motion.THROW:
			weight = sin(PI * t) - .6 * sin(TAU * t)
		Motion.PULSE:
			weight = sin(PI * t) * (.82 + .18 * cos(t * TAU * 3.0))
		Motion.LIFT:
			weight = smoothstep(0, .23, t) * (1.0 - smoothstep(.65, 1, t))
	weight *= _power
	var angles: Vector3 = pose[1] * weight
	var travel: Vector3 = pose[2] * weight
	if pose[0] in [Motion.STRIKE, Motion.THROW]:
		angles.y *= _side
		angles.z *= _side
		travel.x *= _side
	var dip := 1.0 - smoothstep(0, .20, _equip)
	rotation_degrees = angles + Vector3(-22.0 * dip, 0, 0)
	position = travel + Vector3(0, -.13 * dip, .045 * dip)
	if _actuator:
		_actuator.position = _actuator_rest + pose[3] * weight if pose.size() > 3 else _actuator_rest
		_actuator.rotation_degrees = pose[4] * weight if pose.size() > 4 else Vector3.ZERO
	if _id == Items.CAMERA:
		_actuator.visible = _developing and t > .10 and t < .76
		_actuator.position = _actuator_rest + Vector3(0, 0, -.48 * t)
	if _id == Items.PISTOL:
		if reload_phase < 0.0:
			# The slide hits its rear stop early and closes ahead of the wrist settling.
			var slide_time := minf(.105, _duration)
			var slide_weight := smoothstep(0.0, .021, _time) * (1.0 - smoothstep(.035, slide_time, _time))
			_actuator.position = _actuator_rest + pose[3] * slide_weight
		_update_magnum_flash(reload_phase)
		_pose_reload(reload_phase)
	elif _id == Items.BOOMSTICK:
		rotation_degrees += Vector3(0, 12, -4)
		_pose_boomstick_reload(reload_phase, loaded, incoming, spent)
	_pose_hands(reload_phase, loaded, incoming)


func _pose_boomstick_reload(t: float, loaded: int, incoming: int, spent: int) -> void:
	if t < 0.0:
		for shell in _boomstick_shells + _ejected_shells:
			shell.hide()
		return
	var open_amount := smoothstep(.055, .17, t) * (1.0 - smoothstep(.76, .92, t))
	var snap := smoothstep(.115, .17, t) * (1.0 - smoothstep(.17, .30, t))
	_actuator.rotation_degrees.x = -64.0 * open_amount - 10.0 * snap
	position = Vector3(-.17, .088, .046) * open_amount
	rotation_degrees = Vector3(0, 12, -4).lerp(Vector3(32, -17, -26), open_amount)
	for i in _boomstick_shells.size():
		var shell := _boomstick_shells[i]
		var enter := .39 + .15 * maxi(0, i - loaded)
		var insertion := smoothstep(enter, enter + .16, t)
		var seated := i < loaded
		var old_shell := not seated and i < loaded + spent
		var feeding := not seated and i < loaded + incoming and t >= enter
		var launch := SHELL_EJECT_PHASE + .024 * maxi(0, i - loaded)
		shell.visible = open_amount > .12 and (seated or feeding or (old_shell and t < launch))
		shell.position = _boomstick_shell_rests[i]
		if feeding:
			shell.position += Vector3(0, .025, .175) * (1.0 - insertion)
		var ejected := _ejected_shells[i]
		var age := (t - launch) * 1.4
		ejected.visible = old_shell and age >= 0.0 and age < .36
		if ejected.visible:
			var origin := _actuator.transform * _boomstick_shell_rests[i]
			var lateral := .57 + .41 * i
			ejected.position = origin + Vector3(lateral, 2.45, .92) * age + Vector3.DOWN * 5.4 * age * age
			ejected.rotation = _actuator.rotation + Vector3(12.0, 7.0, 9.0) * age


func _pose_hands(reload_phase: float, loaded: int, incoming: int) -> void:
	var grips: Array = GRIPS[_id]
	var dominant: Vector3 = grips[0]
	var support: Vector3 = grips[1] if grips.size() > 1 else Vector3.ZERO
	if _id == Items.PISTOL:
		dominant = _pistol_grip_right.position
		support = _pistol_grip_left.position
	if _id == Items.PISTOL and reload_phase >= 0.0:
		var reach := smoothstep(.12, .49, reload_phase) * (1.0 - smoothstep(.77, .94, reload_phase))
		var catch := _magazine.position + Vector3(-.057, -.069, .051)
		var rack := smoothstep(.69, .81, reload_phase)
		catch = catch.lerp(Vector3(-.064, .166, -.13), rack)
		support = support.lerp(catch, reach)
	elif _id == Items.BOOMSTICK:
		var moving_grip := _grip_on_forearm(support)
		var reach := smoothstep(.26, .40, reload_phase) * (1.0 - smoothstep(.72, .88, reload_phase))
		var shell_index := clampi(loaded + int(reload_phase > .54), 0, _boomstick_shells.size() - 1)
		var shell := _boomstick_shells[shell_index]
		var insert_grip := _actuator.transform * (shell.position + Vector3(-.084, -.036, .095))
		support = moving_grip.lerp(insert_grip, reach if incoming > 0 else 0.0)
	_hands.hold(ViewHands.RIGHT, dominant)
	_hands.hold(ViewHands.LEFT, support, grips.size() > 1)


func _grip_on_forearm(grip: Vector3) -> Vector3:
	return _actuator.transform * (grip - _actuator_rest)


func _build_magnum_flash() -> void:
	var mount := _find_weapon(Items.PISTOL).find_child("MagnumMuzzle", true, false) as Node3D
	_magnum_flash = Node3D.new()
	mount.add_child(_magnum_flash)
	# Three colored layers plus an angled plume keep the burst readable from first person.
	_add_flash_star(Color("ff651d"), .212, -.013, 0.0)
	_add_flash_star(Color("ffc04d"), .142, -.009, .16)
	_add_flash_star(Color("fff5be"), .092, -.004, .06)
	_add_flash_star(Color("ffb342"), .158, -.071, .21, PI / 2.5)
	_flash_light = OmniLight3D.new()
	_flash_light.position.z = -.10
	_flash_light.omni_range = 2.6
	_flash_light.light_color = Color("ff9f55")
	_magnum_flash.add_child(_flash_light)
	_magnum_flash.hide()


func _add_flash_star(tint: Color, radius: float, depth: float, twist: float, tilt := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = tint
	var points := PackedVector3Array()
	var spikes: Array[float] = [1.0, .71, .91, .74, 1.10, .68, .89]
	for i in spikes.size() * 2:
		var angle := TAU * i / (spikes.size() * 2) + twist
		var length := radius * (spikes[i >> 1] if i % 2 == 0 else .29)
		points.append(Vector3(cos(angle) * length, sin(angle) * length, 0.0))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(mat)
	for i in points.size():
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(points[i])
		surface.add_vertex(points[(i + 1) % points.size()])
	var layer := MeshInstance3D.new()
	layer.mesh = surface.commit()
	layer.position.z = depth
	layer.rotation.x = tilt
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_magnum_flash.add_child(layer)


func _update_magnum_flash(reload_phase: float) -> void:
	_magnum_flash.visible = reload_phase < 0.0 and _time < MAGNUM_FLASH_TIME
	if _magnum_flash.visible:
		var age := _time / MAGNUM_FLASH_TIME
		_magnum_flash.scale = Vector3.ONE * lerpf(1.14, .30, smoothstep(.1, 1.0, age))
		_flash_light.light_energy = 2.0 * (1.0 - age) * (1.0 - age)


func _pose_reload(t: float) -> void:
	_magazine.position = _magazine_rest
	_magazine.rotation_degrees = Vector3.ZERO
	_magazine.show()
	if t < 0.0:
		return
	var tilt := smoothstep(0.0, .19, t) * (1.0 - smoothstep(.82, 1.0, t))
	position = Vector3(-.13, .065, -.045) * tilt
	rotation_degrees = Vector3(14, -28, -48) * tilt
	var slide_rack := smoothstep(.73, .84, t) * (1.0 - smoothstep(.84, .94, t))
	_actuator.position = _actuator_rest + Vector3(0, 0, .103 * slide_rack)
	var drop := smoothstep(.16, .37, t)
	var insert := 1.0 - smoothstep(.53, .72, t)
	if t < .45:
		_magazine.position += Vector3(-.07, -.37, .12) * drop
		_magazine.rotation_degrees.z = -13.0 * drop
	else:
		_magazine.position += Vector3(-.10, -.28, .11) * insert
		_magazine.rotation_degrees.z = 17.0 * insert
	_magazine.visible = t < .35 or t > .51
