class_name Enemy
extends Node3D
## The host simulates enemies. Clients only glide them toward the last snapshot.

enum { BOOKS, HUNT, RAID, LOOSE } # goals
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
var goal := BOOKS
var prey: Player # who we are after while hunting
var mark := -1 # machine cell while raiding, or prop id of loose books
var carrying := false # has a box of books and is running with it
var anger := 0.0 # grows when a player hurts us, fades over time
var grudge := 0 # who did it
var sore := -1 # the turret that shot us last
var sore_t := 0.0
var mettle := 1.0 # individuals differ: brave ones fight, timid ones stick to stealing
var docked := false # Scaling Tower: parked at a wall, unloading
var lure := Vector3.ZERO # a docked tower calling us over
var lure_t := 0.0
var hopped := false # one tower ride each
var loot := 0 # scrap a Scam Caller is running off with

var _built := 0.0 # siege works: percent built, as a float
var _dt := 0.0
var _soft := false # jumped on purpose, so landing does not hurt
var _think_t := 0.0
var _hunt_t := 0.0 # since we last landed a hit
var _bored_of := 0 # gave up on this player for a while
var _bored_t := 0.0
var _grab_t := 0.0
var _wind := 0.0 # winding up a swing
var _victim: Player
var _armful: MeshInstance3D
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
	_think_t = randf()
	mettle = randf_range(.6, 1.5)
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
	if hidden() or foe.siege:
		return
	v = v * (1.0 + pct * .022) / foe.mass
	if v.length() > 1:
		vel = v
	if v.length() > 7:
		_launched = .5 + v.length() * .03


## Percent makes ordinary slop fly farther. Siege works use the number for how built they are.
func add_pct(n: int) -> void:
	if kind != Foes.BOSS and not foe.siege:
		pct = mini(pct + n, 250)


func status() -> int:
	return int(buried) + int(phased) * 2 + int(slow > 0) * 4 + int(burn > 0) * 8 + int(stun > 0) * 16 + int(carrying) * 32 + int(_wind > 0) * 64


func set_status(s: int) -> void:
	buried = s & 1
	phased = s & 2
	slow = 1.0 if s & 4 else 0.0
	burn = 1.0 if s & 8 else 0.0
	stun = 1.0 if s & 16 else 0.0
	carrying = s & 32
	_wind = 1.0 if s & 64 else 0.0


func _process(dt: float) -> void:
	if (fusing or burn > 0) and _flash <= 0:
		_flash = 1.0 if fusing else .6
		if fusing:
			Sfx.at("fuse", position)
	if foe.siege:
		_show_work(dt)
		return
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
	# Rear back, then snap forward: you can see a hit coming.
	_mesh.rotation.x = lerpf(_mesh.rotation.x, .55 if _wind > 0 else 0.0, 1.0 - exp((-12.0 if _wind > 0 else -28.0) * dt))
	if carrying and _armful == null:
		_armful = MeshInstance3D.new()
		_armful.mesh = Models.book_box()
		_armful.position.y = tall + .1
		add_child(_armful)
	if _armful:
		_armful.visible = carrying
		_armful.rotation.z = sin(t * 11 + id) * .12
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


## Siege works rise out of the ground as they are built, with a label you can find from your fort.
func _show_work(dt: float) -> void:
	_flash = maxf(0, _flash - dt * 6)
	_mesh.set_instance_shader_parameter("flash", _flash)
	_mesh.scale = Vector3(1, .25 + .75 * minf(pct, 100) / 100.0, 1)
	if _tag == null:
		_tag = _label("", Color("ffcf6a"), 64, tall + 1.0)
		_tag.no_depth_test = true
		_tag.pixel_size = .006
	var health := 100.0 * hp / (max_hp if Game.inst.hosting else 255)
	_tag.text = "%s\n%s" % [foe.name, "under construction %d%%" % pct if pct < 100 else "%d%%" % ceili(health)]
	_tag.modulate = Color("ffcf6a") if pct < 100 else Color("ff6a4a")
	if Game.inst.hosting:
		_shown = _shown.lerp(position, 1.0 - exp(-22.0 * dt))
		_mesh.position = basis.inverse() * (_shown - position)
	else:
		position = position.lerp(target, 1.0 - exp(-14.0 * dt))
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-14.0 * dt))


