class_name Enemy
extends Node3D
## The host simulates enemies. Clients only glide them toward the last snapshot.

enum { WALKER, CLIMBER, FLYER }
const MAX_HP: Array[int] = [45, 60, 35]
const SPEED: Array[float] = [4.2, 3.6, 5.0]
const HEIGHT: Array[float] = [1.5, 1.8, 1.1]
const HW := .35
const GRAVITY := 24.0

var id := 0
var kind := WALKER
var hp := 45
var vel := Vector3.ZERO
var push := Vector3.ZERO # separation from the crowd, set by the host each tick
var target := Vector3.ZERO # clients: latest networked position
var target_yaw := 0.0
var seen := 0 # clients: time of the last snapshot that included us

var _on_floor := false
var _walled := false
var _ceiled := false
var _stuck := 0.0
var _cooldown := 0.0
var _flash := 0.0
var _mesh: MeshInstance3D
var _shown := Vector3.ZERO # host: smoothed position, since the sim steps at 30 Hz


func setup(new_id: int, k: int, pos: Vector3) -> void:
	id = new_id
	kind = k
	hp = MAX_HP[k]
	position = pos
	target = pos
	_shown = pos
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Models.enemy(k)
	add_child(_mesh)
	_mesh.set_instance_shader_parameter("seed", float(id % 97))


func aabb() -> AABB:
	return AABB(position + Vector3(-.45, 0, -.45), Vector3(.9, HEIGHT[kind] + .1, .9))


func flash() -> void:
	_flash = 1.0


func _process(dt: float) -> void:
	if _flash > 0:
		_flash = maxf(0, _flash - dt * 6)
		_mesh.set_instance_shader_parameter("flash", _flash)
	_mesh.position = Vector3.UP * absf(sin(Time.get_ticks_msec() * .008 + id)) * .12
	if Game.inst.hosting:
		_shown = _shown.lerp(position, 1.0 - exp(-22.0 * dt))
		_mesh.position += basis.inverse() * (_shown - position)
	else:
		var f := 1.0 - exp(-14.0 * dt)
		position = position.lerp(target, f)
		rotation.y = lerp_angle(rotation.y, target_yaw, f)


## Host only.
func tick(dt: float, g: Game) -> void:
	var w := g.world
	_cooldown -= dt
	var to_box := g.box_pos - position
	var flat := Vector3(to_box.x, 0, to_box.z)
	var want := Vector3.ZERO
	if flat.length() < 1.5 and absf(to_box.y) < 2.0:
		g.scanners += 1
	else:
		match kind:
			WALKER: want = _walk(g, w)
			CLIMBER: want = _climb(g, flat, to_box.y)
			FLYER: want = _fly(g, w, flat)
	if want.length_squared() > .01:
		rotation.y = lerp_angle(rotation.y, atan2(-want.x, -want.z), minf(1, dt * 10))
	vel.x = lerpf(vel.x, want.x + push.x, minf(1, dt * 10))
	vel.z = lerpf(vel.z, want.z + push.z, minf(1, dt * 10))
	if kind == FLYER:
		vel.y = lerpf(vel.y, want.y, minf(1, dt * 5))
	elif not (kind == CLIMBER and _walled and want != Vector3.ZERO):
		vel.y -= GRAVITY * dt
	position = w.move_box(position, HW, HEIGHT[kind], vel * dt)
	_on_floor = w.hit_floor
	_walled = w.hit_wall
	_ceiled = w.hit_ceil
	if w.hit_floor or w.hit_ceil:
		vel.y = 0
	_stuck = _stuck + dt if _walled else maxf(0, _stuck - dt * 2)
	if _cooldown <= 0:
		for p: Player in g.players.values():
			if p.alive and p.position.distance_squared_to(position) < 2.6:
				_cooldown = .9
				g.hurt.rpc_id(p.peer, 8)
				break


func _smash(g: Game, c: Vector3i) -> void:
	if _cooldown <= 0:
		_cooldown = .8
		g.damage_block(c, 14, kind)


func _ahead(dir: Vector3) -> Vector3i:
	# Snap to the dominant axis: after a wall hit we may be a hair short of the block.
	var d := Vector3(signf(dir.x), 0, 0) if absf(dir.x) > absf(dir.z) else Vector3(0, 0, signf(dir.z))
	return Vector3i((position + d * .8 + Vector3.UP * .5).floor())


func _walk(g: Game, w: World) -> Vector3:
	var c := Vector3i((position + Vector3.UP * .5).floor()) # slopes sit up to half a cell off the grid
	var n := -1
	for drop in 4: # mid-jump or mid-fall: use the ground below
		var below := c + Vector3i.DOWN * drop
		if World.inside(below):
			n = w.next_cell[World.idx(below.x, below.y, below.z)]
		if n >= 0:
			break
	if n < 0:
		return Vector3.ZERO
	var nc := World.cell_of(n)
	var aim := Vector3(nc) + Vector3(.5, 0, .5)
	var d := Vector3(aim.x - position.x, 0, aim.z - position.z)
	if d.length() < 1.4:
		var walls: Array[Vector3i] = [nc + Vector3i.UP, nc]
		if nc.y > c.y:
			walls.append(c + Vector3i.UP * 2)
		for b in walls:
			if w.block(b) != World.AIR:
				_smash(g, b)
				break
	if _on_floor and _walled and nc.y > c.y and d.length() < 1.6:
		vel.y = 8.0
	if _stuck > 1.5:
		_smash(g, _ahead(d) + (Vector3i.UP if int(_stuck) % 2 == 0 else Vector3i.ZERO))
	elif _stuck < .3: # look a few cells ahead so paths are not staircase-shaped
		var far := n
		for i in 3:
			var nn := w.next_cell[far]
			if nn < 0 or World.cell_of(nn).y != nc.y or w.vox[nn] != World.AIR or w.vox[nn + World.LAYER] != World.AIR:
				break
			far = nn
		var fc := World.cell_of(far)
		d = Vector3(fc.x + .5 - position.x, 0, fc.z + .5 - position.z)
	return d.normalized() * SPEED[kind] if d.length() > .05 else Vector3.ZERO


## Climbers ignore the path: straight at the Box, up and over anything in the way.
func _climb(g: Game, flat: Vector3, dy: float) -> Vector3:
	if flat.length() < 1.2:
		if dy < -1.5 and _on_floor:
			_smash(g, Vector3i((position + Vector3.DOWN * .5).floor()))
		return flat * 2.0
	if _walled:
		vel.y = 2.8
		if _ceiled or _stuck > 8:
			_smash(g, Vector3i((position + Vector3.UP * (HEIGHT[kind] + .5)).floor()) if _ceiled else _ahead(flat))
	return flat.normalized() * SPEED[kind]


func _fly(g: Game, w: World, flat: Vector3) -> Vector3:
	var x := clampi(floori(position.x), 0, World.SX - 1)
	var z := clampi(floori(position.z), 0, World.SZ - 1)
	var diving := flat.length() < 7.0
	var alt := g.box_pos.y + .5 if diving else minf(w.top_y(x, z) + 5.0, World.SY - 2.0)
	if _stuck > .4:
		_smash(g, _ahead(flat))
	elif diving and absf(vel.y) < .2 and position.y > alt + 1.0:
		_smash(g, Vector3i((position + Vector3.DOWN * .5).floor()))
	var v := flat.normalized() * SPEED[kind]
	v.y = clampf((alt - position.y) * 2.0, -5, 5)
	return v
