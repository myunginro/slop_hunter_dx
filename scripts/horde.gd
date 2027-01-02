class_name Horde
extends RefCounted
## Host only. Where slop comes from: server racks that fly in for each wave, bands that roam the map,
## and stragglers drawn to a base by its noise and its books.

const STAND_OFF := 48.0 # how far from the base a rack hovers
const WAKE := 85.0 # a band turns up once somebody is this close, and melts away again beyond SLEEP
const SLEEP := 135.0
const DOOR := 9.0 # how high a rack hangs

var g: Game
var zones: Array[Dictionary] = [] # {at, r, tier, ids, out, wait, n}
var queue: Array = [] # kinds that must come with this wave
var _tick := 0.0
var _stray_t := 40.0
var _risk_t := 0.0
var _rng := RandomNumberGenerator.new()


func _init(game: Game) -> void:
	g = game
	_rng.randomize()


# --- Racks --------------------------------------------------------------------

## stage: 0 on its way, 1 hovering, 2 leaving, -1 any.
func racks(stage := -1) -> Array:
	return g.enemies.values().filter(func(e: Enemy) -> bool: return e.kind == Foes.RACK and (stage < 0 or e.stage == stage))


@warning_ignore("integer_division")
func call_racks() -> void:
	queue.clear()
	var level := g.tier()
	for i in clampi(1 + (g.wave - 1) / 2, 1, 4):
		var at := _rack_spot(g._spawn_dir + [0.0, 2.3, -2.2, PI][i])
		if at == Vector3.INF:
			continue
		var out := ((at - g.box_pos) * Vector3(1, 0, 1)).normalized()
		var from := (at + out * 95 + Vector3.UP * 26).clamp(Vector3(1, 1, 1), Vector3(World.SX - 2, 200, World.SZ - 2))
		var e := g._make_enemy(g._take_id(), Foes.RACK, from, 0, level)
		e.spot = at
		e.turn_to(g.box_pos)


## Open ground with a way in, clear of roofs and of anything of ours.
func _rack_spot(want: float) -> Vector3:
	var best := Vector3.INF
	for n in 90:
		var a := want + _rng.randf_range(-1, 1) * (.15 + n * .035)
		var p := g.box_pos + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(STAND_OFF - 3, STAND_OFF + 3)
		if p.x < 6 or p.z < 6 or p.x > World.SX - 6 or p.z > World.SZ - 6 or not outdoors(p):
			continue
		p.y = g.world.ground(p.x, p.z)
		best = p + Vector3.UP * DOOR
		for d: Vector3 in [Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(0, 0, -3)]:
			if g.world.top_y(int(p.x + d.x), int(p.z + d.z)) > p.y + 5:
				best = Vector3.INF
		if best == Vector3.INF or g.power.machines.keys().any(func(i: int) -> bool: return g.power.centre(i).distance_to(p) < 20 and g.power.machines[i].kind >= World.GEN):
			best = Vector3.INF
			continue
		var c := Vector3i((p + Vector3.UP * .5).floor())
		if n > 60 or g.world.next_of(World.idx(c.x, c.y, c.z)) >= 0:
			return best
	return best


func rack_near(p: Vector3) -> Enemy:
	var best: Enemy = null
	var near := INF
	for e: Enemy in racks(1):
		var d := e.position.distance_squared_to(p)
		if d < near:
			near = d
			best = e
	return best


## Can anything be dropped yet?
func ready() -> bool:
	return racks(0).is_empty() or not racks(1).is_empty()


## Where the next one appears. Bosses walk.
func drop_point(k: int) -> Vector3:
	var up := racks(1) if not Foes.LIST[k].boss else []
	if not up.is_empty():
		return up.pick_random().position + Vector3(_rng.randf_range(-1.8, 1.8), -1.2, _rng.randf_range(-1.2, 1.2))
	var p := Vector3.ZERO
	for n in 14:
		var a := g._spawn_dir + _rng.randf_range(-.5, .5) * (1 + n * .3)
		p = g.box_pos + Vector3(cos(a), 0, sin(a)) * 50
		p = p.clamp(Vector3(3, 0, 3), Vector3(World.SX - 4, 99, World.SZ - 4))
		if outdoors(p):
			break
	p.y = g.world.ground(p.x, p.z) + .1
	return p


