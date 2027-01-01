class_name Foes
## Enemy stats, wave themes and per-run rule changes.

enum {
	WALKER, CLIMBER, FLYER, BOMBER, BOSS, LEADER, SCAMMER, APP, TRIAL, DEEPFAKE,
	MINER, RSA, TUNNELER, TREB, SCRAPER, ZERODAY, INFLUENCER, SPAM,
}
## hit: damage to players. smash: damage to blocks. cost: share of the wave budget. mass: resists knockback.
static var LIST: Array = _fill([
	{name = "SLOPLINGS", hp = 45, tip = "They break the weakest wall on their route, so leave one on purpose and guard it."},
	{name = "LADDER CLIMBERS", hp = 60, speed = 3.6, h = 1.8, cost = 1.5, tip = "Straight over your walls, unless they are Firewalls. Knock them off with tennis balls."},
	{name = "DELIVERY CHERUBS", hp = 35, speed = 5.0, h = 1.1, cost = 1.5, tip = "They fly. Shoot them down or build a roof."},
	{name = "BURN-RATE STARTUPS", hp = 55, speed = 5.4, cost = 2, tip = "These unicorns explode against walls. Trenches and mines stop them early."},
	{name = "THE HYPERSCALER", hp = 4200, speed = 1.1, h = 6.5, w = 2.0, mass = 99, tip = "It crushes straight through everything. Shoot it with all you have before it reaches the Box."},
	{name = "THOUGHT LEADERS", hp = 70, speed = 3.0, h = 1.8, cost = 2, tip = "They throw motivational posts from a distance. Fight behind cover."},
	{name = "SCAM CALLERS", hp = 60, speed = 6.2, h = 1.8, hit = 4, cost = 2, tip = "They steal your scrap and run. Catch them to get it back."},
	{name = "SLOP APPS", hp = 130, speed = 3.0, h = 1.9, hit = 10, smash = 26, cost = 3, tip = "Each bursts into three Free Trials. Splash damage helps."},
	{name = "FREE TRIALS", hp = 20, speed = 6.0, h = .7, hit = 4, smash = 6, cost = .5, tip = "Cancel anytime. You cannot."},
	{name = "DEEPFAKES", hp = 90, speed = 6.4, h = 1.8, hit = 22, cost = 3, tip = "They look like a player. Real friends do not run straight at you."},
	{name = "DATA MINERS", hp = 80, speed = 3.4, h = 1.3, smash = 24, cost = 2.5, tip = "They tunnel under walls and pop up beside the Box. Solid floors force them up early."},
	{name = "RSA BREAKERS", hp = 700, speed = 2.0, h = 2.4, w = .8, hit = 30, smash = 150, cost = 10, mass = 4, tip = "Battering rams. Lasers, cannons and trenches."},
	{name = "QUANTUM TUNNELERS", hp = 260, speed = 3.0, h = 2.1, w = .6, hit = 20, cost = 7, mass = 2.5, tip = "They flicker through walls. Hit them while solid, and guard the inside."},
	{name = "GPU TREBUCHETS", hp = 420, speed = 2.3, h = 2.4, w = .8, cost = 9, mass = 4, tip = "They shell you from range. Go out and get them."},
	{name = "SCRAPERS", hp = 70, speed = 5.0, h = 1.4, smash = 45, cost = 2, tip = "They go for your machines, not the Box. Guard the generator."},
	{name = "THE ZERO-DAY", hp = 520, speed = 1.9, h = 2.0, w = .9, hit = 18, smash = 60, cost = 9, mass = 4, tip = "It eats running machines and grows. Firewalls hold it back. Or pull the plug and starve it."},
	{name = "INFLUENCERS", hp = 110, speed = 3.6, h = 1.9, cost = 3, tip = "They heal and hype everyone nearby. Take them out first."},
	{name = "SPAM", hp = 8, speed = 7.5, h = .5, hit = 3, smash = 3, cost = .35, tip = "Flying junk mail. Anything with a wide spread works."},
])

## counter is shown to players, so every theme has an answer they can plan for.
const THEMES: Array[Dictionary] = [
	{name = "SOFT LAUNCH", from = 1, mix = [WALKER], counter = "Walls and anything that shoots"},
	{name = "NETWORKING EVENT", from = 2, mix = [CLIMBER, CLIMBER, LEADER], counter = "Firewalls, tennis balls, cover"},
	{name = "THE GIG ECONOMY", from = 3, mix = [FLYER, FLYER, SPAM, SPAM], counter = "Roofs, sentries, wide spreads"},
	{name = "BURN RATE", from = 2, mix = [BOMBER, BOMBER, TRIAL], counter = "Trenches, mines, an outer wall"},
	{name = "DATA MINING", from = 3, mix = [MINER, MINER, SCRAPER], counter = "Brick floors, defenses near the Box"},
	{name = "IDENTITY THEFT", from = 3, mix = [DEEPFAKE, SCAMMER, SCAMMER], counter = "Stay together, CAPTCHA Gates"},
	{name = "THE APP STORE", from = 4, mix = [APP, APP, TRIAL], counter = "Splash, fire, glue"},
	{name = "ENGAGEMENT BAIT", from = 4, mix = [INFLUENCER, LEADER, WALKER, WALKER], counter = "Pick off the influencers from range"},
	{name = "INFRASTRUCTURE WEEK", from = 5, mix = [RSA, TREB, WALKER, WALKER, WALKER], counter = "Lasers, cannons, going outside"},
	{name = "SECURITY BREACH", from = 5, mix = [ZERODAY, TUNNELER, SCRAPER], counter = "Firewalls, layered defense, less power"},
]

## One of these may change the rules of a run.
const MODS: Array[Dictionary] = [
	{name = "", text = ""},
	{name = "MOON PATCH", text = "Low gravity for you"},
	{name = "CLEARANCE SALE", text = "Four random blueprints from the start"},
	{name = "GOLD RUSH", text = "Twice the crates, but the AI improves 25% faster"},
	{name = "GLASS CANNONS", text = "You deal and take 50% more damage"},
	{name = "ENSHITTIFICATION", text = "Half again as much slop, but it is flimsy"},
	{name = "FUEL CRISIS", text = "Jerrycans give half. Solar gives double"},
]
enum { M_NONE, M_MOON, M_SALE, M_GOLD, M_GLASS, M_SWARM, M_FUEL }


static func _fill(list: Array) -> Array:
	const BASE := {speed = 4.2, h = 1.5, w = .35, hit = 8, smash = 14, cost = 1.0, mass = 1.0}
	for d: Dictionary in list:
		d.merge(BASE)
	return list
