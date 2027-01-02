extends ColorRect
## E at the book tower: feed the stove and spend what you found on the five upgrade trees.
## The game does not pause.

const DIM := Color("9a9aa6")
const TILE := 72.0
const COLUMN := Vector2(172, 384)
## Where the five upgrades of a tree sit in its column: root, two branches, and their ends.
const SPOTS: Array[Vector2] = [Vector2(50, 34), Vector2(6, 152), Vector2(94, 152), Vector2(6, 270), Vector2(94, 270)]

var _picked := 0
var _key := ""
var _fuel: ProgressBar
var _facts: Label
var _pour: Button
var _bank: Button
var _parts: HBoxContainer
var _tiles: Array[Tile] = []
var _detail: VBoxContainer


class Tile extends Panel:
	var menu: Control
	var id := 0

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if e.double_click:
				menu.buy()
			else:
				menu.pick(id)


## The lines between upgrades. Lit up once the one above is built.
class Column extends Control:
	var tree := 0

	func _draw() -> void:
		var s := Game.inst.stacks
		if s == null:
			return
		for k in range(1, 5):
			var id := tree * 5 + k
			var up := Stacks.parent(id) % 5
			var half := Vector2(TILE, TILE) * .5
			var from := SPOTS[up] + Vector2(half.x, TILE + 33) # below its name
			var to := SPOTS[k] + half
			var on: bool = Stacks.parent(id) in s.owned
			var mid := to.y - half.y - 8
			draw_polyline([from, Vector2(from.x, mid), Vector2(to.x, mid), to], Stacks.TREES[tree].color if on else Color(1, 1, 1, .16), 3)


func _init() -> void:
	color = Color(0, 0, 0, .55)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mid)
	var panel := PanelContainer.new()
	var paper := Hud._panel(Color(.08, .08, .1, .97), Color(1, 1, 1, .12), 1)
	paper.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", paper)
	mid.add_child(panel)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 12)
	panel.add_child(all)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	all.add_child(top)
	top.add_child(Hud._plain("THE BOOK TOWER", 24, Color("ffcf6a")))
	_fuel = ProgressBar.new()
	_fuel.show_percentage = false
	_fuel.custom_minimum_size = Vector2(190, 22)
	_fuel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fuel.add_theme_stylebox_override("fill", Hud._panel(Color("e0782e")))
	_fuel.add_theme_stylebox_override("background", Hud._panel(Color(0, 0, 0, .6), Color(1, 1, 1, .2), 1))
	top.add_child(_fuel)
	var tag := Hud._plain("", 14)
	tag.name = "Tag"
	_fuel.add_child(tag)
	tag.set_anchors_preset(Control.PRESET_FULL_RECT)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pour = _button(top, "", func() -> void: Game.inst.req_stoke.rpc_id(1))
	_bank = _button(top, "", func() -> void: Game.inst.req_bank.rpc_id(1))
	_facts = Hud._plain("", 16, Color("d8d8e0"))
	top.add_child(_facts)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(Hud.keycap("E"))
	top.add_child(Hud._plain("Close", 15, DIM))
	_parts = HBoxContainer.new()
	_parts.add_theme_constant_override("separation", 6)
	all.add_child(_parts)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	all.add_child(cols)
	for t in Stacks.TREES.size():
		var c := Column.new()
		c.tree = t
		c.custom_minimum_size = COLUMN
		cols.add_child(c)
		var title := Hud._plain(Stacks.TREES[t].name, 18, Stacks.TREES[t].color)
		title.size = Vector2(COLUMN.x, 26)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(title)
		for k in 5:
			var tile := Tile.new()
			tile.menu = self
			tile.id = t * 5 + k
			tile.position = SPOTS[k]
			tile.size = Vector2(TILE, TILE)
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			c.add_child(tile)
			var l := Hud._plain(Stacks.LIST[tile.id].name, 12)
			l.name = "Name"
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_constant_override("line_spacing", -3)
			l.position = Vector2(-7, TILE + 1)
			l.size = Vector2(TILE + 14, 32)
			tile.add_child(l)
			_tiles.append(tile)
	_detail = VBoxContainer.new()
	_detail.custom_minimum_size = Vector2(228, 0)
	_detail.add_theme_constant_override("separation", 8)
	cols.add_child(_detail)
	hide()


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func open() -> void:
	_key = ""
	for tile in _tiles: # photographed once, the first time anybody looks
		if not tile.has_node("Pic"):
			var p := Hud.picture(Stacks.LIST[tile.id].icon, int(TILE) - 12)
			p.name = "Pic"
			p.position = Vector2(6, 6)
			tile.add_child(p)
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.ui("take", 1.2)


func close() -> void:
	if visible:
		hide()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pick(id: int) -> void:
	_picked = id
	_key = ""
	Sfx.ui("place", 1.3)


func buy() -> void:
	Game.inst.req_improve.rpc_id(1, _picked)


