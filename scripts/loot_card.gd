class_name LootCard
extends PanelContainer
## Shows what you found and lets you decide: E takes it, X leaves it there.
## Opens by itself for a chest you opened, or when you look over something on the ground.

var found: Array = [] # prop ids from the chest we just opened, still undecided
var coming: Array = [] # still flying out of the chest: nobody can take these unseen
var _ignored := {} # prop id -> true
var _shown := -1
var _age := 0.0
var _style := StyleBoxFlat.new()
var _rays: TextureRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(300, 0)
	_style.bg_color = Color(.07, .07, .1, .93)
	_style.set_corner_radius_all(10)
	_style.border_width_top = 5
	_style.set_content_margin_all(16)
	add_theme_stylebox_override("panel", _style)
	hide()


func reveal(ids: Array) -> void:
	found.append_array(ids)
	coming = coming.filter(func(id: int) -> bool: return not id in ids)


func ignores(id: int) -> bool:
	return _ignored.has(id) or id in coming


## The prop E should act on, or -1. A fresh card waits a moment so the E that opened the chest cannot also take.
func target() -> int:
	return _shown if visible and _age > .45 and not found.is_empty() else -1


func leave() -> void:
	if _shown < 0:
		return
	_ignored[_shown] = true
	found.erase(_shown)
	Sfx.ui("swing", 1.4)


func clear() -> void:
	found.clear()
	coming.clear()
	_ignored.clear()
	_shown = -1
	hide()


func refresh(g: Game, me: Player, dt: float) -> void:
	_age += dt
	while not found.is_empty() and (not g.props.has(found[0]) or g.props[found[0]].node.position.distance_to(me.position) > 6):
		found.pop_front()
	for id: int in _ignored.keys(): # walk away and come back to reconsider
		if not g.props.has(id) or g.props[id].node.position.distance_to(me.position) > 5:
			_ignored.erase(id)
	var want := -1
	if me.alive and not g.over:
		if not found.is_empty():
			want = found[0]
		else:
			var t := g._in_reach(me)
			if t and t[0] == "prop" and g.props[t[1]].kind == Items.LOOT:
				want = t[1]
	if want != _shown:
		_shown = want
		_age = 0
		visible = want >= 0
		if visible:
			_build(g, me, g.props[want].item)
	if visible:
		reset_size()
		var room := get_parent_control().size
		position = Vector2(room.x * .5 + 110, (room.y - size.y) * .5 - 10)
		pivot_offset = size * .5
		var t := clampf(_age / .28, 0, 1)
		scale = Vector2(ease(t, .3), 1.0) * (1.0 + .12 * sin(t * PI))
		if _rays:
			_rays.rotation += dt * .5


@warning_ignore("integer_division")
func _build(g: Game, me: Player, code: int) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var it := Items.info(code)
	var kind := code / 1000
	var i := code % 1000
	var color: Color = Items.RARITY_COLOR[it.rarity]
	_style.border_color = color
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	add_child(v)
	_text(v, "%s %s" % [Items.RARITY[it.rarity], ["", "weapon", "gear", "knick-knack", "blueprint"][kind]], 14, color).uppercase = true
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(268, 130)
	v.add_child(stage)
	_rays = TextureRect.new()
	_rays.texture = _glow()
	_rays.modulate = Color(color, .3 + it.rarity * .12)
	_rays.size = Vector2(190, 190)
	_rays.position = Vector2(39, -30)
	_rays.pivot_offset = _rays.size * .5
	stage.add_child(_rays)
	var pic := Hud.picture(code, 130)
	pic.position = Vector2(69, 0)
	stage.add_child(pic)
	_text(v, it.name, 24, Color.WHITE)
	var note := ""
	var verb := "Take"
	match kind:
		Items.WEAPON:
			var held: Dictionary = Items.WEAPONS[me.weapon()]
			_bar(v, "Damage/s", Items.dps(it), Items.dps(held), 260)
			_bar(v, "Range", it.reach, held.reach, 90)
			_bar(v, "Launch", it.pct * it.hits, held.pct * held.hits, 40)
			note = it.special
			if i in me.bag:
				note = "You already carry this. Taking it gives ammo."
			elif me.bag.size() >= Items.BAG:
				verb = "Swap for %s" % Items.WEAPONS[me.swap_slot()].name
		Items.WEAR:
			note = it.tip
			if me.gear[it.slot] >= 0:
				verb = "Swap for %s" % Items.GEAR[me.gear[it.slot]].name
		Items.KNACK:
			note = it.tip + ("  (you have %d)" % me.knacks[i] if me.knacks.has(i) else "")
		_:
			note = it.tip
			verb = "Learn it for the team"
	var n := _text(v, note, 15, Color("cfcfd8"))
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size.x = 268
	if kind == Items.PLAN:
		v.add_child(Hud.cost_row(it.cost, g))
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 8)
	v.add_child(keys)
	keys.add_child(Hud.keycap("E"))
	_text(keys, verb, 15, Color.WHITE)
	keys.add_child(Hud.keycap("X"))
	_text(keys, "Leave", 15, Color("9a9aa6"))
	Sfx.ui("take", .8 + it.rarity * .2)


func _text(parent: Node, text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


## One stat, with a tick for the weapon in your hands so better and worse are obvious.
func _bar(parent: Node, label: String, value: float, old: float, most: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := _text(row, label, 13, Color("9a9aa6"))
	l.custom_minimum_size.x = 76
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, .1)
	track.custom_minimum_size = Vector2(130, 10)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(track)
	var better := value >= old
	var fill := ColorRect.new()
	fill.color = Color("6fd07a") if better else Color("e0705a")
	track.add_child(fill)
	fill.size = Vector2(0, 10)
	fill.create_tween().tween_property(fill, "size:x", 130 * clampf(value / most, .03, 1), .45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var tick := ColorRect.new()
	tick.color = Color.WHITE
	tick.size = Vector2(2, 16)
	tick.position = Vector2(130 * clampf(old / most, 0, 1), -3)
	track.add_child(tick)
	var d := _text(row, "%d" % value if is_equal_approx(value, old) else "%+d" % roundi(value - old), 14, fill.color)
	d.custom_minimum_size.x = 48
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


static func _glow() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5)
	t.fill_to = Vector2(.5, 0)
	t.gradient = Gradient.new()
	t.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	return t
