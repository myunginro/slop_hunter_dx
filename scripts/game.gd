class_name Game
extends Node3D
## The fun test: forage, build, power up, get loud, survive.
## The host owns blocks, enemies, power, supplies and the Box. Each player owns their own movement.

const PORT := 19990
const HORDE := 100 # most slop alive at once
const SYNC := .2
const RUN_MINUTES := 22.0 # time to the Singularity at zero Signal; high Signal nearly halves it
const TIERS: Array[String] = ["AUTOCOMPLETE", "CHATBOT", "AGENTIC", "A.G.I.", "SUPERINTELLIGENCE", "RECURSIVE SELF-IMPROVEMENT", "SINGULARITY"]

enum { PREP, WAVE }

static var inst: Game

var world: World
var power: Power
var hud: Hud
var phase := PREP
var wave := 0
var timer := 120.0
var remaining := 0
var signal_level := 0.0 # 0..100: how loudly the fort announces itself
var stash := Items.START.duplicate()
var props := {} # id -> {kind, node}
var burning := false
var burn := 0.0
var over := false
var won := false
var mod := 0 # this run's rule change, an index into Foes.MODS
var gravity := 1.0
var theme := 0 # index into Foes.THEMES
var hint := "" # what we know about the next wave
var known: Array = Builds.starters() # blueprints the team can build
var perks := {} # peer -> gear stats the host needs
var doom := 0.0 # 0..100: how close the AI is to the Singularity
var boss: Enemy
var taken := 0 # supplies picked up by this player, for the tutorial
var built := {} # block kinds that exist, for the tutorial
var night := 0.0
var players := {} # peer id -> Player
var enemies := {} # enemy id -> Enemy
var names := {}
var box_pos := Vector3.ZERO
var scanners := 0
var scan := 0.0
var started := false
var hosting := false # cached: asking the multiplayer API after a disconnect is an error
var sim_ms := 0.0
var kills := 0
var broken: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] # blocks destroyed, by enemy kind

var _me: Player
var _next_id := 1
var _next_prop := 1
var _spawn_left := 0
var _spawn_t := 0.0
var _spawn_dir := 0.0
var _wave_t := 0.0
var _deck: Array = []
var _budget := 0.0
var _lobbed: Array = [] # [seconds until impact, where, damage]
var _machines_built := 0
var _sync_t := 0.0
var _shown_night := -1.0
var _snap_t := 0.0
var _damage := {}
var _dead := {}
var _bytes := 0 # snapshot payload bytes since the last readout
var _kbps := 0.0
var _hud_t := 0.0

var _args := {}
var _bench := false
var _bench_t := 0.0
var _frames := PackedFloat32Array()
var _sims := PackedFloat32Array()


func _ready() -> void:
	inst = self
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_bench = _args.has("bench")
	_scenery()
	add_child(Sfx.new())
	hud = Hud.new()
	add_child(hud)
	hud.solo.connect(_solo)
	hud.host.connect(_host)
	hud.join.connect(_join)
	multiplayer.connected_to_server.connect(func() -> void: hello.rpc_id(1, hud.name_box.text))
	multiplayer.connection_failed.connect(_to_menu.bind("Could not reach that host."))
	multiplayer.server_disconnected.connect(_to_menu.bind("The host left."))
	multiplayer.peer_disconnected.connect(_drop_player)
	multiplayer.peer_connected.connect(func(id: int) -> void: print("Peer connected: ", id))
	if _bench:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if _args.has("join"):
		hud.ip_box.text = _args.join
		_join()
	elif _args.has("host"):
		_host()
	elif _bench:
		_solo()


# --- Session ---------------------------------------------------------------

func _solo() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_begin_host()


func _host() -> void:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(PORT, 3)
	if err != OK:
		hud.status.text = "Could not host on UDP port %d: %s" % [PORT, error_string(err)]
		return
	multiplayer.multiplayer_peer = p
	_begin_host()


func _join() -> void:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(hud.ip_box.text.strip_edges(), PORT)
	if err != OK:
		hud.status.text = "Bad address: %s" % error_string(err)
		return
	multiplayer.multiplayer_peer = p
	hud.status.text = "Dialing..."


func _to_menu(why: String) -> void:
	print("Session ended: ", why)
	if _bench:
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_clear()
	names.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.playing(false)
	hud.status.text = why


func _exit_tree() -> void:
	Unlocks.save()


func _clear() -> void:
	Unlocks.save()
	perks.clear()
	started = false
	hosting = false
	boss = null
	taken = 0
	built.clear()
	for n: Node in players.values() + enemies.values():
		n.queue_free()
	for p: Dictionary in props.values():
		p.node.queue_free()
	players.clear()
	enemies.clear()
	props.clear()
	_dead.clear()
	_damage.clear()
	if world:
		world.queue_free()
		world = null
	if power:
		power.queue_free()
		power = null


func _begin_host() -> void:
	hosting = true
	phase = PREP
	wave = 0
	timer = 120.0
	signal_level = 0
	scan = 0
	burn = 0
	burning = false
	over = false
	won = false
	doom = 0
	_spawn_left = 0
	stash = Items.START.duplicate()
	known = Builds.starters()
	_deck.clear()
	_lobbed.clear()
	hint = ""
	_machines_built = 0
	set_mod(0 if _bench or OS.get_cmdline_user_args().has("--test") else randi_range(0, Foes.MODS.size() - 1))
	if mod == Foes.M_SALE:
		for i in 4:
			_learn(Items.roll(1, 0, known), true)
	_pick_theme()
	world = World.new()
	add_child(world)
	world.generate(int(_args.get("seed", str(randi() % 100000 if not _bench else 1999))))
	names[1] = hud.name_box.text # keep everyone else's across restarts
	@warning_ignore("integer_division")
	var c := Vector3i(World.SX / 2, 0, World.SZ / 2)
	c.y = world.top_y(c.x, c.z)
	_enter(Vector3(c.x + .5, world.ground(c.x + .5, c.z + .5), c.z + .5))
	_set_goals()
	var warm := Time.get_ticks_msec()
	Models.warm_up()
	print_verbose("models built in %d ms" % (Time.get_ticks_msec() - warm))
	if _bench:
		_bench_fort(c)
	else:
		_scatter(true)
		toast("Protect the Box. Forage, build, then get loud." + ("\nPATCH NOTES: %s. %s" % [Foes.MODS[mod].name, Foes.MODS[mod].text] if mod else ""), 9)


