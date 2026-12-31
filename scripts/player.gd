class_name Player
extends Node3D
## Local player: input, movement, weapons, building. Remote players: a model that follows the network.

const HW := .3
const H := 1.75
const EYE := 1.6

var peer := 1
var local := false
var alive := true
var hp := 100
var ammo := 60
var owned: Array[bool] = [true, true, true, false, false]
var pitch := 0.0
var tool := 0 # weapon index, or 10 + build index
var vel := Vector3.ZERO
var cam: Camera3D
var frozen := false # tests: ignore input

var _target := Vector3.ZERO
var _yaw := 0.0
var _on_floor := false
var _coyote := 0.0
var _jumps := 0
var _cooldown := 0.0
var _kick := 0.0
var _send := 0.0
var _combo := 0
var _combo_t := 0.0
var _dodge := 0.0 # time left in an air dodge
var _slide := 0.0 # time left in a wavedash slide
var _last := [Items.PICKAXE, 10] # last weapon, last build item
var _use_t := 0.0
var _held: MeshInstance3D
var _head: Node3D
var _torch: SpotLight3D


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
	_torch = SpotLight3D.new()
	_torch.light_color = Color("ffe9c4")
	_torch.light_energy = 1.3
	_torch.spot_range = 26
	_torch.spot_angle = 32
	_head.add_child(_torch)
	if local:
		cam = Camera3D.new()
		cam.fov = 85
		cam.near = .03
		_head.add_child(cam)
		cam.make_current()
	else:
		var body := MeshInstance3D.new()
		body.mesh = Models.human(Color.from_hsv(fmod(id * .618, 1.0), .55, .7))
		add_child(body)
		var tag := Label3D.new()
		tag.text = label
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.1
		tag.pixel_size = .006
		add_child(tag)
	set_tool(0)


func building() -> bool:
	return tool >= 10


func set_tool(t: int) -> void:
	if t < 10 and not owned[t] and local:
		return
	tool = t
	_last[1 if building() else 0] = t
	_held.mesh = Models.tool(t)