# --- Host simulation ---------------------------------------------------------

func tick(dt: float, g: Game) -> void:
	var w := g.world
	_cooldown -= dt
	_dt = dt
	lure_t -= dt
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
	if foe.siege:
		slow -= dt
		_work(dt, g)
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
	anger = maxf(0, anger - dt * .2)
	sore_t -= dt
	_bored_t -= dt
	_think_t -= dt
	if _think_t <= 0:
		_think(g)
	var to_box := g.box_pos - position
	var flat := Vector3(to_box.x, 0, to_box.z)
	var want := Vector3.ZERO
	if fusing or stun > 0:
		pass
	elif goal == BOOKS and not carrying and loot == 0 and flat.length() < 1.7 + girth() and absf(to_box.y) < 2.5:
		_at_tower(dt, g)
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
	if carrying:
		pace *= .8
	if _wind > 0:
		pace *= .25
	if stun > 0:
		_wind = 0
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
	if _wind > 0:
		_wind -= dt
		if _wind <= 0:
			_cooldown = 1.0
			if is_instance_valid(_victim) and _victim.alive and _victim.position.distance_squared_to(position) < 4.6 + girth() * 4:
				_touch(_victim, g)
	elif _cooldown <= 0 and not carrying:
		for p: Player in g.players.values():
			if p.alive and p.position.distance_squared_to(position) < 2.8 + girth() * 3:
				_victim = p
				_wind = .34
				break


func _climbs() -> bool:
	return carrying or kind in [Foes.CLIMBER, Foes.SCRAPER, Foes.ZERODAY, Foes.DEEPFAKE, Foes.SCAMMER, Foes.ENGINEER]


func _touch(p: Player, g: Game) -> void:
	_hunt_t = 0
	if kind == Foes.BOMBER:
		_light_fuse()
		return
	g.hurt.rpc_id(p.peer, int(foe.hit * power), position)
	if kind == Foes.SCAMMER and loot == 0 and g.stash.scrap > 0:
		loot = mini(g.stash.scrap, 8)
		g.stash.scrap -= loot
		g.announce.rpc("A Scam Caller took %d scrap! Stop them!" % loot, "deny")


# --- Minds -------------------------------------------------------------------

## A player hurt us. Nobody else's business, but we will remember.
func provoke(p: Player, dmg: int) -> void:
	if p == null or foe.siege:
		return
	grudge = p.peer
	anger = minf(2.0, anger + .45 + 1.2 * dmg / max_hp)
	if _bored_of == p.peer and p.position.distance_to(position) < 8:
		_bored_t = 0
	_think_t = minf(_think_t, .15)


## A turret hurt us.
func blame(i: int) -> void:
	sore = i
	sore_t = 6.0


## Roughly once a second: weigh up the books, each player and the machines, and go for whatever looks best.
func _think(g: Game) -> void:
	_think_t = randf_range(.7, 1.2)
	if carrying:
		return
	var before := prey
	var was := goal
	goal = BOOKS
	prey = null
	var home := position.distance_to(g.box_pos)
	var best: float = foe.books
	if g.books <= 0 or (not foe.grabs and home < 3):
		best = .1 # nothing for us there
	else:
		best += (.5 if home < 7 else 0.0) + (.35 if g.unguarded else 0.0)
	if foe.fort > 1 and _machine(g, kind == Foes.ZERODAY) >= 0:
		best = maxf(best, foe.fort)
	if foe.grabs: # someone dropped a box
		for id: int in g.loose:
			var d: float = g.props[id].node.position.distance_to(position)
			var s: float = foe.books + .6 - d / 25.0 if g.books > 0 else 1.5 - d / 100.0
			if s > best:
				best = s
				goal = LOOSE
				mark = id
	if sore_t > 0 and g.power.machines.has(sore) and foe.fort * mettle * 2.2 > best:
		best = foe.fort * mettle * 2.2
		goal = RAID
		mark = sore
	for p: Player in g.players.values():
		if not p.alive or (p.peer == _bored_of and _bored_t > 0) or foe.hate <= 0:
			continue
		var mad := anger if p.peer == grudge else 0.0
		var reach: float = (foe.sight if best > .2 else 45.0) * (1.0 + mad * 1.3)
		var d := p.position.distance_to(position)
		if d > reach:
			continue
		var s: float = foe.hate * mettle * (1.25 - d / reach) + mad * 1.3
		s -= maxf(0, g.hunters.get(p.peer, 0) - 5) * .2 # enough of us on them already
		if p == before:
			s += .2
		if g.carried.get(p.peer, 0) > 0: # they have our books!
			s += .8
		if s > best:
			best = s
			goal = HUNT
			prey = p
	if goal != was or prey != before:
		_hunt_t = 0