func _enter(box: Vector3) -> void:
	box_pos = box
	var m := MeshInstance3D.new()
	m.mesh = Models.the_box()
	m.position = box
	world.add_child(m)
	power = Power.new()
	add_child(power)
	for i in world.vox.size():
		if world.vox[i] > World.RUIN:
			power.add(i, world.vox[i])
	started = true
	hud.playing(true)
	_add_player(multiplayer.get_unique_id(), true)
	if _bench:
		_me.frozen = true
		_me.position = box + Vector3(11, 8, 13)
		_me.look_at_from_position(_me.position, Vector3(box.x, _me.position.y, box.z))
		_me.pitch = -.42
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _add_player(id: int, is_local: bool) -> Player:
	var p := Player.new()
	add_child(p)
	p.setup(id, is_local, spawn_point(), names.get(id, "???"))
	players[id] = p
	if is_local:
		_me = p
	return p


func _drop_player(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)


func spawn_point() -> Vector3:
	var a := randf() * TAU
	var p := box_pos + Vector3(cos(a), 0, sin(a)) * 3.0
	p.y = maxf(world.top_y(int(p.x), int(p.z)), world.ground(p.x, p.z)) + .1
	return p


# --- Client -> host --------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func hello(player_name: String) -> void:
	if not started or not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	print("Hello from ", id)
	names[id] = player_name.left(16)
	welcome.rpc_id(id, world.pack(), box_pos)
	for p: int in props:
		put_prop.rpc_id(id, p, props[p].kind, props[p].node.position, props[p].item)
	set_names.rpc(names)


func affordable(cost: Dictionary) -> bool:
	for k: String in cost:
		if stash.get(k, 0) < cost[k]:
			return false
	return true


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id else 1


@rpc("any_peer", "call_local", "reliable")
func req_place(i: int, item: int) -> void:
	if not hosting or i < 0 or i >= world.vox.size() or world.vox[i] != World.AIR or item < 0 or item >= Builds.LIST.size() or not item in known:
		return
	var info: Dictionary = Builds.LIST[item]
	if not affordable(info.cost) or info.block == World.FILL:
		return
	var cell := AABB(Vector3(World.cell_of(i)), Vector3.ONE)
	if cell.intersects(AABB(box_pos - Vector3(.5, 0, .5), Vector3(1, .9, 1))):
		return
	for p: Player in players.values():
		if p.alive and cell.intersects(AABB(p.position - Vector3(Player.HW, 0, Player.HW), Vector3(Player.HW * 2, Player.H, Player.HW * 2))):
			return
	if info.solid & World.FOR_SLOP:
		for e: Enemy in enemies.values():
			if cell.intersects(e.aabb()) and not e.hidden():
				return
	if randf() * 100 >= perk(_sender(), "cheap"):
		for k: String in info.cost:
			stash[k] -= info.cost[k]
	if info.block >= World.GEN:
		_machines_built += 1
		_record("machines", _machines_built)
	put_block.rpc(i, info.block)


@rpc("any_peer", "call_local", "reliable")
func set_perks(p: Dictionary) -> void:
	if hosting:
		perks[_sender()] = p


func perk(id: int, key: String) -> float:
	return perks.get(id, {}).get(key, 0.0)


## The best luck and quietness on the team count for everyone.
func team_perk(key: String) -> float:
	var best := 0.0
	for id: int in perks:
		if players.has(id):
			best = maxf(best, perk(id, key))
	return best


@rpc("any_peer", "call_local", "reliable")
func req_dig(i: int, bonus: float) -> void:
	if not hosting or i < 0 or i >= world.vox.size():
		return
	var b := world.vox[i]
	if b < World.TRUNK:
		return
	damage_block(World.cell_of(i), int(30 * clampf(bonus, 0, 2) * (1.0 + perk(_sender(), "dig") / 100)))
	if world.vox[i] != World.AIR:
		return
	match b:
		World.TRUNK: gain("wood", 10)
		World.RUIN:
			gain("stone", 1)
			if randf() < .4:
				gain("scrap", 1)
		_:
			for k: String in Builds.of(b).get("cost", {}): # salvage your own work for full price
				gain(k, Builds.of(b).cost[k])


@rpc("any_peer", "call_local", "reliable")
func req_carve(at: Vector3, bonus: float) -> void:
	if not hosting:
		return
	carve_fx.rpc(at, 1.5, 125.0 * clampf(bonus, 1, 2) * (1.0 + perk(_sender(), "dig") / 100))


@rpc("any_peer", "call_local", "reliable")
func req_fill(at: Vector3) -> void:
	if not hosting or stash.dirt < 3 or at.distance_to(box_pos) < 2:
		return
	stash.dirt -= 3
	carve_fx.rpc(at, 1.4, -140.0)


@rpc("any_peer", "call_local", "reliable")
func req_hit(id: int, dmg: int, force: Vector3, pct: int, fx: int, leech: int) -> void:
	if not hosting or not enemies.has(id):
		return
	var e: Enemy = enemies[id]
	if e.hidden():
		return
	if e.kind != Foes.BOSS:
		e.pct = mini(e.pct + clampi(pct, 0, 40), 250)
		e.knock(force.limit_length(20))
		if fx & Items.SLOW:
			e.slow = 2.5
		if fx & Items.STUN:
			e.stun = maxf(e.stun, 1.0 / e.foe.mass)
	if fx & Items.BURN:
		e.burn = 4.0
	hurt_enemy(e, int(clampi(dmg, 0, 2000) * (1.5 if mod == Foes.M_GLASS else 1.0)))
	if leech > 0 and not enemies.has(id):
		heal.rpc_id(_sender(), leech)


## A friendly explosion: hurts slop, leaves your fort alone.
@rpc("any_peer", "call_local", "reliable")
func req_blast(at: Vector3, radius: float, dmg: int) -> void:
	if hosting:
		blast(at, minf(radius, 10), clampi(dmg, 0, 2000))


func blast(at: Vector3, radius: float, dmg: int) -> void:
	boom.rpc(at, radius)
	for e: Enemy in enemies.values():
		var d := e.chest().distance_to(at) - e.girth()
		if d < radius and not e.hidden():
			var f := 1.0 - maxf(d, 0) / radius * .6
			e.pct = mini(e.pct + 10, 250)
			e.knock((e.chest() - at).normalized() * 9 * f + Vector3.UP * 4)
			hurt_enemy(e, int(dmg * f))


@rpc("any_peer", "call_local", "reliable")
func req_zap(id: int, dmg: int) -> void:
	if hosting and enemies.has(id):
		zap(enemies[id].chest() + Vector3.UP, enemies[id], 4, dmg)