## The wave is over. Anything they took is only really lost once they get away with it.
func recall() -> void:
	queue.clear()
	for e: Enemy in racks():
		e.stage = 2
		e.linger = 25.0 if not e.hold.is_empty() else 0.0
	if racks().any(func(e: Enemy) -> bool: return not e.hold.is_empty()):
		g.announce.rpc("THE SERVERS ARE LEAVING WITH YOUR THINGS\n25 seconds to bring one down", "alarm")


## Whatever it still had aboard never lands.
func rack_down() -> void:
	var left := racks().size()
	g._budget *= left / (left + 1.0)
	if left == 0 and not g.finale:
		g._budget = 0
		queue.clear()
	g._spawn_left = mini(g._spawn_left, int(g._budget))
	g.announce.rpc("SERVER RACK DOWN\n%s" % ("No more are coming from there" if left else "That is the last of this wave"), "done")


## Everyone the wave has to get rid of before it is over.
func troops() -> int:
	var n := 0
	for e: Enemy in g.enemies.values():
		n += int(e.kind != Foes.RACK and e.band < 0)
	return n


# --- Bands --------------------------------------------------------------------

## Every place has one, and a few hold the country in between.
func populate() -> void:
	for p in g.world.places:
		if p.get("minor", false) and p.tier > 1: # the streets around it have a band already
			continue
		zones.append({name = p.name, at = p.at, r = clampf(maxf(p.r.x, p.r.y) + 5, 16, 42), tier = p.tier})
	for n in 300:
		if zones.size() >= g.world.places.size() + 9:
			break
		var at := Vector3(_rng.randf_range(40, World.SX - 40), 0, _rng.randf_range(40, World.SZ - 40))
		if outdoors(at) and zones.all(func(z: Dictionary) -> bool: return Vector2(z.at.x - at.x, z.at.z - at.z).length() > z.r + 34):
			zones.append({name = "", at = at, r = 22.0, tier = 0})
	for z in zones:
		z.merge({ids = [], out = false, n = 0, wait = _rng.randf_range(35, 60) if flat(z.at, g._start) < 55 else 0.0})


func settled() -> void:
	_stray_t = 60.0


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func outdoors(p: Vector3) -> bool:
	var x := clampi(int(p.x), 2, World.SX - 3)
	var z := clampi(int(p.z), 2, World.SZ - 3)
	var y := g.world.top_y(x, z)
	return y < World.SY - 8 and g.world.block(Vector3i(x, y - 1, z)) < World.BEDROCK and Atlas.water(x, z) < y


## No player could watch something appear here.
func unseen(p: Vector3) -> bool:
	for who: Player in g.players.values():
		var eye := who.position + Vector3.UP * Player.EYE
		var to := p + Vector3.UP * 1.3 - eye
		if to.length() < 17:
			return false
		if to.length() < 125 and g.world.raycast(eye, to.normalized(), to.length() - .5).is_empty():
			return false
	return true


## A random bit of open ground in a circle.
func stroll(at: Vector3, r: float) -> Vector3:
	for n in 12:
		var p := at + Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * r * sqrt(_rng.randf())
		if p.x > 4 and p.z > 4 and p.x < World.SX - 4 and p.z < World.SZ - 4 and outdoors(p):
			return Vector3(p.x, g.world.ground(p.x, p.z), p.z)
	return Vector3.INF


func step(dt: float) -> void:
	_tick -= dt
	if _tick > 0:
		return
	_tick = .5
	for n in zones.size():
		_keep(n, zones[n])
	if g.stacks:
		_attract()
	_risk_t -= .5
	if _risk_t <= 0 and g.stacks:
		_risk_t = 3.0
		_survey()


