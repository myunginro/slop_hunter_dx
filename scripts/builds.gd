class_name Builds
## Everything you can build. start = known from the beginning; the rest come from blueprints.
## found = never learned: you come across the thing itself, carry it home and place it. Each one costs itself.
## mag: rounds a gun holds, per: rounds from one ammo, spin: how fast it turns (radians a second), grows: F improves it.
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
	{name = "Barricade Wall", block = World.PLANK, start = true, cost = {wood = 6}, hp = 80, path = 45, row = true, piece = _slab(Vector3i(3, 2, 1), World.PLANK), tip = "Old planks and doors. F upgrades it. Corners join up by themselves"},
	{name = "Brick Upgrade", block = World.BRICK, start = true, upgrade = 1, cost = {stone = 1}, hp = 250, path = 90, tip = "F with the wrench turns scrappy pieces into brick. Heavy, and it snaps if it sticks out"},
	{name = "Dirt Mound", block = World.FILL, start = true, cost = {dirt = 3}, tip = "Piles up real ground. Make ramps and ramparts, or refill a trench"},
	{name = "Ladder", block = World.LADDER, start = true, cost = {wood = 2}, solid = 0, path = 5, hp = 40, row = true, piece = _slab(Vector3i(1, 2, 1), World.LADDER), tip = "Hold W to climb. Stacks",
		parts = [[0, Vector3(.07, 1, .07), Vector3(-.28, .5, 0), _WOOD], [0, Vector3(.07, 1, .07), Vector3(.28, .5, 0), _WOOD], [0, Vector3(.56, .06, .05), Vector3(0, .2, 0), _WOOD], [0, Vector3(.56, .06, .05), Vector3(0, .5, 0), _WOOD], [0, Vector3(.56, .06, .05), Vector3(0, .8, 0), _WOOD]]},
	{name = "Car Door Upgrade", block = World.PLATE, upgrade = 2, cost = {scrap = 2}, hp = 520, path = 130, tip = "F turns brick into car doors on a steel frame. Lighter than brick and holds together far better"},
	{name = "Firewall Upgrade", block = World.FIREWALL, rarity = 1, upgrade = 3, cost = {stone = 2, scrap = 2}, hp = 700, path = 150, tip = "F turns car doors into firewall. Very tough, very heavy, and burns slop that attacks it"},
	{name = "CAPTCHA Gate", block = World.GATE, rarity = 1, cost = {wood = 2, scrap = 2}, solid = 1, hp = 280, row = true, piece = _slab(Vector3i(1, 2, 1), World.GATE), path = 90, tip = "Humans walk through. Bots have to break it",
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
	{name = "Gas Generator", block = World.GEN, start = true, cost = {scrap = 12}, hp = 180, loud = 18, makes = 20, tip = "+20 power. LOUD. Draws walkers"},
	{name = "Car Battery", block = World.BATTERY, start = true, cost = {scrap = 6}, hp = 120, tip = "Stores spare power, silently"},
	{name = "Garden Solar Panel", block = World.SOLAR, cost = {scrap = 9}, hp = 60, makes = 7, tip = "+7 power by day. Silent. Pair with batteries",
		parts = [[1, Vector3(.04, .6, 0), Vector3(0, .3, 0), _S], [0, Vector3(.95, .05, .8), Vector3(0, .65, 0), Color("22325c"), Vector3(25, 0, 0)], [0, Vector3(.02, .06, .8), Vector3(0, .66, 0), _S, Vector3(25, 0, 0)], [0, Vector3(.95, .06, .02), Vector3(0, .66, 0), _S, Vector3(25, 0, 0)]]},
	{name = "Exercise Bike", block = World.BIKE, cost = {scrap = 6}, hp = 120, tip = "Hold E to pedal: +12 power. Silent, sweaty",
		parts = [[1, Vector3(.28, .06, 0), Vector3(0, .32, -.25), _S, Vector3(0, 0, 90)], [0, Vector3(.06, .6, .06), Vector3(0, .45, .2), _R], [0, Vector3(.2, .06, .26), Vector3(0, .78, .22), _B], [0, Vector3(.45, .05, .05), Vector3(0, .9, -.3), _B], [0, Vector3(.06, .7, .06), Vector3(0, .55, -.28), _R], [0, Vector3(.4, .05, .8), Vector3(0, .04, 0), _B]]},
	{name = "Borrowed Reactor", block = World.REACTOR, rarity = 3, cost = {scrap = 40, stone = 20}, hp = 300, loud = 40, makes = 90, glow = Color("7dff6a"), tip = "+90 power. VERY loud. Do not let them break it",
		parts = [[1, Vector3(.4, .7, 0), Vector3(0, .4, 0), Color("c9b23a")], [1, Vector3(.42, .08, 0), Vector3(0, .2, 0), _B], [1, Vector3(.42, .08, 0), Vector3(0, .6, 0), _B], [1, Vector3(.2, .3, 0), Vector3(0, .85, 0), Color("7dff6a")]]},
	{name = "Stolen GPU Rack", block = World.GPU, rarity = 2, cost = {scrap = 18}, hp = 120, use = 14, loud = 12, tip = "14 power. All turrets +50% damage. They can smell it",
		parts = [[0, Vector3(.7, .95, .5), Vector3(0, .48, 0), _B], [0, Vector3(.6, .16, .04), Vector3(0, .75, -.26), Color("4ad67a")], [0, Vector3(.6, .16, .04), Vector3(0, .5, -.26), Color("6ac8ff")], [0, Vector3(.6, .16, .04), Vector3(0, .25, -.26), Color("d95ad0")]]},
	# Turrets
	{name = "Flash-Era Sentry", block = World.SENTRY, start = true, cost = {scrap = 14}, hp = 200, use = 1, turret = true, mag = 120, per = 4, spin = 4.0, tip = "1 power and ammo. Reliable bullets. Top it up with E, or keep an Ammo Pile near it"},
	{name = "Tennis Ball Machine", block = World.TENNIS, cost = {scrap = 9}, hp = 160, use = 3, turret = true, spin = 5.0, tip = "3 power. Knocks slop off walls and into trenches",
		parts = [[0, Vector3(.6, .5, .6), Vector3(0, .35, 0), Color("3f6a4a")], [1, Vector3(.13, .4, 0), Vector3(0, .5, -.4), _B, Vector3(90, 0, 0)], [2, Vector3(.6, .3, .6), Vector3(0, .68, 0), Color("c9e04a")]]},
	{name = "Plasma Globe", block = World.GLOBE, rarity = 2, cost = {scrap = 18, stone = 5}, hp = 140, use = 9, turret = true, glow = Color("c06aff"), tip = "9 power. Lightning jumps between 5 targets",
		parts = [[1, Vector3(.25, .4, 0), Vector3(0, .2, 0), _B], [2, Vector3(.7, .7, .7), Vector3(0, .72, 0), Color("a45ae0")], [2, Vector3(.2, .2, .2), Vector3(0, .72, 0), _W]]},
	{name = "CRT Cannon", block = World.CRT, rarity = 2, cost = {scrap = 22, wood = 8}, hp = 260, use = 8, turret = true, tip = "8 power. Lobs 90 lb televisions",
		parts = [[0, Vector3(.7, .3, .8), Vector3(0, .2, 0), _WOOD], [1, Vector3(.26, .9, 0), Vector3(0, .6, -.1), _B, Vector3(60, 0, 0)], [0, Vector3(.35, .3, .3), Vector3(.0, .95, -.45), Color("cfc7ab"), Vector3(-20, 0, 0)]]},
	{name = "Tiki Flame Jet", block = World.FLAMER, rarity = 1, cost = {scrap = 8, wood = 4}, hp = 150, turret = true, tip = "No power, but sips fuel. Burns a crowd",
		parts = [[1, Vector3(.13, .8, 0), Vector3(0, .4, 0), _WOOD], [2, Vector3(.3, .2, .3), Vector3(0, .85, 0), _B], [2, Vector3(.16, .3, .16), Vector3(0, 1.0, 0), Color("ffb13a")]]},
	{name = "Lawn Sprinkler", block = World.SPRINKLER, cost = {scrap = 5}, hp = 80, use = 2, turret = true, tip = "2 power. Slows slop nearby",
		parts = [[1, Vector3(.05, .5, 0), Vector3(0, .25, 0), Color("3f9a55")], [0, Vector3(.6, .05, .05), Vector3(0, .52, 0), _S, Vector3(0, 0, 8)], [0, Vector3(.5, .04, .5), Vector3(0, .03, 0), Color("3f9a55")]]},
	{name = "Lecture Laser", block = World.LASER, rarity = 2, cost = {scrap = 20}, hp = 120, use = 18, turret = true, spin = 1.6, tip = "18 power, no ammo. Slow, huge range. Hunts siege engines",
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
	{name = "Ammo Press", block = World.PRESS, cost = {scrap = 12}, hp = 160, use = 4, tip = "4 power. Turns scrap into ammo: straight into an Ammo Pile within 12 m, or else into tins",
		parts = [[0, Vector3(.7, .3, .6), Vector3(0, .15, 0), _G], [0, Vector3(.1, .7, .1), Vector3(-.25, .6, 0), _S], [0, Vector3(.1, .7, .1), Vector3(.25, .6, 0), _S], [0, Vector3(.7, .15, .3), Vector3(0, .95, 0), _S], [0, Vector3(.2, .3, .2), Vector3(0, .7, 0), _B]]},
	{name = "Decoy Box", block = World.DECOY, cost = {wood = 6, scrap = 2}, hp = 500, tip = "Walkers think it is the real one",
		parts = [[0, Vector3(.9, .55, .7), Vector3(0, .3, 0), Color("b98a55")], [0, Vector3(.4, .3, .02), Vector3(0, .32, -.36), _W, Vector3(0, 0, 5)], [0, Vector3(.1, .4, .3), Vector3(-.2, .65, 0), _B, Vector3(0, 0, 8)]]},
	{name = "Signal Jammer", block = World.JAMMER, rarity = 2, cost = {scrap = 16}, hp = 120, use = 6, tip = "6 power. Lowers Signal by 22",
		parts = [[0, Vector3(.5, .4, .4), Vector3(0, .2, 0), _B], [1, Vector3(.02, 1.0, 0), Vector3(-.15, .8, 0), _S, Vector3(0, 0, 12)], [1, Vector3(.02, 1.0, 0), Vector3(.15, .8, 0), _S, Vector3(0, 0, -12)], [0, Vector3(.4, .02, .4), Vector3(0, .9, 0), Color("c9ccd2")]]},
	{name = "Ham Radio", block = World.RADIO, cost = {scrap = 5}, hp = 80, use = 1, tip = "1 power. Reveals the next wave's theme early",
		parts = [[0, Vector3(.7, .4, .4), Vector3(0, .2, 0), _WOOD], [1, Vector3(.08, .02, 0), Vector3(-.2, .22, -.21), _W, Vector3(90, 0, 0)], [1, Vector3(.08, .02, 0), Vector3(.2, .22, -.21), _W, Vector3(90, 0, 0)], [1, Vector3(.012, .9, 0), Vector3(.28, .8, .1), _S, Vector3(0, 0, -10)]]},
	{name = "Vuvuzela", block = World.HORN, cost = {scrap = 6}, hp = 100, tip = "E sounds the charge: 15 seconds of speed, toughness and heavy melee for the whole team",
		parts = [[1, Vector3(.04, .8, 0), Vector3(0, .4, 0), _S], [1, Vector3(.05, .7, 0), Vector3(0, .85, 0), Color("e0862a"), Vector3(80, 0, 0)], [1, Vector3(.14, .12, 0), Vector3(0, .92, -.38), Color("e0c234"), Vector3(80, 0, 0)]]},
	{name = "Community Garden", block = World.GARDEN, cost = {wood = 3, dirt = 4}, solid = 0, path = 4, hp = 140, tip = "Trap. Vines entangle everything within 3 m. Re-grows in 6 seconds. The tomatoes heal you",
		parts = [[0, Vector3(.96, .16, .96), Vector3(0, .08, 0), _WOOD], [0, Vector3(.86, .04, .86), Vector3(0, .17, 0), Color("4a3422")], [1, Vector3(.015, .6, 0), Vector3(-.25, .45, .2), _WOOD], [2, Vector3(.28, .3, .28), Vector3(-.25, .5, .2), Color("4f8a3a")], [2, Vector3(.09, .09, .09), Vector3(-.15, .48, .1), Color("d8402f")], [2, Vector3(.09, .09, .09), Vector3(-.3, .62, .08), Color("d8402f")], [2, Vector3(.34, .22, .34), Vector3(.22, .26, .22), Color("6aa84a")], [2, Vector3(.3, .2, .3), Vector3(.2, .25, -.24), Color("3f7a3a")], [0, Vector3(.22, .14, .02), Vector3(-.2, .32, -.4), _W, Vector3(0, 0, 5)], [0, Vector3(.03, .3, .02), Vector3(-.2, .2, -.39), _WOOD]]},
	# Fort pieces. Most come in four tiers, upgraded in place.
	{name = "Firing Slit Wall", block = World.PORT0, start = true, hp = 68, cost = {wood = 6}, row = true, piece = _slab(Vector3i(3, 1, 1), World.PLANK) + _slab(Vector3i(3, 1, 1), World.PORT0, 1), tip = "Shoot out through the gap"},
	{name = "Ramp", block = World.RAMP0, start = true, hp = 72, cost = {wood = 6}, piece = [[Vector3i(0, 0, 0), World.RAMP0], [Vector3i(1, 0, 0), World.RAMP0], [Vector3i(0, 0, 1), World.DECK0], [Vector3i(1, 0, 1), World.DECK0], [Vector3i(0, 1, 1), World.RAMP0], [Vector3i(1, 1, 1), World.RAMP0]], tip = "Two wide, two high. Slop can use it too"},
	{name = "Stairs", block = World.STAIR0, start = true, hp = 72, cost = {wood = 3}, piece = [[Vector3i(0, 0, 0), World.STAIR0], [Vector3i(0, 0, 1), World.DECK0], [Vector3i(0, 1, 1), World.STAIR0]], tip = "Up two metres. Aim at the top step to keep climbing"},
	{name = "Scaffold", block = World.DECK0, start = true, hp = 72, cost = {wood = 6}, piece = _slab(Vector3i(3, 1, 2), World.DECK0), tip = "A standing platform, one metre up. Put it behind a wall"},
	{name = "Floor", block = World.FLOOR0, start = true, hp = 56, cost = {wood = 6}, join = true, piece = _slab(Vector3i(3, 1, 2), World.FLOOR0), tip = "Hangs off walls, pillars and beams, level with their tops. Build the next storey on it"},
	{name = "Pillar", block = World.PILLAR0, start = true, hp = 140, cost = {wood = 3}, row = true, piece = _slab(Vector3i(1, 3, 1), World.PILLAR0), tip = "Carries a lot of weight. Wood first, then F for steel"},
	{name = "Beam", block = World.BEAM0, start = true, hp = 140, cost = {wood = 4}, join = true, piece = _slab(Vector3i(1, 1, 4), World.BEAM0), tip = "Joins pillars and walls into a skeleton, and reaches much farther than floor. F for steel"},
	{name = "Welding Torch", block = World.AIR, start = true, tool = "weld", cost = {scrap = 1}, tip = "Welds a piece to everything it touches, so it can reach much farther. Shows strain from green to red"},
	{name = "Bollards", block = World.BOLLARD, start = true, cost = {scrap = 3}, solid = 2, path = 2, hp = 500, row = true, piece = _slab(Vector3i(3, 1, 1), World.BOLLARD), tip = "Stops siege towers in their tracks. You and small slop slip between"},
	{name = "Tank Trap", block = World.HEDGEHOG, start = true, cost = {scrap = 5}, path = 35, hp = 900, tip = "Welded beams. Siege engines have to grind through it"},
	{name = "Concrete Barricade", block = World.JERSEY, start = true, cost = {stone = 6}, path = 70, hp = 420, row = true, piece = _slab(Vector3i(3, 1, 1), World.JERSEY), tip = "Low cover borrowed from a motorway. Shoot over it"},
	{name = "Sandbags", block = World.SANDBAG, start = true, cost = {dirt = 6}, path = 40, hp = 170, row = true, piece = _slab(Vector3i(3, 1, 1), World.SANDBAG), tip = "Low cover made of what you dug up"},
	{name = "Concrete Upgrade", block = World.CONCRETE, rarity = 1, upgrade = 4, cost = {stone = 4, scrap = 1}, hp = 1300, path = 200, tip = "F pours concrete. The toughest wall there is, and it carries a whole storey. So heavy that it needs a real foundation"},
	{name = "Half Wall", block = World.HALF0, start = true, hp = 48, cost = {wood = 3}, row = true, piece = _slab(Vector3i(3, 1, 1), World.HALF0), tip = "Waist high. Battlements, balconies and windows. Shoot over it"},
	{name = "Saloon Doors", block = World.DOOR, start = true, cost = {wood = 4}, solid = 1, hp = 110, row = true, piece = _slab(Vector3i(1, 2, 1), World.DOOR), path = 40, tip = "You walk through. Slop has to chew through",
		parts = [[0, Vector3(.1, 1, .16), Vector3(-.45, .5, 0), Color("5f4630")], [0, Vector3(.1, 1, .16), Vector3(.45, .5, 0), Color("5f4630")], [0, Vector3(.38, .72, .05), Vector3(-.2, .48, .03), _WOOD, Vector3(0, 9, 0)], [0, Vector3(.38, .72, .05), Vector3(.2, .48, .03), _WOOD, Vector3(0, -9, 0)], [0, Vector3(.28, .07, .07), Vector3(-.2, .62, .03), Color("6a5136"), Vector3(0, 9, 0)], [0, Vector3(.28, .07, .07), Vector3(.2, .34, .03), Color("6a5136"), Vector3(0, -9, 0)]]},
	{name = "Roof", block = World.ROOF, start = true, hp = 70, path = 40, cost = {wood = 3}, join = true, piece = _slab(Vector3i(3, 1, 1), World.ROOF), tip = "Slopes up, away from you. Light enough to span a room. Rests on walls or hangs between gables"},
	{name = "Garden Shed", block = World.PLANK, start = true, cost = {wood = 59}, piece = _shed(), tip = "A whole room in one go: walls, a doorway, a floor on top. Needs level ground. Stack another storey on it"},
	# The grid
	{name = "Power Pole", block = World.POLE, start = true, cost = {wood = 3, scrap = 1}, hp = 90, path = 20, tip = "Carries power up to 24 m to the next pole, and to machines within 11 m. Slop knows what happens when one falls",
		parts = [[1, Vector3(.09, 3.6, 0), Vector3(0, 1.8, 0), _WOOD], [0, Vector3(1.3, .1, .1), Vector3(0, 3.3, 0), _WOOD], [0, Vector3(.9, .08, .08), Vector3(0, 2.9, 0), _WOOD], [1, Vector3(.05, .14, 0), Vector3(-.55, 3.42, 0), Color("4a7a72")], [1, Vector3(.05, .14, 0), Vector3(.55, 3.42, 0), Color("4a7a72")], [1, Vector3(.05, .14, 0), Vector3(0, 3.42, 0), Color("4a7a72")], [0, Vector3(.22, .3, .03), Vector3(0, 1.6, -.1), Color("d9b52e"), Vector3(0, 0, 3)]]},
	{name = "Ammo Pile", block = World.CACHE, start = true, cost = {scrap = 8, wood = 4}, hp = 160, tip = "Keeps guns within 12 m loaded. E: 20 of your ammo and 2 scrap become 50 for the pile",
		parts = [[0, Vector3(.9, .1, .8), Vector3(0, .05, 0), _WOOD], [0, Vector3(.42, .28, .3), Vector3(-.2, .24, .12), _G], [0, Vector3(.42, .28, .3), Vector3(.24, .24, -.05), _G, Vector3(0, 14, 0)], [0, Vector3(.42, .28, .3), Vector3(0, .52, .05), _G, Vector3(0, -9, 0)], [1, Vector3(.03, .3, 0), Vector3(-.3, .26, -.26), Color("c9a24a"), Vector3(80, 20, 0)], [1, Vector3(.03, .3, 0), Vector3(-.2, .26, -.28), Color("c9a24a"), Vector3(80, 5, 0)], [1, Vector3(.03, .3, 0), Vector3(-.1, .26, -.27), Color("c9a24a"), Vector3(80, -12, 0)]]},
	{name = "Backyard Windmill", block = World.WINDMILL, rarity = 0, cost = {wood = 10, scrap = 8}, hp = 110, makes = 9, tip = "+9 power, silent, day and night. Up to twice that on high ground",
		parts = [[1, Vector3(.07, 2.6, 0), Vector3(0, 1.3, 0), _S], [0, Vector3(.5, .06, .5), Vector3(0, .03, 0), _S], [1, Vector3(.1, .5, 0), Vector3(0, 2.6, 0), _R, Vector3(90, 0, 0)], [0, Vector3(.16, 1.9, .03), Vector3(0, 2.6, -.3), _W, Vector3(0, 8, 0)], [0, Vector3(1.9, .16, .03), Vector3(0, 2.6, -.3), _W, Vector3(8, 0, 0)], [0, Vector3(.03, .45, .5), Vector3(0, 2.7, .45), _R]]},
	{name = "Steam Engine", block = World.STEAM, rarity = 1, cost = {scrap = 24, stone = 12}, hp = 320, loud = 14, makes = 38, glow = Color("ff8a3a"), tip = "+38 power from wood: 1 every 3 seconds from your supplies. E starts and stops it. Loud",
		parts = [[1, Vector3(.34, .9, 0), Vector3(0, .45, .05), Color("3a3d44"), Vector3(90, 0, 0)], [1, Vector3(.1, .7, 0), Vector3(0, 1.05, -.25), _B], [1, Vector3(.14, .08, 0), Vector3(0, 1.4, -.25), _B], [1, Vector3(.36, .07, 0), Vector3(.42, .45, .1), _R, Vector3(0, 0, 90)], [0, Vector3(.3, .3, .03), Vector3(0, .42, -.42), Color("ff8a3a")], [0, Vector3(.08, .08, .6), Vector3(.5, .6, .1), _S]]},
	# Guns that eat ammo, and guns that eat power
	{name = "Ma Deuce-ish", block = World.MGUN, rarity = 0, cost = {scrap = 22}, hp = 220, use = 1, turret = true, mag = 300, per = 8, spin = 2.6, tip = "1 power and a lot of ammo. Ten rounds a second. Keep an Ammo Pile next to it",
		parts = [[1, Vector3(.05, .7, 0), Vector3(0, .35, 0), _B], [0, Vector3(.7, .05, .7), Vector3(0, .03, 0), _B, Vector3(0, 45, 0)], [0, Vector3(.2, .24, .6), Vector3(0, .8, .05), _G], [1, Vector3(.05, .8, 0), Vector3(0, .84, -.6), _B, Vector3(90, 0, 0)], [1, Vector3(.07, .1, 0), Vector3(0, .84, -1.0), _B, Vector3(90, 0, 0)], [0, Vector3(.3, .26, .22), Vector3(-.26, .76, .05), Color("a8823a")], [0, Vector3(.5, .4, .04), Vector3(0, .9, -.28), _G]]},
	{name = "Heavy Bolt-Thrower", block = World.BOLTER, rarity = 1, cost = {scrap = 30, stone = 6}, hp = 300, use = 2, turret = true, mag = 40, per = 1, spin = 1.8, tip = "2 power and 1 ammo a shot. Slow explosive rounds for big targets. For the Emperor of a small shed",
		parts = [[0, Vector3(.8, .2, .8), Vector3(0, .1, 0), _B], [1, Vector3(.16, .4, 0), Vector3(0, .35, 0), _S], [0, Vector3(.42, .4, .8), Vector3(0, .8, .05), Color("8a2a2a")], [0, Vector3(.2, .22, .5), Vector3(0, .8, -.55), _B], [1, Vector3(.1, .24, 0), Vector3(0, .8, -.85), _S, Vector3(90, 0, 0)], [1, Vector3(.2, .2, 0), Vector3(.32, .68, .1), Color("c9a24a"), Vector3(0, 0, 90)], [0, Vector3(.44, .05, .3), Vector3(0, 1.02, .1), Color("c9a24a")]]},
	{name = "Plasma Turret", block = World.PLASMA, rarity = 2, cost = {scrap = 32}, hp = 200, use = 24, turret = true, spin = 2.4, glow = Color("5ae0ff"), tip = "24 power, no ammo. Burning splashes, twice a second",
		parts = [[0, Vector3(.7, .16, .7), Vector3(0, .08, 0), _B], [1, Vector3(.2, .4, 0), Vector3(0, .35, 0), Color("3a3d44")], [0, Vector3(.36, .3, .6), Vector3(0, .78, .1), _W], [1, Vector3(.11, .5, 0), Vector3(0, .8, -.4), Color("5ae0ff"), Vector3(90, 0, 0)], [1, Vector3(.15, .05, 0), Vector3(0, .8, -.3), _B, Vector3(90, 0, 0)], [1, Vector3(.15, .05, 0), Vector3(0, .8, -.5), _B, Vector3(90, 0, 0)], [2, Vector3(.24, .24, .24), Vector3(0, 1.02, .2), Color("5ae0ff")]]},
	# Found out there, never built
	{name = "Museum Tesla Coil", block = World.TESLA, found = true, rarity = 3, hp = 220, use = 40, turret = true, glow = Color("b08aff"), tip = "40 power. Every 2 seconds, lightning through up to 9 of them",
		parts = [[1, Vector3(.4, .2, 0), Vector3(0, .1, 0), _WOOD], [1, Vector3(.16, 1.5, 0), Vector3(0, .9, 0), Color("b8602a")], [2, Vector3(1.0, .3, 1.0), Vector3(0, 1.75, 0), _S], [2, Vector3(.3, .3, .3), Vector3(0, 1.95, 0), Color("b08aff")]]},
	{name = "Wi-Fi Router", block = World.ROUTER, found = true, hp = 60, use = 4, glow = Color("6aff8a"), tip = "4 power. Turrets within 12 m share targets: they turn twice as fast and fire 15% faster",
		parts = [[0, Vector3(.6, .12, .4), Vector3(0, .5, 0), _B], [1, Vector3(.02, .6, 0), Vector3(-.24, .8, .15), _B, Vector3(0, 0, 8)], [1, Vector3(.02, .6, 0), Vector3(.24, .8, .15), _B, Vector3(0, 0, -8)], [0, Vector3(.4, .02, .01), Vector3(0, .52, -.205), Color("6aff8a")], [0, Vector3(.5, .44, .4), Vector3(0, .22, 0), _WOOD]]},
	{name = "Firewall Appliance", block = World.WAF, found = true, rarity = 1, hp = 240, use = 10, glow = Color("ff6a2a"), tip = "10 power. Inspects everything within 10 m: slop is slowed, cloaks fail, and hackers cannot touch your machines",
		parts = [[0, Vector3(.8, 1.0, .6), Vector3(0, .5, 0), Color("3a3d44")], [0, Vector3(.7, .12, .02), Vector3(0, .8, -.31), _R], [0, Vector3(.7, .12, .02), Vector3(0, .6, -.31), _R], [0, Vector3(.7, .12, .02), Vector3(0, .4, -.31), _B], [0, Vector3(.06, .06, .03), Vector3(.28, .8, -.315), Color("6aff8a")]]},
	{name = "Mini Fridge", block = World.FRIDGE, found = true, hp = 120, use = 5, tip = "5 power. A cold one (a medkit) every 40 seconds, up to three",
		parts = [[0, Vector3(.7, .9, .65), Vector3(0, .45, 0), _W], [0, Vector3(.66, .84, .03), Vector3(0, .46, -.34), Color("d8d2c2")], [0, Vector3(.04, .3, .04), Vector3(-.27, .55, -.37), _S], [0, Vector3(.14, .1, .01), Vector3(.12, .66, -.36), _R, Vector3(0, 0, 8)]]},
	{name = "Satellite Dish", block = World.DISH, found = true, rarity = 1, hp = 110, use = 6, tip = "6 power. Shows every band, straggler and rack within 200 m on your map",
		parts = [[1, Vector3(.05, .8, 0), Vector3(0, .4, 0), _S], [2, Vector3(1.3, 1.3, .3), Vector3(0, 1.1, 0), _W, Vector3(-35, 0, 0)], [1, Vector3(.02, .6, 0), Vector3(0, 1.3, -.35), _S, Vector3(55, 0, 0)], [0, Vector3(.1, .1, .1), Vector3(0, 1.45, -.6), _B]]},
	{name = "Bug Zapper", block = World.ZAPPER, found = true, hp = 80, use = 4, turret = true, glow = Color("8a9aff"), tip = "4 power. Anything that flies within 10 m gets fried",
		parts = [[1, Vector3(.04, 1.2, 0), Vector3(0, .6, 0), _B], [1, Vector3(.16, .5, 0), Vector3(0, 1.4, 0), Color("8a9aff")], [1, Vector3(.2, .05, 0), Vector3(0, 1.66, 0), _B], [1, Vector3(.2, .05, 0), Vector3(0, 1.14, 0), _B]]},
	{name = "Bubble Projector", block = World.DOME, found = true, rarity = 2, hp = 300, use = 30, glow = Color("7ad0ff"), tip = "30 power. Everything you built within 11 m takes half the damage",
		parts = [[1, Vector3(.42, .25, 0), Vector3(0, .13, 0), _B], [1, Vector3(.2, .6, 0), Vector3(0, .5, 0), _S], [2, Vector3(.6, .6, .6), Vector3(0, 1.0, 0), Color("7ad0ff")]]},
	{name = "Coin Rig", block = World.COINS, found = true, rarity = 1, hp = 120, use = 20, loud = 8, tip = "20 power. Turns electricity into money, and money into 3 scrap every 10 seconds. You know what you have done",
		parts = [[0, Vector3(.9, .08, .5), Vector3(0, .1, 0), _S], [0, Vector3(.1, .5, .4), Vector3(-.3, .4, 0), _B], [0, Vector3(.1, .5, .4), Vector3(-.1, .4, 0), _B], [0, Vector3(.1, .5, .4), Vector3(.1, .4, 0), _B], [0, Vector3(.1, .5, .4), Vector3(.3, .4, 0), _B], [1, Vector3(.16, .04, 0), Vector3(0, .8, -.1), Color("e0c234"), Vector3(80, 0, 0)]]},
	{name = "Photocopier", block = World.COPIER, found = true, rarity = 1, hp = 200, use = 12, tip = "12 power. Copies whatever supply you have least of, a little at a time",
		parts = [[0, Vector3(.85, .7, .65), Vector3(0, .35, 0), Color("cfc7ab")], [0, Vector3(.87, .1, .67), Vector3(0, .76, 0), Color("8c8a80")], [0, Vector3(.3, .04, .4), Vector3(.5, .45, 0), _W], [0, Vector3(.2, .03, .12), Vector3(.25, .82, -.25), Color("4ad67a")]]},
	{name = "Espresso Machine", block = World.ESPRESSO, found = true, rarity = 1, hp = 130, use = 7, tip = "7 power. Stand within 4 m for a moment: 30 seconds of moving 25% faster",
		parts = [[0, Vector3(.8, .5, .5), Vector3(0, .25, 0), _WOOD], [0, Vector3(.6, .45, .4), Vector3(0, .74, 0), _S], [0, Vector3(.62, .06, .42), Vector3(0, .98, 0), _R], [1, Vector3(.03, .12, 0), Vector3(-.12, .72, -.24), _B], [1, Vector3(.05, .08, 0), Vector3(-.12, .55, -.24), _W]]},
	{name = "Old Rope", block = World.ROPE, hidden = true, solid = 0, path = 5, hp = 40, tip = "Look down and hold W to rappel. Look up to climb, slowly",
		parts = [[1, Vector3(.035, 1.0, 0), Vector3(0, .5, 0), Color("c9b07a")], [1, Vector3(.045, .06, 0), Vector3(0, .25, 0), Color("a8905a")], [1, Vector3(.045, .06, 0), Vector3(0, .75, 0), Color("a8905a")]]},
])
static var _by_block := {}


