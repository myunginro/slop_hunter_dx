class_name Hud
extends CanvasLayer
## Menu, readouts and messages.

signal solo
signal host
signal join

var menu: Control
var name_box: LineEdit
var ip_box: LineEdit
var status: Label
var debug: Label
var tips: Tips

var card: LootCard

var _play: Control
var _wave: Label
var _next: HBoxContainer
var _next_key := ""
var _compass: Compass
var _reticle: Reticle
var _prompt: HBoxContainer
var _prompt_text := ""
var _toast: HBoxContainer
var _toast_t := 0.0
var _alarm: Label
var _banner: VBoxContainer
var _banners: Array = [] # [title, subtitle, color] waiting their turn
var _banner_t := 0.0
var _signal: ProgressBar
var _books: Dictionary
var _load: HBoxContainer # books on your back
var _load_n := 0
var _pains: Array = [] # [where the hit came from, seconds left]
var _doom: ProgressBar
var _boss: ProgressBar
var _hp: ProgressBar
var _shield: ProgressBar
var _chips := {} # supply name -> {box, label, value}
var _power: Dictionary
var _slots: HBoxContainer
var _slots_key := ""
var _named := -1
var _name: Label
var _name_t := 0.0
var _costs: HBoxContainer
var _gadget: Control
var _gadget_key := -2
var _pain: TextureRect
var _pain_t := 0.0
var _stats: PanelContainer
var _stats_text: RichTextLabel


## The crosshair. Flashes when you hit something, and pulses on the beat for the Plastic Guitar.
class Reticle extends Control:
	var hit := 0.0
	var crit := false
	var pains: Array = [] # [screen angle, strength]
	var beat := false

	func _draw() -> void:
		var gap := 9.0 if beat else 4.0
		var color := Color("ffcf6a") if beat else Color.WHITE
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(d * gap, d * (gap + 6), Color(0, 0, 0, .6), 4)
			draw_line(d * gap, d * (gap + 6), color, 2)
		for p: Array in pains: # points at whoever hit you
			draw_arc(Vector2.ZERO, 74, p[0] - .35, p[0] + .35, 12, Color(1, .2, .15, p[1]), 7)
		if hit > 0:
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(d * (7 + hit * 4), d * (13 + hit * 5), Color("ffb02a") if crit else Color(1, 1, 1, hit), 3)


func _init() -> void:
	_play = Control.new()
	_play.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_play)
	_pain = TextureRect.new()
	_pain.texture = _edge_glow()
	_pain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play.add_child(_pain)
	debug = _label(_play, 13, Control.PRESET_TOP_LEFT)
	debug.position.y += 34
	debug.hide() # F3
	_doom_bar()
	_compass = Compass.new()
	_play.add_child(_compass)
	_pin(_compass, .5, 0, -Compass.WIDTH * .5, 30)
	var top := _row(_play, .5, 0, 58)
	top.add_theme_constant_override("separation", 22)
	_wave = _plain("", 20)
	top.add_child(_wave)
	_books = _chip(top, "books")
	_signal = _bar(Color("ff4fb0"), 92, "SIGNAL")
	_boss = _bar(Color("ff3b30"), 106, "THE HYPERSCALER")
	_next = _row(_play, .5, 0, 138)
	_banner = VBoxContainer.new()
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_play.add_child(_banner)
	_pin(_banner, .5, 0, 0, 186)
	_label(_banner, 32, Control.PRESET_CENTER)
	_label(_banner, 17, Control.PRESET_CENTER)
	_alarm = _label(_play, 32, Control.PRESET_CENTER)
	_alarm.position.y -= 130
	_alarm.modulate = Color("ff6a4a")
	_reticle = Reticle.new()
	_play.add_child(_reticle)
	_pin(_reticle, .5, .5, 0, 0)
	_prompt = _row(_play, .5, .5, 46)
	_toast = _row(_play, .5, .5, 92)
	_bottom()
	card = LootCard.new()
	_play.add_child(card)
	tips = Tips.new()
	_play.add_child(tips)
	tips.position = Vector2(16, 150)
	_stats = PanelContainer.new()
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(.08, .08, .1)
	paper.set_content_margin_all(18)
	_stats.add_theme_stylebox_override("panel", paper)
	_stats_text = RichTextLabel.new()
	_stats_text.bbcode_enabled = true
	_stats_text.fit_content = true
	_stats_text.custom_minimum_size = Vector2(1080, 0)
	_stats_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_child(_stats_text)
	_play.add_child(_stats)
	_stats.hide()
	menu = CenterContainer.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 380
	v.add_theme_constant_override("separation", 10)
	menu.add_child(v)
	_label(v, 46, Control.PRESET_CENTER).text = "SLOP HUNTER DX"
	_label(v, 16, Control.PRESET_CENTER).text = "fun test. this game is a slop app."
	name_box = LineEdit.new()
	name_box.text = "Player %d" % randi_range(2, 99)
	v.add_child(name_box)
	_button(v, "Solo", solo.emit)
	_button(v, "Host co-op", host.emit)
	ip_box = LineEdit.new()
	ip_box.text = "127.0.0.1"
	v.add_child(ip_box)
	_button(v, "Join this address", join.emit)
	status = _label(v, 16, Control.PRESET_CENTER)
	_play.hide()


