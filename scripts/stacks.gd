class_name Stacks
extends Node3D
## What the book tower stands on: an old home server with a wood stove for a heart.
## Fuel keeps it lit. Lit, it powers machines nearby and runs every upgrade the team has put into it.
## The server comes with the books. The host runs the numbers; Game.sync_state carries them to everybody else.

const TANK := 100.0 # one stash fuel is 5, like a generator
const POUR := 10 # most stash fuel poured in one go
const OUTPUT := 8.0
const IDLE := .2 # tank units a second with nothing plugged in
const LOAD := .02 # and for each unit of power drawn
const LOUD := 3.0
const TOUCH := 3.6 # how close you have to stand
const WARD := 5.5
const CARE := 16.0 # how far the janitor walks
const FETCH_FAR := 45.0

const TREES: Array[Dictionary] = [
	{name = "Boiler Room", about = "Power", color = Color("ff9a4a")},
	{name = "Front Desk", about = "Guarding the books", color = Color("58c8ff")},
	{name = "Tool Library", about = "Building and supplies", color = Color("e0c234")},
	{name = "Break Room", about = "The team", color = Color("7dd87a")},
	{name = "Machine Room", about = "Turrets and the Singularity. Loud", color = Color("d77aff")},
]
enum { BOILER, WOODPILE, CORDS, HEATPUMP, TURBINE, TAPE, FEES, CARPET, LOAN, HARDCOVER, PEGBOARD, FOUND, JANITOR, FETCH, REFERENCE,
	COCOA, LIFE, SHOES, INSURANCE, CLUB, FILTER, OVERCLOCK, POISON, AIM, SWITCH }
## cost is spent. need only has to be in the pile.
## Five to a tree: a root, two branches, and one more on the end of each branch. Keep the order; saves and CONTENT.md use it.
const LIST: Array[Dictionary] = [
	{name = "Second Boiler", icon = "power", cost = {scrap = 14, stone = 10}, need = {}, loud = 3, tip = "+8 power."},
	{name = "Woodpile", icon = "wood", cost = {wood = 20, scrap = 8}, need = {tube = 1}, loud = 0, tip = "When the fuel runs out, it burns wood from your supplies."},
	{name = "Extension Cords", icon = "b%d" % World.BATTERY, cost = {scrap = 12}, need = {tube = 1}, loud = 0, tip = "Powers machines up to 18 m away instead of 9."},
	{name = "Heat Pump", icon = "fuel", cost = {scrap = 15, stone = 10}, need = {tube = 3, ram = 1}, loud = 0, tip = "Burns half as much."},
	{name = "Basement Turbine", icon = "b%d" % World.REACTOR, cost = {scrap = 40, stone = 20}, need = {gpu = 2, drive = 2}, loud = 10, tip = "+30 power. The neighbors will hear it."},
	{name = "Packing Tape", icon = "books", cost = {wood = 10, scrap = 8}, need = {}, loud = 0, tip = "Slop needs more than twice as long to pull a box loose."},
	{name = "Overdue Fees", icon = 1000 + Items.LIBRARY, cost = {scrap = 12}, need = {books = 12}, loud = 0, tip = "Thieves carrying a box run 30% slower."},
	{name = "Static Carpet", icon = "b%d" % World.SHOCK, cost = {scrap = 14}, need = {tube = 2}, loud = 3, tip = "Zaps slop within 5 m of the tower."},
	{name = "Interlibrary Loan", icon = 1000 + Items.TOTE, cost = {wood = 20, scrap = 10}, need = {books = 16, expert = 1}, loud = 0, tip = "One lost box comes back after every wave."},
	{name = "Hardcover Edition", icon = "b%d" % World.FIREWALL, cost = {stone = 30, scrap = 10}, need = {books = 14, art = 2}, loud = 0, tip = "Explosions cannot knock boxes loose, and half of what bosses grab slips away."},
	{name = "Labeled Pegboard", icon = "wrench", cost = {wood = 12, scrap = 8}, need = {}, loud = 0, tip = "Every hammer blow counts double."},
	{name = "Lost and Found", icon = "scrap", cost = {scrap = 15}, need = {drive = 1}, loud = 0, tip = "Supplies you pick up give 30% more."},
	{name = "Night Janitor", icon = "b%d" % World.SPRINKLER, cost = {scrap = 12, wood = 10}, need = {expert = 1}, loud = 0, tip = "Damage within 16 m of the tower slowly mends itself."},
	{name = "Fetch Bot", icon = "crate", cost = {scrap = 25}, need = {ram = 4, gpu = 1}, loud = 3, tip = "Brings in rocks, scrap and fuel lying within 45 m. An AI that does the chores so you can do the art."},
	{name = "Reference Section", icon = "loot", cost = {wood = 20, scrap = 10}, need = {books = 18, drive = 2}, loud = 0, tip = "Learn a blueprint now, and another after every wave while it is lit."},
	{name = "Cocoa Machine", icon = "b%d" % World.VENDING, cost = {wood = 10, scrap = 10}, need = {}, loud = 0, tip = "Heals players within 9 m of the tower."},
	{name = "Extra Life", icon = "hp", cost = {wood = 5, scrap = 10}, need = {art = 1}, loud = 0, tip = "Back on your feet in 2 seconds instead of 4."},
	{name = "Good Shoes", icon = 2013, cost = {wood = 15}, need = {ram = 1}, loud = 0, tip = "Everyone moves 12% faster."},
	{name = "Group Insurance", icon = 2008, cost = {scrap = 20}, need = {expert = 2}, loud = 0, tip = "+40 max health for everyone. Dental not included."},
	{name = "Book Club", icon = "b%d" % World.JUKEBOX, cost = {wood = 20, scrap = 10}, need = {books = 15, art = 3}, loud = 3, tip = "Everyone deals 25% more damage."},
	{name = "Spam Filter", icon = "b%d" % World.RADIO, cost = {scrap = 8}, need = {ram = 1}, loud = 0, tip = "Shows the next wave straight away."},
	{name = "Overclocking", icon = "b%d" % World.SENTRY, cost = {scrap = 15}, need = {ram = 3}, loud = 4, tip = "Turrets fire 30% faster."},
	{name = "Poison Pill", icon = "drive", cost = {scrap = 15}, need = {drive = 3}, loud = 0, tip = "Feeds the AI your old forum posts. The Singularity climbs 20% slower."},
	{name = "Aim Assist", icon = "b%d" % World.LASER, cost = {scrap = 20}, need = {ram = 4, gpu = 2}, loud = 8, tip = "Turrets do 50% more damage."},
	{name = "Kill Switch", icon = "b%d" % World.BOMB, cost = {scrap = 30}, need = {drive = 3, gpu = 4}, loud = 6, tip = "When a box is grabbed, all slop within 20 m crashes for 4 seconds. Once every 90 seconds."},
]
## Upgrades that work like gear for the whole team.
const TEAM := {speed = [SHOES, 12.0], hp = [INSURANCE, 40.0], melee = [CLUB, 25.0], gun = [CLUB, 25.0]}

