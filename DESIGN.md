# SLOP HUNTER DX: Design Doc

**Status:** MVP playable: a full run from first wave to final boss on one map. Items marked *(proposed)* are still up for debate.

## Pitch

A co-op platforming FPS about the last people who remember life before AI. Forage the ruins of the analog world, build a fortress anywhere you like, wire it up with questionable power sources, and hold off the slop tide with knockoff gear from 1980-2019.

You are protecting **the book tower**: cardboard boxes holding the last real books, never digitized. The tide wants to grab them and run.

The game is ironic. It is, itself, a slop app, and it knows it.

- **Platform:** PC, Steam
- **Players:** 1-4 to start, hosted by one player
- **Engine:** Godot 4, pending the tech test
- **Look:** early Source-engine mood: organic terrain, real slopes, worn materials, muted light. Handmade humans against smooth AI slop (see Art direction)
- **References:** Boxhead 2Play, Minecraft, Factorio

## Built so far

Playable on one map, solo or co-op. The data tables are the source of truth: `items.gd` (weapons, gear, knick-knacks), `builds.gd` (buildables), `foes.gd` (enemies, wave themes, run modifiers), `unlocks.gd` (permanent unlocks).

- **Start:** you arrive with ten boxes of books on the party leader's back and 5 minutes to find a home for them. See [Choosing a home](#choosing-a-home).
- **Loot:** 33 weapons, 25 pieces of gear in 4 slots, 23 stacking knick-knacks, 4 rarities. Crates and dug-up relics drop them. You carry 6 weapons. Tab opens the inventory to compare, rearrange and drop them. Nine machines cannot be built, only found: a Wi-Fi router, a firewall appliance, a museum Tesla coil and so on. Carry them home and place them.
- **Building:** 76 buildables. A run starts with the basics and learns the rest from blueprints, so every fort is different. See [Building](#building).
- **Digging:** hard work, on purpose. Dirt takes a shovel, which you have to find. A metre or two down there is rock almost everywhere, and rock takes the pickaxe and much longer. Some small hills are dirt all through. Nothing handheld gets through asphalt or concrete. Weak spots double your speed. Veins of junk, tar and relics are buried around the map.
- **Siege:** from wave 3, Forward Deployed Engineers may build and repair works outside sentry range. The Hallucination Cannon shells your machines and walls, the Scaling Tower lets slop jump your wall, and the Content Mill prints more slop. The wave continues while they stand, for up to 3 minutes. Answer with the Potato Cannon (manned, known from the start) or Patio Trebuchet (automatic), or sally out: hits from up close do 2.5x damage and wrecks drop crates. The Vuvuzela gives the whole team a 15 second charge.
- **Horde:** 28 enemies, server racks, 2 bosses and 3 siege works, in 18 wave themes. See [Where they come from](#where-they-come-from). Each theme names its counter 25 seconds ahead, or straight away with a Ham Radio. Themes never repeat back to back.
- **Bosses:** each run ends with either the Hyperscaler or the Visionary, a giant AI CEO. The Visionary also drops in, weaker, every 6th wave. It stomps out a shockwave you have to jump, lays off nearby slop to heal, and pivots into a charge.
- **Book tower:** a pile that grows. Slop grabs one thing at a time and runs for the nearest server rack. Kill the thief and walk it home, or wreck the rack before it leaves. Explosions knock boxes loose, and the boss eats them. Losing every box of books ends the run.
- **Tower upgrades:** the tower runs on fuel, powers machines nearby and has 25 upgrades in five trees. See [The book tower](#the-book-tower).
- **Minds:** about once a second each enemy weighs the books, nearby players, turrets and machines, using its kind's priorities (`MINDS` in `foes.gd`) plus its own nerve. Hurting one makes it angry at you, anger fades, and it gives up on anyone it cannot reach. Only some of a crowd will chase the same player. Hits have a visible wind-up.
- **Map:** 512 m across and 64 m tall, with 13 named places and about a dozen more that change each run. The whole map is turned a random way. See [The Old World](#the-old-world).
- **Exploring:** the open land has only basics. Chests, weapons, art, people and parts lie inside places, and places refill a little between waves, never near a player. Ropes hang down the sides of most tall buildings: look down and hold W to rappel, look up to climb, slowly.
- **Map screen:** a small map in the corner turns with you. M opens the full one with every place named.
- **Feedback:** things open, pop, fly and burst instead of vanishing. Chests show what you found on a card: take it or leave it. The HUD uses icons, and a compass marks the tower, stolen books and siege works.
- **Settings:** Esc, or from the main menu. Window or fullscreen, every resolution the screen has room for, and VSync.
- **Sandbox:** from the main menu. A grey grid with platforms, every weapon, endless ammo and one of every enemy standing still. B opens the building creator. They respawn, and nothing counts toward unlocks.
- **Variety:** some runs get a "patch note" that changes one rule. Milestones permanently add items to the loot pool.

Different from the plan below, for now: the Zero-Day eats machines but does not turn turrets or split, and Prompt Bros, playable survivors and the other maps are not built. Rescued experts are a simple version of Holdouts: they count for the pile but have no job yet.

## Pillars

1. **Stronger means louder.** Every power upgrade attracts worse hordes.
2. **Your fort, your fault.** Build anywhere. The horde attacks the design you actually made.
3. **Someone has to go outside.** Nearby supplies run out, so turtling fails.
4. **Every joke is a mechanic.** A reference earns its place by playing differently, not just by being recognized.

## Art direction

The two sides should look like they were made by different species.

| | Humans and their stuff | Slop |
|---|---|---|
| **Feel** | Handmade, quaint, eclectic, a bit wonky | Smoothed over, uncanny, expensive and empty |
| **Shapes** | Low poly, hard edges, visible construction | Rounded, melting, parts fused together |
| **Surface** | Pixel textures, flat colors, stickers, tape | Glossy gradients, airbrushed skin, rim glow |
| **Motion** | Snappy, few frames, lots of character | Too fluid, never quite still |
| **Mistakes** | Charming: crooked, patched, hand-lettered | Wrong: extra fingers, too many teeth, gibberish text |

- Human items may clash with each other. A pixel-art sprite, a PS1-style model and an anime sticker can share one shelf, because different people made them.
- All slop shares one look, whatever it is imitating. That sameness is the point.
- The contrast also helps play: if it is shiny and smooth, shoot it.
- **It must not look like Minecraft or Roblox.** The 1 m grid is hidden logic for building, breaching and pathfinding. Terrain is drawn as a smooth surface, and natural things are never cubes. A blocky item is allowed only as a deliberate homage, like the pickaxe.
- Start with 3D models everywhere, then experiment with mixing in sprites and other styles.

## Core loop

**Forage → build → generate power → attract worse hordes → need more power**

A run:

1. **Arrive.** Basic tools, and the books on someone's back. Explore, then choose a home.
2. **Between waves.** Forage, build, craft, refuel, and bring things home for the pile. Roaming bands keep trips tense, and a loud base draws stragglers.
3. **Wave.** The horde attacks from announced directions. New enemy types are teased one wave ahead.
4. **Final siege.** When the Singularity bar fills. Beat the boss to win.
5. **Endless mode.** Optional, after a win.

### Choosing a home

- The party leader carries the books. E on a teammate hands them over, and whoever has them decides.
- Hold T to set them down. The spot needs open sky and level ground, so never indoors. A ring shows whether it will do.
- When the 5 minutes run out, the pile goes wherever the carrier stands, or to the nearest spot with open sky.
- After that it stays. The first wave comes 3 minutes later.

### The pile

Books, RAM, vacuum tubes, hard drives, graphics cards, art and rescued experts are **kept, never spent**. You carry them home on your back (up to 12 points of weight; a box of books is 4, a graphics card 3, an expert walks) and drop them off by walking up to the pile.

- **Having enough of them allows upgrades**, for the tower and for turrets. The upgrade itself still costs wood, stone or scrap.
- **Together they make the base score.** A higher score means bigger waves, more Signal and more stragglers.
- **They can be stolen**, one at a time. Experts stay put.

### Losing the books

| Stage | What happens | How to stop it |
|---|---|---|
| Grab | Slop at the tower takes a box | Walls, traps, killing it first |
| Getaway | It runs for the nearest server rack | Kill it; the box drops |
| Uploaded | The box is inside the rack | Wreck the rack. It waits 25 seconds after the wave if it has something aboard, then it is gone for good |
| Loose | A dropped box lies there until someone takes it | Get there before other slop does |

The run ends only when every box is gone. Dead players come back after a "CONTINUE?" countdown, or sooner if a teammate revives them.

## The book tower

The thing you protect is also the heart of the base. Under the boxes sit an old home server and a wood stove.

- **Feed it.** It starts cold. Press E next to it to pour in fuel. Lit, it gives 8 power to anything wired within 9 m, so a first sentry needs no generator. More load burns more fuel.
- **Keep it lit.** Out of fuel, every upgrade stops until someone refuels it. You can also put it out on purpose to go quiet.
- **Upgrade it.** Supplies pay for upgrades, and the pile has to hold enough books, parts, art or experts first. See [The pile](#the-pile).
- **Five trees.** Boiler Room (power), Front Desk (guarding the books), Tool Library (building and supplies), Break Room (the team), Machine Room (turrets and the Singularity). Each has a root and two branches of two, so there is always a choice about what to go looking for.
- **Louder.** The fire adds Signal, and the strongest upgrades add more.
- **You can see it.** Every upgrade adds a cabinet to the stack behind the boxes.
- Upgrades last for the run. They are listed in [CONTENT.md](CONTENT.md#tower-upgrades).

## Signal

Signal is how loudly your fortress announces itself.

- **Baseline** rises slowly over time, so hiding forever fails.
- **Running power sources** add Signal. Gathering materials adds almost none.
- **High Signal** means larger waves, shorter breaks and nastier enemies.
- **Switching things off** lowers Signal, but powered defenses go dark.
- **Signal has a location.** Loud generators draw hordes, so a remote one can be a decoy.
- **Losing power lowers Signal.** This gives a battered team room to recover instead of a death spiral.

## The Singularity

A bar across the top of the screen tracks the AI improving itself: Autocomplete, Chatbot, Agentic, A.G.I., Superintelligence, Recursive Self-Improvement.

- It always climbs. High Signal makes it climb up to about twice as fast.
- Each stage makes slop tougher and buffed variants more common.
- When it fills, the final boss (the Hyperscaler or the Visionary) arrives with the next wave. Beating it wins the run.

| Variant | Effect |
|---|---|
| **Fine-Tuned** (gold) | Larger, more than double health |
| **Overclocked** (red) | Much faster |
| **Open-Sourced** (green) | Releases two copies when it dies |

## Power

| Source | Power | Upkeep | Signal | Catch |
|---|---|---|---|---|
| The book tower | 8, up to 46 | Fuel | Low, grows with upgrades | Goes dark without fuel |
| Exercise bike | 12 | A player | None | Occupies a teammate |
| Backyard Windmill | 9 to 18 | None | None | Best on high ground |
| Solar panel | 7 | None | None | Daytime only, fragile |
| Gas generator | 20 | Fuel | High | Loud, explodes |
| Steam Engine | 38 | 1 wood every 3 seconds | High | Eats the forest |
| Stolen reactor | 90 | None | Extreme | Meltdown |

- **Who gets it first.** What is made runs the machines. Anything left over charges batteries. When there is too little, comforts stop first and turrets last.
- **Poles.** Machines within 9 m wire themselves together. Power Poles (wood and scrap) reach 24 m to the next pole and 11 m to a machine.
- **Guns eat ammo, lasers eat power.** Bullet turrets use 1 or 2 power but need rounds: E tops one up from your pocket, and an Ammo Pile (ammo plus scrap) feeds everything within 12 m. An Ammo Press fills the pile. Lasers, plasma and the Tesla coil need no ammo and a great deal of power.
- **Marks.** F with the wrench improves a turret or a generator, three times. Each mark adds damage, range, rate of fire and turning speed, or output, and 60% more draw for turrets. Later marks need a better pile.
- **Reasons to want more.** Shields, a slowing firewall, a fridge that makes medkits, espresso, a photocopier that copies supplies, and a rig that turns spare power into scrap.
- **Flamethrower traps** burn fuel, so they compete with your generators.
- **Walls, spikes, lava, mines and handheld weapons** never need power. A blackout is a crisis, not an instant loss.
- Power moves through cables. No conveyor belts.

## Supplies

| Supply | Found in | Used for |
|---|---|---|
| Wood, stone | Terrain, everywhere | Basic walls and tools |
| Scrap | E-waste, ruined shops | Machines, traps, ammo |
| Fuel | Garages, gas stations, robotaxis | Generators, flamethrowers |
| Ammo and parts | Shops, drops, ammo press | Guns |
| Health packs | Pharmacies, vending machines | Healing |
| Rare gear | Inside places, bosses, supply drops | Homage weapons, blueprints |

## Arsenal

Each homage needs a mechanic that captures how the original *felt*. All names are working titles.

### Headliners

**The Port One** (platform-fighter homage)
A chunky purple gamepad swung by its cord like nunchucks.
- Hits raise an enemy's **percent**. Higher percent means more knockback, until a smash hit launches them off your wall or into lava.
- Air-dodging into the ground slides you, giving skilled players a real movement tech.
- Alternate fire throws the controller; the cord yanks it back.

**The APM Rig** (RTS homage)
An entire desktop computer strapped to your chest: beige tower, CRT, mechanical keyboard, ball mouse.
- Your **actions per minute are the fire rate**. Varied key presses build APM; mashing one key does not.
- **Control groups:** assign turrets to number keys and command them to focus targets.
- At peak APM, call in a swarm of tiny pixel units.
- You move slowly, and your screen blocks part of your view.
- Frantic original click-and-clack audio and a disappointed announcer: "YOU MUST CONSTRUCT ADDITIONAL FORTRESS."

**The Model Ehm** (giant old office keyboard)
- Heavy two-handed melee weapon. It never breaks.
- Alternate fire launches keycaps like buckshot. Collect them again afterwards.
- Typing real words quickly gives bonus damage. ESC knocks everyone back. *(proposed)*

### Weapons

| Weapon | Homage | Hook |
|---|---|---|
| Blocky Pickaxe | Block-building games | Digs terrain, upgrades by material |
| Crowbarn't | Silent-scientist shooters | Breaks crates, repairs walls |
| Overqualified Pistol | Sci-fi ring shooters | Absurdly good three-shot magnum with a zoom |
| Boomstick '93 | Demon-slaying shooters | Damage rises the closer you get |
| Rocket Lawnchair | Arena shooters | Rocket jumping |
| Zappy Blaster | Light-gun games | Unlimited ammo, weak; shines on flyers |
| Free Trial Launcher | 90s internet discs | Ricocheting CDs |
| Nokiyeah 3310 | Indestructible phones | Grenade that survives; pick it up again |
| Super Soak'd | 90s water toys | Slows bots |

### Building

Forts are made of shaped pieces, never blocks. They snap to the hidden grid, and the ground levels itself to meet them so nothing hovers.

- **Wrench.** Build mode holds a wrench. Click marks a piece out as a see-through plan, more blows hammer it together, and friends can help. R turns it. Holding right click loosens a piece bit by bit and pays back its full cost. Blows also mend damage.
- **Tiers.** Walls, firing slits, ramps, stairs, scaffolds and floors start as scrappy barricades. F upgrades them in place: brick, car doors on a steel frame, firewall, and concrete once its blueprint is found. Pillars go from wood to steel to concrete, beams from wood to steel.
- **Houses.** Half walls for windows and balconies, saloon doors that only people can use, pitched roofs, and the Garden Shed: a whole 5 m room in one go, made to be stacked.
- **Old walls.** Floors, beams and walls can hang off any building that was already there. Those buildings never fall, but everything in them can be broken through, and furniture and wrecks break up into wood or scrap.
- **Up.** Stairs or ladders, then floors hung level with the tops of walls, pillars and beams, then the next storey on top.
- **Gravity.** Everything has weight. A piece with nothing under it hangs off its neighbours, and each joint can only take so much bending. Everything above any level must keep its center of gravity over what carries it. Too much weight crushes what is at the bottom. Trouble creaks for a moment, then falls, hurting whatever is underneath; half the materials come back.
- **Materials.** Scrap wood is light and weak. Brick carries a lot but snaps if it sticks out. Car doors and steel reach farthest. Firewall is tough and burns what attacks it. Concrete is toughest and heaviest, and carries the most.
- **Welding Torch.** 1 scrap welds a piece to everything it touches, so it reaches much farther. Holding it shows strain from green to red. Plans can be welded before they are built. A yellow outline means the piece would fall.
- **Obstacles.** Bollards, tank traps and concrete barricades stop siege towers, which have to grind through them.
- Slop and digging can undermine a fort: no ground, no wall.

### Tools and buildables

| Item | Homage | Hook |
|---|---|---|
| Doorway Device | Portal puzzlers | Links two surfaces; drop a horde into its own lava |
| Grabber | Physics-gun games | Carry and hurl debris or small enemies |
| Wrench and Sentry | Class-based hat shooters | Hit the sentry to upgrade and repair it |
| Medi-Beam | Class-based hat shooters | Heal a teammate, build up brief invincibility |
| CAPTCHA Gate | The old web | Humans pass; bots must break it |
| Firewall | IT departments | Heavy wall that resists cyberattacks |
| CRT Cannon | Tube televisions | Launches 90 lb televisions |
| Loose Bricks | Plastic building toys | Floor trap; also hurts you |
| Sweeper Mine | Office PC games | Numbers show nearby hidden enemies |

### Eras to mine

| Era | Ideas |
|---|---|
| **1980s** | Arcade cabinets as cover, boombox that stuns, VHS tripwire, text-adventure terminal, blow-on-it cartridge reload |
| **1990s** | Virtual pet that needs feeding mid-siege, pager alerts, yo-yo, pogs, trading cards that summon a cardboard monster, dial-up SMG, LAN cables |
| **2000s** | Flip phone, music player for team buffs, plastic guitar that rewards rhythm, motion remote with a doomed wrist strap, chat away messages as decoys, browser-era stick figures |
| **2010s** | Fidget spinner blade, selfie stick spear, early drones, battle bus supply drop, hand-pixelled indie game relics |

## Holdouts: the people AI is replacing

Holdouts are survivors found out in the ruins. Rescue one, escort them home, and give them a workspace. Each changes how your fortress works. They can be hurt, and slop will try to "acqui-hire" them away. You only have room for a few, so each run plays differently.

| Holdout | What they do for you |
|---|---|
| **The Kernel Hacker** | Still writes code by hand on an ancient laptop. Hardens chosen walls and machines against cyberattacks. Refuses to touch anything proprietary. |
| **The Painter** | Paints murals that rally nearby players. Slop stops to stare, then tries to copy them, badly. |
| **The Session Musician** | Plays live. Defenses near the music fire in time and hit harder. |
| **The Reporter** | Reveals the next wave's enemies and direction. Exposes Deepfakes. |
| **The Translator** | Decodes slop chatter to find rare loot. |
| **The Librarian** | Guards the books and slows grabbing. Will shush a boss. |
| **The Voice Actor** | Recorded lines that lure enemies to a decoy. |
| **The Teacher** | Speeds up revives and upgrades. |
| **The Support Agent** | An actual human who picks up. Keeps Scam Callers stuck on hold. |
| **The Taxi Driver** | Knows every shortcut. Makes fast fuel runs. |

The satire targets slop, hype and scams. Holdouts are the heart of the game, and are never the punchline.

## Playable survivors and progression

Achievements and discoveries unlock new survivors to play as. Each changes your **starting gear** and has one **passive or active ability**. Unlocks add variety, not raw power, so new players can join veterans.

Examples *(proposed)*:

| Survivor | Unlock | Starts with | Ability |
|---|---|---|---|
| **The Regular** | Default | Pickaxe, Zappy Blaster | Passive: carries more materials |
| **The Melee Main** | Launch 100 enemies off walls | The Port One | Active: wavedash |
| **The Macro Player** | Run 10 turrets at once | The APM Rig | Passive: turrets nearby fire faster |
| **The Kernel Hacker** | Rescue them, then survive a Zero-Day | Old laptop, Model Ehm | Active: harden one wall |
| **The Painter** | Find every mural in Analog City | Spray cans | Active: paint a decoy |
| **The Video Clerk** | Find the back room of the video store | VHS tripwires | Passive: finds rarer loot |

Some Holdouts can become playable after you rescue them, which links exploring to unlocking.

## The horde

| Behavior | Enemy | Counter |
|---|---|---|
| Rush | **Slopling**: melted AI art with too many fingers | Anything |
| Ranged | **Thought Leader**: throws motivational posts | Cover, long-range guns |
| Fast flank | **Prompt Bro**: pivots when shot | Traps, corridors |
| Steal supplies | **Scam Caller**: grabs loot and runs | Chase them down |
| Split | **Slop App**: bursts into Free Trials | Splash damage |
| Impersonate | **Deepfake**: looks like a teammate, slightly wrong | Voice chat, CAPTCHA Gate |
| Scale walls | **Ladder Climber**: networks its way up | Overhangs, electric walls |
| Explode | **Burn-Rate Startup**: runs in, runs out of runway | Mines, outer walls |
| Burrow | **Data Miner** | Stone floors, seismic sensor |
| Fly | **Delivery Drone** | Flak, roofs, nets |
| Cut power | **Scraper** | Buried cables, backups |
| Hack | **The Zero-Day**: see below | Kernel Hacker, unpowered defenses |

### Where they come from

- **Server racks.** Each wave, one to four of them fly in and hover about 48 m from the pile, dropping troops. They shoot at anyone within 32 m, faster up close. A wrecked rack drops nobody else, spills parts, and gives back whatever was stolen into it.
- **Bands.** Every place has a group roaming it, and so do stretches of open country. They hunt on sight and leave the base alone unless they wander into it. Two to four minutes after you wipe one out, another appears where no player can see it happen.
- **Stragglers.** Between waves, slop turns up around the base in ones and twos. The louder and richer the base, the more often, and sometimes a whole band joins in.

### The clever ones

| Enemy | How it decides |
|---|---|
| **Dataset Goblin** | Finds a way to the pile that stays out of turret range. Only climbs for the last few metres |
| **Pen Tester** | Waits for a crowd, switches off the pole or generator that the most turrets depend on, then the turrets, then takes books. Goes back to a rack for repairs once |
| **Strategy Consultant** | Looks at the base and directs everyone near it: rush if nobody is home, split up and go around if there are many turrets, otherwise heal and push |
| **Doomscroller** | Does not decide anything. Slow, tough and numerous |

### The Zero-Day

An AI cyberattack in the form of an enormous blob of pop-ups, stolen passwords and glitching code.
- Oozes toward **powered** machines and absorbs them. Captured turrets switch sides.
- Seeps through walls that have not been hardened. The Kernel Hacker's proofed walls stop it cold.
- Grows with every machine it eats and splits when damaged.
- Unplugging your base starves it, if you can survive in the dark.

### Siege engines and bosses

| Engine | What it does | Counter |
|---|---|---|
| **RSA Breaker** | Battering ram that factors your wall, with a visible progress counter | Focus fire, Firewalls |
| **Quantum Tunneler** | Flickers between solid and untouchable, passing through walls | Hit it while solid; defend in layers |
| **GPU Trebuchet** | Shells the fort from range | Sortie, CRT Cannon |
| **The Hyperscaler** | Walking data center that spawns troops and drains nearby power | Everything you have |

### Fairness rules

- Introduce one new behavior at a time, teased the wave before.
- Every enemy has at least one counter that needs no power and no rare drop.
- Hordes shift routes when one becomes too deadly, so a kill zone is never solved for good.

## Maps

All maps share one 1 m block grid, so digging, building and breaching work everywhere. Write-ups, buildings and interiors are in [MAPS.md](MAPS.md).

| Map | Character | Twist |
|---|---|---|
| **The Old World** | Hills, a gorge, red canyons, a city, a dam | Put together differently every run. The map we have |
| **The Peninsula** | Endless sun, suburbs, glass headquarters, billboards everywhere | It never gets dark, and live billboards raise Signal |
| **Granite Valley** | Lush park: cliffs, waterfall, river, giant trees | The river is power, a barrier and a flood |
| **Downtown, After the Pivot** | Post-apocalyptic San Francisco | Fog, steep streets, rooftops as roads |
| **The Data Center** | Endless server aisles | Cut its power to weaken waves |
| **The Backrooms** | Humming yellow halls that shift | Poor sightlines, scarce materials |

### The Old World

You arrive on open hills in the middle. [CONTENT.md](CONTENT.md#places) lists the places.

- **Turned.** Each run turns the whole map by a random quarter, so the city may be north one time and west the next. Landmarks keep their places relative to each other.
- **Dealt.** Downtown's twelve lots are shuffled: six towers, a garage, a square, and four of ten special buildings. A library, a school, a game store, a cinema, a museum, a clinic and so on. What is not downtown may stand alone in the country, next to motels, farms and a radio station.
- **Specials hold something for the pile.** Libraries and schools have books, museums art, game stores parts.
- **Made up.** The hills, the insides of buildings, the furniture, the wrecks and the loot change every run too.
- **Lay of the land, before turning:** the city, the power station, the gas station and houses to the east. A gorge with a bridge to the prison and the army base to the west. The lake and dam to the north. The open-pit mine and the slot canyons to the south.
- **Risk:** the best places are 130 to 210 m from the middle. Settling near one makes its loot easy and everything else far.
- **Water:** the lake and river can be swum. Slow going, no fighting chance.
- **Dark:** caves, mines and the dam get no daylight, so your torch comes on.

**Made-up buildings.** Most buildings come from one generator, `maker.gd`, so the insides change every run. It takes a lot, a number of storeys and a style, plus:

- **Loot:** quality (0 to 3), amount, which kinds, and where it hides: everywhere, better higher up, far from the door, or mostly in one windowless strongroom.
- **Look:** a shape (plain, corner missing, front court, stepping back as it rises, or any outline made of rectangles), and wear, from new to collapsed.

Sixteen styles so far: offices, flats, house, shops, library, arcade, workshop, barracks, cabin, school, game store, cinema, museum, clinic, motel, barn. A style decides walls, window rhythm, roof, and which rooms go on the ground, in the middle and at the top. Rooms decide their furniture and what loot suits them. Furniture never blocks a door, a stair or a route, so every room and all loot can be walked to. The same seed gives the same building.

To design one, open the sandbox, press B, move the sliders, then use *Copy recipe* and paste it into `architect.gd`. To add a style or a room, add a row to `STYLES` or `ROOMS`. To add a named building, add one to `SPECIALS` or `LONERS` in `architect.gd`.

`atlas.gd` shapes the land, `architect.gd` puts up the buildings and places the loot, `decor.gd` holds furniture and landmarks, and `world_map.gd` draws the map.

## Technical plan

- **Engine:** Godot 4. Move slow systems to C++ if profiling shows a need.
- **World:** chunked voxel grid with fast rebuilds when blocks change.
- **Networking:** the host runs enemies, blocks, power and the books. Players control their own movement and aim, which is fine for co-op.
- **Pathfinding:** shared maps for the whole horde, one per movement type (walk, climb, burrow), where walls cost time to breach. Flyers steer directly.
- **Power:** recalculated only when the grid changes.

**Main risks**

1. 100+ enemies synced over the network while the terrain changes.
2. Hordes that navigate any fortress without looking stupid.
3. The Doorway Device: see-through portals are expensive. Fallback is opaque ones.
4. Scope. This document holds far more than a first release needs.

## Build order

1. **Tech test.** 2 players, 100 enemies, breakable blocks, walking, climbing and flying. *Pass: smooth on a mid-range PC. Fail: reconsider the engine.*
2. **Fun test.** One map, foraging, ammo, gas generator, batteries, lights, one sentry, Signal, 4 enemies, 5 weapons including the Port One. *Pass: "one more generator?" starts arguments.*
3. **Siege.** Burrowers, bombers, more power tiers, the RSA Breaker, the Kernel Hacker and the Zero-Day.
4. **Readable combat.** See below.
5. **Steam.** Invites, the first new map, more Holdouts, progression.
6. **Later.** Remaining maps, eras and bosses.

### Roadmap: readable combat

**Noted, not started.** Fighting slop up close should feel like a souls-like: clear attacks you can learn, dodge and punish.

- **Attack animations.** Every enemy gets its own, in three parts: a wind-up you can read from its silhouette, the strike, and a recovery where it is open.
- **Patterns to learn.** Two or three moves per enemy, with fixed timing. Mix-ups come from which move, never from random delays. Bosses get longer strings and a new phase.
- **Hitboxes.** Damage comes from the moving fist, tail or ram, only during the strike. Being near is no longer enough, so stepping aside or jumping works.
- **Hurtboxes.** Separate body parts instead of one box per enemy, so where you hit matters.
- **Different weaknesses.** By body part (a Thought Leader's microphone, a Titan's wallet) and by damage type (burning, shock, blunt, blast). Armor that shrugs off one and hates another.
- **Hurt animations.** A flinch for small hits, a stagger for big ones, and a knockdown when its guard breaks, which leaves it wide open.
- **Fair in a crowd.** Only a few slop attack one player at a time, and wind-ups have a sound so you can react to what is behind you.

Today slop has a short shared wind-up and then hits anyone still close. Each enemy is one rigid model with one box, so this needs jointed models first. Attack timing has to travel over the network, so guests see the same wind-up the host does.

## Homage rules

- Original names, models, sounds and voice lines. Evoke; never copy or sample.
- No real company logos or real people as enemies.
- Get a legal review of names and silhouettes before the Steam page goes live.
- Check Steam's current AI content disclosure rules before release. A game about slop will be asked what it was made with, so have an honest answer ready.

## Open questions

1. Are Holdouts found fresh each run? *(proposed: yes, while unlocked survivors are permanent)*
2. Is proximity voice chat a launch feature? Deepfakes get much funnier with it.
3. Is any slop art actually AI-generated, or only styled to look like it?
