# Content list

Everything in the game right now. **Generated from the game's data, so don't edit it by hand:** your changes would be overwritten. New ideas go in [IDEAS.md](IDEAS.md).

Use the IDs when suggesting things, like "a W13 that freezes" or "E5 should fear B30". Add new entries at the end of a table in the code so existing IDs keep their meaning.

| Section | Count | Data lives in |
|---|---|---|
| [Weapons](#weapons) | 33 | `scripts/items.gd` |
| [Gear](#gear) | 25 | `scripts/items.gd` |
| [Knick-knacks](#knick-knacks) | 23 | `scripts/items.gd` |
| [Buildables](#buildables) | 76 | `scripts/builds.gd` |
| [Tower upgrades](#tower-upgrades) | 25 | `scripts/stacks.gd` |
| [Enemies](#enemies) | 34 | `scripts/foes.gd` |
| [Wave themes](#wave-themes) | 18 | `scripts/foes.gd` |
| [Run modifiers](#run-modifiers) | 6 | `scripts/foes.gd` |
| [Unlocks](#unlocks) | 12 | `scripts/unlocks.gd` |
| [Roaming bands](#roaming-bands) | 9 | `scripts/foes.gd` |
| [Places](#places) | 29 | `scripts/architect.gd` |

## Weapons

You start with W0, W1 and W2 and carry up to 6. Damage/s assumes every hit lands. *Locked* ones must be unlocked first.

| ID | Name | Rarity | Type | Damage/s | Range | Ammo | What's special | Flavor |
|---|---|---|---|---|---|---|---|---|
| W0 | **Blocky Pickaxe** | Starter | Tool | 50 | 3.0 m | free | Chops, demolishes, and chips away at rock | Not for dirt: that takes a shovel. Aim for the glowing weak spot. |
| W1 | **The Port One** | Starter | Melee | 35 | 3.3 m | free | 3rd hit smashes x2 | Hits raise their %. Every third hit smashes. Ctrl in the air: wavedash |
| W2 | **Overqualified Pistol** | Starter | Gun | 85 | 90.0 m | 1 per shot | Pinpoint accuracy. 12-round magazine | Press R to reload from reserve ammo. |
| W3 | **Boomstick '93** | Uncommon | Gun | 124 | 28.0 m | 3 per shot | Wide spread. Two shells before reload | Press R to reload. Each shell takes 3 reserve ammo. |
| W4 | **Free Trial Launcher** | Uncommon | Projectile | 76 | flies | 2 per shot | Pierces, bounces 5 times | 1000 free hours of ricochet. |
| W5 | **Fight Stick** | Common | Melee | 45 | 3.0 m | free | Tap S, then W + click: fireball | Down, forward, punch. Muscle memory never dies. |
| W6 | **Folding Chair** | Common | Melee | 51 | 3.2 m | free | x3 while falling. Stuns | BY GAWD. Jump off something first. |
| W7 | **Energy Sword-ish** | Legendary, *locked* | Melee | 173 | 3.6 m | free | Lunges 8 m to a target | Bzzzt. Bzzzt. The lobby goes quiet. |
| W8 | **Believe-It Kunai** | Uncommon | Projectile | 90 | flies | free | Free. Every 3rd throw explodes | Comes with paper bombs and a tragic backstory. |
| W9 | **Dial-Up Screamer** | Rare | Cone | 24 | 13.0 m | 3 per shot | Sonic cone. Stuns crowds | SKREEEEE-ba-dong-ba-dong. Nobody can use the phone. |
| W10 | **Model Ehm** | Uncommon | Melee | 57 | 3.4 m | free | Very wide swing | Two kilos of 1986. It has outlived three empires. |
| W11 | **Nokiyeah 3310** | Common | Projectile | 88 | flies | 3 per shot | Bouncing grenade | The phone is fine. The ground is not. |
| W12 | **Super Soak'd 2000** | Common | Cone | 30 | 12.0 m | 1 per 4 shots | Slows slop | Electronics hate this one weird trick. |
| W13 | **Rocket Lawnchair** | Rare | Projectile | 95 | flies | 6 per shot | Splash. Rocket jump | Aim down. Jump. Shoot. Regret nothing. |
| W14 | **Rail Gunn'r** | Rare | Gun | 100 | 120.0 m | 5 per shot | Pierces everything | Ping sold separately. |
| W15 | **Nail Biter** | Uncommon | Gun | 106 | 45.0 m | 1 per 2 shots | Very fast | Borrowed from a medieval-industrial nightmare. |
| W16 | **BFG 9001** | Legendary, *locked* | Projectile | 145 | flies | 25 per shot | Clears a whole breach | It's over nine thousand. Big Friendly Gadget. |
| W17 | **Walk-the-Dog Yo-Yo** | Common | Gun | 48 | 8.0 m | free | Free. Pierces out to 8 m | Around the world. Through the horde. |
| W18 | **Plastic Guitar** | Uncommon, *locked* | Cone | 30 | 7.0 m | free | x3 on the beat (watch the +) | Five buttons. Expert mode. Your thumb remembers. |
| W19 | **Groovy Saw** | Rare, *locked* | Melee | 130 | 2.7 m | free | Shreds anything close | Strapped on. You know the line. |
| W20 | **Hairspray & Lighter** | Uncommon | Cone | 36 | 7.0 m | 1 per 3 shots | Sets slop on fire | Your mom said never. Your mom was not under siege. |
| W21 | **Rebar Crossbow** | Uncommon | Gun | 77 | 110.0 m | 3 per shot | Silent, heavy bolt | Standard issue for the unforeseen. |
| W22 | **Selfie Spear** | Common | Gun | 53 | 5.5 m | free | Free. Long poke | Get everyone in frame. Then stab. |
| W23 | **Fidget Spinner** | Uncommon | Projectile | 43 | flies | free | Free. Bounces and pierces | It was a toy. Then a blade. Then a toy again. |
| W24 | **Dislike Button** | Rare, *locked* | Projectile | 79 | flies | 3 per shot | Enormous knockback | They removed the counter. You brought it back. |
| W25 | **The APM Rig** | Legendary, *locked* | Gun | 33 | 45.0 m | free | Mash different keys to fire faster | A whole desktop strapped to your chest. 300 APM or go home. |
| W28 | **Manual Typewriter** | Uncommon | Gun | 100 | 50.0 m | 1 per 3 shots | Every 18th key: DING! The carriage clears the front row | No undo. No autocomplete. No mercy. |
| W29 | **Belt-Drive Turntable** | Uncommon | Projectile | 65 | flies | 2 per shot | Records skip to 4 more targets | It just sounds warmer. Especially on impact. |
| W30 | **Insta-Snap Camera** | Uncommon | Cone | 6 | 15.0 m | 1 per shot | Flash stuns. R: fire a photo of everyone you caught | Say cheese. Then shake it. |
| W31 | **Tote Bag of Holding Forth** | Common | Melee | 55 | 3.3 m | free | Very fast. +60% for each box of books on your back | Free with a subscription. Swings like nunchucks. Full of hardbacks. |
| W32 | **Library Card** | Rare | Projectile | 162 | flies | 4 per shot | Slashes a hole into the Stacks. Books come out, fast | Every library is the same library, if you swipe hard enough. Ook. |
| W33 | **Vape** | Common | Taunt | 0 | 32.0 m | free | All slop in a long cone slows down and comes for you, for 4 seconds | Blue razz. You look like such a douche that they forget about the books. |
| W35 | **Grandpa's Shovel** | Common | Tool | 42 | 3.2 m | free | The only way to dig dirt and sand. Hard work | He dug three ponds with it. Nobody asked for a pond. |

## Gear

One per slot.

| ID | Name | Slot | Rarity | Effect | Flavor |
|---|---|---|---|---|---|
| G0 | **Colander Helmet** | Head | Common | +12 armor | Strains pasta and brain waves. |
| G1 | **Tinfoil Hat** | Head | Uncommon | +6 armor, +15 quieter Signal | Your fort's Signal is 15 lower. |
| G2 | **Miner's Headlamp** | Head | Uncommon | +50% digging, +6 armor | +50% digging. |
| G3 | **Flip-Up Shades** | Head | Rare | +18% critical chance | +18% critical hits. Flip. Down. |
| G4 | **Ninja Village Headband** | Head | Rare | +30% melee damage, +8% move speed | +30% melee. Arms back when running. |
| G5 | **Master Chef's Hat** | Head | Legendary, *locked* | +50 max health, +1.5 health/s, +10 armor | He needs a kitchen. |
| G6 | **Flannel of Comfort** | Body | Common | +25 max health | +25 health. Smells like 1994. |
| G7 | **Mall Ninja Vest** | Body | Uncommon | +25 armor | Forty pockets. None useful. |
| G8 | **Cardboard Mech Suit** | Body | Uncommon | +35 armor, -10% move speed | Somebody's best costume ever. |
| G9 | **Embedded Player (240p)** | Body | Rare | +50 shield | An old video player as armor. Absorbs 50, then buffers. |
| G10 | **Championship Belt** | Body | Rare | +25% melee damage, +40% knockback, +20 max health | Hits launch much farther. |
| G11 | **Powered Exo-Hoodie** | Body | Legendary, *locked* | +25 armor, +40 shield, +20% ranged damage | Finish the fight. Then take a nap. |
| G12 | **Light-Up Sneakers** | Feet | Common | +14% move speed | Scientifically faster. |
| G13 | **Moon Shoes** | Feet | Uncommon | +45% jump height | Ankles not included. |
| G14 | **Steel-Toe Clogs** | Feet | Uncommon | +14 armor, +20% digging | Sport mode engaged. |
| G15 | **Wheelie Shoes** | Feet | Rare | +28% move speed | Banned from every mall. |
| G16 | **Bottle Rocket Boots** | Feet | Legendary, *locked* | +2 extra jumps, +10% move speed | Two more jumps in midair. |
| G17 | **Flip Phone** | Gadget (F key) | Uncommon | 70 s cooldown | F: call a friend for a supply drop. *snap* |
| G18 | **Boombox** | Gadget (F key) | Uncommon | 28 s cooldown | F: stun everything within 9 m. |
| G19 | **Grappling Plunger** | Gadget (F key) | Uncommon | 3 s cooldown | F: pull yourself to where you aim. |
| G20 | **Mining Charge** | Gadget (F key) | Common | 14 s cooldown | F: blow a big hole in the ground. |
| G21 | **Family Pizza** | Gadget (F key) | Common | 45 s cooldown | F: heal everyone within 10 m. |
| G22 | **Be Kind Rewind** | Gadget (F key) | Rare | 25 s cooldown | F: go back to where and how healthy you were 4 s ago. |
| G23 | **Tech Deck** | Gadget (F key) | Common | 6 s cooldown | F: burst forward. |
| G24 | **Summoning Card** | Gadget (F key) | Legendary, *locked* | 60 s cooldown | F: a cardboard dragon burns everything ahead of you. |

## Knick-knacks

Small bonuses that stack without limit.

| ID | Name | Rarity | Effect | In-game text |
|---|---|---|---|---|
| K0 | **Sour Candy** | Common | +9% attack speed | +9% attack speed |
| K1 | **Energy Drink** | Common | +6% move speed | +6% move speed |
| K2 | **AA Batteries** | Common | +11% ranged damage | +11% ranged damage |
| K3 | **Slap Bracelet** | Common | +13% melee damage | +13% melee damage |
| K4 | **Bubble Wrap** | Common | +7 armor | +7 armor |
| K5 | **Jawbreaker** | Common | +14 max health | +14 max health |
| K6 | **Loyalty Card** | Common | +20% foraging | +20% supplies foraged |
| K7 | **Gel Insoles** | Common | +12% jump height | +12% jump height |
| K8 | **Grip Tape** | Common | +18% digging | +18% digging |
| K9 | **Foil Trading Card** | Uncommon | +8% critical chance | +8% critical hits (double damage) |
| K10 | **Mixtape** | Uncommon | +2 health per kill | Kills heal 2 |
| K11 | **Virtual Pet** | Uncommon | +0.7 health/s | Regenerate. Please remember to feed it. |
| K12 | **Fanny Pack** | Uncommon | +13% chance of free ammo | 13% chance to not use ammo |
| K13 | **Duct Tape** | Uncommon | +12% chance of free building | 12% chance to build for free |
| K14 | **Pog Slammer** | Uncommon | +20% knockback | +20% knockback |
| K15 | **Lucky Penny** | Uncommon | +12 luck | Better loot for everyone |
| K16 | **Party Popper** | Rare | +9% chance to explode | 9% chance for hits to explode |
| K17 | **Plasma Marble** | Rare | +12% chance to chain lightning | 12% chance for hits to chain lightning |
| K18 | **Hot Sauce Packet** | Rare | +15% chance to burn | 15% chance for hits to set fire |
| K19 | **Frozen Burrito** | Rare | +15% chance to slow | 15% chance for hits to slow |
| K20 | **Holographic Dragon Card** | Legendary, *locked* | +15% critical chance, +20% ranged damage, +20% melee damage | Worth more than your car. Boosts everything. |
| K21 | **Mint-in-Box Figure** | Legendary | +40 max health, +20 armor | You took it out of the box. |
| K22 | **Developer Console** | Legendary, *locked* | +30% attack speed, +30% chance of free ammo | sv_cheats 1 |

## Buildables

*Starter* ones are known from the beginning. The rest are learned from blueprints each run, except *Found* ones: you come across the machine itself out in the world, carry it home and place it. Guns that take ammo start partly loaded; refill them with E or an Ammo Pile. Machines that shoot or make power can be improved three times with the wrench (F).

| ID | Name | Found | Cost | Health | Power use | Ammo it holds | Signal | What it does |
|---|---|---|---|---|---|---|---|---|
| B0 | **Barricade Wall** | Starter | 6 wood | 80 | - | - | - | Old planks and doors. F upgrades it. Corners join up by themselves |
| B1 | **Brick Upgrade** | Starter | 1 stone a square | 250 | - | - | - | F with the wrench turns scrappy pieces into brick. Heavy, and it snaps if it sticks out |
| B2 | **Dirt Mound** | Starter | 3 dirt | - | - | - | - | Piles up real ground. Make ramps and ramparts, or refill a trench |
| B3 | **Ladder** | Starter | 2 wood | 40 | - | - | - | Hold W to climb. Stacks |
| B4 | **Car Door Upgrade** | Common | 2 scrap a square | 520 | - | - | - | F turns brick into car doors on a steel frame. Lighter than brick and holds together far better |
| B5 | **Firewall Upgrade** | Uncommon | 2 stone, 2 scrap a square | 700 | - | - | - | F turns car doors into firewall. Very tough, very heavy, and burns slop that attacks it |
| B6 | **CAPTCHA Gate** | Uncommon | 2 wood, 2 scrap | 280 | - | - | - | Humans walk through. Bots have to break it |
| B7 | **Boing Pad** | Common | 4 scrap | 120 | - | - | - | Launches you. Launches them, too |
| B8 | **Loose Bricks** | Starter | 1 scrap | 60 | - | - | - | Floor trap. Little plastic bricks, barefoot slop |
| B9 | **Sweeper Mine** | Starter | 3 scrap | 10 | - | - | - | One big bang. Bots always click the wrong square |
| B10 | **Mouse Glue** | Common | 1 scrap, 1 dirt | 60 | - | - | - | Slows slop to a crawl. Pairs well with everything |
| B11 | **Banana Peel** | Common | 1 wood | 10 | - | - | - | Slips and stuns. A classic of kart warfare |
| B12 | **Lava Lamp Spill** | Uncommon | 4 stone, 4 fuel | 300 | - | - | - | Pour it in a trench. Hum the block-game music |
| B13 | **Shock Floor** | Uncommon | 5 scrap | 120 | 3 | - | - | Zaps and stuns. 3 power |
| B14 | **Demolition Charge** | Common | 3 scrap, 3 fuel | 10 | - | - | - | 3 seconds, then a crater. Instant trench |
| B15 | **Gas Generator** | Starter | 12 scrap | 180 | - | - | +18 | +20 power. LOUD. Draws walkers |
| B16 | **Car Battery** | Starter | 6 scrap | 120 | - | - | - | Stores spare power, silently |
| B17 | **Garden Solar Panel** | Common | 9 scrap | 60 | - | - | - | +7 power by day. Silent. Pair with batteries |
| B18 | **Exercise Bike** | Common | 6 scrap | 120 | - | - | - | Hold E to pedal: +12 power. Silent, sweaty |
| B19 | **Borrowed Reactor** | Legendary | 40 scrap, 20 stone | 300 | - | - | +40 | +90 power. VERY loud. Do not let them break it |
| B20 | **Stolen GPU Rack** | Rare | 18 scrap | 120 | 14 | - | +12 | 14 power. All turrets +50% damage. They can smell it |
| B21 | **Flash-Era Sentry** | Starter | 14 scrap | 200 | 1 | 120 | - | 1 power and ammo. Reliable bullets. Top it up with E, or keep an Ammo Pile near it |
| B22 | **Tennis Ball Machine** | Common | 9 scrap | 160 | 3 | - | - | 3 power. Knocks slop off walls and into trenches |
| B23 | **Plasma Globe** | Rare | 18 scrap, 5 stone | 140 | 9 | - | - | 9 power. Lightning jumps between 5 targets |
| B24 | **CRT Cannon** | Rare | 22 scrap, 8 wood | 260 | 8 | - | - | 8 power. Lobs 90 lb televisions |
| B25 | **Tiki Flame Jet** | Uncommon | 8 scrap, 4 wood | 150 | - | - | - | No power, but sips fuel. Burns a crowd |
| B26 | **Lawn Sprinkler** | Common | 5 scrap | 80 | 2 | - | - | 2 power. Slows slop nearby |
| B27 | **Lecture Laser** | Rare | 20 scrap | 120 | 18 | - | - | 18 power, no ammo. Slow, huge range. Hunts siege engines |
| B28 | **Gas Station Microwave** | Common | 10 scrap | 160 | 7 | - | - | 7 power. Cooks everything within 5 m, through walls |
| B29 | **Disco Ball** | Uncommon | 10 scrap | 80 | 4 | - | - | 4 power. Everyone nearby has to dance |
| B30 | **Potato Cannon** | Starter | 8 scrap, 4 wood | 220 | - | - | - | E to man it, then aim and click. Long range. Each shot uses 1 stone |
| B31 | **Patio Trebuchet** | Uncommon | 14 wood, 8 scrap | 240 | - | - | - | No power. Lobs 1 stone at siege works up to 48 m away, over walls |
| B32 | **Work Light** | Starter | 2 scrap | 50 | 2 | - | - | 2 power. See what is coming |
| B33 | **Jukebox** | Uncommon | 10 scrap, 6 wood | 200 | 4 | - | - | 4 power. Players nearby attack 25% faster |
| B34 | **Medic Vending Machine** | Uncommon | 14 scrap | 260 | 5 | - | - | 5 power. Heals players standing near it |
| B35 | **Ammo Press** | Common | 12 scrap | 160 | 4 | - | - | 4 power. Turns scrap into ammo: straight into an Ammo Pile within 12 m, or else into tins |
| B36 | **Decoy Box** | Common | 6 wood, 2 scrap | 500 | - | - | - | Walkers think it is the real one |
| B37 | **Signal Jammer** | Rare | 16 scrap | 120 | 6 | - | - | 6 power. Lowers Signal by 22 |
| B38 | **Ham Radio** | Common | 5 scrap | 80 | 1 | - | - | 1 power. Reveals the next wave's theme early |
| B39 | **Vuvuzela** | Common | 6 scrap | 100 | - | - | - | E sounds the charge: 15 seconds of speed, toughness and heavy melee for the whole team |
| B40 | **Community Garden** | Common | 3 wood, 4 dirt | 140 | - | - | - | Trap. Vines entangle everything within 3 m. Re-grows in 6 seconds. The tomatoes heal you |
| B41 | **Firing Slit Wall** | Starter | 6 wood | 68 | - | - | - | Shoot out through the gap |
| B42 | **Ramp** | Starter | 6 wood | 72 | - | - | - | Two wide, two high. Slop can use it too |
| B43 | **Stairs** | Starter | 3 wood | 72 | - | - | - | Up two metres. Aim at the top step to keep climbing |
| B44 | **Scaffold** | Starter | 6 wood | 72 | - | - | - | A standing platform, one metre up. Put it behind a wall |
| B45 | **Floor** | Starter | 6 wood | 56 | - | - | - | Hangs off walls, pillars and beams, level with their tops. Build the next storey on it |
| B46 | **Pillar** | Starter | 3 wood | 140 | - | - | - | Carries a lot of weight. Wood first, then F for steel |
| B47 | **Beam** | Starter | 4 wood | 140 | - | - | - | Joins pillars and walls into a skeleton, and reaches much farther than floor. F for steel |
| B48 | **Welding Torch** | Starter | 1 scrap | - | - | - | - | Welds a piece to everything it touches, so it can reach much farther. Shows strain from green to red |
| B49 | **Bollards** | Starter | 3 scrap | 500 | - | - | - | Stops siege towers in their tracks. You and small slop slip between |
| B50 | **Tank Trap** | Starter | 5 scrap | 900 | - | - | - | Welded beams. Siege engines have to grind through it |
| B51 | **Concrete Barricade** | Starter | 6 stone | 420 | - | - | - | Low cover borrowed from a motorway. Shoot over it |
| B52 | **Sandbags** | Starter | 6 dirt | 170 | - | - | - | Low cover made of what you dug up |
| B53 | **Concrete Upgrade** | Uncommon | 4 stone, 1 scrap a square | 1300 | - | - | - | F pours concrete. The toughest wall there is, and it carries a whole storey. So heavy that it needs a real foundation |
| B54 | **Half Wall** | Starter | 3 wood | 48 | - | - | - | Waist high. Battlements, balconies and windows. Shoot over it |
| B55 | **Saloon Doors** | Starter | 4 wood | 110 | - | - | - | You walk through. Slop has to chew through |
| B56 | **Roof** | Starter | 3 wood | 70 | - | - | - | Slopes up, away from you. Light enough to span a room. Rests on walls or hangs between gables |
| B57 | **Garden Shed** | Starter | 59 wood | 100 | - | - | - | A whole room in one go: walls, a doorway, a floor on top. Needs level ground. Stack another storey on it |
| B58 | **Power Pole** | Starter | 3 wood, 1 scrap | 90 | - | - | - | Carries power up to 24 m to the next pole, and to machines within 11 m. Slop knows what happens when one falls |
| B59 | **Ammo Pile** | Starter | 8 scrap, 4 wood | 160 | - | - | - | Keeps guns within 12 m loaded. E: 20 of your ammo and 2 scrap become 50 for the pile |
| B60 | **Backyard Windmill** | Common | 10 wood, 8 scrap | 110 | - | - | - | +9 power, silent, day and night. Up to twice that on high ground |
| B61 | **Steam Engine** | Uncommon | 24 scrap, 12 stone | 320 | - | - | +14 | +38 power from wood: 1 every 3 seconds from your supplies. E starts and stops it. Loud |
| B62 | **Ma Deuce-ish** | Common | 22 scrap | 220 | 1 | 300 | - | 1 power and a lot of ammo. Ten rounds a second. Keep an Ammo Pile next to it |
| B63 | **Heavy Bolt-Thrower** | Uncommon | 30 scrap, 6 stone | 300 | 2 | 40 | - | 2 power and 1 ammo a shot. Slow explosive rounds for big targets. For the Emperor of a small shed |
| B64 | **Plasma Turret** | Rare | 32 scrap | 200 | 24 | - | - | 24 power, no ammo. Burning splashes, twice a second |
| B65 | **Museum Tesla Coil** | Found, Legendary | - | 220 | 40 | - | - | 40 power. Every 2 seconds, lightning through up to 9 of them |
| B66 | **Wi-Fi Router** | Found, Common | - | 60 | 4 | - | - | 4 power. Turrets within 12 m share targets: they turn twice as fast and fire 15% faster |
| B67 | **Firewall Appliance** | Found, Uncommon | - | 240 | 10 | - | - | 10 power. Inspects everything within 10 m: slop is slowed, cloaks fail, and hackers cannot touch your machines |
| B68 | **Mini Fridge** | Found, Common | - | 120 | 5 | - | - | 5 power. A cold one (a medkit) every 40 seconds, up to three |
| B69 | **Satellite Dish** | Found, Uncommon | - | 110 | 6 | - | - | 6 power. Shows every band, straggler and rack within 200 m on your map |
| B70 | **Bug Zapper** | Found, Common | - | 80 | 4 | - | - | 4 power. Anything that flies within 10 m gets fried |
| B71 | **Bubble Projector** | Found, Rare | - | 300 | 30 | - | - | 30 power. Everything you built within 11 m takes half the damage |
| B72 | **Coin Rig** | Found, Uncommon | - | 120 | 20 | - | +8 | 20 power. Turns electricity into money, and money into 3 scrap every 10 seconds. You know what you have done |
| B73 | **Photocopier** | Found, Uncommon | - | 200 | 12 | - | - | 12 power. Copies whatever supply you have least of, a little at a time |
| B74 | **Espresso Machine** | Found, Uncommon | - | 130 | 7 | - | - | 7 power. Stand within 4 m for a moment: 30 seconds of moving 25% faster |
| B75 | **Old Rope** | On tall buildings | - | 40 | - | - | - | Look down and hold W to rappel. Look up to climb, slowly |

## Tower upgrades

Built at the book tower, for the whole team and for one run. They only work while the tower has fuel. *The pile must hold* things are never used up. Lit, the tower itself adds 3 Signal and gives 8 power.

| ID | Name | Tree | Needs first | The pile must hold | Cost | Signal | What it does |
|---|---|---|---|---|---|---|---|
| U0 | **Second Boiler** | Boiler Room | - | - | 14 scrap, 10 stone | +3 | +8 power. |
| U1 | **Woodpile** | Boiler Room | U0 | 1 vacuum tube | 20 wood, 8 scrap | - | When the fuel runs out, it burns wood from your supplies. |
| U2 | **Extension Cords** | Boiler Room | U0 | 1 vacuum tube | 12 scrap | - | Powers machines up to 18 m away instead of 9. |
| U3 | **Heat Pump** | Boiler Room | U1 | 3 vacuum tubes, 1 RAM | 15 scrap, 10 stone | - | Burns half as much. |
| U4 | **Basement Turbine** | Boiler Room | U2 | 2 graphics cards, 2 hard drives | 40 scrap, 20 stone | +10 | +30 power. The neighbors will hear it. |
| U5 | **Packing Tape** | Front Desk | - | - | 10 wood, 8 scrap | - | Slop needs more than twice as long to pull a box loose. |
| U6 | **Overdue Fees** | Front Desk | U5 | 12 boxes of books | 12 scrap | - | Thieves carrying a box run 30% slower. |
| U7 | **Static Carpet** | Front Desk | U5 | 2 vacuum tubes | 14 scrap | +3 | Zaps slop within 5 m of the tower. |
| U8 | **Interlibrary Loan** | Front Desk | U6 | 16 boxes of books, 1 expert | 20 wood, 10 scrap | - | One lost box comes back after every wave. |
| U9 | **Hardcover Edition** | Front Desk | U7 | 14 boxes of books, 2 pieces of art | 30 stone, 10 scrap | - | Explosions cannot knock boxes loose, and half of what bosses grab slips away. |
| U10 | **Labeled Pegboard** | Tool Library | - | - | 12 wood, 8 scrap | - | Every hammer blow counts double. |
| U11 | **Lost and Found** | Tool Library | U10 | 1 hard drive | 15 scrap | - | Supplies you pick up give 30% more. |
| U12 | **Night Janitor** | Tool Library | U10 | 1 expert | 12 scrap, 10 wood | - | Damage within 16 m of the tower slowly mends itself. |
| U13 | **Fetch Bot** | Tool Library | U11 | 4 RAM, 1 graphics card | 25 scrap | +3 | Brings in rocks, scrap and fuel lying within 45 m. An AI that does the chores so you can do the art. |
| U14 | **Reference Section** | Tool Library | U12 | 18 boxes of books, 2 hard drives | 20 wood, 10 scrap | - | Learn a blueprint now, and another after every wave while it is lit. |
| U15 | **Cocoa Machine** | Break Room | - | - | 10 wood, 10 scrap | - | Heals players within 9 m of the tower. |
| U16 | **Extra Life** | Break Room | U15 | 1 piece of art | 5 wood, 10 scrap | - | Back on your feet in 2 seconds instead of 4. |
| U17 | **Good Shoes** | Break Room | U15 | 1 RAM | 15 wood | - | Everyone moves 12% faster. |
| U18 | **Group Insurance** | Break Room | U16 | 2 experts | 20 scrap | - | +40 max health for everyone. Dental not included. |
| U19 | **Book Club** | Break Room | U17 | 15 boxes of books, 3 pieces of art | 20 wood, 10 scrap | +3 | Everyone deals 25% more damage. |
| U20 | **Spam Filter** | Machine Room | - | 1 RAM | 8 scrap | - | Shows the next wave straight away. |
| U21 | **Overclocking** | Machine Room | U20 | 3 RAM | 15 scrap | +4 | Turrets fire 30% faster. |
| U22 | **Poison Pill** | Machine Room | U20 | 3 hard drives | 15 scrap | - | Feeds the AI your old forum posts. The Singularity climbs 20% slower. |
| U23 | **Aim Assist** | Machine Room | U21 | 4 RAM, 2 graphics cards | 20 scrap | +8 | Turrets do 50% more damage. |
| U24 | **Kill Switch** | Machine Room | U22 | 3 hard drives, 4 graphics cards | 30 scrap | +6 | When a box is grabbed, all slop within 20 m crashes for 4 seconds. Once every 90 seconds. |

## Enemies

Base stats; they grow with the Singularity. *Cost* is how much of a wave's budget one takes. *Goes for* is its first choice. *Notices you* is roughly how close you can get before it may come after you instead; hurting it makes it angrier.

| ID | Name | Health | Speed | Damage to you | Damage to walls | Cost | Goes for | Notices you | Steals books | Behavior and counter |
|---|---|---|---|---|---|---|---|---|---|---|
| E0 | **Sloplings** | 45 | 4.2 | 8 | 14 | 1.0 | Books | 9 m | yes | They break the weakest wall on their route, so leave one on purpose and guard it. |
| E1 | **Ladder Climbers** | 60 | 3.6 | 8 | 14 | 1.5 | Books | 7 m | yes | Straight over your walls, unless they are Firewalls. Knock them off with tennis balls. |
| E2 | **Delivery Cherubs** | 35 | 5.0 | 8 | 14 | 1.5 | Books | 7 m | yes | They fly. Shoot them down or build a roof. |
| E3 | **Burn-Rate Startups** | 55 | 5.4 | 8 | 14 | 2 | Books | 8 m | no | These unicorns explode against walls. Trenches and mines stop them early. |
| E4 | **The Hyperscaler** | 4200 | 1.1 | - | - | - | Books (boss) | - | no | It crushes straight through everything. Shoot it with all you have before it reaches the books. |
| E5 | **Thought Leaders** | 70 | 3.0 | 8 | 14 | 2 | Players | 22 m | no | They throw motivational posts from a distance. Fight behind cover. |
| E6 | **Scam Callers** | 60 | 6.2 | 4 | 14 | 2 | Players | 40 m | yes | They steal your scrap and run. Catch them to get it back. |
| E7 | **Slop Apps** | 130 | 3.0 | 10 | 26 | 3 | Books | 10 m | yes | Each bursts into three Free Trials. Splash damage helps. |
| E8 | **Free Trials** | 20 | 6.0 | 4 | 6 | 0.5 | Books | 12 m | yes | Cancel anytime. You cannot. |
| E9 | **Deepfakes** | 90 | 6.4 | 22 | 14 | 3 | Players | 60 m | yes | They look like a player. Real friends do not run straight at you. |
| E10 | **Data Miners** | 80 | 3.4 | 8 | 24 | 2.5 | Books | 5 m | yes | They tunnel under walls and pop up beside the books. Solid floors force them up early. |
| E11 | **RSA Breakers** | 700 | 2.0 | 30 | 150 | 10 | Books | 5 m | no | Battering rams. Lasers, cannons and trenches. |
| E12 | **Quantum Tunnelers** | 260 | 3.0 | 20 | 14 | 7 | Books | 6 m | yes | They flicker through walls. Hit them while solid, and guard the inside. |
| E13 | **GPU Trebuchets** | 420 | 2.3 | 8 | 14 | 9 | Your fort, from range | never | no | They shell you from range. Go out and get them. |
| E14 | **Scrapers** | 70 | 5.0 | 8 | 45 | 2 | Machines | 8 m | no | They go for your machines, not the books. Guard the generator. |
| E15 | **The Zero-Day** | 520 | 1.9 | 18 | 60 | 9 | Machines | 7 m | no | It eats running machines and grows. Firewalls hold it back. Or pull the plug and starve it. |
| E16 | **Influencers** | 110 | 3.6 | 8 | 14 | 3 | Hyping other slop | never | no | They heal and hype everyone nearby. Take them out first. |
| E17 | **Spam** | 8 | 7.5 | 3 | 3 | 0.35 | Books | 14 m | no | Flying junk mail. Anything with a wide spread works. |
| E18 | **Forward Deployed Engineers** | 75 | 3.6 | 8 | 14 | 2.5 | Building siege works | 5 m | no | They build siege works outside your fort, and repair them. Shoot the crew before the work is finished. |
| E19 | **Hallucination Cannon** | 480 | - | - | - | - | Siege work | - | no | It shells your machines and walls from beyond sentry range. Outshoot it with a Potato Cannon or Patio Trebuchet, or sally out: up close you wreck it 2.5x faster. |
| E20 | **Scaling Tower** | 850 | 1.3 | - | - | - | Siege work | - | no | It rolls to your wall and slop jumps over from the top. Stop it with a long trench, walls over 5 high, or heavy fire. |
| E21 | **Content Mill** | 620 | - | - | - | - | Siege work | - | no | It prints fresh slop until someone goes out there and wrecks it. |
| E22 | **Slop Videos** | 70 | 3.8 | 8 | 14 | 2 | Books | 16 m | yes | Autoplay: look at one and it drags your eyes back and slows your feet. Turn away hard, or shoot it. A stunned one is paused. |
| E23 | **Venture Capital Titans** | 900 | 1.7 | 24 | 70 | 10 | Books | 8 m | no | They fund nearby slop, which makes it bigger and faster. Kill the Titan and the bubble pops: everything it funded takes heavy damage. |
| E24 | **The Visionary** | 3600 | 1.0 | - | - | - | Books (boss) | - | no | An AI CEO. Jump over the shockwave when it stomps, keep other slop away so it cannot heal from layoffs, and step aside when it pivots. |
| E25 | **Humblebrags** | 45 | 3.4 | 8 | 14 | 1.5 | Books | 9 m | yes | Networking posts. Ignore one and it gets reposted. A single hit ends its reach, so tag them all. |
| E26 | **Consent Checkboxes** | 30 | 5.6 | 0 | 8 | 1 | Players | 24 m | no | If one touches you, a pop-up covers your screen. Press the key shown to reject, or accept and lose scrap. Shoot them first. |
| E27 | **Spyware** | 50 | 4.6 | 5 | 14 | 2 | Watching players | never | no | Nearly invisible, and it tells all other slop where you are. Look for the shimmer. Hitting it or standing by a Work Light reveals it. |
| E28 | **Token Costs** | 110 | 3.4 | 8 | 4 | 2.5 | Machines | 12 m | no | Nearby shots cost double ammo and your scrap drains away. Melee is free. Kill it for a full refund. |
| E29 | **Doomscrollers** | 75 | 1.75 | 12 | 12 | 0.6 | Books | 9 m | yes | Slow, and there are always more. They only look up when you are close. Do not let them pile up against a wall. |
| E30 | **Dataset Goblins** | 28 | 5.6 | 4 | 6 | 0.8 | Books | 3 m | yes | They want the pile, nothing else, and they sneak in where turrets cannot see. Shut the back door. |
| E31 | **Pen Testers** | 95 | 4.4 | 10 | 18 | 2.5 | Poles, power and guns, then books | 6 m | yes | They study your base: cut the pole that feeds the most turrets, hack what is left, run for repairs when hurt, then take the books. A Firewall Appliance locks them out. |
| E32 | **Strategy Consultants** | 120 | 3.2 | 6 | 14 | 3 | Directing other slop | never | no | They hang back and tell the others what to do: rush an empty base, or go around a strong one. Take them out and the plan falls apart. |
| E33 | **Server Rack** | 1700 | 17.0 | - | - | - | Carrying the wave | - | no | Waves drop out of it, and stolen books go up into it. It shoots at anyone who comes close. Bring it down and everything inside falls out. |

**Elite versions** of most enemies appear as the Singularity grows: Fine-Tuned (bigger, 2.4x health), Overclocked (60% faster) and Open-Sourced (leaves copies when it dies).

## Wave themes

Each wave gets one. The counter is shown to players before it arrives.

| ID | Name | From wave | Mostly | Counter |
|---|---|---|---|---|
| T0 | **Soft Launch** | 1 | Sloplings (E0) | Walls and anything that shoots |
| T1 | **Networking Event** | 2 | Ladder Climbers (E1), Thought Leaders (E5) | Firewalls, tennis balls, cover |
| T2 | **The Gig Economy** | 3 | Delivery Cherubs (E2), Spam (E17) | Roofs, sentries, wide spreads |
| T3 | **Burn Rate** | 2 | Burn-Rate Startups (E3), Free Trials (E8) | Trenches, mines, an outer wall |
| T4 | **Data Mining** | 3 | Data Miners (E10), Scrapers (E14) | Brick floors, defenses near the books |
| T5 | **Identity Theft** | 3 | Deepfakes (E9), Scam Callers (E6) | Stay together, CAPTCHA Gates |
| T6 | **The App Store** | 4 | Slop Apps (E7), Free Trials (E8) | Splash, fire, glue |
| T7 | **Engagement Bait** | 4 | Influencers (E16), Thought Leaders (E5), Sloplings (E0) | Pick off the influencers from range |
| T8 | **Infrastructure Week** | 5 | RSA Breakers (E11), GPU Trebuchets (E13), Sloplings (E0) | Lasers, cannons, going outside |
| T9 | **Security Breach** | 5 | The Zero-Day (E15), Quantum Tunnelers (E12), Scrapers (E14) | Firewalls, layered defense, less power |
| T10 | **Forward Deployment** | 4 | Forward Deployed Engineers (E18), Sloplings (E0), Thought Leaders (E5) | Cannons and trebuchets, or sally out |
| T11 | **Autoplay** | 3 | Slop Videos (E22), Humblebrags (E25) | Turn away, flash and stun them, tag every post |
| T12 | **Terms Of Service** | 3 | Consent Checkboxes (E26), Spyware (E27) | Work Lights, wide spreads, reject all |
| T13 | **Metered Billing** | 4 | Token Costs (E28), Scrapers (E14), Sloplings (E0) | Melee weapons, guards by your machines |
| T14 | **Digital Transformation** | 4 | Strategy Consultants (E32), Pen Testers (E31), Dataset Goblins (E30), Doomscrollers (E29) | Firewall Appliance, spare poles, no back door |
| T15 | **Data Heist** | 3 | Dataset Goblins (E30), Doomscrollers (E29) | Close the gaps, guards at the pile |
| T16 | **The Feed** | 2 | Doomscrollers (E29), Slop Videos (E22) | Machine guns, fire, and enough ammo |
| T17 | **Series A** | 5 | Venture Capital Titans (E23), Burn-Rate Startups (E3), Sloplings (E0) | Gardens and glue, then pop the Titan |

## Roaming bands

Who you run into between places. Each place has one, and so do a few stretches of open country. Kill them all and new ones turn up 2 to 4 minutes later, where nobody can see it happen.

| ID | Name | From loot level | About how many | Who |
|---|---|---|---|---|
| P0 | **Phone zombies** | 0 | 4 to 6 | Doomscrollers (E29) |
| P1 | **A tour group** | 0 | 4 to 6 | Sloplings (E0), Doomscrollers (E29) |
| P2 | **Scouts** | 0 | 3 to 5 | Dataset Goblins (E30), Sloplings (E0) |
| P3 | **A networking lunch** | 1 | 4 to 6 | Thought Leaders (E5), Sloplings (E0), Ladder Climbers (E1) |
| P4 | **Unicorns on holiday** | 1 | 3 to 5 | Burn-Rate Startups (E3), Free Trials (E8) |
| P5 | **Content creators** | 1 | 4 to 6 | Influencers (E16), Slop Videos (E22), Doomscrollers (E29) |
| P6 | **A call centre** | 2 | 4 to 6 | Scam Callers (E6), Deepfakes (E9), Doomscrollers (E29) |
| P7 | **An offsite** | 2 | 5 to 7 | Slop Apps (E7), Thought Leaders (E5), Consent Checkboxes (E26), Doomscrollers (E29) |
| P8 | **Due diligence** | 3 | 5 to 7 | Venture Capital Titans (E23), Strategy Consultants (E32), Sloplings (E0), Doomscrollers (E29) |

## Run modifiers

Some runs get one "patch note" that changes a rule.

| ID | Name | Effect |
|---|---|---|
| M1 | **Moon Patch** | Low gravity for you |
| M2 | **Clearance Sale** | Four random blueprints from the start |
| M3 | **Gold Rush** | Twice the crates, but the AI improves 25% faster |
| M4 | **Glass Cannons** | You deal and take 50% more damage |
| M5 | **Enshittification** | Half again as much slop, but it is flimsy |
| M6 | **Fuel Crisis** | Jerrycans give half. Solar gives double |

## Unlocks

Permanent: earn it once and the item can drop in every later run.

| Item | How to unlock |
|---|---|
| W7 **Energy Sword-ish** | Survive until A.G.I. |
| W16 **BFG 9001** | Beat the Hyperscaler |
| W25 **The APM Rig** | Build 15 machines in one run |
| W24 **Dislike Button** | Finish 40 slop with falls and walls |
| W18 **Plastic Guitar** | Reach wave 4 |
| W19 **Groovy Saw** | Defeat 300 slop in total |
| G5 **Master Chef's Hat** | Reach wave 8 |
| G11 **Powered Exo-Hoodie** | Survive until Superintelligence |
| G16 **Bottle Rocket Boots** | Dig out 400 blocks in total |
| G24 **Summoning Card** | Defeat 25 elites in total |
| K20 **Holographic Dragon Card** | Beat the Hyperscaler |
| K22 **Developer Console** | Beat the Hyperscaler twice |

## Places

Named areas on the map (M). The whole map is turned a random way each run, and the insides, loot and furniture change too. The buildings in the second table are dealt out anew every run: four of them downtown, and up to eight of the rest on their own in open country. Loot level 1 to 3 is the number of dots on the map: higher means rarer chests, and graphics cards only lie in level 3 or high up in level 2. Distance is from where you start.

| ID | Name | Loot level | Distance | Loot spots | What is there |
|---|---|---|---|---|---|
| L0 | **Old Downtown** | 2 | 186 m | 59 | Streets of stuck traffic between six climbable towers, 6 to 10 storeys, one of which lost its top, a parking garage, a square, and four of the buildings below. Every run deals them out to different lots. Better loot higher up, a chest on most roofs, and ropes down the sides |
| L5 | **Cul-de-Sac Acres** | 1 | 223 m | 29 | Two-storey houses with attics, back fences and a corner shop. One family dug a bunker behind the house |
| L6 | **The Unplugged Station** | 2 | 226 m | 30 | Turbine hall with a gallery around it, control rooms, a fenced switchyard, and two cooling towers you can walk into between the legs |
| L7 | **Silent Mode Penitentiary** | 3 | 209 m | 42 | Stone walls 7 m high, four ladder towers, three floors of cells, and a vault under the yard |
| L8 | **Fort Deprecated** | 3 | 200 m | 23 | Fenced army base: hangar, barracks, headquarters, lookouts, trucks and containers |
| L9 | **Floodgate Dam** | 3 | 159 m | 15 | Three dark galleries inside, joined by stairs from the powerhouse at its foot to the road along the top. A lake behind it, with a jetty |
| L10 | **The Long Arch** | 1 | 120 m | 3 | The bridge between the hills and the high plateau. The quick way to the prison and the base |
| L11 | **The Data Mine** | 2 | 180 m | 12 | A terraced pit with a ramp spiralling down to old workings, which come out again by the road |
| L12 | **Hollow Hill** | 2 | 233 m | 10 | Caves with four ways in, and a lookout on top |
| L13 | **Offline Woods** | 1 | 225 m | 15 | Dense pines with four cabins |
| L14 | **Cartridge Slots** | 2 | 238 m | 12 | Red canyons 18 m deep and 3 or 4 m wide, with dead ends worth finding. Plank bridges cross the top |
| L15 | **The Last Commute** | 1 | 89 m | 5 | A pile-up at the crossroads: trucks, a bus and cars. The closest place to home |
| L16 | **Last Chance Gas** | 1 | 119 m | 5 | Two pumps and a shop |

| ID | Building | Where | Storeys | Always has for the pile |
|---|---|---|---|---|
| S0 | **Overdue Library** | Downtown or open country | 2 | Books x3 |
| S1 | **Pen & Paper School** | Downtown or open country | 2 | Books x2, An expert x1 |
| S2 | **The Cartridge Exchange** | Downtown or open country | 1 | Graphics cards x1, RAM x1 |
| S3 | **Insert Coin Arcade** | Downtown or open country | 1 | RAM x1, Vacuum tubes x1 |
| S4 | **The Last Picture House** | Downtown or open country | 2 | Art x1, Vacuum tubes x2 |
| S5 | **Museum of Buttons** | Downtown or open country | 2 | Art x2, An expert x1 |
| S6 | **Second Opinion Clinic** | Downtown or open country | 2 | An expert x1 |
| S7 | **Mall of Yesterday** | Downtown or open country | 2 | Art x1 |
| S8 | **Hot Type Printworks** | Downtown or open country | 1 | Books x1, An expert x1 |
| S9 | **B-Side Records** | Downtown or open country | 2 | Art x1, Vacuum tubes x1 |
| S10 | **No Vacancy Motel** | Open country | 2 | - |
| S11 | **Free-Range Farm** | Open country | 1 | An expert x1 |
| S12 | **Radio Static** | Open country | 3 | Vacuum tubes x1, An expert x1 |
| S13 | **Grandpa's Workshop** | Open country | 1 | Vacuum tubes x1 |
| S14 | **Bottomless Diner** | Open country | 1 | - |
| S15 | **The Unfinished Condos** | Open country | 5 | Hard drives x1 |
