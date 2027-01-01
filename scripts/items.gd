class_name Items
## All loot and weapon data. Add an entry here and it joins the loot pool.

enum { ROCK, SCRAP, FUEL, AMMO, MEDKIT, CRATE, LOOT, BOOKS }
const PROPS: Array[Dictionary] = [
	{name = "Rocks", gives = {stone = 8}}, {name = "E-waste", gives = {scrap = 9}}, {name = "Jerrycan", gives = {fuel = 10}},
	{name = "Ammo"}, {name = "Medkit"}, {name = "crate"}, {name = "loot"}, {name = "grab the books"},
]
const START := {wood = 30, stone = 20, scrap = 22, fuel = 20, dirt = 0}

const RARITY: Array[String] = ["Common", "Uncommon", "Rare", "Legendary"]
const RARITY_COLOR: Array[Color] = [Color("d8d4c8"), Color("6fd66a"), Color("5aa8ff"), Color("ffae2e")]

## Loot codes: category * 1000 + index.
enum { WEAPON = 1, WEAR, KNACK, PLAN }
## Hit effects.
enum { SLOW = 1, BURN = 2, STUN = 4 }

enum { PICKAXE, PORT_ONE, PISTOL, BOOMSTICK, DISCS }
const FIREBALL := 26 # hidden: the Fight Stick's motion input
const SHELL := 27 # hidden: what a Potato Cannon fires

const _B := Color("26262a")
const _S := Color("8b9098")
const _W := Color("e8e4d8")
const _R := Color("a3302a")
const _WOOD := Color("7a5230")