## Lightning that hops between nearby enemies.
func zap(from: Vector3, e: Enemy, jumps: int, dmg: int) -> void:
	var done := {}
	while e and jumps > 0:
		jumps -= 1
		done[e.id] = true
		bolt.rpc(from, e.chest())
		from = e.chest()
		var next: Enemy = null
		var near := 6.0
		for o: Enemy in enemies.values():
			var d := o.chest().distance_to(from)
			if d < near and not done.has(o.id) and not o.hidden():
				near = d
				next = o
		hurt_enemy(e, dmg)
		e = next


@rpc("any_peer", "call_local", "reliable")
func req_gadget(act: String, at: Vector3) -> void:
	if not hosting:
		return
	match act:
		"phone":
			for k: int in [Items.AMMO, Items.AMMO, Items.MEDKIT, Items.SCRAP, Items.FUEL]:
				_drop_near(k, at, 0)
			_drop_near(Items.CRATE, at, 0)
		"pizza":
			for p: Player in players.values():
				if p.position.distance_to(at) < 10:
					heal.rpc_id(p.peer, 60)
		"boombox":
			boom.rpc(at + Vector3.UP, 1.5)
			for e: Enemy in enemies.values():
				if e.position.distance_to(at) < 9 and e.kind != Foes.BOSS:
					e.stun = 3.5
					e.knock((e.position - at).normalized() * 7.5 + Vector3.UP * 3)
		"charge":
			boom.rpc(at, 3)
			carve_fx.rpc(at, 3.0, 400.0)
			blast(at, 4, 60)
		"flame":
			boom.rpc(at + Vector3.UP * .5, 1.6)
			for e: Enemy in enemies.values():
				if e.position.distance_to(at) < 3.2:
					e.burn = 5
					hurt_enemy(e, 70)


## Unlocked and picked-up items thrown back on the ground.
@rpc("any_peer", "call_local", "reliable")
func req_drop(code: int, at: Vector3) -> void:
	if hosting:
		_drop_near(Items.LOOT, at, code)


func _drop_near(kind: int, at: Vector3, item: int) -> void:
	var a := randf() * TAU
	var p := at + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 2.0)
	p.x = clampf(p.x, 1, World.SX - 2)
	p.z = clampf(p.z, 1, World.SZ - 2)
	p.y = maxf(world.ground(p.x, p.z), minf(at.y, world.top_y(int(p.x), int(p.z))))
	_add_prop(kind, p, item)


func _learn(code: int, quiet := false) -> void:
	@warning_ignore("integer_division")
	if code / 1000 == Items.PLAN and not code % 1000 in known:
		known.append(code % 1000)
		if not quiet:
			announce.rpc("BLUEPRINT: %s\n%s" % [Items.info(code).name, Items.info(code).tip], "done")


func _record(what: String, n: int) -> void:
	if not _bench:
		record.rpc(what, n)


## Each player keeps their own long-term unlocks.
@rpc("authority", "call_local", "reliable")
func record(what: String, n: int) -> void:
	for code: int in Unlocks.record(what, n):
		toast("UNLOCKED: %s\nIt can now turn up in crates." % Items.info(code).name, 7)
		Sfx.ui("done")


@rpc("authority", "call_local", "reliable")
func set_mod(m: int) -> void:
	mod = m
	gravity = .55 if m == Foes.M_MOON else 1.0


@rpc("any_peer", "call_local", "reliable")
func req_ready() -> void:
	if hosting and phase == PREP and not over:
		timer = minf(timer, 1.0)


@rpc("any_peer", "call_local", "reliable")
func req_take(id: int) -> void:
	if not hosting or not props.has(id):
		return
	var kind: int = props[id].kind
	var item: int = props[id].item
	var at: Vector3 = props[id].node.position
	take_prop.rpc(id)
	if Items.PROPS[kind].has("gives"):
		var bonus := 1.0 + perk(_sender(), "forage") / 100
		if kind == Items.FUEL and mod == Foes.M_FUEL:
			bonus *= .5
		for k: String in Items.PROPS[kind].gives:
			gain(k, roundi(Items.PROPS[kind].gives[k] * bonus))
	elif kind == Items.CRATE: # spill it on the floor so the team can argue
		give.rpc_id(_sender(), kind, 0)
		_drop_near(Items.LOOT, at, Items.roll(item, team_perk("luck"), known))
		if item >= 2:
			_drop_near(Items.LOOT, at, Items.roll(item - 1, team_perk("luck"), known))
	elif kind == Items.LOOT and item >= Items.PLAN * 1000:
		_learn(item)
	else:
		give.rpc_id(_sender(), kind, item)


@rpc("any_peer", "call_local", "reliable")
func req_machine(i: int) -> void:
	if hosting:
		stash.fuel -= power.use(i, stash.fuel)


@rpc("any_peer", "call_local", "reliable")
func req_douse(n: float) -> void:
	if hosting and burning and not over:
		burn -= minf(n, 6)
		if burn <= 0:
			burning = false
			burn = 0
			scan = 40


func gain(what: String, n: int) -> void:
	stash[what] += n


func hurt_enemy(e: Enemy, dmg: int, by_launch := false) -> void:
	if not enemies.has(e.id):
		return
	e.hp -= dmg
	hit_fx.rpc(e.id)
	if e.hp <= 0:
		kills += 1
		if not _bench and randf() < (.5 if e.elite else .12):
			_add_prop(Items.AMMO, e.position)
		var at := e.position
		var kind := e.kind
		var copies := e.elite == Enemy.OPEN_SOURCED
		if not _bench:
			_record("kills", 1)
			if by_launch:
				_record("launched", 1)
			if e.elite:
				_record("elites", 1)
				if randf() < .22:
					_drop_near(Items.LOOT, at, Items.roll(1, team_perk("luck"), known))
			if e.foe.cost >= 7:
				_drop_near(Items.CRATE, at, 1)
		if e.loot > 0:
			gain("scrap", e.loot)
		enemy_died.rpc(e.id)
		if kind == Foes.BOSS:
			won = true
			over = true
			_record("wins", 1)
			announce.rpc("THE SINGULARITY HAS BEEN POSTPONED INDEFINITELY", "done")
		elif copies and enemies.size() < HORDE:
			for i in 2:
				_make_enemy(_take_id(), kind, at + Vector3(randf() - .5, .2, randf() - .5), 0, tier())
		elif kind == Foes.APP:
			for i in 3:
				_make_enemy(_take_id(), Foes.TRIAL, at + Vector3(randf() - .5, .2, randf() - .5), 0, tier())


## Trebuchets aim at the fort around the Box, not at people.
func lob_gpu(from: Vector3, strength: float) -> void:
	var to := box_pos
	for i in 30:
		var c := Vector3i((box_pos + Vector3(randf_range(-9, 9), randf_range(0, 4), randf_range(-9, 9))).floor())
		if world.block(c) > World.TRUNK:
			to = Vector3(c) + Vector3.ONE * .5
			break
	lob.rpc(from, to)
	_lobbed.append([1.6, to, int(190 * strength)])