func _label(parent: Node, size: int, preset: Control.LayoutPreset) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset == Control.PRESET_TOP_LEFT or preset == Control.PRESET_BOTTOM_LEFT:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.grow_horizontal = Control.GROW_DIRECTION_END
	elif preset == Control.PRESET_BOTTOM_RIGHT:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]:
		l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return l


func _pin(c: Control, x: float, y: float, dx: float, dy: float) -> void:
	c.anchor_left = x
	c.anchor_right = x
	c.anchor_top = y
	c.anchor_bottom = y
	c.offset_left = dx
	c.offset_top = dy
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH if x == .5 else (Control.GROW_DIRECTION_BEGIN if x == 1 else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if y == 1 else Control.GROW_DIRECTION_END
	c.offset_right = dx
	c.offset_bottom = dy
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _row(parent: Node, x: float, y: float, dy: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 7)
	parent.add_child(h)
	_pin(h, x, y, 0, dy)
	return h


static func picture(key: Variant, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.of(key)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(px, px)
	t.size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func _plain(text: String, px: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func keycap(key: String) -> Label:
	var l := _plain(key, 15, Color("1c1c22"))
	l.add_theme_constant_override("outline_size", 0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("efe6cd")
	box.border_color = Color("a89f86")
	box.border_width_bottom = 3
	box.set_corner_radius_all(4)
	box.content_margin_left = 8
	box.content_margin_right = 8
	l.add_theme_stylebox_override("normal", box)
	return l


## Little pictures and numbers. Red when the stash is short.
static func cost_row(cost: Dictionary, g: Game) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: String in cost:
		h.add_child(picture(k, 26))
		h.add_child(_plain(str(cost[k]), 17, Color.WHITE if g.stash[k] >= cost[k] else Color("ff6a4a")))
	return h


static func _panel(color: Color, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(7)
	return b


static func _edge_glow() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5)
	t.fill_to = Vector2(1, 1)
	t.gradient = Gradient.new()
	t.gradient.offsets = PackedFloat32Array([.45, 1.0])
	t.gradient.colors = PackedColorArray([Color(.8, 0, 0, 0), Color(.8, 0, 0, .85)])
	return t


func _chip(parent: Node, key: String) -> Dictionary:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	h.add_child(picture(key, 32))
	var l := _plain("", 20)
	h.add_child(l)
	return {box = h, label = l, value = -1}


## Counters hop when they change, and show what you gained.
func _count(c: Dictionary, n: int, text := "") -> void:
	if c.value == n:
		if text:
			c.label.text = text
		return
	var gained: int = n - c.value
	var first: bool = c.value < 0
	c.value = n
	c.label.text = text if text else str(n)
	if first or not c.box.is_inside_tree():
		return
	c.box.pivot_offset = c.box.size * .5
	c.box.scale = Vector2.ONE * (1.3 if gained > 0 else .9)
	c.box.create_tween().tween_property(c.box, "scale", Vector2.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if gained > 0:
		var f := _plain("+%d" % gained, 20, Color("8fe39a"))
		_play.add_child(f)
		f.global_position = c.box.global_position + Vector2(c.box.size.x + 8, 2)
		var tw := f.create_tween()
		tw.tween_property(f, "position:y", f.position.y - 26, .9)
		tw.parallel().tween_property(f, "modulate:a", 0.0, .9).set_ease(Tween.EASE_IN)
		tw.tween_callback(f.queue_free)


func _bottom() -> void:
	var left := VBoxContainer.new()
	_play.add_child(left)
	_pin(left, 0, 1, 14, -14)
	_power = _chip(left, "power")
	for k: String in ["wood", "stone", "dirt", "scrap", "fuel"]:
		_chips[k] = _chip(left, k)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 5)
	_play.add_child(right)
	_pin(right, 1, 1, -14, -14)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 14)
	right.add_child(top)
	_gadget = Control.new()
	_gadget.custom_minimum_size = Vector2(54, 54)
	top.add_child(_gadget)
	_chips.ammo = _chip(top, "ammo")
	_shield = _meter(right, Color("e0e0e6"), 10)
	_hp = _meter(right, Color("e0523f"), 20)
	_slots = _row(_play, .5, 1, -14)
	_costs = _row(_play, .5, 1, -82)
	_load = _row(_play, .5, 1, -150)
	_name = _label(_play, 19, Control.PRESET_CENTER_BOTTOM)
	_name.position.y -= 102


func _meter(parent: Node, color: Color, height: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(230, height)
	b.add_theme_stylebox_override("fill", _panel(color))
	b.add_theme_stylebox_override("background", _panel(Color(0, 0, 0, .55)))
	parent.add_child(b)
	var l := _plain("", 13)
	l.name = "Tag"
	b.add_child(l)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return b


## The Risk of Rain-style meter: coloured stages, filling left to right.
func _doom_bar() -> void:
	_doom = ProgressBar.new()
	_doom.show_percentage = false
	_doom.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1, 1, 1, .3)
	fill.border_color = Color.WHITE
	fill.border_width_right = 3
	_doom.add_theme_stylebox_override("fill", fill)
	var n := Game.TIERS.size() - 1
	for i in n:
		var c := ColorRect.new()
		c.color = Color("4f8f5a").lerp(Color("b98a2a"), minf(1, i / 2.0)).lerp(Color("8c1230"), clampf((i - 2) / 3.0, 0, 1))
		c.anchor_left = float(i) / n
		c.anchor_right = float(i + 1) / n
		c.offset_right = -1
		c.offset_bottom = 26
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_play.add_child(c)
		var t := Label.new()
		t.text = Game.TIERS[i] if Game.TIERS[i].length() < 22 else "SELF-IMPROVING"
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 12)
		c.add_child(t)
	_doom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doom.custom_minimum_size.y = 26
	_play.add_child(_doom)
	_doom.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_doom.offset_bottom = 26


func _bar(color: Color, y: float, text: String) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(300, 11)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, .55)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", back)
	_play.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	b.position = Vector2(b.position.x - (0.0 if b.size.x > 0 else 150.0), y)
	var tag := _label(b, 10, Control.PRESET_CENTER)
	tag.text = text
	tag.name = "Tag"
	return b


func _button(parent: Node, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)


func playing(yes: bool) -> void:
	menu.visible = not yes
	_play.visible = yes


func toast(text: String, icon: Variant = null) -> void:
	_refill(_toast, [picture(icon, 28)] if icon != null else [])
	_toast.add_child(_plain(text, 18, Color("ffb39a")))
	_toast_t = 1.6


## Big news. Messages wait their turn instead of piling up.
func banner(title: String, sub: String, color: Color) -> void:
	_banners.append([title, sub, color])
	if _banners.size() > 3:
		_banners.pop_front()


func hit(crit: bool) -> void:
	_reticle.hit = 1.0
	_reticle.crit = crit


func hurt(dmg: int, from := Vector3.INF) -> void:
	if from != Vector3.INF:
		_pains.append([from, 1.0])
	_pain_t = minf(1, _pain_t + .25 + dmg * .015)


## The thing you picked flies from the card to where it now lives.
func took(code: int) -> void:
	var p := picture(code, 120)
	_play.add_child(p)
	p.global_position = card.global_position + Vector2(90, 40)
	var to: Vector2 = _slots.global_position + _slots.size * .5
	@warning_ignore("integer_division")
	if code / 1000 != Items.WEAPON:
		to = _gadget.global_position + Vector2(20, 20)
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "global_position", to, .4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(p, "scale", Vector2.ONE * .3, .4)
	tw.chain().tween_callback(p.queue_free)


func _refill(box: Container, with: Array) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	for c: Node in with:
		box.add_child(c)


func refresh(g: Game, me: Player, dt: float) -> void:
	tips.refresh(g, me, dt)
	card.refresh(g, me, dt)
	_compass.g = g
	_compass.me = me
	_compass.queue_redraw()
	_show_stats(me)
	_toast_t -= dt
	_toast.modulate.a = clampf(_toast_t * 3, 0, 1)
	_pain_t = maxf(0, _pain_t - dt * 1.4)
	var low := clampf(1.0 - me.hp / (me.max_hp() * .3), 0, 1) * (.35 + .15 * sin(Time.get_ticks_msec() * .006))
	_pain.modulate.a = maxf(_pain_t, low)
	_show_banner(dt)
	_show_top(g)
	_show_bottom(g, me, dt)
	_reticle.visible = me.alive
	_reticle.hit = maxf(0, _reticle.hit - dt * 5)
	var w: Dictionary = Items.WEAPONS[me.weapon()]
	_reticle.beat = w.beat and not me.building() and absf(fposmod(Time.get_ticks_msec() / 1000.0 + .25, .5) - .25) < .09
	_reticle.pains = []
	for p: Array in _pains.duplicate():
		p[1] -= dt
		if p[1] <= 0:
			_pains.erase(p)
			continue
		var to: Vector3 = me.basis.inverse() * (p[0] - me.position)
		_reticle.pains.append([Vector2(to.x, to.z).angle(), p[1]])
	_reticle.queue_redraw()
	var n: int = g.carried.get(me.peer, 0)
	if n != _load_n:
		_load_n = n
		_refill(_load, range(n).map(func(_i: int) -> Control: return picture("books", 44)))
		if n > 0:
			_load.add_child(_plain("Carry it back to the tower" if n == 1 else "Carry them back to the tower", 17, Color("8fd0ff")))
	_show_prompt(g.prompt(me) if me.alive else "")
	if g.won:
		_alarm.text = "THE BOOKS ARE SAFE. HUMANITY KEEPS ITS WEIRD LITTLE THINGS.\nWave %d.  %s" % [g.wave, "Enter: play again" if g.hosting else "Waiting for the host"]
	elif g.over:
		_alarm.text = "HUMANITY'S LAST BACKUP IS NOW TRAINING DATA\nYou reached wave %d.  %s" % [g.wave, "Enter: try again" if g.hosting else "Waiting for the host"]
	elif not me.alive:
		_alarm.text = "CONTINUE?"
	else:
		_alarm.text = ""


func _show_banner(dt: float) -> void:
	_banner_t -= dt
	if _banner_t <= 0 and not _banners.is_empty():
		var b: Array = _banners.pop_front()
		var title: Label = _banner.get_child(0)
		title.text = b[0]
		title.add_theme_font_size_override("font_size", 32)
		title.add_theme_font_size_override("font_size", int(32 * minf(1, 620 / title.get_minimum_size().x))) # stay clear of the tip card
		_banner.get_child(0).modulate = b[2]
		_banner.get_child(1).text = b[1]
		_banner_t = 3.4 if _banners.is_empty() else 2.2
		_banner.pivot_offset = _banner.size * .5
		_banner.scale = Vector2(1.5, .6)
		_banner.create_tween().tween_property(_banner, "scale", Vector2.ONE, .3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner.modulate.a = clampf(_banner_t * 2.5, 0, 1)


func _show_top(g: Game) -> void:
	_doom.value = g.doom
	_boss.visible = is_instance_valid(g.boss) and not g.over
	if _boss.visible:
		_boss.value = 100.0 * g.boss.hp / (g.boss.max_hp if g.hosting else 255)
	_wave.text = "Wave %d in %d:%02d" % [g.wave + 1, int(g.timer) / 60.0, int(g.timer) % 60] if g.phase == Game.PREP else "WAVE %d    %d left" % [g.wave, g.remaining]
	_signal.value = g.signal_level
	_signal.visible = g.signal_level > 1
	_count(_books, g.books, "%d/%d" % [g.books, Game.BOOKS])
	_books.label.modulate = Color("ff6a4a") if g.books <= 3 else Color.WHITE
	# Portraits of what is coming. Names and counters are in the wave banner.
	var key: String = str(g.threat.get("mix", [])) + str(g.phase) if g.phase == Game.PREP and not g.threat.is_empty() else ""
	if key != _next_key:
		_next_key = key
		var show: Array = []
		if key:
			show.append(_plain("NEXT", 14, Color("ffcf6a")))
			var seen := {}
			for k: int in g.threat.mix:
				if not seen.has(k):
					seen[k] = true
					show.append(picture("e%d" % k, 44))
			show.append(_plain(g.threat.counter, 14, Color("d8d8e0")))
		_refill(_next, show)


func _show_prompt(text: String) -> void:
	if text == _prompt_text:
		return
	_prompt_text = text
	_refill(_prompt, [])
	for part in text.split("   ", false): # "E: open" becomes a keycap and a word
		var at := part.find(": ")
		if at > 0 and at < 7:
			_prompt.add_child(keycap(part.substr(0, at)))
			part = part.substr(at + 2)
		_prompt.add_child(_plain(part, 17))


func _show_bottom(g: Game, me: Player, dt: float) -> void:
	for k: String in ["wood", "stone", "dirt", "scrap", "fuel"]:
		_count(_chips[k], g.stash[k])
	_count(_chips.ammo, me.ammo)
	_chips.ammo.label.modulate = Color("ff6a4a") if me.ammo < 5 else Color.WHITE
	var p := g.power
	_power.box.visible = p.supply > 0 or p.demand > 0 or p.stored > 0
	_power.label.text = "%d/%d" % [p.demand, p.supply] + ("  +%d" % p.stored if p.stored > 0 else "")
	_power.label.modulate = Color("ff6a4a") if p.demand > p.supply and p.stored <= 0 else Color.WHITE
	_hp.max_value = me.max_hp()
	_hp.value = me.hp
	_hp.get_node("Tag").text = str(maxi(0, ceili(me.hp)))
	_shield.visible = me.stat("shield") > 0
	if _shield.visible: # armor made from an old video player
		_shield.max_value = me.stat("shield")
		_shield.value = me.shield
		_shield.get_node("Tag").text = "BUFFERING..." if me.shield <= 0 else ""
	_show_gadget(me)
	_show_slots(g, me)
	_name_t -= dt
	_name.modulate.a = clampf(_name_t * 2, 0, 1)


func _show_gadget(me: Player) -> void:
	var i: int = me.gear.gadget
	if i != _gadget_key:
		_gadget_key = i
		for c in _gadget.get_children():
			c.queue_free()
		if i >= 0:
			_gadget.add_child(picture(2000 + i, 54))
			var k := keycap("F")
			k.position = Vector2(-10, 30)
			_gadget.add_child(k)
			var t := _plain("", 22)
			t.name = "Wait"
			t.position = Vector2(16, 10)
			_gadget.add_child(t)
	if i >= 0 and _gadget.has_node("Wait"):
		_gadget.get_node("Wait").text = str(ceili(me.gadget_t)) if me.gadget_t > 0 else ""
		_gadget.get_child(-3).modulate = Color(.35, .35, .4) if me.gadget_t > 0 else Color.WHITE


## The hotbar: your weapons, or a window onto your blueprints while building.
func _show_slots(g: Game, me: Player) -> void:
	var items: Array = [] # [icon key, number, selected, rarity color]
	if me.building():
		var at := g.known.find(me.tool - Player.BUILD)
		for d in range(-3, 4):
			var n := wrapi(at + d, 0, g.known.size())
			var b: Dictionary = Builds.LIST[g.known[n]]
			items.append(["b%d" % b.block, n + 1, d == 0, Color.WHITE if g.affordable(b.cost) else Color(.45, .4, .4)])
	else:
		for n in me.bag.size():
			items.append([1000 + me.bag[n], n + 1, me.bag[n] == me.tool, Color.WHITE])
	var key := str(items)
	if key == _slots_key:
		return
	var changed := me.tool != _named # only name a new selection
	_named = me.tool
	_slots_key = key
	var show: Array = [keycap("Q")]
	for it: Array in items:
		var slot := Panel.new()
		var px := 62 if it[2] else 48
		slot.custom_minimum_size = Vector2(px, px)
		slot.size_flags_vertical = Control.SIZE_SHRINK_END
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, .5), Color("ffcf6a") if it[2] else Color(1, 1, 1, .15), 3 if it[2] else 1))
		var pic := picture(it[0], px - 8)
		pic.position = Vector2(4, 4)
		pic.modulate = it[3]
		slot.add_child(pic)
		var num := _plain(str(it[1]), 12, Color("d8d8e0"))
		num.position = Vector2(4, 0)
		slot.add_child(num)
		show.append(slot)
	_refill(_slots, show)
	_refill(_costs, [])
	if me.building():
		_costs.add_child(cost_row(Builds.LIST[me.tool - Player.BUILD].cost, g))
	if changed:
		var info: Dictionary = Builds.LIST[me.tool - Player.BUILD] if me.building() else Items.WEAPONS[me.tool]
		_name.text = "%s\n%s" % [info.name, info.tip] if me.building() else info.name
		_name_t = 3.0 if me.building() else 1.6


