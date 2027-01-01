class_name Power
extends Node3D
## Machines link to each other automatically within LINK metres. The host runs the numbers;
## everyone draws the cables, lights and sentries.

const LINK := 9.0
const GEN_OUTPUT := 20.0
const TANK := 100.0 # generator fuel units; one stash fuel is 5
const BURN := .8 # units a second
const BATTERY_CAP := 300.0
const PEDAL := 12.0
const REACTOR_OUTPUT := 90.0
const SOLAR_OUTPUT := 7.0

## cell index -> {kind, info, node, on, want, fill, head, lamp, cool}. Includes traps and ladders.
var machines := {}
var supply := 0.0
var demand := 0.0
var stored := 0.0
var running := 0 # generators making noise

var _groups: Array = []
var _stale := false
var _cables: MeshInstance3D
var _tick := 0.0
var _chug := 0.0


func centre(i: int) -> Vector3:
	return Vector3(World.cell_of(i)) + Vector3(.5, .5, .5)


func add(i: int, kind: int) -> void:
	var info := Builds.of(kind)
	var node := MeshInstance3D.new()
	node.mesh = Models.machine(kind)
	node.position = Vector3(World.cell_of(i)) + Vector3(.5, 0, .5)
	var below := i - World.LAYER
	var g := Game.inst
	if below >= 0 and g.world.vox[below] <= World.BEDROCK: # settle onto sloped ground
		var spot := node.position
		node.position.y = clampf(g.world.ground(spot.x, spot.z), spot.y - .5, spot.y + .4)
	if kind == World.LADDER or kind == World.GATE:
		node.rotation.y = _face_wall(i, kind)
	add_child(node)
	node.scale = Vector3.ONE * .3
	node.create_tween().tween_property(node, "scale", Vector3.ONE, .28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var m := {kind = kind, info = info, node = node, on = info.use == 0 and kind != World.GEN, want = kind == World.REACTOR, fill = 0.0, head = null, lamp = null, cool = 0.0, home = node.position.y}
	if kind == World.SENTRY:
		var head := MeshInstance3D.new()
		head.mesh = Models.sentry_head()
		head.position.y = .85
		node.add_child(head)
		m.head = head
	if kind == World.LIGHT or info.glow != null:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffd89a") if kind == World.LIGHT else info.glow
		lamp.light_energy = 3.0 if kind == World.LIGHT else 1.2
		lamp.omni_range = 15 if kind == World.LIGHT else 6
		lamp.position.y = 1.5 if kind == World.LIGHT else .9
		lamp.visible = false
		node.add_child(lamp)
		m.lamp = lamp
	if kind == World.BOMB:
		m.cool = 3.0
	machines[i] = m
	_stale = true


## Ladders and gates turn to match the wall they are part of.
func _face_wall(i: int, kind: int) -> float:
	var c := World.cell_of(i)
	var w := Game.inst.world
	for side: Array in [[Vector3i(0, 0, -1), 0.0], [Vector3i(0, 0, 1), PI], [Vector3i(1, 0, 0), -PI / 2], [Vector3i(-1, 0, 0), PI / 2]]:
		var b := w.block(c + side[0])
		if b > World.TRUNK and b <= World.RUIN or (b != World.AIR and b <= World.BEDROCK and kind == World.LADDER):
			return side[1] + (PI / 2 if kind == World.GATE else 0.0)
	return 0.0


## A little squash, so machines feel pressed.
func nudge(i: int) -> void:
	if machines.has(i):
		var n: Node3D = machines[i].node
		n.scale = Vector3(1.12, .85, 1.12)
		n.create_tween().tween_property(n, "scale", Vector3.ONE, .3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func remove(i: int) -> void:
	if machines.has(i):
		machines[i].node.queue_free()
		machines.erase(i)
		_stale = true


func active(kind: int) -> Array:
	return machines.keys().filter(func(i: int) -> bool: return machines[i].kind == kind and machines[i].on)


## Host: how much running machines add to Signal.
func loudness() -> float:
	var n := 0.0
	for m: Dictionary in machines.values():
		if m.on:
			n += m.info.loud
			if m.kind == World.JAMMER:
				n -= 22
	return n


func near(kind: int, pos: Vector3, reach: float) -> bool:
	for i: int in machines:
		if machines[i].kind == kind and machines[i].on and centre(i).distance_to(pos) < reach:
			return true
	return false


## Host: E on a generator. Returns how much stash fuel was used.
func use(i: int, fuel: int) -> int:
	if not machines.has(i):
		return 0
	var m: Dictionary = machines[i]
	if m.kind == World.BIKE:
		m.cool = .6
		return 0
	if m.kind == World.REACTOR:
		m.want = not m.want
		return 0
	if m.kind == World.HORN and Game.inst.horn_t <= 0:
		Game.inst.rally.rpc(centre(i))
		return 0
	if m.kind != World.GEN:
		return 0
	if m.on and m.fill > TANK * .2: # running fine: E means "go quiet"
		m.want = false
		return 0
	m.want = true
	if m.fill <= TANK * .5 and fuel > 0:
		var n := mini(fuel, 10)
		m.fill = minf(TANK, m.fill + n * 5.0)
		return n
	return 0


func pack() -> Dictionary:
	var d := {}
	for i: int in machines:
		if machines[i].info.use > 0 or machines[i].kind >= World.GEN: # traps have no state worth sending
			d[i] = [machines[i].on, roundi(machines[i].fill)]
	return d


func unpack(d: Dictionary) -> void:
	for i: int in d:
		if machines.has(i):
			machines[i].on = d[i][0]
			machines[i].fill = d[i][1]


func _process(dt: float) -> void:
	if _stale:
		_stale = false
		_link()
	_chug -= dt
	var beat := _chug <= 0
	if beat:
		_chug = .22
	for i: int in machines:
		var m: Dictionary = machines[i]
		if m.lamp:
			m.lamp.visible = m.on
		if m.kind == World.GEN and m.on:
			m.node.position.y = m.home + randf() * .025
			if beat:
				Sfx.at("chug", centre(i))


## Groups connected machines and draws a sagging cable along each link.
func _link() -> void:
	_groups.clear()
	var lines := PackedVector3Array()
	var left := machines.keys().filter(func(i: int) -> bool:
		return machines[i].kind >= World.GEN and machines[i].kind != World.DECOY or machines[i].info.use > 0)
	while not left.is_empty():
		var group: Array = [left.pop_back()]
		var k := 0
		while k < group.size():
			var a := centre(group[k])
			for j in range(left.size() - 1, -1, -1):
				var b := centre(left[j])
				if a.distance_to(b) <= LINK:
					group.append(left[j])
					left.remove_at(j)
					for s in 8:
						for t: float in [s / 8.0, (s + 1) / 8.0]:
							lines.append(a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * a.distance_to(b) * .08)
			k += 1
		_groups.append(group)
	if _cables == null:
		_cables = MeshInstance3D.new()
		add_child(_cables)
	var mesh := ArrayMesh.new()
	if not lines.is_empty():
		mesh = Models.cables(lines)
	_cables.mesh = mesh


## Host only.
func simulate(dt: float, g: Game) -> void:
	_tick += dt
	if _tick >= .25:
		_balance(_tick, g)
		_tick = 0.0
	var boost := 1.5 if not active(World.GPU).is_empty() else 1.0
	for i: int in machines.keys():
		if not machines.has(i): # something we just did destroyed it
			continue
		var m: Dictionary = machines[i]
		if m.kind < World.GEN and m.kind != World.BOMB and m.cool <= 0:
			continue
		m.cool -= dt
		if m.cool > 0 or not m.on:
			continue
		_act(i, m, g, boost)


func _nearest(g: Game, from: Vector3, reach: float, sight: bool, least := 0.0) -> Enemy:
	var best: Enemy = null
	for e: Enemy in g.enemies.values():
		var d := from.distance_to(e.position)
		if d >= reach or d < least or e.hidden() or e.hp <= 0:
			continue
		var aim := e.chest()
		var dir := (aim - from).normalized()
		# Start past our own cell so the turret does not block itself.
		if not sight or g.world.raycast(from + dir * .9, dir, from.distance_to(aim) - 1.2).is_empty():
			reach = d
			best = e
	return best


func _around(g: Game, from: Vector3, reach: float) -> Array:
	return g.enemies.values().filter(func(e: Enemy) -> bool: return e.hp > 0 and not e.hidden() and e.position.distance_to(from) < reach)


func _act(i: int, m: Dictionary, g: Game, boost: float) -> void:
	var from := centre(i) + Vector3.UP * .45
	match m.kind:
		World.SENTRY:
			m.cool = .3
			var e := _nearest(g, from, 20, true)
			if e:
				g.machine_fx.rpc(i, e.chest(), 0)
				e.blame(i)
				g.hurt_enemy(e, int(15 * boost))
		World.TENNIS:
			m.cool = .8
			var e := _nearest(g, from, 18, true)
			if e:
				g.machine_fx.rpc(i, e.chest(), 1)
				e.blame(i)
				e.add_pct(8)
				e.knock((e.position - from).normalized() * 9 + Vector3.UP * 4)
				g.hurt_enemy(e, int(6 * boost))
		World.GLOBE:
			m.cool = 1.0
			var e := _nearest(g, from, 11, true)
			if e:
				g.zap(from, e, 5, int(17 * boost))
		World.CRT:
			m.cool = 4.0
			var e := _nearest(g, from, 32, false, 5)
			if e:
				g.machine_fx.rpc(i, e.chest(), 2)
				g.blast(e.position + Vector3.UP * .3, 3.6, int(75 * boost))
		World.FLAMER:
			m.cool = .25
			var e := _nearest(g, from, 6.5, true)
			if e and g.stash.fuel > 0:
				m.fill -= 1
				if m.fill <= 0:
					m.fill = 14
					g.stash.fuel -= 1
				g.machine_fx.rpc(i, e.chest(), 3)
				for o: Enemy in _around(g, e.position, 2.2):
					o.burn = 3.0
					g.hurt_enemy(o, int(4 * boost))
		World.SPRINKLER:
			m.cool = .8
			for e: Enemy in _around(g, from, 7):
				e.slow = 1.2
		World.LASER:
			m.cool = 2.4
			var best: Enemy = null
			for e: Enemy in _around(g, from, 45): # biggest target first
				if (best == null or e.hp > best.hp) and _nearest(g, from, 45, true):
					best = e
			if best:
				g.machine_fx.rpc(i, best.chest(), 4)
				best.blame(i)
				g.hurt_enemy(best, int(85 * boost))
		World.MICROWAVE:
			m.cool = .5
			for e: Enemy in _around(g, from, 5):
				g.hurt_enemy(e, int(6 * boost))
		World.DISCO:
			m.cool = 3.0
			var crowd := _around(g, from, 8)
			for e: Enemy in crowd:
				e.stun = 1.1
			if not crowd.is_empty():
				g.machine_fx.rpc(i, from + Vector3.UP, 5)
		World.LOBBER: # siege works first, then the farthest crowd
			m.cool = 1.0
			if g.stash.stone < 1:
				return
			var best: Enemy = null
			var score := 0.0
			for e: Enemy in _around(g, from, 48):
				var d := e.position.distance_to(from)
				var s := d + (100.0 if e.foe.siege else 0.0)
				if d > 10 and s > score and (e.foe.siege or e.foe.mass > 1 or d < 34):
					score = s
					best = e
			if best:
				m.cool = 5.0
				g.stash.stone -= 1
				g.machine_fx.rpc(i, best.chest(), 6)
				g.lob_at(from + Vector3.UP, best.position + Vector3.UP * .5, int(130 * boost), true)
		World.VENDING:
			m.cool = 1.0
			for p: Player in g.players.values():
				if p.position.distance_to(from) < 3.5:
					g.heal.rpc_id(p.peer, 5)
		World.PRESS:
			m.cool = 14.0
			if g.stash.scrap >= 2 and g.props.values().filter(func(p: Dictionary) -> bool: return p.kind == Items.AMMO and p.node.position.distance_to(from) < 3).size() < 3:
				g.stash.scrap -= 2
				var at := from + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.4, 1.4))
				at.y = maxf(g.world.top_y(int(at.x), int(at.z)), 1)
				g._add_prop(Items.AMMO, at)
		World.BOMB:
			g.put_block.rpc(i, World.AIR)
			g.carve_fx.rpc(from - Vector3.UP * .6, 3.6, 400)
			g.explode(from, 3.4, 300)


