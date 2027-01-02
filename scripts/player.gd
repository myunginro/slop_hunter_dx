class_name Player
extends Node3D
## Local player: input, movement, loadout, weapons, building. Remote players: a model that follows the network.

const HW := .3
const H := 1.75
const EYE := 1.6
const RALLY := {speed = 30.0, melee = 50.0, armor = 50.0}
const PISTOL_CAPACITY := 12
const PISTOL_RELOAD_TIME := 1.1
const SHOTGUN_CAPACITY := 2
const SHOTGUN_RELOAD_TIME := 1.4
## Falling pulls harder than rising, so jumps are quick and land with some weight.
const RISE := 34.0
const FALL := 52.0
const JUMP := 10.2 # about a metre and a half
const SWIPE := 1.1 # trackpad travel per weapon
const BUILD := 100 # tools from here up are build items

var peer := 1
var local := false
var alive := true
var hp := 100.0
var shield := 0.0
var film := 0 # photos waiting in the camera
var hooked := false # a slop video has our attention
var _typed := 0
var _had := {} # weapons that already gave their ammo bonus
var _swipe := 0.0
var _stepped := 0
var _swiped := 0 # when the trackpad last moved, in ms
var ammo := 60 - PISTOL_CAPACITY
var pistol_rounds := PISTOL_CAPACITY
var shotgun_shells := SHOTGUN_CAPACITY
var _shotgun_spent := 0
var _ejecting_shells := 0
var _reload_left := 0.0
var bag: Array[int] = [0, 1, 2] # weapon indices, up to Items.BAG
var gear := {head = -1, body = -1, feet = -1, gadget = -1}
var knacks := {} # index -> count
var pitch := 0.0
var tool := 0 # weapon index, or BUILD + build index
var vel := Vector3.ZERO
var cam: Camera3D
var frozen := false # tests: ignore input
var gadget_t := 0.0
var apm := 0.0
var seat := -1 # cell index of the Potato Cannon we are manning
var coffee := 0.0 # seconds left of an Espresso
var settling := 0.0 # how long T has been held, for putting the books down
var roped := false
var _off_rope := 0.0 # no grabbing it again right after a jump
var _ring: MeshInstance3D
var rally := 0.0 # seconds left of the Vuvuzela's charge
var weak := Vector3.INF # the glowing weak spot, for digging and demolition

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
var _shots := 0
var _dodge := 0.0 # time left in an air dodge
var _slide := 0.0 # time left in a wavedash slide
var _pull := Vector3.INF # grappling target
var _pull_t := 0.0
var aimed := -1 # cell the wrench points at
var why := "" # what is wrong with placing here
var strain := 0.0
var _plan := {}
var _marked := PackedInt32Array() # cells of the last piece placed
var _planned := {}
var _plan_key := []
var _strain_key := Vector2i.ZERO
var _face := 0
var _turned := 0
var _clicked := false # a new press, not one still held
var _last := [Items.PICKAXE, BUILD] # last weapon, last build item
var _use_t := 0.0
var _e_held := false
var _shake := 0.0
var _hurt_t := 0.0
var _down_t := 0.0 # when S was last tapped, for the Fight Stick
var _keys: Array = [] # [time, key] of recent presses, for the APM Rig
var _past: Array = [] # [position, hp] every quarter second, for the rewind tape
var _past_t := 0.0
var _burn_t := 0.0
var _stats := {}
const PORT_ONE_MODEL := preload("res://assets/port_one/port_one.glb")
const PortOneView := preload("res://scripts/port_one_view.gd")
const ArsenalView := preload("res://scripts/arsenal_view.gd")
const ViewHands := preload("res://scripts/view_hands.gd")
const HumanAvatar := preload("res://scripts/human_avatar.gd")

var avatar: HumanAvatar
var _port_one: PortOneView
var _arsenal: ArsenalView
var _build_hands: ViewHands
var _held: MeshInstance3D
var _head: Node3D
var _torch: SpotLight3D
var _shade := 0.0 # how little daylight gets to us
var _dark := 0.0
var _shade_t := 0.0
var _spot: MeshInstance3D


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
		_arsenal = ArsenalView.new()
		_held.add_child(_arsenal)
		_build_hands = ViewHands.new()
		_build_hands.elbow_anchor = _held
		_build_hands.hide()
		_held.add_child(_build_hands)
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
		_spot = MeshInstance3D.new()
		_spot.mesh = Models.marker(Color("ffef9a"), false)
		_spot.top_level = true
		_spot.hide()
		add_child(_spot)
	else:
		var tag := Label3D.new()
		tag.text = label
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.1
		tag.pixel_size = .006
		add_child(tag)
	avatar = HumanAvatar.new()
	add_child(avatar)
	avatar.setup(Color.from_hsv(fmod(id * .618, 1.0), .55, .7), -1, local)
	if not local:
		avatar.attach("right_hand", _held)
	set_tool(0)


# --- Loadout -----------------------------------------------------------------

func stat(key: String) -> float:
	return _stats.get(key, 0.0) + (Game.inst.stacks.bonus(key) if Game.inst.stacks else 0.0) + (RALLY.get(key, 0.0) if rally > 0 else 0.0)


func shake(n: float) -> void:
	_shake = maxf(_shake, n)


## The weapon in hand, or the last one while building.
func weapon() -> int:
	return tool if tool < BUILD else _last[0]


## Which weapon a full bag gives up.
func swap_slot() -> int:
	return tool if tool in bag and tool != Items.PICKAXE else bag[-1]


func max_hp() -> float:
	return 100.0 + stat("hp")


func recount() -> void:
	_stats = {}
	for slot: String in gear:
		if gear[slot] >= 0:
			_add(Items.GEAR[gear[slot]].add, 1)
	for k: int in knacks:
		_add(Items.KNACKS[k].add, knacks[k])
	hp = minf(hp, max_hp())
	shield = minf(shield, stat("shield"))
	Game.inst.set_perks.rpc_id(1, {forage = stat("forage"), luck = stat("luck"), quiet = stat("quiet"), cheap = stat("cheap"), dig = stat("dig")})