func _show_stats(me: Player) -> void:
	_stats.visible = Input.is_physical_key_pressed(KEY_TAB)
	if not _stats.visible:
		return
	var t := _build_table(me) if me.building() else _weapon_table(me) + _gear_list(me)
	_stats_text.text = t
	_stats.reset_size()
	_stats.position = (_play.size - _stats.size) * .5


func _cells(row: Array, color: String) -> String:
	var t := ""
	for c: String in row:
		t += "[cell padding=0,3,16,3][color=%s]%s[/color][/cell]" % [color, c]
	return t


func _weapon_table(me: Player) -> String:
	var t := "[font_size=22]WEAPONS[/font_size]\n[table=8]" + _cells(["Weapon", "Damage", "Shots/s", "DPS", "Range", "Ammo", "Adds %", "Special"], "#ffcf6a")
	for i in me.bag:
		var w: Dictionary = Items.WEAPONS[i]
		var p := me.power(w)
		t += _cells([w.name, "%d" % (w.dmg * p) if w.hits == 1 else "%d x %d" % [w.dmg * p, w.hits], "%.1f" % (1.0 / w.rate), "%d" % (Items.dps(w) * p),
			"%d m" % w.reach if w.kind != "shot" else "thrown", "%d" % w.ammo if w.ammo else "free", "+%d%%" % (w.pct * w.hits), w.special],
			"#ffffff" if i == me.tool else "#" + Items.RARITY_COLOR[w.rarity].to_html(false))
	return t + "[/table]\n"