## Go after the player. Give up if we cannot seem to reach them.
func _hunt(g: Game, w: World) -> Vector3:
	_hunt_t += _dt
	if _hunt_t > 5.0 * maxf(1, foe.hate * .8): # deepfakes are patient
		_bored_of = prey.peer
		_bored_t = 9
		anger = 0
		_think(g)
		return Vector3.ZERO
	var to := (prey.position - position) * Vector3(1, 0, 1)
	if kind == Foes.FLYER or kind == Foes.SPAM:
		return _fly(g, w, to, prey.position.y + 1.0, 14.0)
	if to.length() < 1.1 + girth():
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1, _dt * 10))
		return Vector3.ZERO
	return _toward(g, to)


func _raid(g: Game) -> Vector3:
	_hunt_t += _dt
	if not g.power.machines.has(mark) or _hunt_t > 9:
		sore_t = 0
		_think(g)
		return Vector3.ZERO
	var to := g.power.centre(mark) - position
	if to.length() < 1.9 + girth():
		_smash(g, World.cell_of(mark))
		return Vector3.ZERO
	return _toward(g, to * Vector3(1, 0, 1))


func _fetch(g: Game, w: World) -> Vector3:
	if not g.loose.has(mark):
		_think(g)
		return Vector3.ZERO
	var to: Vector3 = g.props[mark].node.position - position
	if Vector2(to.x, to.z).length() < 1.3 and absf(to.y) < 2.5:
		g.steal_loose(self, mark)
		return Vector3.ZERO
	if kind == Foes.FLYER:
		return _fly(g, w, to * Vector3(1, 0, 1), g.props[mark].node.position.y + .5, 9.0)
	return _toward(g, to * Vector3(1, 0, 1))


## Reached the tower: get an armful and run, or cause trouble.
func _at_tower(dt: float, g: Game) -> void:
	if kind == Foes.BOMBER:
		_light_fuse()
	elif foe.grabs and g.books > 0:
		_grab_t += dt
		if _grab_t > 1.0:
			_grab_t = 0
			g.steal(self)


## Run for the horizon, bending away from players.
func _escape(g: Game, w: World) -> Vector3:
	var out := (position - g.box_pos) * Vector3(1, 0, 1)
	if out.length() > Game.GETAWAY:
		g.books_gone(self)
		return Vector3.ZERO
	out = out.normalized() if out.length() > .3 else Vector3.RIGHT.rotated(Vector3.UP, id)
	var p := _prey(g)
	if p and p.position.distance_to(position) < 10:
		out = (out + ((position - p.position) * Vector3(1, 0, 1)).normalized() * .7).normalized()
	if kind == Foes.FLYER:
		return _fly(g, w, out * 50, position.y, 0)
	return _climb(g, out * 50, 0)


## Straight at something: climbers climb, the rest hop over ledges and break what is in the way.
func _toward(g: Game, to: Vector3) -> Vector3:
	if _climbs():
		return _climb(g, to, 0)
	if _walled:
		if _stuck > .7:
			_smash(g, _ahead(to) + (Vector3i.UP if int(_stuck * 2) % 2 == 0 else Vector3i.ZERO))
		if _on_floor:
			vel.y = 8.0
	return to.normalized() * foe.speed