func explode(at: Vector3, radius: float, dmg: int) -> void:
	boom.rpc(at, radius)
	var c := Vector3i(at.floor())
	var n := ceili(radius)
	for y in range(-n, n + 1):
		for z in range(-n, n + 1):
			for x in range(-n, n + 1):
				var cell := c + Vector3i(x, y, z)
				var d := (Vector3(cell) + Vector3.ONE * .5).distance_to(at)
				if d < radius and world.block(cell) > World.TRUNK:
					damage_block(cell, int(dmg * (1.0 - d / radius * .6)), Foes.BOMBER)
	for e: Enemy in enemies.values():
		var d := e.position.distance_to(at)
		if d < radius + 1 and d > .7:
			e.knock((e.position - at).normalized() * 9 + Vector3.UP * 5)
	for p: Player in players.values():
		if p.alive and p.position.distance_to(at) < radius + 1:
			hurt.rpc_id(p.peer, 30)


# --- Foraging ----------------------------------------------------------------

func _add_prop(kind: int, pos: Vector3, item := 0) -> void:
	put_prop.rpc(_next_prop, kind, pos, item)
	_next_prop += 1


## Close supplies are only dealt once. After that you have to travel.
func _scatter(first: bool) -> void:
	var plan := {Items.ROCK: 12, Items.SCRAP: 12, Items.FUEL: 5, Items.AMMO: 5, Items.MEDKIT: 3} if first \
		else {Items.ROCK: 3, Items.SCRAP: 5, Items.FUEL: 2, Items.AMMO: 3, Items.MEDKIT: 1}
	for kind: int in plan:
		for i in plan[kind]:
			for attempt in 20:
				var x := randf_range(4, World.SX - 4)
				var z := randf_range(4, World.SZ - 4)
				var far := Vector2(x - box_pos.x, z - box_pos.z).length()
				var y := world.top_y(int(x), int(z))
				if far > (12 if first else 25) and world.vox[World.idx(int(x), y - 1, int(z))] <= World.STONE:
					_add_prop(kind, Vector3(x, world.ground(x, z), z))
					break
	# Ruins hold most crates. Some turn up in the wild. Some runs are luckier than others.
	var spots := world.ruins.map(func(r: Vector3i) -> Vector3: return Vector3(r) + Vector3(randf_range(-2, 2), 0, randf_range(-1, 1)))
	spots.shuffle()
	var crates := randi_range(3, 5) if first else randi_range(1, 3)
	if mod == Foes.M_GOLD:
		crates *= 2
	for i in crates:
		var at := Vector3(randf_range(6, World.SX - 6), 0, randf_range(6, World.SZ - 6))
		if i < spots.size():
			at = spots[i]
		at.y = world.ground(at.x, at.z)
		_add_prop(Items.CRATE, at, Items.crate_rarity(team_perk("luck")))
	if first:
		for r in world.ruins:
			_add_prop(Items.FUEL, Vector3(r.x + 2.5, r.y, r.z - 1.5))


## What E would do right now: ["prop" | "machine" | "box", id] or [].
func _in_reach(me: Player) -> Array:
	if burning and me.position.distance_to(box_pos) < 3.2:
		return ["box", 0]
	var hit := world.raycast(me.cam.global_position, -me.cam.global_basis.z, 4.0, true)
	if hit:
		var c: Vector3i = hit.cell
		var i := World.idx(c.x, c.y, c.z)
		if power.machines.has(i) and power.machines[i].kind in [World.GEN, World.BIKE, World.REACTOR]:
			return ["machine", i]
	var best := []
	var near := 2.6
	for id: int in props:
		var d: float = me.position.distance_to(props[id].node.position)
		if d < near:
			near = d
			best = ["prop", id]
	return best


func prompt(me: Player) -> String:
	var t := _in_reach(me)
	if t.is_empty():
		return ""
	match t[0]:
		"box": return "Hold E: put it out!"
		"prop":
			var p: Dictionary = props[t[1]]
			if p.kind == Items.LOOT:
				var bag_full: bool = p.item < 2000 and me.bag.size() >= Items.BAG and not p.item % 1000 in me.bag
				return "E: %s%s" % [Items.describe(p.item), "\n(bag full: swaps with your held weapon)" if bag_full else ""]
			if p.kind == Items.CRATE:
				return "E: open %s crate" % Items.RARITY[p.item]
			return "E: take " + Items.PROPS[p.kind].name
	var m: Dictionary = power.machines[t[1]]
	if m.kind == World.BIKE:
		return "Hold E: pedal for power"
	if m.kind == World.REACTOR:
		return "E: " + ("shut down" if m.on else "start")
	var act := "start"
	if m.on and m.fill > Power.TANK * .2:
		act = "shut down"
	elif m.fill <= Power.TANK * .5 and stash.fuel > 0:
		act = "add fuel"
	elif m.fill <= 0:
		return "Tank empty. Find a jerrycan."
	return "Tank %d%%   E: %s" % [m.fill, act]


func interact(me: Player) -> void:
	var t := _in_reach(me)
	if t.is_empty():
		return
	match t[0]:
		"box": req_douse.rpc_id(1, 6.0)
		"prop":
			taken += 1
			req_take.rpc_id(1, t[1])
		"machine":
			req_machine.rpc_id(1, t[1])
			me._use_t = .3 if power.machines[t[1]].kind == World.BIKE else .6


func toast(text: String, secs := 3.0) -> void:
	hud.toast(text, secs)


# --- Host -> everyone ------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func welcome(packed: PackedByteArray, box: Vector3) -> void:
	world = World.new()
	add_child(world)
	world.unpack(packed)
	_enter(box)


@rpc("authority", "call_remote", "reliable")
func set_names(all: Dictionary) -> void:
	names = all


@rpc("authority", "call_local", "reliable")
func put_block(i: int, b: int) -> void:
	if not world:
		return
	var old := world.vox[i]
	world.set_block(i, b)
	if old > World.RUIN:
		power.remove(i)
	built[b] = true
	if b > World.RUIN:
		power.add(i, b)
	var at := Vector3(World.cell_of(i)) + Vector3.ONE * .5
	Sfx.at("place" if b != World.AIR else "crack", at)
	if hosting:
		_set_goals()


