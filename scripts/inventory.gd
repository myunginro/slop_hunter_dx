extends ColorRect
## Tab: what you carry. Click to hold, drag to rearrange, drag out or right-click to drop.
## The second page holds every blueprint you know. The game does not pause.

enum { CARRIED, PLANS }
const GOLD := Color("ffcf6a")
const DIM := Color("9a9aa6")

var _page := CARRIED
var _picked := 0 # loot code shown on the right
var _key := ""
var _body: VBoxContainer
var _detail: VBoxContainer
var _tabs: Array[Button] = []


class Slot extends Panel:
	var inv: Control
	var code := 0 # loot code, 0 when empty
	var place := -1 # index in the weapon bag, or -1

	func _gui_input(e: InputEvent) -> void:
		if not e is InputEventMouseButton or code == 0:
			return
		if e.button_index == MOUSE_BUTTON_LEFT and e.double_click:
			inv.close()
		elif e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not get_viewport().gui_is_dragging():
			inv.pick(code)
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			inv.drop(code)

	func _get_drag_data(_at: Vector2) -> Variant:
		if code == 0 or code >= Items.PLAN * 1000:
			return null
		var ghost := Hud.picture(code, 64)
		ghost.modulate.a = .8
		set_drag_preview(ghost)
		return {code = code, place = place}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.place >= 0 and place >= 0

	func _drop_data(_at: Vector2, data: Variant) -> void:
		inv.move(data.place, place)


