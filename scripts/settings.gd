extends ColorRect
## Display settings, kept between sessions. Opens from the main menu, or with Esc during a game.
## In a window, the resolution is the window's size. In fullscreen it is how finely the 3D view is drawn; text stays sharp.

signal leave

const FILE := "user://settings.cfg"
const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1440, 900), Vector2i(1600, 900), Vector2i(1680, 1050),
	Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(2880, 1800),
	Vector2i(3200, 1800), Vector2i(3440, 1440), Vector2i(3840, 2160), Vector2i(5120, 2880),
]

var size_now := Vector2i(1280, 720)
var full := false
var vsync := true

var _sizes: OptionButton
var _mode: OptionButton
var _sync: CheckButton
var _note: Label
var _back: Button
var _leave: Button
var _turn := 0 # the newest apply() wins


func _init() -> void:
	color = Color(0, 0, 0, .6)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(mid)
	var panel := PanelContainer.new()
	var paper := Hud._panel(Color(.08, .08, .1, .97), Color(1, 1, 1, .12), 1)
	paper.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", paper)
	mid.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 420
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(Hud._plain("SETTINGS", 22, Color("ffcf6a")))
	_mode = OptionButton.new()
	_mode.add_item("Window")
	_mode.add_item("Fullscreen")
	_mode.item_selected.connect(func(i: int) -> void:
		full = i == 1
		_changed())
	_row(v, "Display", _mode)
	_sizes = OptionButton.new()
	_sizes.item_selected.connect(func(i: int) -> void:
		size_now = _sizes.get_item_metadata(i)
		_changed())
	_row(v, "Resolution", _sizes)
	_sync = CheckButton.new()
	_sync.toggled.connect(func(on: bool) -> void:
		vsync = on
		_changed())
	_row(v, "VSync (no tearing)", _sync)
	_note = Hud._plain("", 13, Color("9a9aa6"))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 420
	v.add_child(_note)
	_back = _button(v, close)
	_leave = _button(v, func() -> void: leave.emit())
	_leave.text = "Leave to main menu"
	hide()


func _ready() -> void:
	get_window().size_changed.connect(_sharpen)
	if _own_window():
		var c := ConfigFile.new()
		if c.load(FILE) == OK:
			size_now = c.get_value("display", "size", size_now)
			full = c.get_value("display", "fullscreen", full)
			vsync = c.get_value("display", "vsync", vsync)
			apply()


func open() -> void:
	_back.text = "Back to the game" if Game.inst.started else "Back"
	_leave.visible = Game.inst.started
	_list()
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	hide()
	if Game.inst.started:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


## Tests and benchmarks leave the player's saved settings alone.
static func _own_window() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.trim_prefix("--").split("=")[0] in ["test", "bench"]:
			return false
	return true


static func _fixed() -> bool: # the editor's Game tab decides the window size
	return Engine.is_embedded_in_editor()


## Every size this screen has room for, and the screen's own size in fullscreen.
func choices() -> Array[Vector2i]:
	var screen := DisplayServer.window_get_current_screen()
	var room := DisplayServer.screen_get_size(screen)
	if not full:
		var frame := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
		room = DisplayServer.screen_get_usable_rect(screen).size - frame.max(Vector2i.ZERO)
	var out: Array[Vector2i] = []
	for s in SIZES:
		if s.x <= room.x and s.y <= room.y:
			out.append(s)
	if full and not room in out:
		out.append(room)
	if out.is_empty():
		out.append(SIZES[0])
	return out


func _list() -> void:
	var all := choices()
	if not size_now in all: # too big for this screen or mode
		size_now = all[-1]
	_sizes.clear()
	for s in all:
		_sizes.add_item("%d x %d" % [s.x, s.y] + ("  (screen)" if s == DisplayServer.screen_get_size(DisplayServer.window_get_current_screen()) else ""))
		_sizes.set_item_metadata(-1, s)
		if s == size_now:
			_sizes.select(_sizes.item_count - 1)
	_mode.select(int(full))
	_mode.disabled = _fixed()
	_sync.set_pressed_no_signal(vsync)
	if _fixed():
		_note.text = "Running inside the editor, which sets the window size. Resolution only changes how finely the 3D view is drawn here."
	elif full:
		_note.text = "Lower is faster. Only the 3D view changes: text stays sharp."
	else:
		_note.text = "Smaller windows are faster."


func _changed() -> void:
	_list()
	apply()
	if _own_window():
		var c := ConfigFile.new()
		c.set_value("display", "size", size_now)
		c.set_value("display", "fullscreen", full)
		c.set_value("display", "vsync", vsync)
		c.save(FILE)


func apply() -> void:
	_turn += 1
	var turn := _turn
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if not size_now in choices():
		size_now = choices()[-1]
	var win := get_window()
	_sharpen()
	if _fixed():
		return
	if full:
		win.mode = Window.MODE_FULLSCREEN
		return
	if win.mode != Window.MODE_WINDOWED:
		win.mode = Window.MODE_WINDOWED
	# Leaving fullscreen is animated on some systems, and a resize during it is lost. Ask until it sticks.
	for i in 12:
		if turn != _turn:
			return
		if win.mode == Window.MODE_WINDOWED:
			if win.size != size_now:
				win.size = size_now
			else:
				win.move_to_center()
				return
		await get_tree().create_timer(.2).timeout


## How finely to draw the 3D view, measured against the window we really got: a fullscreen one can be shorter than the screen.
func _sharpen() -> void:
	var win := get_window()
	var drawn := 1.0
	if _fixed() or (full and win.mode == Window.MODE_FULLSCREEN):
		drawn = clampf(float(size_now.y) / win.size.y, .25, 1.0)
	win.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if drawn < .99 else Viewport.SCALING_3D_MODE_BILINEAR
	win.scaling_3d_scale = drawn


func _row(parent: Node, text: String, what: Control) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := Hud._plain(text, 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	what.focus_mode = Control.FOCUS_NONE
	what.custom_minimum_size.x = 210 if what is OptionButton else 0
	h.add_child(what)


func _button(parent: Node, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b
