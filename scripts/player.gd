class_name Player
extends Node3D
## Local player: input, movement, tools. Remote players: a model that follows the network.

const HW := .3
const H := 1.75
const EYE := 1.6
const TOOLS := ["Blocky Pickaxe", "Overqualified Pistol", "Plywood", "Brick"]

var peer := 1
var local := false
var alive := true
var hp := 100
var pitch := 0.0
var tool := 0
var vel := Vector3.ZERO
var cam: Camera3D
var frozen := false # benchmark mode: ignore input

var _target := Vector3.ZERO
var _yaw := 0.0
var _on_floor := false
var _coyote := 0.0
var _jumps := 0
var _cooldown := 0.0
var _kick := 0.0
var _send := 0.0
var _held: MeshInstance3D
var _head: Node3D


func setup(id: int, is_local: bool, pos: Vector3, label: String) -> void:
	peer = id
	local = is_local
	position = pos
	_target = pos
	_head = Node3D.new()
	_head.position.y = EYE
	add_child(_head)
	_held = MeshInstance3D.new()
	_held.scale = Vector3.ONE * .55
	_head.add_child(_held)
	if local:
		cam = Camera3D.new()
		cam.fov = 85
		cam.near = .03
		_head.add_child(cam)
		cam.make_current()
	else:
		var body := MeshInstance3D.new()
		body.mesh = Models.human(Color.from_hsv(fmod(id * .618, 1.0), .65, .85))
		add_child(body)
		var tag := Label3D.new()
		tag.text = label
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.1
		tag.pixel_size = .006
		add_child(tag)
	set_tool(0)


func set_tool(t: int) -> void:
	tool = wrapi(t, 0, TOOLS.size())
	_held.mesh = Models.tool(tool)


func net_state(pos: Vector3, yaw: float, new_pitch: float, t: int, is_alive: bool) -> void:
	_target = pos
	_yaw = yaw
	pitch = new_pitch
	alive = is_alive
	visible = is_alive
	if t != tool:
		set_tool(t)


func _unhandled_input(e: InputEvent) -> void:
	if not local or frozen:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= e.relative.x * .0022
		pitch = clampf(pitch - e.relative.y * .0022, -1.55, 1.55)
	elif e is InputEventMouseButton and e.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_cooldown = .2
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_tool(tool - 1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_tool(tool + 1)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_4:
			set_tool(e.physical_keycode - KEY_1)
		elif e.physical_keycode == KEY_SPACE and alive:
			_jump()


func _jump() -> void:
	if _coyote > 0:
		_jumps = 1
	elif _jumps < 2:
		_jumps = 2
	else:
		return
	_coyote = 0
	vel.y = 8.6


func _process(dt: float) -> void:
	_kick = maxf(0, _kick - dt * 6)
	_head.rotation.x = pitch
	_held.position = Vector3(.28, -.24, -.38 + _kick * .12)
	_held.rotation.x = _kick * (.35 if tool == 1 else -.9)
	if not local:
		var f := 1.0 - exp(-16.0 * dt)
		position = position.lerp(_target, f)
		rotation.y = lerp_angle(rotation.y, _yaw, f)
		return
	var g := Game.inst
	if not frozen:
		_move(minf(dt, .05), g.world)
		_cooldown -= dt
		if alive and _cooldown <= 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			use_tool(g)
	_send -= dt
	if _send <= 0:
		_send = .05
		g.player_state.rpc(position, rotation.y, pitch, tool, alive)


func _move(dt: float, w: World) -> void:
	var wish := Vector3.ZERO
	if alive and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		wish.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		wish.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	wish = wish.normalized().rotated(Vector3.UP, rotation.y) * (9.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 6.0)
	var flat := Vector3(vel.x, 0, vel.z).move_toward(wish, (70.0 if _on_floor else 26.0) * dt)
	vel = Vector3(flat.x, vel.y - 24.0 * dt, flat.z)
	position = w.move_box(position, HW, H, vel * dt)
	_on_floor = w.hit_floor
	if w.hit_floor or w.hit_ceil:
		vel.y = 0
	_coyote = .1 if _on_floor else _coyote - dt
	if _on_floor:
		_jumps = 0


func use_tool(g: Game) -> void:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	_kick = 1.0
	match tool:
		0:
			_cooldown = .28
			var e := g.enemy_on_ray(from, dir, 3.0)
			if e:
				g.req_hit.rpc_id(1, e.id, 25)
				return
			var hit := g.world.raycast(from, dir, 5.0)
			if hit:
				var c: Vector3i = hit.cell
				g.req_dig.rpc_id(1, World.idx(c.x, c.y, c.z))
		1:
			_cooldown = .24
			var wall := g.world.raycast(from, dir, 90.0)
			var reach: float = wall.dist if wall else 90.0
			var e := g.enemy_on_ray(from, dir, reach)
			if e:
				reach = from.distance_to(e.position + Vector3.UP * .8)
				g.req_hit.rpc_id(1, e.id, 30)
			g.tracer.rpc(_held.global_position - cam.global_basis.z * .5, from + dir * reach)
		_:
			_cooldown = .16
			var hit := g.world.raycast(from, dir, 6.0)
			if hit:
				var c: Vector3i = hit.prev
				if World.inside(c):
					g.req_place.rpc_id(1, World.idx(c.x, c.y, c.z), World.PLANK if tool == 2 else World.BRICK)
