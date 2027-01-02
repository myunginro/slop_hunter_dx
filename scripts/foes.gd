class_name Foes
## Enemy stats, wave themes and per-run rule changes.

enum {
	WALKER, CLIMBER, FLYER, BOMBER, BOSS, LEADER, SCAMMER, APP, TRIAL, DEEPFAKE,
	MINER, RSA, TUNNELER, TREB, SCRAPER, ZERODAY, INFLUENCER, SPAM,
	ENGINEER, CANNON, TOWER, MILL,
	VIDEO, TITAN, CEO, BRAG, CONSENT, SPYWARE, TOKENS,
	SHAMBLER, SWIPER, PENTEST, CONSULTANT, RACK,
}
const BASIC := [SHAMBLER, SHAMBLER, SHAMBLER, WALKER, WALKER, SWIPER] # what there is always more of
## hit: damage to players. smash: damage to blocks. cost: share of the wave budget. mass: resists knockback.
static var LIST: Array = _fill([
	{name = "SLOPLINGS", hp = 45, tip = "They break the weakest wall on their route, so leave one on purpose and guard it."},
	{name = "LADDER CLIMBERS", hp = 60, speed = 3.6, h = 1.8, cost = 1.5, tip = "Straight over your walls, unless they are Firewalls. Knock them off with tennis balls."},
	{name = "DELIVERY CHERUBS", hp = 35, speed = 5.0, h = 1.1, cost = 1.5, tip = "They fly. Shoot them down or build a roof."},
	{name = "BURN-RATE STARTUPS", hp = 55, speed = 5.4, cost = 2, tip = "These unicorns explode against walls. Trenches and mines stop them early."},
	{name = "THE HYPERSCALER", boss = true, hp = 4200, speed = 1.1, h = 6.5, w = 2.0, mass = 99, tip = "It crushes straight through everything. Shoot it with all you have before it reaches the books."},
	{name = "THOUGHT LEADERS", hp = 70, speed = 3.0, h = 1.8, cost = 2, tip = "They throw motivational posts from a distance. Fight behind cover."},
	{name = "SCAM CALLERS", hp = 60, speed = 6.2, h = 1.8, hit = 4, cost = 2, tip = "They steal your scrap and run. Catch them to get it back."},
	{name = "SLOP APPS", hp = 130, speed = 3.0, h = 1.9, hit = 10, smash = 26, cost = 3, tip = "Each bursts into three Free Trials. Splash damage helps."},
	{name = "FREE TRIALS", hp = 20, speed = 6.0, h = .7, hit = 4, smash = 6, cost = .5, tip = "Cancel anytime. You cannot."},
	{name = "DEEPFAKES", hp = 90, speed = 6.4, h = 1.8, hit = 22, cost = 3, tip = "They look like a player. Real friends do not run straight at you."},
	{name = "DATA MINERS", hp = 80, speed = 3.4, h = 1.3, smash = 24, cost = 2.5, tip = "They tunnel under walls and pop up beside the books. Solid floors force them up early."},
	{name = "RSA BREAKERS", hp = 700, speed = 2.0, h = 2.4, w = .8, hit = 30, smash = 150, cost = 10, mass = 4, tip = "Battering rams. Lasers, cannons and trenches."},
	{name = "QUANTUM TUNNELERS", hp = 260, speed = 3.0, h = 2.1, w = .6, hit = 20, cost = 7, mass = 2.5, tip = "They flicker through walls. Hit them while solid, and guard the inside."},
	{name = "GPU TREBUCHETS", hp = 420, speed = 2.3, h = 2.4, w = .8, cost = 9, mass = 4, tip = "They shell you from range. Go out and get them."},
	{name = "SCRAPERS", hp = 70, speed = 5.0, h = 1.4, smash = 45, cost = 2, tip = "They go for your machines, not the books. Guard the generator."},
	{name = "THE ZERO-DAY", hp = 520, speed = 1.9, h = 2.0, w = .9, hit = 18, smash = 60, cost = 9, mass = 4, tip = "It eats running machines and grows. Firewalls hold it back. Or pull the plug and starve it."},
	{name = "INFLUENCERS", hp = 110, speed = 3.6, h = 1.9, cost = 3, tip = "They heal and hype everyone nearby. Take them out first."},
	{name = "SPAM", hp = 8, speed = 7.5, h = .5, hit = 3, smash = 3, cost = .35, tip = "Flying junk mail. Anything with a wide spread works."},
	{name = "FORWARD DEPLOYED ENGINEERS", hp = 75, speed = 3.6, h = 1.8, cost = 2.5, tip = "They build siege works outside your fort, and repair them. Shoot the crew before the work is finished."},
	# Siege works: built by engineers, never spawned on their own.
	{name = "HALLUCINATION CANNON", hp = 480, h = 2.2, w = 1.1, cost = 8, mass = 99, siege = true, tip = "It shells your machines and walls from beyond sentry range. Outshoot it with a Potato Cannon or Patio Trebuchet, or sally out: up close you wreck it 2.5x faster."},
	{name = "SCALING TOWER", hp = 850, speed = 1.3, h = 5.2, w = 1.2, cost = 9, mass = 99, siege = true, tip = "It rolls to your wall and slop jumps over from the top. Stop it with a long trench, walls over 5 high, or heavy fire."},
	{name = "CONTENT MILL", hp = 620, h = 2.6, w = 1.2, cost = 9, mass = 99, siege = true, tip = "It prints fresh slop until someone goes out there and wrecks it."},
	{name = "SLOP VIDEOS", hp = 70, speed = 3.8, h = 1.7, cost = 2, tip = "Autoplay: look at one and it drags your eyes back and slows your feet. Turn away hard, or shoot it. A stunned one is paused."},
	{name = "VENTURE CAPITAL TITANS", hp = 900, speed = 1.7, h = 3.3, w = .9, hit = 24, smash = 70, cost = 10, mass = 6, tip = "They fund nearby slop, which makes it bigger and faster. Kill the Titan and the bubble pops: everything it funded takes heavy damage."},
	{name = "THE VISIONARY", boss = true, hp = 3600, speed = 1.0, h = 7.0, w = 1.7, mass = 99, tip = "An AI CEO. Jump over the shockwave when it stomps, keep other slop away so it cannot heal from layoffs, and step aside when it pivots."},
	{name = "HUMBLEBRAGS", hp = 45, speed = 3.4, h = 1.5, cost = 1.5, tip = "Networking posts. Ignore one and it gets reposted. A single hit ends its reach, so tag them all."},
	{name = "CONSENT CHECKBOXES", hp = 30, speed = 5.6, h = 1.1, hit = 0, smash = 8, cost = 1, tip = "If one touches you, a pop-up covers your screen. Press the key shown to reject, or accept and lose scrap. Shoot them first."},
	{name = "SPYWARE", hp = 50, speed = 4.6, h = 1.3, hit = 5, cost = 2, tip = "Nearly invisible, and it tells all other slop where you are. Look for the shimmer. Hitting it or standing by a Work Light reveals it."},
	{name = "TOKEN COSTS", hp = 110, speed = 3.4, h = 1.5, w = .5, smash = 4, cost = 2.5, tip = "Nearby shots cost double ammo and your scrap drains away. Melee is free. Kill it for a full refund."},
	{name = "DOOMSCROLLERS", hp = 75, speed = 1.75, h = 1.7, hit = 12, smash = 12, cost = .6, mass = 1.2, tip = "Slow, and there are always more. They only look up when you are close. Do not let them pile up against a wall."},
	{name = "DATASET GOBLINS", hp = 28, speed = 5.6, h = 1.0, hit = 4, smash = 6, cost = .8, mass = .7, tip = "They want the pile, nothing else, and they sneak in where turrets cannot see. Shut the back door."},
	{name = "PEN TESTERS", hp = 95, speed = 4.4, h = 1.8, hit = 10, smash = 18, cost = 2.5, tip = "They study your base: cut the pole that feeds the most turrets, hack what is left, run for repairs when hurt, then take the books. A Firewall Appliance locks them out."},
	{name = "STRATEGY CONSULTANTS", hp = 120, speed = 3.2, h = 1.9, hit = 6, cost = 3, tip = "They hang back and tell the others what to do: rush an empty base, or go around a strong one. Take them out and the plan falls apart."},
	{name = "SERVER RACK", rack = true, hp = 1700, speed = 17.0, h = 7.5, w = 2.6, cost = 0, mass = 99, tip = "Waves drop out of it, and stolen books go up into it. It shoots at anyone who comes close. Bring it down and everything inside falls out."},
])

