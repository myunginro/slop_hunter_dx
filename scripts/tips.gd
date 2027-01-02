class_name Tips
extends PanelContainer
## Tutorial cards. Lessons run in order and tick off when you do the thing.
## Alerts interrupt the first time something new happens. Progress is remembered between runs.

const FILE := "user://tips.cfg"

## id, title, text, check (true once the player has done it; empty = timed)
var _lessons: Array = [
	["move", "GETTING AROUND", "WASD to move, Shift to sprint, Space twice to double jump.", func(g: Game, me: Player) -> bool: return me.position.distance_to(g._start) > 9 or g.stacks != null],
	["map", "FIND A HOME", "The team's books are on your back. Press M for the map and look for a good place: near loot, with few ways in. The dots show how good the loot is.", func(g: Game, me: Player) -> bool: return g.stacks != null or not g.place_at(me.position).is_empty()],
	["base", "SET THE BOOKS DOWN", "Hold T where the base should be. It needs open sky and level ground. Press E on a friend to give them the books instead. When the clock runs out, the pile goes wherever you stand.", func(g: Game, _me: Player) -> bool: return g.stacks != null],
	["forage", "FORAGE", "Grab supplies with E and chop trees with the pickaxe for wood. Bands of slop roam the map, and new ones come back after a few minutes.", func(g: Game, _me: Player) -> bool: return g.taken > 0],
	["keep", "GROW THE PILE", "Books, RAM, graphics cards, art and rescued experts go on your back. Walk them to the pile. They are never spent: having enough of them unlocks upgrades. But a better pile draws more slop.", func(g: Game, _me: Player) -> bool: return g.hoard.values().any(func(n: int) -> bool: return n > 0) or g.books > Game.BOOKS],
	["wall", "BUILD WALLS", "Q takes out your wrench. Pick a piece with 1-9 or by scrolling, R turns it, click to mark it out. Keep clicking to hammer it together. Hold right click to take things apart.", func(g: Game, _me: Player) -> bool: return g.built.has(World.PLANK)],
	["better", "MAKE IT LAST", "Aim at a wall with the wrench and press F to upgrade it: scrap wood, brick, car doors, firewall, concrete. Hit damaged pieces to mend them.", func(g: Game, _me: Player) -> bool: return g.built.has(World.BRICK)],
	["high", "BUILD UP", "Everything has weight. Floors hang off walls, pillars and beams; get up with stairs or ladders. A yellow outline means it would fall: add a pillar or weld it with the Welding Torch.", func(g: Game, _me: Player) -> bool: return g.built.has(World.FLOOR0)],
	["dig", "DIGGING IS WORK", "Dirt takes a shovel, and there is one somewhere close to where you started. After a metre or two you hit rock, and rock takes the pickaxe and a lot of time. Nothing gets through asphalt or concrete.", func(g: Game, _me: Player) -> bool: return g.stash.dirt >= 6],
	["tower", "THE BOOK TOWER", "It runs on fuel. Press E next to it and pour some in. Lit, it gives 8 power to machines within 9 m, and everything on its three trees works.", func(g: Game, _me: Player) -> bool: return g.stacks != null and not g.stacks.owned.is_empty()],
	["gen", "MAKE POWER", "Place a Gas Generator, then press E on it to pour in fuel. It gives 20 power.", func(g: Game, _me: Player) -> bool: return not g.power.active(World.GEN).is_empty()],
	["use", "USE POWER", "Machines within 9 m wire themselves together, and Power Poles reach 24 m to the next one. Guns go first when power is short, and anything left over charges batteries. Aim the wrench at a turret and press F to improve it: it hits harder, and draws more.", func(g: Game, _me: Player) -> bool: return g.power.demand > 0],
	["ammo", "FEED THE GUNS", "Bullet turrets use little power but need ammo. Press E on one to top it up, or put an Ammo Pile within 12 m. Lasers and plasma need no ammo, only a lot of power.", func(g: Game, _me: Player) -> bool: return g.built.has(World.CACHE) or g.power.machines.values().any(func(m: Dictionary) -> bool: return m.info.mag > 0 and m.fill > m.info.mag * .6)],
	["signal", "SIGNAL (pink bar)", "The tower and generators are loud. High Signal means bigger waves, nastier slop, shorter breaks and a faster Singularity. Press E on a generator to go quiet."],
	["doom", "THE SINGULARITY (top bar)", "The AI improves itself all run long. Each stage makes slop tougher. When it fills, the final boss comes. Beat it to win."],
	["port", "THE PORT ONE", "Press 2. Hits raise a slop's %, and higher % means it flies farther. Every third hit is a smash. Knock them into walls!", func(g: Game, _me: Player) -> bool: return g.enemies.values().any(func(e: Enemy) -> bool: return e.pct > 25)],
	["stats", "YOUR STUFF", "Tab opens your inventory: compare, rearrange and drop things, or pick a blueprint. The slop does not wait while you look."],
	["loot", "LOOT", "Open chests with E. Take what you like, or press X to leave it for a friend. Taller light means rarer."],
	["battery", "SPARE POWER", "Car Batteries soak up extra power and keep the lights on when a generator runs dry. They are silent."],
]
var _alerts := {
	"wave": ["SLOP INCOMING", "Server racks fly in from the direction announced and drop troops. They shoot at anyone who comes close, but a wrecked rack drops nobody. Walkers break the weakest wall on their route, so leave one on purpose and guard it."],
	"steal": ["STOP THIEF", "Slop grabs a box and runs. It is heading for a server rack. Take it down and carry the thing back to the pile. If it gets there, wreck the rack before it flies off. Blinking marks on the compass show where stolen books are."],
	"dry": ["OUT OF AMMO", "A turret just clicked. Press E on it to load it from your own ammo, or build an Ammo Pile near it."],
	"dark": ["THE TOWER WENT DARK", "All its upgrades stop until someone pours in more fuel. Press E next to it."],
	"brownout": ["BROWNOUT", "You are using more power than you make. Comforts shut off first and guns last. Add fuel, a generator or batteries."],
	"elite1": ["FINE-TUNED SLOP", "Gold and huge: more than twice the health. Raise its % and launch it."],
	"elite2": ["OVERCLOCKED SLOP", "Red and much faster. Slow it down with walls."],
	"elite3": ["OPEN-SOURCED SLOP", "Green: it releases two copies when it dies. Use splash or discs."],
}
var _seen := {}
var _now := ""
var _alert := false
var _age := 0.0
var _gap := 0.0
var _title: Label
var _text: Label
var _off := false


