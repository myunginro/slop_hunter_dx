class_name Game
extends Node3D
## The fun test: carry the books somewhere, forage, build, power up, get loud, survive.
## The host owns blocks, enemies, power, supplies and the Box. Each player owns their own movement.

const PORT := 19990
const HORDE := 140 # most slop alive at once
const SYNC := .2
const BOOKS := 10 # boxes you start with. More are out there
const GETAWAY := 62.0 # with no rack around to run to, a thief this far out is gone for good
const SETTLE := 300.0 # seconds to find a spot for the base
const BACK := 12 # how much a player can carry, in Items.HEFT
const CREW := 2 # rescued people who will follow one player
const RUN_MINUTES := 22.0 # time to the Singularity at zero Signal; high Signal nearly halves it
const TIERS: Array[String] = ["AUTOCOMPLETE", "CHATBOT", "AGENTIC", "A.G.I.", "SUPERINTELLIGENCE", "RECURSIVE SELF-IMPROVEMENT", "SINGULARITY"]

enum { PREP, WAVE, ROAM } # ROAM: nobody has put the books down yet

static var inst: Game

var world: World
var power: Power
var hud: Hud
var phase := PREP
var wave := 0
var timer := 120.0
var remaining := 0
var signal_level := 0.0 # 0..100: how loudly the fort announces itself
var stash := Items.start()
var props := {} # id -> {kind, node}
var over := false
var won := false
var mod := 0 # this run's rule change, an index into Foes.MODS
var gravity := 1.0
var theme := 0 # index into Foes.THEMES
var threat := {} # what we know about the next wave: name, mix, dir, counter
var known: Array = Builds.starters() # blueprints the team can build
var perks := {} # peer -> gear stats the host needs
var doom := 0.0 # 0..100: how close the AI is to the Singularity
var boss: Enemy
var boss_kind := Foes.BOSS # host: who shows up at the end of this run
var finale := false # host: the last boss is here
var _funded := {}
var watched := {} # host: peer -> seconds left of Spyware reporting them
var taken := 0 # supplies picked up by this player, for the tutorial
var built := {} # block kinds that exist, for the tutorial
var night := 0.0
var players := {} # peer id -> Player
var enemies := {} # enemy id -> Enemy
var names := {}
var box_pos := Vector3.ZERO
var books := BOOKS # boxes standing in the tower, or on the holder's back before there is one
var hoard := Items.nothing() # what else has been added to the pile. Kept, never spent
var carried := {} # peer -> boxes on that player's back
var haul := {} # peer -> {kept thing: how many} on that player's back
var holder := 1 # who has the pile until it is put down. The host at first
var loose := {} # host: prop id -> kind, of stolen or dropped things lying around
var hunters := {} # host: peer -> how many slop are after them
var unguarded := false # host: nobody is near the tower
var started := false
var hosting := false # cached: asking the multiplayer API after a disconnect is an error
var sim_ms := 0.0
var kills := 0
var broken: Array[int] = [] # blocks destroyed, by enemy kind

const TAUNT := 4.0 # seconds
var _me: Player
const Sandbox := preload("res://scripts/sandbox.gd")
var sandbox: Sandbox # set while in the practice range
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
var _crew := {} # peer -> experts following them
var horde: Horde # host: who is out there, and when more come
var _start := Vector3.ZERO # where the team arrives
var _site := Vector3.INF # where engineers are heading to build
var _site_t := 0.0
var _steal_t := 0.0
var _cried := -99999 # when we last shouted about a thief
var horn_t := 0.0 # seconds until a Vuvuzela works again, shared by all of them
var _sync_t := 0.0
var _shown_night := -1.0
var _snap_t := 0.0
var _damage := {}
var fort: Fort
var stacks: Stacks # the server and stove under the book tower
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
	broken.resize(Foes.LIST.size())
	_scenery()
	add_child(Sfx.new())
	hud = Hud.new()
	add_child(hud)
	hud.solo.connect(_solo)
	hud.sandbox.connect(_sandbox)
	hud.host.connect(_host)
	hud.join.connect(_join)
	hud.settings.leave.connect(_to_menu.bind(""))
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


func _sandbox() -> void:
	sandbox = Sandbox.new()
	add_child(sandbox)
	_solo()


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
	hud.card.clear()
	hud.consent.clear()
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
	_funded.clear()
	_damage.clear()
	if sandbox:
		sandbox.queue_free()
		sandbox = null
		Looks.studio(self, false)
		_shown_night = -1
	if world:
		world.queue_free()
		world = null
	horde = null
	fort = null # goes with the world
	stacks = null
	if power:
		power.queue_free()
		power = null


func _begin_host() -> void:
	hosting = true
	phase = ROAM
	wave = 0
	timer = SETTLE
	signal_level = 0
	books = BOOKS
	hoard = Items.nothing()
	haul.clear()
	holder = 1
	carried.clear()
	loose.clear()
	hunters.clear()
	over = false
	won = false
	doom = 0
	_spawn_left = 0
	stash = Items.start()
	known = Builds.starters()
	_deck.clear()
	boss_kind = [Foes.BOSS, Foes.CEO].pick_random()
	finale = false
	watched.clear()
	_lobbed.clear()
	_site = Vector3.INF
	horn_t = 0
	threat = {}
	_machines_built = 0
	set_mod(0 if _bench or sandbox or OS.get_cmdline_user_args().has("--test") else randi_range(0, Foes.MODS.size() - 1))
	if mod == Foes.M_SALE:
		for i in 4:
			_learn(Items.roll(1, 0, known), true)
	_pick_theme()
	world = World.new()
	add_child(world)
	if sandbox:
		world.flat(Sandbox.blocks())
	else:
		world.generate(int(_args.get("seed", str(randi() % 100000 if not _bench else 1999))), int(_args.get("spin", "0" if _bench or OS.get_cmdline_user_args().has("--test") else str(randi() % 4))))
	names[1] = hud.name_box.text # keep everyone else's across restarts
	@warning_ignore("integer_division")
	var c := Vector3i(World.SX / 2, 0, World.SZ / 2)
	c.y = world.top_y(c.x, c.z)
	_start = Vector3(c.x + .5, world.ground(c.x + .5, c.z + .5), c.z + .5)
	horde = Horde.new(self)
	_enter(_start, false)
	if sandbox:
		phase = PREP
	elif _bench or OS.get_cmdline_user_args().has("--settle"): # tests: the base stands where the team arrives
		settle(_start)
	if sandbox:
		sandbox.start(self, _me)
		Looks.studio(self, true)
		night = 0
		_shown_night = 0
		hud.banner("SANDBOX", "Scroll or 1-9: weapons    B: building creator    Esc: settings", Color("8fe6ff"))
		return
	if _bench:
		_bench_fort(c)
	else:
		_stock(true)
		horde.populate()
		if phase == ROAM:
			hud.banner("FIND A HOME FOR THE BOOKS", "They are on your back. Hold T to set them down, somewhere under open sky", Color("ffcf6a"))
		if mod:
			hud.banner("PATCH NOTES: " + Foes.MODS[mod].name, Foes.MODS[mod].text, Color("58c8ff"))


func _enter(box: Vector3, homed: bool) -> void:
	Models.warm_up()
	box_pos = box
	_start = box
	fort = Fort.new()
	fort.world = world
	world.add_child(fort)
	power = Power.new()
	add_child(power)
	for i in world.made:
		power.add(i, world.vox[i])
	if homed:
		_found_base(box)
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
	if hosting and id == holder and phase == ROAM:
		hand.rpc(1)


func spawn_point() -> Vector3:
	var near := box_pos
	if stacks == null and not sandbox: # no base yet: back to whoever has the books
		near = _start
		if players.has(holder) and players[holder].alive and players[holder].grounded():
			near = players[holder].position
	for n in 12:
		var a := randf() * TAU
		var p := near + Vector3(cos(a), 0, sin(a)) * (3.0 if n < 8 else 1.2)
		p.y = near.y + 1.0
		if world.open(p):
			p.y = world.floor_under(p) + .1
			if p.y > near.y - 3:
				return p
	return near + Vector3.UP * .2


# --- Founding the base --------------------------------------------------------

## What is wrong with putting the books down here, or "".
func site_why(p: Vector3) -> String:
	if p.x < 24 or p.z < 24 or p.x > World.SX - 24 or p.z > World.SZ - 24:
		return "Too close to the edge of the map"
	if Atlas.water(p.x, p.z) > p.y - .3:
		return "Books and water do not mix"
	for z in range(-2, 3):
		for x in range(-2, 3):
			var top := world.top_y(floori(p.x) + x, floori(p.z) + z)
			if top > p.y + 1.7:
				return "Too close to a tree" if world.block(Vector3i(floori(p.x) + x, top - 1, floori(p.z) + z)) == World.TRUNK else "The books need open sky above them"
			if top < p.y - 1.7:
				return "The ground is not level enough"
	return ""


## The holder puts the pile down.
@rpc("any_peer", "call_local", "reliable")
func req_settle(at: Vector3) -> void:
	var p: Player = players.get(_sender())
	if not hosting or phase != ROAM or p == null or _sender() != holder or p.position.distance_to(at) > 8:
		return
	var why := site_why(at)
	if why != "":
		note.rpc_id(_sender(), why)
		return
	settle.rpc(at)


## Time is up: right here, or as near as the sky allows.
func _settle_anyway() -> void:
	var p: Player = players.get(holder, _me)
	for ring in range(0, 60):
		for k in maxi(1, ring * 4):
			var q := p.position + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / maxi(1, ring * 4)) * ring * 1.5
			if q.x < 24 or q.z < 24 or q.x > World.SX - 24 or q.z > World.SZ - 24:
				continue
			q.y = world.ground(q.x, q.z)
			if site_why(q) == "":
				settle.rpc(q)
				return
	settle.rpc(_start)


@rpc("authority", "call_local", "reliable")
func settle(at: Vector3) -> void:
	if not started or stacks:
		return
	_found_base(at)
	phase = PREP
	timer = 180.0
	burst(at + Vector3.UP, Color("e6dcc0"), 30, 7.0)
	Sfx.at("smash", at)
	if hosting:
		_set_goals()
		horde.settled()
	hud.banner("PROTECT THE BOOKS", "Add what you find to the pile. Build, power up, get loud", Color("ffcf6a"))


func _found_base(at: Vector3) -> void:
	box_pos = at
	world.focus(at)
	var tower := BookTower.new()
	tower.position = at
	world.add_child(tower)
	stacks = Stacks.new()
	stacks.position = at
	world.add_child(stacks)
	power._stale = true


## Someone else carries the books for a while.
@rpc("any_peer", "call_local", "reliable")
func req_hand(to: int) -> void:
	if not hosting or phase != ROAM or not players.has(to) or _sender() != holder or players[to].position.distance_to(players[holder].position) > 6:
		return
	hand.rpc(to)


@rpc("authority", "call_local", "reliable")
func hand(to: int) -> void:
	holder = to
	if started:
		hud.banner("THE BOOKS ARE ON YOUR BACK" if to == multiplayer.get_unique_id() else "%s HAS THE BOOKS" % names.get(to, "Someone").to_upper(), "Hold T to set them down" if to == multiplayer.get_unique_id() else "They choose where the base goes", Color("8fd0ff"))
		Sfx.ui("take")


## Everything in the pile, as one number. It lets you build more, and it is why they come.
func score() -> int:
	var n: int = books * Items.WORTH.books
	for k: String in hoard:
		n += hoard[k] * Items.WORTH[k]
	return n


## Is the pile big enough for this? Nothing gets used up.
func meets(need: Dictionary) -> bool:
	for k: String in need:
		if kept(k) < need[k]:
			return false
	return true


func kept(k: String) -> int:
	return books if k == "books" else hoard.get(k, 0)