func _keep(n: int, z: Dictionary) -> void:
	z.ids = z.ids.filter(func(id: int) -> bool: return g.enemies.has(id) and g.enemies[id].band == n)
	var near := INF
	for p: Player in g.players.values():
		near = minf(near, flat(p.position, z.at) - z.r)
	if z.out:
		if z.ids.is_empty(): # wiped out, or gone to join a raid
			z.out = false
			z.n = 0
			z.wait = _rng.randf_range(130, 210)
		elif near > SLEEP - z.r:
			z.n = z.ids.size() # the same ones will be back
			for id: int in z.ids:
				g.enemies[id].queue_free()
				g.enemies.erase(id)
			z.ids = []
			z.out = false
			z.wait = 0.0
		return
	z.wait -= .5
	if z.wait > 0 or near > WAKE - z.r * .5 or g.enemies.size() > Game.HORDE or (g.stacks and flat(z.at, g.box_pos) < z.r + 22):
		return
	for attempt in 6:
		var at := stroll(z.at, z.r)
		if at == Vector3.INF or not unseen(at):
			continue
		_muster(n, z, at)
		return
	z.wait = 4.0 # somebody is looking


func _muster(n: int, z: Dictionary, at: Vector3) -> void:
	var fits := Foes.BANDS.filter(func(b: Dictionary) -> bool: return b.tier <= z.tier + g.tier() * .5)
	var b: Dictionary = fits.pick_random()
	var many: int = z.n if z.n > 0 else b.n + _rng.randi_range(0, 2) + g.tier() + int(g.players.size() > 2)
	for k in many:
		var p := stroll(at, 4.5)
		if p == Vector3.INF or not unseen(p):
			p = at
		var e := g._make_enemy(g._take_id(), b.mix[k % b.mix.size()], p + Vector3.UP * .1, _rng.randi_range(1, 3) if z.tier >= 2 and k == 0 and _rng.randf() < .35 else 0, g.tier())
		e.band = n
		e.goal = Enemy.ROVE
		z.ids.append(e.id)
	z.out = true


# --- Drawn to the noise ---------------------------------------------------------

## 0 to 1: how much the base stands out.
func pull() -> float:
	return clampf(g.signal_level / 130.0 + maxi(0, g.score() - 60) / 600.0 + g._machines_built * .006, 0, 1)


## Between waves they come in ones and twos, and then in groups.
func _attract() -> void:
	if g.phase != Game.PREP or g.timer < 8:
		return
	_stray_t -= .5
	if _stray_t > 0:
		return
	var much := pull()
	_stray_t = lerpf(38, 9, much) * _rng.randf_range(.7, 1.3)
	if troops() > 4 + much * 26:
		return
	if much > .3 and _rng.randf() < .3: # a whole band has heard about it
		for n in zones.size():
			var z := zones[n]
			if z.out and flat(z.at, g.box_pos) < 130:
				for id: int in z.ids:
					g.enemies[id].band = -1
					g.enemies[id]._think_t = 0
				return
	for attempt in 16:
		var a := _rng.randf() * TAU
		var p := g.box_pos + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(36, 52)
		if p.x < 4 or p.z < 4 or p.x > World.SX - 4 or p.z > World.SZ - 4 or not outdoors(p):
			continue
		p.y = g.world.ground(p.x, p.z)
		var c := Vector3i((p + Vector3.UP * .5).floor())
		if not unseen(p) or g.world.next_of(World.idx(c.x, c.y, c.z)) < 0:
			continue
		for k in 1 + int(much * 4 * _rng.randf()):
			g._make_enemy(g._take_id(), Foes.BASIC.pick_random(), p + Vector3(k % 2, .1, k / 2.0), 0, g.tier())
		return


## For the clever ones: which ground the turrets can reach.
func _survey() -> void:
	if not g.enemies.values().any(func(e: Enemy) -> bool: return e.sly):
		return
	const W := World.WINDOW
	var risk := PackedByteArray()
	risk.resize(W * W)
	for i: int in g.power.machines:
		var m: Dictionary = g.power.machines[i]
		if not m.info.turret or not m.on:
			continue
		var c := World.cell_of(i)
		for z in range(-16, 17, 1):
			for x in range(-16, 17, 1):
				var q := Vector2i(c.x + x, c.z + z) - g.world.around
				if x * x + z * z < 256 and q.x >= 0 and q.y >= 0 and q.x < W and q.y < W:
					risk[q.x + q.y * W] = mini(120, risk[q.x + q.y * W] + 16)
	g.world.set_risk(risk)