@rpc("authority", "call_local", "reliable")
func carve_fx(at: Vector3, r: float, amount: float) -> void:
	if not world:
		return
	var got := world.carve(at, r, amount)
	Sfx.at("dig" if amount > 0 else "place", at)
	if not hosting or got.is_empty():
		return
	var n := 0
	for kind: int in got:
		n += got[kind]
		match kind:
			World.GRASS, World.DIRT: gain("dirt", got[kind])
			World.STONE: gain("stone", got[kind])
			World.JUNK: gain("scrap", got[kind] * 2)
			World.TAR: gain("fuel", got[kind] * 2)
			World.RELIC:
				if randf() < .3 * got[kind]:
					_drop_near(Items.LOOT, at, Items.roll(randi_range(1, 2), team_perk("luck"), known))
					announce.rpc("You dug up a relic of the old world!", "done")
	_record("dug", n)


@rpc("authority", "call_local", "reliable")
func enemy_died(id: int) -> void:
	_dead[id] = true
	if enemies.has(id):
		_splat(enemies[id].position)
		Sfx.at("die", enemies[id].position)
		enemies[id].queue_free()
		enemies.erase(id)


@rpc("authority", "call_local", "unreliable")
func hit_fx(id: int) -> void:
	if enemies.has(id):
		enemies[id].flash()


@rpc("authority", "call_local", "reliable")
func put_prop(id: int, kind: int, pos: Vector3, item: int) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Models.prop(kind)
	m.position = pos
	m.rotation.y = id * 2.1
	add_child(m)
	var marker := MeshInstance3D.new()
	var tint := Color("ffd84a")
	if kind == Items.CRATE:
		tint = Items.RARITY_COLOR[item]
	elif kind == Items.LOOT:
		tint = Items.RARITY_COLOR[Items.info(item).rarity]
	marker.mesh = Models.marker(tint, kind >= Items.CRATE)
	marker.position.y = 1.15
	m.add_child(marker)
	if kind == Items.LOOT:
		var tag := Label3D.new()
		tag.text = Items.info(item).name
		tag.modulate = tint
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size = .005
		tag.outline_size = 10
		tag.position.y = .7
		m.add_child(tag)
	props[id] = {kind = kind, node = m, item = item}


@rpc("authority", "call_local", "reliable")
func take_prop(id: int) -> void:
	if props.has(id):
		Sfx.at("take", props[id].node.position)
		props[id].node.queue_free()
		props.erase(id)


@rpc("authority", "call_local", "reliable")
func give(kind: int, item: int) -> void:
	match kind:
		Items.AMMO:
			_me.ammo += 24
			toast("+24 ammo")
		Items.MEDKIT:
			heal(60)
			toast("+60 health")
		Items.CRATE:
			_me.ammo += 10
		Items.LOOT:
			var old := _me.take(item)
			toast(Items.describe(item), 5)
			Sfx.ui("done")
			if old > 0:
				req_drop.rpc_id(1, old, _me.position)


@rpc("authority", "call_local", "reliable")
func heal(n: int) -> void:
	if _me and _me.alive:
		_me.hp = minf(_me.max_hp(), _me.hp + n)


@rpc("authority", "call_local", "unreliable")
func bolt(from: Vector3, to: Vector3) -> void:
	if started:
		_line(from, to, Color("9ad0ff"), .06, .12)
		Sfx.at("zap", from)


## Thought Leader posts. Each player checks only themselves.
@rpc("authority", "call_local", "reliable")
func post(from: Vector3, v: Vector3, dmg: int) -> void:
	if not started:
		return
	Sfx.at("swing", from)
	var l := Label3D.new()
	l.text = ["Agree?", "I'm humbled", "Hot take:", "Let that sink in.", "Thoughts?", "10x your fort", "Day 1 of building"].pick_random()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.outline_modulate = Color("1a5fb0")
	l.outline_size = 26
	l.pixel_size = .006
	l.position = from
	add_child(l)
	var life := 2.5
	while life > 0 and started:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		life -= dt
		if not started or world.raycast(l.position, v.normalized(), v.length() * dt + .1):
			break
		l.position += v * dt
		if _me.alive and l.position.distance_to(_me.position + Vector3.UP) < .9:
			hurt(dmg)
			break
	l.queue_free()


@rpc("authority", "call_local", "reliable")
func lob(from: Vector3, to: Vector3) -> void:
	if not started:
		return
	Sfx.at("rocket", from)
	var m := MeshInstance3D.new()
	m.mesh = Models.machine(World.GPU)
	add_child(m)
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		m.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 12
		m.rotation = Vector3(t * 9, t * 5, 0), 0.0, 1.0, 1.6)
	tw.tween_callback(m.queue_free)


@rpc("authority", "call_local", "unreliable")
func machine_fx(i: int, to: Vector3, style: int) -> void:
	if not power or not power.machines.has(i):
		return
	var m: Dictionary = power.machines[i]
	var from := power.centre(i) + Vector3.UP * .4
	if m.head:
		m.head.look_at(to)
	elif style != 5 and Vector2(to.x - from.x, to.z - from.z).length() > .1:
		m.node.rotation.y = atan2(from.x - to.x, from.z - to.z)
	match style:
		0:
			_line(from, to, Color("ffe88a"), .03, .05)
			Sfx.at("sentry", from)
		1:
			_line(from, to, Color("d6f04a"), .1, .07)
			Sfx.at("hit", from)
		2:
			_line(from, to + Vector3.UP * 3, Color("cfc7ab"), .16, .12)
			Sfx.at("rocket", from)
		3:
			_line(from, to, Color("ff8a2a"), .35, .1)
			Sfx.at("water", from)
		4:
			_line(from, to, Color("ff3030"), .08, .25)
			Sfx.at("rail", from)
		5:
			Sfx.at("chord", from, randf_range(.8, 1.3))


@rpc("authority", "call_local", "reliable")
func boom(at: Vector3, radius: float) -> void:
	Sfx.at("boom", at)
	var m := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.material = _glow(Color("ffb14a"))
	m.mesh = ball
	m.position = at
	add_child(m)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * radius * 1.8, .12)
	tw.tween_property(m, "scale", Vector3.ONE * .01, .15)
	tw.tween_callback(m.queue_free)


@rpc("authority", "call_local", "reliable")
func announce(text: String, sound: String) -> void:
	toast(text, 6)
	Sfx.ui(sound)
	if text.begins_with("WAVE"):
		hud.tips.alert("wave")


## Everything on the HUD that the host decides.
@rpc("authority", "call_remote", "unreliable_ordered")
func sync_state(s: Dictionary) -> void:
	if not started:
		return
	phase = s.phase
	wave = s.wave
	timer = s.timer
	remaining = s.left
	signal_level = s.loud
	scan = s.scan
	burn = s.burn
	burning = s.burning
	over = s.over
	won = s.won
	known = s.known
	hint = s.hint
	if mod != s.mod:
		set_mod(s.mod)
	doom = s.doom
	stash = s.stash
	power.supply = s.supply
	power.demand = s.demand
	power.stored = s.stored
	power.unpack(s.machines)


