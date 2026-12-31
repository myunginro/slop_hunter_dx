class_name Game
extends Node3D
## Tech test: menu, networking, horde spawning, HUD and an automated benchmark.
## The host owns blocks, enemies and the Box. Each player owns their own movement.

const PORT := 19990
const HORDE := 100

static var inst: Game

var world: World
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
var broken: Array[int] = [0, 0, 0] # blocks destroyed, by enemy kind

var _me: Player
var _next_id := 1
var _spawn_left := 0
var _spawn_dir := 0.0
var _snap_t := 0.0
var _damage := {}
var _dead := {}
var _menu: Control
var _name_box: LineEdit
var _ip_box: LineEdit
var _status: Label
var _info: Label
var _hint: Label
var _cross: Label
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
	_hud()
	multiplayer.connected_to_server.connect(func() -> void: hello.rpc_id(1, _name_box.text))
	multiplayer.connection_failed.connect(_to_menu.bind("Could not reach that host."))
	multiplayer.server_disconnected.connect(_to_menu.bind("The host left."))
	multiplayer.peer_disconnected.connect(_drop_player)
	multiplayer.peer_connected.connect(func(id: int) -> void: print("Peer connected: ", id))
	if _bench:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if _args.has("join"):
		_ip_box.text = _args.join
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
		_status.text = "Could not host on UDP port %d: %s" % [PORT, error_string(err)]
		return
	multiplayer.multiplayer_peer = p
	_begin_host()


func _join() -> void:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(_ip_box.text.strip_edges(), PORT)
	if err != OK:
		_status.text = "Bad address: %s" % error_string(err)
		return
	multiplayer.multiplayer_peer = p
	_status.text = "Dialing..."


func _to_menu(why: String) -> void:
	print("Session ended: ", why)
	if _bench:
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	started = false
	hosting = false
	for n: Node in players.values() + enemies.values():
		n.queue_free()
	players.clear()
	enemies.clear()
	_dead.clear()
	if world:
		world.queue_free()
		world = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.show()
	_status.text = why


func _begin_host() -> void:
	hosting = true
	world = World.new()
	add_child(world)
	world.generate(int(_args.get("seed", "1999")))
	names = {1: _name_box.text}
	@warning_ignore("integer_division")
	var c := Vector3i(World.SX / 2, 0, World.SZ / 2)
	c.y = world.top_y(c.x, c.z)
	_enter(Vector3(c.x + .5, world.ground(c.x + .5, c.z + .5), c.z + .5))
	world.set_goal(c)
	if _bench:
		_bench_fort(c)
		release_horde.rpc_id(1)


func _enter(box: Vector3) -> void:
	box_pos = box
	var m := MeshInstance3D.new()
	m.mesh = Models.the_box()
	m.position = box
	world.add_child(m)
	started = true
	_menu.hide()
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
	set_names.rpc(names)


@rpc("any_peer", "call_local", "reliable")
func req_place(i: int, b: int) -> void:
	if not multiplayer.is_server() or i < 0 or i >= world.vox.size() or world.vox[i] != World.AIR:
		return
	if b != World.PLANK and b != World.BRICK:
		return
	var cell := AABB(Vector3(World.cell_of(i)), Vector3.ONE)
	if cell.intersects(AABB(box_pos - Vector3(.5, 0, .5), Vector3(1, .9, 1))):
		return
	for p: Player in players.values():
		if p.alive and cell.intersects(AABB(p.position - Vector3(Player.HW, 0, Player.HW), Vector3(Player.HW * 2, Player.H, Player.HW * 2))):
			return
	for e: Enemy in enemies.values():
		if cell.intersects(e.aabb()):
			return
	put_block.rpc(i, b)


@rpc("any_peer", "call_local", "reliable")
func req_dig(i: int) -> void:
	if multiplayer.is_server() and i >= 0 and i < world.vox.size():
		damage_block(World.cell_of(i), 30)


@rpc("any_peer", "call_local", "reliable")
func req_hit(id: int, dmg: int) -> void:
	if not multiplayer.is_server() or not enemies.has(id):
		return
	var e: Enemy = enemies[id]
	e.hp -= clampi(dmg, 0, 100)
	hit_fx.rpc(id)
	if e.hp <= 0:
		kills += 1
		enemy_died.rpc(id)


@rpc("any_peer", "call_local", "reliable")
func release_horde() -> void:
	if multiplayer.is_server():
		_spawn_left = HORDE - enemies.size()
		_spawn_dir = randf() * TAU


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
	if world:
		world.set_block(i, b)


@rpc("authority", "call_local", "reliable")
func enemy_died(id: int) -> void:
	_dead[id] = true
	if enemies.has(id):
		_splat(enemies[id].position)
		enemies[id].queue_free()
		enemies.erase(id)


