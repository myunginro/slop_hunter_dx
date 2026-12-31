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

var _wave: Label
var _stash: Label
var _ammo: Label
var _cross: Label
var _hint: Label
var _toast: Label
var _alarm: Label
var _signal: ProgressBar
var _scan: ProgressBar
var _play: Control
var _toast_t := 0.0
var _doom: ProgressBar
var _doom_tag: Label
var _boss: ProgressBar
var _stats: PanelContainer
var _stats_text: RichTextLabel


func _init() -> void:
	_play = Control.new()
	_play.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_play)
	debug = _label(_play, 13, Control.PRESET_TOP_LEFT)
	debug.position.y += 34
	_doom_bar()
	_wave = _label(_play, 22, Control.PRESET_CENTER_TOP)
	_wave.position.y = 44
	_stash = _label(_play, 19, Control.PRESET_BOTTOM_LEFT)
	_ammo = _label(_play, 22, Control.PRESET_BOTTOM_RIGHT)
	_cross = _label(_play, 22, Control.PRESET_CENTER)
	_hint = _label(_play, 16, Control.PRESET_CENTER_BOTTOM)
	_alarm = _label(_play, 34, Control.PRESET_CENTER)
	_alarm.position.y -= 150
	_alarm.modulate = Color("ff6a4a")
	_toast = _label(_play, 20, Control.PRESET_CENTER)
	_toast.position.y += 90
	_signal = _bar(Color("ff4fb0"), 80, "SIGNAL")
	_scan = _bar(Color("58c8ff"), 98, "BOX SCANNED")
	_boss = _bar(Color("ff3b30"), 116, "THE HYPERSCALER")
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
	_stats_text.custom_minimum_size = Vector2(860, 0)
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
	b.custom_minimum_size = Vector2(300, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, .55)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", back)
	_play.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	b.position = Vector2(b.position.x - (0.0 if b.size.x > 0 else 150.0), y)
	var tag := _label(b, 11, Control.PRESET_CENTER)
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


func toast(text: String, secs := 3.0) -> void:
	_toast.text = text
	_toast_t = secs


func refresh(g: Game, me: Player, dt: float) -> void:
	_toast_t -= dt
	tips.refresh(g, me, dt)
	_doom.value = g.doom
	_boss.visible = is_instance_valid(g.boss) and not g.over
	if _boss.visible:
		_boss.value = 100.0 * g.boss.hp / (g.boss.max_hp if g.hosting else 255)
	_show_stats(me)
	_toast.modulate.a = clampf(_toast_t * 2, 0, 1)
	var p := g.power
	if g.phase == Game.PREP:
		_wave.text = "Wave %d in %d:%02d" % [g.wave + 1, int(g.timer) / 60.0, int(g.timer) % 60]
	else:
		_wave.text = "WAVE %d    %d slop left" % [g.wave, g.remaining]
	_signal.value = g.signal_level
	_scan.value = g.burn if g.burning else g.scan
	_scan.get_node("Tag").text = "BOX BURNING" if g.burning else "BOX SCANNED"
	_stash.text = "Wood %d\nStone %d\nScrap %d\nFuel %d\n\nPower %d / %d%s" % [
		g.stash.wood, g.stash.stone, g.stash.scrap, g.stash.fuel, p.demand, p.supply,
		"   stored %d" % p.stored if p.stored > 0 else ""]
	_ammo.text = "HP %d\nAmmo %d" % [maxi(0, me.hp), me.ammo]
	if not me.building():
		var w: Dictionary = Items.WEAPONS[me.tool]
		_ammo.text = "%s\nDPS %d   range %d m\n\n" % [w.name, Items.dps(w), w.reach] + _ammo.text
	_cross.text = "+" if me.alive else "CONTINUE?"
	var bar := PackedStringArray()
	var tip := ""
	if me.building():
		for i in Items.BUILDS.size():
			var b: Dictionary = Items.BUILDS[i]
			bar.append(("[%d %s]" if me.tool == 10 + i else "%d %s") % [i + 1, b.name])
		var it: Dictionary = Items.BUILDS[me.tool - 10]
		tip = "%s (%s)" % [it.tip, Items.cost_text(it.cost)]
	else:
		for i in Items.WEAPONS.size():
			if me.owned[i]:
				bar.append(("[%d %s]" if me.tool == i else "%d %s") % [i + 1, Items.WEAPONS[i].name])
		tip = Items.WEAPONS[me.tool].tip
	var near := g.prompt(me)
	_hint.text = "%s%s\n%s\nQ %s   E use   Tab stats   G start wave early   H tips" % [
		near + "\n\n" if near else "", "   ".join(bar), tip, "weapons" if me.building() else "build"]
	if g.won:
		_alarm.text = "THE BOX IS SAFE. HUMANITY KEEPS ITS WEIRD LITTLE THINGS.\nWave %d.  %s" % [g.wave, "Enter: play again" if g.hosting else "Waiting for the host"]
	elif g.over:
		_alarm.text = "HUMANITY'S LAST BACKUP IS NOW TRAINING DATA\nYou reached wave %d.  %s" % [g.wave, "Enter: try again" if g.hosting else "Waiting for the host"]
	elif g.burning:
		_alarm.text = "THE BOX IS BURNING! %d%%\nHold E next to it" % g.burn
	else:
		_alarm.text = ""


func _show_stats(me: Player) -> void:
	_stats.visible = Input.is_physical_key_pressed(KEY_TAB)
	if not _stats.visible:
		return
	var t := "[font_size=22]ARSENAL[/font_size]\n[table=8]"
	for h: String in ["Weapon", "Damage", "Shots/s", "DPS", "Range", "Ammo", "Adds %", "Special"]:
		t += "[cell padding=0,4,18,4][color=#ffcf6a]%s[/color][/cell]" % h
	for i in Items.WEAPONS.size():
		var w: Dictionary = Items.WEAPONS[i]
		var row: Array = ["???", "", "", "", "", "", "", "Find it in a ruin crate"]
		if me.owned[i]:
			row = [w.name, "%d" % w.dmg if w.hits == 1 else "%d x %d" % [w.dmg, w.hits], "%.1f" % (1.0 / w.rate), "%d" % Items.dps(w),
				"%d m" % w.reach, "%d" % w.ammo if w.ammo else "free", "+%d%%" % (w.pct * w.hits), w.special]
		for cell: String in row:
			t += "[cell padding=0,4,18,4][color=%s]%s[/color][/cell]" % ["#ffffff" if i == me.tool else "#b9b9c0", cell]
	_stats_text.text = t + "[/table]"
	_stats.position = (_play.size - _stats.size) * .5