static func _fill(list: Array) -> Array:
	const BASE := {start = false, rarity = 0, hp = 100, solid = 3, path = 50, use = 0, loud = 0, turret = false, glow = null, parts = [], tip = "", piece = [], row = false, join = false, upgrade = 0, tool = "",
		found = false, hidden = false, mag = 0, per = 0, spin = 0.0, makes = 0}
	for i in list.size():
		var d: Dictionary = list[i]
		if d.get("found", false):
			d.cost = {"k%d" % i: 1}
		elif d.get("hidden", false):
			d.cost = {}
		d.merge(BASE)
	return list


static func of(block: int) -> Dictionary:
	if _by_block.is_empty():
		for d: Dictionary in LIST:
			if d.tool == "" and not _by_block.has(d.block):
				_by_block[d.block] = d
		# The other tiers of each fort shape, worked out from the walls.
		const TOUGH := [80, 250, 520, 700, 1300]
		const AVOID := [45, 90, 130, 150, 200]
		for run: Array in [[World.PORT0, "Firing Slit", .85], [World.RAMP0, "Ramp", .9], [World.STAIR0, "Stairs", .9], [World.DECK0, "Scaffold", .9], [World.FLOOR0, "Floor", .7], [World.HALF0, "Half Wall", .6]]:
			for t in 5:
				var d: Dictionary = (_by_block[run[0]] if t == 0 else _by_block[World.PLANK + t]).duplicate()
				d.merge({name = Fort.TIERS[t] + " " + run[1], block = run[0] + t, hp = int(TOUGH[t] * run[2]), path = 0 if run[0] == World.FLOOR0 else AVOID[t], solid = 3}, true)
				_by_block[run[0] + t] = d
		for run: Array in [[World.PILLAR0, "Pillar"], [World.BEAM0, "Beam"]]:
			for t in 3 if run[0] == World.PILLAR0 else 2:
				var d: Dictionary = _by_block[run[0]].duplicate()
				d.merge({name = ["Wood ", "Steel ", "Concrete "][t] + run[1], block = run[0] + t, hp = [140, 800, 1600][t], path = 0 if run[0] == World.BEAM0 else 40}, true)
				_by_block[run[0] + t] = d
	return _by_block.get(block, {})


