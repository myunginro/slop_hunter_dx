class_name Enemy
extends Node3D
## The host simulates enemies. Clients only glide them toward the last snapshot.

enum { PLAIN, FINE_TUNED, OVERCLOCKED, OPEN_SOURCED }
const ELITE_NAMES: Array[String] = ["", "FINE-TUNED", "OVERCLOCKED", "OPEN-SOURCED"]
const ELITE_TINT: Array[Color] = [Color.WHITE, Color(1, .75, .1), Color(1, .1, .05), Color(.1, 1, .3)]
const HW := .35 # collision half width; big enemies still path like small ones
const GRAVITY := 24.0

var id := 0
var kind := Foes.WALKER
var foe: Dictionary
var tall := 1.5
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
var buried := false
var phased := false
var slow := 0.0 # seconds left
var burn := 0.0
var stun := 0.0
var hype := 0.0
var loot := 0 # scrap a Scam Caller is running off with

var _launched := 0.0
var _fuse := 0.0
var _special := 0.0 # per-kind timer
var _burn_tick := 0.0
var _tag: Label3D
var _tag_pct := 0
var _on_floor := false
var _walled := false
var _ceiled := false
var _stuck := 0.0
var _cooldown := 0.0
var _flash := 0.0
var _mesh: MeshInstance3D
var _mound: MeshInstance3D
var _shown := Vector3.ZERO # host: smoothed position, since the sim steps at 30 Hz


func setup(new_id: int, k: int, pos: Vector3, new_elite: int, level: int) -> void:
	id = new_id
	kind = k
	foe = Foes.LIST[k]
	tall = foe.h
	elite = new_elite
	power = 1.0 + level * .15
	max_hp = foe.hp
	if k != Foes.BOSS:
		max_hp = int(max_hp * (1.0 + level * .3) * (2.4 if elite == FINE_TUNED else 1.0) * (.6 if Game.inst.mod == Foes.M_SWARM else 1.0))
	hp = max_hp
	position = pos
	target = pos
	_shown = pos
	_special = randf_range(1, 3)
	buried = k == Foes.MINER
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Models.enemy(k)
	add_child(_mesh)
	_mesh.set_instance_shader_parameter("seed", float(id % 97))
	if k == Foes.MINER:
		_mound = MeshInstance3D.new()
		_mound.mesh = Models.tool(Player.BUILD + 2)
		_mound.scale = Vector3(3.5, 2.5, 3.5)
		add_child(_mound)
	if k == Foes.DEEPFAKE:
		var all: Array = Game.inst.names.values()
		var fake: String = all[id % all.size()] if not all.is_empty() else "Player"
		_label(fake.replace("a", "e").replace("P", "Pp"), Color.WHITE, 32, 2.1)
	if elite:
		_mesh.scale = Vector3.ONE * (1.35 if elite == FINE_TUNED else 1.1)
		_mesh.set_instance_shader_parameter("tint", ELITE_TINT[elite])
		_label(ELITE_NAMES[elite], ELITE_TINT[elite], 40, tall * _mesh.scale.y + .15)