func _add(what: Dictionary, n: int) -> void:
	for k: String in what:
		_stats[k] = _stats.get(k, 0.0) + what[k] * n


## Takes a loot item. Returns the code of anything we had to drop, or 0.
func take(code: int) -> int:
	@warning_ignore("integer_division")
	var category := code / 1000
	var i := code % 1000
	var dropped := 0
	match category:
		Items.WEAPON:
			if i in bag or not _had.has(i): # dropping and retaking is not a supply line
				ammo += 15
			_had[i] = true
			if not i in bag:
				if bag.size() >= Items.BAG:
					var swap := bag.find(swap_slot())
					dropped = Items.WEAPON * 1000 + bag[swap]
					bag[swap] = i
				else:
					bag.append(i)
				set_tool(i)
		Items.WEAR:
			var slot: String = Items.GEAR[i].slot
			if gear[slot] >= 0:
				dropped = Items.WEAR * 1000 + gear[slot]
			gear[slot] = i
			if slot == "gadget":
				gadget_t = 0
		Items.KNACK:
			knacks[i] = knacks.get(i, 0) + 1
	recount()
	return dropped


## Lets go of one item. The pickaxe stays.
func discard(code: int) -> bool:
	var i := code % 1000
	match code - i:
		Items.WEAPON * 1000:
			if i == Items.PICKAXE or not i in bag:
				return false
			bag.erase(i)
			_had[i] = true
			if _last[0] == i:
				_last[0] = bag[0]
			if tool == i:
				set_tool(bag[0])
		Items.WEAR * 1000:
			var slot: String = Items.GEAR[i].slot
			if gear[slot] != i:
				return false
			gear[slot] = -1
		Items.KNACK * 1000:
			if not knacks.has(i):
				return false
			knacks[i] -= 1
			if knacks[i] <= 0:
				knacks.erase(i)
		_:
			return false
	recount()
	return true


func damage(n: float) -> void:
	_hurt_t = 5.0
	var a := stat("armor")
	n *= 1.0 - a / (a + 100.0)
	var soaked := minf(shield, n)
	shield -= soaked
	hp -= n - soaked


func grounded() -> bool:
	return _on_floor


func building() -> bool:
	return tool >= BUILD


func set_tool(t: int) -> void:
	if local and t < BUILD and not t in bag:
		return
	if t != tool:
		_reload_left = 0.0
	tool = t
	var has_view := _arsenal != null and _arsenal.equip(t)
	_last[1 if building() else 0] = t
	if t == Items.PORT_ONE and local:
		if _port_one == null:
			_port_one = PortOneView.new()
			_held.add_child(_port_one)
			_port_one.setup(PORT_ONE_MODEL)
		_held.mesh = null
	elif has_view:
		_held.mesh = null
	elif t >= BUILD and Builds.LIST[t - BUILD].tool == "weld":
		_held.mesh = Models.torch()
	elif t >= BUILD and Builds.LIST[t - BUILD].block != World.FILL:
		_held.mesh = Models.wrench()
	else:
		_held.mesh = Models.tool(t)
	if _port_one:
		_port_one.visible = t == Items.PORT_ONE
	if _build_hands:
		_build_hands.visible = building()
	_held.scale = Vector3.ONE * .55
	if t >= BUILD:
		_held.scale = Vector3.ONE * .7


func _slots() -> Array:
	return Builds.menu(Game.inst.known).map(func(i: int) -> int: return BUILD + i) if building() else bag


## The nine weapons the number keys reach. Only the sandbox carries more than one page.
func shown_bag() -> Array:
	@warning_ignore("integer_division")
	var page := maxi(0, bag.find(weapon())) / 9
	return bag.slice(page * 9, page * 9 + 9)


func _cycle(step: int) -> void:
	var s := _slots()
	set_tool(s[wrapi(s.find(tool) + step, 0, s.size())])


func net_state(pos: Vector3, yaw: float, new_pitch: float, t: int, is_alive: bool) -> void:
	_target = pos
	_yaw = yaw
	pitch = new_pitch
	alive = is_alive
	visible = is_alive
	if t != tool:
		set_tool(t)


# --- Input and movement ------------------------------------------------------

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
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_clicked = true
	elif e is InputEventPanGesture and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_pan(e.delta)
	elif e is InputEventKey and e.pressed and not e.echo:
		_count_key(e.physical_keycode)
		var n: int = e.physical_keycode - KEY_1
		var s := _slots() if building() else shown_bag()
		if n >= 0 and n < mini(9, s.size()):
			set_tool(s[n])
		elif e.physical_keycode == KEY_Q:
			set_tool(_last[0] if building() else _last[1])
		elif e.physical_keycode == KEY_S:
			_down_t = .55
		elif e.physical_keycode == KEY_R and alive and seat < 0:
			if building():
				_turned = (_turned + 1) % 4
			elif reload_capacity() > 0:
				_start_reload()
			else:
				_develop(Game.inst)
		elif e.physical_keycode == KEY_X:
			Game.inst.hud.card.leave()
		elif e.physical_keycode == KEY_F and alive:
			if building() and aimed >= 0 and Game.inst.power.machines.has(aimed) and Power.grows(Game.inst.power.machines[aimed].info):
				_hammer(Game.inst, Game.inst.power.centre(aimed))
				Game.inst.req_mark.rpc_id(1, aimed)
			elif building() and aimed >= 0 and Fort.better(Game.inst.world.vox[aimed], Game.inst.known) >= 0:
				_hammer(Game.inst, Vector3(World.cell_of(aimed)) + Vector3.ONE * .5)
				Game.inst.req_upgrade.rpc_id(1, aimed)
			else:
				use_gadget(Game.inst)
		elif e.physical_keycode == KEY_SPACE and alive:
			_jump()
		elif e.physical_keycode == KEY_CTRL and alive and not _on_floor and _dodge <= 0:
			_air_dodge()


