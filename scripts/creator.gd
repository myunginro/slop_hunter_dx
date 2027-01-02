extends PanelContainer
## The building creator, in the sandbox: B opens it. Every change puts up a new building in front of you.

const SHAPE_NAMES := {"any": "Surprise me", "box": "Plain box", "notch": "Corner missing", "court": "Front court", "step": "Steps back going up"}
const WHERE := {"even": "Everywhere", "climb": "Better higher up", "deep": "Far from the door", "hoard": "In one strongroom"}
const KINDS := {"": "A mix", "supply": "Ammo and medkits", "gear": "Weapons and gear", "tech": "Tower parts", "fuel": "Fuel", "scrap": "Scrap"}
const DIM := Color("9a9aa6")

var _seed := 1
var _style: OptionButton
var _shape: OptionButton
var _where: OptionButton
var _kind: OptionButton
var _bars := {} # name -> HSlider
var _facts: Label
var _wait := -1.0 # until the next rebuild, so dragging a slider doesn't rebuild on every pixel
var _built := false


func _init() -> void:
	var paper := Hud._panel(Color(.08, .08, .1, .95), Color(1, 1, 1, .12), 1)
	paper.set_content_margin_all(16)
	add_theme_stylebox_override("panel", paper)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 330
	v.add_theme_constant_override("separation", 7)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Hud._plain("BUILDING CREATOR", 21, Color("8fe6ff"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(Hud.keycap("B"))
	top.add_child(Hud._plain(" Close", 14, DIM))
	var names := {}
	for s: String in Maker.STYLES:
		names[s] = Maker.STYLES[s].name
	_style = _pick(v, "Style", names)
	_shape = _pick(v, "Shape", SHAPE_NAMES)
	_bar(v, "Width", 6, 40, 1, 22)
	_bar(v, "Depth", 6, 40, 1, 18)
	_bar(v, "Storeys", 1, 10, 1, 5)
	_bar(v, "Wear", 0, 1, .05, .35)
	v.add_child(HSeparator.new())
	_bar(v, "Loot quality", 0, 3, .25, 1.5)
	_bar(v, "Loot amount", 0, 3, .25, 1)
	_where = _pick(v, "Where", WHERE)
	_kind = _pick(v, "Mostly", KINDS)
	v.add_child(HSeparator.new())
	_facts = Hud._plain("", 14, Color("d8d8e0"))
	_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_facts.custom_minimum_size = Vector2(330, 62)
	v.add_child(_facts)
	var row := HBoxContainer.new()
	v.add_child(row)
	_button(row, "Another one", func() -> void:
		_seed = randi() % 100000
		_build())
	_button(row, "Go to the door", func() -> void:
		Game.inst.sandbox.visit(true)
		close())
	_button(row, "Copy recipe", func() -> void:
		DisplayServer.clipboard_set("Maker.new(self).make(%s)" % recipe())
		_facts.text = "Copied. Paste it into architect.gd and set lot and y to put this building on the map.")
	hide()


func _line(parent: Node, text: String, what: Control) -> void:
	var row := HBoxContainer.new()
	var l := Hud._plain(text, 15)
	l.custom_minimum_size.x = 104
	row.add_child(l)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.focus_mode = Control.FOCUS_NONE
	row.add_child(what)
	parent.add_child(row)


func _pick(parent: Node, text: String, options: Dictionary) -> OptionButton:
	var o := OptionButton.new()
	for key: String in options:
		o.add_item(options[key])
		o.set_item_metadata(o.item_count - 1, key)
	o.item_selected.connect(func(_i: int) -> void: _build())
	_line(parent, text, o)
	return o


func _bar(parent: Node, text: String, least: float, most: float, step: float, now: float) -> void:
	var s := HSlider.new()
	s.min_value = least
	s.max_value = most
	s.step = step
	s.value = now
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_line(parent, text, s)
	var l := Hud._plain(str(now) if step < 1 else str(int(now)), 15, Color("ffcf6a"))
	l.custom_minimum_size.x = 38
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.get_parent().add_child(l)
	s.value_changed.connect(func(x: float) -> void:
		l.text = str(snappedf(x, .01)) if step < 1 else str(int(x))
		_wait = .2)
	_bars[text] = s


func _button(parent: Node, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)


func open() -> void:
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not is_instance_valid(Game.inst.sandbox) or not Game.inst.sandbox.has_building():
		_build()
		Game.inst.sandbox.visit(false)


func close() -> void:
	if visible:
		hide()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Everything Maker needs, apart from where to put it.
func recipe() -> Dictionary:
	var o := {
		style = _style.get_selected_metadata(), storeys = int(_bars.Storeys.value), shape = _shape.get_selected_metadata(), wear = _bars.Wear.value,
		quality = _bars["Loot quality"].value, amount = _bars["Loot amount"].value, spread = _where.get_selected_metadata(), seed = _seed,
	}
	if _kind.get_selected_metadata():
		o.mix = {_kind.get_selected_metadata(): 8.0}
	return o


func _build() -> void:
	_wait = -1
	var made: Dictionary = Game.inst.sandbox.raise(Game.inst, recipe(), Vector2i(int(_bars.Width.value), int(_bars.Depth.value)))
	var rooms := {}
	for r: Dictionary in made.rooms:
		rooms[r.kind] = rooms.get(r.kind, 0) + 1
	var list := rooms.keys()
	list.sort_custom(func(a: String, b: String) -> bool: return rooms[a] > rooms[b])
	_facts.text = "%d storey%s, %d rooms, %d loot. %s" % [made.storeys, "" if made.storeys == 1 else "s", made.rooms.size(), made.spots,
		", ".join(list.map(func(k: String) -> String: return "%s %d" % [k, rooms[k]]))]


func _process(dt: float) -> void:
	if _wait > 0:
		_wait -= dt
		if _wait <= 0:
			_build()