@rpc("authority", "call_local", "unreliable")
func hit_fx(id: int) -> void:
	if enemies.has(id):
		enemies[id].flash()


@rpc("authority", "call_local", "reliable")
func hurt(dmg: int) -> void:
	if not _me or not _me.alive or _me.frozen:
		return
	_me.hp -= dmg
	if _me.hp <= 0:
		_me.alive = false
		await get_tree().create_timer(4.0).timeout
		if is_instance_valid(_me) and started:
			_me.hp = 100
			_me.alive = true
			_me.vel = Vector3.ZERO
			_me.position = spawn_point()


@rpc("authority", "call_remote", "unreliable")
func snapshot(data: PackedByteArray, new_scan: float) -> void:
	if not started:
		return
	scan = new_scan
	_bytes += data.size()
	var now := Time.get_ticks_msec()
	for o in range(0, data.size(), 11):
		var id := data.decode_u16(o)
		if _dead.has(id):
			continue
		var pos := Vector3(data.decode_u16(o + 3), data.decode_u16(o + 5), data.decode_u16(o + 7)) / 512.0
		var e: Enemy = enemies.get(id)
		if e == null:
			e = _make_enemy(id, data[o + 2], pos)
		e.target = pos
		e.target_yaw = data[o + 9] / 256.0 * TAU
		e.hp = data[o + 10]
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


@rpc("any_peer", "call_local", "unreliable")
func tracer(from: Vector3, to: Vector3) -> void:
	if not started or from.distance_to(to) < .1:
		return
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(.03, .03, from.distance_to(to))
	b.material = _glow(Color("ffe88a"))
	m.mesh = b
	add_child(m)
	var up := Vector3.RIGHT if absf((to - from).normalized().y) > .98 else Vector3.UP
	m.look_at_from_position((from + to) * .5, to, up)
	get_tree().create_timer(.05).timeout.connect(m.queue_free)


# --- Simulation (host) -----------------------------------------------------

func _physics_process(dt: float) -> void:
	if not started or not hosting:
		return
	var t := Time.get_ticks_usec()
	if _bench and _spawn_left <= 0:
		_spawn_left = HORDE - enemies.size() # keep the load constant
	if _spawn_left > 0 and enemies.size() < HORDE and world.flow_ms > 0:
		_spawn_left -= 1
		_spawn()
	scanners = 0
	if not (_bench and _bench_t > float(_args.get("freeze", "9999"))): # freeze lets host and client worlds be compared
		_separate()
		var t_sep := Time.get_ticks_usec()
		# Half the horde thinks on each tick, at double the time step.
		var turn := Engine.get_physics_frames() & 1
		for e: Enemy in enemies.values():
			if e.id & 1 == turn:
				e.tick(dt * 2, self)
		if _bench and Time.get_ticks_usec() - t > 8000:
			print("BENCH slow tick t=%.1f separate=%dus move=%dus flow=%s" % [_bench_t, t_sep - t, Time.get_ticks_usec() - t_sep, world._flow_task >= 0])
	scan = clampf(scan + (minf(scanners * 2, 8) * 1.2 if scanners else -2.0) * dt, 0, 100)
	sim_ms = lerpf(sim_ms, (Time.get_ticks_usec() - t) / 1000.0, .1)
	if _bench and _bench_t > 5:
		_sims.append((Time.get_ticks_usec() - t) / 1000.0)
	_snap_t -= dt
	if _snap_t <= 0:
		_snap_t = 1.0 / 15.0
		_send_snapshot()


func _spawn() -> void:
	var a := _spawn_dir + randf_range(-.5, .5) + (PI if randf() < .3 else 0.0)
	var x := clampi(int(World.SX * .5 + cos(a) * 60), 2, World.SX - 3)
	var z := clampi(int(World.SZ * .5 + sin(a) * 60), 2, World.SZ - 3)
	var r := randf()
	var k := Enemy.WALKER if r < .6 else (Enemy.CLIMBER if r < .85 else Enemy.FLYER)
	_make_enemy(_next_id, k, Vector3(x + .5, world.top_y(x, z) + .1, z + .5))
	_next_id = _next_id % 65000 + 1


func _make_enemy(id: int, kind: int, pos: Vector3) -> Enemy:
	var e := Enemy.new()
	add_child(e)
	e.setup(id, kind, pos)
	enemies[id] = e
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
	var i := World.idx(c.x, c.y, c.z)
	var left: int = _damage.get(i, World.HP[b]) - dmg
	if left > 0:
		_damage[i] = left
		return
	_damage.erase(i)
	if by >= 0:
		broken[by] += 1
	put_block.rpc(i, World.AIR)


