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

- **Loot:** 26 weapons, 25 pieces of gear in 4 slots, 23 stacking knick-knacks, 4 rarities. Crates and dug-up relics drop them. You carry 6 weapons.
- **Building:** 40 buildables. A run starts with the basics and learns the rest from blueprints, so every fort is different.
- **Digging:** trenches, tunnels and refilling. Weak spots double your speed. Veins of junk, tar and relics are buried around the map.
- **Siege:** from wave 3, Forward Deployed Engineers may build and repair works outside sentry range. The Hallucination Cannon shells your machines and walls, the Scaling Tower lets slop jump your wall, and the Content Mill prints more slop. The wave continues while they stand, for up to 3 minutes. Answer with the Potato Cannon (manned, known from the start) or Patio Trebuchet (automatic), or sally out: hits from up close do 2.5x damage and wrecks drop crates. The Vuvuzela gives the whole team a 15 second charge.
- **Horde:** 19 enemies and 3 siege works, in 11 wave themes. Each theme names its counter 25 seconds ahead, or straight away with a Ham Radio. Themes never repeat back to back.
- **Book tower:** 10 boxes. Slop grabs one each and runs; 58 m out it is gone. Kill the thief, pick the box up (you can carry 3) and walk it home. Explosions knock boxes loose, and the boss eats them. After a wave, a lost box may turn up in a far ruin. Losing them all ends the run.
- **Minds:** about once a second each enemy weighs the books, nearby players, turrets and machines, using its kind's priorities (`MINDS` in `foes.gd`) plus its own nerve. Hurting one makes it angry at you, anger fades, and it gives up on anyone it cannot reach. Only some of a crowd will chase the same player. Hits have a visible wind-up.
- **Map:** 256 m across, with ruins in three rings. Farther ruins are bigger and hold better loot.
- **Feedback:** things open, pop, fly and burst instead of vanishing. Chests show what you found on a card: take it or leave it. The HUD uses icons, and a compass marks the tower, stolen books and siege works.
- **Variety:** some runs get a "patch note" that changes one rule. Milestones permanently add items to the loot pool.

Different from the plan below, for now: the Zero-Day eats machines but does not turn turrets or split, and Prompt Bros, survivors, Holdouts and the other maps are not built.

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

1. **Drop in.** Open terrain, basic tools, and the book tower.
2. **Between waves.** Forage, build, craft, refuel. Small roaming groups keep trips tense.
3. **Wave.** The horde attacks from announced directions. New enemy types are teased one wave ahead.
4. **Final siege.** When the Singularity bar fills. Beat the boss to win.
5. **Endless mode.** Optional, after a win.

### Losing the books

| Stage | What happens | How to stop it |
|---|---|---|
| Grab | Slop at the tower takes a box | Walls, traps, killing it first |
| Getaway | It runs for the edge with the box overhead | Kill it; the box drops |
| Loose | A dropped box lies there until someone takes it | Get there before other slop does |

The run ends only when every box is gone. Dead players come back after a "CONTINUE?" countdown, or sooner if a teammate revives them.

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
- When it fills, the Hyperscaler arrives with the next wave. Beating it wins the run.

| Variant | Effect |
|---|---|
| **Fine-Tuned** (gold) | Larger, more than double health |
| **Overclocked** (red) | Much faster |
| **Open-Sourced** (green) | Releases two copies when it dies |

## Power

| Source | Upkeep | Signal | Catch |
|---|---|---|---|
| Hand crank / exercise bike | A player | Tiny | Occupies a teammate |
| Solar panels | None | Low | Daytime only, fragile |
| Car batteries | Recharge or swap | None | Storage only |
| Gas generator | Fuel runs | High | Loud, explodes |
| Stolen reactor | Rare coolant | Extreme | Meltdown |

| Tier | Runs |
|---|---|
| Low | Lights, radio, ammo press, health vending machine |
| Medium | Sentries, electric floors, chainsaw traps |
| High | Tesla coils, mounted railguns, shields |

- **Stolen GPUs** consume power. They unlock auto-aim and advanced crafting, and attract the most slop of anything you can own.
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
| Rare gear | Deep ruins, bosses, supply drops | Homage weapons, blueprints |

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

All maps share one 1 m block grid, so digging, building and breaching work everywhere.

| Map | Character | Twist |
|---|---|---|
| **Blocklandia** | Block-game pastiche | Open terrain, pure fort building. First map. |
| **Analog City** | Bombed-out ruins of the old world | Video stores and arcades, vertical platforming, best loot |
| **San Francisco** | Tech hub on steep hills | Robotaxis, campuses, fog |
| **The Data Center** | Endless server aisles | Cut its power to weaken waves |
| **The Backrooms** | Humming yellow halls that shift | Poor sightlines, scarce materials |

The last two need map streaming and harder pathfinding, so they come last.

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
2. **Fun test.** Blocklandia, foraging, ammo, gas generator, batteries, lights, one sentry, Signal, 4 enemies, 5 weapons including the Port One. *Pass: "one more generator?" starts arguments.*
3. **Siege.** Burrowers, bombers, more power tiers, the RSA Breaker, the Kernel Hacker and the Zero-Day.
4. **Steam.** Invites, Analog City, more Holdouts, the APM Rig, progression.
5. **Later.** Remaining maps, eras and bosses.

## Homage rules

- Original names, models, sounds and voice lines. Evoke; never copy or sample.
- No real company logos or real people as enemies.
- Get a legal review of names and silhouettes before the Steam page goes live.
- Check Steam's current AI content disclosure rules before release. A game about slop will be asked what it was made with, so have an honest answer ready.

## Open questions

1. Are Holdouts found fresh each run? *(proposed: yes, while unlocked survivors are permanent)*
2. Is proximity voice chat a launch feature? Deepfakes get much funnier with it.
3. Is any slop art actually AI-generated, or only styled to look like it?
