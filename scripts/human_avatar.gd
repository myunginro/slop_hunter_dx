extends Node3D
## Shared rigid character rig. Attachments are children of the animated sockets.

const MODEL := preload("res://assets/human/human.glb")
const ViewHands := preload("res://scripts/view_hands.gd")
const SKIN := preload("res://shaders/human.gdshader")
const SOCKETS := {
	"head": "HeadSocket", "face": "FaceSocket", "chest": "ChestSocket",
	"back": "BackSocket", "waist": "WaistSocket", "left_hand": "HandLSocket",
	"right_hand": "HandRSocket", "left_foot": "FootLSocket", "right_foot": "FootRSocket",
}
const OUTFITS := {
	Foes.SCAMMER: "ScammerHeadset",
	Foes.INFLUENCER: "InfluencerRing",
	Foes.ENGINEER: "EngineerHat",
}

static var _skin_material: ShaderMaterial

var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _sockets := {}
var _surfaces: Array[MeshInstance3D] = []
var _phase := 0.0
var _stride := 0.0
var _shadows_only := false
var _box_arms := false


static func enemy_clothing(kind: int) -> Color:
	match kind:
		Foes.DEEPFAKE: return Color("537eaa")
		Foes.SCAMMER: return Color("aaa05e")
		Foes.INFLUENCER: return Color("e581b1")
		Foes.ENGINEER: return Color("ef892d")
	return Color.TRANSPARENT


func setup(clothing: Color, kind := -1, shadows_only := false) -> void:
	_shadows_only = shadows_only
	_box_arms = kind < 0
	_body = MODEL.instantiate() as Node3D
	add_child(_body)
	_torso = _part("Torso")
	_head = _part("Head")
	for side in ["L", "R"]:
		_arms.append(_part("Arm" + side))
		_elbows.append(_part("Elbow" + side))
		_legs.append(_part("Leg" + side))
		_knees.append(_part("Knee" + side))
	for key: String in SOCKETS:
		_sockets[key] = _part(SOCKETS[key])
	for outfit in OUTFITS.values():
		var accessory := _part(outfit)
		accessory.visible = outfit == OUTFITS.get(kind, "")
	var shader_mat := Models.slop_mat()
	if kind < 0:
		if _skin_material == null:
			_skin_material = ShaderMaterial.new()
			_skin_material.shader = SKIN
		shader_mat = _skin_material
	for child in _body.find_children("*", "MeshInstance3D", true, false):
		var surface := child as MeshInstance3D
		surface.material_override = shader_mat
		_surfaces.append(surface)
		if shadows_only:
			surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parameter("clothing", clothing)

	if _box_arms:
		_install_box_arms()


func _install_box_arms() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = ViewHands.ARM_COLOR
	material.roughness = .88
	for i in 2:
		var shoulder := _arms[i]
		for child in shoulder.find_children("*", "MeshInstance3D", true, false):
			child.hide()
		var hand := socket("left_hand" if i == 0 else "right_hand")
		var reach := shoulder.to_local(hand.global_position)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(.174, reach.length() + .05, .174)
		var arm := MeshInstance3D.new()
		arm.name = "BoxArm"
		arm.mesh = mesh
		arm.material_override = material
		arm.position = reach * .5
		arm.quaternion = Quaternion(Vector3.UP, reach.normalized())
		if _shadows_only:
			arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shoulder.add_child(arm)


func _part(part_name: String) -> Node3D:
	return _body.find_child(part_name, true, false) as Node3D


func socket(slot: String) -> Node3D:
	return _sockets.get(slot) as Node3D


func attach(slot: String, prop: Node3D) -> bool:
	var anchor := socket(slot)
	if anchor == null:
		return false
	if prop.get_parent():
		prop.reparent(anchor, false)
	else:
		anchor.add_child(prop)
	if _shadows_only:
		if prop is GeometryInstance3D:
			prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for child in prop.find_children("*", "GeometryInstance3D", true, false):
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return true


func parameter(key: StringName, value: Variant) -> void:
	for surface in _surfaces:
		surface.set_instance_shader_parameter(key, value)


func pose(dt: float, speed: float, aim_pitch := 0.0, armed := false, winding_up := false) -> void:
	_stride = lerpf(_stride, clampf(speed / 5.0, 0, 1.4), 1.0 - exp(-11.0 * dt))
	_phase = fposmod(_phase + dt * (2.8 + minf(speed, 12.0) * 1.3), TAU)
	var step := sin(_phase) * _stride
	_torso.rotation.z = step * .035
	_torso.position.y = 1.04 + absf(step) * .035
	_head.rotation.x = aim_pitch * .66
	for i in 2:
		var swing := step if i == 0 else -step
		_legs[i].rotation.x = swing * .47
		_knees[i].rotation.x = -maxf(0, -swing) * .48
		_arms[i].rotation.x = -swing * .29 + (.85 if winding_up else .04)
		_elbows[i].rotation.x = 0.0 if _box_arms else .24 + absf(swing) * .12
	if armed:
		_arms[1].rotation.x = (1.15 if _box_arms else .67) + aim_pitch * .32 - step * .08
		if not _box_arms:
			_elbows[1].rotation.x = .67
