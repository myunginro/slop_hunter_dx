extends SceneTree
## Writes CONTENT.md from the game's data tables. Run after changing items, builds, foes or unlocks:
##   godot --headless --path . -s res://tools/catalog.gd

const KINDS := {dig = "Tool", melee = "Melee", gun = "Gun", shot = "Projectile", cone = "Cone", apm = "Gun", vape = "Taunt"}
const SLOTS := {head = "Head", body = "Body", feet = "Feet", gadget = "Gadget (F key)"}
var _out := PackedStringArray()


func _initialize() -> void:
	_say("# Content list\n")
	_say("Everything in the game right now. **Generated from the game's data, so don't edit it by hand:** your changes would be overwritten. New ideas go in [IDEAS.md](IDEAS.md).\n")
	_say("Use the IDs when suggesting things, like \"a W13 that freezes\" or \"E5 should fear B30\". Add new entries at the end of a table in the code so existing IDs keep their meaning.\n")
	_say("| Section | Count | Data lives in |\n|---|---|---|")
	var weapons := Items.WEAPONS.filter(func(w: Dictionary) -> bool: return w.rarity >= 0)
	for row: Array in [["Weapons", weapons.size(), "items.gd"], ["Gear", Items.GEAR.size(), "items.gd"], ["Knick-knacks", Items.KNACKS.size(), "items.gd"],
			["Buildables", Builds.LIST.size(), "builds.gd"], ["Tower upgrades", Stacks.LIST.size(), "stacks.gd"], ["Enemies", Foes.LIST.size(), "foes.gd"], ["Wave themes", Foes.THEMES.size(), "foes.gd"],
			["Run modifiers", Foes.MODS.size() - 1, "foes.gd"], ["Unlocks", Unlocks.LOCKS.size(), "unlocks.gd"], ["Roaming bands", Foes.BANDS.size(), "foes.gd"], ["Places", Architect.ABOUT.size() + Architect.SPECIALS.size() + Architect.LONERS.size(), "architect.gd"]]:
		_say("| [%s](#%s) | %d | `scripts/%s` |" % [row[0], row[0].to_lower().replace(" ", "-"), row[1], row[2]])
	_weapons()
	_gear()
	_knacks()
	_builds()
	_stacks()
	_foes()
	_waves()
	_unlocks()
	_places()
	var f := FileAccess.open("res://CONTENT.md", FileAccess.WRITE)
	f.store_string("\n".join(_out) + "\n")
	f.close()
	print("Wrote CONTENT.md")
	quit()


func _say(line: String) -> void:
	_out.append(line)


func _row(cells: Array) -> void:
	_say("| " + " | ".join(cells.map(func(c: Variant) -> String: return str(c).replace("|", "/").replace("\n", " "))) + " |")


func _head(title: String, note: String, cols: Array) -> void:
	_say("\n## %s\n\n%s\n" % [title, note])
	_cols(cols)


func _cols(cols: Array) -> void:
	_row(cols)
	_say("|" + "---|".repeat(cols.size()))


func _weapons() -> void:
	_head("Weapons", "You start with W0, W1 and W2 and carry up to %d. Damage/s assumes every hit lands. *Locked* ones must be unlocked first." % Items.BAG,
		["ID", "Name", "Rarity", "Type", "Damage/s", "Range", "Ammo", "What's special", "Flavor"])
	for i in Items.WEAPONS.size():
		var w: Dictionary = Items.WEAPONS[i]
		if w.rarity < 0: # projectiles fired by other things
			continue
		var ammo := "free" if w.ammo == 0 else ("%d per shot" % w.ammo if w.ammo_every == 1 else "%d per %d shots" % [w.ammo, w.ammo_every])
		_row(["W%d" % i, "**%s**" % w.name, "Starter" if i <= Items.PISTOL else _rarity(Items.WEAPON, i, w), KINDS[w.kind], Items.dps(w),
			"flies" if w.kind == "shot" else "-" if w.reach <= 0 else "%s m" % String.num(w.reach), ammo, w.special, w.tip])


func _gear() -> void:
	_head("Gear", "One per slot.", ["ID", "Name", "Slot", "Rarity", "Effect", "Flavor"])
	for i in Items.GEAR.size():
		var g: Dictionary = Items.GEAR[i]
		var effect := _stats(g.add) if g.slot != "gadget" else "%d s cooldown" % g.cool
		_row(["G%d" % i, "**%s**" % g.name, SLOTS[g.slot], _rarity(Items.WEAR, i, g), effect, g.tip])