## Where each kind wants to go this moment.
func _decide(g: Game, w: World, flat: Vector3, dy: float) -> Vector3:
	if carrying:
		return _escape(g, w)
	if loot == 0 and kind != Foes.LEADER and (kind != Foes.ENGINEER or anger > .2):
		if goal == HUNT and is_instance_valid(prey) and prey.alive:
			return _hunt(g, w)
		if goal == RAID:
			return _raid(g)
		if goal == LOOSE:
			return _fetch(g, w)
	match kind:
		Foes.CLIMBER:
			return _climb(g, flat, dy)
		Foes.FLYER:
			return _fly(g, w, flat, g.box_pos.y + .5, 7.0)
		Foes.SPAM:
			return _fly(g, w, flat, g.box_pos.y + .5, 7.0)
		Foes.LEADER:
			var p := _prey(g)
			if p and p.position.distance_to(position) < 20 and g.world.raycast(chest(), (p.position + Vector3.UP - chest()).normalized(), chest().distance_to(p.position) - 1).is_empty():
				if _special <= 0:
					_special = 2.4
					var aim := p.position + Vector3.UP * 1.1 - chest()
					g.post.rpc(chest() + aim.normalized() * .6, aim.normalized() * 15, int(11 * power))
				return _walk(g, w) * .25
		Foes.ENGINEER:
			return _engineer(g, w)
		Foes.SCAMMER:
			if loot > 0:
				if flat.length() > Game.GETAWAY:
					g.enemy_died.rpc(id) # got away with it
					return Vector3.ZERO
				return _climb(g, -flat, 0)
			return _climb(g, flat, dy)
		Foes.DEEPFAKE:
			return _climb(g, flat, dy)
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
			var fan := _prey(g)
			if _special <= 0:
				_special = 1.0
				for e: Enemy in g.enemies.values():
					if e != self and not e.foe.siege and e.position.distance_to(position) < 7:
						e.hp = mini(e.max_hp, e.hp + maxi(2, int(e.max_hp * .05)))
						e.hype = 1.3
						e.slow = 0
			if fan and fan.position.distance_to(position) < 8: # too famous to fight
				return _toward(g, (position - fan.position) * Vector3(1, 0, 1))
	return _walk(g, w)


# --- Siege works --------------------------------------------------------------

## Help with the nearest job, break new ground, or join the assault once there is nothing left to build.
func _engineer(g: Game, w: World) -> Vector3:
	var job: Enemy = null
	var near := INF
	for e: Enemy in g.enemies.values():
		if e.foe.siege and (e.pct < 100 or e.hp < e.max_hp):
			var d := e.position.distance_to(position)
			if d < near:
				near = d
				job = e
	var to: Vector3
	if job:
		to = (job.position - position) * Vector3(1, 0, 1)
		if to.length() < 2.4 + job.girth():
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1, _dt * 10))
			job.build(3.5 * _dt, g)
			return Vector3.ZERO
	else:
		var site := g.siege_site()
		if site == Vector3.INF:
			return _walk(g, w)
		to = (site - position) * Vector3(1, 0, 1)
		if to.length() < 1.8:
			g.break_ground()
			return Vector3.ZERO
	return _climb(g, to, 0)


func start_work(toward: Vector3) -> void:
	hp = int(max_hp * .25)
	rotation.y = atan2(position.x - toward.x, position.z - toward.z)


## Construction adds health as it goes. Finished works get repaired instead.
func build(percent: float, g: Game) -> void:
	_built += percent
	if pct < 100:
		var now := mini(100, int(_built))
		hp = mini(max_hp, hp + ceili((now - pct) * max_hp * .0075))
		pct = now
		if pct >= 100:
			_special = 3.0
			g.announce.rpc("%s IS READY" % foe.name, "alarm")
	elif _built > 101:
		_built -= 1
		hp = mini(max_hp, hp + ceili(max_hp * .006))


func _work(dt: float, g: Game) -> void:
	_special -= dt
	if pct < 100:
		return
	if kind == Foes.TOWER:
		_roll(dt, g)
	elif _special <= 0:
		if kind == Foes.CANNON:
			_special = 5.5
			flash()
			g.shell_fort(self)
		else:
			_special = 7.0
			if g.enemies.size() < Game.HORDE * .6:
				var out := -basis.z
				g._make_enemy(g._take_id(), [Foes.WALKER, Foes.WALKER, Foes.SPAM].pick_random(), position + out * 2.0 + Vector3.UP * .5, 0, g.tier())