## kinds: dig, melee (sweep), gun (instant), shot (projectile), cone, apm.
## parts: [0 box | 1 cylinder | 2 ball, size (or radius, height), position, colour, rotation]
static var WEAPONS: Array = _fill([
	{name = "Blocky Pickaxe", kind = "dig", rate = .28, ammo = 0, dmg = 14, reach = 3.0, pct = 4, special = "Digs, chops and demolishes", tip = "Aim for the glowing weak spot."},
	{name = "The Port One", kind = "melee", rate = .34, ammo = 0, dmg = 12, reach = 3.3, force = 2.5, pct = 13, smash = true, special = "3rd hit smashes x2", tip = "Hits raise their %. Every third hit smashes. Ctrl in the air: wavedash"},
	{name = "Overqualified Pistol", dmg = 22, rate = .26, reach = 90.0, force = 4.0, special = "Pinpoint accuracy", tip = "Three hits for anything. Nobody knows why."},
	{name = "Boomstick '93", rarity = 1, rate = .8, ammo = 2, dmg = 11, hits = 9, reach = 28.0, force = 7.0, spread = .07, sound = "shotgun", special = "Wide spread", tip = "The closer, the better."},
	{name = "Free Trial Launcher", kind = "shot", rarity = 1, rate = .45, ammo = 2, dmg = 34, pct = 6, speed = 30.0, bounce = 5, pierce = true, sound = "disc", special = "Pierces, bounces 5 times", tip = "1000 free hours of ricochet."},
	{name = "Fight Stick", kind = "melee", rate = .38, ammo = 0, dmg = 17, reach = 3.0, force = 5.0, pct = 9, special = "Tap S, then W + click: fireball", tip = "Down, forward, punch. Muscle memory never dies.",
		parts = [[0, Vector3(.5, .1, .32), Vector3(0, .05, -.35), _B], [1, Vector3(.015, .16, 0), Vector3(-.13, .17, -.35), _S], [2, Vector3(.09, .09, .09), Vector3(-.13, .26, -.35), _R], [1, Vector3(.035, .04, 0), Vector3(.05, .12, -.4), Color("3a62b8")], [1, Vector3(.035, .04, 0), Vector3(.14, .12, -.42), Color("d9b52e")], [1, Vector3(.035, .04, 0), Vector3(.07, .12, -.3), Color("3f9a55")]]},
	{name = "Folding Chair", kind = "melee", rate = .75, ammo = 0, dmg = 38, reach = 3.2, force = 8.0, pct = 16, slam = true, fx = STUN, special = "x3 while falling. Stuns", tip = "BY GAWD. Jump off something first.",
		parts = [[0, Vector3(.5, .06, .45), Vector3(0, .15, -.5), _S], [0, Vector3(.5, .4, .04), Vector3(0, .4, -.7), _S], [1, Vector3(.02, .9, 0), Vector3(-.24, .0, -.45), _B, Vector3(65, 0, 0)], [1, Vector3(.02, .9, 0), Vector3(.24, .0, -.45), _B, Vector3(65, 0, 0)]]},
	{name = "Energy Sword-ish", kind = "melee", rarity = 3, rate = .55, ammo = 0, dmg = 95, reach = 3.6, force = 6.0, pct = 12, lunge = 8.0, sound = "zap", special = "Lunges 8 m to a target", tip = "Bzzzt. Bzzzt. The lobby goes quiet.",
		parts = [[1, Vector3(.035, .22, 0), Vector3(0, 0, -.1), _B, Vector3(90, 0, 0)], [0, Vector3(.05, .02, .9), Vector3(-.1, .02, -.7), Color("7ae0ff"), Vector3(0, -5, 0)], [0, Vector3(.05, .02, .9), Vector3(.1, .02, -.7), Color("7ae0ff"), Vector3(0, 5, 0)]]},
	{name = "Believe-It Kunai", kind = "shot", rarity = 1, rate = .5, ammo = 0, dmg = 15, hits = 3, spread = .06, speed = 38.0, grav = 6.0, every_boom = 3, special = "Free. Every 3rd throw explodes", tip = "Comes with paper bombs and a tragic backstory.",
		parts = [[0, Vector3(.07, .02, .3), Vector3(0, 0, -.45), _B, Vector3(0, 0, 45)], [1, Vector3(.015, .18, 0), Vector3(0, 0, -.2), _W, Vector3(90, 0, 0)], [1, Vector3(.04, .015, 0), Vector3(0, 0, -.09), _B], [0, Vector3(.06, .005, .12), Vector3(.03, -.03, -.2), Color("e8d9a0")]]},
	{name = "Dial-Up Screamer", kind = "cone", rarity = 2, rate = 1.1, ammo = 3, dmg = 26, reach = 13.0, arc = .72, force = 10.0, pct = 14, fx = STUN, sound = "modem", special = "Sonic cone. Stuns crowds", tip = "SKREEEEE-ba-dong-ba-dong. Nobody can use the phone.",
		parts = [[0, Vector3(.4, .1, .3), Vector3(0, 0, -.2), Color("cfc7ab")], [0, Vector3(.3, .01, .02), Vector3(0, .055, -.32), Color("52d66e")], [1, Vector3(.16, .2, 0), Vector3(0, .06, -.5), _B, Vector3(90, 0, 0)], [1, Vector3(.11, .22, 0), Vector3(0, .06, -.5), _S, Vector3(90, 0, 0)]]},
	{name = "Model Ehm", kind = "melee", rarity = 1, rate = .6, ammo = 0, dmg = 34, reach = 3.4, arc = .2, force = 7.0, pct = 12, sound = "clack", special = "Very wide swing", tip = "Two kilos of 1986. It has outlived three empires.",
		parts = [[0, Vector3(.95, .07, .32), Vector3(0, .05, -.45), Color("cfc7ab")], [0, Vector3(.6, .04, .2), Vector3(-.13, .1, -.45), Color("a8a28c")], [0, Vector3(.18, .04, .2), Vector3(.33, .1, -.45), _W]]},
	{name = "Nokiyeah 3310", kind = "shot", rate = .8, ammo = 3, dmg = 70, speed = 18.0, grav = 18.0, bounce = 3, boom = 3.6, special = "Bouncing grenade", tip = "The phone is fine. The ground is not.",
		parts = [[0, Vector3(.13, .3, .06), Vector3(0, 0, -.3), Color("2c3f66")], [0, Vector3(.1, .09, .02), Vector3(0, .06, -.265), Color("a8c26a")], [0, Vector3(.1, .12, .02), Vector3(0, -.07, -.265), _W]]},
	{name = "Super Soak'd 2000", kind = "cone", rate = .1, ammo = 1, ammo_every = 4, dmg = 3, reach = 12.0, arc = .95, force = 2.0, pct = 1, fx = SLOW, sound = "water", special = "Slows slop", tip = "Electronics hate this one weird trick.",
		parts = [[0, Vector3(.12, .14, .7), Vector3(0, 0, -.2), Color("d9c22e")], [2, Vector3(.24, .22, .4), Vector3(0, .15, .02), Color("37b05a")], [1, Vector3(.03, .15, 0), Vector3(0, 0, -.6), Color("d9602e"), Vector3(90, 0, 0)]]},
	{name = "Rocket Lawnchair", kind = "shot", rarity = 2, rate = 1.0, ammo = 6, dmg = 95, speed = 28.0, boom = 4.2, sound = "rocket", special = "Splash. Rocket jump", tip = "Aim down. Jump. Shoot. Regret nothing.",
		parts = [[1, Vector3(.1, .95, 0), Vector3(0, .04, -.25), Color("5c6b3a"), Vector3(90, 0, 0)], [1, Vector3(.14, .1, 0), Vector3(0, .04, -.7), Color("3a4426"), Vector3(90, 0, 0)], [0, Vector3(.3, .03, .3), Vector3(.18, -.1, 0), _W], [0, Vector3(.3, .3, .03), Vector3(.18, .05, .15), Color("4a8ac0")]]},
	{name = "Rail Gunn'r", rarity = 2, rate = 1.3, ammo = 5, dmg = 130, reach = 120.0, force = 8.0, pct = 10, pierce = true, sound = "rail", special = "Pierces everything", tip = "Ping sold separately.",
		parts = [[0, Vector3(.1, .12, 1.0), Vector3(0, 0, -.35), Color("3c4a3f")], [0, Vector3(.13, .03, .8), Vector3(0, .07, -.4), Color("49d67a")], [0, Vector3(.08, .2, .1), Vector3(0, -.14, .05), _B]]},
	{name = "Nail Biter", rarity = 1, rate = .085, ammo = 1, ammo_every = 2, dmg = 9, reach = 45.0, spread = .025, force = 1.5, pct = 1, sound = "sentry", special = "Very fast", tip = "Borrowed from a medieval-industrial nightmare.",
		parts = [[0, Vector3(.14, .16, .45), Vector3(0, 0, -.15), Color("6b5a3a")], [1, Vector3(.025, .5, 0), Vector3(-.04, .02, -.55), _S, Vector3(90, 0, 0)], [1, Vector3(.025, .5, 0), Vector3(.04, .02, -.55), _S, Vector3(90, 0, 0)], [0, Vector3(.1, .25, .1), Vector3(0, -.18, -.1), _B]]},
	{name = "BFG 9001", kind = "shot", rarity = 3, rate = 2.2, ammo = 25, dmg = 320, speed = 12.0, boom = 8.5, size = 3.0, sound = "bfg", special = "Clears a whole breach", tip = "It's over nine thousand. Big Friendly Gadget.",
		parts = [[0, Vector3(.3, .26, .8), Vector3(0, 0, -.2), Color("6a6f78")], [2, Vector3(.2, .2, .2), Vector3(0, 0, -.62), Color("5dff4a")], [0, Vector3(.34, .08, .3), Vector3(0, .14, -.1), Color("3c4048")]]},
	{name = "Walk-the-Dog Yo-Yo", kind = "gun", rate = .42, ammo = 0, dmg = 20, reach = 8.0, force = 3.0, pct = 8, pierce = true, sound = "swing", special = "Free. Pierces out to 8 m", tip = "Around the world. Through the horde.",
		parts = [[1, Vector3(.12, .04, 0), Vector3(-.03, 0, -.4), _R, Vector3(0, 0, 90)], [1, Vector3(.12, .04, 0), Vector3(.03, 0, -.4), _R, Vector3(0, 0, 90)], [0, Vector3(.01, .01, .3), Vector3(0, 0, -.2), _W]]},
	{name = "Plastic Guitar", kind = "cone", rarity = 1, rate = .5, ammo = 0, dmg = 15, reach = 7.0, arc = .6, force = 4.0, pct = 6, beat = true, sound = "chord", special = "x3 on the beat (watch the +)", tip = "Five buttons. Expert mode. Your thumb remembers.",
		parts = [[0, Vector3(.4, .06, .35), Vector3(.05, 0, -.1), _R], [0, Vector3(.06, .04, .7), Vector3(0, .02, -.55), _B], [0, Vector3(.07, .02, .05), Vector3(0, .05, -.5), Color("3f9a55")], [0, Vector3(.07, .02, .05), Vector3(0, .05, -.6), _R], [0, Vector3(.07, .02, .05), Vector3(0, .05, -.7), Color("d9b52e")], [0, Vector3(.07, .02, .05), Vector3(0, .05, -.8), Color("3a62b8")]]},
	{name = "Groovy Saw", kind = "melee", rarity = 2, rate = .1, ammo = 0, dmg = 13, reach = 2.7, force = .4, pct = 1, arc = .7, sound = "chug", special = "Shreds anything close", tip = "Strapped on. You know the line.",
		parts = [[0, Vector3(.24, .2, .35), Vector3(0, 0, -.1), Color("b8602a")], [0, Vector3(.04, .14, .75), Vector3(0, 0, -.6), _S], [0, Vector3(.05, .03, .75), Vector3(0, .07, -.6), _B]]},
	{name = "Hairspray & Lighter", kind = "cone", rarity = 1, rate = .11, ammo = 1, ammo_every = 3, dmg = 4, reach = 7.0, arc = .85, force = .3, pct = 0, fx = BURN, sound = "water", special = "Sets slop on fire", tip = "Your mom said never. Your mom was not under siege.",
		parts = [[1, Vector3(.06, .35, 0), Vector3(0, 0, -.25), Color("c77ab0")], [1, Vector3(.03, .06, 0), Vector3(0, .2, -.25), _W], [0, Vector3(.05, .12, .03), Vector3(-.12, .05, -.4), Color("4aa0a0")], [2, Vector3(.04, .08, .04), Vector3(-.12, .15, -.4), Color("ffb13a")]]},
	{name = "Rebar Crossbow", rarity = 1, rate = 1.1, ammo = 3, dmg = 85, reach = 110.0, force = 9.0, pct = 8, sound = "swing", special = "Silent, heavy bolt", tip = "Standard issue for the unforeseen.",
		parts = [[0, Vector3(.08, .1, .8), Vector3(0, 0, -.25), _WOOD], [0, Vector3(.8, .04, .05), Vector3(0, .04, -.55), _S], [1, Vector3(.012, .8, 0), Vector3(0, .07, -.4), Color("d9602e"), Vector3(90, 0, 0)]]},
	{name = "Selfie Spear", kind = "gun", rate = .36, ammo = 0, dmg = 19, reach = 5.5, force = 5.0, pct = 7, sound = "swing", special = "Free. Long poke", tip = "Get everyone in frame. Then stab.",
		parts = [[1, Vector3(.015, 1.2, 0), Vector3(0, 0, -.5), _S, Vector3(90, 0, 0)], [0, Vector3(.1, .2, .02), Vector3(0, .05, -1.1), _B], [0, Vector3(.03, .12, .12), Vector3(0, 0, .1), Color("d97ab0")]]},
	{name = "Fidget Spinner", kind = "shot", rarity = 1, rate = .6, ammo = 0, dmg = 26, pct = 7, speed = 20.0, bounce = 12, pierce = true, life = 1.6, special = "Free. Bounces and pierces", tip = "It was a toy. Then a blade. Then a toy again.",
		parts = [[1, Vector3(.06, .04, 0), Vector3(0, 0, -.35), _S], [1, Vector3(.06, .035, 0), Vector3(0, 0, -.48), Color("3a62b8")], [1, Vector3(.06, .035, 0), Vector3(-.11, 0, -.28), Color("3a62b8")], [1, Vector3(.06, .035, 0), Vector3(.11, 0, -.28), Color("3a62b8")]]},
	{name = "Dislike Button", kind = "shot", rarity = 2, rate = .7, ammo = 3, dmg = 55, force = 13.0, pct = 25, speed = 24.0, size = 2.2, pierce = true, special = "Enormous knockback", tip = "They removed the counter. You brought it back.",
		parts = [[0, Vector3(.3, .22, .16), Vector3(0, .08, -.4), _W], [0, Vector3(.1, .26, .12), Vector3(-.04, -.12, -.4), _W], [0, Vector3(.12, .24, .2), Vector3(.2, .08, -.4), Color("3a62b8")]]},
	{name = "The APM Rig", kind = "apm", rarity = 3, rate = .4, ammo = 0, dmg = 13, reach = 45.0, sound = "clack", special = "Mash different keys to fire faster", tip = "A whole desktop strapped to your chest. 300 APM or go home.",
		parts = [[0, Vector3(.6, .42, .06), Vector3(-.25, .28, -.55), Color("cfc7ab")], [0, Vector3(.5, .33, .02), Vector3(-.25, .28, -.515), Color("2f6b5a")], [0, Vector3(.62, .05, .22), Vector3(-.25, 0, -.4), Color("bdb594")], [0, Vector3(.55, .03, .16), Vector3(-.25, .04, -.4), _W], [0, Vector3(.08, .05, .12), Vector3(.18, .01, -.4), _W]]},
	{name = "Fireball", kind = "shot", rarity = -1, dmg = 60, pct = 20, force = 9.0, speed = 20.0, pierce = true, size = 2.0, sound = "disc",
		parts = [[2, Vector3(.3, .3, .3), Vector3.ZERO, Color("6ac8ff")]]},
	{name = "Potato", kind = "shot", rarity = -1, rate = 1.5, dmg = 130, speed = 36.0, grav = 14.0, boom = 3.4, life = 6.0, size = 1.4, sound = "boom",
		parts = [[2, Vector3(.28, .24, .4), Vector3.ZERO, Color("a8803f")]]},
])