## Two fingers on a trackpad. Travel adds up to steps, and a flick's long tail cannot run away with it.
func _pan(by: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var d := by.y if absf(by.y) >= absf(by.x) else by.x
	if now - _swiped > 250 or d * _swipe < 0:
		_swipe = 0
	_swiped = now
	_swipe += clampf(d, -SWIPE, SWIPE)
	if absf(_swipe) >= SWIPE:
		_swipe = 0
		if now - _stepped > 90:
			_stepped = now
			_cycle(1 if d > 0 else -1)


## Mashing one key does not count. Variety is the skill.
func _count_key(k: int) -> void:
	var now := Time.get_ticks_msec()
	if _keys.is_empty() or _keys[-1][1] != k:
		_keys.append([now, k])
	while not _keys.is_empty() and now - _keys[0][0] > 2500:
		_keys.pop_front()


func _jump() -> void:
	if roped:
		roped = false
		_off_rope = .45
		_coyote = 0
		_jumps = 1
		vel = _wish() * 7.0 + Vector3.UP * 7.0
		return
	if _coyote > 0:
		_jumps = 1
	elif _jumps < 2 + int(stat("jumps")):
		_jumps = maxi(_jumps, 1) + 1
	else:
		return
	_coyote = 0
	_slide = 0
	vel.y = JUMP * sqrt(1.0 + stat("jump") / 100.0)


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
	if cam:
		_shake = maxf(0, _shake - dt * 1.6)
		cam.h_offset = randf_range(-1, 1) * _shake * .12
		cam.v_offset = randf_range(-1, 1) * _shake * .12
	_head.rotation.x = pitch
	_held.position = Vector3(.28, -.24, -.38 + _kick * .12)
	if tool == Items.PORT_ONE and _port_one:
		_held.position = Vector3(.20, -.225, -.50)
		_held.rotation = Vector3.ZERO
		_port_one.advance(dt)
	elif _arsenal and _arsenal.visible:
		_held.position = Vector3(.24, -.235, -.42) + ArsenalView.HOLD_OFFSETS.get(tool, Vector3.ZERO)
		_held.rotation_degrees = Vector3(0, -17, -11) if tool == Items.FOLDING_CHAIR else Vector3.ZERO
		_arsenal.advance(dt, reload_progress(), loaded_rounds(), reload_loadable(), _ejecting_shells)
	elif not building() and Items.WEAPONS[tool].kind == "melee": # a full swing
		_held.rotation = Vector3(-_kick * 1.2, _kick * 2.2 * (1 if _combo % 2 == 0 else -1), 0)
	else:
		_held.rotation = Vector3(_kick * (-.9 if tool == Items.PICKAXE or building() else .3), 0, 0)
	if _build_hands and _build_hands.visible:
		var build: Dictionary = Builds.LIST[tool - BUILD]
		var grip := Vector3(.037, .012, .046)
		if build.tool == "weld":
			grip = Vector3(.063, -.176, .057)
		elif build.block == World.FILL:
			grip = Vector3(.07, -.15, -.21)
		_build_hands.hold(ViewHands.RIGHT, grip)
	_shade_t -= dt
	if _shade_t <= 0:
		_shade_t = .25
		_dark = Game.inst.world.shade(position)
	_shade = move_toward(_shade, _dark, dt * 1.5)
	if local:
		Looks.set_shade(_shade)
	_torch.visible = Game.inst.night > .5 or _shade > .6 # caves and dams are dark
	if not local:
		var before := position
		var f := 1.0 - exp(-16.0 * dt)
		position = position.lerp(_target, f)
		rotation.y = lerp_angle(rotation.y, _yaw, f)
		var moved := position - before
		avatar.pose(dt, Vector2(moved.x, moved.z).length() / maxf(dt, .001), pitch, true)
		_held.position = Vector3.ZERO
		var grip := avatar.socket("right_hand")
		_held.basis = (grip.global_basis.inverse() * _head.global_basis).scaled(Vector3.ONE * _held.scale.x)
		return
	avatar.pose(dt, Vector2(vel.x, vel.z).length(), pitch, true)
	var g := Game.inst
	if not frozen:
		_move(minf(dt, .05), g)
		_upkeep(dt, g)
		_gaze(dt, g)
		_survey(g)
		if alive and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not g.over:
			if _cooldown <= 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				use_tool(g)
			elif _cooldown <= 0 and building() and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				_take_apart(g)
			var e := Input.is_physical_key_pressed(KEY_E)
			if e and (_use_t <= 0 or not _e_held):
				_use_t = .25
				var fresh := not _e_held
				_e_held = true
				g.interact(self, fresh)
			_e_held = e
	_settle(dt, g)
	_send -= dt
	if _send <= 0:
		_send = .05
		g.player_state.rpc(position, rotation.y, pitch, tool, alive)


## Hold T to put the books down. A ring shows where, and whether the spot will do.
func _settle(dt: float, g: Game) -> void:
	var mine := g.phase == Game.ROAM and g.holder == peer and alive and not g.sandbox
	var held := mine and not frozen and Input.is_physical_key_pressed(KEY_T)
	if not held:
		settling = 0
		if _ring:
			_ring.visible = false
		return
	var at := settle_spot(g)
	var why_not := g.site_why(at)
	if _ring == null:
		_ring = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 1.5
		t.outer_radius = 1.65
		t.rings = 32
		t.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		t.material = m
		_ring.mesh = t
		_ring.top_level = true
		add_child(_ring)
	_ring.visible = true
	_ring.global_position = at + Vector3.UP * .12
	_ring.scale = Vector3.ONE * (1.6 - clampf(settling / .8, 0, 1) * .6)
	_ring.mesh.material.albedo_color = Color("ffcf6a") if why_not == "" else Color("ff5a3a")
	if why_not != "":
		settling = 0
		g.toast(why_not)
		return
	var before := settling
	settling += dt
	if before < .8 and settling >= .8:
		g.req_settle.rpc_id(1, at)


## Two steps ahead, on the ground.
func settle_spot(g: Game) -> Vector3:
	var at := position - Vector3(sin(rotation.y), 0, cos(rotation.y)) * 2.0
	at.y = g.world.floor_under(at + Vector3.UP * .6)
	return at


func _upkeep(dt: float, g: Game) -> void:
	coffee -= dt
	_cooldown -= dt
	_update_reload(dt)
	_combo_t -= dt
	_use_t -= dt
	_down_t -= dt
	_hurt_t -= dt
	gadget_t -= dt
	rally -= dt
	if seat >= 0 and (not alive or not g.power.machines.has(seat) or g.power.centre(seat).distance_to(position) > 3.0):
		seat = -1
	apm = lerpf(apm, _keys.size() * 24.0, minf(1, dt * 4))
	if alive:
		hp = minf(max_hp(), hp + stat("regen") * dt)
		if _hurt_t <= 0:
			shield = minf(stat("shield"), shield + 14 * dt)
	_past_t -= dt
	if _past_t <= 0 and alive:
		_past_t = .25
		_past.append([position, hp])
		if _past.size() > 16:
			_past.pop_front()
	_spot.visible = weak != Vector3.INF and tool in [Items.PICKAXE, Items.SPADE] and weak.distance_to(position) < 6
	if _spot.visible:
		_spot.global_position = weak
		_spot.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * .012) * .25)
	# Hazards we built ourselves.
	var c := Vector3i((position + Vector3.UP * .3).floor())
	if alive and g.world.block(c) == World.LAVA:
		_burn_t -= dt
		if _burn_t <= 0:
			_burn_t = .4
			g.hurt(9)