var fill := 0.0
var want := false
var owned: Array[int] = []
var drawn := 0.0 # power other machines take from it, worked out by Power

var _carpet_t := 0.0
var _slow_t := 0.0
var _fetch_t := 10.0
var _switch_t := 0.0
var _shown: Array[int] = [-1] # what the model was last built from
var _built: Node3D
var _lamp: OmniLight3D
var _fire: Array[MeshInstance3D] = []
var _screen: Label3D
var _was_lit := false
var _puff := 0.0


# --- Rules --------------------------------------------------------------------

func lit() -> bool:
	return want and fill > 0


## Is this upgrade built and running?
func has(id: int) -> bool:
	return lit() and id in owned


func bonus(key: String) -> float:
	return TEAM[key][1] if TEAM.has(key) and has(TEAM[key][0]) else 0.0


## The upgrade this one grows out of, or -1 for the root of a tree.
@warning_ignore("integer_division")
static func parent(id: int) -> int:
	match id % 5:
		0: return -1
		1, 2: return id / 5 * 5
	return id - 2


func open(id: int) -> bool:
	return id not in owned and (parent(id) < 0 or parent(id) in owned)


func output() -> float:
	if not lit():
		return 0.0
	return OUTPUT + (8.0 if BOILER in owned else 0.0) + (30.0 if TURBINE in owned else 0.0)


func reach() -> float:
	return 18.0 if CORDS in owned else Power.LINK


func burn() -> float:
	return (IDLE + LOAD * drawn) * (.5 if HEATPUMP in owned else 1.0)


func loudness() -> float:
	var n := LOUD
	for id in owned:
		n += LIST[id].loud
	return n if lit() else 0.0


# --- Host -----------------------------------------------------------------------

## Returns how much stash fuel went in. Pouring also lights it.
func pour(fuel: int) -> int:
	var n := mini(mini(fuel, POUR), ceili((TANK - fill) / 5.0))
	if n > 0:
		fill = minf(TANK, fill + n * 5.0)
		want = true
	return maxi(n, 0)


