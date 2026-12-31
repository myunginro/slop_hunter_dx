class_name Enemy
extends Node3D
## The host simulates enemies. Clients only glide them toward the last snapshot.

enum { WALKER, CLIMBER, FLYER, BOMBER, BOSS }
enum { PLAIN, FINE_TUNED, OVERCLOCKED, OPEN_SOURCED }
const ELITE_NAMES: Array[String] = ["", "FINE-TUNED", "OVERCLOCKED", "OPEN-SOURCED"]
const ELITE_TINT: Array[Color] = [Color.WHITE, Color(1, .75, .1), Color(1, .1, .05), Color(.1, 1, .3)]
const NAMES: Array[String] = ["SLOPLINGS", "LADDER CLIMBERS", "DELIVERY CHERUBS", "BURN-RATE STARTUPS", "THE HYPERSCALER"]
const MAX_HP: Array[int] = [45, 60, 35, 55, 4200]
const SPEED: Array[float] = [4.2, 3.6, 5.0, 5.4, 1.1]
const HEIGHT: Array[float] = [1.5, 1.8, 1.1, 1.5, 6.5]
const HW := .35
const GRAVITY := 24.0

var id := 0
var kind := WALKER
var hp := 45
var max_hp := 45
var elite := PLAIN
var power := 1.0 # damage multiplier from the AI's current stage
var vel := Vector3.ZERO
var push := Vector3.ZERO # separation from the crowd, set by the host each tick
var target := Vector3.ZERO # clients: latest networked position
var target_yaw := 0.0
var seen := 0 # clients: time of the last snapshot that included us

var pct := 0 # platform-fighter damage: more percent, more knockback
var fusing := false

var _launched := 0.0
var _fuse := 0.0
var _tag: Label3D
var _tag_pct := 0
var _on_floor := false
var _walled := false
var _ceiled := false
var _stuck := 0.0
var _cooldown := 0.0
var _flash := 0.0
var _mesh: MeshInstance3D
var _shown := Vector3.ZERO # host: smoothed position, since the sim steps at 30 Hz


func setup(new_id: int, k: int, pos: Vector3, new_elite: int, level: int) -> void:
	id = new_id
	kind = k
	elite = new_elite
	power = 1.0 + level * .15
	max_hp = MAX_HP[k]
	if k != BOSS:
		max_hp = int(max_hp * (1.0 + level * .3) * (2.4 if elite == FINE_TUNED else 1.0))
	hp = max_hp
	position = pos
	target = pos
	_shown = pos
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Models.enemy(k)
	add_child(_mesh)
	_mesh.set_instance_shader_parameter("seed", float(id % 97))
	if elite:
		_mesh.scale = Vector3.ONE * (1.35 if elite == FINE_TUNED else 1.1)
		_mesh.set_instance_shader_parameter("tint", ELITE_TINT[elite])
		var label := Label3D.new()
		label.text = ELITE_NAMES[elite]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = ELITE_TINT[elite]
		label.font_size = 40
		label.outline_size = 12
		label.position.y = HEIGHT[k] * _mesh.scale.y + .15
		add_child(label)


func aabb() -> AABB:
	if kind == BOSS:
		return AABB(position + Vector3(-2, 0, -2), Vector3(4, HEIGHT[BOSS], 4))
	return AABB(position + Vector3(-.45, 0, -.45), Vector3(.9, HEIGHT[kind] + .1, .9))


func flash() -> void:
	_flash = 1.0


## Host: knockback grows with percent. Heavy hits send them flying.
func knock(v: Vector3) -> void:
	vel = v * (1.0 + pct * .022)
	if vel.length() > 7:
		_launched = .5 + vel.length() * .03


func _process(dt: float) -> void:
	if fusing and _flash <= 0:
		_flash = 1.0
		Sfx.at("fuse", position)
	if pct != _tag_pct:
		_tag_pct = pct
		if _tag == null:
			_tag = Label3D.new()
			_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_tag.font_size = 72
			_tag.outline_size = 20
			_tag.pixel_size = .006
			_tag.position.y = HEIGHT[kind] + .5
			add_child(_tag)
		_tag.text = "%d%%" % pct
		_tag.modulate = Color.WHITE.lerp(Color("ff2a1a"), clampf(pct / 120.0, 0, 1))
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
	if kind == BOSS:
		_crush(dt, g)
		return
	if _launched > 0:
		_fly_through_air(dt, g)
		return
	if fusing:
		_fuse -= dt
		if _fuse <= 0:
			g.explode(position + Vector3.UP * .6, 2.8, 420)
			g.hurt_enemy(self, 999)
			return
	var to_box := g.box_pos - position
	var flat := Vector3(to_box.x, 0, to_box.z)
	var want := Vector3.ZERO
	if fusing:
		pass # stand there and tick
	elif flat.length() < 1.5 and absf(to_box.y) < 2.0:
		g.scanners += 1
	else:
		match kind:
			WALKER, BOMBER: want = _walk(g, w)
			CLIMBER: want = _climb(g, flat, to_box.y)
			FLYER: want = _fly(g, w, flat)
	if want.length_squared() > .01:
		rotation.y = lerp_angle(rotation.y, atan2(-want.x, -want.z), minf(1, dt * 10))
	if elite == OVERCLOCKED:
		want *= Vector3(1.6, 1, 1.6)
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
				if kind == BOMBER:
					_light_fuse()
				else:
					g.hurt.rpc_id(p.peer, int(8 * power))
				break


## The boss ignores walls: it walks straight at the Box and flattens what it touches.
func _crush(dt: float, g: Game) -> void:
	var to := (g.box_pos - position) * Vector3(1, 0, 1)
	if to.length() > 2.2:
		position += to.normalized() * SPEED[BOSS] * dt
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), dt * 2)
	else:
		g.scanners += 4
	position.y = lerpf(position.y, g.world.ground(position.x, position.z), minf(1, dt * 3))
	if _cooldown > 0:
		return
	_cooldown = .6
	var c := Vector3i(position.floor())
	for y in range(-1, 7):
		for z in range(-3, 4):
			for x in range(-3, 4):
				if x * x + z * z < 9 and g.world.block(c + Vector3i(x, y, z)) >= World.TRUNK:
					g.damage_block(c + Vector3i(x, y, z), 110, BOSS)
	for p: Player in g.players.values():
		if p.alive and Vector2(p.position.x - position.x, p.position.z - position.z).length() < 3.2 and p.position.y < position.y + 6:
			g.hurt.rpc_id(p.peer, 22)


func _light_fuse() -> void:
	if not fusing:
		fusing = true
		_fuse = .9


func _fly_through_air(dt: float, g: Game) -> void:
	_launched -= dt
	vel.y -= GRAVITY * .8 * dt
	var speed := Vector2(vel.x, vel.z).length()
	var fall := vel.y
	position = g.world.move_box(position, HW, HEIGHT[kind], vel * dt)
	if g.world.hit_wall and speed > 8:
		vel = Vector3(-vel.x * .4, vel.y, -vel.z * .4)
		g.hurt_enemy(self, int(speed * 2))
	if g.world.hit_floor:
		vel = Vector3(vel.x * .8, 0, vel.z * .8)
		_launched = minf(_launched, .15)
		if fall < -11:
			g.hurt_enemy(self, int(-fall * 3))
	elif _launched <= 0 and kind != FLYER:
		_launched = .05 # stay ballistic until we land


func _smash(g: Game, c: Vector3i) -> void:
	if kind == BOMBER:
		_light_fuse()
	elif _cooldown <= 0:
		_cooldown = .8
		g.damage_block(c, int(14 * power), kind)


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
