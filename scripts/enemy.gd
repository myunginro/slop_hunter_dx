class_name Enemy
extends Node3D
## The host simulates enemies. Clients only glide them toward the last snapshot.

enum { BOOKS, HUNT, RAID, LOOSE, ROVE } # goals
enum { PLAIN, FINE_TUNED, OVERCLOCKED, OPEN_SOURCED }
const ELITE_NAMES: Array[String] = ["", "FINE-TUNED", "OVERCLOCKED", "OPEN-SOURCED"]
const ELITE_TINT: Array[Color] = [Color.WHITE, Color(1, .75, .1), Color(1, .1, .05), Color(.1, 1, .3)]
const HW := .35 # collision half width; big enemies still path like small ones
const GRAVITY := 24.0
const HumanAvatar := preload("res://scripts/human_avatar.gd")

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
var snare := 0.0 # held by vines: cannot move, can still hit
var cloaked := false
var backer := 0 # id of the Titan that funded us
var billed := 0 # Token Costs: scrap to refund
var goal := BOOKS
var prey: Player # who we are after while hunting
var mark := -1 # machine cell while raiding, or prop id of loose books
var carrying := false # has something from the pile and is running with it
var cargo := 0 # what: a prop kind
var band := -1 # which Horde zone we roam, or -1 if we are after the base
var sly := false # goes around what turrets can see
var stage := 0 # a rack: 0 coming, 1 hovering, 2 leaving
var spot := Vector3.ZERO # where a rack hovers
var linger := 0.0
var hold := {} # a rack: prop kind -> how many were stolen into it
var anger := 0.0 # grows when a player hurts us, fades over time
var grudge := 0 # who did it
var sore := -1 # the turret that shot us last
var sore_t := 0.0
var taunt := 0.0 # seconds left of hating one player above all else
var taunter: Player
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
var _rage: Label3D
var _tag_pct := 0
var _on_floor := false
var _walled := false
var _ceiled := false
var _stuck := 0.0
var _cooldown := 0.0
var _flash := 0.0
var _ghostly := false
var _seen_t := 0.0 # Spyware: revealed for this long
var _walk_to := Vector3.INF # the next stop on a stroll
var _ran := false # a Pen Tester goes home for repairs once
var _act_t := 5.0 # the CEO's next move
var _act := 0
var _dash := 0.0
var _mesh: MeshInstance3D
var avatar: HumanAvatar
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
	if not foe.boss:
		max_hp = int(max_hp * (1.0 + level * .3) * (2.4 if elite == FINE_TUNED else 1.0) * (.6 if Game.inst.mod == Foes.M_SWARM else 1.0))
	hp = max_hp
	position = pos
	target = pos
	_shown = pos
	_special = randf_range(1, 3)
	_think_t = randf()
	mettle = randf_range(.6, 1.5)
	buried = k == Foes.MINER
	sly = k in [Foes.SWIPER, Foes.PENTEST]
	if foe.rack: # its own weather
		var glow := OmniLight3D.new()
		glow.light_color = Color("5ae0ff")
		glow.light_energy = 3.0
		glow.omni_range = 24
		glow.position = Vector3(0, -1.5, 0)
		add_child(glow)
	_mesh = MeshInstance3D.new()
	add_child(_mesh)
	var clothing := HumanAvatar.enemy_clothing(k)
	if clothing.a > 0.0:
		avatar = HumanAvatar.new()
		_mesh.add_child(avatar)
		avatar.setup(clothing, k)
		avatar.scale = Vector3.ONE * (tall / 1.75)
	else:
		_mesh.mesh = Models.enemy(k)
	_model_parameter("seed", float(id % 97))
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
		_model_parameter("tint", ELITE_TINT[elite])
		_label(ELITE_NAMES[elite], ELITE_TINT[elite], 40, tall * _mesh.scale.y + .15)


func _model_parameter(key: StringName, value: Variant) -> void:
	if avatar:
		avatar.parameter(key, value)
	else:
		_mesh.set_instance_shader_parameter(key, value)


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


## Flush with somebody else's cash.
func show_funding() -> void:
	_mesh.scale *= 1.25
	_model_parameter("tint", Color(.3, 1, .45))
	_label("SEED ROUND", Color(.4, 1, .5), 36, tall * 1.3 + .3)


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
	if hidden() or foe.siege or foe.rack:
		return
	v = v * (1.0 + pct * .022) / foe.mass
	if v.length() > 1:
		vel = v
	if v.length() > 7:
		_launched = .5 + v.length() * .03


