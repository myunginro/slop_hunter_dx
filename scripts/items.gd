class_name Items
## Tunable data for the fun test.

enum { PICKAXE, PORT_ONE, PISTOL, BOOMSTICK, DISCS }
## dmg is per hit; hits is pellets per shot; force and pct drive knockback.
const WEAPONS: Array[Dictionary] = [
	{name = "Blocky Pickaxe", rate = .28, ammo = 0, dmg = 14, hits = 1, reach = 3.0, force = 3.0, pct = 4, special = "Harvests wood and stone", tip = "Chop trees for wood. Dig stone."},
	{name = "The Port One", rate = .34, ammo = 0, dmg = 12, hits = 1, reach = 3.3, force = 2.5, pct = 13, special = "Hits a crowd. 3rd hit smashes x2", tip = "Hits raise their %. Every third hit smashes. Ctrl in the air: wavedash"},
	{name = "Overqualified Pistol", rate = .26, ammo = 1, dmg = 22, hits = 1, reach = 90.0, force = 4.0, pct = 3, special = "Pinpoint accuracy", tip = "Three hits for anything. Nobody knows why."},
	{name = "Boomstick '93", rate = .8, ammo = 2, dmg = 11, hits = 9, reach = 28.0, force = 7.0, pct = 3, special = "Wide spread", tip = "The closer, the better."},
	{name = "Free Trial Launcher", rate = .45, ammo = 2, dmg = 34, hits = 1, reach = 90.0, force = 3.0, pct = 6, special = "Pierces, bounces 5 times", tip = "1000 free hours of ricochet."},
]


static func dps(w: Dictionary) -> int:
	return roundi(w.dmg * w.hits / w.rate)


const BUILDS: Array[Dictionary] = [
	{name = "Plywood", block = World.PLANK, cost = {wood = 1}, tip = "Cheap wall"},
	{name = "Brick", block = World.BRICK, cost = {stone = 1}, tip = "Tough wall"},
	{name = "Gas Generator", block = World.GEN, cost = {scrap = 12}, tip = "+20 power. LOUD: raises Signal and draws walkers"},
	{name = "Car Battery", block = World.BATTERY, cost = {scrap = 6}, tip = "Stores spare power, silently"},
	{name = "Work Light", block = World.LIGHT, cost = {scrap = 2}, tip = "Uses 2 power"},
	{name = "Flash-Era Sentry", block = World.SENTRY, cost = {scrap = 14}, tip = "Uses 6 power. Shoots slop"},
]
const START := {wood = 30, stone = 20, scrap = 22, fuel = 20}

enum { ROCK, SCRAP, FUEL, AMMO, MEDKIT, CRATE }
const PROPS: Array[Dictionary] = [
	{name = "Rocks", gives = {stone = 8}}, {name = "E-waste", gives = {scrap = 9}}, {name = "Jerrycan", gives = {fuel = 10}},
	{name = "Ammo"}, {name = "Medkit"}, {name = "Mystery crate"},
]


static func cost_text(cost: Dictionary) -> String:
	var s := PackedStringArray()
	for k: String in cost:
		s.append("%d %s" % [cost[k], k])
	return ", ".join(s)