func _gear_list(me: Player) -> String:
	var t := "\n[font_size=22]GEAR[/font_size]\n"
	for slot: String in me.gear:
		var i: int = me.gear[slot]
		t += "%s: %s\n" % [slot.capitalize(), "[color=#%s]%s[/color]  %s" % [Items.RARITY_COLOR[Items.GEAR[i].rarity].to_html(false), Items.GEAR[i].name, Items.GEAR[i].tip] if i >= 0 else "[color=#777777]empty[/color]"]
	if not me.knacks.is_empty():
		t += "\n[font_size=22]KNICK-KNACKS[/font_size]\n"
		var all := PackedStringArray()
		for k: int in me.knacks:
			all.append("[color=#%s]%s[/color] x%d" % [Items.RARITY_COLOR[Items.KNACKS[k].rarity].to_html(false), Items.KNACKS[k].name, me.knacks[k]])
		t += ",  ".join(all)
	return t


## Three columns so every blueprint fits. The bottom of the screen explains the selected one.
func _build_table(me: Player) -> String:
	var g := Game.inst
	var t := "[font_size=22]BLUEPRINTS  %d of %d[/font_size]\nCrates and relics teach new ones. Grey means you cannot afford it.\n\n[table=9]" % [g.known.size(), Builds.LIST.size()]
	var rows := ceili(g.known.size() / 3.0)
	for r in rows:
		for col in 3:
			var n := r + col * rows
			if n >= g.known.size():
				t += _cells(["", "", ""], "#ffffff")
				continue
			var b: Dictionary = Builds.LIST[g.known[n]]
			var color := "#ffcf6a" if me.tool == Player.BUILD + g.known[n] else ("#ffffff" if g.affordable(b.cost) else "#77777d")
			t += _cells([str(n + 1), b.name, Items.cost_text(b.cost)], color)
	return t + "[/table]"