## What one cell of something costs to add, and pays back when taken apart.
static func unit(block: int) -> Dictionary:
	var t := World.tier_of[block]
	if t > 0:
		return [{wood = 1}, {stone = 1}, {scrap = 2}, {stone = 2, scrap = 2}, {stone = 4, scrap = 1}][t - 1]
	var d := of(block)
	var out := {}
	for k: String in d.get("cost", {}):
		out[k] = maxi(1, roundi(float(d.cost[k]) / maxi(1, d.piece.size())))
	return out


static func bill(blocks: PackedByteArray) -> Dictionary:
	var out := {}
	for b in blocks:
		var u := unit(b)
		for k: String in u:
			out[k] = out.get(k, 0) + u[k]
	return out


static func named(block: int) -> String:
	var t := World.tier_of[block]
	return Fort.TIERS[t - 1] + " Wall" if block >= World.PLANK and block <= World.CONCRETE else of(block).get("name", "")


## Build menu order: fort pieces first, and no upgrades, which are not placed.
static func menu(known: Array) -> Array:
	var out := known.filter(func(i: int) -> bool: return LIST[i].upgrade == 0 and not LIST[i].hidden and (not LIST[i].found or Game.inst.sandbox != null or Game.inst.stash.get("k%d" % i, 0) > 0))
	out.sort_custom(func(a: int, b: int) -> bool: return _rank(a) < _rank(b))
	return out