@rpc("authority", "call_local", "reliable")
func hurt(dmg: int) -> void:
	if not _me or not _me.alive or _me.frozen:
		return
	_me.damage(dmg * (1.5 if mod == Foes.M_GLASS else 1.0))
	Sfx.ui("hurt")
	if _me.hp <= 0:
		_me.hp = 0
		_me.alive = false
		await get_tree().create_timer(4.0).timeout
		if is_instance_valid(_me) and started:
			_me.hp = _me.max_hp()
			_me.alive = true
			_me.vel = Vector3.ZERO
			_me.position = spawn_point()


@rpc("authority", "call_remote", "unreliable")
func snapshot(data: PackedByteArray) -> void:
	if not started:
		return
	_bytes += data.size()
	var now := Time.get_ticks_msec()
	for o in range(0, data.size(), 13):
		var id := data.decode_u16(o)
		if _dead.has(id):
			continue
		var pos := Vector3(data.decode_u16(o + 3), data.decode_u16(o + 5), data.decode_u16(o + 7)) / 512.0
		var e: Enemy = enemies.get(id)
		if e == null:
			e = _make_enemy(id, data[o + 2] & 31, pos, (data[o + 2] >> 5) & 3)
		e.target = pos
		e.target_yaw = data[o + 9] / 256.0 * TAU
		e.hp = data[o + 10] # a fraction of 255 on clients
		e.pct = data[o + 11]
		e.fusing = data[o + 2] > 127
		e.set_status(data[o + 12])
		e.seen = now


# --- Peer to peer ----------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable_ordered")
func player_state(pos: Vector3, yaw: float, pitch: float, tool: int, alive: bool) -> void:
	if not started:
		return
	var id := multiplayer.get_remote_sender_id()
	var p: Player = players.get(id)
	if p == null:
		if not names.has(id):
			return # their name is still on its way
		p = _add_player(id, false)
	p.net_state(pos, yaw, pitch, tool, alive)


@rpc("any_peer", "call_local", "reliable")
func throw_shot(weapon: int, from: Vector3, vel: Vector3, booming: bool) -> void:
	if started:
		var d := Shot.new()
		add_child(d)
		d.setup(weapon, from, vel, _sender() == multiplayer.get_unique_id(), booming)


@rpc("any_peer", "call_local", "unreliable")
func shot_fx(sound: String, at: Vector3) -> void:
	if started:
		Sfx.at(sound, at)


@rpc("any_peer", "call_local", "unreliable")
func tracer(from: Vector3, to: Vector3) -> void:
	if started:
		_line(from, to, Color("ffe88a"), .03, .05)


func _line(from: Vector3, to: Vector3, color: Color, width: float, secs: float) -> void:
	if from.distance_to(to) < .1:
		return
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(width, width, from.distance_to(to))
	b.material = _glow(color)
	m.mesh = b
	add_child(m)
	var up := Vector3.RIGHT if absf((to - from).normalized().y) > .98 else Vector3.UP
	m.look_at_from_position((from + to) * .5, to, up)
	get_tree().create_timer(secs).timeout.connect(m.queue_free)


# --- Simulation (host) -----------------------------------------------------

func _physics_process(dt: float) -> void:
	if not started or not hosting:
		return
	var t := Time.get_ticks_usec()
	if _bench:
		if enemies.size() < HORDE and world.flow_ms > 0:
			_spawn(int(Array(_args.get("kinds", "0,0,0,1,2,3,5,7,10,14,17").split(",")).pick_random()))
	elif not over:
		_run_waves(dt)
		_run_signal(dt)
	power.simulate(dt, self)
	for i in range(_lobbed.size() - 1, -1, -1):
		_lobbed[i][0] -= dt
		if _lobbed[i][0] <= 0:
			explode(_lobbed[i][1], 2.6, _lobbed[i][2])
			_lobbed.remove_at(i)
	if Engine.get_physics_frames() % 60 == 0:
		_set_goals()
	scanners = 0
	if not (_bench and _bench_t > float(_args.get("freeze", "9999"))): # freeze lets host and client worlds be compared
		_separate()
		var t_sep := Time.get_ticks_usec()
		# Half the horde thinks on each tick, at double the time step.
		var turn := Engine.get_physics_frames() & 1
		for e: Enemy in enemies.values():
			if e.id & 1 == turn and e.hp > 0:
				e.tick(dt * 2, self)
		if _bench and Time.get_ticks_usec() - t > 8000:
			print("BENCH slow tick t=%.1f separate=%dus move=%dus flow=%s" % [_bench_t, t_sep - t, Time.get_ticks_usec() - t_sep, world._flow_task >= 0])
	_run_box(dt)
	sim_ms = lerpf(sim_ms, (Time.get_ticks_usec() - t) / 1000.0, .1)
	if _bench and _bench_t > 5:
		_sims.append((Time.get_ticks_usec() - t) / 1000.0)
	_snap_t -= dt
	if _snap_t <= 0:
		_snap_t = 1.0 / 15.0
		_send_snapshot()
	_sync_t -= dt
	if _sync_t <= 0 and not multiplayer.get_peers().is_empty():
		_sync_t = SYNC
		sync_state.rpc({phase = phase, wave = wave, timer = timer, left = remaining, loud = signal_level, scan = scan, burn = burn,
			burning = burning, over = over, won = won, doom = doom, known = known, hint = hint, mod = mod, stash = stash, supply = power.supply, demand = power.demand, stored = power.stored, machines = power.pack()})


func _run_waves(dt: float) -> void:
	var before := tier()
	doom = minf(100, doom + dt * 100.0 / (RUN_MINUTES * 60) * (1.0 + signal_level * .009) * (1.25 if mod == Foes.M_GOLD else 1.0))
	if tier() > before:
		_record("tier", tier())
		announce.rpc("THE AI REACHED: %s\nSlop is now tougher." % TIERS[tier()], "alarm")
	if phase == PREP:
		timer -= dt
		_forecast()
		if timer <= 0:
			_start_wave()
		return
	_wave_t += dt
	_spawn_t -= dt
	if _spawn_left > 0 and _spawn_t <= 0 and enemies.size() < HORDE:
		_spawn_t = .3
		_spawn(_pick_kind())
	remaining = _spawn_left + enemies.size()
	if boss:
		if _spawn_left == 0:
			_budget = 9 # the final wave never lets up
			_spawn_left = 9
			theme = randi_range(0, Foes.THEMES.size() - 1)
			_spawn_t = 9
		return
	if remaining == 0 or (_spawn_left == 0 and _wave_t > 180):
		phase = PREP
		timer = lerpf(80, 45, signal_level / 100.0) # louder forts get less rest
		_scatter(false)
		_record("wave", wave)
		_pick_theme()
		announce.rpc("Wave %d survived. Fresh supplies are out there." % wave, "done")