func simulate(dt: float, g: Game) -> void:
	_switch_t -= dt
	if not want:
		return
	fill = maxf(0, fill - burn() * dt)
	if fill <= 0 and WOODPILE in owned and g.stash.wood >= 4:
		g.stash.wood -= 4
		fill = 10
	if fill <= 0:
		want = false
		g.announce.rpc("THE TOWER WENT DARK\nIt needs fuel", "alarm")
		return
	_carpet_t -= dt
	if _carpet_t <= 0 and CARPET in owned:
		_carpet_t = 1.2
		var left := 4
		for e: Enemy in g.enemies.values():
			if left > 0 and not e.hidden() and e.hp > 0 and e.position.distance_to(g.box_pos) < WARD + e.girth():
				left -= 1
				g.bolt.rpc(g.box_pos + Vector3.UP * 2.2, e.chest())
				g.hurt_enemy(e, 18)
	_slow_t -= dt
	if _slow_t <= 0:
		_slow_t = 1.0
		if COCOA in owned:
			for p: Player in g.players.values():
				if p.alive and p.position.distance_to(g.box_pos) < 9:
					g.heal.rpc_id(p.peer, 4)
		if JANITOR in owned:
			g.tidy(g.box_pos, CARE, 3)
	_fetch_t -= dt
	if _fetch_t <= 0 and FETCH in owned:
		_fetch_t = 8.0
		g.fetch(g.box_pos, FETCH_FAR)


## A box was just grabbed.
func trip(g: Game) -> void:
	if _switch_t > 0 or not has(SWITCH):
		return
	_switch_t = 90.0
	for e: Enemy in g.enemies.values():
		if e.position.distance_to(g.box_pos) < 20 and not e.hidden():
			e.stun = maxf(e.stun, 1.5 if e.foe.boss else 4.0)
	g.boom.rpc(g.box_pos + Vector3.UP * 2.5, 2.0)
	g.announce.rpc("KILL SWITCH\nEverything near the tower just crashed", "done")


func pack() -> Array:
	return [want, fill, owned, drawn]


func unpack(a: Array) -> void:
	want = a[0]
	fill = a[1]
	owned.assign(a[2])
	drawn = a[3]


# --- Looks ----------------------------------------------------------------------

func _ready() -> void:
	var base := MeshInstance3D.new()
	base.mesh = Models.stove()
	add_child(base)
	for x in 2: # four little panes of fire
		for y in 2:
			var pane := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(.14, .11)
			q.material = Game.inst._glow(Color("ff9a3c"))
			pane.mesh = q
			pane.position = Vector3(-1.39 + x * .18, .375 + y * .15, -.555)
			pane.rotation.y = PI
			add_child(pane)
			_fire.append(pane)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffa04a")
	_lamp.omni_range = 9
	_lamp.position = Vector3(-1.3, .6, -.7)
	add_child(_lamp)
	_screen = Label3D.new()
	_screen.font_size = 40
	_screen.pixel_size = .0042
	_screen.outline_size = 0
	_screen.position = Vector3(1.27, .69, -.345)
	_screen.rotation.y = PI
	add_child(_screen)


func _process(dt: float) -> void:
	var on := lit()
	var flicker := .85 + .15 * sin(Time.get_ticks_msec() * .011) * sin(Time.get_ticks_msec() * .0037)
	_lamp.light_energy = move_toward(_lamp.light_energy, 2.2 * flicker if on else 0.0, dt * 4)
	for pane in _fire:
		pane.visible = on
	_screen.text = "%d%%" % ceili(fill) if on else "ZZZ"
	_screen.modulate = Color("8fe39a") if on and fill > 20 else (Color("ff6a4a") if on else Color("5a7a62"))
	if on != _was_lit:
		_was_lit = on
		Sfx.at("power" if on else "down", global_position)
		if not on and fill <= 0:
			Game.inst.hud.tips.alert("dark")
	_puff -= dt
	if on and _puff <= 0:
		_puff = .9
		Game.inst.burst(global_position + Vector3(-1.3, 2.1, -.25), Color(.5, .48, .46), 2, 1.2)
	if _shown != owned:
		_shown = owned.duplicate()
		if Game.inst.power:
			Game.inst.power._stale = true # the cords may reach farther now
		_rebuild()


## Each tree is a little stack of cabinets that grows with every upgrade.
func _rebuild() -> void:
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	for t in TREES.size():
		var n := 0
		for id in owned:
			@warning_ignore("integer_division")
			if id / 5 == t:
				n += 1
		var a := PI * (.24 + .13 * t) # an arc behind the boxes
		for k in n:
			var m := MeshInstance3D.new()
			m.mesh = Models.cabinet(t, k)
			m.position = Vector3(cos(a) * 1.5, k * .31, sin(a) * 1.35)
			m.rotation.y = PI / 2 - a + sin(t * 7.0 + k * 3.1) * .12
			_built.add_child(m)