## Percent makes ordinary slop fly farther. Siege works use the number for how built they are.
func add_pct(n: int) -> void:
	if not foe.boss and not foe.siege and not foe.rack:
		pct = mini(pct + n, 250)


func status() -> int:
	return int(buried) + int(phased) * 2 + int(slow > 0) * 4 + int(burn > 0) * 8 + int(stun > 0) * 16 + int(carrying) * 32 + int(_wind > 0) * 64 + int(cloaked) * 128


func set_status(s: int) -> void:
	buried = s & 1
	phased = s & 2
	slow = 1.0 if s & 4 else 0.0
	burn = 1.0 if s & 8 else 0.0
	stun = 1.0 if s & 16 else 0.0
	carrying = s & 32
	_wind = 1.0 if s & 64 else 0.0
	cloaked = s & 128


func _process(dt: float) -> void:
	if (fusing or burn > 0) and _flash <= 0:
		_flash = 1.0 if fusing else .6
		if fusing:
			Sfx.at("fuse", position)
	if foe.siege:
		_show_work(dt)
		return
	if cloaked != _ghostly:
		_ghostly = cloaked
		_mesh.material_override = Models.ghost_mat() if cloaked else null
	if pct != _tag_pct:
		_tag_pct = pct
		if _tag == null:
			_tag = _label("", Color.WHITE, 72, tall + .5)
			_tag.outline_size = 20
		_tag.text = "%d%%" % pct
		_tag.modulate = Color.WHITE.lerp(Color("ff2a1a"), clampf(pct / 120.0, 0, 1))
	if _flash > 0:
		_flash = maxf(0, _flash - dt * 6)
		_model_parameter("flash", _flash)
	var t := Time.get_ticks_msec() * .001
	_mesh.position = Vector3.ZERO if Game.inst.sandbox or avatar else Vector3.UP * absf(sin(t * 8 + id)) * .12
	if stun > 0: # dance or wobble
		_mesh.rotation.z = sin(t * 14 + id) * .3
	elif _mesh.rotation.z != 0:
		_mesh.rotation.z = 0
	# Rear back, then snap forward: you can see a hit coming.
	_mesh.rotation.x = lerpf(_mesh.rotation.x, .55 if _wind > 0 else 0.0, 1.0 - exp((-12.0 if _wind > 0 else -28.0) * dt))
	if carrying and _armful == null:
		_armful = MeshInstance3D.new()
		_armful.position.y = tall + .1
		add_child(_armful)
	if _armful:
		_armful.visible = carrying
		if carrying:
			_armful.mesh = Models.prop(cargo) if cargo and cargo != Items.BOOKS else Models.book_box()
		_armful.rotation.z = sin(t * 11 + id) * .12
	if _mound:
		_mesh.visible = not buried
		_mound.visible = buried
	if kind == Foes.TUNNELER:
		_mesh.transparency = .75 if phased else 0.0
	if kind == Foes.ZERODAY:
		_mesh.scale = Vector3.ONE * clampf(.8 + (hp / 520.0 if Game.inst.hosting else hp / 255.0) * .4, .7, 2.2)
	var step_speed := Vector2(vel.x, vel.z).length()
	if Game.inst.hosting:
		_shown = _shown.lerp(position, 1.0 - exp(-22.0 * dt))
		_mesh.position += basis.inverse() * (_shown - position)
	else:
		var before := position
		var f := 1.0 - exp(-14.0 * dt)
		position = position.lerp(target, f)
		rotation.y = lerp_angle(rotation.y, target_yaw, f)
		var moved := position - before
		step_speed = Vector2(moved.x, moved.z).length() / maxf(dt, .001)
	if avatar:
		avatar.pose(dt, step_speed, 0.0, false, _wind > 0)


## Siege works rise out of the ground as they are built, with a label you can find from your fort.
func _show_work(dt: float) -> void:
	_flash = maxf(0, _flash - dt * 6)
	_model_parameter("flash", _flash)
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
	if foe.rack:
		_hover(dt, g)
		return
	if foe.boss:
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
	snare -= dt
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
	if taunt > 0:
		taunt -= dt
		if taunt <= 0 or not is_instance_valid(taunter) or not taunter.alive:
			taunt = 0
			_think_t = 0 # back to business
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
	elif goal == BOOKS and band < 0 and g.stacks and not carrying and loot == 0 and flat.length() < 1.7 + girth() and absf(to_box.y) < 2.5:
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
		pace *= .55 if g.home(Stacks.FEES) else .8
	if goal == ROVE:
		pace *= .5
	if _wind > 0:
		pace *= .25
	if snare > 0:
		pace = 0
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
	return carrying or kind in [Foes.CLIMBER, Foes.SCRAPER, Foes.ZERODAY, Foes.DEEPFAKE, Foes.SCAMMER, Foes.ENGINEER, Foes.SWIPER]