static func _rank(i: int) -> int:
	const FIRST := ["Barricade Wall", "Firing Slit Wall", "Stairs", "Floor", "Pillar", "Beam", "Welding Torch", "Half Wall", "Saloon Doors", "Roof", "Garden Shed", "Ramp", "Scaffold", "Ladder", "Dirt Mound", "Bollards", "Tank Trap", "Concrete Barricade", "Sandbags"]
	var at := FIRST.find(LIST[i].name)
	return at if at >= 0 else (100 + i if not LIST[i].found else 50 + i)


## A box of cells: width centred, then height, then length going forward.
static func _slab(size: Vector3i, block: int, up := 0) -> Array:
	var out := []
	for y in size.y:
		for z in size.z:
			for x in size.x:
				@warning_ignore("integer_division")
				out.append([Vector3i(x - size.x / 2, y + up, z), block])
	return out


## Five by five: three high, saloon doors in front, and a flat roof to build on.
static func _shed() -> Array:
	var out := []
	for y in 3:
		for z in 5:
			for x in range(-2, 3):
				if absi(x) == 2 or z == 0 or z == 4:
					if x != 0 or z != 0 or y == 2:
						out.append([Vector3i(x, y, z), World.PLANK])
					else:
						out.append([Vector3i(x, y, z), World.DOOR])
				elif y == 2:
					out.append([Vector3i(x, y, z), World.FLOOR0])
	return out


static func starters() -> Array:
	var out: Array = []
	for i in LIST.size():
		if LIST[i].start:
			out.append(i)
	return out