func _move(dt: float, g: Game) -> void:
	var w := g.world
	_dodge -= dt
	_slide -= dt
	_pull_t -= dt
	var speed := (9.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 6.0) * (1.0 + stat("speed") / 100.0) * (.65 if hooked else 1.0) * (1.25 if coffee > 0 else 1.0)
	var wish := _wish() * speed
	var grip := 26.0
	if _dodge > 0:
		grip = 0.0
	elif _slide > 0:
		grip = 14.0
	elif _on_floor:
		grip = 70.0
	var flat := Vector3(vel.x, 0, vel.z).move_toward(wish, grip * dt)
	vel = Vector3(flat.x, vel.y - (RISE if vel.y > 0 else FALL) * g.gravity * dt, flat.z)
	var deep := Atlas.water(position.x, position.z) - position.y if not w.places.is_empty() else -1.0
	if deep > .8: # swimming
		vel.x *= 1.0 - dt * 2.5
		vel.z *= 1.0 - dt * 2.5
		vel.y = move_toward(maxf(vel.y, -6.0), 3.6 if Input.is_physical_key_pressed(KEY_SPACE) and alive else clampf((deep - 1.25) * 3, -2, 2), dt * 90)
		_jumps = 0
	if _pull_t > 0:
		var to := _pull - position
		vel = to.normalized() * 20.0
		if to.length() < 1.5:
			_pull_t = 0
			vel = vel.normalized() * 6 + Vector3.UP * 7
	var feet := Vector3i((position + Vector3.UP * .3).floor())
	if w.block(feet) == World.LADDER and wish != Vector3.ZERO:
		vel.y = 4.6
	_rope(dt, w, feet, wish)
	var falling := vel.y
	position = w.move_box(position, HW, H, vel * dt, World.FOR_PLAYERS)
	_on_floor = w.hit_floor
	if _on_floor and _dodge > 0:
		_dodge = 0
		_slide = .55
	if w.hit_floor or w.hit_ceil:
		vel.y = 0
	if _on_floor:
		_jumps = 0
		var on := w.block(Vector3i((position + Vector3.DOWN * .3).floor()))
		if on == World.PAD:
			vel.y = 20
			_on_floor = false
			Sfx.ui("dash")
		elif w.block(feet) == World.BANANA and wish != Vector3.ZERO:
			_slide = .4
		if falling < -28 and on != World.PAD: # seven metres or so
			g.hurt(int((-falling - 25) * 3.4))
	_coyote = .1 if _on_floor else _coyote - dt


## On a rope: look down and hold W to rappel fast, look up and hold W to climb slowly, let go to hang, Space to jump off.
func _rope(dt: float, w: World, feet: Vector3i, wish: Vector3) -> void:
	_off_rope -= dt
	var was := roped
	var cell := feet if w.block(feet) == World.ROPE else feet + Vector3i.UP
	roped = w.block(cell) == World.ROPE and _off_rope <= 0 and alive
	if not roped:
		return
	var ahead := Input.is_physical_key_pressed(KEY_W) and wish != Vector3.ZERO
	var slide := Input.is_physical_key_pressed(KEY_CTRL) or ahead and pitch < -.5
	var climb := ahead and pitch > -.1
	if _on_floor and not climb and not (slide and w.block(feet + Vector3i.DOWN) == World.ROPE):
		roped = false # only walking past the end of it
		return
	_jumps = 0
	if not was:
		vel.y = maxf(vel.y, -11.0)
	var to := Vector3(cell.x + .5 - position.x, 0, cell.z + .5 - position.z)
	var top := climb and w.block(feet) != World.ROPE and w.block(feet + Vector3i.UP) != World.ROPE or climb and w.block(feet + Vector3i.UP) == World.AIR
	if top: # over the edge
		vel.y = 4.6
		return
	if slide or climb or wish == Vector3.ZERO:
		vel.x = to.x * 8
		vel.z = to.z * 8
	vel.y = move_toward(vel.y, -11.0 if slide else (1.9 if climb else 0.0), dt * (30.0 if slide else 90.0))


# --- Weapons -----------------------------------------------------------------

## Damage multiplier for a weapon, from gear and knick-knacks.
func power(w: Dictionary) -> float:
	var close: bool = w.kind in ["melee", "dig"]
	return 1.0 + stat("melee" if close else "gun") / 100.0