## slot gear: one per slot. add: stats while worn (see Player.stat).
static var GEAR: Array = _fill([
	{name = "Colander Helmet", slot = "head", add = {armor = 12}, tip = "Strains pasta and brain waves."},
	{name = "Tinfoil Hat", slot = "head", rarity = 1, add = {armor = 6, quiet = 15}, tip = "Your fort's Signal is 15 lower."},
	{name = "Miner's Headlamp", slot = "head", rarity = 1, add = {dig = 50, armor = 6}, tip = "+50% digging."},
	{name = "Flip-Up Shades", slot = "head", rarity = 2, add = {crit = 18}, tip = "+18% critical hits. Flip. Down."},
	{name = "Ninja Village Headband", slot = "head", rarity = 2, add = {melee = 30, speed = 8}, tip = "+30% melee. Arms back when running."},
	{name = "Master Chef's Hat", slot = "head", rarity = 3, add = {hp = 50, regen = 1.5, armor = 10}, tip = "He needs a kitchen."},
	{name = "Flannel of Comfort", slot = "body", add = {hp = 25}, tip = "+25 health. Smells like 1994."},
	{name = "Mall Ninja Vest", slot = "body", rarity = 1, add = {armor = 25}, tip = "Forty pockets. None useful."},
	{name = "Cardboard Mech Suit", slot = "body", rarity = 1, add = {armor = 35, speed = -10}, tip = "Somebody's best costume ever."},
	{name = "Embedded Player (240p)", slot = "body", rarity = 2, add = {shield = 50}, tip = "An old video player as armor. Absorbs 50, then buffers."},
	{name = "Championship Belt", slot = "body", rarity = 2, add = {melee = 25, knock = 40, hp = 20}, tip = "Hits launch much farther."},
	{name = "Powered Exo-Hoodie", slot = "body", rarity = 3, add = {armor = 25, shield = 40, gun = 20}, tip = "Finish the fight. Then take a nap."},
	{name = "Light-Up Sneakers", slot = "feet", add = {speed = 14}, tip = "Scientifically faster."},
	{name = "Moon Shoes", slot = "feet", rarity = 1, add = {jump = 45}, tip = "Ankles not included."},
	{name = "Steel-Toe Clogs", slot = "feet", rarity = 1, add = {armor = 14, dig = 20}, tip = "Sport mode engaged."},
	{name = "Wheelie Shoes", slot = "feet", rarity = 2, add = {speed = 28}, tip = "Banned from every mall."},
	{name = "Bottle Rocket Boots", slot = "feet", rarity = 3, add = {jumps = 2, speed = 10}, tip = "Two more jumps in midair."},
	{name = "Flip Phone", slot = "gadget", rarity = 1, act = "phone", cool = 70.0, tip = "F: call a friend for a supply drop. *snap*"},
	{name = "Boombox", slot = "gadget", rarity = 1, act = "boombox", cool = 28.0, tip = "F: stun everything within 9 m."},
	{name = "Grappling Plunger", slot = "gadget", rarity = 1, act = "plunger", cool = 3.0, tip = "F: pull yourself to where you aim."},
	{name = "Mining Charge", slot = "gadget", act = "charge", cool = 14.0, tip = "F: blow a big hole in the ground."},
	{name = "Family Pizza", slot = "gadget", act = "pizza", cool = 45.0, tip = "F: heal everyone within 10 m."},
	{name = "Be Kind Rewind", slot = "gadget", rarity = 2, act = "rewind", cool = 25.0, tip = "F: go back to where and how healthy you were 4 s ago."},
	{name = "Tech Deck", slot = "gadget", act = "skate", cool = 6.0, tip = "F: burst forward."},
	{name = "Summoning Card", slot = "gadget", rarity = 3, act = "dragon", cool = 60.0, tip = "F: a cardboard dragon burns everything ahead of you."},
])