## The tower rolls at the Box until it meets a wall. A wide enough drop or bank stops it.
func _roll(dt: float, g: Game) -> void:
	var to := (g.box_pos - position) * Vector3(1, 0, 1)
	var dir := to.normalized()
	docked = to.length() < 4.5 or _wall_ahead(g.world, dir)
	if docked:
		if _special <= 0:
			_special = .45
			_unload(g, dir, to.length())
		return
	for turn: float in [0.0, .6, -.6, 1.2, -1.2]:
		var d := dir.rotated(Vector3.UP, turn)
		var rise := _floor_near(g.world, position + d * 1.3) - position.y
		if absf(rise) > 1.25:
			continue
		if _cooldown <= 0: # flatten trees and ruins
			_cooldown = .5
			for y in 5:
				for side in range(-1, 2):
					var c := Vector3i((position + d * 1.5 + d.cross(Vector3.UP) * side + Vector3.UP * (y + .5)).floor())
					if g.world.block(c) in [World.TRUNK, World.RUIN]:
						g.damage_block(c, 200, kind)
		position += d * foe.speed * (.45 if slow > 0 else 1.0) * dt
		position.y = lerpf(position.y, _floor_near(g.world, position), minf(1, dt * 5))
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1, dt * 2))
		return


## Ground height near our own level, ignoring trees and anything built.
func _floor_near(w: World, p: Vector3) -> float:
	for i in 24:
		var at := Vector3(p.x, position.y + 2.5 - i * .25, p.z)
		if w.density(at) >= World.SOLID_D:
			return at.y
	return -99.0


func _wall_ahead(w: World, dir: Vector3) -> bool:
	for reach: float in [1.4, 2.2]:
		for y in 3:
			var b := w.block(Vector3i((position + dir * reach + Vector3.UP * (y + .5)).floor()))
			if b > World.TRUNK and b != World.RUIN and World.solid_of[b] & World.FOR_SLOP:
				return true
	return false


## Call ground slop over, and throw whoever has arrived across the wall.
func _unload(g: Game, dir: Vector3, to_box: float) -> void:
	var rider: Enemy = null
	for e: Enemy in g.enemies.values():
		if e.hopped or e.foe.mass > 2 or e.hidden() or e.kind in [Foes.FLYER, Foes.SPAM, Foes.ENGINEER]:
			continue
		var d := Vector2(e.position.x - position.x, e.position.z - position.z).length()
		if d < 2.6:
			rider = e
		elif d < 15 and (e.position - g.box_pos).length() > to_box - 1:
			e.lure = position
			e.lure_t = 1.0
	if rider:
		rider.hopped = true
		rider._soft = true
		rider._launched = .05
		rider.position = position + Vector3.UP * (tall - .2) + dir * .6
		rider.vel = dir * 7.5 + Vector3.UP * 4.0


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
		_special -= dt
		if _special <= 0:
			_special = 2.5
			g.swallow()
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
			g.hurt.rpc_id(p.peer, 22, position)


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
	if g.world.hit_wall and speed > 8 and not _soft:
		vel = Vector3(-vel.x * .4, vel.y, -vel.z * .4)
		g.hurt_enemy(self, int(speed * 2), true)
	if g.world.hit_floor:
		vel = Vector3(vel.x * .8, 0, vel.z * .8)
		_launched = minf(_launched, .15)
		if fall < -11 and not _soft:
			g.hurt_enemy(self, int(-fall * 3), true)
		_soft = false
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
	if lure_t > 0 and not hopped:
		if _stuck > 2:
			hopped = true # cannot get there, so go back to the usual way in
		return ((lure - position) * Vector3(1, 0, 1)).normalized() * foe.speed
	var c := Vector3i((position + Vector3.UP * .5).floor()) # slopes sit up to half a cell off the grid
	var n := -1
	for drop in 4: # mid-jump or mid-fall: use the ground below
		var below := c + Vector3i.DOWN * drop
		if World.inside(below):
			n = w.next_cell[World.idx(below.x, below.y, below.z)]
		if n >= 0:
			break
	if n < 0: # dug in somewhere odd: claw toward the Box
		return _toward(g, (g.box_pos - position) * Vector3(1, 0, 1))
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