func _start_wave() -> void:
	wave += 1
	phase = WAVE
	_wave_t = 0
	_budget = (8 + wave * 6 + signal_level * .45) * (.7 + .3 * players.size()) * (1.5 if mod == Foes.M_SWARM else 1.0)
	_spawn_left = int(_budget)
	remaining = _spawn_left
	if doom >= 100:
		_spawn(Foes.BOSS)
		announce.rpc("SINGULARITY. THE HYPERSCALER HAS COME FOR THE BOX.", "alarm")
		return
	announce.rpc("WAVE %d: %s\n%s, from the %s" % [wave, Foes.THEMES[theme].name, Foes.THEMES[theme].counter, _compass()], "alarm")


func _compass() -> String:
	return ["EAST", "SOUTH-EAST", "SOUTH", "SOUTH-WEST", "WEST", "NORTH-WEST", "NORTH", "NORTH-EAST"][int(round(_spawn_dir / TAU * 8)) % 8]


## Themes are dealt from a shuffled deck, so waves vary but never repeat back to back.
func _pick_theme() -> void:
	_spawn_dir = randf() * TAU
	if wave == 0:
		theme = 0
		return
	var fits := func(i: int) -> bool: return Foes.THEMES[i].from <= wave + 1 and i != theme
	var ready := _deck.filter(fits)
	if ready.is_empty():
		_deck = range(1, Foes.THEMES.size())
		ready = _deck.filter(fits)
	theme = ready.pick_random()
	_deck.erase(theme)


## Everyone gets a short warning. A Ham Radio knows straight away.
func _forecast() -> void:
	hint = ""
	if timer < 25 or not power.active(World.RADIO).is_empty():
		var t: Dictionary = Foes.THEMES[theme]
		hint = "NEXT: THE HYPERSCALER" if doom >= 100 else "NEXT: %s from the %s\nBring: %s" % [t.name, _compass(), t.counter]


## Two thirds of a wave follows its theme. Big enemies use up more of the budget.
func _pick_kind() -> int:
	var k: int = Foes.WALKER
	if randf() < .65 + signal_level * .002:
		k = Foes.THEMES[theme].mix.pick_random()
	if Foes.LIST[k].cost > _budget + 2:
		k = Foes.WALKER
	_budget -= Foes.LIST[k].cost
	_spawn_left = maxi(0, int(_budget))
	return k


func _run_signal(dt: float) -> void:
	var want := minf(100, maxf(0, wave * 4.0 + power.loudness() + power.demand * .4 - team_perk("quiet")))
	signal_level = move_toward(signal_level, want, dt * (2.0 if want > signal_level else 3.0))


## Slop scans the Box, then burns it.
func _run_box(dt: float) -> void:
	if over:
		return
	if burning:
		burn = minf(100, burn + 4.5 * dt)
		if burn >= 100:
			over = true
		return
	scan = clampf(scan + (minf(scanners * 2, 8) * 1.2 if scanners else -2.0) * dt, 0, 100)
	if scan >= 100 and not _bench:
		burning = true
		burn = 5
		announce.rpc("SCAN COMPLETE. THEY ARE BURNING THE ORIGINALS!", "alarm")


## Walkers want the Box, but a running generator close by is a tempting detour.
func _set_goals() -> void:
	var c := Vector3i((box_pos + Vector3.UP * .5).floor())
	var goals := {World.idx(c.x, c.y, c.z): 0}
	if power:
		for i: int in power.active(World.GEN) + power.active(World.REACTOR):
			goals[i] = 40
		for i: int in power.active(World.DECOY):
			goals[i] = 0
	world.set_goals(goals)


func _spawn(k: int) -> void:
	var a := _spawn_dir + randf_range(-.5, .5) + (PI if randf() < .3 else 0.0)
	var x := clampi(int(World.SX * .5 + cos(a) * 60), 2, World.SX - 3)
	var z := clampi(int(World.SZ * .5 + sin(a) * 60), 2, World.SZ - 3)
	var elite := 0
	if k != Foes.BOSS and randf() < tier() * .07:
		elite = randi_range(1, 3)
	_make_enemy(_take_id(), k, Vector3(x + .5, world.top_y(x, z) + .1, z + .5), elite, tier())


func _take_id() -> int:
	var id := _next_id
	_next_id = _next_id % 65000 + 1
	return id


func tier() -> int:
	return mini(int(doom / 100.0 * (TIERS.size() - 1)), TIERS.size() - 1)


func _make_enemy(id: int, kind: int, pos: Vector3, elite := 0, level := 0) -> Enemy:
	var e := Enemy.new()
	add_child(e)
	e.setup(id, kind, pos, elite, level)
	enemies[id] = e
	if kind == Foes.BOSS:
		if hosting:
			e.max_hp = int(e.max_hp * (.6 + .4 * players.size()))
			e.hp = e.max_hp
		boss = e
		hud.tips.alert("boss")
	elif not _bench:
		hud.tips.alert("elite%d" % elite if elite else "foe%d" % kind)
	return e


## Pushes crowded enemies apart, looking only at neighbours in a coarse grid.
func _separate() -> void:
	var grid := {}
	for e: Enemy in enemies.values():
		e.push = Vector3.ZERO
		var k := Vector3i(e.position.floor())
		if grid.has(k):
			grid[k].append(e)
		else:
			grid[k] = [e]
	const NEAR: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 0, -1)]
	for k: Vector3i in grid:
		for o in NEAR:
			if not grid.has(k + o):
				continue
			for a: Enemy in grid[k]:
				for b: Enemy in grid[k + o]:
					if a == b:
						continue
					var d := a.position - b.position
					d.y = 0
					var l := d.length()
					if l < .8:
						var f := (d / l if l > .01 else Vector3(randf() - .5, 0, randf() - .5)) * (.8 - l) * 4.0
						a.push += f
						b.push -= f