func _cycle(step: int) -> void:
	if building():
		set_tool(10 + wrapi(tool - 10 + step, 0, Items.BUILDS.size()))
		return
	var t := tool
	for i in owned.size():
		t = wrapi(t + step, 0, owned.size())
		if owned[t]:
			set_tool(t)
			return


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
			_cycle(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(1)
	elif e is InputEventKey and e.pressed and not e.echo:
		var n: int = e.physical_keycode - KEY_1
		if n >= 0 and n < (Items.BUILDS.size() if building() else owned.size()):
			set_tool(n + (10 if building() else 0))
		elif e.physical_keycode == KEY_Q:
			set_tool(_last[0] if building() else _last[1])
		elif e.physical_keycode == KEY_SPACE and alive:
			_jump()
		elif e.physical_keycode == KEY_CTRL and alive and not _on_floor and _dodge <= 0:
			_air_dodge()


func _jump() -> void:
	if _coyote > 0:
		_jumps = 1
	elif _jumps < 2:
		_jumps = 2
	else:
		return
	_coyote = 0
	_slide = 0
	vel.y = 8.6


func _wish() -> Vector3:
	var w := Vector3.ZERO
	if alive and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		w.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		w.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	return w.normalized().rotated(Vector3.UP, rotation.y)


## Dodge down into the ground and the speed carries into a slide: a wavedash.
func _air_dodge() -> void:
	vel = _wish() * 15.0 + Vector3.DOWN * 7.0
	_dodge = .3
	Sfx.ui("dash")


func _process(dt: float) -> void:
	if not Game.inst.started: # the session just ended and we are about to be freed
		return
	_kick = maxf(0, _kick - dt * 6)
	_head.rotation.x = pitch
	_held.position = Vector3(.28, -.24, -.38 + _kick * .12)
	if tool == Items.PORT_ONE: # a full swing on its cord
		_held.rotation = Vector3(-_kick * 1.2, _kick * 2.4 * (1 if _combo % 2 == 0 else -1), 0)
	else:
		_held.rotation = Vector3(_kick * (-.9 if tool == Items.PICKAXE or building() else .3), 0, 0)
	_torch.visible = Game.inst.night > .5
	if not local:
		var f := 1.0 - exp(-16.0 * dt)
		position = position.lerp(_target, f)
		rotation.y = lerp_angle(rotation.y, _yaw, f)
		return
	var g := Game.inst
	if not frozen:
		_move(minf(dt, .05), g.world)
		_cooldown -= dt
		_combo_t -= dt
		_use_t -= dt
		if alive and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not g.over:
			if _cooldown <= 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				use_tool(g)
			if _use_t <= 0 and Input.is_physical_key_pressed(KEY_E):
				_use_t = .25
				g.interact(self)
	_send -= dt
	if _send <= 0:
		_send = .05
		g.player_state.rpc(position, rotation.y, pitch, tool, alive)


func _move(dt: float, w: World) -> void:
	_dodge -= dt
	_slide -= dt
	var wish := _wish() * (9.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 6.0)
	var grip := 26.0
	if _dodge > 0:
		grip = 0.0
	elif _slide > 0:
		grip = 14.0
	elif _on_floor:
		grip = 70.0
	var flat := Vector3(vel.x, 0, vel.z).move_toward(wish, grip * dt)
	vel = Vector3(flat.x, vel.y - 24.0 * dt, flat.z)
	position = w.move_box(position, HW, H, vel * dt)
	_on_floor = w.hit_floor
	if _on_floor and _dodge > 0:
		_dodge = 0
		_slide = .55
	if w.hit_floor or w.hit_ceil:
		vel.y = 0
	_coyote = .1 if _on_floor else _coyote - dt
	if _on_floor:
		_jumps = 0


func use_tool(g: Game) -> void:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	if building():
		_place(g, from, dir)
		return
	var info: Dictionary = Items.WEAPONS[tool]
	if ammo < info.ammo:
		_cooldown = .4
		Sfx.ui("deny")
		g.toast("Out of ammo. Look for ammo tins.")
		return
	ammo -= info.ammo
	_cooldown = info.rate
	_kick = 1.0
	match tool:
		Items.PICKAXE:
			Sfx.ui("swing")
			var e := g.enemy_on_ray(from, dir, info.reach)
			if e:
				g.req_hit.rpc_id(1, e.id, info.dmg, dir * info.force, info.pct)
				return
			var hit := g.world.raycast(from, dir, 5.0)
			if hit:
				Sfx.ui("dig")
				var c: Vector3i = hit.cell
				g.req_dig.rpc_id(1, World.idx(c.x, c.y, c.z))
		Items.PORT_ONE:
			_swing(g, dir, info)
		Items.PISTOL:
			_shoot(g, from, dir, info)
			g.shot_fx.rpc("pistol", position)
		Items.BOOMSTICK:
			for i: int in info.hits:
				var d := (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * .07).normalized()
				_shoot(g, from, d, info)
			g.shot_fx.rpc("shotgun", position)
		Items.DISCS:
			g.throw_disc.rpc(from + dir * .5, dir * 30.0)


func _shoot(g: Game, from: Vector3, dir: Vector3, info: Dictionary) -> void:
	var reach: float = info.reach
	var wall := g.world.raycast(from, dir, reach)
	if wall:
		reach = wall.dist
	var e := g.enemy_on_ray(from, dir, reach)
	if e:
		reach = from.distance_to(e.position + Vector3.UP * .8)
		g.req_hit.rpc_id(1, e.id, info.dmg, dir * info.force, info.pct)
	g.tracer.rpc(_held.global_position + dir * .5, from + dir * reach)


## Jab, jab, smash. The third hit launches everything in front of you.
func _swing(g: Game, dir: Vector3, info: Dictionary) -> void:
	_combo = _combo + 1 if _combo_t > 0 else 1
	_combo_t = .9
	var smash := _combo % 3 == 0
	Sfx.ui("swing", .7 if smash else 1.2)
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var landed := false
	for e: Enemy in g.enemies.values():
		var to := e.position - position
		to.y = 0
		if to.length() < info.reach + (2.0 if e.kind == Enemy.BOSS else 0.0) and absf(e.position.y - position.y) < 2.2 and (to.length() < .8 or to.normalized().dot(flat) > .5):
			landed = true
			var force: Vector3 = flat * (9.0 if smash else info.force) + Vector3.UP * (6.0 if smash else 1.0)
			g.req_hit.rpc_id(1, e.id, info.dmg * (2 if smash else 1), force, info.pct + (5 if smash else 0))
	if landed:
		Sfx.ui("smash" if smash else "hit")
	if smash:
		_cooldown = .55


func _place(g: Game, from: Vector3, dir: Vector3) -> void:
	_cooldown = .17
	var hit := g.world.raycast(from, dir, 6.0)
	if not hit:
		return
	var item: Dictionary = Items.BUILDS[tool - 10]
	if not g.affordable(item.cost):
		_cooldown = .4
		Sfx.ui("deny")
		g.toast("Need " + Items.cost_text(item.cost))
		return
	_kick = .6
	var c: Vector3i = hit.prev
	if World.inside(c):
		g.req_place.rpc_id(1, World.idx(c.x, c.y, c.z), tool - 10)