## Host: slop stepped in a floor trap.
func trap(i: int, e: Enemy, g: Game) -> void:
	if not machines.has(i):
		return
	var m: Dictionary = machines[i]
	match m.kind:
		World.GLUE: e.slow = maxf(e.slow, .5)
		World.MINE:
			g.put_block.rpc(i, World.AIR)
			g.blast(centre(i), 3.6, 90)
		World.BANANA:
			e.stun = 1.5
			e.knock(e.vel.normalized() * 6 + Vector3.UP * 4)
			if randf() < .25:
				g.put_block.rpc(i, World.AIR)
		_:
			if m.cool > 0:
				return
			match m.kind:
				World.SPIKES:
					m.cool = .3
					e.slow = maxf(e.slow, .3)
					g.hurt_enemy(e, 7)
				World.LAVA:
					m.cool = .12
					e.burn = 3.0
					g.hurt_enemy(e, 9)
				World.SHOCK:
					if m.on:
						m.cool = .5
						e.stun = maxf(e.stun, .3)
						g.hurt_enemy(e, 16)


func _balance(dt: float, g: Game) -> void:
	supply = 0
	demand = 0
	stored = 0
	running = 0
	for group: Array in _groups:
		var made := 0.0
		var need := 0.0
		var cells: Array = []
		var charge := 0.0
		for i: int in group:
			if not machines.has(i):
				continue
			var m: Dictionary = machines[i]
			match m.kind:
				World.GEN:
					m.on = m.want and m.fill > 0
					if m.on:
						m.fill = maxf(0, m.fill - BURN * dt)
						made += GEN_OUTPUT
						running += 1
				World.BATTERY:
					cells.append(m)
					charge += m.fill
				World.SOLAR:
					m.on = g.night < .5
					made += SOLAR_OUTPUT * (2.0 if g.mod == Foes.M_FUEL else 1.0) if m.on else 0.0
				World.BIKE:
					m.on = m.cool > 0
					made += PEDAL if m.on else 0.0
				World.REACTOR:
					m.on = m.want
					made += REACTOR_OUTPUT if m.on else 0.0
				_: need += m.info.use
		var gap := (made - need) * dt
		var ok := gap >= 0 or charge + gap >= 0
		for m: Dictionary in cells:
			m.on = m.fill > 0
			if ok:
				m.fill = clampf(m.fill + gap / cells.size(), 0, BATTERY_CAP)
			stored += m.fill
		for i: int in group:
			if machines.has(i) and machines[i].info.use > 0:
				machines[i].on = ok and need > 0
		supply += made
		demand += need