func _init() -> void:
	var c := ConfigFile.new()
	if not OS.get_cmdline_user_args().has("--test") and c.load(FILE) == OK:
		_seen = c.get_value("tips", "seen", {})
	var style := StyleBoxFlat.new()
	style.bg_color = Color("efe6cd") # index card
	style.border_color = Color("c8483a")
	style.border_width_top = 5
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)
	custom_minimum_size.x = 300
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.add_theme_color_override("font_color", Color("8f2f24"))
	v.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 276
	_text.add_theme_font_size_override("font_size", 14)
	_text.add_theme_color_override("font_color", Color("2c2a28"))
	v.add_child(_text)
	hide()


## H: hides tips, or brings them all back from the start.
func toggle() -> void:
	_off = not _off
	hide()
	_now = ""
	if not _off:
		_seen.clear()
		_save()


func alert(id: String) -> void:
	if id.begins_with("foe") and not _alerts.has(id):
		var f: Dictionary = Foes.LIST[int(id.trim_prefix("foe"))]
		_alerts[id] = [f.name, f.tip]
	if not _off and not _seen.has(id) and _alerts.has(id) and not (_alert and _now != ""):
		_alert = true
		_show(id, _alerts[id][0], _alerts[id][1])


func _show(id: String, title: String, text: String) -> void:
	_now = id
	_age = 0
	_title.text = title
	_text.text = text + "\n\nH: hide tips"
	reset_size()
	show()
	Sfx.ui("place")


func _finish() -> void:
	_seen[_now] = true
	_save()
	_now = ""
	_alert = false
	_gap = 1.2
	hide()


func _save() -> void:
	if OS.get_cmdline_user_args().has("--test"):
		return
	var c := ConfigFile.new()
	c.set_value("tips", "seen", _seen)
	c.save(FILE)


func refresh(g: Game, me: Player, dt: float) -> void:
	if _off or me.frozen:
		return
	_age += dt
	_gap -= dt
	if _now != "":
		if _alert:
			if _age > 9:
				_finish()
			return
		for l: Array in _lessons:
			if l[0] == _now and _age > 2.5 and (l[3].call(g, me) if l.size() > 3 else _age > 11):
				Sfx.ui("take")
				_finish()
				return
		return
	if _gap > 0:
		return
	for l: Array in _lessons:
		if _seen.has(l[0]) or (l[0] == "port" and g.enemies.is_empty()):
			continue
		_alert = false
		_show(l[0], l[1], l[2])
		return