## What each kind cares about. books: stealing them. hate: going for players. sight: how close a player has to be.
## fort: going for machines and turrets. grabs: can carry a box. Anything missing uses BASE.
const MINDS := {
	CLIMBER: {books = 1.3, hate = .4, sight = 7.0},
	FLYER: {books = 1.3, hate = .35, sight = 7.0, fort = 0.0},
	BOMBER: {books = .8, hate = .9, sight = 8.0, grabs = false},
	LEADER: {books = .5, hate = 1.5, sight = 22.0, grabs = false},
	SCAMMER: {books = .6, hate = 1.5, sight = 40.0},
	APP: {books = .8, hate = .9, sight = 10.0},
	TRIAL: {books = .7, hate = 1.1, sight = 12.0},
	DEEPFAKE: {books = .3, hate = 3.0, sight = 60.0},
	MINER: {books = 1.5, hate = .2, sight = 5.0},
	RSA: {books = .9, hate = .2, sight = 5.0, fort = 1.0, grabs = false},
	TUNNELER: {books = 1.6, hate = .3, sight = 6.0},
	TREB: {hate = 0.0, grabs = false},
	SCRAPER: {books = .3, hate = .5, sight = 8.0, fort = 2.4, grabs = false},
	ZERODAY: {books = .3, hate = .6, sight = 7.0, fort = 2.4, grabs = false},
	INFLUENCER: {books = .5, hate = 0.0, grabs = false},
	SPAM: {books = .7, hate = 1.4, sight = 14.0, fort = 0.0, grabs = false},
	ENGINEER: {hate = .4, sight = 5.0, grabs = false},
	VIDEO: {books = .8, hate = 1.5, sight = 16.0},
	TITAN: {books = 1.1, hate = .6, sight = 8.0, grabs = false},
	BRAG: {books = .9, hate = .8, sight = 9.0},
	CONSENT: {books = .5, hate = 2.0, sight = 24.0, fort = 0.0, grabs = false},
	SPYWARE: {books = .3, hate = 0.0, grabs = false},
	TOKENS: {books = .4, hate = .9, sight = 12.0, fort = 2.0, grabs = false},
	SHAMBLER: {books = .9, hate = 1.4, sight = 9.0, fort = .1},
	SWIPER: {books = 2.4, hate = .1, sight = 3.0, fort = 0.0},
	PENTEST: {books = 1.1, hate = .3, sight = 6.0, fort = 0.0},
	CONSULTANT: {hate = 0.0, fort = 0.0, grabs = false},
	RACK: {hate = 0.0, grabs = false},
}