func _touch(p: Player, g: Game) -> void:
	_hunt_t = 0
	if kind == Foes.CONSENT: # it got what it came for
		g.ask_consent.rpc_id(p.peer)
		g.enemy_died.rpc(id)
		return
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
	if p == null or foe.siege or foe.rack:
		return
	_seen_t = 5.0
	grudge = p.peer
	anger = minf(2.0, anger + .45 + 1.2 * dmg / max_hp)
	if _bored_of == p.peer and p.position.distance_to(position) < 8:
		_bored_t = 0
	_think_t = minf(_think_t, .15)


## Host: drop everything, books included, and go for this player.
func enrage(p: Player, secs: float, g: Game) -> void:
	slow = maxf(slow, secs)
	taunt = secs
	taunter = p
	_think_t = 0
	_hunt_t = 0
	if carrying:
		carrying = false
		g._drop_kept(cargo, position)
		cargo = 0


## Everyone: a red mark for as long as it lasts.
func show_rage(secs: float) -> void:
	if is_instance_valid(_rage):
		_rage.queue_free()
	_rage = _label("!!", Color("ff3b30"), 90, tall * _mesh.scale.y + 1.0)
	_rage.no_depth_test = true
	_rage.render_priority = 2
	_rage.outline_render_priority = 1
	_rage.create_tween().tween_callback(_rage.queue_free).set_delay(secs)


## A turret hurt us.
func blame(i: int) -> void:
	_seen_t = 5.0
	sore = i
	sore_t = 6.0


## Roughly once a second: weigh up the books, each player and the machines, and go for whatever looks best.
func _think(g: Game) -> void:
	_think_t = randf_range(.7, 1.2)
	if carrying:
		return
	if taunt > 0:
		goal = HUNT
		prey = taunter
		return
	var before := prey
	var was := goal
	goal = BOOKS if band < 0 else ROVE
	prey = null
	var home := position.distance_to(g.box_pos) if g.stacks else 999.0
	var best: float = foe.books if band < 0 else .15
	if band >= 0:
		if home < 24: # wandered into somebody's base
			band = -1
	elif g.books <= 0 or (not foe.grabs and home < 3):
		best = .1 # nothing for us there
	else:
		best += (.5 if home < 7 else 0.0) + (.35 if g.unguarded else 0.0)
	if band < 0 and foe.fort > 1 and _machine(g, kind == Foes.ZERODAY) >= 0:
		best = maxf(best, foe.fort)
	if foe.grabs and band < 0: # someone dropped a box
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
		var reach: float = (foe.sight if best > .2 else (45.0 if band < 0 else 16.0 + foe.sight * .5)) * (1.0 + mad * 1.3) * (2.5 if g.watched.has(p.peer) else 1.0)
		var d := p.position.distance_to(position)
		if d > reach:
			continue
		var s: float = foe.hate * mettle * (1.25 - d / reach) + mad * 1.3
		s -= maxf(0, g.hunters.get(p.peer, 0) - 5) * .2 # enough of us on them already
		if p == before:
			s += .2
		if g.watched.has(p.peer): # Spyware told us all about them
			s += .35
		if g.carried.get(p.peer, 0) > 0 or g.phase == Game.ROAM and g.holder == p.peer: # they have our books!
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
	if taunt <= 0 and _hunt_t > 5.0 * maxf(1, foe.hate * .8): # deepfakes are patient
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
	elif kind == Foes.TITAN: # an acquisition
		_grab_t += dt
		if _grab_t > 6.0:
			_grab_t = 0
			g.swallow(self)
	elif foe.grabs and g.books > 0:
		_grab_t += dt
		if _grab_t > (2.5 if g.home(Stacks.TAPE) else 1.0):
			_grab_t = 0
			g.steal(self)


