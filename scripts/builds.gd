class_name Builds
## Everything you can build. start = known from the beginning; the rest come from blueprints.
## solid: 1 stops slop, 2 stops players, 3 both, 0 neither. path: how much walkers avoid it.

const _B := Color("26262a")
const _S := Color("8b9098")
const _W := Color("e8e4d8")
const _R := Color("a3302a")
const _G := Color("5c6636")
const _BLUE := Color("3a62b8")
const _WOOD := Color("8a6a42")

static var LIST: Array = _fill([
	# Walls and terrain
	{name = "Plywood", block = World.PLANK, start = true, cost = {wood = 1}, hp = 80, path = 45, tip = "Cheap wall"},
	{name = "Brick", block = World.BRICK, start = true, cost = {stone = 1}, hp = 250, path = 90, tip = "Tough wall"},
	{name = "Dirt Mound", block = World.FILL, start = true, cost = {dirt = 3}, tip = "Piles up real ground. Make ramps and ramparts, or refill a trench"},
	{name = "Ladder", block = World.LADDER, start = true, cost = {wood = 2}, solid = 0, path = 5, hp = 40, tip = "Hold W to climb",
		parts = [[0, Vector3(.07, 1, .07), Vector3(-.28, .5, 0), _WOOD], [0, Vector3(.07, 1, .07), Vector3(.28, .5, 0), _WOOD], [0, Vector3(.56, .06, .05), Vector3(0, .2, 0), _WOOD], [0, Vector3(.56, .06, .05), Vector3(0, .5, 0), _WOOD], [0, Vector3(.56, .06, .05), Vector3(0, .8, 0), _WOOD]]},
	{name = "Car Door Plating", block = World.PLATE, cost = {scrap = 2}, hp = 520, path = 130, tip = "Heavy scrap wall"},
	{name = "Firewall", block = World.FIREWALL, rarity = 1, cost = {stone = 2, scrap = 2}, hp = 700, path = 150, tip = "Very tough. Burns slop that attacks it"},
	{name = "CAPTCHA Gate", block = World.GATE, rarity = 1, cost = {wood = 2, scrap = 2}, solid = 1, hp = 280, path = 90, tip = "Humans walk through. Bots have to break it",
		parts = [[0, Vector3(.1, 1, .16), Vector3(-.45, .5, 0), _BLUE], [0, Vector3(.1, 1, .16), Vector3(.45, .5, 0), _BLUE], [0, Vector3(.8, .8, .03), Vector3(0, .5, 0), _W], [0, Vector3(.26, .26, .05), Vector3(-.22, .62, 0), Color("6a8a5a")], [0, Vector3(.26, .26, .05), Vector3(.1, .62, 0), Color("a08a6a")], [0, Vector3(.26, .26, .05), Vector3(-.22, .3, 0), Color("8a8a92")], [0, Vector3(.26, .26, .05), Vector3(.1, .3, 0), Color("c0a040")]]},
	{name = "Boing Pad", block = World.PAD, cost = {scrap = 4}, hp = 120, path = 40, tip = "Launches you. Launches them, too",
		parts = [[0, Vector3(.96, .7, .96), Vector3(0, .35, 0), _B], [1, Vector3(.42, .3, 0), Vector3(0, .84, 0), Color("c84a8a")]]},
	# Traps
	{name = "Loose Bricks", block = World.SPIKES, start = true, cost = {scrap = 1}, solid = 0, path = 8, hp = 60, tip = "Floor trap. Little plastic bricks, barefoot slop",
		parts = [[0, Vector3(.2, .1, .1), Vector3(-.3, .05, .2), _R, Vector3(0, 20, 0)], [0, Vector3(.2, .1, .1), Vector3(.1, .05, -.3), _BLUE, Vector3(0, 70, 0)], [0, Vector3(.2, .1, .1), Vector3(.3, .05, .25), Color("d9b52e"), Vector3(0, -30, 0)], [0, Vector3(.1, .1, .1), Vector3(-.1, .05, 0), Color("3f9a55"), Vector3(0, 10, 0)], [0, Vector3(.2, .1, .1), Vector3(-.32, .05, -.3), Color("d9b52e"), Vector3(0, 45, 0)], [0, Vector3(.1, .1, .1), Vector3(.35, .05, -.1), _R, Vector3(0, 33, 0)]]},
	{name = "Sweeper Mine", block = World.MINE, start = true, cost = {scrap = 3}, solid = 0, path = 0, hp = 10, tip = "One big bang. Bots always click the wrong square",
		parts = [[0, Vector3(.6, .06, .6), Vector3(0, .03, 0), _S], [2, Vector3(.35, .3, .35), Vector3(0, .1, 0), _B], [1, Vector3(.03, .1, 0), Vector3(0, .27, 0), _R]]},
	{name = "Mouse Glue", block = World.GLUE, cost = {scrap = 1, dirt = 1}, solid = 0, path = 4, hp = 60, tip = "Slows slop to a crawl. Pairs well with everything",
		parts = [[0, Vector3(.9, .03, .9), Vector3(0, .02, 0), Color("cdbb7a")], [2, Vector3(.7, .06, .6), Vector3(0, .04, 0), Color("e2d28a")]]},
	{name = "Banana Peel", block = World.BANANA, cost = {wood = 1}, solid = 0, path = 0, hp = 10, tip = "Slips and stuns. A classic of kart warfare",
		parts = [[0, Vector3(.12, .04, .35), Vector3(0, .05, .15), Color("e0c234"), Vector3(12, 0, 0)], [0, Vector3(.12, .04, .35), Vector3(.13, .05, -.08), Color("e0c234"), Vector3(12, 120, 0)], [0, Vector3(.12, .04, .35), Vector3(-.13, .05, -.08), Color("e0c234"), Vector3(12, 240, 0)]]},
	{name = "Lava Lamp Spill", block = World.LAVA, rarity = 1, cost = {stone = 4, fuel = 4}, solid = 0, path = 30, hp = 300, glow = Color("ff6a2a"), tip = "Pour it in a trench. Hum the block-game music",
		parts = [[0, Vector3(1, .16, 1), Vector3(0, .08, 0), Color("ff6a2a")], [2, Vector3(.5, .16, .4), Vector3(.1, .16, .1), Color("ffc23a")]]},
	{name = "Shock Floor", block = World.SHOCK, rarity = 1, cost = {scrap = 5}, solid = 0, path = 6, hp = 120, use = 3, tip = "Zaps and stuns. 3 power",
		parts = [[0, Vector3(.96, .05, .96), Vector3(0, .03, 0), _B], [0, Vector3(.9, .02, .06), Vector3(0, .07, .3), Color("6ac8ff")], [0, Vector3(.9, .02, .06), Vector3(0, .07, 0), Color("6ac8ff")], [0, Vector3(.9, .02, .06), Vector3(0, .07, -.3), Color("6ac8ff")]]},
	{name = "Demolition Charge", block = World.BOMB, cost = {scrap = 3, fuel = 3}, solid = 0, path = 0, hp = 10, tip = "3 seconds, then a crater. Instant trench",
		parts = [[1, Vector3(.08, .5, 0), Vector3(-.1, .12, 0), _R, Vector3(90, 0, 0)], [1, Vector3(.08, .5, 0), Vector3(.1, .12, 0), _R, Vector3(90, 0, 0)], [1, Vector3(.08, .5, 0), Vector3(0, .28, 0), _R, Vector3(90, 0, 0)], [0, Vector3(.2, .12, .12), Vector3(0, .42, 0), _B]]},
	# Power
	{name = "Gas Generator", block = World.GEN, start = true, cost = {scrap = 12}, hp = 180, loud = 18, tip = "+20 power. LOUD. Draws walkers"},
	{name = "Car Battery", block = World.BATTERY, start = true, cost = {scrap = 6}, hp = 120, tip = "Stores spare power, silently"},
	{name = "Garden Solar Panel", block = World.SOLAR, cost = {scrap = 9}, hp = 60, tip = "+7 power by day. Silent. Pair with batteries",
		parts = [[1, Vector3(.04, .6, 0), Vector3(0, .3, 0), _S], [0, Vector3(.95, .05, .8), Vector3(0, .65, 0), Color("22325c"), Vector3(25, 0, 0)], [0, Vector3(.02, .06, .8), Vector3(0, .66, 0), _S, Vector3(25, 0, 0)], [0, Vector3(.95, .06, .02), Vector3(0, .66, 0), _S, Vector3(25, 0, 0)]]},
	{name = "Exercise Bike", block = World.BIKE, cost = {scrap = 6}, hp = 120, tip = "Hold E to pedal: +12 power. Silent, sweaty",
		parts = [[1, Vector3(.28, .06, 0), Vector3(0, .32, -.25), _S, Vector3(0, 0, 90)], [0, Vector3(.06, .6, .06), Vector3(0, .45, .2), _R], [0, Vector3(.2, .06, .26), Vector3(0, .78, .22), _B], [0, Vector3(.45, .05, .05), Vector3(0, .9, -.3), _B], [0, Vector3(.06, .7, .06), Vector3(0, .55, -.28), _R], [0, Vector3(.4, .05, .8), Vector3(0, .04, 0), _B]]},
	{name = "Borrowed Reactor", block = World.REACTOR, rarity = 3, cost = {scrap = 40, stone = 20}, hp = 300, loud = 40, glow = Color("7dff6a"), tip = "+90 power. VERY loud. Do not let them break it",
		parts = [[1, Vector3(.4, .7, 0), Vector3(0, .4, 0), Color("c9b23a")], [1, Vector3(.42, .08, 0), Vector3(0, .2, 0), _B], [1, Vector3(.42, .08, 0), Vector3(0, .6, 0), _B], [1, Vector3(.2, .3, 0), Vector3(0, .85, 0), Color("7dff6a")]]},
	{name = "Stolen GPU Rack", block = World.GPU, rarity = 2, cost = {scrap = 18}, hp = 120, use = 14, loud = 12, tip = "14 power. All turrets +50% damage. They can smell it",
		parts = [[0, Vector3(.7, .95, .5), Vector3(0, .48, 0), _B], [0, Vector3(.6, .16, .04), Vector3(0, .75, -.26), Color("4ad67a")], [0, Vector3(.6, .16, .04), Vector3(0, .5, -.26), Color("6ac8ff")], [0, Vector3(.6, .16, .04), Vector3(0, .25, -.26), Color("d95ad0")]]},
	# Turrets
	{name = "Flash-Era Sentry", block = World.SENTRY, start = true, cost = {scrap = 14}, hp = 200, use = 6, turret = true, tip = "6 power. Reliable bullets"},
	{name = "Tennis Ball Machine", block = World.TENNIS, cost = {scrap = 9}, hp = 160, use = 3, turret = true, tip = "3 power. Knocks slop off walls and into trenches",
		parts = [[0, Vector3(.6, .5, .6), Vector3(0, .35, 0), Color("3f6a4a")], [1, Vector3(.13, .4, 0), Vector3(0, .5, -.4), _B, Vector3(90, 0, 0)], [2, Vector3(.6, .3, .6), Vector3(0, .68, 0), Color("c9e04a")]]},
	{name = "Plasma Globe", block = World.GLOBE, rarity = 2, cost = {scrap = 18, stone = 5}, hp = 140, use = 9, turret = true, glow = Color("c06aff"), tip = "9 power. Lightning jumps between 5 targets",
		parts = [[1, Vector3(.25, .4, 0), Vector3(0, .2, 0), _B], [2, Vector3(.7, .7, .7), Vector3(0, .72, 0), Color("a45ae0")], [2, Vector3(.2, .2, .2), Vector3(0, .72, 0), _W]]},
	{name = "CRT Cannon", block = World.CRT, rarity = 2, cost = {scrap = 22, wood = 8}, hp = 260, use = 8, turret = true, tip = "8 power. Lobs 90 lb televisions",
		parts = [[0, Vector3(.7, .3, .8), Vector3(0, .2, 0), _WOOD], [1, Vector3(.26, .9, 0), Vector3(0, .6, -.1), _B, Vector3(60, 0, 0)], [0, Vector3(.35, .3, .3), Vector3(.0, .95, -.45), Color("cfc7ab"), Vector3(-20, 0, 0)]]},
	{name = "Tiki Flame Jet", block = World.FLAMER, rarity = 1, cost = {scrap = 8, wood = 4}, hp = 150, turret = true, tip = "No power, but sips fuel. Burns a crowd",
		parts = [[1, Vector3(.13, .8, 0), Vector3(0, .4, 0), _WOOD], [2, Vector3(.3, .2, .3), Vector3(0, .85, 0), _B], [2, Vector3(.16, .3, .16), Vector3(0, 1.0, 0), Color("ffb13a")]]},
	{name = "Lawn Sprinkler", block = World.SPRINKLER, cost = {scrap = 5}, hp = 80, use = 2, turret = true, tip = "2 power. Slows slop nearby",
		parts = [[1, Vector3(.05, .5, 0), Vector3(0, .25, 0), Color("3f9a55")], [0, Vector3(.6, .05, .05), Vector3(0, .52, 0), _S, Vector3(0, 0, 8)], [0, Vector3(.5, .04, .5), Vector3(0, .03, 0), Color("3f9a55")]]},
	{name = "Lecture Laser", block = World.LASER, rarity = 2, cost = {scrap = 20}, hp = 120, use = 10, turret = true, tip = "10 power. Slow, huge range. Hunts siege engines",
		parts = [[1, Vector3(.05, .8, 0), Vector3(0, .4, 0), _S], [1, Vector3(.07, .8, 0), Vector3(0, .85, -.1), _B, Vector3(90, 0, 0)], [2, Vector3(.1, .1, .1), Vector3(0, .85, -.52), Color("ff3a3a")]]},
	{name = "Gas Station Microwave", block = World.MICROWAVE, cost = {scrap = 10}, hp = 160, use = 7, turret = true, tip = "7 power. Cooks everything within 5 m, through walls",
		parts = [[0, Vector3(.85, .5, .55), Vector3(0, .3, 0), _W], [0, Vector3(.55, .36, .02), Vector3(-.1, .3, -.28), _B], [0, Vector3(.1, .3, .02), Vector3(.3, .3, -.28), _S]]},
	{name = "Disco Ball", block = World.DISCO, rarity = 1, cost = {scrap = 10}, hp = 80, use = 4, turret = true, glow = Color("ff9ae0"), tip = "4 power. Everyone nearby has to dance",
		parts = [[1, Vector3(.04, .9, 0), Vector3(0, .45, 0), _B], [2, Vector3(.5, .5, .5), Vector3(0, 1.0, 0), Color("cfd6e8")]]},
	{name = "Potato Cannon", block = World.POTATO, start = true, cost = {scrap = 8, wood = 4}, hp = 220, tip = "E to man it, then aim and click. Long range. Each shot uses 1 stone",
		parts = [[0, Vector3(.7, .2, .7), Vector3(0, .12, .05), _WOOD], [1, Vector3(.24, .1, 0), Vector3(-.38, .24, .1), _B, Vector3(0, 0, 90)], [1, Vector3(.24, .1, 0), Vector3(.38, .24, .1), _B, Vector3(0, 0, 90)], [1, Vector3(.13, 1.1, 0), Vector3(0, .58, -.25), _W, Vector3(-72, 0, 0)], [1, Vector3(.2, .4, 0), Vector3(0, .45, .25), _W, Vector3(-72, 0, 0)], [1, Vector3(.15, .06, 0), Vector3(0, .74, -.74), _R, Vector3(-72, 0, 0)]]},
	{name = "Patio Trebuchet", block = World.LOBBER, rarity = 1, cost = {wood = 14, scrap = 8}, hp = 240, turret = true, tip = "No power. Lobs 1 stone at siege works up to 48 m away, over walls",
		parts = [[0, Vector3(.1, 1.0, .1), Vector3(-.3, .5, 0), _WOOD], [0, Vector3(.1, 1.0, .1), Vector3(.3, .5, 0), _WOOD], [0, Vector3(.8, .1, .9), Vector3(0, .06, 0), _WOOD], [0, Vector3(.08, .08, 1.7), Vector3(0, 1.05, .15), _WOOD, Vector3(-32, 0, 0)], [0, Vector3(.4, .35, .35), Vector3(0, .6, -.5), _S], [0, Vector3(.45, .06, .4), Vector3(0, 1.45, .85), _G, Vector3(-32, 0, 0)]]},
	# Support
	{name = "Work Light", block = World.LIGHT, start = true, cost = {scrap = 2}, hp = 50, use = 2, tip = "2 power. See what is coming"},
	{name = "Jukebox", block = World.JUKEBOX, rarity = 1, cost = {scrap = 10, wood = 6}, hp = 200, use = 4, glow = Color("ffae5a"), tip = "4 power. Players nearby attack 25% faster",
		parts = [[0, Vector3(.75, .8, .5), Vector3(0, .4, 0), _WOOD], [1, Vector3(.37, .5, 0), Vector3(0, .8, 0), Color("ffae5a"), Vector3(90, 0, 0)], [0, Vector3(.5, .3, .02), Vector3(0, .35, -.26), _R]]},
	{name = "Medic Vending Machine", block = World.VENDING, rarity = 1, cost = {scrap = 14}, hp = 260, use = 5, glow = Color("7dffb0"), tip = "5 power. Heals players standing near it",
		parts = [[0, Vector3(.8, 1.0, .65), Vector3(0, .5, 0), _R], [0, Vector3(.5, .65, .02), Vector3(-.08, .58, -.33), Color("bfe8d8")], [0, Vector3(.12, .3, .02), Vector3(.29, .55, -.33), _B]]},
	{name = "Ammo Press", block = World.PRESS, cost = {scrap = 12}, hp = 160, use = 4, tip = "4 power. Turns scrap into ammo tins",
		parts = [[0, Vector3(.7, .3, .6), Vector3(0, .15, 0), _G], [0, Vector3(.1, .7, .1), Vector3(-.25, .6, 0), _S], [0, Vector3(.1, .7, .1), Vector3(.25, .6, 0), _S], [0, Vector3(.7, .15, .3), Vector3(0, .95, 0), _S], [0, Vector3(.2, .3, .2), Vector3(0, .7, 0), _B]]},
	{name = "Decoy Box", block = World.DECOY, cost = {wood = 6, scrap = 2}, hp = 500, tip = "Walkers think it is the real one",
		parts = [[0, Vector3(.9, .55, .7), Vector3(0, .3, 0), Color("b98a55")], [0, Vector3(.4, .3, .02), Vector3(0, .32, -.36), _W, Vector3(0, 0, 5)], [0, Vector3(.1, .4, .3), Vector3(-.2, .65, 0), _B, Vector3(0, 0, 8)]]},
	{name = "Signal Jammer", block = World.JAMMER, rarity = 2, cost = {scrap = 16}, hp = 120, use = 6, tip = "6 power. Lowers Signal by 22",
		parts = [[0, Vector3(.5, .4, .4), Vector3(0, .2, 0), _B], [1, Vector3(.02, 1.0, 0), Vector3(-.15, .8, 0), _S, Vector3(0, 0, 12)], [1, Vector3(.02, 1.0, 0), Vector3(.15, .8, 0), _S, Vector3(0, 0, -12)], [0, Vector3(.4, .02, .4), Vector3(0, .9, 0), Color("c9ccd2")]]},
	{name = "Ham Radio", block = World.RADIO, cost = {scrap = 5}, hp = 80, use = 1, tip = "1 power. Reveals the next wave's theme early",
		parts = [[0, Vector3(.7, .4, .4), Vector3(0, .2, 0), _WOOD], [1, Vector3(.08, .02, 0), Vector3(-.2, .22, -.21), _W, Vector3(90, 0, 0)], [1, Vector3(.08, .02, 0), Vector3(.2, .22, -.21), _W, Vector3(90, 0, 0)], [1, Vector3(.012, .9, 0), Vector3(.28, .8, .1), _S, Vector3(0, 0, -10)]]},
	{name = "Vuvuzela", block = World.HORN, cost = {scrap = 6}, hp = 100, tip = "E sounds the charge: 15 seconds of speed, toughness and heavy melee for the whole team",
		parts = [[1, Vector3(.04, .8, 0), Vector3(0, .4, 0), _S], [1, Vector3(.05, .7, 0), Vector3(0, .85, 0), Color("e0862a"), Vector3(80, 0, 0)], [1, Vector3(.14, .12, 0), Vector3(0, .92, -.38), Color("e0c234"), Vector3(80, 0, 0)]]},
])
static var _by_block := {}


static func _fill(list: Array) -> Array:
	const BASE := {start = false, rarity = 0, hp = 100, solid = 3, path = 50, use = 0, loud = 0, turret = false, glow = null, parts = [], tip = ""}
	for d: Dictionary in list:
		d.merge(BASE)
	return list


static func of(block: int) -> Dictionary:
	if _by_block.is_empty():
		for d: Dictionary in LIST:
			_by_block[d.block] = d
	return _by_block.get(block, {})


static func starters() -> Array:
	var out: Array = []
	for i in LIST.size():
		if LIST[i].start:
			out.append(i)
	return out