## counter is shown to players, so every theme has an answer they can plan for.
const THEMES: Array[Dictionary] = [
	{name = "SOFT LAUNCH", from = 1, mix = [WALKER], counter = "Walls and anything that shoots"},
	{name = "NETWORKING EVENT", from = 2, mix = [CLIMBER, CLIMBER, LEADER], counter = "Firewalls, tennis balls, cover"},
	{name = "THE GIG ECONOMY", from = 3, mix = [FLYER, FLYER, SPAM, SPAM], counter = "Roofs, sentries, wide spreads"},
	{name = "BURN RATE", from = 2, mix = [BOMBER, BOMBER, TRIAL], counter = "Trenches, mines, an outer wall"},
	{name = "DATA MINING", from = 3, mix = [MINER, MINER, SCRAPER], counter = "Brick floors, defenses near the books"},
	{name = "IDENTITY THEFT", from = 3, mix = [DEEPFAKE, SCAMMER, SCAMMER], counter = "Stay together, CAPTCHA Gates"},
	{name = "THE APP STORE", from = 4, mix = [APP, APP, TRIAL], counter = "Splash, fire, glue"},
	{name = "ENGAGEMENT BAIT", from = 4, mix = [INFLUENCER, LEADER, WALKER, WALKER], counter = "Pick off the influencers from range"},
	{name = "INFRASTRUCTURE WEEK", from = 5, mix = [RSA, TREB, WALKER, WALKER, WALKER], counter = "Lasers, cannons, going outside"},
	{name = "SECURITY BREACH", from = 5, mix = [ZERODAY, TUNNELER, SCRAPER], counter = "Firewalls, layered defense, less power"},
	{name = "FORWARD DEPLOYMENT", from = 4, mix = [ENGINEER, WALKER, WALKER, LEADER], counter = "Cannons and trebuchets, or sally out"},
	{name = "AUTOPLAY", from = 3, mix = [VIDEO, VIDEO, BRAG], counter = "Turn away, flash and stun them, tag every post"},
	{name = "TERMS OF SERVICE", from = 3, mix = [CONSENT, CONSENT, SPYWARE], counter = "Work Lights, wide spreads, reject all"},
	{name = "METERED BILLING", from = 4, mix = [TOKENS, SCRAPER, WALKER], counter = "Melee weapons, guards by your machines"},
	{name = "DIGITAL TRANSFORMATION", from = 4, mix = [CONSULTANT, PENTEST, SWIPER, SHAMBLER], counter = "Firewall Appliance, spare poles, no back door"},
	{name = "DATA HEIST", from = 3, mix = [SWIPER, SWIPER, SWIPER, SHAMBLER], counter = "Close the gaps, guards at the pile"},
	{name = "THE FEED", from = 2, mix = [SHAMBLER, SHAMBLER, SHAMBLER, VIDEO], counter = "Machine guns, fire, and enough ammo"},
	{name = "SERIES A", from = 5, mix = [TITAN, BOMBER, WALKER, WALKER], counter = "Gardens and glue, then pop the Titan"},
]

