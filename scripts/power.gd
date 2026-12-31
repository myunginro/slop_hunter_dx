class_name Power
extends Node3D
## Machines link to each other automatically within LINK metres. The host runs the numbers;
## everyone draws the cables, lights and sentries.

const LINK := 9.0
const GEN_OUTPUT := 20.0
const TANK := 100.0 # generator fuel units; one stash fuel is 5
const BURN := .8 # units a second
const BATTERY_CAP := 300.0
const USE := {World.LIGHT: 2.0, World.SENTRY: 6.0}
const SENTRY_RANGE := 20.0

## cell index -> {kind, node, on, want, fill, head, lamp, cool}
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
	var node := MeshInstance3D.new()
	node.mesh = Models.machine(kind)
	node.position = Vector3(World.cell_of(i)) + Vector3(.5, 0, .5)
	add_child(node)
	var m := {kind = kind, node = node, on = false, want = false, fill = 0.0, head = null, lamp = null, cool = 0.0}
	if kind == World.SENTRY:
		var head := MeshInstance3D.new()
		head.mesh = Models.sentry_head()
		head.position.y = .85
		node.add_child(head)
		m.head = head
	elif kind == World.LIGHT:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffd89a")
		lamp.light_energy = 3.0
		lamp.omni_range = 15
		lamp.position.y = 1.5
		lamp.visible = false
		node.add_child(lamp)
		m.lamp = lamp
	machines[i] = m
	_stale = true


func remove(i: int) -> void:
	if machines.has(i):
		machines[i].node.queue_free()
		machines.erase(i)
		_stale = true


func generators() -> Array:
	return machines.keys().filter(func(i: int) -> bool: return machines[i].kind == World.GEN and machines[i].on)


## Host: E on a generator. Returns how much stash fuel was used.
func use(i: int, fuel: int) -> int:
	if not machines.has(i) or machines[i].kind != World.GEN:
		return 0
	var m: Dictionary = machines[i]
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
			m.node.position.y = World.cell_of(i).y + randf() * .025
			if beat:
				Sfx.at("chug", centre(i))


## Groups connected machines and draws a sagging cable along each link.
func _link() -> void:
	_groups.clear()
	var lines := PackedVector3Array()
	var left := machines.keys()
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
		_balance(_tick)
		_tick = 0.0
	for i: int in machines:
		var m: Dictionary = machines[i]
		if m.kind != World.SENTRY or not m.on:
			continue
		m.cool -= dt
		if m.cool > 0:
			continue
		m.cool = .3
		var from := centre(i) + Vector3.UP * .45
		var best: Enemy = null
		var reach := SENTRY_RANGE
		for e: Enemy in g.enemies.values():
			var d := from.distance_to(e.position)
			if d < reach:
				var aim := e.position + Vector3.UP * .8
				# Start past our own cell so the sentry does not block itself.
				var dir := (aim - from).normalized()
				if g.world.raycast(from + dir * .9, dir, from.distance_to(aim) - 1.2).is_empty():
					reach = d
					best = e
		if best:
			g.sentry_shot.rpc(i, best.position + Vector3.UP * .8)
			g.hurt_enemy(best, 15)


func _balance(dt: float) -> void:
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
				_: need += USE[m.kind]
		var gap := (made - need) * dt
		var ok := gap >= 0 or charge + gap >= 0
		for m: Dictionary in cells:
			m.on = m.fill > 0
			if ok:
				m.fill = clampf(m.fill + gap / cells.size(), 0, BATTERY_CAP)
			stored += m.fill
		for i: int in group:
			if machines.has(i) and USE.has(machines[i].kind):
				machines[i].on = ok and need > 0
		supply += made
		demand += need
