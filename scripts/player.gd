class_name Player
extends Node3D
## Local player: input, movement, loadout, weapons, building. Remote players: a model that follows the network.

const HW := .3
const H := 1.75
const EYE := 1.6
const RALLY := {speed = 30.0, melee = 50.0, armor = 50.0}
const BUILD := 100 # tools from here up are build items

var peer := 1
var local := false
var alive := true
var hp := 100.0
var shield := 0.0
var ammo := 60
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
var _held: MeshInstance3D
var _head: Node3D
var _torch: SpotLight3D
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


# --- Loadout -----------------------------------------------------------------

func stat(key: String) -> float:
	return _stats.get(key, 0.0) + (RALLY.get(key, 0.0) if rally > 0 else 0.0)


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
			ammo += 15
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


func damage(n: float) -> void:
	_hurt_t = 5.0
	var a := stat("armor")
	n *= 1.0 - a / (a + 100.0)
	var soaked := minf(shield, n)
	shield -= soaked
	hp -= n - soaked


func building() -> bool:
	return tool >= BUILD


func set_tool(t: int) -> void:
	if local and t < BUILD and not t in bag:
		return
	tool = t
	_last[1 if building() else 0] = t
	_held.mesh = Models.tool(t)
	_held.scale = Vector3.ONE * .55
	if t >= BUILD and _held.mesh: # big machines are held as small models
		var big := _held.mesh.get_aabb().get_longest_axis_size()
		_held.scale = Vector3.ONE * (.55 if big < 1.1 else .28 / big)


func _slots() -> Array:
	return Game.inst.known.map(func(i: int) -> int: return BUILD + i) if building() else bag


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
	elif e is InputEventKey and e.pressed and not e.echo:
		_count_key(e.physical_keycode)
		var n: int = e.physical_keycode - KEY_1
		var s := _slots()
		if n >= 0 and n < mini(9, s.size()):
			set_tool(s[n])
		elif e.physical_keycode == KEY_Q:
			set_tool(_last[0] if building() else _last[1])
		elif e.physical_keycode == KEY_S:
			_down_t = .55
		elif e.physical_keycode == KEY_X:
			Game.inst.hud.card.leave()
		elif e.physical_keycode == KEY_F and alive:
			use_gadget(Game.inst)
		elif e.physical_keycode == KEY_SPACE and alive:
			_jump()
		elif e.physical_keycode == KEY_CTRL and alive and not _on_floor and _dodge <= 0:
			_air_dodge()


## Mashing one key does not count. Variety is the skill.
func _count_key(k: int) -> void:
	var now := Time.get_ticks_msec()
	if _keys.is_empty() or _keys[-1][1] != k:
		_keys.append([now, k])
	while not _keys.is_empty() and now - _keys[0][0] > 2500:
		_keys.pop_front()


func _jump() -> void:
	if _coyote > 0:
		_jumps = 1
	elif _jumps < 2 + int(stat("jumps")):
		_jumps = maxi(_jumps, 1) + 1
	else:
		return
	_coyote = 0
	_slide = 0
	vel.y = 8.6 * sqrt(1.0 + stat("jump") / 100.0)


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
	if not building() and Items.WEAPONS[tool].kind == "melee": # a full swing
		_held.rotation = Vector3(-_kick * 1.2, _kick * 2.2 * (1 if _combo % 2 == 0 else -1), 0)
	else:
		_held.rotation = Vector3(_kick * (-.9 if tool == Items.PICKAXE or building() else .3), 0, 0)
	_torch.visible = Game.inst.night > .5 or position.y < 6.5 # deep holes are dark
	if not local:
		var f := 1.0 - exp(-16.0 * dt)
		position = position.lerp(_target, f)
		rotation.y = lerp_angle(rotation.y, _yaw, f)
		return
	var g := Game.inst
	if not frozen:
		_move(minf(dt, .05), g)
		_upkeep(dt, g)
		if alive and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not g.over:
			if _cooldown <= 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				use_tool(g)
			var e := Input.is_physical_key_pressed(KEY_E)
			if e and (_use_t <= 0 or not _e_held):
				_use_t = .25
				g.interact(self, not _e_held)
			_e_held = e
	_send -= dt
	if _send <= 0:
		_send = .05
		g.player_state.rpc(position, rotation.y, pitch, tool, alive)