## Knick-knacks stack forever. This is where strange runs come from.
static var KNACKS: Array = _fill([
	{name = "Sour Candy", add = {rate = 9}, tip = "+9% attack speed"},
	{name = "Energy Drink", add = {speed = 6}, tip = "+6% move speed"},
	{name = "AA Batteries", add = {gun = 11}, tip = "+11% ranged damage"},
	{name = "Slap Bracelet", add = {melee = 13}, tip = "+13% melee damage"},
	{name = "Bubble Wrap", add = {armor = 7}, tip = "+7 armor"},
	{name = "Jawbreaker", add = {hp = 14}, tip = "+14 max health"},
	{name = "Loyalty Card", add = {forage = 20}, tip = "+20% supplies foraged"},
	{name = "Gel Insoles", add = {jump = 12}, tip = "+12% jump height"},
	{name = "Grip Tape", add = {dig = 18}, tip = "+18% digging"},
	{name = "Foil Trading Card", rarity = 1, add = {crit = 8}, tip = "+8% critical hits (double damage)"},
	{name = "Mixtape", rarity = 1, add = {leech = 2}, tip = "Kills heal 2"},
	{name = "Virtual Pet", rarity = 1, add = {regen = .7}, tip = "Regenerate. Please remember to feed it."},
	{name = "Fanny Pack", rarity = 1, add = {thrift = 13}, tip = "13% chance to not use ammo"},
	{name = "Duct Tape", rarity = 1, add = {cheap = 12}, tip = "12% chance to build for free"},
	{name = "Pog Slammer", rarity = 1, add = {knock = 20}, tip = "+20% knockback"},
	{name = "Lucky Penny", rarity = 1, add = {luck = 12}, tip = "Better loot for everyone"},
	{name = "Party Popper", rarity = 2, add = {pop = 9}, tip = "9% chance for hits to explode"},
	{name = "Plasma Marble", rarity = 2, add = {zap = 12}, tip = "12% chance for hits to chain lightning"},
	{name = "Hot Sauce Packet", rarity = 2, add = {ignite = 15}, tip = "15% chance for hits to set fire"},
	{name = "Frozen Burrito", rarity = 2, add = {chill = 15}, tip = "15% chance for hits to slow"},
	{name = "Holographic Dragon Card", rarity = 3, add = {crit = 15, gun = 20, melee = 20}, tip = "Worth more than your car. Boosts everything."},
	{name = "Mint-in-Box Figure", rarity = 3, add = {hp = 40, armor = 20}, tip = "You took it out of the box."},
	{name = "Developer Console", rarity = 3, add = {rate = 30, thrift = 30}, tip = "sv_cheats 1"},
])

