class_name Tips
extends PanelContainer
## Tutorial cards. Lessons run in order and tick off when you do the thing.
## Alerts interrupt the first time something new happens. Progress is remembered between runs.

const FILE := "user://tips.cfg"

## id, title, text, check (true once the player has done it; empty = timed)
var _lessons: Array = [
	["move", "GETTING AROUND", "WASD to move, Shift to sprint, Space twice to double jump.", func(g: Game, me: Player) -> bool: return me.position.distance_to(g.box_pos) > 9],
	["forage", "FORAGE", "Grab glowing supplies with E. Chop trees with the pickaxe for wood. Close supplies run out, so go farther each time.", func(g: Game, _me: Player) -> bool: return g.taken > 0],
	["wall", "BUILD WALLS", "Q opens build mode. Pick with 1-9 or the wheel, click to place. Protect the Box: lose it and the run ends.", func(g: Game, _me: Player) -> bool: return g.built.has(World.PLANK) or g.built.has(World.BRICK)],
	["dig", "DIG IN", "Hit the ground with the pickaxe to carve trenches and tunnels. Slop falls in and has to climb out. Aim for the glowing spot for double speed. Look for circuit boards, tar and gold underground.", func(g: Game, _me: Player) -> bool: return g.stash.dirt >= 6],
	["gen", "MAKE POWER", "Place a Gas Generator, then press E on it to pour in fuel. It gives 20 power.", func(g: Game, _me: Player) -> bool: return g.power.supply > 0],
	["use", "USE POWER", "Machines within 9 m wire themselves together. Add a Sentry (6 power) or a Work Light (2).", func(g: Game, _me: Player) -> bool: return g.power.demand > 0],
	["signal", "SIGNAL (pink bar)", "Generators are loud. High Signal means bigger waves, nastier slop, shorter breaks and a faster Singularity. Press E on a generator to go quiet."],
	["doom", "THE SINGULARITY (top bar)", "The AI improves itself all run long. Each stage makes slop tougher. When it fills, the final boss comes. Beat it to win."],
	["port", "THE PORT ONE", "Press 2. Hits raise a slop's %, and higher % means it flies farther. Every third hit is a smash. Knock them into walls!", func(g: Game, _me: Player) -> bool: return g.enemies.values().any(func(e: Enemy) -> bool: return e.pct > 25)],
	["stats", "COMPARE WEAPONS", "Hold Tab to see your weapons, gear and stats. In build mode it lists every blueprint you know."],
	["loot", "LOOT", "Crates hold weapons, gear, gadgets (F), knick-knacks that stack forever, and blueprints for new things to build. Color shows rarity."],
	["battery", "SPARE POWER", "Car Batteries soak up extra power and keep the lights on when a generator runs dry. They are silent."],
]
var _alerts := {
	"wave": ["SLOP INCOMING", "They attack from the direction announced. Walkers break the weakest wall on their route, so leave one on purpose and guard it."],
	"scan": ["THEY'RE SCANNING THE BOX", "Clear the slop around it. The blue bar drains when nobody is touching the Box. At 100% they set it on fire."],
	"burn": ["PUT IT OUT", "Stand next to the Box and hold E."],
	"brownout": ["BROWNOUT", "You are using more power than you make, so everything shut off. Add fuel, a generator or batteries."],
	"elite1": ["FINE-TUNED SLOP", "Gold and huge: more than twice the health. Raise its % and launch it."],
	"elite2": ["OVERCLOCKED SLOP", "Red and much faster. Slow it down with walls."],
	"elite3": ["OPEN-SOURCED SLOP", "Green: it releases two copies when it dies. Use splash or discs."],
	"boss": ["THE HYPERSCALER", "It crushes straight through everything. Shoot it with all you have before it reaches the Box."],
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