func _label(text: String, color: Color, size: int, y: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color
	l.font_size = size
	l.outline_size = 12
	l.position.y = y
	add_child(l)
	return l


func aabb() -> AABB:
	var w := maxf(.45, foe.w)
	return AABB(position + Vector3(-w, 0, -w), Vector3(w * 2, tall + .1, w * 2))


func chest() -> Vector3:
	return position + Vector3.UP * tall * .55


func girth() -> float:
	return foe.w - .35


## Burrowed or phased: nothing can target it.
func hidden() -> bool:
	return buried or phased


func flash() -> void:
	_flash = 1.0


## Host: knockback grows with percent. Heavy hits send them flying.
func knock(v: Vector3) -> void:
	if hidden():
		return
	v = v * (1.0 + pct * .022) / foe.mass
	if v.length() > 1:
		vel = v
	if v.length() > 7:
		_launched = .5 + v.length() * .03


func status() -> int:
	return int(buried) + int(phased) * 2 + int(slow > 0) * 4 + int(burn > 0) * 8 + int(stun > 0) * 16


func set_status(s: int) -> void:
	buried = s & 1
	phased = s & 2
	slow = 1.0 if s & 4 else 0.0
	burn = 1.0 if s & 8 else 0.0
	stun = 1.0 if s & 16 else 0.0


func _process(dt: float) -> void:
	if (fusing or burn > 0) and _flash <= 0:
		_flash = 1.0 if fusing else .6
		if fusing:
			Sfx.at("fuse", position)
	if pct != _tag_pct:
		_tag_pct = pct
		if _tag == null:
			_tag = _label("", Color.WHITE, 72, tall + .5)
			_tag.outline_size = 20
		_tag.text = "%d%%" % pct
		_tag.modulate = Color.WHITE.lerp(Color("ff2a1a"), clampf(pct / 120.0, 0, 1))
	if _flash > 0:
		_flash = maxf(0, _flash - dt * 6)
		_mesh.set_instance_shader_parameter("flash", _flash)
	var t := Time.get_ticks_msec() * .001
	_mesh.position = Vector3.UP * absf(sin(t * 8 + id)) * .12
	if stun > 0: # dance or wobble
		_mesh.rotation.z = sin(t * 14 + id) * .3
	elif _mesh.rotation.z != 0:
		_mesh.rotation.z = 0
	if _mound:
		_mesh.visible = not buried
		_mound.visible = buried
	if kind == Foes.TUNNELER:
		_mesh.transparency = .75 if phased else 0.0
	if kind == Foes.ZERODAY:
		_mesh.scale = Vector3.ONE * clampf(.8 + (hp / 520.0 if Game.inst.hosting else hp / 255.0) * .4, .7, 2.2)
	if Game.inst.hosting:
		_shown = _shown.lerp(position, 1.0 - exp(-22.0 * dt))
		_mesh.position += basis.inverse() * (_shown - position)
	else:
		var f := 1.0 - exp(-14.0 * dt)
		position = position.lerp(target, f)
		rotation.y = lerp_angle(rotation.y, target_yaw, f)


# --- Host simulation ---------------------------------------------------------

func tick(dt: float, g: Game) -> void:
	var w := g.world
	_cooldown -= dt
	if kind == Foes.BOSS:
		_crush(dt, g)
		return
	if burn > 0:
		burn -= dt
		_burn_tick -= dt
		if _burn_tick <= 0:
			_burn_tick = .5
			g.hurt_enemy(self, 5)
			if hp <= 0:
				return
	if _launched > 0:
		_fly_through_air(dt, g)
		return
	stun -= dt
	slow -= dt
	hype -= dt
	_special -= dt
	if buried:
		_burrow(dt, g)
		return
	if phased:
		_phase(dt, g)
		return
	var flies: bool = kind == Foes.FLYER or kind == Foes.SPAM
	if not flies:
		var c := Vector3i((position + Vector3.UP * .3).floor())
		var b := w.block(c)
		if b > World.PAD and b < World.GEN:
			g.power.trap(World.idx(c.x, c.y, c.z), self, g)
			if hp <= 0:
				return
		elif _on_floor and w.block(c + Vector3i.DOWN) == World.PAD:
			knock(Vector3(vel.x, 0, vel.z).normalized() * -6 + Vector3.UP * 14)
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
	if fusing or stun > 0:
		pass
	elif flat.length() < 1.5 + girth() and absf(to_box.y) < 2.0 and loot == 0:
		g.scanners += 1
	else:
		want = _decide(g, w, flat, to_box.y)
	if want.length_squared() > .01:
		rotation.y = lerp_angle(rotation.y, atan2(-want.x, -want.z), minf(1, dt * 10))
	var pace := 1.0
	if elite == OVERCLOCKED:
		pace = 1.6
	if hype > 0:
		pace *= 1.35
	if slow > 0:
		pace *= .45
	if stun > 0:
		_cooldown = maxf(_cooldown, .2)
	vel.x = lerpf(vel.x, want.x * pace + push.x, minf(1, dt * 10))
	vel.z = lerpf(vel.z, want.z * pace + push.z, minf(1, dt * 10))
	if flies:
		vel.y = lerpf(vel.y, want.y, minf(1, dt * 5))
	elif not (_climbs() and _walled and want != Vector3.ZERO):
		vel.y -= GRAVITY * dt
	position = w.move_box(position, HW, minf(tall, 1.8), vel * dt)
	_on_floor = w.hit_floor
	_walled = w.hit_wall
	_ceiled = w.hit_ceil
	if w.hit_floor or w.hit_ceil:
		vel.y = 0
	_stuck = _stuck + dt if _walled else maxf(0, _stuck - dt * 2)
	if _cooldown <= 0:
		for p: Player in g.players.values():
			if p.alive and p.position.distance_squared_to(position) < 2.6 + girth() * 3:
				_touch(p, g)
				break


func _climbs() -> bool:
	return kind in [Foes.CLIMBER, Foes.SCRAPER, Foes.ZERODAY, Foes.DEEPFAKE, Foes.SCAMMER]


func _touch(p: Player, g: Game) -> void:
	_cooldown = .9
	if kind == Foes.BOMBER:
		_light_fuse()
		return
	g.hurt.rpc_id(p.peer, int(foe.hit * power))
	if kind == Foes.SCAMMER and loot == 0 and g.stash.scrap > 0:
		loot = mini(g.stash.scrap, 8)
		g.stash.scrap -= loot
		g.announce.rpc("A Scam Caller took %d scrap! Stop them!" % loot, "deny")


## Where each kind wants to go this moment.
func _decide(g: Game, w: World, flat: Vector3, dy: float) -> Vector3:
	match kind:
		Foes.CLIMBER:
			return _climb(g, flat, dy)
		Foes.FLYER:
			return _fly(g, w, flat, g.box_pos.y + .5, 7.0)
		Foes.SPAM:
			var p := _prey(g)
			if p and p.position.distance_to(position) < 14: # otherwise the Box is the bigger inbox
				return _fly(g, w, (p.position - position) * Vector3(1, 0, 1), p.position.y + 1.0, 14.0)
			return _fly(g, w, flat, g.box_pos.y + .5, 7.0)
		Foes.LEADER:
			var p := _prey(g)
			if p and p.position.distance_to(position) < 20 and g.world.raycast(chest(), (p.position + Vector3.UP - chest()).normalized(), chest().distance_to(p.position) - 1).is_empty():
				if _special <= 0:
					_special = 2.4
					var aim := p.position + Vector3.UP * 1.1 - chest()
					g.post.rpc(chest() + aim.normalized() * .6, aim.normalized() * 15, int(11 * power))
				return _walk(g, w) * .25
		Foes.SCAMMER:
			if loot > 0:
				if position.x < 4 or position.z < 4 or position.x > World.SX - 4 or position.z > World.SZ - 4:
					g.enemy_died.rpc(id) # got away with it
					return Vector3.ZERO
				return _climb(g, -flat, 0)
			var p := _prey(g)
			if p:
				return _climb(g, (p.position - position) * Vector3(1, 0, 1), 0)
		Foes.DEEPFAKE:
			var p := _prey(g)
			if p:
				return _climb(g, (p.position - position) * Vector3(1, 0, 1), 0)
		Foes.SCRAPER, Foes.ZERODAY:
			var m := _machine(g, kind == Foes.ZERODAY)
			if m >= 0:
				var to := g.power.centre(m) - position
				if to.length() < 1.9 + girth():
					if kind == Foes.ZERODAY and _special <= 0:
						_special = 1.5
						g.put_block.rpc(m, World.AIR)
						max_hp += 180
						hp += 180
						g.announce.rpc("The Zero-Day absorbed a machine!", "down")
					else:
						_smash(g, World.cell_of(m))
					return Vector3.ZERO
				return _climb(g, to * Vector3(1, 0, 1), to.y)
			return _climb(g, flat, dy)
		Foes.TUNNELER:
			if _special <= 0:
				phased = true
				_special = 2.0
			return _walk(g, w)
		Foes.TREB:
			if flat.length() < 32:
				if _special <= 0:
					_special = 5.0
					g.lob_gpu(chest() + Vector3.UP, power)
				return Vector3.ZERO
		Foes.INFLUENCER:
			if _special <= 0:
				_special = 1.0
				for e: Enemy in g.enemies.values():
					if e != self and e.position.distance_to(position) < 7:
						e.hp = mini(e.max_hp, e.hp + maxi(2, int(e.max_hp * .05)))
						e.hype = 1.3
						e.slow = 0
	return _walk(g, w)


func _prey(g: Game) -> Player:
	var best: Player = null
	var near := INF
	for p: Player in g.players.values():
		var d := p.position.distance_squared_to(position)
		if p.alive and d < near:
			near = d
			best = p
	return best


func _machine(g: Game, running: bool) -> int:
	var best := -1
	var near := INF
	for i: int in g.power.machines:
		var m: Dictionary = g.power.machines[i]
		if m.kind < World.GEN or (running and not (m.on and (m.info.use > 0 or m.info.loud > 0))):
			continue
		var d := g.power.centre(i).distance_squared_to(position)
		if d < near:
			near = d
			best = i
	return best


## Data Miners travel under everything until they are close, or hit a built floor.
func _burrow(dt: float, g: Game) -> void:
	var flat := (g.box_pos - position) * Vector3(1, 0, 1)
	position += flat.normalized() * foe.speed * dt
	position.y = g.world.ground(position.x, position.z)
	var c := Vector3i((position + Vector3.UP * .5).floor())
	for up in 3:
		var b := g.world.block(c + Vector3i.UP * up)
		if b > World.TRUNK and b <= World.RUIN and up == 0 and flat.length() < 6 or flat.length() < 3.6:
			buried = false
			while g.world.box_hits(position, HW, tall) and position.y < World.SY - 3:
				position.y += .5
			vel = Vector3.UP * 6
			g.boom.rpc(position, .8)
			return


## Quantum Tunnelers drift straight through walls, then have to be solid for a while.
func _phase(dt: float, g: Game) -> void:
	var flat := (g.box_pos - position) * Vector3(1, 0, 1)
	if flat.length() > 1:
		position += flat.normalized() * foe.speed * 1.5 * dt
	position.y = lerpf(position.y, g.world.ground(position.x, position.z), minf(1, dt * 5))
	if _special <= 0 and not g.world.box_hits(position, HW, 1.8):
		phased = false
		_special = 3.0
		vel = Vector3.ZERO


## The boss ignores walls: it walks straight at the Box and flattens what it touches.
func _crush(dt: float, g: Game) -> void:
	var to := (g.box_pos - position) * Vector3(1, 0, 1)
	if to.length() > 2.2:
		position += to.normalized() * foe.speed * dt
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
					g.damage_block(c + Vector3i(x, y, z), 110, kind)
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
	position = g.world.move_box(position, HW, minf(tall, 1.8), vel * dt)
	if g.world.hit_wall and speed > 8:
		vel = Vector3(-vel.x * .4, vel.y, -vel.z * .4)
		g.hurt_enemy(self, int(speed * 2), true)
	if g.world.hit_floor:
		vel = Vector3(vel.x * .8, 0, vel.z * .8)
		_launched = minf(_launched, .15)
		if fall < -11:
			g.hurt_enemy(self, int(-fall * 3), true)
	elif _launched <= 0 and kind != Foes.FLYER and kind != Foes.SPAM:
		_launched = .05 # stay ballistic until we land


func _smash(g: Game, c: Vector3i) -> void:
	if kind == Foes.BOMBER:
		_light_fuse()
	elif _cooldown <= 0:
		_cooldown = .8
		if g.world.block(c) == World.FIREWALL:
			burn = 3.0
		g.damage_block(c, int(foe.smash * power), kind)


func _ahead(dir: Vector3) -> Vector3i:
	# Snap to the dominant axis: after a wall hit we may be a hair short of the block.
	var d := Vector3(signf(dir.x), 0, 0) if absf(dir.x) > absf(dir.z) else Vector3(0, 0, signf(dir.z))
	return Vector3i((position + d * .8 + Vector3.UP * .5).floor())


func _solid(w: World, c: Vector3i) -> bool:
	return World.solid_of[w.block(c)] & World.FOR_SLOP != 0


func _walk(g: Game, w: World) -> Vector3:
	var c := Vector3i((position + Vector3.UP * .5).floor()) # slopes sit up to half a cell off the grid
	var n := -1
	for drop in 4: # mid-jump or mid-fall: use the ground below
		var below := c + Vector3i.DOWN * drop
		if World.inside(below):
			n = w.next_cell[World.idx(below.x, below.y, below.z)]
		if n >= 0:
			break
	if n < 0: # dug in somewhere odd: claw toward the Box
		return _climb(g, (g.box_pos - position) * Vector3(1, 0, 1), 0)
	var nc := World.cell_of(n)
	var d := Vector3(nc.x + .5 - position.x, 0, nc.z + .5 - position.z)
	if d.length() < 1.4:
		var walls: Array[Vector3i] = [nc + Vector3i.UP, nc]
		if nc.y > c.y:
			walls.append(c + Vector3i.UP * 2)
		for b in walls:
			if _solid(w, b):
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
	return d.normalized() * foe.speed if d.length() > .05 else Vector3.ZERO


## Straight at the target, up and over anything in the way. Firewalls are too hot to climb.
func _climb(g: Game, flat: Vector3, dy: float) -> Vector3:
	if flat.length() < 1.2 and dy != 0:
		if dy < -1.5 and _on_floor:
			_smash(g, Vector3i((position + Vector3.DOWN * .5).floor()))
		return flat * 2.0
	if _walled:
		var front := _ahead(flat)
		if g.world.block(front) == World.FIREWALL or g.world.block(front + Vector3i.UP) == World.FIREWALL:
			_smash(g, front if g.world.block(front) == World.FIREWALL else front + Vector3i.UP)
			vel.y = minf(vel.y, 0)
		else:
			vel.y = 2.8 if kind != Foes.ZERODAY else 1.8
			if _ceiled or _stuck > 8:
				_smash(g, Vector3i((position + Vector3.UP * (tall + .5)).floor()) if _ceiled else front)
	return flat.normalized() * foe.speed


func _fly(g: Game, w: World, flat: Vector3, floor_y: float, dive: float) -> Vector3:
	var x := clampi(floori(position.x), 0, World.SX - 1)
	var z := clampi(floori(position.z), 0, World.SZ - 1)
	var diving := flat.length() < dive
	var alt := floor_y if diving else minf(w.top_y(x, z) + 5.0, World.SY - 2.0)
	if _stuck > .4:
		_smash(g, _ahead(flat))
	elif diving and absf(vel.y) < .2 and position.y > alt + 1.0:
		_smash(g, Vector3i((position + Vector3.DOWN * .5).floor()))
	var v: Vector3 = flat.normalized() * foe.speed
	v.y = clampf((alt - position.y) * 2.0, -5, 5)
	return v