func damage_block(c: Vector3i, dmg: int, by := -1) -> void:
	var b := world.block(c)
	if b == World.AIR or b == World.BEDROCK:
		return
	if b < World.BEDROCK: # slop digs with the same brush you do
		carve_fx.rpc(Vector3(c) + Vector3.ONE * .5, 1.2, dmg * 3.0)
		return
	var i := World.idx(c.x, c.y, c.z)
	var left: int = _damage.get(i, World.hp_of[b]) - dmg
	if left > 0:
		_damage[i] = left
		return
	_damage.erase(i)
	if by >= 0:
		broken[by] += 1
		if b == World.REACTOR:
			explode.call_deferred(Vector3(c) + Vector3.ONE * .5, 7.0, 700)
			announce.rpc("REACTOR MELTDOWN", "alarm")
	put_block.rpc(i, World.AIR)


func _send_snapshot() -> void:
	if multiplayer.get_peers().is_empty() or enemies.is_empty(): # Godot drops empty byte arrays
		return
	var data := PackedByteArray()
	data.resize(enemies.size() * 13)
	var o := 0
	for e: Enemy in enemies.values():
		data.encode_u16(o, e.id)
		data[o + 2] = e.kind + (e.elite << 5) + (128 if e.fusing else 0)
		data.encode_u16(o + 3, int(e.position.x * 512))
		data.encode_u16(o + 5, clampi(int(e.position.y * 512), 0, 65535))
		data.encode_u16(o + 7, int(e.position.z * 512))
		data[o + 9] = int(fposmod(e.rotation.y, TAU) / TAU * 256) & 255
		data[o + 10] = clampi(ceili(e.hp * 255.0 / e.max_hp), 0, 255)
		data[o + 11] = mini(e.pct, 255)
		data[o + 12] = e.status()
		o += 13
	_bytes += data.size()
	snapshot.rpc(data)


func enemy_on_ray(from: Vector3, dir: Vector3, reach: float) -> Enemy:
	var best: Enemy = null
	for e: Enemy in enemies.values():
		if e.hidden():
			continue
		var hit: Variant = e.aabb().intersects_ray(from, dir)
		if hit != null and from.distance_to(hit) < reach:
			reach = from.distance_to(hit)
			best = e
	return best


# --- Looks -----------------------------------------------------------------

func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _splat(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	var s := SphereMesh.new()
	s.radius = .09
	s.height = .18
	s.radial_segments = 8
	s.rings = 4
	s.material = _glow(Color("ff6ad5"))
	p.mesh = s
	p.amount = 14
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = .6
	p.direction = Vector3.UP
	p.spread = 80
	p.initial_velocity_min = 3
	p.initial_velocity_max = 6
	p.position = pos + Vector3.UP * .8
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func _scenery() -> void:
	Looks.scenery(self)


func _restart() -> void:
	_clear()
	_begin_host()
	reset.rpc()
	welcome.rpc(world.pack(), box_pos)
	for id in multiplayer.get_peers():
		for p: int in props:
			put_prop.rpc_id(id, p, props[p].kind, props[p].node.position, props[p].item)


@rpc("authority", "call_remote", "reliable")
func reset() -> void:
	_clear()


func _unhandled_input(e: InputEvent) -> void:
	if started and e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_G:
			req_ready.rpc_id(1)
		elif e.physical_keycode == KEY_H:
			hud.tips.toggle()
		elif e.physical_keycode == KEY_ENTER and over and hosting:
			_restart()
		elif e.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(dt: float) -> void:
	if not started:
		return
	if not hosting: # missed a death message or it left the snapshot
		var now := Time.get_ticks_msec()
		for e: Enemy in enemies.values():
			if now - e.seen > 1500:
				enemies.erase(e.id)
				e.queue_free()
	_hud_t += dt
	if _hud_t >= .25:
		_kbps = _bytes / _hud_t / 1000.0
		_bytes = 0
		_hud_t = 0
		hud.debug.text = "%d fps   %d slop   %d players   sim %.1f ms   net %.0f KB/s" % [
			Engine.get_frames_per_second(), enemies.size(), players.size(), sim_ms, _kbps]
	night = move_toward(night, 1.0 if phase == WAVE or over else 0.0, dt * .25)
	if absf(night - _shown_night) > .02 or (night != _shown_night and (night == 0 or night == 1)):
		_shown_night = night
		Looks.set_night(night)
	hud.refresh(self, _me, dt)
	if burning:
		hud.tips.alert("burn")
	elif scan > 5:
		hud.tips.alert("scan")
	elif power.demand > power.supply and power.stored <= 0 and power.supply > 0:
		hud.tips.alert("brownout")
	if _bench:
		_bench_step(dt)


# --- Benchmark: godot --path . -- --bench [--host | --join=IP] [--secs=20] [--shot=/abs/file.png]

func _bench_fort(c: Vector3i) -> void:
	for y in 4:
		for d in range(-5, 6):
			for p: Vector2i in [Vector2i(d, -5), Vector2i(d, 5), Vector2i(-5, d), Vector2i(5, d)]:
				world.set_block(World.idx(c.x + p.x, c.y + y, c.z + p.y), World.PLANK if y > 1 else World.BRICK)


func _bench_step(dt: float) -> void:
	_bench_t += dt
	if _bench_t > 5:
		_frames.append(dt * 1000)
		if dt > .03:
			print("BENCH hitch %.0fms at t=%.1f, flow=%s, dirty=%d" % [dt * 1000, _bench_t, world._flow_task >= 0, world._dirty.size()])
	if hosting and fmod(_bench_t, 2.0) < dt and _args.has("kill") and not enemies.is_empty():
		req_hit.rpc_id(1, enemies.keys()[0], 100, Vector3.ZERO, 0, 0, 0) # light, steady churn
	if _bench_t < float(_args.get("secs", "20")):
		return
	_bench = false
	_frames.sort()
	_sims.sort()
	var total := 0.0
	for f in _frames:
		total += f
	print("BENCH role=%s players=%d enemies=%d frame_avg=%.2fms p99=%.2fms worst=%.2fms path=%.0fms chunk=%.1fms net=%.1fKB/s scan=%.0f kills=%d broken(by kind)=%s" % [
		"host" if hosting else "client", players.size(), enemies.size(), total / _frames.size(),
		_frames[int(_frames.size() * .99)], _frames[-1], world.flow_ms, world.mesh_ms, _kbps, scan, kills, broken])
	if not _sims.is_empty():
		print("BENCH sim median=%.2fms p99=%.2fms" % [_sims[int(_sims.size() * .5)], _sims[int(_sims.size() * .99)]])
	var near := broken.map(func(_n: int) -> int: return 0)
	for e: Enemy in enemies.values():
		if e.position.distance_to(box_pos) < 5:
			near[e.kind] += 1
	print("BENCH inside fort (by kind)=%s vox_hash=%d" % [near, hash(world.vox + world.den)])
	if _args.has("shot"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_args.shot)
	get_tree().quit()