const BAG := 6


static func _fill(list: Array) -> Array:
	const BASE := {kind = "gun", rarity = 0, rate = .3, ammo = 1, ammo_every = 1, dmg = 10, hits = 1, reach = 60.0, force = 3.0, pct = 3,
		spread = 0.0, arc = .5, fx = 0, sound = "pistol", special = "", tip = "", smash = false, slam = false, lunge = 0.0, beat = false,
		pierce = false, speed = 0.0, grav = 0.0, bounce = 0, boom = 0.0, life = 3.0, size = 1.0, every_boom = 0, parts = [], add = {}}
	for d: Dictionary in list:
		d.merge(BASE)
	return list


static func table(category: int) -> Array:
	match category:
		WEAPON: return WEAPONS
		WEAR: return GEAR
		KNACK: return KNACKS
	return Builds.LIST


@warning_ignore("integer_division")
static func info(code: int) -> Dictionary:
	return table(code / 1000)[code % 1000]


static func describe(code: int) -> String:
	var i := info(code)
	@warning_ignore("integer_division")
	var label: String = ["", "weapon", "gear", "knick-knack", "BLUEPRINT"][code / 1000]
	return "%s  (%s %s)\n%s" % [i.name, RARITY[i.rarity], label, i.tip]


## Rolls one item. known: blueprints the team already has. luck shifts the odds upward.
static func roll(crate_rarity: int, luck: float, known: Array) -> int:
	var r := crate_rarity
	if randf() < .1 + luck * .01:
		r = mini(r + 1, 3)
	var x := randf()
	var category := WEAPON if x < .27 else (WEAR if x < .47 else (KNACK if x < .75 else PLAN))
	for tries: int in [r, r - 1, r - 2, 0, 1, 2]:
		var pool: Array = []
		var t := table(category)
		for i in t.size():
			if t[i].rarity == tries and not (category == PLAN and i in known) and not (category == WEAPON and i < BOOMSTICK) and Unlocks.open(category * 1000 + i):
				pool.append(category * 1000 + i)
		if not pool.is_empty():
			return pool.pick_random()
	return KNACK * 1000 + randi_range(0, 8)


static func crate_rarity(luck: float) -> int:
	var x := randf() * 100 - luck * .25
	return 3 if x < 3 else (2 if x < 16 else (1 if x < 46 else 0))


static func dps(w: Dictionary) -> int:
	return roundi(w.dmg * w.hits / w.rate)


static func cost_text(cost: Dictionary) -> String:
	var s := PackedStringArray()
	for k: String in cost:
		s.append("%d %s" % [cost[k], k])
	return ", ".join(s)
