extends Node3D
## One rectangular first-person arm per grip.

const RIGHT := 0
const LEFT := 1
const ARM_COLOR := Color("cb916f")
const ELBOWS := [Vector3(.55, -.63, .39), Vector3(-.75, -.63, .39)]
const ARM_LENGTH := .90

var elbow_anchor: Node3D
var _arms: Array[MeshInstance3D] = []


func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(.146, ARM_LENGTH, .137)
	var material := StandardMaterial3D.new()
	material.albedo_color = ARM_COLOR
	material.roughness = .88
	for side in 2:
		var arm := MeshInstance3D.new()
		arm.mesh = box
		arm.material_override = material
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.hide()
		add_child(arm)
		_arms.append(arm)


func hold(side: int, grip: Vector3, showing := true) -> void:
	var arm := _arms[side]
	arm.visible = showing
	if not showing:
		return
	var anchor := elbow_anchor if elbow_anchor else get_parent().get_parent() as Node3D
	var elbow := to_local(anchor.to_global(ELBOWS[side]))
	var direction := (grip - elbow).normalized()
	arm.quaternion = Quaternion(Vector3.UP, direction)
	arm.position = grip - direction * (ARM_LENGTH * .5 - .03)