func _knacks() -> void:
	_head("Knick-knacks", "Small bonuses that stack without limit.", ["ID", "Name", "Rarity", "Effect", "In-game text"])
	for i in Items.KNACKS.size():
		var k: Dictionary = Items.KNACKS[i]
		_row(["K%d" % i, "**%s**" % k.name, _rarity(Items.KNACK, i, k), _stats(k.add), k.tip])


func _builds() -> void:
	_head("Buildables", "*Starter* ones are known from the beginning. The rest are learned from blueprints each run, except *Found* ones: you come across the machine itself out in the world, carry it home and place it. Guns that take ammo start partly loaded; refill them with E or an Ammo Pile. Machines that shoot or make power can be improved three times with the wrench (F).",
		["ID", "Name", "Found", "Cost", "Health", "Power use", "Ammo it holds", "Signal", "What it does"])
	for i in Builds.LIST.size():
		var b: Dictionary = Builds.LIST[i]
		_row(["B%d" % i, "**%s**" % b.name, "On tall buildings" if b.hidden else "Found, " + Items.RARITY[b.rarity] if b.found else "Starter" if b.start else _rarity(Items.PLAN, i, b), "-" if b.found or b.hidden else Items.cost_text(b.cost) + (" a square" if b.upgrade else ""),
			"-" if b.block == World.FILL or b.tool else b.hp, b.use if b.use else "-", b.mag if b.mag else "-", "+%d" % b.loud if b.loud else "-", b.tip])


func _stacks() -> void:
	_head("Tower upgrades", "Built at the book tower, for the whole team and for one run. They only work while the tower has fuel. *The pile must hold* things are never used up. Lit, the tower itself adds %d Signal and gives %d power." % [int(Stacks.LOUD), int(Stacks.OUTPUT)],
		["ID", "Name", "Tree", "Needs first", "The pile must hold", "Cost", "Signal", "What it does"])
	for i in Stacks.LIST.size():
		var u: Dictionary = Stacks.LIST[i]
		var up := Stacks.parent(i)
		@warning_ignore("integer_division")
		_row(["U%d" % i, "**%s**" % u.name, Stacks.TREES[i / 5].name, "-" if up < 0 else "U%d" % up, Items.cost_text(u.need) if u.need else "-", Items.cost_text(u.cost), "+%d" % u.loud if u.loud else "-", u.tip])


func _foes() -> void:
	_head("Enemies", "Base stats; they grow with the Singularity. *Cost* is how much of a wave's budget one takes. *Goes for* is its first choice. *Notices you* is roughly how close you can get before it may come after you instead; hurting it makes it angrier.",
		["ID", "Name", "Health", "Speed", "Damage to you", "Damage to walls", "Cost", "Goes for", "Notices you", "Steals books", "Behavior and counter"])
	for i in Foes.LIST.size():
		var e: Dictionary = Foes.LIST[i]
		if e.boss or e.siege or e.rack: # these don't use the shared behavior or contact damage
			_row(["E%d" % i, "**%s**" % _name(e.name), e.hp, e.speed if i != Foes.CANNON and i != Foes.MILL else "-", "-", "-",
				"-", "Books (boss)" if e.boss else "Carrying the wave" if e.rack else "Siege work", "-", "no", e.tip])
		else:
			_row(["E%d" % i, "**%s**" % _name(e.name), e.hp, e.speed, e.hit, e.smash, e.cost, _likes(i, e), "%d m" % e.sight if e.hate > 0 else "never", "yes" if e.grabs else "no", e.tip])
	_say("\n**Elite versions** of most enemies appear as the Singularity grows: Fine-Tuned (bigger, 2.4x health), Overclocked (60% faster) and Open-Sourced (leaves copies when it dies).")


func _likes(i: int, e: Dictionary) -> String:
	match i: # kinds with a job of their own
		Foes.TREB: return "Your fort, from range"
		Foes.ENGINEER: return "Building siege works"
		Foes.INFLUENCER: return "Hyping other slop"
		Foes.SPYWARE: return "Watching players"
		Foes.PENTEST: return "Poles, power and guns, then books"
		Foes.CONSULTANT: return "Directing other slop"
	# Same rules as Enemy._think: some seek machines, some see players from afar, the rest want the books.
	if e.fort > 1:
		return "Machines"
	return "Players" if e.sight >= 20 else "Books"


func _name(caps: String) -> String:
	var words := PackedStringArray()
	for word in caps.split(" "):
		var parts := PackedStringArray()
		for part in word.split("-"):
			parts.append(part if part in ["RSA", "GPU"] else part.left(1) + part.substr(1).to_lower())
		words.append("-".join(parts))
	return " ".join(words)