## Run for the horizon, bending away from players.
func _escape(g: Game, w: World) -> Vector3:
	var rack := g.horde.rack_near(position) if g.horde else null
	if rack:
		var to := (rack.position - position) * Vector3(1, 0, 1)
		if to.length() < 3.2:
			g.deliver(self, rack)
			return Vector3.ZERO
		return _fly(g, w, to, rack.position.y - 3, 20) if kind == Foes.FLYER else _climb(g, to, 0)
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
	if taunt > 0 and is_instance_valid(taunter):
		return _hunt(g, w)
	if kind == Foes.TOKENS and goal != BOOKS:
		_bill(g)
	if loot == 0 and kind != Foes.LEADER and (kind != Foes.ENGINEER or anger > .2):
		if goal == HUNT and is_instance_valid(prey) and prey.alive:
			return _hunt(g, w)
		if goal == RAID:
			return _raid(g)
		if goal == LOOSE:
			return _fetch(g, w)
	if goal == ROVE:
		return _rove(g, w)
	match kind:
		Foes.CLIMBER:
			return _climb(g, flat, dy)
		Foes.SWIPER: # in by the back way, and only over the wall for the last bit
			return _climb(g, flat, dy) if flat.length() < 5 or _stuck > 1 else _walk(g, w)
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
		Foes.TITAN:
			if _special <= 0:
				_special = 4.0
				g.fund_near(self)
		Foes.BRAG: # nobody has pushed back, so it must be a great post
			if _special <= 0:
				_special = 6.0
				if hp == max_hp and g.count(Foes.BRAG) < 14 and g.enemies.size() < Game.HORDE * .7:
					g._make_enemy(g._take_id(), Foes.BRAG, position + Vector3(randf() - .5, .3, randf() - .5), 0, g.tier())
		Foes.PENTEST:
			return _pry(g, w)
		Foes.CONSULTANT:
			return _advise(g, w)
		Foes.SPYWARE:
			return _spy(g, w)
		Foes.TOKENS:
			_bill(g)
			var m := _machine(g, false)
			if m >= 0:
				var to := (g.power.centre(m) - position) * Vector3(1, 0, 1)
				return Vector3.ZERO if to.length() < 3.0 else _toward(g, to)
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


## Wanders around its part of the map. Never breaks anything on the way.
func _rove(g: Game, _w: World) -> Vector3:
	if g.horde == null or band < 0 or band >= g.horde.zones.size():
		band = -1
		return Vector3.ZERO
	var z: Dictionary = g.horde.zones[band]
	if _walk_to == Vector3.INF or _stuck > 1.2 or Horde.flat(_walk_to, position) < 1.5:
		_stuck = 0
		_walk_to = position if _special > 0 and randf() < .5 else g.horde.stroll(z.at, z.r) # some stand about for a while
		if _walk_to == Vector3.INF:
			return Vector3.ZERO
	var to := (_walk_to - position) * Vector3(1, 0, 1)
	if to.length() < .5:
		if _special <= 0:
			_special = randf_range(3, 8)
			_walk_to = Vector3.INF
		return Vector3.ZERO
	if _walled and _on_floor:
		vel.y = 8.0
	return to.normalized() * foe.speed


## The Pen Tester's decision tree: get repaired, cut the power, hack the guns, and only then the books.
func _pry(g: Game, w: World) -> Vector3:
	var rack := g.horde.rack_near(position) if g.horde else null
	if hp < max_hp * .35 and not _ran and rack:
		var back := (rack.position - position) * Vector3(1, 0, 1)
		if back.length() < 4:
			_ran = true
			hp = int(max_hp * .9)
			g.beam.rpc(rack.position, position)
			return Vector3.ZERO
		return _climb(g, back, 0)
	var guns: Array = g.power.machines.keys().filter(func(i: int) -> bool: return g.power.machines[i].info.turret and g.power.machines[i].on)
	if guns.is_empty() or g.power.near(World.WAF, position, 10):
		return _walk(g, w)
	if guns.size() > 2 and _act_t > 0: # wait for a crowd to hide in
		_act_t -= _dt
		var crowd := 0
		for e: Enemy in g.enemies.values():
			crowd += int(e != self and e.position.distance_to(g.box_pos) < 22)
		if crowd < 4 and position.distance_to(g.box_pos) < 32:
			return Vector3.ZERO
	var m := g.power.weakest(position)
	if m < 0:
		return _walk(g, w)
	var to := g.power.centre(m) - position
	if Vector2(to.x, to.z).length() > 2.0 or absf(to.y) > 3.5:
		_grab_t = 0
		return _climb(g, to * Vector3(1, 0, 1), 0) if to.length() < 9 or _stuck > 1 else _walk_near(g, w, to)
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1, _dt * 10))
	_grab_t += _dt
	if _grab_t > 2.0:
		_grab_t = 0
		g.hacked.rpc(m, 14.0)
	return Vector3.ZERO


