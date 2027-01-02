class_name Compass
extends Control
## A strip showing which way things are: the book tower, stolen boxes, siege works and where the next wave comes from.

const WIDTH := 420.0
const VIEW := 2.4 # radians across the strip
var g: Game
var me: Player


func _init() -> void:
	size = Vector2(WIDTH, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _at(angle: float) -> float:
	var ahead := atan2(-cos(me.rotation.y), -sin(me.rotation.y))
	return angle_difference(ahead, angle) / VIEW


func _bearing(to: Vector3) -> float:
	return atan2(to.z - me.position.z, to.x - me.position.x)


## The pile, or before there is one, whoever carries it.
func _home() -> Vector3:
	return g.box_pos if g.stacks or not g.players.has(g.holder) else g.players[g.holder].position


func _far() -> bool:
	return me.position.distance_to(_home()) > 3


func _draw() -> void:
	if g == null or me == null or not is_instance_valid(me):
		return
	draw_rect(Rect2(0, 6, WIDTH, 20), Color(0, 0, 0, .4))
	var font := get_theme_default_font()
	for i in 24:
		var x := _at(i * TAU / 24)
		if absf(x) < .48:
			var px := WIDTH * (.5 + x)
			if i % 6 == 0 and absf(x - _at(_bearing(_home()))) * WIDTH < 15 and _far():
				continue # the tower's mark goes here
			elif i % 6 == 0:
				draw_string(font, Vector2(px - 6, 22), ["E", "S", "W", "N"][i / 6], HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
			else:
				draw_line(Vector2(px, 20), Vector2(px, 26), Color(1, 1, 1, .4), 1)
	if g.threat.has("dir"):
		var t := Time.get_ticks_msec() * .004
		_mark(g.threat.dir, Color("ff4fb0"), 7 + sin(t) * 1.5, true)
	for e: Enemy in g.works():
		_mark(_bearing(e.position), Color("ff6a4a") if e.pct >= 100 else Color("ffcf6a"), 5, false)
	if _far():
		_mark(_bearing(_home()), Color("58c8ff"), 7, false)
	# Stolen and dropped books blink.
	var blink := Color(.6, .9, 1, .5 + .5 * sin(Time.get_ticks_msec() * .012))
	for e: Enemy in g.enemies.values():
		if e.kind == Foes.RACK:
			_mark(_bearing(e.position), Color("ff4fb0"), 6, false)
		if e.carrying:
			_mark(_bearing(e.position), blink, 6, true)
	for id: int in g.loose:
		if g.props.has(id):
			_mark(_bearing(g.props[id].node.position), blink, 4, false)


## Marks off the strip sit at its edge, so you know which way to turn.
func _mark(angle: float, color: Color, r: float, wedge: bool) -> void:
	var x := WIDTH * (.5 + clampf(_at(angle), -.5, .5))
	var p := PackedVector2Array([Vector2(x - r, 0), Vector2(x + r, 0), Vector2(x, r * 1.6)]) if wedge \
		else PackedVector2Array([Vector2(x, 16 - r), Vector2(x + r, 16), Vector2(x, 16 + r), Vector2(x - r, 16)])
	draw_colored_polygon(p, color)