## Every hit goes through here, so crits and procs work with every weapon.
func land_hit(g: Game, e: Enemy, w: Dictionary, dir: Vector3, mult := 1.0, bonus_force := Vector3.ZERO) -> void:
	var dmg: float = w.dmg * power(w) * mult
	var fx: int = w.fx
	var crit := randf() * 100 < stat("crit")
	g.hud.hit(crit)
	if crit:
		dmg *= 2
		Sfx.ui("ping", 1.6)
	if randf() * 100 < stat("ignite"):
		fx |= Items.BURN
	if randf() * 100 < stat("chill"):
		fx |= Items.SLOW
	var force: Vector3 = dir * w.force * (1.0 + stat("knock") / 100.0) + bonus_force
	g.req_hit.rpc_id(1, e.id, ceili(dmg), force, w.pct, fx, int(stat("leech")))
	if randf() * 100 < stat("pop"):
		g.req_blast.rpc_id(1, e.position + Vector3.UP * .6, 2.6, 35)
	if randf() * 100 < stat("zap"):
		g.req_zap.rpc_id(1, e.id, 20)


func _fire_cannon(g: Game, dir: Vector3) -> void:
	var w: Dictionary = Items.WEAPONS[Items.SHELL]
	_cooldown = w.rate
	if g.stash.stone < 1:
		Sfx.ui("deny")
		g.toast("Out of stone", "stone")
		return
	g.req_shell.rpc_id(1)
	g.throw_shot.rpc(Items.SHELL, g.power.centre(seat) + Vector3.UP * .5 + dir * 1.0, dir * w.speed, false)


func reload_capacity() -> int:
	match tool:
		Items.PISTOL: return PISTOL_CAPACITY
		Items.BOOMSTICK: return SHOTGUN_CAPACITY
	return 0


func loaded_rounds() -> int:
	match tool:
		Items.PISTOL: return pistol_rounds
		Items.BOOMSTICK: return shotgun_shells
	return 0


func reload_loadable() -> int:
	var missing := reload_capacity() - loaded_rounds()
	if missing <= 0:
		return 0
	var cost: int = Items.WEAPONS[tool].ammo
	@warning_ignore("integer_division")
	return mini(missing, ammo / cost)


func _reload_duration() -> float:
	return SHOTGUN_RELOAD_TIME if tool == Items.BOOMSTICK else PISTOL_RELOAD_TIME


func reload_progress() -> float:
	return 1.0 - _reload_left / _reload_duration() if _reload_left > 0.0 else -1.0


func _start_reload() -> void:
	if _reload_left > 0.0 or reload_loadable() <= 0:
		return
	_reload_left = _reload_duration()
	_ejecting_shells = _shotgun_spent if tool == Items.BOOMSTICK else 0
	Sfx.ui("clack", .83 if tool == Items.BOOMSTICK else 1.0)


func _update_reload(dt: float) -> void:
	if _reload_left <= 0.0:
		return
	if not alive or seat >= 0 or reload_capacity() == 0:
		_reload_left = 0.0
		return
	_reload_left = maxf(0.0, _reload_left - dt)
	if tool == Items.BOOMSTICK and _reload_left <= SHOTGUN_RELOAD_TIME * (1.0 - ArsenalView.SHELL_EJECT_PHASE):
		_shotgun_spent = 0
	if _reload_left == 0.0:
		var loaded := reload_loadable()
		ammo -= loaded * int(Items.WEAPONS[tool].ammo)
		if tool == Items.BOOMSTICK:
			shotgun_shells += loaded
		else:
			pistol_rounds += loaded
		if loaded > 0:
			Sfx.ui("clack", 1.05 if tool == Items.BOOMSTICK else 1.3)


func use_tool(g: Game) -> void:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	if seat >= 0:
		_fire_cannon(g, dir)
		return
	if building():
		_place(g, from, dir)
		return
	var w: Dictionary = Items.WEAPONS[tool]
	var required: int = w.ammo
	var available := ammo
	if reload_capacity() > 0:
		if _reload_left > 0.0:
			return
		available = loaded_rounds()
		required = 1
		if available == 0 and reload_loadable() > 0:
			_start_reload()
			return
	if available < required:
		_cooldown = .4
		Sfx.ui("deny")
		g.toast("Out of ammo", "ammo")
		return
	_shots += 1
	if tool == Items.BOOMSTICK:
		shotgun_shells -= 1
		_shotgun_spent += 1
		# Shells are prepaid when loaded. Thrift refunds one and Token Costs add a surcharge.
		if randf() * 100 < stat("thrift"):
			ammo += w.ammo
		elif _metered(g):
			ammo = maxi(0, ammo - int(w.ammo))
	elif w.ammo > 0 and _shots % int(w.ammo_every) == 0 and randf() * 100 >= stat("thrift"):
		var cost: int = w.ammo * (2 if _metered(g) else 1)
		if tool == Items.PISTOL:
			pistol_rounds = maxi(0, pistol_rounds - cost)
		else:
			ammo = maxi(0, ammo - cost)
	var haste := 1.0 + stat("rate") / 100.0
	if g.power.near(World.JUKEBOX, position, 12):
		haste += .25
	_cooldown = w.rate / haste
	_kick = 1.0
	match w.kind:
		"dig": _dig(g, from, dir, w)
		"melee": _swing(g, dir, w)
		"gun":
			for i: int in w.hits:
				_fire(g, from, _scatter(dir, w.spread), w)
			g.shot_fx.rpc(w.sound, position)
			if w.bell > 0:
				_type(g, dir, w)
		"shot":
			if tool == Items.LIBRARY:
				_open_stacks(g, from, dir, w)
			for i: int in w.hits:
				var booming: bool = w.every_boom > 0 and i == 0 and _shots % int(w.every_boom) == 0
				g.throw_shot.rpc(tool, from + dir * .5, _scatter(dir, w.spread) * w.speed, booming)
			g.shot_fx.rpc(w.sound, position)
		"cone": _cone(g, from, dir, w)
		"vape":
			g.vape_cloud.rpc(from + dir * .5, dir)
			g.shot_fx.rpc(w.sound, position)
			var annoyed := PackedInt32Array()
			for e in _in_cone(g, from, dir, w):
				if not e.foe.siege and not e.foe.boss:
					annoyed.append(e.id)
			if not annoyed.is_empty():
				g.req_taunt.rpc_id(1, annoyed)
			elif randf() < .5:
				g.toast(["Nobody is impressed", "You look like a douche", "Smells like blue", "Your teammates are pretending not to know you"].pick_random())
		"apm": _click(g, from, dir, w)
	if _arsenal and _arsenal.visible:
		var accent: bool = (w.bell > 0 and _typed % int(w.bell) == 0) or (w.slam and vel.y < -4)
		_arsenal.play(_cooldown, 1.5 if accent else 1.0)
		if tool == Items.PISTOL:
			shake(.13)
		elif tool == Items.BOOMSTICK:
			shake(.24)