func refresh(g: Game, me: Player) -> void:
	if not visible:
		return
	var s := g.stacks
	if s == null or not me.alive or g.over or me.position.distance_to(g.box_pos) > Stacks.TOUCH + 2:
		close()
		return
	_fuel.value = s.fill
	_fuel.get_node("Tag").text = "Fuel %d%%" % ceili(s.fill)
	var key := str([_picked, s.owned, s.lit(), g.stash, g.hoard, g.books, s.fill > 95, s.fill <= 0, ceili(s.drawn)])
	if key == _key:
		return
	_key = key
	_pour.text = "Pour in fuel (F)"
	_pour.disabled = g.stash.fuel <= 0 or s.fill > 95
	_bank.text = "Put out" if s.lit() else "Light"
	_bank.disabled = s.fill <= 0
	_facts.text = "Power %d of %d in use    Signal +%d" % [ceili(s.drawn), int(s.output()), int(s.loudness())] if s.lit() else "Out cold. Upgrades do nothing until it is lit."
	_facts.add_theme_color_override("font_color", Color("d8d8e0") if s.lit() else Color("ff9a7a"))
	_empty(_parts)
	_parts.add_child(Hud._plain("Base score %d    In the pile " % g.score(), 15, Color("ffcf6a")))
	for k: String in ["books", "ram", "tube", "drive", "gpu", "art", "expert", "wood", "stone", "scrap", "fuel"]:
		var n: int = g.kept(k) if Items.PART_NAMES.has(k) else g.stash[k]
		if k == "wood":
			_parts.add_child(Hud._plain("   Supplies ", 15, Color("ffcf6a")))
		_parts.add_child(Hud.picture(k, 26))
		_parts.add_child(Hud._plain(str(n) + "  ", 16, Color.WHITE if n > 0 else Color(1, 1, 1, .4)))
	for tile in _tiles:
		@warning_ignore("integer_division")
		var tint: Color = Stacks.TREES[tile.id / 5].color
		var mine := tile.id in s.owned
		var ready := s.open(tile.id)
		var rich: bool = ready and g.affordable(Stacks.LIST[tile.id].cost) and g.meets(Stacks.LIST[tile.id].need)
		var edge := tint if mine else (Color("fff3cf") if rich else Color(1, 1, 1, .25 if ready else .1))
		var back := Color(tint.darkened(.62), 1) if mine else Color(.13, .13, .16)
		tile.add_theme_stylebox_override("panel", Hud._panel(back, Color.WHITE if tile.id == _picked else edge, 4 if tile.id == _picked else (3 if mine or rich else 1)))
		tile.get_node("Pic").modulate = Color.WHITE if mine or rich else (Color(.75, .75, .78) if ready else Color(.32, .32, .36))
		tile.get_node("Name").modulate = Color.WHITE if mine or ready else Color(1, 1, 1, .5)
		tile.get_parent().queue_redraw()
	_describe(g, s)


func _describe(g: Game, s: Stacks) -> void:
	_empty(_detail)
	var info: Dictionary = Stacks.LIST[_picked]
	@warning_ignore("integer_division")
	var tree: Dictionary = Stacks.TREES[_picked / 5]
	_line(info.name, 21, tree.color)
	_line("%s: %s" % [tree.name, tree.about], 13, DIM)
	_line(info.tip, 16, Color.WHITE)
	if info.loud > 0:
		_line("Signal +%d" % info.loud, 15, Color("ff8fcf"))
	if _picked in s.owned:
		_line("Built and running" if s.lit() else "Built, waiting for fuel", 16, Color("8fe39a") if s.lit() else Color("ff9a7a"))
		return
	if not s.open(_picked):
		_line("Needs %s first" % Stacks.LIST[Stacks.parent(_picked)].name, 15, Color("ffb39a"))
	if not info.need.is_empty():
		_line("The pile must hold", 13, DIM)
	for k: String in info.need:
		var h := HBoxContainer.new()
		h.add_child(Hud.picture(k, 28))
		h.add_child(Hud._plain("%d / %d  %s" % [g.kept(k), info.need[k], {books = "boxes of books", art = "art", expert = "experts"}.get(k, Items.PART_NAMES[k])], 15, Color("8fe39a") if g.kept(k) >= info.need[k] else Color("ff6a4a")))
		_detail.add_child(h)
	if not info.cost.is_empty():
		_line("It costs", 13, DIM)
	for k: String in info.cost:
		var h := HBoxContainer.new()
		h.add_child(Hud.picture(k, 28))
		h.add_child(Hud._plain("%d / %d  %s" % [g.stash[k], info.cost[k], Items.PART_NAMES.get(k, k)], 15, Color.WHITE if g.stash[k] >= info.cost[k] else Color("ff6a4a")))
		_detail.add_child(h)
	var b := _button(_detail, "Build it", buy)
	b.disabled = not s.open(_picked) or not g.affordable(info.cost) or not g.meets(info.need)
	b.custom_minimum_size.y = 38
	if not g.meets(info.need):
		_line("The pile is never used up. Books, art and parts are out in the places on your map, and experts are waiting in the best ones.", 13, DIM)


func _line(text: String, px: int, tint: Color) -> void:
	var l := Hud._plain(text, px, tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 228
	_detail.add_child(l)


func _empty(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
