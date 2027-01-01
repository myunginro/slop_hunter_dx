class_name Unlocks
## Long-term progress, saved between runs. Locked items join the loot pool once earned.

const FILE := "user://unlocks.cfg"
## code -> [stat, amount needed, how to say it]
const LOCKS := {
	1007: ["tier", 3, "Survive until A.G.I."],
	1016: ["wins", 1, "Beat the Hyperscaler"],
	1025: ["machines", 15, "Build 15 machines in one run"],
	1024: ["launched", 40, "Finish 40 slop with falls and walls"],
	1018: ["wave", 4, "Reach wave 4"],
	1019: ["kills", 300, "Defeat 300 slop in total"],
	2005: ["wave", 8, "Reach wave 8"],
	2011: ["tier", 4, "Survive until Superintelligence"],
	2016: ["dug", 400, "Dig out 400 blocks in total"],
	2024: ["elites", 25, "Defeat 25 elites in total"],
	3020: ["wins", 1, "Beat the Hyperscaler"],
	3022: ["wins", 2, "Beat the Hyperscaler twice"],
}
const TOTALS := ["wins", "launched", "kills", "dug", "elites"] # add up; the rest keep their best
static var stats := {}
static var _loaded := false


static func _testing() -> bool:
	return OS.get_cmdline_user_args().has("--test")


static func _load() -> void:
	_loaded = true
	var c := ConfigFile.new()
	if not _testing() and c.load(FILE) == OK:
		stats = c.get_value("unlocks", "stats", {})


static func open(code: int) -> bool:
	if not _loaded:
		_load()
	return not LOCKS.has(code) or stats.get(LOCKS[code][0], 0) >= LOCKS[code][1]


## Returns the codes this just unlocked.
static func record(stat: String, value: int) -> Array:
	if not _loaded:
		_load()
	var before: int = stats.get(stat, 0)
	stats[stat] = before + value if stat in TOTALS else maxi(before, value)
	var fresh: Array = []
	for code: int in LOCKS:
		if LOCKS[code][0] == stat and before < LOCKS[code][1] and stats[stat] >= LOCKS[code][1]:
			fresh.append(code)
	return fresh


static func save() -> void:
	if _testing() or not _loaded:
		return
	var c := ConfigFile.new()
	c.set_value("unlocks", "stats", stats)
	c.save(FILE)