## Sneaks toward the base until the thing it wants is nearer than the books are.
func _walk_near(g: Game, w: World, to: Vector3) -> Vector3:
	return _walk(g, w) if to.length() > 16 else _toward(g, to * Vector3(1, 0, 1))


## Stays out of reach, looks at the base, and has opinions. Everyone within 16 m follows them.
func _advise(g: Game, w: World) -> Vector3:
	if _special <= 0:
		_special = 9.0
		var guns := g.power.machines.values().filter(func(m: Dictionary) -> bool: return m.info.turret and m.on).size()
		var team: Array = g.enemies.values().filter(func(e: Enemy) -> bool: return e != self and e.band < 0 and not e.foe.siege and not e.foe.rack and not e.foe.boss and e.position.distance_to(position) < 16)
		if not team.is_empty():
			if g.unguarded:
				g.say.rpc(chest() + Vector3.UP * 2, "LOW-HANGING FRUIT!")
				for e: Enemy in team:
					e.hype = 6.0
			elif guns >= 3:
				g.say.rpc(chest() + Vector3.UP * 2, "LET'S CIRCLE BACK")
				for k in team.size():
					team[k].sly = k % 2 == 0 or team[k].sly # half of them go around
			else:
				g.say.rpc(chest() + Vector3.UP * 2, "FULL ALIGNMENT")
				for e: Enemy in team:
					e.hp = mini(e.max_hp, e.hp + int(e.max_hp * .3))
					e.hype = 3.0
	var far := Horde.flat(position, g.box_pos)
	var p := _prey(g)
	if p and p.position.distance_to(position) < 9:
		return _toward(g, (position - p.position) * Vector3(1, 0, 1))
	return Vector3.ZERO if far < 26 and far > 15 else (_walk(g, w) if far >= 26 else _toward(g, (position - g.box_pos) * Vector3(1, 0, 1)))


func turn_to(p: Vector3) -> void:
	rotation.y = atan2(position.x - p.x, position.z - p.z)


## A server rack flies in, hangs there, shoots at people who get close, and leaves with what it has.
func _hover(dt: float, g: Game) -> void:
	_special -= dt
	match stage:
		0:
			var to := spot - position
			position += to.limit_length(foe.speed * clampf(to.length() / 14.0, .25, 1.0) * dt)
			if to.length() < .6:
				stage = 1
				g.quake_light.rpc(position)
		2:
			linger -= dt
			if linger <= 0:
				var out := (position - g.box_pos) * Vector3(1, 0, 1)
				position += (out.normalized() + Vector3.UP * .35) * foe.speed * dt
				if out.length() > 130 or position.x < 2 or position.z < 2 or position.x > World.SX - 2 or position.z > World.SZ - 2:
					g.rack_gone(self)
					return
	var p := _prey(g)
	if p == null:
		return
	var from := position + Vector3.UP * 1.2
	var aim := p.position + Vector3.UP * 1.1 - from
	var d := aim.length()
	if d < 60:
		rotation.y = lerp_angle(rotation.y, atan2(-aim.x, -aim.z), dt * 1.2)
	if d < 32 and _special <= 0 and g.world.raycast(from, aim / d, d - 1).is_empty():
		_act += 1
		_special = (.16 if _act % 5 else 1.5) * (1.0 if d > 16 else .6) # bursts of five, and no pauses for campers
		var lead := (aim + Vector3(randf_range(-1, 1), randf_range(-.6, .6), randf_range(-1, 1)) * d * .05).normalized()
		g.zing.rpc(from, lead * 30, int(9 * power))


## Keeps its distance, keeps watching, and keeps everyone else informed.
func _spy(g: Game, w: World) -> Vector3:
	_seen_t -= _dt
	cloaked = _seen_t <= 0 and not g.power.near(World.LIGHT, position, 12)
	var p := _prey(g)
	if p == null:
		return _walk(g, w)
	var to := (p.position - position) * Vector3(1, 0, 1)
	if to.length() < 18:
		g.watch_player(p)
	if to.length() > 13:
		return _toward(g, to)
	if to.length() < 8:
		return _toward(g, -to)
	return to.normalized().cross(Vector3.UP) * foe.speed * .35 * (1.0 if id % 2 == 0 else -1.0)