func _send_snapshot() -> void:
	if multiplayer.get_peers().is_empty():
		return
	var data := PackedByteArray()
	data.resize(enemies.size() * 11)
	var o := 0
	for e: Enemy in enemies.values():
		data.encode_u16(o, e.id)
		data[o + 2] = e.kind
		data.encode_u16(o + 3, int(e.position.x * 512))
		data.encode_u16(o + 5, clampi(int(e.position.y * 512), 0, 65535))
		data.encode_u16(o + 7, int(e.position.z * 512))
		data[o + 9] = int(fposmod(e.rotation.y, TAU) / TAU * 256) & 255
		data[o + 10] = maxi(0, e.hp)
		o += 11
	_bytes += data.size()
	snapshot.rpc(data, scan)


func enemy_on_ray(from: Vector3, dir: Vector3, reach: float) -> Enemy:
	var best: Enemy = null
	for e: Enemy in enemies.values():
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


func _label(parent: Node, size: int, preset: Control.LayoutPreset) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 14)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset != Control.PRESET_TOP_LEFT else Control.GROW_DIRECTION_END
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if preset != Control.PRESET_TOP_LEFT else HORIZONTAL_ALIGNMENT_LEFT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _hud() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_info = _label(ui, 16, Control.PRESET_TOP_LEFT)
	_cross = _label(ui, 22, Control.PRESET_CENTER)
	_hint = _label(ui, 18, Control.PRESET_CENTER_BOTTOM)
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_menu = CenterContainer.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_menu)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 380
	v.add_theme_constant_override("separation", 10)
	_menu.add_child(v)
	var title := _label(v, 46, Control.PRESET_CENTER)
	title.text = "SLOP HUNTER DX"
	var sub := _label(v, 16, Control.PRESET_CENTER)
	sub.text = "tech test. this game is a slop app."
	_name_box = LineEdit.new()
	_name_box.text = "Player %d" % randi_range(2, 99)
	v.add_child(_name_box)
	_button(v, "Solo", _solo)
	_button(v, "Host co-op", _host)
	_ip_box = LineEdit.new()
	_ip_box.text = "127.0.0.1"
	v.add_child(_ip_box)
	_button(v, "Join this address", _join)
	_status = _label(v, 16, Control.PRESET_CENTER)


func _button(parent: Node, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)


func _unhandled_input(e: InputEvent) -> void:
	if started and e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_G:
			release_horde.rpc_id(1)
		elif e.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(dt: float) -> void:
	if not started:
		_info.text = ""
		_hint.text = ""
		_cross.text = ""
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
		_info.text = "%d fps   %d slop   %d players\nhorde sim %.2f ms   path %.0f ms (thread)   chunk %.1f ms   net %.0f KB/s\nBOX SCANNED: %d%%   kills %d" % [
			Engine.get_frames_per_second(), enemies.size(), players.size(), sim_ms, world.flow_ms, world.mesh_ms, _kbps, scan, kills]
	_cross.text = "+" if _me.alive else "CONTINUE?"
	_hint.text = "HP %d    [%d] %s\nWASD move  Shift sprint  Space double jump  1-4 tools  G release horde  Esc mouse" % [maxi(0, _me.hp), _me.tool + 1, Player.TOOLS[_me.tool]]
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
		req_hit.rpc_id(1, enemies.keys()[0], 100) # light, steady churn
	if _bench_t < float(_args.get("secs", "20")):
		return
	_bench = false
	_frames.sort()
	_sims.sort()
	var total := 0.0
	for f in _frames:
		total += f
	print("BENCH role=%s players=%d enemies=%d frame_avg=%.2fms p99=%.2fms worst=%.2fms path=%.0fms chunk=%.1fms net=%.1fKB/s scan=%.0f kills=%d broken(walk,climb,fly)=%s" % [
		"host" if hosting else "client", players.size(), enemies.size(), total / _frames.size(),
		_frames[int(_frames.size() * .99)], _frames[-1], world.flow_ms, world.mesh_ms, _kbps, scan, kills, broken])
	if not _sims.is_empty():
		print("BENCH sim median=%.2fms p99=%.2fms" % [_sims[int(_sims.size() * .5)], _sims[int(_sims.size() * .99)]])
	var near := [0, 0, 0]
	for e: Enemy in enemies.values():
		if e.position.distance_to(box_pos) < 5:
			near[e.kind] += 1
	print("BENCH inside fort (walk,climb,fly)=%s vox_hash=%d" % [near, hash(world.vox + world.den)])
	if _args.has("shot"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_args.shot)
	get_tree().quit()