## Who roams the map. tier: how good a place has to be before they hang around it.
const BANDS: Array[Dictionary] = [
	{name = "Phone zombies", tier = 0, n = 4, mix = [SHAMBLER]},
	{name = "A tour group", tier = 0, n = 4, mix = [WALKER, SHAMBLER, WALKER]},
	{name = "Scouts", tier = 0, n = 3, mix = [SWIPER, WALKER]},
	{name = "A networking lunch", tier = 1, n = 4, mix = [LEADER, WALKER, CLIMBER]},
	{name = "Unicorns on holiday", tier = 1, n = 3, mix = [BOMBER, TRIAL, TRIAL]},
	{name = "Content creators", tier = 1, n = 4, mix = [INFLUENCER, VIDEO, SHAMBLER, SHAMBLER]},
	{name = "A call centre", tier = 2, n = 4, mix = [SCAMMER, DEEPFAKE, SHAMBLER]},
	{name = "An offsite", tier = 2, n = 5, mix = [APP, LEADER, CONSENT, SHAMBLER]},
	{name = "Due diligence", tier = 3, n = 5, mix = [TITAN, CONSULTANT, WALKER, SHAMBLER]},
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
	const BASE := {speed = 4.2, h = 1.5, w = .35, hit = 8, smash = 14, cost = 1.0, mass = 1.0, siege = false, boss = false, rack = false,
		books = 1.0, hate = 1.2, sight = 9.0, fort = .5, grabs = true}
	for i in list.size():
		var d: Dictionary = list[i]
		d.merge(MINDS.get(i, {}))
		d.merge(BASE)
	return list
