class_name Power
extends Node3D
## Machines link to each other automatically within LINK metres, and farther over power poles. The host runs the numbers;
## everyone draws the cables, lights and sentries.

const LINK := 9.0
const SPAN := 24.0 # from pole to pole
const DROP := 11.0 # from a pole to a machine
const FEED := 12.0 # how far an ammo pile reaches
const PILE := 400.0 # ammo in a full one
## F with the wrench: every mark adds 40% damage, a fifth more speed and some range, or 40% more output. It also draws 60% more power.
const MARKS: Array[Dictionary] = [
	{cost = {scrap = 12}, need = {ram = 1}},
	{cost = {scrap = 20, stone = 10}, need = {ram = 3, tube = 2}},
	{cost = {scrap = 35, stone = 15}, need = {gpu = 2, expert = 1}},
]
const HOME := -1 # the book tower, which is wired in like a machine but is not one
const TANK := 100.0 # generator fuel units; one stash fuel is 5
const BURN := .8 # units a second
const BATTERY_CAP := 300.0
const PEDAL := 12.0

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
var _weak := -1
var _weak_t := 0


func centre(i: int) -> Vector3:
	if i == HOME:
		return Game.inst.box_pos + Vector3(1.27, .9, 0)
	return Vector3(World.cell_of(i)) + Vector3(.5, .5, .5)