## How much a player has on their back.
func heft(peer: int) -> int:
	var n: int = carried.get(peer, 0) * Items.HEFT.books
	for k: String in haul.get(peer, {}):
		n += haul[peer][k] * Items.HEFT[k]
	return n


## Ground under the pile. Nothing digs or blows it away.
func _footing(c: Vector3) -> bool:
	return stacks != null and absf(c.x - box_pos.x) < 2.6 and absf(c.z - box_pos.z) < 2.6 and c.y < box_pos.y + .6 and c.y > box_pos.y - 4


# --- Client -> host --------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func hello(player_name: String) -> void:
	if not started or not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	print("Hello from ", id)
	names[id] = player_name.left(16)
	welcome.rpc_id(id, world.pack(), box_pos, fort.pack(), stacks != null, holder)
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


## Marks out a piece. It is only a plan until somebody hammers it together.
@rpc("any_peer", "call_local", "reliable")
func req_place(i: int, item: int, turned := 0) -> void:
	if not hosting or i < 0 or i >= world.vox.size() or item < 0 or item >= Builds.LIST.size() or not item in known or turned < 0 or turned > 3:
		return
	var info: Dictionary = Builds.LIST[item]
	if info.block == World.FILL or info.upgrade or info.tool:
		return
	var p := Fort.plan(world, World.cell_of(i), item, turned)
	if p.why != "" or _occupied(p.cells, p.blocks, false):
		return
	var bill := Builds.bill(p.blocks)
	if not affordable(bill):
		return
	if randf() * 100 >= perk(_sender(), "cheap"):
		for k: String in bill:
			stash[k] -= bill[k]
	put_site.rpc(p.cells, p.blocks, turned, Fort.effort(item))


## Is somebody standing where this would go?
func _occupied(cells: PackedInt32Array, blocks: PackedByteArray, bodies := true) -> bool:
	for k in cells.size():
		var cell := AABB(Vector3(World.cell_of(cells[k])), Vector3.ONE)
		if stacks and cell.intersects(AABB(box_pos - Vector3(.9, 0, .8), Vector3(1.8, 2.4, 1.6))):
			return true
		var b := blocks[k]
		if not bodies or b >= World.PLANK and World.solid_of[b] == 0:
			continue
		var shape := World.shape_of[b]
		var thin := shape not in [Fort.NONE, Fort.DECK] + Fort.SLOPED
		var solid: Array[AABB] = [AABB(Vector3.ZERO, Vector3.ONE)]
		if thin:
			solid = Fort.boxes(shape, fort.joins(World.cell_of(cells[k])) if shape in Fort.THIN else 0, world.face.get(cells[k], 0))
		for q in solid:
			q.position += cell.position
			if World.solid_of[b] & World.FOR_PLAYERS:
				for p: Player in players.values():
					if p.alive and q.intersects(AABB(p.position - Vector3(Player.HW, 0, Player.HW), Vector3(Player.HW * 2, Player.H, Player.HW * 2))):
						return true
			if World.solid_of[b] & World.FOR_SLOP:
				for e: Enemy in enemies.values():
					if q.intersects(e.aabb()) and not e.hidden():
						return true
	return false


@rpc("authority", "call_local", "reliable")
func put_site(cells: PackedInt32Array, blocks: PackedByteArray, turned: int, need: int) -> void:
	if not world:
		return
	for i in cells:
		world.set_block(i, World.SITE, turned)
	fort.open_site(cells, blocks, turned, need)
	Sfx.at("place", Vector3(World.cell_of(cells[0])))


## A wrench blow: builds a site, or mends what is damaged.
@rpc("any_peer", "call_local", "reliable")
func req_work(i: int) -> void:
	if not hosting:
		return
	if not fort.sites.has(i):
		if _damage.has(i) and i >= 0 and i < world.vox.size() and world.vox[i] > World.TRUNK:
			var most: int = World.hp_of[world.vox[i]]
			_damage[i] = mini(most, _damage[i] + ceili(most * .25))
			_show_wear(i)
			if _damage[i] >= most:
				_damage.erase(i)
		return
	var id: int = fort.sites[i]
	var job: Dictionary = fort.jobs[id]
	var done: int = job.done + (2 if home(Stacks.PEGBOARD) else 1)
	if done < job.need:
		worked.rpc(id, done)
		return
	var cells := PackedInt32Array(job.cells.keys())
	var blocks := PackedByteArray(job.cells.values())
	if _occupied(cells, blocks):
		note.rpc_id(_sender(), "Something is standing in the way")
		return
	for k in cells.size():
		put_block.rpc(cells[k], blocks[k], job.face)
		if blocks[k] >= World.GEN and blocks[k] < World.FILL:
			_machines_built += 1
			_record("machines", _machines_built)


@rpc("authority", "call_local", "reliable")
func worked(id: int, done: int) -> void:
	if fort: # not while still loading in
		fort.work(id, done)


@rpc("authority", "call_local", "reliable")
func note(text: String) -> void:
	Sfx.ui("deny")
	toast(text)


## Turns a patch of wall, or a run of pillar or beam, into the next tier.
@rpc("any_peer", "call_local", "reliable")
func req_upgrade(i: int) -> void:
	if not hosting or i < 0 or i >= world.vox.size():
		return
	var b := world.vox[i]
	var next := Fort.better(b, known)
	if next < 0:
		return
	var cost := Builds.unit(next)
	if not affordable(cost):
		note.rpc_id(_sender(), "Need " + Items.cost_text(cost))
		return
	var c := World.cell_of(i)
	var near := []
	for y in range(-1, 2):
		for z in range(-1, 2):
			for x in range(-1, 2):
				if world.block(c + Vector3i(x, y, z)) == b:
					near.append(c + Vector3i(x, y, z))
	near.sort_custom(func(p: Vector3i, q: Vector3i) -> bool: return (p - c).length_squared() < (q - c).length_squared())
	for q: Vector3i in near.slice(0, 6):
		if not affordable(cost):
			return
		for k: String in cost:
			stash[k] -= cost[k]
		var j := World.idx(q.x, q.y, q.z)
		put_block.rpc(j, next, world.face.get(j, 0))


## The torch. Works on plans too, so you can weld something before it has to hold itself up.
@rpc("any_peer", "call_local", "reliable")
func req_weld(i: int) -> void:
	if not hosting or i < 0 or i >= world.vox.size() or world.welds.has(i):
		return
	var b := world.vox[i]
	if fort.sites.has(i):
		b = fort.jobs[fort.sites[i]].cells[i]
	if not World.shape_of[b] in Fort.JOINED:
		return
	if stash.scrap < 1:
		note.rpc_id(_sender(), "Need 1 scrap")
		return
	stash.scrap -= 1
	welded.rpc(i)


@rpc("authority", "call_local", "reliable")
func welded(i: int) -> void:
	if not world:
		return
	world.welds[i] = true
	world.version += 1
	fort.set_weld(i, true)
	var at := Vector3(World.cell_of(i)) + Vector3.ONE * .5
	Sfx.at("zap", at)
	burst(at, Color("ffd27a"), 14, 5.0)


## Right click with the wrench: loosens a piece bit by bit, and pays back what it cost.
@rpc("any_peer", "call_local", "reliable")
func req_unbuild(i: int) -> void:
	if not hosting or i < 0 or i >= world.vox.size():
		return
	var b := world.vox[i]
	if fort.sites.has(i):
		var job: Dictionary = fort.jobs[fort.sites[i]]
		_refund(PackedByteArray(job.cells.values()))
		for j: int in job.cells.keys():
			put_block.rpc(j, World.AIR)
		return
	if b <= World.TRUNK or World.is_old(b) or b == World.SLAB:
		return
	var left: int = _damage.get(i, World.hp_of[b]) - ceili(World.hp_of[b] * .21)
	if left > 0:
		_damage[i] = left
		_show_wear(i)
		return
	_damage.erase(i)
	_refund(PackedByteArray([b]))
	put_block.rpc(i, World.AIR)


func _refund(blocks: PackedByteArray, part := 1.0) -> void:
	var bill := Builds.bill(blocks)
	for k: String in bill:
		gain(k, int(bill[k] * part))


func _show_wear(i: int) -> void:
	@warning_ignore("integer_division")
	var pct: int = ceili(_damage.get(i, 1 << 20) * 10.0 / World.hp_of[world.vox[i]]) * 10
	if fort.wear.get(i, 100) != mini(100, pct):
		worn.rpc(i, mini(100, pct))


@rpc("authority", "call_local", "reliable")
func worn(i: int, pct: int) -> void:
	if fort:
		fort.set_wear(i, pct)


@rpc("authority", "call_local", "reliable")
func creak(cells: PackedInt32Array, secs: float) -> void:
	if not fort:
		return
	fort.shake(cells, secs)
	var at := Vector3(World.cell_of(cells[0])) + Vector3.ONE * .5
	Sfx.at("crack", at)
	if _me and _me.position.distance_to(at) < 14 and secs > 1:
		toast("It is creaking! Prop it up or weld it")


## Part of a structure gives way.
@rpc("authority", "call_local", "reliable")
func collapse(cells: PackedInt32Array, lean: Vector3, pivot: Vector3) -> void:
	if not world:
		return
	var r := Rubble.new()
	world.add_child(r)
	r.setup(self, cells, lean, pivot)
	for i in cells:
		_empty(i)
		_damage.erase(i)
	if hosting:
		_set_goals()


func _empty(i: int) -> void:
	var old := world.vox[i]
	fort.close_site(i)
	fort.set_weld(i, false)
	fort.wear.erase(i)
	world.set_block(i, World.AIR)
	if old > World.RUIN and old < World.FILL:
		power.remove(i)


## Where the pieces came down. Whoever was underneath regrets it.
func rubble_landed(spots: PackedVector3Array, blocks: PackedByteArray) -> void:
	for p: Player in players.values():
		if p == _me and p.alive:
			for s in spots:
				if s.distance_to(p.position + Vector3.UP) < 1.4:
					hurt(25, s)
					break
	if not hosting:
		return
	_refund(blocks, .5)
	for e: Enemy in enemies.values().duplicate():
		var hit := 0.0
		for k in spots.size():
			if spots[k].distance_to(e.chest()) < 1.5 + e.girth():
				hit += Stress.weight(blocks[k]) * .6
		if hit > 0 and not e.hidden():
			hurt_enemy(e, int(minf(hit, 600)), true)


@rpc("any_peer", "call_local", "reliable")
func set_perks(p: Dictionary) -> void:
	if hosting:
		perks[_sender()] = p


## Is this tower upgrade built, with a fire under it?
func home(id: int) -> bool:
	return stacks != null and stacks.has(id)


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
	if b < World.TRUNK or b == World.SITE:
		return
	var inside := world.decor.scrap_in(i) if b == World.PROP else ""
	damage_block(World.cell_of(i), int(30 * clampf(bonus, 0, 2) * (1.0 + perk(_sender(), "dig") / 100)))
	if world.vox[i] != World.AIR:
		return
	match b:
		World.TRUNK: gain("wood", 10)
		World.RUIN:
			gain("stone", 1)
			if randf() < .4:
				gain("scrap", 1)
		World.PROP: gain(inside, randi_range(2, 5))
		_ when b >= World.OLD:
			if b in [World.SIDING, World.SIDING_BLUE, World.SIDING_GREEN, World.SIDING_RED, World.PLASTER, World.SILL_WOOD, World.BOARDS]:
				gain("wood", 1)
			elif b in [World.SHEET, World.GRATE, World.FENCE, World.RAIL, World.OFFICE_DARK]:
				gain("scrap", 1)
			elif b < World.TILT0 and b != World.GLASS or b == World.MASS or b == World.COLUMN:
				gain("stone", 2)
		_:
			_refund(PackedByteArray([b]), .5) # the wrench gets you all of it back