func _init() -> void:
	color = Color(0, 0, 0, .55)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mid)
	var panel := PanelContainer.new()
	var paper := Hud._panel(Color(.08, .08, .1, .97), Color(1, 1, 1, .12), 1)
	paper.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", paper)
	mid.add_child(panel)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 12)
	panel.add_child(all)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	all.add_child(top)
	for i in 2:
		var b := Button.new()
		b.text = ["Carried", "Blueprints"][i]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_turn.bind(i))
		top.add_child(b)
		_tabs.append(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(Hud.keycap("Tab"))
	top.add_child(Hud._plain("Close", 15, DIM))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	all.add_child(cols)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(610, 440)
	_body.add_theme_constant_override("separation", 8)
	cols.add_child(_body)
	_detail = VBoxContainer.new()
	_detail.custom_minimum_size = Vector2(290, 0)
	_detail.add_theme_constant_override("separation", 7)
	cols.add_child(_detail)
	hide()


func open() -> void:
	var me := Game.inst._me
	_page = PLANS if me.building() else CARRIED
	_picked = _in_hand(me)
	_key = ""
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.ui("take", 1.3)


func close() -> void:
	if visible:
		hide()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pick(code: int) -> void:
	_picked = code
	_key = ""
	var i := code % 1000
	match code - i:
		Items.WEAPON * 1000: Game.inst._me.set_tool(i)
		Items.PLAN * 1000:
			if Builds.LIST[i].upgrade == 0:
				Game.inst._me.set_tool(Player.BUILD + i)
	Sfx.ui("place", 1.3)


## Drops one onto the ground, where anyone can take it.
func drop(code: int) -> void:
	var g := Game.inst
	if g.sandbox or not g._me.discard(code):
		Sfx.ui("deny")
		return
	g.req_drop.rpc_id(1, code, g._me.position)
	Sfx.ui("swing", .8)
	if not _has(g._me, code):
		_picked = _in_hand(g._me)


## Swaps two places in the bag, or moves to the end if the other one is empty.
func move(from: int, to: int) -> void:
	var bag := Game.inst._me.bag
	if to < bag.size():
		var was := bag[to]
		bag[to] = bag[from]
		bag[from] = was
	else:
		bag.append(bag.pop_at(from))
	Sfx.ui("place")


## Dragged out of the panel.
func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary


func _drop_data(_at: Vector2, data: Variant) -> void:
	drop(data.code)


func refresh(g: Game, me: Player) -> void:
	if not visible:
		return
	if not me.alive or g.over:
		close()
		return
	if get_viewport().gui_is_dragging():
		return
	var key := str([_page, _picked, me.bag, me.gear, me.knacks, me.tool, g.known, g.stash if _page == PLANS else {}])
	if key == _key:
		return
	_key = key
	for i in 2:
		_tabs[i].set_pressed_no_signal(i == _page)
	_empty(_body)
	_empty(_detail)
	if _page == PLANS:
		_plans(g)
	else:
		_carried(me)
	if _picked > 0:
		_describe(g, me)


func _turn(page: int) -> void:
	_page = page
	_key = ""
	var me := Game.inst._me # describe something from this page, without switching to it
	if me.building() == (page == PLANS):
		_picked = _in_hand(me)
	elif page == PLANS:
		_picked = Items.PLAN * 1000 + Game.inst.known[0]
	else:
		_picked = Items.WEAPON * 1000 + me.weapon()


func _in_hand(me: Player) -> int:
	return Items.PLAN * 1000 + me.tool - Player.BUILD if me.building() else Items.WEAPON * 1000 + me.tool


func _has(me: Player, code: int) -> bool:
	var i := code % 1000
	match code - i:
		Items.WEAPON * 1000: return i in me.bag
		Items.WEAR * 1000: return i in me.gear.values()
		Items.KNACK * 1000: return me.knacks.has(i)
	return true


func _empty(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_body.add_child(grid)
	return grid


func _slot(parent: Node, code: int, px: int, note := "", held := false) -> Slot:
	var s := Slot.new()
	s.inv = self
	s.code = code
	s.custom_minimum_size = Vector2(px, px)
	var edge := Color(1, 1, 1, .1)
	if code:
		edge = Color(Items.RARITY_COLOR[Items.info(code).rarity], .55)
		s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		s.add_child(Hud.picture(code, px - 12))
		s.get_child(0).position = Vector2(6, 6)
	s.add_theme_stylebox_override("panel", Hud._panel(Color(1, 1, 1, .12 if code and code == _picked else .05), GOLD if held else edge, 3 if held else 1))
	if note:
		var l := Hud._plain(note, 13, Color("d8d8e0"))
		l.position = Vector2(6, 2)
		s.add_child(l)
	parent.add_child(s)
	return s


func _carried(me: Player) -> void:
	var many := me.bag.size() > Items.BAG # the sandbox
	_body.add_child(Hud._plain("WEAPONS", 15, GOLD))
	var grid := _grid(9 if many else Items.BAG)
	for n in maxi(Items.BAG, me.bag.size()):
		var full := n < me.bag.size()
		var s := _slot(grid, Items.WEAPON * 1000 + me.bag[n] if full else 0, 60 if many else 94, str(n + 1) if n < 9 else "", full and me.bag[n] == me.tool)
		s.place = n
	_body.add_child(Hud._plain("GEAR", 15, GOLD))
	grid = _grid(4)
	for slot: String in me.gear:
		_slot(grid, Items.WEAR * 1000 + me.gear[slot] if me.gear[slot] >= 0 else 0, 94, slot.capitalize())
	_body.add_child(Hud._plain("KNICK-KNACKS", 15, GOLD))
	if me.knacks.is_empty():
		_body.add_child(Hud._plain("None yet. Chests have them.", 14, DIM))
		return
	grid = _grid(11)
	for k: int in me.knacks:
		_slot(grid, Items.KNACK * 1000 + k, 48, "x%d" % me.knacks[k] if me.knacks[k] > 1 else "")


func _plans(g: Game) -> void:
	_body.add_child(Hud._plain("%d OF %d KNOWN" % [g.known.size(), Builds.LIST.size()], 15, GOLD))
	var grid := _grid(8)
	var menu := Builds.menu(g.known)
	for n in menu.size():
		var i: int = menu[n]
		var s := _slot(grid, Items.PLAN * 1000 + i, 66, str(n + 1) if n < 9 else "", g._me.tool == Player.BUILD + i)
		if not g.affordable(Builds.LIST[i].cost):
			s.modulate = Color(.55, .5, .5)
	_body.add_child(Hud._plain("WALL UPGRADES", 15, GOLD))
	grid = _grid(8)
	for i: int in g.known:
		if Builds.LIST[i].upgrade:
			_slot(grid, Items.PLAN * 1000 + i, 66, "F")


func _describe(g: Game, me: Player) -> void:
	var it := Items.info(_picked)
	var i := _picked % 1000
	var kind := (_picked - i) / 1000
	var pic := Hud.picture(_picked, 120)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_detail.add_child(pic)
	_say(it.name, 21, Color.WHITE)
	_say("%s %s" % [Items.RARITY[it.rarity], ["", "weapon", "gear", "knick-knack", "blueprint"][kind]], 14, Items.RARITY_COLOR[it.rarity])
	if kind == Items.WEAPON:
		var p := me.power(it)
		var rows := GridContainer.new()
		rows.columns = 2
		rows.add_theme_constant_override("h_separation", 18)
		rows.add_theme_constant_override("v_separation", 1)
		_detail.add_child(rows)
		for r: Array in [["Damage", "%d" % (it.dmg * p) if it.hits == 1 else "%d x %d" % [it.dmg * p, it.hits]], ["Per second", "%d" % (Items.dps(it) * p)],
				["Shots a second", "%.1f" % (1.0 / it.rate)], ["Range", "thrown" if it.kind == "shot" else "%d m" % it.reach],
				["Ammo a shot", str(it.ammo) if it.ammo else "free"], ["Launch % a hit", "%d%%" % (it.pct * it.hits)]]:
			rows.add_child(Hud._plain(r[0], 14, DIM))
			rows.add_child(Hud._plain(r[1], 14))
		_say(it.special, 14, GOLD)
	elif kind == Items.PLAN:
		_detail.add_child(Hud.cost_row(it.cost, g))
	_say(it.tip, 14, Color("cfcfd8"))
	if kind == Items.PLAN or g.sandbox:
		return
	if _picked == Items.WEAPON * 1000 + Items.PICKAXE:
		_say("You always keep this one.", 13, DIM)
		return
	var b := Button.new()
	b.text = "Drop" if kind != Items.KNACK or me.knacks[i] < 2 else "Drop one"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(drop.bind(_picked))
	_detail.add_child(b)
	_say("Or right-click it, or drag it out. Drag weapons to rearrange.", 12, DIM)


func _say(text: String, px: int, tint: Color) -> void:
	var l := Hud._plain(text, px, tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 290
	_detail.add_child(l)