## Token Costs nearby: everything is billed twice.
func _metered(g: Game) -> bool:
	return g.enemies.values().any(func(e: Enemy) -> bool: return e.kind == Foes.TOKENS and e.position.distance_to(position) < 9)


## End of the line: the bell rings and the carriage slams across everything in front of you.
func _type(g: Game, dir: Vector3, w: Dictionary) -> void:
	_typed += 1
	if _typed % int(w.bell) != 0:
		return
	Sfx.ui("ping", .9)
	Sfx.ui("smash", 1.5)
	_cooldown = .4
	_sweep(g, dir, w, 4.5, 4.0)


## Hits everything close in front.
func _sweep(g: Game, dir: Vector3, w: Dictionary, reach: float, mult: float) -> void:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	for e: Enemy in g.enemies.values():
		var to := (e.position - position) * Vector3(1, 0, 1)
		if to.length() < reach + e.girth() and absf(e.position.y - position.y) < 2.6 and not e.hidden() and (to.length() < .8 or to.normalized().dot(flat) > .3):
			land_hit(g, e, w, flat, mult, flat * 6 + Vector3.UP * 4)


func _open_stacks(g: Game, from: Vector3, dir: Vector3, w: Dictionary) -> void:
	g.rift.rpc(from + dir * 1.6, rotation.y, pitch)
	_sweep(g, dir, w, 3.0, 1.5)


## R: the camera spits out a photo of everyone it caught, each aimed at somebody in front of you.
func _develop(g: Game) -> void:
	if film <= 0 or tool != Items.CAMERA:
		return
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var faces := g.enemies.values().filter(func(e: Enemy) -> bool: return not e.hidden() and e.chest().distance_to(from) < 28 and (e.chest() - from).normalized().dot(dir) > .6)
	faces.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.chest().distance_to(from) < b.chest().distance_to(from))
	var speed: float = Items.WEAPONS[Items.POLAROID].speed
	for i in film:
		var aim := _scatter(dir, .2)
		if not faces.is_empty():
			aim = _scatter((faces[i % faces.size()].chest() - from).normalized(), .03)
		g.throw_shot.rpc(Items.POLAROID, from + dir * .5, aim * speed * randf_range(.8, 1.1), false)
	g.shot_fx.rpc("disc", position)
	film = 0
	_kick = 1.0
	_cooldown = .5
	if _arsenal:
		_arsenal.play(_cooldown, 1.25, true)


## Autoplay: a slop video in view drags your eyes back to it and your feet slow down.
func _gaze(dt: float, g: Game) -> void:
	hooked = false
	if not alive or g.sandbox:
		return
	var from := cam.global_position
	var near := 13.0
	var at := Vector3.ZERO
	for e: Enemy in g.enemies.values():
		if e.kind == Foes.VIDEO and e.stun <= 0:
			var to := e.chest() - from
			if to.length() < near and to.normalized().dot(-cam.global_basis.z) > .8 and g.world.raycast(from, to.normalized(), to.length() - .6).is_empty():
				near = to.length()
				at = to
				hooked = true
	if hooked:
		rotation.y = rotate_toward(rotation.y, atan2(-at.x, -at.z), dt * .9)
		pitch = move_toward(pitch, atan2(at.y, Vector2(at.x, at.z).length()), dt * .6)


