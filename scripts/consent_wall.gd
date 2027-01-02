class_name ConsentWall
extends PanelContainer
## The cookie banner from hell. Reject with the key shown (it moves), or accept and lose scrap.

const KEYS: Array[int] = [KEY_Z, KEY_C, KEY_V, KEY_B, KEY_N, KEY_T]
const PARTNERS := ["our 1,482 trusted partners", "a man named Gary", "your refrigerator", "the concept of insurance", "nine different Kevins"]
var left := 0 # how many are stacked up
var key := KEY_Z
var _age := 0.0
var _text: Label
var _keys: HBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.97, .98, 1)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(26)
	style.shadow_size = 30
	style.shadow_color = Color(0, 0, 0, .4)
	add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var title := _line(v, 30, Color("1a4fd0"))
	title.text = "We value your privacy"
	_text = _line(v, 17, Color("3a3f4a"))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 520
	_keys = HBoxContainer.new()
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override("separation", 12)
	v.add_child(_keys)
	hide()


func _line(parent: Node, px: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func ask() -> void:
	left = mini(left + 1, 3)
	if not visible:
		_next()


func clear() -> void:
	left = 0
	hide()


func _next() -> void:
	if left <= 0:
		hide()
		return
	_age = 0
	key = KEYS.pick_random()
	_text.text = "We share your position, ammo count and hopes with %s. Is that OK?" % PARTNERS.pick_random()
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	_keys.add_child(Hud.keycap("Y"))
	_line(_keys, 22, Color("1a8f4a")).text = "ACCEPT ALL (lose 6 scrap)"
	_keys.add_child(Hud.keycap(OS.get_keycode_string(key)))
	_line(_keys, 11, Color("9aa0aa")).text = "reject" # as small as the law allows
	reset_size()
	show()
	Sfx.ui("deny", 1.5)


func _process(dt: float) -> void:
	if not visible:
		return
	_age += dt
	if _age > 9: # it was only ever legitimate interest
		left -= 1
		_next()
		return
	var room := get_parent_control().size
	position = (room - size) * .5 + Vector2(sin(left * 2.1) * 60, left * 18 - 30)
	scale = Vector2.ONE * minf(1, .6 + _age * 4)
	pivot_offset = size * .5


func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.pressed or e.echo:
		return
	if e.physical_keycode == key:
		left -= 1
		_next()
	elif e.physical_keycode == KEY_Y:
		Game.inst.req_accept.rpc_id(1)
		left -= 1
		_next()