func add(i: int, kind: int) -> void:
	var info := Builds.of(kind)
	var node := MeshInstance3D.new()
	node.mesh = Models.machine(kind)
	node.position = Vector3(World.cell_of(i)) + Vector3(.5, 0, .5)
	var below := i - World.LAYER
	var g := Game.inst
	node.rotation.y = -g.world.face.get(i, 0) * PI / 2
	if below >= 0 and g.world.vox[below] <= World.BEDROCK: # settle onto sloped ground
		var spot := node.position
		node.position.y = clampf(g.world.ground(spot.x, spot.z), spot.y - .5, spot.y + .4)
	if kind in [World.LADDER, World.GATE, World.DOOR]:
		var wall := _face_wall(i, kind)
		if wall != INF:
			node.rotation.y = wall
			if kind == World.LADDER: # lean it on the wall, which is thinner than its cell
				node.position += Vector3.FORWARD.rotated(Vector3.UP, wall) * .68
	add_child(node)
	node.scale = Vector3.ONE * .3
	node.create_tween().tween_property(node, "scale", Vector3.ONE, .28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var m := {kind = kind, info = info, node = node, on = info.use == 0 and kind not in [World.GEN, World.STEAM], want = kind in [World.REACTOR, World.STEAM], fill = info.mag * .4, head = null, lamp = null, cool = 0.0, home = node.position.y,
		mark = 0, tag = null, down = 0.0, yaw = node.rotation.y, prey = null, look = 0.0}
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
		if b == World.RUIN or World.shape_of[b] in [Fort.WALL, Fort.PORT, Fort.HALF, Fort.PILLAR, Fort.DECK] or (b != World.AIR and b <= World.BEDROCK and kind == World.LADDER):
			return side[1] + (PI / 2 if kind in [World.GATE, World.DOOR] else 0.0)
	return INF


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
	return n + (Game.inst.stacks.loudness() if Game.inst.stacks else 0.0)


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
	if m.down > 0: # turn it off and on again
		Game.inst.hacked.rpc(i, 0)
		return 0
	if m.kind == World.BIKE:
		m.cool = .6
		return 0
	if m.kind in [World.REACTOR, World.STEAM]:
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
			d[i] = [machines[i].on, roundi(machines[i].fill), machines[i].mark]
	return d


func unpack(d: Dictionary) -> void:
	for i: int in d:
		if machines.has(i):
			machines[i].on = d[i][0]
			machines[i].fill = d[i][1]
			if machines[i].mark != d[i][2]:
				set_mark(i, d[i][2])


# --- Marks and ammo -------------------------------------------------------------

func set_mark(i: int, n: int) -> void:
	var m: Dictionary = machines[i]
	m.mark = n
	if m.tag == null:
		m.tag = Label3D.new()
		m.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		m.tag.font_size = 40
		m.tag.outline_size = 12
		m.tag.pixel_size = .005
		m.tag.visibility_range_end = 22
		m.node.add_child(m.tag)
		m.tag.position.y = m.node.mesh.get_aabb().end.y + .3
	m.tag.text = "MK " + "I".repeat(n + 1)
	m.tag.modulate = Items.RARITY_COLOR[n]


static func grows(info: Dictionary) -> bool:
	return info.turret or info.makes > 0


## What it draws, with its marks.
func draw(m: Dictionary) -> float:
	return m.info.use * (1.0 + .6 * m.mark) + (2.0 * m.mark if m.info.mag > 0 else 0.0)


func output(i: int, m: Dictionary) -> float:
	return m.info.makes * (1.0 + .4 * m.mark) * (1.0 + clampf((World.cell_of(i).y - 18) / 18.0, 0, 1) if m.kind == World.WINDMILL else 1.0)


## Host: a player tops this up from their own ammo. Returns how much it took.
func feed(i: int, have: int, g: Game) -> int:
	if not machines.has(i) or have <= 0:
		return 0
	var m: Dictionary = machines[i]
	if m.kind == World.CACHE:
		if g.stash.scrap < 2 or m.fill > PILE - 25:
			return 0
		var n := mini(have, 20)
		g.stash.scrap -= 2
		m.fill = minf(PILE, m.fill + n * 2.5)
		return n
	if m.info.mag <= 0:
		return 0
	var n := clampi(ceili((m.info.mag - m.fill) / m.info.per), 0, mini(have, 30))
	m.fill = minf(m.info.mag, m.fill + n * m.info.per)
	return n


## The best thing to pull out if you want the guns to stop: a pole everything hangs on, a generator, or else a gun.
func weakest(from: Vector3) -> int:
	if _weak_t > Time.get_ticks_msec() and (_weak < 0 or machines.has(_weak)):
		return _weak
	_weak_t = Time.get_ticks_msec() + 2500
	_weak = -1
	var most := 0
	for i: int in machines:
		if machines[i].kind != World.POLE or machines[i].down > 0:
			continue
		var cut := 0
		for group: Array in _groups:
			if not i in group:
				continue
			for part: Array in _bunch(group.filter(func(j: int) -> bool: return j != i), PackedVector3Array()):
				if not part.any(func(j: int) -> bool: return j == HOME or machines[j].info.makes > 0 or machines[j].kind == World.BATTERY):
					cut += part.filter(func(j: int) -> bool: return machines[j].info.turret and machines[j].info.use > 0).size()
		if cut > most:
			most = cut
			_weak = i
	if _weak < 0:
		var near := INF
		for i: int in machines:
			var m: Dictionary = machines[i]
			if m.on and m.down <= 0 and (m.info.makes > 0 or m.info.turret):
				var d := centre(i).distance_to(from) + (0.0 if m.info.makes > 0 else 12.0)
				if d < near:
					near = d
					_weak = i
	return _weak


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
		if m.down > 0:
			m.down -= dt
			if beat and randf() < .3:
				Game.inst.burst(centre(i), Color("3aff8a"), 2, 2.0)
			if m.down <= 0:
				_stale = true
		if m.kind == World.WINDMILL:
			m.node.rotation.y = sin(Time.get_ticks_msec() * .0002 + i) * .6
		if m.lamp:
			m.lamp.visible = m.on
		if m.kind == World.GEN and m.on:
			m.node.position.y = m.home + randf() * .025
			if beat:
				Sfx.at("chug", centre(i))


## Groups connected machines and draws a sagging cable along each link.
func _link() -> void:
	var lines := PackedVector3Array()
	var left := machines.keys().filter(func(i: int) -> bool:
		return (machines[i].kind >= World.GEN and machines[i].kind not in [World.DECOY, World.CACHE] or machines[i].info.use > 0) and not (machines[i].kind == World.POLE and machines[i].down > 0))
	if Game.inst.stacks:
		left.append(HOME)
	_groups = _bunch(left, lines)
	_weak_t = 0
	if _cables == null:
		_cables = MeshInstance3D.new()
		add_child(_cables)
	var mesh := ArrayMesh.new()
	if not lines.is_empty():
		mesh = Models.cables(lines)
	_cables.mesh = mesh


## How long a cable between these two can be.
func _span(a: int, b: int) -> float:
	var poles := int(a != HOME and machines[a].kind == World.POLE) + int(b != HOME and machines[b].kind == World.POLE)
	if a == HOME or b == HOME:
		return maxf(Game.inst.stacks.reach(), 14.0 * poles)
	return [LINK, DROP, SPAN][poles]


## Where a cable is tied on.
func _knot(i: int) -> Vector3:
	return centre(i) + (Vector3.UP * 2.85 if i != HOME and machines[i].kind == World.POLE else Vector3.ZERO)


func _bunch(left: Array, lines: PackedVector3Array) -> Array:
	var out := []
	left = left.duplicate()
	while not left.is_empty():
		var group: Array = [left.pop_back()]
		var k := 0
		while k < group.size():
			for j in range(left.size() - 1, -1, -1):
				if centre(group[k]).distance_to(centre(left[j])) <= _span(group[k], left[j]):
					var a := _knot(group[k])
					var b := _knot(left[j])
					group.append(left[j])
					left.remove_at(j)
					for s in 8:
						for t: float in [s / 8.0, (s + 1) / 8.0]:
							lines.append(a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * a.distance_to(b) * .06)
			k += 1
		out.append(group)
	return out


## Host only.
func simulate(dt: float, g: Game) -> void:
	_tick += dt
	if _tick >= .25:
		_balance(_tick, g)
		_tick = 0.0
	var boost := 1.0 + (.5 if not active(World.GPU).is_empty() else 0.0) + (.5 if g.home(Stacks.AIM) else 0.0)
	var quick := 1.3 if g.home(Stacks.OVERCLOCK) else 1.0
	for i: int in machines.keys():
		if not machines.has(i): # something we just did destroyed it
			continue
		var m: Dictionary = machines[i]
		if m.kind < World.GEN and m.kind != World.BOMB and m.cool <= 0:
			continue
		m.cool -= dt * (quick * (1.0 + .2 * m.mark) if m.info.turret else 1.0)
		if m.cool > 0 or not m.on or m.down > 0:
			continue
		_act(i, m, g, boost * (1.0 + .4 * m.mark), dt)


func _nearest(g: Game, from: Vector3, reach: float, sight: bool, least := 0.0) -> Enemy:
	var best: Enemy = null
	for e: Enemy in g.enemies.values():
		var d := from.distance_to(e.position)
		if d >= reach or d < least or e.hidden() or e.cloaked or e.hp <= 0:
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


## Turns toward whatever is best to shoot. Returns it once the barrel points that way.
func _track(m: Dictionary, g: Game, from: Vector3, reach: float, dt: float, big := false) -> Enemy:
	var linked := near(World.ROUTER, from, 12)
	m.look -= dt
	if m.look <= 0 or not is_instance_valid(m.prey) or m.prey.hp <= 0 or m.prey.hidden():
		m.look = .15 if linked else .3
		m.prey = _nearest(g, from, reach, true)
		if big and m.prey: # the biggest one in sight
			for e: Enemy in _around(g, from, reach):
				if e.hp > m.prey.hp and g.world.raycast(from + (e.chest() - from).normalized() * .9, (e.chest() - from).normalized(), from.distance_to(e.chest()) - 1.2).is_empty():
					m.prey = e
	if m.prey == null:
		return null
	var to: Vector3 = m.prey.position - from
	var step: float = m.info.spin * (1.0 + .5 * m.mark) * (2.0 if linked else 1.0) * dt
	var off := angle_difference(m.yaw, atan2(-to.x, -to.z))
	m.yaw += clampf(off, -step, step)
	if m.head:
		m.head.global_rotation = Vector3(0, m.yaw, 0)
	else:
		m.node.rotation.y = m.yaw
	return m.prey if absf(off) < .1 + step else null


## A gun with something in its sights: uses up the rounds, or reports that it has none.
func _rounds(m: Dictionary, g: Game, from: Vector3, n: int) -> bool:
	if m.fill < n:
		m.cool = 1.0
		g.dry.rpc(from)
		return false
	m.fill -= n
	return true


func _act(i: int, m: Dictionary, g: Game, boost: float, dt: float) -> void:
	var from := centre(i) + Vector3.UP * .45
	var far: float = 1.0 + .08 * m.mark
	var quick := 1.15 if m.info.turret and near(World.ROUTER, from, 12) else 1.0
	match m.kind:
		World.SENTRY:
			var e := _track(m, g, from, 20 * far, dt)
			if e and _rounds(m, g, from, 1):
				m.cool = .3 / quick
				g.machine_fx.rpc(i, e.chest(), 0)
				e.blame(i)
				g.hurt_enemy(e, int(15 * boost))
		World.MGUN:
			var e := _track(m, g, from, 24 * far, dt)
			if e and _rounds(m, g, from, 2):
				m.cool = .2 / quick
				g.machine_fx.rpc(i, e.chest() + Vector3(randf_range(-.3, .3), randf_range(-.3, .3), 0), 0)
				e.blame(i)
				g.hurt_enemy(e, int(18 * boost))
		World.BOLTER:
			var e := _track(m, g, from, 30 * far, dt, true)
			if e and _rounds(m, g, from, 1):
				m.cool = .8 / quick
				g.machine_fx.rpc(i, e.chest(), 7)
				e.blame(i)
				g.hurt_enemy(e, int(45 * boost))
				g.blast(e.chest(), 2.0, int(32 * boost))
		World.PLASMA:
			var e := _track(m, g, from, 26 * far, dt)
			if e:
				m.cool = .5 / quick
				g.machine_fx.rpc(i, e.chest(), 8)
				e.blame(i)
				for o: Enemy in _around(g, e.position, 2.2):
					o.burn = 2.0
					g.hurt_enemy(o, int(34 * boost))
		World.TESLA:
			m.cool = .5
			var e := _nearest(g, from + Vector3.UP, 17 * far, true)
			if e:
				m.cool = 2.0 / quick
				g.zap(from + Vector3.UP * 1.2, e, 9, int(60 * boost))
		World.CACHE: # hand out what the guns nearby are short of
			m.cool = .5
			for j: int in machines:
				var gun: Dictionary = machines[j]
				if m.fill >= 1 and gun.info.mag > 0 and gun.fill < gun.info.mag * .9 and centre(j).distance_to(from) < FEED:
					var n := minf(minf(ceilf((gun.info.mag - gun.fill) / gun.info.per), 6), m.fill)
					m.fill -= n
					gun.fill = minf(gun.info.mag, gun.fill + n * gun.info.per)
		World.ZAPPER:
			m.cool = .6
			for e: Enemy in _around(g, from, 10):
				if e.kind in [Foes.FLYER, Foes.SPAM]:
					g.bolt.rpc(from + Vector3.UP * .8, e.chest())
					g.hurt_enemy(e, int(30 * boost))
		World.WAF:
			m.cool = .5
			for e: Enemy in _around(g, from, 10):
				e.slow = maxf(e.slow, .7)
				e._seen_t = 2.0
		World.FRIDGE:
			m.cool = 40.0
			if g.props.values().filter(func(p: Dictionary) -> bool: return p.kind == Items.MEDKIT and p.node.position.distance_to(from) < 3.5).size() < 3:
				g._drop_near(Items.MEDKIT, from - Vector3.UP * .9, 0)
		World.COINS:
			m.cool = 10.0
			g.gain("scrap", 3)
			g.coin.rpc(from + Vector3.UP)
		World.COPIER:
			m.cool = 7.0
			var least := "scrap"
			for k: String in ["wood", "stone", "fuel"]:
				if g.stash[k] < g.stash[least]:
					least = k
			g.gain(least, 2)
		World.ESPRESSO:
			m.cool = 1.0
			for p: Player in g.players.values():
				if p.alive and p.position.distance_to(from) < 4:
					g.caffeinate.rpc_id(p.peer)
		World.TENNIS:
			var e := _track(m, g, from, 18 * far, dt)
			if e:
				m.cool = .8 / quick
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
			var best := _track(m, g, from, 45 * far, dt, true)
			if best:
				m.cool = 2.4 / quick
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
			if g.stash.scrap < 2:
				return
			for j: int in machines: # straight onto a pile, if there is one
				if machines[j].kind == World.CACHE and machines[j].fill < PILE - 24 and centre(j).distance_to(from) < FEED:
					g.stash.scrap -= 2
					machines[j].fill += 24
					return
			if g.props.values().filter(func(p: Dictionary) -> bool: return p.kind == Items.AMMO and p.node.position.distance_to(from) < 3).size() < 3:
				g.stash.scrap -= 2
				g._drop_near(Items.AMMO, from - Vector3.UP * .9, 0)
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
				World.GARDEN:
					m.cool = 6.0
					g.vines.rpc(centre(i) + Vector3.DOWN * .4)
					for o: Enemy in g.enemies.values():
						if o.position.distance_to(centre(i)) < 3.0 and not o.hidden() and not o.foe.siege and not o.foe.boss:
							o.snare = 3.0 / sqrt(o.foe.mass)
							g.hurt_enemy(o, 8)
				World.SHOCK:
					if m.on:
						m.cool = .5
						e.stun = maxf(e.stun, .3)
						g.hurt_enemy(e, 16)


## Who gets power first when there is not enough: guns, then protection, then comforts, then the coin rig.
static func _rank(m: Dictionary) -> int:
	return 0 if m.info.turret or m.kind == World.SHOCK else (1 if m.kind in [World.DOME, World.WAF, World.ROUTER, World.LIGHT] else (3 if m.kind == World.COINS else 2))


## What is made runs the machines. Whatever is left over goes into batteries, and comes out again when there is too little.
func _balance(dt: float, g: Game) -> void:
	supply = 0
	demand = 0
	stored = 0
	running = 0
	for group: Array in _groups:
		var made := 0.0
		var need := 0.0
		var cells: Array = []
		var users: Array = []
		var charge := 0.0
		for i: int in group:
			if i == HOME and g.stacks:
				made += g.stacks.output()
			if not machines.has(i):
				continue
			var m: Dictionary = machines[i]
			if m.down > 0:
				m.on = false
				continue
			match m.kind:
				World.GEN:
					m.on = m.want and m.fill > 0
					if m.on:
						m.fill = maxf(0, m.fill - BURN * dt)
						made += output(i, m)
						running += 1
				World.STEAM:
					if m.want and m.fill <= 0 and g.stash.wood > 0:
						g.stash.wood -= 1
						m.fill = 3.0
					m.on = m.want and m.fill > 0
					if m.on:
						m.fill -= dt
						made += output(i, m)
						running += 1
				World.BATTERY:
					cells.append(m)
					charge += m.fill
				World.SOLAR:
					m.on = g.night < .5
					made += output(i, m) * (2.0 if g.mod == Foes.M_FUEL else 1.0) if m.on else 0.0
				World.WINDMILL:
					m.on = true
					made += output(i, m)
				World.BIKE:
					m.on = m.cool > 0
					made += PEDAL if m.on else 0.0
				World.REACTOR:
					m.on = m.want
					made += output(i, m) if m.on else 0.0
				_:
					need += draw(m)
					if m.info.use > 0:
						users.append(m)
		users.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
		var left := made * dt + charge
		for m: Dictionary in users:
			var bite := draw(m) * dt
			m.on = bite <= left + .0001
			if m.on:
				left -= bite
		var used := made * dt + charge - left
		for m: Dictionary in cells:
			m.fill = clampf(left / cells.size(), 0, BATTERY_CAP)
			m.on = m.fill > 0
			stored += m.fill
		if HOME in group and g.stacks:
			g.stacks.drawn = clampf(used / dt - made + g.stacks.output(), 0, g.stacks.output()) # everything else goes first
		supply += made
		demand += need