func _scatter(dir: Vector3, spread: float) -> Vector3:
	return (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()


func _fire(g: Game, from: Vector3, dir: Vector3, w: Dictionary) -> void:
	var reach: float = w.reach
	var wall := g.world.raycast(from, dir, reach)
	if wall:
		reach = wall.dist
	if w.pierce:
		for e: Enemy in g.enemies.values():
			var hit: Variant = e.aabb().intersects_ray(from, dir)
			if hit != null and from.distance_to(hit) < reach and not e.hidden():
				land_hit(g, e, w, dir)
	else:
		var e := g.enemy_on_ray(from, dir, reach)
		if e:
			reach = from.distance_to(e.chest())
			land_hit(g, e, w, dir)
	g.tracer.rpc(_held.global_position + dir * .5, from + dir * reach)


## Digging carves smooth ground. Walls, trees and machines take damage instead.
## Hitting the glowing weak spot does double.
func _dig(g: Game, from: Vector3, dir: Vector3, w: Dictionary) -> void:
	Sfx.ui("swing")
	var e := g.enemy_on_ray(from, dir, w.reach)
	if e:
		land_hit(g, e, w, dir)
		return
	var hit := g.world.raycast(from, dir, 4.6, true)
	if hit.is_empty():
		weak = Vector3.INF
		return
	var at: Vector3 = from + dir * hit.dist
	var bonus := 1.0
	if weak != Vector3.INF and at.distance_to(weak) < .42:
		bonus = 2.0
		Sfx.ui("ping", 1.0 + (_combo % 8) * .1)
		_combo += 1
	else:
		_combo = 0
	var cell: Vector3i = hit.cell if not hit.ground else Vector3i((at - hit.normal * .3).floor())
	var refusal := World.digs(g.world.block(cell), w.with, hit.ground)
	if refusal != "":
		weak = Vector3.INF
		_combo = 0
		_cooldown = maxf(_cooldown, .45)
		Sfx.ui("ping", .6)
		g.burst(at, Color("ffe0a0"), 4, 4.0)
		g.toast(refusal)
		return
	Sfx.ui("dig")
	if bonus > 1:
		g.burst(at, Color("ffef9a"), 8, 5.0)
	if hit.ground:
		g.req_carve.rpc_id(1, at - hit.normal * .25, bonus, w.with)
	else:
		g.burst(at, Looks.dust(g.world.block(cell)), 5, 3.0)
		g.req_dig.rpc_id(1, World.idx(cell.x, cell.y, cell.z), bonus)
	var side: Vector3 = hit.normal.cross(Vector3.UP if absf(hit.normal.y) < .9 else Vector3.RIGHT).normalized()
	weak = at + (side * randf_range(-.6, .6) + side.cross(hit.normal) * randf_range(-.6, .6)) + hit.normal * .08


## Sweeping melee, with a trick for each weapon that has one.
func _swing(g: Game, dir: Vector3, w: Dictionary) -> void:
	_combo = _combo + 1 if _combo_t > 0 else 1
	_combo_t = .9
	var smash: bool = w.smash and _combo % 3 == 0
	if tool == Items.PORT_ONE and _port_one:
		_port_one.snap(.55 if smash else _cooldown, _combo, smash)
	var slam: bool = w.slam and vel.y < -4
	Sfx.ui("swing", .7 if smash or slam else 1.2)
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	if w.lunge > 0:
		var prey := g.enemy_on_ray(cam.global_position, dir, w.lunge)
		if prey:
			vel = (prey.position - position).normalized() * 18.0
			_dodge = .16
	if tool == 5 and _down_t > 0 and Input.is_physical_key_pressed(KEY_W): # down, forward, punch
		_down_t = 0
		g.throw_shot.rpc(Items.FIREBALL, cam.global_position + dir * .6, dir * Items.WEAPONS[Items.FIREBALL].speed, false)
		g.shot_fx.rpc("disc", position)
		return
	var landed := false
	var mult := 2.0 if smash else (3.0 if slam else 1.0)
	if tool == Items.TOTE:
		mult += .6 * g.carried.get(peer, 0)
	for e: Enemy in g.enemies.values():
		var to := e.position - position
		to.y = 0
		var reach: float = w.reach + e.girth()
		if to.length() < reach and absf(e.position.y - position.y) < 2.4 and not e.hidden() and (to.length() < .8 or to.normalized().dot(flat) > w.arc):
			landed = true
			land_hit(g, e, w, flat, mult, flat * 6.5 + Vector3.UP * 6 if smash or slam else Vector3.UP)
	if landed:
		Sfx.ui(w.sound if w.sound != "pistol" else ("smash" if smash or slam else "hit"))
	else:
		var hit := g.world.raycast(cam.global_position, dir, 3.0, true)
		if hit and not hit.ground:
			var c: Vector3i = hit.cell
			g.req_dig.rpc_id(1, World.idx(c.x, c.y, c.z), .5)
	if smash:
		_cooldown = .55


## Everything a cone weapon can see and reach.
func _in_cone(g: Game, from: Vector3, dir: Vector3, w: Dictionary) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e: Enemy in g.enemies.values():
		var to := e.chest() - from
		if to.length() < w.reach + e.girth() and not e.hidden() and to.normalized().dot(dir) > w.arc and g.world.raycast(from, to.normalized(), to.length() - .6).is_empty():
			out.append(e)
	return out


func _cone(g: Game, from: Vector3, dir: Vector3, w: Dictionary) -> void:
	g.shot_fx.rpc(w.sound, position)
	g.tracer.rpc(_held.global_position + dir * .4, from + _scatter(dir, .12) * w.reach * .8)
	var mult := 1.0
	if w.beat and absf(fposmod(Time.get_ticks_msec() / 1000.0 + .25, .5) - .25) < .09:
		mult = 3.0
		Sfx.ui("take", 1.4)
	var caught := 0
	for e in _in_cone(g, from, dir, w):
		land_hit(g, e, w, dir, mult)
		caught += 1
	if tool == Items.CAMERA:
		g.camera_flash.rpc(from + dir * .6)
		film = mini(Items.ROLL, film + caught)
		if film >= Items.ROLL: # the roll is full
			_develop(g)
		elif film > 0:
			g.toast("%d photos. R: fire them" % film if film > 1 else "1 photo. R: fire it")



## The APM Rig clicks on whatever is nearest the crosshair. Speed comes from your fingers.
func _click(g: Game, from: Vector3, dir: Vector3, w: Dictionary) -> void:
	_cooldown = lerpf(.4, .045, clampf(apm / 260.0, 0, 1))
	Sfx.ui("clack", randf_range(.9, 1.3))
	var best: Enemy = null
	var aim := .9
	for e: Enemy in g.enemies.values():
		var to := e.chest() - from
		if to.length() < w.reach and to.normalized().dot(dir) > aim and not e.hidden() and g.world.raycast(from, to.normalized(), to.length() - .8).is_empty():
			aim = to.normalized().dot(dir)
			best = e
	if best:
		land_hit(g, best, w, dir)
		g.tracer.rpc(best.position + Vector3.UP * 5, best.chest())


# --- Building ------------------------------------------------------------------

## What the wrench or torch points at, and where the next piece would go. Runs every frame in build mode.
func _survey(g: Game) -> void:
	aimed = -1
	why = ""
	_plan = {}
	if not building() or not alive or seat >= 0:
		g.fort.preview({}, 0, 0)
		g.fort.show_strain(-1)
		return
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var hit := g.world.raycast(from, dir, 6.0, true)
	var info: Dictionary = Builds.LIST[tool - BUILD]
	if hit and not hit.ground:
		aimed = World.idx(hit.cell.x, hit.cell.y, hit.cell.z)
	elif hit: # the foot of a plan counts as the plan
		var spot: Vector3 = from + dir * hit.dist
		for up in [0, 1, -1]:
			var q := Vector3i(floori(spot.x), floori(spot.y + .3) + int(up), floori(spot.z))
			if aimed < 0 and World.inside(q) and g.world.block(q) == World.SITE:
				aimed = World.idx(q.x, q.y, q.z)
		for i: int in _marked: # so does pointing next to what you just marked out
			var c := World.cell_of(i)
			if aimed < 0 and g.fort.sites.has(i) and Vector2(spot.x - c.x - .5, spot.z - c.z - .5).length() < 1.5:
				aimed = i
	if info.tool == "weld":
		g.fort.preview({}, 0, 0)
		var joined: bool = aimed >= 0 and World.shape_of[g.world.vox[aimed]] in Fort.JOINED
		g.fort.show_strain(aimed if joined else -1)
		var key := Vector2i(aimed, g.world.version)
		if joined and key != _strain_key:
			_strain_key = key
			strain = Stress.solve(g.world, [aimed]).strain.get(aimed, 0.0)
		return
	g.fort.show_strain(-1)
	if hit.is_empty() or info.block == World.FILL or (aimed >= 0 and g.fort.sites.has(aimed)):
		g.fort.preview({}, 0, 0)
		return
	_face = posmod(roundi(-rotation.y / (PI / 2)) + _turned, 4)
	var c: Vector3i = hit.prev
	if info.join and not hit.ground:
		var out := Vector3i(hit.normal.round())
		if out.y == 0: # away from the wall
			_face = posmod(Fort.AHEAD.find(out) + _turned, 4)
		elif World.shape_of[g.world.block(hit.cell)] in Fort.JOINED: # from on top: carry on at the same level
			c = hit.cell + Fort.AHEAD[_face]
	var key := [c, tool, _face, g.world.version]
	if key != _plan_key:
		_plan_key = key
		_planned = Fort.plan(g.world, c, tool - BUILD, _face)
		_planned.at = c
		_planned.bill = Builds.bill(_planned.blocks)
		_planned.stands = true
		if _planned.why == "":
			var extra := {}
			for k in _planned.cells.size():
				extra[_planned.cells[k]] = _planned.blocks[k]
			for f: Dictionary in Stress.solve(g.world, extra.keys(), extra).falls:
				for i: int in f.cells:
					_planned.stands = _planned.stands and not extra.has(i)
				_planned.stands = _planned.stands and f.lean == Vector3.ZERO
	_plan = _planned
	why = _plan.why
	if why == "" and not _plan.stands:
		why = "Too much weight for that: add a pillar or weld it"
	g.fort.preview(_plan, _face, 0 if _plan.why != "" or not g.affordable(_plan.bill) else (2 if _plan.stands else 1))


func _place(g: Game, from: Vector3, dir: Vector3) -> void:
	_cooldown = .17
	_survey(g)
	var info: Dictionary = Builds.LIST[tool - BUILD]
	var fresh := _clicked
	_clicked = false
	if info.tool == "weld":
		if aimed >= 0 and not g.world.welds.has(aimed):
			_cooldown = .35
			_kick = .4
			g.req_weld.rpc_id(1, aimed)
		return
	var e := g.enemy_on_ray(from, dir, 2.6)
	if e: # it is a large piece of steel, after all
		_hammer(g, e.chest())
		g.req_hit.rpc_id(1, e.id, 14, dir * 4, 8, 0, 0)
		return
	if aimed >= 0 and (g.fort.sites.has(aimed) or g.fort.wear.has(aimed)):
		_hammer(g, Vector3(World.cell_of(aimed)) + Vector3.ONE * .5)
		g.req_work.rpc_id(1, aimed)
		return
	if info.block == World.FILL:
		var hit := g.world.raycast(from, dir, 6.0, true)
		if hit and g.affordable(info.cost):
			_kick = .6
			g.req_fill.rpc_id(1, from + dir * hit.dist + hit.normal * .2)
		elif hit:
			_refuse(g, "Need " + Items.cost_text(info.cost))
		return
	if not fresh or _plan.is_empty(): # holding the button hammers, but never marks out another piece
		return
	if _plan.why != "":
		_refuse(g, _plan.why)
	elif not g.affordable(_plan.bill):
		_refuse(g, "Need " + Items.cost_text(_plan.bill))
	else:
		_kick = .5
		_cooldown = .25
		_marked = _plan.cells
		g.req_place.rpc_id(1, World.idx(_plan.at.x, _plan.at.y, _plan.at.z), tool - BUILD, _face)


func _hammer(g: Game, at: Vector3) -> void:
	_kick = 1.0
	_cooldown = .32 / (1.0 + stat("rate") / 100.0)
	Sfx.ui("clack", randf_range(.55, .75))
	g.burst(at, Color("ffd9a0"), 4, 3.0)


func _refuse(g: Game, text: String) -> void:
	_cooldown = .3
	Sfx.ui("deny")
	g.toast(text)


func _take_apart(g: Game) -> void:
	_cooldown = .4
	_survey(g)
	if aimed >= 0 and g.world.vox[aimed] > World.TRUNK:
		_kick = .7
		Sfx.ui("clack", .4)
		g.req_unbuild.rpc_id(1, aimed)


# --- Gadgets -----------------------------------------------------------------

func use_gadget(g: Game) -> void:
	if gear.gadget < 0:
		g.toast("No gadget yet")
		return
	if gadget_t > 0:
		Sfx.ui("deny")
		return
	var info: Dictionary = Items.GEAR[gear.gadget]
	var from := cam.global_position
	var dir := -cam.global_basis.z
	gadget_t = info.cool
	Sfx.ui("done", 1.3)
	match info.act:
		"phone", "boombox", "pizza": g.req_gadget.rpc_id(1, info.act, position)
		"charge":
			var hit := g.world.raycast(from, dir, 12)
			g.req_gadget.rpc_id(1, "charge", from + dir * (hit.dist if hit else 6.0))
		"plunger":
			var hit := g.world.raycast(from, dir, 32)
			if hit:
				_pull = from + dir * maxf(0, hit.dist - .6)
				_pull_t = 1.6
				g.tracer.rpc(from + dir * .5, _pull)
			else:
				gadget_t = .3
		"rewind":
			if not _past.is_empty():
				position = _past[0][0]
				hp = maxf(hp, _past[0][1])
				vel = Vector3.ZERO
		"skate":
			vel = Vector3(dir.x, 0, dir.z).normalized() * 22.0 + Vector3.UP * 3
			_slide = .9
		"dragon":
			for i in 7:
				g.req_gadget.rpc_id(1, "flame", position + Vector3(dir.x, 0, dir.z).normalized() * (3.0 + i * 2.5))