@rpc("any_peer", "call_local", "reliable")
func req_carve(at: Vector3, bonus: float, with: int) -> void:
	if not hosting or with not in [World.SHOVEL, World.PICK]:
		return
	carve_fx.rpc(at, 1.2, (24.0 if with == World.SHOVEL else 15.0) * clampf(bonus, 1, 2) * (1.0 + perk(_sender(), "dig") / 100), with)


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
	var who: Player = players.get(_sender())
	if e.foe.siege and who and who.position.distance_to(e.position) < 5.0 + e.girth(): # the reward for sallying out
		dmg = int(dmg * 2.5)
	e.add_pct(clampi(pct, 0, 40))
	e.provoke(who, dmg)
	if not e.foe.boss:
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
		blast(at, minf(radius, 10), clampi(dmg, 0, 2000), players.get(_sender()))


func blast(at: Vector3, radius: float, dmg: int, by: Player = null) -> void:
	boom.rpc(at, radius)
	for e: Enemy in enemies.values():
		var d := e.chest().distance_to(at) - e.girth()
		if d < radius and not e.hidden():
			var f := 1.0 - maxf(d, 0) / radius * .6
			e.add_pct(10)
			e.knock((e.chest() - at).normalized() * 9 * f + Vector3.UP * 4)
			e.provoke(by, int(dmg * f))
			hurt_enemy(e, int(dmg * f))


@rpc("any_peer", "call_local", "reliable")
func req_zap(id: int, dmg: int) -> void:
	if hosting and enemies.has(id):
		zap(enemies[id].chest() + Vector3.UP, enemies[id], 4, dmg)


## The Vape: everyone who saw that wants a word with you.
@rpc("any_peer", "call_local", "reliable")
func req_taunt(ids: PackedInt32Array) -> void:
	var who: Player = players.get(_sender())
	if not hosting or who == null:
		return
	var hit := PackedInt32Array()
	for id in ids:
		if enemies.has(id) and not enemies[id].hidden():
			enemies[id].enrage(who, TAUNT, self)
			hit.append(id)
	if not hit.is_empty():
		raging.rpc(hit)


@rpc("authority", "call_local", "reliable")
func raging(ids: PackedInt32Array) -> void:
	for id in ids:
		if enemies.has(id):
			enemies[id].show_rage(TAUNT)
	if not ids.is_empty() and enemies.has(ids[0]):
		say(enemies[ids[0]].chest() + Vector3.UP * 2, ["UGH.", "IS THAT BLUE RAZZ?", "GET THEM.", "NOT INDOORS!"].pick_random())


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
				if e.position.distance_to(at) < 9 and not e.foe.boss:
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


func _drop_near(kind: int, at: Vector3, item: int) -> int:
	var p := at
	var from := at + Vector3.UP * .6
	p.y = world.floor_under(at)
	for n in 16: # beside it, on the same floor, and not through a wall
		var a := randf() * TAU
		var q := at + Vector3(cos(a), 0, sin(a)) * randf_range(.9, 2.0 - n * .05)
		if q.x < 2 or q.z < 2 or q.x > World.SX - 2 or q.z > World.SZ - 2 or not world.open(q):
			continue
		var y := world.floor_under(q)
		if y < p.y - 1.2 or y > p.y + 1.2 or not world.raycast(from, (q + Vector3.UP * .6 - from).normalized(), from.distance_to(q + Vector3.UP * .6)).is_empty():
			continue
		p = Vector3(q.x, y, q.z)
		break
	return _add_prop(kind, p, item, at + Vector3.UP * .5)


## A found machine, or a blueprint the team does not have yet.
func _learn(code: int, quiet := false) -> void:
	@warning_ignore("integer_division")
	if code / 1000 == Items.PLAN and Builds.LIST[code % 1000].found:
		gain("k%d" % (code % 1000), 1)
		if not code % 1000 in known:
			known.append(code % 1000)
		if not quiet:
			announce.rpc("FOUND: %s\n%s" % [Items.info(code).name, Items.info(code).tip], "done")
	elif code / 1000 == Items.PLAN and not code % 1000 in known:
		known.append(code % 1000)
		if not quiet:
			announce.rpc("BLUEPRINT: %s\n%s" % [Items.info(code).name, Items.info(code).tip], "done")


func _record(what: String, n: int) -> void:
	if not _bench and not sandbox:
		record.rpc(what, n)


## Each player keeps their own long-term unlocks.
@rpc("authority", "call_local", "reliable")
func record(what: String, n: int) -> void:
	for code: int in Unlocks.record(what, n):
		hud.banner("UNLOCKED: " + Items.info(code).name, "It can now turn up in chests", Items.RARITY_COLOR[Items.info(code).rarity])
		Sfx.ui("done")


@rpc("authority", "call_local", "reliable")
func set_mod(m: int) -> void:
	mod = m
	gravity = .55 if m == Foes.M_MOON else 1.0


@rpc("any_peer", "call_local", "reliable")
func req_ready() -> void:
	if hosting and phase == PREP and not over and stacks:
		timer = minf(timer, 1.0)


@rpc("any_peer", "call_local", "reliable")
func req_take(id: int) -> void:
	if not hosting or not props.has(id):
		return
	var kind: int = props[id].kind
	if kind == Items.BOOKS:
		if heft(_sender()) + Items.HEFT.books > BACK:
			note.rpc_id(_sender(), "Your back is full. Take it to the pile first")
			return
		carried[_sender()] = carried.get(_sender(), 0) + 1
		loose.erase(id)
		take_prop.rpc(id, _sender())
		return
	if Items.PARTS.has(kind):
		var what: String = Items.PARTS[kind].key
		var load: Dictionary = haul.get_or_add(_sender(), {})
		if heft(_sender()) + Items.HEFT[what] > BACK or what == "expert" and load.get("expert", 0) >= CREW:
			note.rpc_id(_sender(), "Your back is full. Take it to the pile first" if what != "expert" else "Two is a crowd. Walk them home first")
			return
		load[what] = load.get(what, 0) + 1
		loose.erase(id)
		take_prop.rpc(id, _sender())
		if what == "expert":
			say.rpc(players[_sender()].position + Vector3.UP * 2.6, ["FINALLY, A PERSON", "IS THE INTERNET OVER?", "I KNOW HOW THAT WORKS", "DO YOU HAVE TEA?"].pick_random())
		return
	var item: int = props[id].item
	var at: Vector3 = props[id].node.position
	take_prop.rpc(id, _sender())
	if Items.PROPS[kind].has("gives"):
		var bonus := 1.0 + perk(_sender(), "forage") / 100
		if kind == Items.FUEL and mod == Foes.M_FUEL:
			bonus *= .5
		if home(Stacks.FOUND):
			bonus += .3
		for k: String in Items.PROPS[kind].gives:
			gain(k, roundi(Items.PROPS[kind].gives[k] * bonus))
	elif kind == Items.CRATE: # spill it on the floor so the team can argue
		give.rpc_id(_sender(), kind, 0)
		var ids := [_drop_near(Items.LOOT, at, Items.roll(item, team_perk("luck"), known))]
		if item >= 2:
			ids.append(_drop_near(Items.LOOT, at, Items.roll(item - 1, team_perk("luck"), known)))
		reveal.rpc_id(_sender(), ids)
	elif kind == Items.LOOT and item >= Items.PLAN * 1000:
		_learn(item)
	else:
		give.rpc_id(_sender(), kind, item)


@rpc("any_peer", "call_local", "reliable")
func req_shell() -> void:
	if hosting:
		stash.stone = maxi(0, stash.stone - 1)


@rpc("authority", "call_local", "reliable")
func rally(at: Vector3) -> void:
	if not started:
		return
	_me.rally = 15.0
	horn_t = 60.0
	Sfx.at("alarm", at, .5)
	hud.banner("CHARGE!", "Faster, tougher, harder melee", Color("e0862a"))


## E on a gun or an ammo pile: whatever ammo you can spare.
@rpc("any_peer", "call_local", "reliable")
func req_feed(i: int, have: int) -> void:
	if hosting:
		if power.machines.has(i) and power.machines[i].kind == World.CACHE and stash.scrap < 2:
			note.rpc_id(_sender(), "An Ammo Pile also takes 2 scrap")
			return
		var n := power.feed(i, have, self)
		if n > 0:
			fed.rpc_id(_sender(), n)


@rpc("authority", "call_local", "reliable")
func fed(n: int) -> void:
	if started and not sandbox:
		_me.ammo = maxi(0, _me.ammo - n)
	Sfx.ui("clack", 1.2)


## F with the wrench on a machine.
@rpc("any_peer", "call_local", "reliable")
func req_mark(i: int) -> void:
	if not hosting or not power.machines.has(i):
		return
	var m: Dictionary = power.machines[i]
	if not Power.grows(m.info) or m.mark >= Power.MARKS.size():
		return
	var next: Dictionary = Power.MARKS[m.mark]
	if not sandbox and not meets(next.need):
		note.rpc_id(_sender(), "The pile needs " + Items.cost_text(next.need))
		return
	if not affordable(next.cost):
		note.rpc_id(_sender(), "Need " + Items.cost_text(next.cost))
		return
	for k: String in next.cost:
		stash[k] -= next.cost[k]
	marked.rpc(i, m.mark + 1)


@rpc("authority", "call_local", "reliable")
func marked(i: int, n: int) -> void:
	if power and power.machines.has(i):
		power.set_mark(i, n)
		power.nudge(i)
		Sfx.at("done", power.centre(i))
		burst(power.centre(i), Items.RARITY_COLOR[n], 18, 5.0)


## A gun just clicked.
@rpc("authority", "call_local", "unreliable")
func dry(at: Vector3) -> void:
	if started:
		Sfx.at("deny", at)
		hud.tips.alert("dry")


@rpc("authority", "call_local", "unreliable")
func caffeinate() -> void:
	if started:
		_me.coffee = 30.0


@rpc("any_peer", "call_local", "reliable")
func req_machine(i: int) -> void:
	if hosting:
		stash.fuel -= power.use(i, stash.fuel)


func gain(what: String, n: int) -> void:
	stash[what] += n


func hurt_enemy(e: Enemy, dmg: int, by_launch := false) -> void:
	if not enemies.has(e.id):
		return
	e.hp -= dmg
	hit_fx.rpc(e.id)
	if e.hp <= 0 and sandbox: # no loot, no splitting, and another steps up
		enemy_died.rpc(e.id)
	elif e.hp <= 0:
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
				elif randf() < .3:
					_drop_near(Items.part(0), at, 0)
			if e.foe.siege: # wrecks are worth walking out for
				_drop_near(Items.SCRAP, at, 0)
				if e.pct >= 100:
					_drop_near(Items.SCRAP, at, 0)
					_drop_near(Items.GPU if randf() < .5 else Items.DRIVE, at, 0) # it was running on something
			if e.foe.cost >= 7 and (not e.foe.siege or e.pct >= 100):
				_drop_near(Items.CRATE, at, 1)
		if e.loot + e.billed > 0:
			gain("scrap", e.loot + e.billed)
		if kind == Foes.TITAN:
			_pop_bubble.call_deferred(e.id)
		if e.carrying:
			e.carrying = false
			_drop_kept(e.cargo, at)
		for k: int in e.hold: # a server rack spills everything it swallowed
			for n in e.hold[k]:
				_drop_kept(k, world_floor(at))
		enemy_died.rpc(e.id)
		if kind == Foes.RACK:
			boom.rpc(at + Vector3.UP * 3, 7.0)
			for k: int in [Items.GPU, Items.DRIVE, Items.RAM, Items.SCRAP, Items.SCRAP]:
				_drop_near(k, world_floor(at), 0)
			horde.rack_down()
		if e.foe.siege:
			boom.rpc(at + Vector3.UP, 3.0)
			announce.rpc("%s WRECKED" % e.foe.name, "done")
		if e.foe.boss and not finale: # just visiting
			boss = null
			_drop_near(Items.CRATE, at, 2)
			_drop_near(Items.CRATE, at, 2)
			_drop_near(Items.GPU, at, 0)
			_drop_near(Items.GPU, at, 0)
			_drop_near(Items.ART, at, 0) # it was an investment
			announce.rpc("%s HAS STEPPED DOWN\nTo spend more time with its money" % e.foe.name, "done")
		elif e.foe.boss:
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


