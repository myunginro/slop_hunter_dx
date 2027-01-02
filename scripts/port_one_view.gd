extends Node3D
## Two lashes lead into a cord-grab swing on the combo finisher.

const ViewHands := preload("res://scripts/view_hands.gd")
const SEGMENTS := 24
const SIDES := 6
const SOCKET := Vector3(0, .012, -.287)
const BUTTONS := ["ButtonA", "ButtonB", "ButtonX", "ButtonY", "CStick"]

var _hands: ViewHands
var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _buttons: Array[Node3D] = []
var _rests: Array[float] = []
var _controller: Node3D
var _grab: Node3D
var _stick: Node3D
var _plug: Node3D
var _elapsed := 1.0
var _duration := .34
var _direction := 1.0
var _smash := false
var _clock := 0.0


func setup(model: PackedScene) -> void:
	_controller = model.instantiate() as Node3D
	add_child(_controller)
	for button_name in BUTTONS:
		var button := _controller.find_child(button_name, true, false) as Node3D
		_buttons.append(button)
		_rests.append(button.position.y)
	_stick = _controller.find_child("MainStick", true, false) as Node3D
	_plug = _controller.find_child("CablePlug", true, false) as Node3D
	_plug.reparent(self, false)
	_grab = _controller.find_child("CordGrab", true, false) as Node3D
	_grab.reparent(self, false)
	_grab.hide()
	_hands = ViewHands.new()
	add_child(_hands)
	_material.albedo_color = Color("343240")
	_material.roughness = .68
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cable := MeshInstance3D.new()
	cable.mesh = _mesh
	add_child(cable)
	advance(0.0)


func snap(interval: float, combo: int, smash: bool) -> void:
	_elapsed = 0.0
	_duration = clampf(interval, .12, .55)
	_direction = 1.0 if combo % 2 else -1.0
	_smash = smash


func advance(dt: float) -> void:
	_elapsed += dt
	_clock += dt
	var progress := clampf(_elapsed / _duration, 0.0, 1.0)
	var activity := 1.0 - smoothstep(.62, 1.0, progress)
	var swing := 0.0
	if _smash:
		swing = smoothstep(.08, .28, progress) * (1.0 - smoothstep(.72, 1.0, progress))
		activity *= 1.0 - smoothstep(.04, .21, progress)
	var rhythm := _clock * TAU * 9.0
	for i in _buttons.size():
		var press := pow(maxf(0.0, sin(rhythm * .74 - i * 1.44)), 2.0)
		_buttons[i].position.y = _rests[i] - .018 * press * activity
	_stick.rotation.x = cos(rhythm) * .39 * activity
	_stick.rotation.z = sin(rhythm) * .39 * activity
	rotation = Vector3(.27 + activity * sin(rhythm) * .038, 0, activity * cos(rhythm) * .067)
	_controller.position = Vector3.ZERO
	_controller.basis = Basis.IDENTITY
	var points := _lash_points(progress)
	if _smash:
		points = _swing_points(progress, swing)
	_draw_cable(points)
	var right := Vector3(.253, .024, .146)
	if swing > .0:
		right = right.lerp(_grab.position, smoothstep(.0, .35, swing))
	var left := Vector3(-.260, .028, .145)
	left.y -= swing * .38
	left.z += swing * .21
	_hands.hold(ViewHands.RIGHT, right)
	_hands.hold(ViewHands.LEFT, left, swing < .72)


func _lash_points(progress: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		# The base leads and the plug follows about a quarter cycle later.
		var whip := sin(PI * smoothstep(t * .29, .78 + t * .22, progress))
		var wave := sin(TAU * (progress * 1.38 - t * 1.08))
		points.append(SOCKET + Vector3(
			t * (.16 + _direction * wave * whip * .76),
			t * (-.55 * t + whip * (.48 + wave * .26)),
			-t * (.32 + whip * 2.22)))
	return points


func _swing_points(progress: float, swing: float) -> PackedVector3Array:
	var rest_end := SOCKET + Vector3(.16, -.55, -.32)
	var grip := rest_end.lerp(Vector3(.29, -.21, -.03), swing)
	var angle := lerpf(-1.12, 1.12, smoothstep(.19, .81, progress)) * _direction
	var radial := Vector3(sin(angle), .19 + .18 * cos(angle), -cos(angle))
	var extended := grip + radial * 2.95
	_controller.position = extended * swing
	var facing := Basis.looking_at(-radial) * Basis(Vector3.FORWARD, angle * .57)
	_controller.basis = Basis.IDENTITY.slerp(facing, swing)
	_grab.position = grip + Vector3(.065, -.046, .013)
	_grab.rotation = Vector3(-.64, .25, -.48)

	var socket := _controller.transform * SOCKET
	var rest_bend := SOCKET + Vector3(.08, 0, -.16)
	var bend := rest_bend.lerp(socket.lerp(grip, .55) + Vector3(-.34 * _direction, -.22, .02), swing)
	var points := PackedVector3Array()
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		points.append(socket.lerp(bend, t).lerp(bend.lerp(grip, t), t))
	return points


func _draw_cable(points: PackedVector3Array) -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	for i in SEGMENTS:
		for side in SIDES + 1:
			var angle := TAU * side / SIDES
			for ring in [i, i + 1]:
				var tangent := (points[mini(ring + 1, SEGMENTS)] - points[maxi(ring - 1, 0)]).normalized()
				var right := tangent.cross(Vector3.UP).normalized()
				var normal := right * cos(angle) + tangent.cross(right) * sin(angle)
				_mesh.surface_set_normal(normal)
				_mesh.surface_add_vertex(points[ring] + normal * .018)
	_mesh.surface_end()
	_plug.position = points[SEGMENTS]
	_plug.basis = Basis.looking_at(points[SEGMENTS] - points[SEGMENTS - 1]) * Basis(Vector3.RIGHT, PI / 2.0)