## Every second near a player or a running machine goes on the invoice.
func _bill(g: Game) -> void:
	if _special > 0:
		return
	_special = 1.0
	var m := _machine(g, true)
	var p := _prey(g)
	if g.stash.scrap > 0 and ((m >= 0 and g.power.centre(m).distance_to(position) < 9) or (p and p.position.distance_to(position) < 9)):
		g.stash.scrap -= 1
		billed += 1
		g.coin.rpc(chest() + Vector3.UP * .6)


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
	var block := _obstacle(g.world, dir)
	if block != Vector3i.ZERO: # bollards and tank traps: grind through them
		docked = false
		if _cooldown <= 0:
			_cooldown = 1.0
			g.damage_block(block, 60, kind)
		return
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
					if g.world.block(c) == World.TRUNK or World.is_old(g.world.block(c)):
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


func _obstacle(w: World, dir: Vector3) -> Vector3i:
	for reach: float in [1.4, 2.1]:
		for side in range(-1, 2):
			for y in range(-1, 2):
				var c := Vector3i((position + dir * reach + dir.cross(Vector3.UP) * side + Vector3.UP * (y + .5)).floor())
				if World.shape_of[w.block(c)] in [Fort.POST, Fort.HOG, Fort.JERSEY]:
					return c
	return Vector3i.ZERO


func _wall_ahead(w: World, dir: Vector3) -> bool:
	for reach: float in [1.4, 2.2]:
		for y in 3:
			var b := w.block(Vector3i((position + dir * reach + Vector3.UP * (y + .5)).floor()))
			if b > World.TRUNK and not World.is_old(b) and World.solid_of[b] & World.FOR_SLOP:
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
		if (b == World.RUIN or World.shape_of[b] != Fort.NONE) and up == 0 and flat.length() < 6 or flat.length() < 3.6:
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
	var stride := _preside(dt, g) if kind == Foes.CEO else 1.0
	if to.length() > 2.2:
		position += to.normalized() * foe.speed * stride * dt
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), dt * 2)
	else:
		_special -= dt
		if _special <= 0:
			_special = 2.5
			g.swallow(self)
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


## The CEO's three ideas, in rotation: a stomping keynote, layoffs and a pivot. Returns walking speed.
func _preside(dt: float, g: Game) -> float:
	_act_t -= dt
	_dash -= dt
	if _wind > 0:
		_wind -= dt
		if _wind <= 0:
			g.quake.rpc(position, 15.0, int(20 * power))
		return 0.0
	if _act_t <= 0:
		_act_t = 6.5
		_act += 1
		var said := position + Vector3.UP * (tall + .8)
		match _act % 3:
			1:
				_wind = 1.1
				g.say.rpc(said, ["THIS CHANGES EVERYTHING", "IMAGINE A WORLD", "ONE MORE THING"].pick_random())
			2:
				var fired := 0
				for e: Enemy in g.enemies.values():
					if fired < 5 and e != self and not e.foe.siege and not e.foe.rack and not e.foe.boss and not e.carrying and e.position.distance_to(position) < 14:
						fired += 1
						g.enemy_died.rpc(e.id)
				hp = mini(max_hp, hp + int(max_hp * .025 * fired))
				g.say.rpc(said, "%d ROLES ELIMINATED" % fired if fired else "WE ARE A FAMILY")
			0:
				_dash = 1.8
				g.say.rpc(said, "WE'RE PIVOTING")
	return 4.0 if _dash > 0 else 1.0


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
		if World.tier_of[g.world.block(c)] == 4:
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
			n = w.next_of(World.idx(below.x, below.y, below.z), sly)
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
		if _walled: # thin walls let you halfway into their cell
			walls.push_front(c)
			walls.push_front(c + Vector3i.UP)
		for b in walls:
			if _solid(w, b) and World.shape_of[w.block(b)] not in Fort.HANGS + Fort.SLOPED: # walk under or over those
				_smash(g, b)
				break
	if _on_floor and _walled and nc.y > c.y and d.length() < 1.6:
		vel.y = 8.0
	if _stuck > 1.5:
		_smash(g, _ahead(d) + (Vector3i.UP if int(_stuck) % 2 == 0 else Vector3i.ZERO))
	elif _stuck < .3: # look a few cells ahead so paths are not staircase-shaped
		var far := n
		for i in 3:
			var nn := w.next_of(far, sly)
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
		if World.tier_of[g.world.block(front)] == 4 or World.tier_of[g.world.block(front + Vector3i.UP)] == 4:
			_smash(g, front if World.tier_of[g.world.block(front)] == 4 else front + Vector3i.UP)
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