## GPU Trebuchets aim at the fort around the Box, not at people.
func lob_gpu(from: Vector3, strength: float) -> void:
	lob_at(from, _fort_spot(), int(190 * strength), false)


func _fort_spot() -> Vector3:
	for i in 30:
		var c := Vector3i((box_pos + Vector3(randf_range(-9, 9), randf_range(0, 4), randf_range(-9, 9))).floor())
		if world.block(c) > World.TRUNK:
			return Vector3(c) + Vector3.ONE * .5
	return box_pos


## Hallucination Cannons like machines best. They miss a little.
func shell_fort(e: Enemy) -> void:
	var to := _fort_spot()
	var aims := power.machines.keys().filter(func(i: int) -> bool: return power.machines[i].kind >= World.GEN and power.centre(i).distance_to(e.position) < 50)
	if not aims.is_empty() and randf() < .6:
		to = power.centre(aims.pick_random())
	to += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	lob_at(e.position + Vector3.UP * 2 - e.basis.z * 1.8, to, int(130 * e.power), false)


func lob_at(from: Vector3, to: Vector3, dmg: int, friendly: bool) -> void:
	lob.rpc(from, to, friendly)
	_lobbed.append([1.6, to, dmg, friendly])


# --- Siege works -------------------------------------------------------------

func works() -> Array:
	return enemies.values().filter(func(e: Enemy) -> bool: return e.foe.siege)


## Where the crew should build next: open ground past sentry range, on the side they came from.
## INF once enough works are standing.
@warning_ignore("integer_division")
func siege_site() -> Vector3:
	if works().size() >= mini(1 + wave / 3, 4):
		_site = Vector3.INF
		return _site
	if _site != Vector3.INF and _site_t > 0:
		return _site
	_site_t = 15.0 # pick again if nobody can reach it
	for i in 40:
		var a := _spawn_dir + randf_range(-.7, .7)
		var p := box_pos + Vector3(cos(a), 0, sin(a)) * randf_range(28, 35)
		if p.x < 5 or p.z < 5 or p.x > World.SX - 5 or p.z > World.SZ - 5 or not _clear_ground(p):
			continue
		p.y = world.ground(p.x, p.z)
		_site = p
		if works().all(func(e: Enemy) -> bool: return e.position.distance_to(p) > 7):
			break
	return _site


func _clear_ground(p: Vector3) -> bool:
	var low := INF
	var high := -INF
	for z in range(-1, 2):
		for x in range(-1, 2):
			var c := Vector3i(int(p.x) + x, 0, int(p.z) + z)
			if world.block(Vector3i(c.x, world.top_y(c.x, c.z) - 1, c.z)) >= World.BEDROCK:
				return false # a tree, a ruin or something of ours
			var h := world.ground(c.x + .5, c.z + .5)
			low = minf(low, h)
			high = maxf(high, h)
	return high - low < 1.6


func break_ground() -> void:
	if _site == Vector3.INF:
		return
	var standing := works().map(func(e: Enemy) -> int: return e.kind)
	var fresh := [Foes.CANNON, Foes.TOWER, Foes.MILL].filter(func(k: int) -> bool: return not k in standing)
	var k: int = fresh.pick_random() if not fresh.is_empty() else Foes.CANNON
	var e := _make_enemy(_take_id(), k, _site, 0, tier())
	e.start_work(box_pos)
	var d := _site - box_pos
	_site = Vector3.INF
	announce.rpc("%s\nBreaking ground to the %s" % [e.foe.name, _compass(atan2(d.z, d.x))], "alarm")


func explode(at: Vector3, radius: float, dmg: int) -> void:
	boom.rpc(at, radius)
	if stacks and books > 0 and at.distance_to(box_pos + Vector3.UP) < radius + 1 and not home(Stacks.HARDCOVER):
		books -= 1
		_drop_kept(Items.BOOKS, box_pos)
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
			hurt.rpc_id(p.peer, 30, at)


# --- Foraging ----------------------------------------------------------------

## from: where it visibly pops out of, if anywhere.
func _add_prop(kind: int, pos: Vector3, item := 0, from := Vector3.INF) -> int:
	_next_prop += 1
	put_prop.rpc(_next_prop - 1, kind, pos, item, from)
	return _next_prop - 1


## Around the tower there is only the basics, and not much of it after the first day.
## Anything good is out in the old world, inside things. Places refill slowly, and not while someone is watching.
func _stock(first: bool) -> void:
	var plan := {Items.ROCK: 16, Items.SCRAP: 12, Items.FUEL: 5, Items.AMMO: 5, Items.MEDKIT: 2} if first \
		else {Items.ROCK: 5, Items.SCRAP: 4, Items.FUEL: 2, Items.AMMO: 2, Items.MEDKIT: 1}
	for kind: int in plan:
		for i: int in plan[kind]:
			for attempt in 20:
				var a := randf() * TAU
				var far := lerpf(12 if first else 24, 62, randf())
				var x := clampf(box_pos.x + cos(a) * far, 3, World.SX - 4)
				var z := clampf(box_pos.z + sin(a) * far, 3, World.SZ - 4)
				var y := world.top_y(int(x), int(z))
				if world.vox[World.idx(int(x), y - 1, int(z))] <= World.STONE:
					_add_prop(kind, Vector3(x, world.ground(x, z), z))
					break
	if first: # the crumbled walls nearby: a taste of what is out there
		for r in world.ruins:
			_add_prop(Items.FUEL, Vector3(r.x + 2.5, world.ground(r.x + 2.5, r.z - 1.5), r.z - 1.5))
			if randf() < .6:
				_add_prop(Items.CRATE, Vector3(r.x - 1.5, world.ground(r.x - 1.5, r.z + .5), r.z + .5), Items.crate_rarity(team_perk("luck")))
	var gold := mod == Foes.M_GOLD
	for p in world.places:
		for s: Dictionary in p.spots:
			if props.has(s.get("prop", -1)) or randf() > (.65 if first else .17) * (1.4 if gold else 1.0):
				continue
			if not first and players.values().any(func(who: Player) -> bool: return who.position.distance_to(s.at) < 30):
				continue
			_fill_spot(s)
	if first:
		_treasure()


func _fill_spot(s: Dictionary) -> void:
	var luck: float = team_perk("luck") + s.tier * 40
	var kind: int = Items.SCRAP
	var item := 0
	match s.kind:
		"gear" when randf() < .16:
			kind = Items.LOOT
			item = Items.thing(s.tier)
		"chest":
			kind = Items.CRATE
			item = Items.crate_rarity(luck)
		"gear": # just lying there
			kind = Items.LOOT
			item = Items.roll(Items.crate_rarity(luck * .6), team_perk("luck"), known)
		"tech": kind = Items.part(s.tier - 1)
		"supply": kind = Items.AMMO if randf() < .6 else Items.MEDKIT
		"fuel": kind = Items.FUEL
	s.prop = _add_prop(kind, s.at, item)


## Things for the pile, hidden in places: books everywhere, art and people where it is harder to get to.
func _treasure() -> void:
	for p in world.places:
		var free: Array = p.spots.filter(func(s: Dictionary) -> bool: return not props.has(s.get("prop", -1)))
		free.shuffle()
		var want := [Items.BOOKS]
		if p.tier >= 1 and randf() < .6:
			want.append(Items.BOOKS)
		want.append_array(p.get("holds", []))
		if randf() < .25 + p.tier * .25:
			want.append(Items.ART)
		if p.tier >= 2 or p.tier == 1 and randf() < .4:
			want.append(Items.EXPERT)
		for k: int in want:
			if not free.is_empty():
				var s: Dictionary = free.pop_back()
				s.prop = _add_prop(k, s.at, randi() % Items.EXPERTS.size())
	for n in 2: # nobody should have to look for a shovel all day
		var near := world.places.filter(func(p: Dictionary) -> bool: return not p.spots.is_empty())
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(_start) < b.at.distance_to(_start))
		if near.size() > n:
			var s: Dictionary = near[n].spots.pick_random()
			_add_prop(Items.LOOT, _beside(s.at), Items.WEAPON * 1000 + Items.SPADE)


## Somewhere free next to this, on the same floor.
func _beside(at: Vector3) -> Vector3:
	for d: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if world.open(at + d) and absf(world.floor_under(at + d) - at.y) < .8:
			return Vector3(at.x + d.x, world.floor_under(at + d), at.z + d.z)
	return at + Vector3(.35, 0, .35)


## The named place around here, or {}. The smallest one wins where they overlap.
func place_at(p: Vector3) -> Dictionary:
	var best := {}
	for it in world.places:
		if absf(p.x - it.at.x) < it.r.x and absf(p.z - it.at.z) < it.r.y and (best.is_empty() or it.r.x * it.r.y < best.r.x * best.r.y):
			best = it
	return best


## What E would do right now: ["prop" | "machine" | "box", id] or [].
func _in_reach(me: Player) -> Array:
	if me.seat >= 0:
		return ["machine", me.seat]
	if not hud.card.found.is_empty(): # deciding about a chest
		return ["prop", hud.card.target()] if props.has(hud.card.target()) else []
	var hit := world.raycast(me.cam.global_position, -me.cam.global_basis.z, 4.0, true)
	if hit:
		var c: Vector3i = hit.cell
		var i := World.idx(c.x, c.y, c.z)
		if power.machines.has(i) and (power.machines[i].kind in [World.GEN, World.BIKE, World.REACTOR, World.POTATO, World.HORN, World.STEAM, World.CACHE] or power.machines[i].info.mag > 0 or power.machines[i].down > 0):
			return ["machine", i]
	var best := []
	var near := 2.6
	for id: int in props:
		var d: float = me.position.distance_to(props[id].node.position)
		if d < near and not hud.card.ignores(id):
			near = d
			best = ["prop", id]
	if best.is_empty() and phase == ROAM and holder == me.peer:
		for p: Player in players.values():
			if p != me and p.alive and p.position.distance_to(me.position) < 3 and (p.position - me.position).normalized().dot(-me.cam.global_basis.z) > .5:
				return ["hand", p.peer]
	if best.is_empty() and stacks and not me.building() and me.position.distance_to(box_pos) < Stacks.TOUCH:
		var to := (box_pos + Vector3.UP * .8 - me.cam.global_position).normalized()
		if to.dot(-me.cam.global_basis.z) > .55:
			return ["home", 0]
	return best


func prompt(me: Player) -> String:
	var t := _in_reach(me)
	if me.building() and (t.is_empty() or me.aimed >= 0 and fort.sites.has(me.aimed)):
		return _build_prompt(me)
	if t.is_empty():
		return ""
	match t[0]:
		"hand":
			return "E: give %s the books" % names.get(t[1], "them")
		"prop":
			var p: Dictionary = props[t[1]]
			if p.kind == Items.LOOT:
				return "" # the card says it all
			if p.kind == Items.CRATE:
				return "E: open"
			if p.kind == Items.EXPERT:
				return "E: rescue the " + Items.EXPERTS[p.item % Items.EXPERTS.size()]
			return "E: " + Items.PROPS[p.kind].name
		"home":
			return "E: book tower   " + ("Fuel %d%%" % ceili(stacks.fill) if stacks.lit() else "Needs fuel")
	var m: Dictionary = power.machines[t[1]]
	if m.down > 0:
		return "E: turn it off and on again"
	if m.kind == World.CACHE:
		return "Ammo Pile %d / %d   E: add 20 ammo and 2 scrap" % [m.fill, Power.PILE]
	if m.info.mag > 0:
		return "%d / %d rounds   " % [m.fill, m.info.mag] + ("E: top up" if m.fill < m.info.mag * .95 else "")
	if m.kind == World.BIKE:
		return "Hold E: pedal for power"
	if m.kind == World.POTATO:
		return "Click: fire   E: step away" if me.seat >= 0 else "E: man the cannon"
	if m.kind == World.HORN:
		return "E: sound the charge" if horn_t <= 0 else "Out of breath (%ds)" % ceili(horn_t)
	if m.kind in [World.REACTOR, World.STEAM]:
		return "E: " + ("shut down" if m.on else "start")
	var act := "start"
	if m.on and m.fill > Power.TANK * .2:
		act = "shut down"
	elif m.fill <= Power.TANK * .5 and stash.fuel > 0:
		act = "add fuel"
	elif m.fill <= 0:
		return "Tank empty. Find a jerrycan."
	return "Tank %d%%   E: %s" % [m.fill, act]