func _waves() -> void:
	_head("Wave themes", "Each wave gets one. The counter is shown to players before it arrives.", ["ID", "Name", "From wave", "Mostly", "Counter"])
	for i in Foes.THEMES.size():
		var t: Dictionary = Foes.THEMES[i]
		var names := {}
		for k: int in t.mix:
			names["%s (E%d)" % [_name(Foes.LIST[k].name), k]] = true
		_row(["T%d" % i, "**%s**" % _name(t.name), t.from, ", ".join(names.keys()), t.counter])
	_head("Roaming bands", "Who you run into between places. Each place has one, and so do a few stretches of open country. Kill them all and new ones turn up 2 to 4 minutes later, where nobody can see it happen.", ["ID", "Name", "From loot level", "About how many", "Who"])
	for i in Foes.BANDS.size():
		var b: Dictionary = Foes.BANDS[i]
		var who := {}
		for k: int in b.mix:
			who["%s (E%d)" % [_name(Foes.LIST[k].name), k]] = true
		_row(["P%d" % i, "**%s**" % b.name, b.tier, "%d to %d" % [b.n, b.n + 2], ", ".join(who.keys())])
	_head("Run modifiers", "Some runs get one \"patch note\" that changes a rule.", ["ID", "Name", "Effect"])
	for i in range(1, Foes.MODS.size()):
		_row(["M%d" % i, "**%s**" % _name(Foes.MODS[i].name), Foes.MODS[i].text])


func _unlocks() -> void:
	_head("Unlocks", "Permanent: earn it once and the item can drop in every later run.", ["Item", "How to unlock"])
	for code: int in Unlocks.LOCKS:
		@warning_ignore("integer_division")
		_row(["%s%d **%s**" % [["", "W", "G", "K", "B"][code / 1000], code % 1000, Items.info(code).name], Unlocks.LOCKS[code][2]])


func _places() -> void:
	_head("Places", "Named areas on the map (M). The whole map is turned a random way each run, and the insides, loot and furniture change too. The buildings in the second table are dealt out anew every run: four of them downtown, and up to eight of the rest on their own in open country. Loot level 1 to 3 is the number of dots on the map: higher means rarer chests, and graphics cards only lie in level 3 or high up in level 2. Distance is from where you start.",
		["ID", "Name", "Loot level", "Distance", "Loot spots", "What is there"])
	var w := World.new()
	w.generate(1999)
	for i in w.places.size():
		var p := w.places[i]
		if not p.get("minor", false):
			_row(["L%d" % i, "**%s**" % p.name, p.tier, "%d m" % roundi(Vector2(p.at.x - 256, p.at.z - 256).length()), p.spots.size(), Architect.ABOUT[p.name]])
	w.free()
	_say("")
	_cols(["ID", "Building", "Where", "Storeys", "Always has for the pile"])
	for i in Architect.SPECIALS.size() + Architect.LONERS.size():
		var own := i >= Architect.SPECIALS.size()
		var it: Dictionary = Architect.LONERS[i - Architect.SPECIALS.size()] if own else Architect.SPECIALS[i]
		var has := {}
		for k: int in it.holds:
			has[k] = has.get(k, 0) + 1
		_row(["S%d" % i, "**%s**" % it.name, "Open country" if own else "Downtown or open country", it.n, ", ".join(has.keys().map(func(k: int) -> String: return "%s x%d" % [Items.PROPS[k].plural, has[k]])) if has else "-"])


func _rarity(category: int, i: int, d: Dictionary) -> String:
	return Items.RARITY[d.rarity] + (", *locked*" if Unlocks.LOCKS.has(category * 1000 + i) else "")


func _stats(add: Dictionary) -> String:
	const NAMES := {hp = "max health", armor = "armor", regen = "health/s", shield = "shield", jumps = "extra jumps", quiet = "quieter Signal", luck = "luck", leech = "health per kill",
		rate = "% attack speed", speed = "% move speed", gun = "% ranged damage", melee = "% melee damage", forage = "% foraging", jump = "% jump height",
		dig = "% digging", crit = "% critical chance", thrift = "% chance of free ammo", cheap = "% chance of free building", knock = "% knockback",
		pop = "% chance to explode", zap = "% chance to chain lightning", ignite = "% chance to burn", chill = "% chance to slow"}
	var s := PackedStringArray()
	for k: String in add:
		var n: String = NAMES.get(k, k)
		s.append("%s%s%s" % ["+" if add[k] > 0 else "", add[k], n if n.begins_with("%") else " " + n])
	return ", ".join(s)