func _upkeep(dt: float, g: Game) -> void:
	_cooldown -= dt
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
	_spot.visible = weak != Vector3.INF and tool == Items.PICKAXE and weak.distance_to(position) < 6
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
	var speed := (9.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 6.0) * (1.0 + stat("speed") / 100.0)
	var wish := _wish() * speed
	var grip := 26.0
	if _dodge > 0:
		grip = 0.0
	elif _slide > 0:
		grip = 14.0
	elif _on_floor:
		grip = 70.0
	var flat := Vector3(vel.x, 0, vel.z).move_toward(wish, grip * dt)
	vel = Vector3(flat.x, vel.y - 24.0 * g.gravity * dt, flat.z)
	if _pull_t > 0:
		var to := _pull - position
		vel = to.normalized() * 20.0
		if to.length() < 1.5:
			_pull_t = 0
			vel = vel.normalized() * 6 + Vector3.UP * 6
	var feet := Vector3i((position + Vector3.UP * .3).floor())
	if w.block(feet) == World.LADDER and wish != Vector3.ZERO:
		vel.y = 4.6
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
			vel.y = 17
			_on_floor = false
			Sfx.ui("dash")
		elif w.block(feet) == World.BANANA and wish != Vector3.ZERO:
			_slide = .4
		if falling < -19 and on != World.PAD:
			g.hurt(int((-falling - 17) * 5))
	_coyote = .1 if _on_floor else _coyote - dt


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
	if ammo < w.ammo:
		_cooldown = .4
		Sfx.ui("deny")
		g.toast("Out of ammo", "ammo")
		return
	_shots += 1
	if _shots % int(w.ammo_every) == 0 and randf() * 100 >= stat("thrift"):
		ammo -= w.ammo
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
		"shot":
			for i: int in w.hits:
				var booming: bool = w.every_boom > 0 and i == 0 and _shots % int(w.every_boom) == 0
				g.throw_shot.rpc(tool, from + dir * .5, _scatter(dir, w.spread) * w.speed, booming)
			g.shot_fx.rpc(w.sound, position)
		"cone": _cone(g, from, dir, w)
		"apm": _click(g, from, dir, w)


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
	Sfx.ui("dig")
	if bonus > 1:
		g.burst(at, Color("ffef9a"), 8, 5.0)
	if hit.ground:
		g.req_carve.rpc_id(1, at - hit.normal * .25, bonus)
	else:
		var c: Vector3i = hit.cell
		g.burst(at, Looks.dust(g.world.block(c)), 5, 3.0)
		g.req_dig.rpc_id(1, World.idx(c.x, c.y, c.z), bonus)
	var side: Vector3 = hit.normal.cross(Vector3.UP if absf(hit.normal.y) < .9 else Vector3.RIGHT).normalized()
	weak = at + (side * randf_range(-.6, .6) + side.cross(hit.normal) * randf_range(-.6, .6)) + hit.normal * .08


## Sweeping melee, with a trick for each weapon that has one.
func _swing(g: Game, dir: Vector3, w: Dictionary) -> void:
	_combo = _combo + 1 if _combo_t > 0 else 1
	_combo_t = .9
	var smash: bool = w.smash and _combo % 3 == 0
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


func _cone(g: Game, from: Vector3, dir: Vector3, w: Dictionary) -> void:
	g.shot_fx.rpc(w.sound, position)
	g.tracer.rpc(_held.global_position + dir * .4, from + _scatter(dir, .12) * w.reach * .8)
	var mult := 1.0
	if w.beat and absf(fposmod(Time.get_ticks_msec() / 1000.0 + .25, .5) - .25) < .09:
		mult = 3.0
		Sfx.ui("take", 1.4)
	for e: Enemy in g.enemies.values():
		var to := e.chest() - from
		if to.length() < w.reach + e.girth() and not e.hidden() and to.normalized().dot(dir) > w.arc and g.world.raycast(from, to.normalized(), to.length() - .6).is_empty():
			land_hit(g, e, w, dir, mult)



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


func _place(g: Game, from: Vector3, dir: Vector3) -> void:
	_cooldown = .17
	var hit := g.world.raycast(from, dir, 6.0, true)
	if not hit:
		return
	var item: Dictionary = Builds.LIST[tool - BUILD]
	if not g.affordable(item.cost):
		_cooldown = .4
		Sfx.ui("deny")
		g.toast("Need " + Items.cost_text(item.cost))
		return
	_kick = .6
	if item.block == World.FILL:
		g.req_fill.rpc_id(1, from + dir * hit.dist + hit.normal * .2)
		return
	var c: Vector3i = hit.prev
	if World.inside(c):
		g.req_place.rpc_id(1, World.idx(c.x, c.y, c.z), tool - BUILD)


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