func _build_prompt(me: Player) -> String:
	var i := me.aimed
	var info: Dictionary = Builds.LIST[me.tool - Player.BUILD]
	if i >= 0 and fort.sites.has(i):
		var job: Dictionary = fort.jobs[fort.sites[i]]
		if info.tool == "weld":
			return "Already welded" if world.welds.has(i) else "Click: weld (1 scrap)"
		return "Click: hammer it together (%d/%d)   RMB: cancel" % [job.done, job.need]
	var b := world.vox[i] if i >= 0 else World.AIR
	if info.tool == "weld":
		if World.shape_of[b] not in Fort.JOINED:
			return "Aim at something you built"
		var load := int(me.strain * 100)
		return ("Strain %d%%   " % load) + ("Welded" if world.welds.has(i) else "Click: weld (1 scrap)")
	if me.why != "":
		return me.why
	var s := ""
	if b > World.TRUNK and not World.is_old(b) and b != World.SLAB:
		if fort.wear.has(i):
			s = "Click: mend (%d%%)   " % fort.wear[i]
		var next := Fort.better(b, known)
		if next >= 0:
			s += "F: %s (%s each)   " % [Builds.named(next), Items.cost_text(Builds.unit(next))]
		if power.machines.has(i) and Power.grows(power.machines[i].info) and power.machines[i].mark < Power.MARKS.size():
			var up: Dictionary = Power.MARKS[power.machines[i].mark]
			s += "F: Mark %s (%s%s)   " % ["I".repeat(power.machines[i].mark + 2), Items.cost_text(up.cost), "" if meets(up.need) else ", pile needs " + Items.cost_text(up.need)]
		s += "RMB: take apart"
		return s
	return "Click: place   R: turn" if info.block != World.FILL else "Click: pile up dirt"


## fresh: E was just pressed, rather than still held from the last thing.
func interact(me: Player, fresh := true) -> void:
	var t := _in_reach(me)
	if t.is_empty():
		return
	if not fresh and (t[0] == "home" or t[0] == "prop" and props[t[1]].kind >= Items.CRATE or t[0] == "machine" and power.machines[t[1]].kind != World.BIKE):
		return
	if t[0] == "hand":
		if fresh:
			req_hand.rpc_id(1, t[1])
		return
	if t[0] == "home":
		hud.tower.open()
		return
	if t[0] == "machine":
		power.nudge(t[1])
	match t[0]:
		"prop":
			taken += 1
			req_take.rpc_id(1, t[1])
		"machine" when power.machines[t[1]].kind == World.POTATO:
			me.seat = -1 if me.seat >= 0 else t[1]
			me._use_t = .5
			me._cooldown = .3
		"machine" when power.machines[t[1]].down <= 0 and (power.machines[t[1]].info.mag > 0 or power.machines[t[1]].kind == World.CACHE):
			req_feed.rpc_id(1, t[1], me.ammo)
			me._use_t = .3
		"machine":
			req_machine.rpc_id(1, t[1])
			me._use_t = .3 if power.machines[t[1]].kind == World.BIKE else .6


func toast(text: String, icon: Variant = null) -> void:
	hud.toast(text, icon)


# --- Host -> everyone ------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func welcome(packed: PackedByteArray, box: Vector3, built_things: Dictionary, homed: bool, who: int) -> void:
	holder = who
	phase = PREP if homed else ROAM
	world = World.new()
	add_child(world)
	world.unpack(packed)
	world.face = built_things.face
	world.welds = built_things.welds
	world.made = built_things.machines
	_enter(box, homed)
	fort.unpack(built_things)


@rpc("authority", "call_remote", "reliable")
func set_names(all: Dictionary) -> void:
	names = all


@rpc("authority", "call_local", "reliable")
func put_block(i: int, b: int, turned := 0) -> void:
	if not world:
		return
	var old := world.vox[i]
	var weld := world.welds.has(i) and b != World.AIR
	_empty(i)
	if b != World.AIR:
		world.set_block(i, b, turned)
	if weld:
		world.welds[i] = true
		fort.set_weld(i, true)
	_damage.erase(i)
	built[b] = true
	if b > World.RUIN and b < World.FILL:
		power.add(i, b)
	elif b != World.AIR:
		fort.pop(i)
	var at := Vector3(World.cell_of(i)) + Vector3.ONE * .5
	Sfx.at("place" if b != World.AIR else "crack", at)
	burst(at, Looks.dust(old if b == World.AIR else b), 12 if b == World.AIR else 5, 4.0 if b == World.AIR else 2.0)
	if hosting:
		_set_goals()


@rpc("authority", "call_local", "reliable")
func carve_fx(at: Vector3, r: float, amount: float, with := World.BRUTE) -> void:
	if not world or _footing(at):
		return
	var got := world.carve(at, r, amount, with)
	Sfx.at("dig" if amount > 0 else "place", at)
	burst(at, Color("8a6a48"), 9, 4.0)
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
func put_prop(id: int, kind: int, pos: Vector3, item: int, from := Vector3.INF) -> void:
	var node := Node3D.new() # stays put; only what is inside it moves
	node.position = pos
	node.rotation.y = id * 2.1
	add_child(node)
	var tint := Color("ffd84a")
	if kind == Items.CRATE:
		tint = Items.RARITY_COLOR[item]
	elif Items.PARTS.has(kind):
		tint = Items.PARTS[kind].tint
	elif kind == Items.LOOT:
		tint = Items.RARITY_COLOR[Items.info(item).rarity]
	var vis := Node3D.new()
	node.add_child(vis)
	var m := MeshInstance3D.new()
	vis.add_child(m)
	var lid: MeshInstance3D = null
	if kind == Items.CRATE:
		m.mesh = Models.crate_body()
		lid = MeshInstance3D.new()
		lid.mesh = Models.crate_lid()
		lid.position = Vector3(0, .46, .28)
		vis.add_child(lid)
	elif kind == Items.LOOT: # floats, turns and glows
		m.mesh = Models.loot(item)
		var box := m.mesh.get_aabb()
		var fit := .75 / box.get_longest_axis_size()
		m.scale = Vector3.ONE * fit
		m.position = -box.get_center() * fit
		var turn := vis.create_tween().set_loops()
		turn.tween_property(vis, "rotation:y", TAU, 4.0).from(0.0)
	else:
		m.mesh = Models.book_box() if kind == Items.BOOKS else Models.prop(kind)
	var rest := Vector3.UP * .65 if kind == Items.LOOT else Vector3.ZERO
	vis.position = rest
	var marker := MeshInstance3D.new()
	if kind == Items.BOOKS:
		marker.mesh = Models.beam(Color("58c8ff"), 7.0)
	elif Items.PARTS.has(kind):
		marker.mesh = Models.beam(tint, 5.0 if kind == Items.GPU else 3.5)
	elif kind == Items.LOOT or (kind == Items.CRATE and item > 0):
		marker.mesh = Models.beam(tint, 2.0 + 1.5 * (item if kind == Items.CRATE else Items.info(item).rarity))
	else:
		marker.mesh = Models.marker(tint, kind == Items.CRATE)
		marker.position.y = 1.15
	node.add_child(marker)
	if from != Vector3.INF:
		var start := node.transform.affine_inverse() * from
		marker.hide()
		vis.position = start
		var tw := vis.create_tween()
		tw.tween_method(func(t: float) -> void: vis.position = start.lerp(rest, t) + Vector3.UP * sin(t * PI) * 1.3, 0.0, 1.0, .55).set_delay(.3 if kind == Items.LOOT else 0.0)
		tw.tween_callback(marker.show)
	props[id] = {kind = kind, node = node, item = item, vis = vis, lid = lid, marker = marker, tint = tint}


@rpc("authority", "call_local", "reliable")
func take_prop(id: int, by := 0) -> void:
	if not props.has(id):
		return
	var p: Dictionary = props[id]
	props.erase(id)
	p.marker.queue_free()
	var who: Node3D = stacks if by == Power.HOME else players.get(by)
	if p.kind == Items.CRATE and who:
		_open_crate(p, who.position)
		return
	if who == null:
		p.node.queue_free()
		return
	# Zip into whoever picked it up.
	var start: Vector3 = p.vis.global_position
	var vis: Node3D = p.vis
	var node: Node3D = p.node
	var size := vis.scale
	var tw := node.create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(who):
			vis.global_position = start.lerp(who.position + Vector3.UP * .9, t * t) + Vector3.UP * sin(t * PI) * (.7 if by != Power.HOME else 6.0)
			vis.scale = size * lerpf(1.0, .25, t), 0.0, 1.0, .32 if by != Power.HOME else 1.4)
	tw.tween_callback(func() -> void:
		Sfx.at("take", node.position, randf_range(.9, 1.15))
		node.queue_free())


