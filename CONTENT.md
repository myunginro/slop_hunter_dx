# Content list

Everything in the game right now. **Generated from the game's data, so don't edit it by hand:** your changes would be overwritten. New ideas go in [IDEAS.md](IDEAS.md).

Use the IDs when suggesting things, like "a W13 that freezes" or "E5 should fear B30". Add new entries at the end of a table in the code so existing IDs keep their meaning.

| Section | Count | Data lives in |
|---|---|---|
| [Weapons](#weapons) | 26 | `scripts/items.gd` |
| [Gear](#gear) | 25 | `scripts/items.gd` |
| [Knick-knacks](#knick-knacks) | 23 | `scripts/items.gd` |
| [Buildables](#buildables) | 40 | `scripts/builds.gd` |
| [Enemies](#enemies) | 22 | `scripts/foes.gd` |
| [Wave themes](#wave-themes) | 11 | `scripts/foes.gd` |
| [Run modifiers](#run-modifiers) | 6 | `scripts/foes.gd` |
| [Unlocks](#unlocks) | 12 | `scripts/unlocks.gd` |

## Weapons

You start with W0, W1 and W2 and carry up to 6. Damage/s assumes every hit lands. *Locked* ones must be unlocked first.

| ID | Name | Rarity | Type | Damage/s | Range | Ammo | What's special | Flavor |
|---|---|---|---|---|---|---|---|---|
| W0 | **Blocky Pickaxe** | Starter | Tool | 50 | 3.0 m | free | Digs, chops and demolishes | Aim for the glowing weak spot. |
| W1 | **The Port One** | Starter | Melee | 35 | 3.3 m | free | 3rd hit smashes x2 | Hits raise their %. Every third hit smashes. Ctrl in the air: wavedash |
| W2 | **Overqualified Pistol** | Starter | Gun | 85 | 90.0 m | 1 per shot | Pinpoint accuracy | Three hits for anything. Nobody knows why. |
| W3 | **Boomstick '93** | Uncommon | Gun | 124 | 28.0 m | 2 per shot | Wide spread | The closer, the better. |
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

*Starter* ones are known from the beginning. The rest are learned from blueprints each run.

| ID | Name | Found | Cost | Health | Power use | Signal | What it does |
|---|---|---|---|---|---|---|---|
| B0 | **Plywood** | Starter | 1 wood | 80 | - | - | Cheap wall |
| B1 | **Brick** | Starter | 1 stone | 250 | - | - | Tough wall |
| B2 | **Dirt Mound** | Starter | 3 dirt | - | - | - | Piles up real ground. Make ramps and ramparts, or refill a trench |
| B3 | **Ladder** | Starter | 2 wood | 40 | - | - | Hold W to climb |
| B4 | **Car Door Plating** | Common | 2 scrap | 520 | - | - | Heavy scrap wall |
| B5 | **Firewall** | Uncommon | 2 stone, 2 scrap | 700 | - | - | Very tough. Burns slop that attacks it |
| B6 | **CAPTCHA Gate** | Uncommon | 2 wood, 2 scrap | 280 | - | - | Humans walk through. Bots have to break it |
| B7 | **Boing Pad** | Common | 4 scrap | 120 | - | - | Launches you. Launches them, too |
| B8 | **Loose Bricks** | Starter | 1 scrap | 60 | - | - | Floor trap. Little plastic bricks, barefoot slop |
| B9 | **Sweeper Mine** | Starter | 3 scrap | 10 | - | - | One big bang. Bots always click the wrong square |
| B10 | **Mouse Glue** | Common | 1 scrap, 1 dirt | 60 | - | - | Slows slop to a crawl. Pairs well with everything |
| B11 | **Banana Peel** | Common | 1 wood | 10 | - | - | Slips and stuns. A classic of kart warfare |
| B12 | **Lava Lamp Spill** | Uncommon | 4 stone, 4 fuel | 300 | - | - | Pour it in a trench. Hum the block-game music |
| B13 | **Shock Floor** | Uncommon | 5 scrap | 120 | 3 | - | Zaps and stuns. 3 power |
| B14 | **Demolition Charge** | Common | 3 scrap, 3 fuel | 10 | - | - | 3 seconds, then a crater. Instant trench |
| B15 | **Gas Generator** | Starter | 12 scrap | 180 | - | +18 | +20 power. LOUD. Draws walkers |
| B16 | **Car Battery** | Starter | 6 scrap | 120 | - | - | Stores spare power, silently |
| B17 | **Garden Solar Panel** | Common | 9 scrap | 60 | - | - | +7 power by day. Silent. Pair with batteries |
| B18 | **Exercise Bike** | Common | 6 scrap | 120 | - | - | Hold E to pedal: +12 power. Silent, sweaty |
| B19 | **Borrowed Reactor** | Legendary | 40 scrap, 20 stone | 300 | - | +40 | +90 power. VERY loud. Do not let them break it |
| B20 | **Stolen GPU Rack** | Rare | 18 scrap | 120 | 14 | +12 | 14 power. All turrets +50% damage. They can smell it |
| B21 | **Flash-Era Sentry** | Starter | 14 scrap | 200 | 6 | - | 6 power. Reliable bullets |
| B22 | **Tennis Ball Machine** | Common | 9 scrap | 160 | 3 | - | 3 power. Knocks slop off walls and into trenches |
| B23 | **Plasma Globe** | Rare | 18 scrap, 5 stone | 140 | 9 | - | 9 power. Lightning jumps between 5 targets |
| B24 | **CRT Cannon** | Rare | 22 scrap, 8 wood | 260 | 8 | - | 8 power. Lobs 90 lb televisions |
| B25 | **Tiki Flame Jet** | Uncommon | 8 scrap, 4 wood | 150 | - | - | No power, but sips fuel. Burns a crowd |
| B26 | **Lawn Sprinkler** | Common | 5 scrap | 80 | 2 | - | 2 power. Slows slop nearby |
| B27 | **Lecture Laser** | Rare | 20 scrap | 120 | 10 | - | 10 power. Slow, huge range. Hunts siege engines |
| B28 | **Gas Station Microwave** | Common | 10 scrap | 160 | 7 | - | 7 power. Cooks everything within 5 m, through walls |
| B29 | **Disco Ball** | Uncommon | 10 scrap | 80 | 4 | - | 4 power. Everyone nearby has to dance |
| B30 | **Potato Cannon** | Starter | 8 scrap, 4 wood | 220 | - | - | E to man it, then aim and click. Long range. Each shot uses 1 stone |
| B31 | **Patio Trebuchet** | Uncommon | 14 wood, 8 scrap | 240 | - | - | No power. Lobs 1 stone at siege works up to 48 m away, over walls |
| B32 | **Work Light** | Starter | 2 scrap | 50 | 2 | - | 2 power. See what is coming |
| B33 | **Jukebox** | Uncommon | 10 scrap, 6 wood | 200 | 4 | - | 4 power. Players nearby attack 25% faster |
| B34 | **Medic Vending Machine** | Uncommon | 14 scrap | 260 | 5 | - | 5 power. Heals players standing near it |
| B35 | **Ammo Press** | Common | 12 scrap | 160 | 4 | - | 4 power. Turns scrap into ammo tins |
| B36 | **Decoy Box** | Common | 6 wood, 2 scrap | 500 | - | - | Walkers think it is the real one |
| B37 | **Signal Jammer** | Rare | 16 scrap | 120 | 6 | - | 6 power. Lowers Signal by 22 |
| B38 | **Ham Radio** | Common | 5 scrap | 80 | 1 | - | 1 power. Reveals the next wave's theme early |
| B39 | **Vuvuzela** | Common | 6 scrap | 100 | - | - | E sounds the charge: 15 seconds of speed, toughness and heavy melee for the whole team |

## Enemies

Base stats; they grow with the Singularity. *Cost* is how much of a wave's budget one takes. *Goes for* is its first choice. *Notices you* is roughly how close you can get before it may come after you instead; hurting it makes it angrier.

| ID | Name | Health | Speed | Damage to you | Damage to walls | Cost | Goes for | Notices you | Steals books | Behavior and counter |
|---|---|---|---|---|---|---|---|---|---|---|
| E0 | **Sloplings** | 45 | 4.2 | 8 | 14 | 1.0 | Books | 9 m | yes | They break the weakest wall on their route, so leave one on purpose and guard it. |
| E1 | **Ladder Climbers** | 60 | 3.6 | 8 | 14 | 1.5 | Books | 7 m | yes | Straight over your walls, unless they are Firewalls. Knock them off with tennis balls. |
| E2 | **Delivery Cherubs** | 35 | 5.0 | 8 | 14 | 1.5 | Books | 7 m | yes | They fly. Shoot them down or build a roof. |
| E3 | **Burn-Rate Startups** | 55 | 5.4 | 8 | 14 | 2 | Books | 8 m | no | These unicorns explode against walls. Trenches and mines stop them early. |
| E4 | **The Hyperscaler** | 4200 | 1.1 | - | - | - | Books (eats them) | - | no | It crushes straight through everything. Shoot it with all you have before it reaches the books. |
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