## The lid swings up, light spills out, and the empty chest stays a while before sinking.
func _open_crate(p: Dictionary, to: Vector3) -> void:
	var node: Node3D = p.node
	node.reparent(world) # so it goes away with the map
	Sfx.at("crate", node.position)
	var turn := atan2(node.position.x - to.x, node.position.z - to.z)
	node.create_tween().tween_property(node, "rotation:y", node.rotation.y + angle_difference(node.rotation.y, turn), .18)
	var lid: Node3D = p.lid
	var vis: Node3D = p.vis
	var shake := vis.create_tween()
	for i in 3:
		shake.tween_property(vis, "rotation:z", .07 * (1 if i % 2 == 0 else -1), .05)
	shake.tween_property(vis, "rotation:z", 0.0, .05)
	var tw := lid.create_tween()
	tw.tween_interval(.15)
	tw.tween_property(lid, "rotation:x", 1.9, .5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var lamp := OmniLight3D.new()
	lamp.light_color = p.tint
	lamp.light_energy = 0
	lamp.omni_range = 6
	lamp.position.y = .7
	node.add_child(lamp)
	var glow := lamp.create_tween()
	glow.tween_property(lamp, "light_energy", 5.0, .35)
	glow.tween_property(lamp, "light_energy", 0.0, 2.0)
	burst(node.position + Vector3.UP * .6, p.tint, 26, 5.0)
	var end := node.create_tween()
	end.tween_interval(12)
	end.tween_property(node, "position:y", node.position.y - 1.0, 1.5)
	end.tween_callback(node.queue_free)


## Only for whoever opened the chest.
@rpc("authority", "call_local", "reliable")
func reveal(ids: Array) -> void:
	hud.card.coming.append_array(ids)
	await get_tree().create_timer(.75).timeout
	if started:
		hud.card.reveal(ids)
		Sfx.ui("done")


@rpc("authority", "call_local", "reliable")
func give(kind: int, item: int) -> void:
	match kind:
		Items.AMMO:
			_me.ammo += 24
		Items.MEDKIT:
			heal(60)
		Items.CRATE:
			_me.ammo += 10
		Items.LOOT:
			var old := _me.take(item)
			hud.took(item)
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
			hurt(dmg, from)
			break
	l.queue_free()


## A server rack's shots. Each player checks only themselves, so they can be dodged.
@rpc("authority", "call_local", "unreliable")
func zing(from: Vector3, v: Vector3, dmg: int) -> void:
	if not started:
		return
	Sfx.at("zap", from, .7)
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(.14, .14, 1.1)
	b.material = _glow(Color("ff58d0"))
	m.mesh = b
	add_child(m)
	m.look_at_from_position(from, from + v)
	var life := 1.6
	while life > 0 and started:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		life -= dt
		if not started or world.raycast(m.position, v.normalized(), v.length() * dt + .1):
			break
		var was := m.position
		m.position += v * dt
		var chest := _me.position + Vector3.UP
		if _me.alive and Geometry3D.get_closest_point_to_segment(chest, was, m.position).distance_to(chest) < .95: # the whole way, not just where it ends up
			hurt(dmg, from)
			break
	m.queue_free()


@rpc("authority", "call_local", "unreliable")
func beam(from: Vector3, to: Vector3) -> void:
	if started:
		_line(from, to, Color("6ae8ff"), .7, .5)
		Sfx.at("modem", to, 1.6)


## A rack has parked. You can hear it from home.
@rpc("authority", "call_local", "reliable")
func quake_light(at: Vector3) -> void:
	if started:
		Sfx.at("boom", at, .6)
		_me.shake(.2)
		hud.tips.alert("foe%d" % Foes.RACK)


@rpc("authority", "call_local", "reliable")
func hacked(i: int, secs: float) -> void:
	if power and power.machines.has(i):
		power.machines[i].down = secs
		power._stale = true
		Sfx.at("down", power.centre(i))
		burst(power.centre(i), Color("3aff8a"), 16, 4.0)


## Host: a rack got away with everything in it.
func rack_gone(e: Enemy) -> void:
	var lost := PackedStringArray()
	for k: int in e.hold:
		lost.append("%s x%d" % [Items.PROPS[k].plural, e.hold[k]])
	enemies.erase(e.id)
	e.queue_free()
	if not lost.is_empty():
		announce.rpc("GONE TO THE CLOUD\n%s" % ", ".join(lost), "down")


@rpc("authority", "call_local", "reliable")
func say(at: Vector3, text: String) -> void:
	if not started:
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 120
	l.outline_size = 34
	l.modulate = Color("ffcf6a")
	l.pixel_size = .012
	l.position = at
	add_child(l)
	Sfx.at("alarm", at, 1.5)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", at.y + 1.2, 2.0)
	tw.tween_property(l, "modulate:a", 0.0, .3)
	tw.tween_callback(l.queue_free)


## A ring rolls out along the ground. Each player checks only themselves: be in the air when it passes.
@rpc("authority", "call_local", "reliable")
func quake(at: Vector3, reach: float, dmg: int) -> void:
	if not started:
		return
	Sfx.at("boom", at, .6)
	_me.shake(clampf(8.0 / (1.0 + _me.position.distance_to(at)), .1, .6))
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .93
	torus.outer_radius = 1.0
	torus.material = _glow(Color("ffcf6a"))
	ring.mesh = torus
	ring.position = at + Vector3.UP * .4
	add_child(ring)
	var t := 0.0
	var struck := false
	while t < 1.0 and started:
		await get_tree().process_frame
		if not started:
			break
		t += get_process_delta_time()
		var r := reach * t
		ring.scale = Vector3(r, 4, r) + Vector3.ONE * .1
		var to := (_me.position - at) * Vector3(1, 0, 1)
		if not struck and _me.alive and absf(to.length() - r) < 1.0 and _me.grounded() and absf(_me.position.y - at.y) < 5:
			struck = true
			hurt(dmg, at)
			_me.vel += to.normalized() * 8 + Vector3.UP * 6
	ring.queue_free()


@rpc("authority", "call_local", "unreliable")
func coin(at: Vector3) -> void:
	if started:
		burst(at, Color("ffcf3a"), 4, 4.0)
		Sfx.at("ping", at, .8)


@rpc("authority", "call_local", "reliable")
func funded(id: int) -> void:
	_funded[id] = true # guests may hear about the money before they see the enemy
	if enemies.has(id):
		enemies[id].show_funding()


@rpc("authority", "call_local", "reliable")
func being_watched() -> void:
	hud.toast("You are being watched", "e%d" % Foes.SPYWARE)
	Sfx.ui("deny", .7)


@rpc("authority", "call_local", "reliable")
func ask_consent() -> void:
	if started:
		hud.consent.ask()


## Accepting everything sells some of the team's scrap.
@rpc("any_peer", "call_local", "reliable")
func req_accept() -> void:
	if hosting:
		stash.scrap = maxi(0, stash.scrap - 6)


@rpc("authority", "call_local", "unreliable")
func vines(at: Vector3) -> void:
	if not started:
		return
	Sfx.at("place", at, .6)
	burst(at + Vector3.UP * .4, Color("5a9a3a"), 18, 5.0)
	var m := MeshInstance3D.new()
	m.mesh = Models.vines()
	m.position = at
	add_child(m)
	m.scale = Vector3(.1, .1, .1)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.4)
	tw.tween_property(m, "scale", Vector3(1, .01, 1), .3)
	tw.tween_callback(m.queue_free)


@rpc("any_peer", "call_local", "unreliable")
func camera_flash(at: Vector3) -> void:
	if not started:
		return
	var l := OmniLight3D.new()
	l.light_energy = 14
	l.omni_range = 18
	l.position = at
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, .22)
	tw.tween_callback(l.queue_free)


## Utterly harmless. Everyone can see it.
@rpc("any_peer", "call_local", "unreliable")
func vape_cloud(at: Vector3, dir: Vector3) -> void:
	if not started:
		return
	for i in 20: # a few puffs close by, the rest rolling out as far as it reaches
		var far := randf_range(.8, 3.0) if i < 4 else (i - 3) * 2.0
		var wide := maxf(.7, far * .3)
		var m := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radial_segments = 12
		ball.rings = 6
		var mat := _glow(Color(.92, .94, 1, .08))
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ball.material = mat
		m.mesh = ball
		m.position = at
		m.scale = Vector3.ONE * .1
		add_child(m)
		var tw := m.create_tween().set_parallel()
		tw.tween_property(m, "position", at + dir * far + Vector3(randf_range(-wide, wide), randf_range(0, 1.1), randf_range(-wide, wide)), 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(m, "scale", Vector3.ONE * randf_range(.9, 1.7) * maxf(1, far * .14), 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(mat, "albedo_color:a", 0.0, 1.8)
		tw.chain().tween_callback(m.queue_free)


## A card-shaped slash in the air with somewhere much older behind it.
@rpc("any_peer", "call_local", "unreliable")
func rift(at: Vector3, yaw: float, tilt: float) -> void:
	if not started:
		return
	Sfx.at("rail", at, .7)
	var n := Node3D.new()
	n.position = at
	n.rotation = Vector3(tilt, yaw, .6)
	add_child(n)
	for part: Array in [[Vector3(.5, 2.5, .02), Color("ffe9a0")], [Vector3(.36, 2.3, .04), Color("1a0d2a")]]:
		var m := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.material = _glow(part[1])
		m.mesh = b
		m.scale = part[0]
		n.add_child(m)
	for i in 5: # shelves, going back forever
		var m := MeshInstance3D.new()
		m.mesh = Models.from_parts("t%d" % Items.LIBRARY, Items.WEAPONS[Items.LIBRARY].throws)
		m.position = Vector3(0, -.7 + i * .35, 0)
		m.scale = Vector3.ONE * .6
		n.add_child(m)
	n.scale = Vector3(.05, 1, 1)
	var tw := n.create_tween()
	tw.tween_property(n, "scale:x", 1.0, .08)
	tw.tween_interval(.22)
	tw.tween_property(n, "scale", Vector3(.02, .3, 1), .18)
	tw.tween_callback(n.queue_free)


@rpc("authority", "call_local", "reliable")
func lob(from: Vector3, to: Vector3, friendly: bool) -> void:
	if not started:
		return
	Sfx.at("rocket", from)
	var m := MeshInstance3D.new()
	m.mesh = Models.prop(Items.ROCK) if friendly else Models.machine(World.GPU)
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
		6:
			Sfx.at("swing", from)
		7:
			_line(from, to, Color("ffcf5a"), .14, .08)
			Sfx.at("shotgun", from, .7)
		8:
			_line(from, to, Color("5ae0ff"), .22, .1)
			Sfx.at("zap", from, 1.4)
		5:
			Sfx.at("chord", from, randf_range(.8, 1.3))


@rpc("authority", "call_local", "reliable")
func boom(at: Vector3, radius: float) -> void:
	Sfx.at("boom", at)
	if _me:
		_me.shake(clampf(radius * 1.2 / (1.0 + _me.position.distance_to(at)), 0, .6))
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
	var parts := text.split("\n")
	hud.banner(parts[0], parts[1] if parts.size() > 1 else "", {alarm = Color("ff6a4a"), done = Color("8fe39a")}.get(sound, Color("ffcf6a")))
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
	books = s.books
	hoard = s.hoard
	haul = s.haul
	holder = s.holder
	loose = s.loose
	carried = s.carried
	over = s.over
	won = s.won
	known = s.known
	threat = s.threat
	if mod != s.mod:
		set_mod(s.mod)
	doom = s.doom
	stash = s.stash
	if stacks and not s.home.is_empty():
		stacks.unpack(s.home)
	power.supply = s.supply
	power.demand = s.demand
	power.stored = s.stored
	power.unpack(s.machines)


@rpc("authority", "call_local", "reliable")
func hurt(dmg: int, from := Vector3.INF) -> void:
	if not _me or not _me.alive or _me.frozen:
		return
	_me.damage(dmg * (1.5 if mod == Foes.M_GLASS else 1.0))
	Sfx.ui("hurt")
	hud.hurt(dmg, from)
	if from != Vector3.INF:
		_me.vel += ((_me.position - from) * Vector3(1, 0, 1)).normalized() * minf(7, 2 + dmg * .25) + Vector3.UP * 2
	_me.shake(minf(.5, dmg * .02))
	if _me.hp <= 0:
		_me.hp = 0
		_me.alive = false
		await get_tree().create_timer(2.0 if home(Stacks.LIFE) else 4.0).timeout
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
	for o in range(0, data.size(), 15):
		var id := data.decode_u16(o)
		if _dead.has(id):
			continue
		var pos := Vector3(data.decode_u16(o + 3), data.decode_u16(o + 5), data.decode_u16(o + 7)) / 128.0
		var e: Enemy = enemies.get(id)
		if e == null:
			e = _make_enemy(id, data[o + 2], pos, data[o + 13] & 3)
		e.target = pos
		e.target_yaw = data[o + 9] / 256.0 * TAU
		e.hp = data[o + 10] # a fraction of 255 on clients
		e.pct = data[o + 11]
		e.fusing = data[o + 13] & 4
		e.cargo = data[o + 14]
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
		if weapon == Items.SHELL: # swing the cannon around for everyone
			Sfx.at("boom", from, 1.6)
			for i: int in power.machines:
				if power.machines[i].kind == World.POTATO and power.centre(i).distance_to(from) < 2:
					power.machines[i].node.rotation.y = atan2(-vel.x, -vel.z)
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
	if sandbox:
		power.simulate(dt, self)
		sandbox.step(dt, self)
		return
	var t := Time.get_ticks_usec()
	if _bench:
		if enemies.size() < HORDE and world.flow_ms > 0:
			_spawn(int(Array(_args.get("kinds", "0,0,0,1,2,3,5,7,10,14,17").split(",")).pick_random()))
	elif not over:
		if phase == ROAM:
			timer -= dt
			if timer <= 0:
				_settle_anyway()
		else:
			_run_waves(dt)
			_run_signal(dt)
		horde.step(dt)
	power.simulate(dt, self)
	if stacks:
		stacks.simulate(dt, self)
	for i in range(_lobbed.size() - 1, -1, -1):
		_lobbed[i][0] -= dt
		if _lobbed[i][0] <= 0:
			if _lobbed[i][3]:
				blast(_lobbed[i][1], 3.8, _lobbed[i][2])
			else:
				explode(_lobbed[i][1], 2.6, _lobbed[i][2])
			_lobbed.remove_at(i)
	_site_t -= dt
	if Engine.get_physics_frames() % 60 == 0 and stacks:
		_set_goals()
	if Engine.get_physics_frames() % 30 == 0:
		_watch()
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
	if stacks:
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
		sync_state.rpc({phase = phase, wave = wave, timer = timer, left = remaining, loud = signal_level, books = books, carried = carried, hoard = hoard, haul = haul, holder = holder, loose = loose,
			over = over, won = won, doom = doom, known = known, threat = threat, mod = mod, stash = stash, home = stacks.pack() if stacks else [], supply = power.supply, demand = power.demand, stored = power.stored, machines = power.pack()})


func _run_waves(dt: float) -> void:
	var before := tier()
	doom = minf(100, doom + dt * 100.0 / (RUN_MINUTES * 60) * (1.0 + signal_level * .009) * (1.25 if mod == Foes.M_GOLD else 1.0) * (.8 if home(Stacks.POISON) else 1.0))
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
	if _spawn_left > 0 and _spawn_t <= 0 and enemies.size() < HORDE and horde.ready():
		_spawn_t = .22
		_spawn(horde.queue.pop_back() if not horde.queue.is_empty() else _pick_kind())
	remaining = _spawn_left + horde.troops()
	if finale:
		if _spawn_left == 0:
			_budget = 9 # the final wave never lets up
			_spawn_left = 9
			theme = randi_range(0, Foes.THEMES.size() - 1)
			_spawn_t = 9
		return
	if remaining == 0 or (_spawn_left == 0 and _wave_t > 240 and not is_instance_valid(boss)):
		phase = PREP
		timer = lerpf(110, 70, signal_level / 100.0) # louder forts get less rest
		horde.recall()
		_stock(false)
		_record("wave", wave)
		_pick_theme()
		announce.rpc("WAVE %d SURVIVED\nFresh supplies are out there" % wave, "done")
		_return_loan()
		_hide_books()


func _start_wave() -> void:
	_reveal_threat()
	wave += 1
	phase = WAVE
	_wave_t = 0
	_budget = (12 + wave * 8 + signal_level * .5 + maxi(0, score() - 60) * .07) * (.7 + .3 * players.size()) * (1.5 if mod == Foes.M_SWARM else 1.0)
	_spawn_left = int(_budget)
	remaining = _spawn_left
	if doom >= 100:
		finale = true
		horde.call_racks()
		_spawn(boss_kind)
		announce.rpc("SINGULARITY: %s\nIt has come for the books" % Foes.LIST[boss_kind].name, "alarm")
		return
	horde.call_racks()
	if wave % 6 == 0: # an earnings call
		_spawn(Foes.CEO)
		boss.max_hp = int(boss.max_hp * .4)
		boss.hp = boss.max_hp
		announce.rpc("THE VISIONARY IS VISITING\nJump over the shockwave", "alarm")
	# From wave 3 on, a building crew may come along with any theme.
	if wave == 3 or (wave > 3 and randf() < .45):
		@warning_ignore("integer_division")
		for i in mini(2 + wave / 5, 4):
			horde.queue.append(Foes.ENGINEER)
	announce.rpc("WAVE %d: %s\n%s" % [wave, Foes.THEMES[theme].name, Foes.THEMES[theme].counter], "alarm")


func _compass(angle := INF) -> String:
	var a := _spawn_dir if angle == INF else angle
	return ["EAST", "SOUTH-EAST", "SOUTH", "SOUTH-WEST", "WEST", "NORTH-WEST", "NORTH", "NORTH-EAST"][int(round(fposmod(a, TAU) / TAU * 8)) % 8]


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
	threat = {}
	if timer < 25 or home(Stacks.FILTER) or not power.active(World.RADIO).is_empty():
		_reveal_threat()


func _reveal_threat() -> void:
	var t: Dictionary = Foes.THEMES[theme]
	threat = {name = t.name, mix = t.mix, dir = fposmod(_spawn_dir, TAU), counter = t.counter}
	if doom >= 100:
		threat = {name = Foes.LIST[boss_kind].name, mix = [boss_kind], dir = fposmod(_spawn_dir, TAU), counter = "Everything you have"}


## Two thirds of a wave follows its theme. Big enemies use up more of the budget.
func _pick_kind() -> int:
	var k: int = Foes.BASIC.pick_random()
	if randf() < .5 + signal_level * .002:
		k = Foes.THEMES[theme].mix.pick_random()
	if Foes.LIST[k].cost > _budget + 2:
		k = Foes.SHAMBLER
	_budget -= Foes.LIST[k].cost
	_spawn_left = maxi(0, int(_budget))
	return k


func _run_signal(dt: float) -> void:
	var want := minf(100, maxf(0, wave * 4.0 + power.loudness() + power.demand * .4 + score() * .08 - team_perk("quiet")))
	signal_level = move_toward(signal_level, want, dt * (2.0 if want > signal_level else 3.0))


# --- The book tower's upgrades ------------------------------------------------

func _at_home() -> bool:
	var p: Player = players.get(_sender())
	return hosting and stacks != null and not over and p != null and p.alive and p.position.distance_to(box_pos) < Stacks.TOUCH + 3


## Pour fuel from the supplies into the stove.
@rpc("any_peer", "call_local", "reliable")
func req_stoke() -> void:
	if _at_home():
		stash.fuel -= stacks.pour(stash.fuel)


## Put the fire out, or light it again.
@rpc("any_peer", "call_local", "reliable")
func req_bank() -> void:
	if _at_home():
		stacks.want = not stacks.want and stacks.fill > 0


@rpc("any_peer", "call_local", "reliable")
func req_improve(id: int) -> void:
	if not _at_home() or id < 0 or id >= Stacks.LIST.size() or not stacks.open(id):
		return
	var info: Dictionary = Stacks.LIST[id]
	if not meets(info.need):
		note.rpc_id(_sender(), "The pile needs " + Items.cost_text(info.need))
		return
	if not affordable(info.cost):
		note.rpc_id(_sender(), "Need " + Items.cost_text(info.cost))
		return
	for k: String in info.cost:
		stash[k] -= info.cost[k]
	improved.rpc(id, _sender())
	if id == Stacks.REFERENCE:
		_learn_any()


@rpc("authority", "call_local", "reliable")
func improved(id: int, by: int) -> void:
	if not stacks:
		return
	if not id in stacks.owned:
		stacks.owned.append(id)
	@warning_ignore("integer_division")
	var tint: Color = Stacks.TREES[id / 5].color
	burst(box_pos + Vector3.UP * 1.6, tint, 30, 6.0)
	Sfx.at("done", box_pos)
	hud.banner(Stacks.LIST[id].name.to_upper(), Stacks.LIST[id].tip if by == multiplayer.get_unique_id() else "%s upgraded the tower" % names.get(by, "Someone"), tint)


## Host: mends the few worst-off pieces near a spot.
func tidy(at: Vector3, far: float, most: int) -> void:
	for i: int in _damage.keys():
		if most <= 0:
			return
		if world.vox[i] <= World.TRUNK or power.centre(i).distance_to(at) > far:
			continue
		most -= 1
		var full: int = World.hp_of[world.vox[i]]
		_damage[i] = mini(full, _damage[i] + ceili(full * .08))
		_show_wear(i)
		if _damage[i] >= full:
			_damage.erase(i)


## Host: the nearest supplies come home by themselves.
func fetch(to: Vector3, far: float) -> void:
	var best := -1
	for id: int in props:
		var d: float = props[id].node.position.distance_to(to)
		if props[id].kind <= Items.FUEL and d < far:
			far = d
			best = id
	if best < 0:
		return
	var gives: Dictionary = Items.PROPS[props[best].kind].gives
	take_prop.rpc(best, Power.HOME)
	for k: String in gives:
		gain(k, gives[k])


# --- Books -------------------------------------------------------------------

## Players add to the pile by walking up to it. Losing the last box of books ends the run.
func _run_box(dt: float) -> void:
	_steal_t -= dt
	for id: int in carried.keys():
		var p: Player = players.get(id)
		if p and p.alive:
			if p.position.distance_to(box_pos) < 3.4:
				books += carried[id]
				carried.erase(id)
				announce.rpc("BOOKS ON THE PILE\n%d boxes now" % books, "done")
			continue
		for i: int in carried[id]: # died or left
			_drop_kept(Items.BOOKS, p.position if p else box_pos + Vector3(2, 0, 0))
		carried.erase(id)
	for id: int in haul.keys():
		var p: Player = players.get(id)
		if haul[id].is_empty():
			haul.erase(id)
		elif p and p.alive:
			if p.position.distance_to(box_pos) < 3.4:
				for k: String in haul[id]:
					hoard[k] += haul[id][k]
				announce.rpc("ADDED TO THE PILE\n%s. Base score %d" % [Items.cost_text(haul[id]), score()], "done")
				haul.erase(id)
		else:
			for k: String in haul[id]:
				for n: int in haul[id][k]:
					_drop_kept(Items.kind_of(k), p.position if p else box_pos + Vector3(2, 0, 0))
			haul.erase(id)
	if books <= 0 and carried.is_empty() and not over and not _bench and not enemies.values().any(func(e: Enemy) -> bool: return e.carrying and e.cargo == Items.BOOKS or e.hold.has(Items.BOOKS)) \
			and not loose.keys().any(func(id: int) -> bool: return loose[id] == Items.BOOKS and props[id].node.position.distance_to(box_pos) < GETAWAY + 10):
		over = true


## They get in each other's way: one box leaves the tower every few seconds at most.
func steal(e: Enemy) -> void:
	var there := Items.PARTS.keys().filter(func(k: int) -> bool: return k != Items.EXPERT and hoard[Items.PARTS[k].key] > 0)
	if (books <= 0 and there.is_empty()) or _steal_t > 0:
		return
	_steal_t = 2.2
	if books > 0 and (there.is_empty() or randf() < .7):
		books -= 1
		e.cargo = Items.BOOKS
	else:
		e.cargo = there.pick_random()
		hoard[Items.PARTS[e.cargo].key] -= 1
	e.carrying = true
	_cry_thief()
	if stacks:
		stacks.trip(self)


func steal_loose(e: Enemy, id: int) -> void:
	e.cargo = props[id].kind
	loose.erase(id)
	take_prop.rpc(id)
	e.carrying = true
	_cry_thief()


## A thief made it back to a server rack. It is not gone until the rack is.
func deliver(e: Enemy, rack: Enemy) -> void:
	rack.hold[e.cargo] = rack.hold.get(e.cargo, 0) + 1
	beam.rpc(rack.position, e.position)
	e.carrying = false
	announce.rpc("%s IN THE SERVERS\nWreck that rack before it leaves" % Items.PROPS[e.cargo].plural.to_upper(), "down")
	e.cargo = 0
	e.position = rack.position + Vector3.DOWN * 2
	e.vel = Vector3.ZERO


func _cry_thief() -> void:
	var now := Time.get_ticks_msec()
	if now - _cried > 15000:
		_cried = now
		announce.rpc("STOP THIEF!\nThey are running for the servers with it", "alarm")


func swallow(e: Enemy) -> void:
	if books > 0 and not (home(Stacks.HARDCOVER) and randf() < .5):
		books -= 1
		announce.rpc("%s TOOK A BOX\n%d left" % [e.foe.name, books], "down")


func books_gone(e: Enemy) -> void:
	enemy_died.rpc(e.id)
	if _bench:
		books += 1
		return
	announce.rpc("%s GONE\n%d boxes of books left" % [Items.PROPS[e.cargo if e.cargo else Items.BOOKS].plural.to_upper(), books], "down")


func _drop_kept(kind: int, at: Vector3) -> void:
	kind = kind if kind else Items.BOOKS
	loose[_drop_near(kind, at, 0)] = kind


func world_floor(p: Vector3) -> Vector3:
	return Vector3(p.x, world.floor_under(p), p.z)


## What the tower does for us between waves.
func _return_loan() -> void:
	if home(Stacks.LOAN) and _boxes_about() < BOOKS:
		books += 1
		announce.rpc("RETURNED ON TIME\nA lost box came home. %d of %d" % [books, BOOKS], "done")
	if home(Stacks.REFERENCE):
		_learn_any()


func _learn_any() -> void:
	var pool := range(Builds.LIST.size()).filter(func(i: int) -> bool: return not i in known and not Builds.LIST[i].found and not Builds.LIST[i].hidden and Unlocks.open(Items.PLAN * 1000 + i))
	if not pool.is_empty():
		_learn(Items.PLAN * 1000 + int(pool.pick_random()))


## Boxes that still exist somewhere: in the tower, on the ground, on a back, or in a thief's arms.
func _boxes_about() -> int:
	var out := loose.values().count(Items.BOOKS) + books
	for n: int in carried.values():
		out += n
	for e: Enemy in enemies.values():
		out += int(e.carrying and e.cargo == Items.BOOKS) + e.hold.get(Items.BOOKS, 0)
	return out


## After a wave there is something new for the pile somewhere out in the old world.
func _hide_books() -> void:
	if world.places.is_empty():
		return
	var place: Dictionary = world.places.filter(func(p: Dictionary) -> bool: return not p.spots.is_empty()).pick_random()
	var spot: Vector3 = _beside(place.spots.pick_random().at)
	var kind: int = Items.BOOKS if _boxes_about() < BOOKS or randf() < .4 else [Items.ART, Items.ART, Items.EXPERT].pick_random()
	_add_prop(kind, spot, randi() % Items.EXPERTS.size())
	announce.rpc("%s SPOTTED\nAt %s, to the %s" % [Items.PROPS[kind].plural.to_upper(), place.name, _compass(atan2(spot.z - box_pos.z, spot.x - box_pos.x))], "done")


func count(kind: int) -> int:
	return enemies.values().filter(func(e: Enemy) -> bool: return e.kind == kind).size()


## Spyware has eyes on someone. They get told once, and everyone else gets told constantly.
func watch_player(p: Player) -> void:
	if not watched.has(p.peer):
		being_watched.rpc_id(p.peer)
	watched[p.peer] = 3.0


## A Titan backs up to two promising young sloplings.
func fund_near(titan: Enemy) -> void:
	var left := 2
	for e: Enemy in enemies.values():
		if left > 0 and e != titan and e.backer == 0 and not e.foe.siege and not e.foe.rack and not e.foe.boss and e.kind != Foes.TITAN and e.position.distance_to(titan.position) < 12:
			left -= 1
			e.backer = titan.id
			e.max_hp = int(e.max_hp * 1.8)
			e.hp = e.max_hp
			e.hype = 20.0
			funded.rpc(e.id)


func _pop_bubble(titan: int) -> void:
	var popped := 0
	for e: Enemy in enemies.values():
		if e.backer == titan:
			popped += 1
			e.hype = 0
			e.stun = 1.5
			hurt_enemy(e, int(e.max_hp * .7))
	if popped:
		announce.rpc("THE BUBBLE POPPED\n%d startups lost their funding" % popped, "done")


## Things every slop wants to know, worked out once for all of them.
func _watch() -> void:
	for id: int in watched.keys():
		watched[id] -= .5
		if watched[id] <= 0:
			watched.erase(id)
	for i: int in power.machines: # help yourself to a tomato
		if power.machines[i].kind == World.GARDEN:
			for p: Player in players.values():
				if p.position.distance_to(power.centre(i)) < 3:
					heal.rpc_id(p.peer, 1)
	hunters.clear()
	for e: Enemy in enemies.values():
		if e.goal == Enemy.HUNT and is_instance_valid(e.prey):
			hunters[e.prey.peer] = hunters.get(e.prey.peer, 0) + 1
	unguarded = not players.values().any(func(p: Player) -> bool: return p.alive and p.position.distance_to(box_pos) < 22)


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
	var elite := 0
	if not Foes.LIST[k].boss and randf() < tier() * .07:
		elite = randi_range(1, 3)
	_make_enemy(_take_id(), k, horde.drop_point(k), elite, tier())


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
	if hosting:
		_funded.erase(id) # ids get reused
	elif _funded.has(id):
		e.show_funding()
	if sandbox or kind == Foes.RACK:
		return e
	if e.foe.boss:
		if hosting:
			e.max_hp = int(e.max_hp * (.6 + .4 * players.size()))
			e.hp = e.max_hp
		boss = e
		hud.tips.alert("foe%d" % kind)
	elif not _bench:
		hud.tips.alert("elite%d" % elite if elite else "foe%d" % kind)
	return e


## Pushes crowded enemies apart, looking only at neighbours in a coarse grid.
func _separate() -> void:
	var grid := {}
	for e: Enemy in enemies.values():
		e.push = Vector3.ZERO
		if e.kind == Foes.RACK:
			continue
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
	if b == World.AIR or b == World.BEDROCK or _footing(Vector3(c) + Vector3.ONE * .5):
		return
	if b < World.BEDROCK: # slop digs with the same brush you do
		carve_fx.rpc(Vector3(c) + Vector3.ONE * .5, 1.2, dmg * 3.0)
		return
	var i := World.idx(c.x, c.y, c.z)
	if by >= 0 and not World.is_old(b) and power.near(World.DOME, Vector3(c), 11):
		dmg = ceili(dmg * .5)
	var left: int = _damage.get(i, World.hp_of[b]) - dmg
	if left > 0:
		_damage[i] = left
		_show_wear(i)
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
	data.resize(enemies.size() * 15)
	var o := 0
	for e: Enemy in enemies.values():
		data.encode_u16(o, e.id)
		data[o + 2] = e.kind
		data[o + 13] = e.elite + (4 if e.fusing else 0)
		data[o + 14] = e.cargo
		data.encode_u16(o + 3, int(e.position.x * 128))
		data.encode_u16(o + 5, clampi(int(e.position.y * 128), 0, 65535))
		data.encode_u16(o + 7, int(e.position.z * 128))
		data[o + 9] = int(fposmod(e.rotation.y, TAU) / TAU * 256) & 255
		data[o + 10] = clampi(ceili(e.hp * 255.0 / e.max_hp), 0, 255)
		data[o + 11] = mini(e.pct, 255)
		data[o + 12] = e.status()
		o += 15
	_bytes += data.size()
	for from in range(0, data.size(), 1200): # what fits in one packet
		snapshot.rpc(data.slice(from, from + 1200))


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
	burst(pos + Vector3.UP * .8, Color("ff6ad5"), 14, 6.0)


## A puff of little bits.
func burst(pos: Vector3, color: Color, amount: int, speed: float) -> void:
	var p := CPUParticles3D.new()
	var s := SphereMesh.new()
	s.radius = .09
	s.height = .18
	s.radial_segments = 8
	s.rings = 4
	s.material = _glow(color)
	p.mesh = s
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = .6
	p.direction = Vector3.UP
	p.spread = 80
	p.initial_velocity_min = speed * .4
	p.initial_velocity_max = speed
	p.scale_amount_curve = _shrink()
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func _shrink() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c


func _scenery() -> void:
	Looks.scenery(self)


func _restart() -> void:
	_clear()
	_begin_host()
	reset.rpc()
	welcome.rpc(world.pack(), box_pos, fort.pack(), stacks != null, holder)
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
		elif e.physical_keycode == KEY_F3:
			hud.debug.visible = not hud.debug.visible
		elif e.physical_keycode == KEY_M:
			hud.chart.toggle()
		elif e.physical_keycode == KEY_H:
			hud.tips.toggle()
		elif e.physical_keycode == KEY_ENTER and over and hosting:
			_restart()
		elif e.physical_keycode == KEY_B and sandbox and not hud.inventory.visible:
			if hud.creator.visible:
				hud.creator.close()
			else:
				hud.creator.open()
		elif e.physical_keycode == KEY_ESCAPE and hud.creator.visible:
			hud.creator.close()
		elif hud.tower.visible:
			if e.physical_keycode in [KEY_E, KEY_TAB, KEY_ESCAPE]:
				hud.tower.close()
			elif e.physical_keycode == KEY_F:
				req_stoke.rpc_id(1)
		elif e.physical_keycode == KEY_TAB and not hud.inventory.visible and not hud.creator.visible and _me.alive and not over:
			hud.inventory.open()
		elif e.physical_keycode in [KEY_TAB, KEY_ESCAPE] and hud.inventory.visible:
			hud.inventory.close()
		elif e.physical_keycode == KEY_ESCAPE:
			hud.settings.open()


## Rescued experts trail along behind whoever is taking them home.
func _walk_crew(dt: float) -> void:
	for id: int in players:
		var n: int = haul.get(id, {}).get("expert", 0)
		var line: Array = _crew.get_or_add(id, [])
		while line.size() > n:
			line.pop_back().queue_free()
		while line.size() < n:
			var m := MeshInstance3D.new()
			m.mesh = Models.prop(Items.EXPERT)
			add_child(m)
			m.position = players[id].position
			line.append(m)
		var ahead: Vector3 = players[id].position
		for m: MeshInstance3D in line:
			var to := ahead - m.position
			if to.length() > 14:
				m.position = ahead
			elif Vector2(to.x, to.z).length() > 1.4:
				m.position += to * minf(1, dt * 3)
				m.rotation.y = lerp_angle(m.rotation.y, atan2(-to.x, -to.z), dt * 8)
				m.rotation.z = sin(Time.get_ticks_msec() * .012) * .07
			ahead = m.position
	for id: int in _crew.keys():
		if not players.has(id):
			for m: MeshInstance3D in _crew[id]:
				m.queue_free()
			_crew.erase(id)


func _process(dt: float) -> void:
	if started:
		_walk_crew(dt)
	if not started:
		return
	if not hosting: # missed a death message or it left the snapshot
		var now := Time.get_ticks_msec()
		for e: Enemy in enemies.values():
			if now - e.seen > 1500:
				enemies.erase(e.id)
				e.queue_free()
	horn_t -= dt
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
	if enemies.values().any(func(e: Enemy) -> bool: return e.carrying):
		hud.tips.alert("steal")
	elif power.demand > power.supply and power.stored <= 0 and power.supply > 0:
		hud.tips.alert("brownout")
	if _bench:
		_bench_step(dt)


# --- Benchmark: godot --path . -- --bench [--host | --join=IP] [--secs=20] [--shot=/abs/file.png]

func _bench_fort(c: Vector3i) -> void:
	for y in 4:
		for d in range(-5, 6):
			for p: Vector2i in [Vector2i(d, -5), Vector2i(d, 5), Vector2i(-5, d), Vector2i(5, d)]:
				world.set_block(World.idx(c.x + p.x, c.y + y, c.z + p.y), World.PLANK if y > 1 else World.BRICK, int(absi(p.x) == 5))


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
	print("BENCH role=%s players=%d enemies=%d frame_avg=%.2fms p99=%.2fms worst=%.2fms path=%.0fms chunk=%.1fms net=%.1fKB/s books=%d kills=%d broken(by kind)=%s" % [
		"host" if hosting else "client", players.size(), enemies.size(), total / _frames.size(),
		_frames[int(_frames.size() * .99)], _frames[-1], world.flow_ms, world.mesh_ms, _kbps, books, kills, broken])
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
