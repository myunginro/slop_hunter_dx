extends Control
## The map. A small one sits in the corner and turns with you; M unfolds the big one with every place named.
## You can keep walking while it is open. Also says where you are when you arrive somewhere.

const SMALL := 168.0
const NEAR := 62.0 # metres from the middle of the small map to its edge
const INK := Color("2b2620")
const PAPER := Color("e9dfc4")
const KINDS := {
	World.GRASS: Color("8b9159"), World.DIRT: Color("96794f"), World.STONE: Color("9d988b"), World.ASPHALT: Color("5f5e5f"), World.SAND: Color("bd7c50"),
	World.JUNK: Color("5f7f58"), World.TAR: Color("2d2a2e"), World.RELIC: Color("c99a35"), World.BEDROCK: Color("4c4a48"), World.TRUNK: Color("56683c"),
}

var _g: Game
var _me: Player
var _tex: ImageTexture
var _task := -1
var _out := []
var _for: World # the world the picture is of
var _seen := -1 # which version of it
var _age := 0.0
var _big := false
var _name: Label
var _name_t := 0.0
var _where := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = Label.new()
	_name.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_name.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_name.position.y = 150
	_name.add_theme_font_size_override("font_size", 30)
	_name.add_theme_color_override("font_color", PAPER)
	_name.add_theme_color_override("font_outline_color", INK)
	_name.add_theme_constant_override("outline_size", 8)
	_name.modulate.a = 0
	add_child(_name)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func toggle() -> void:
	_big = not _big
	_age = 99
	Sfx.ui("take")


func is_open() -> bool:
	return _big


func refresh(g: Game, me: Player, dt: float) -> void:
	_g = g
	_me = me
	visible = g.sandbox == null and g.world != null
	if not visible:
		_big = false
		return
	_age += dt
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_tex = ImageTexture.create_from_image(_out[0])
	if _for != g.world:
		_tex = null
		_where = ""
		_big = false
	if _task < 0 and (_for != g.world or g.world.version != _seen and _age > (4.0 if _big else 20.0)):
		_for = g.world
		_seen = g.world.version
		_age = 0
		_out = []
		_task = WorkerThreadPool.add_task(_paint.bind(g.world.vox, _out))
	var here: String = g.place_at(me.position).get("name", "")
	if here != _where:
		if here != "":
			_name.text = here
			_name_t = 4.0
		_where = here
	_name_t -= dt
	_name.visible = not _big
	_name.modulate.a = clampf(minf(_name_t, (4.0 - _name_t) * 3), 0, 1)
	queue_redraw()


## Runs on a worker thread. One pixel per metre, lit from the north-west.
static func _paint(vox: PackedByteArray, out: Array) -> void:
	var img := Image.create(World.SX, World.SZ, false, Image.FORMAT_RGB8)
	var above := PackedByteArray()
	above.resize(World.SX)
	var nothing := above.duplicate()
	for z in World.SZ:
		var tops := PackedByteArray()
		tops.resize(World.SX)
		var kinds := tops.duplicate()
		var left := World.SX
		for y in range(World.SY - 1, -1, -1):
			var from := z * World.SX + y * World.LAYER
			var line := vox.slice(from, from + World.SX)
			if line == nothing:
				continue
			for x in World.SX:
				if kinds[x] == 0 and line[x] != 0 and line[x] != World.SHELL:
					kinds[x] = line[x]
					tops[x] = y
					left -= 1
			if left == 0:
				break
		for x in World.SX:
			var b := kinds[x]
			var c: Color
			if b <= World.TRUNK:
				c = KINDS.get(b, Color.GRAY)
				var wet := Atlas.water(x + .5, z + .5)
				if wet > tops[x] + 1:
					img.set_pixel(x, z, Color("4f7480").darkened(clampf((wet - tops[x]) * .02, 0, .3)))
					continue
			elif Mesher.SKINS.has(b):
				c = Color(Mesher.SKINS[b][1], 1).lerp(Color("d8cdb0"), .25)
			else:
				c = Color("a8573c")
			var rise := float(tops[x]) - (above[x] + tops[maxi(x - 1, 0)]) * .5
			c = c.lightened(clampf(rise * .07, 0, .35)) if rise > 0 else c.darkened(clampf(-rise * .07, 0, .5))
			c = c.lightened(clampf((tops[x] - 16) * .006, 0, .2))
			img.set_pixel(x, z, c)
		above = tops
	var i := vox.find(World.TRUNK)
	var last := vox.rfind(World.TRUNK)
	while i >= 0 and i <= last: # crowns
		if vox[i - World.LAYER] != World.TRUNK:
			var c := World.cell_of(i)
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var q := Vector2i(c.x + dx, c.z + dz)
					if absi(dx) + absi(dz) < 4 and q.x >= 0 and q.y >= 0 and q.x < World.SX and q.y < World.SZ:
						img.set_pixel(q.x, q.y, img.get_pixel(q.x, q.y).lerp(Color("3f5230"), .75 - .1 * (dx + dz)))
		i = vox.find(World.TRUNK, i + 1)
	img.generate_mipmaps()
	out.append(img)


func _draw() -> void:
	if _tex == null or _me == null or not is_instance_valid(_me) or _g.world == null:
		return
	if _big:
		_draw_big()
	else:
		_draw_small()


var _names: Array[Rect2] = [] # where there is writing already


func _marks() -> Array: # [position, colour, shape]
	var out := [[_g.box_pos, Color("58c8ff"), "tower"]] if _g.stacks else []
	if not _g.stacks and _g.holder != _me.peer and _g.players.has(_g.holder):
		out.append([_g.players[_g.holder].position, Color("58c8ff"), "book"])
	var dishes := _g.power.active(World.DISH)
	for e: Enemy in _g.works():
		out.append([e.position, Color("ff6a4a"), "works"])
	var blink := Color(.6, .9, 1, .4 + .6 * absf(sin(Time.get_ticks_msec() * .005)))
	for e: Enemy in _g.enemies.values():
		if e.kind == Foes.RACK:
			out.append([e.position, Color("ff4fb0"), "rack"])
		elif not e.carrying and dishes.any(func(i: int) -> bool: return _g.power.centre(i).distance_to(e.position) < 200):
			out.append([e.position, Color("ff4fb0"), "foe"])
		if e.carrying:
			out.append([e.position, blink, "book"])
	for id: int in _g.loose: # stolen or dropped, not the ones nobody has found yet
		if _g.props.has(id):
			out.append([_g.props[id].node.position, blink, "book"])
	return out


func _mark(at: Vector2, m: Array) -> void:
	match m[2]:
		"tower":
			draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), INK)
			draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), m[1])
		"works":
			draw_circle(at, 6, INK)
			draw_circle(at, 4.5, m[1])
		"rack":
			draw_rect(Rect2(at - Vector2(5, 8), Vector2(10, 16)), INK)
			draw_rect(Rect2(at - Vector2(3.5, 6.5), Vector2(7, 13)), m[1])
		"foe":
			draw_circle(at, 2.5, m[1])
		"book":
			draw_rect(Rect2(at - Vector2(5, 4), Vector2(10, 8)), INK)
			draw_rect(Rect2(at - Vector2(4, 3), Vector2(8, 6)), m[1])


func _arrow(at: Vector2, angle: float, color: Color, s: float) -> void:
	var tip := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -1.3), Vector2(.85, 1), Vector2(0, .5), Vector2(-.85, 1)]:
		tip.append(at + (p * s).rotated(angle))
	draw_colored_polygon(tip, color)
	tip.append(tip[0])
	draw_polyline(tip, INK, 2.0, true)


func _draw_small() -> void:
	var mid := Vector2(size.x - SMALL * .5 - 18, size.y * .5 - 40)
	const N := 48
	var ring := PackedVector2Array()
	var uv := PackedVector2Array()
	var at := Vector2(_me.position.x, _me.position.z)
	for n in N:
		var d := Vector2.from_angle(TAU * n / N)
		ring.append(mid + d * SMALL * .5)
		uv.append((at + d.rotated(-_me.rotation.y) * NEAR) / Vector2(World.SX, World.SZ))
	draw_circle(mid, SMALL * .5 + 4, Color(INK, .85))
	draw_colored_polygon(ring, Color(1, 1, 1, .94), uv, _tex)
	var place := func(p: Vector3, edge: bool) -> Vector2:
		var d := (Vector2(p.x, p.z) - at).rotated(_me.rotation.y) / NEAR
		if d.length() > .93:
			d = d.normalized() * (.93 if edge else 9.0)
		return mid + d * SMALL * .5
	for m: Array in _marks():
		var q: Vector2 = place.call(m[0], true)
		if m[2] != "foe":
			_mark(q, m)
	for e: Enemy in _g.enemies.values():
		if not e.hidden() and not e.foe.siege and not e.foe.rack:
			var q: Vector2 = place.call(e.position, false)
			if q.distance_to(mid) < SMALL * .5:
				draw_circle(q, 3, Color("ff4fb0"))
	for p: Player in _g.players.values():
		if p != _me:
			_arrow(place.call(p.position, true), _me.rotation.y - p.rotation.y, Color("ffd84a"), 5)
	_arrow(mid, 0, PAPER, 6)
	var font := get_theme_default_font()
	draw_string_outline(font, mid + Vector2(-SMALL * .5, SMALL * .5 + 22), "M: map", HORIZONTAL_ALIGNMENT_CENTER, SMALL, 13, 4, INK)
	draw_string(font, mid + Vector2(-SMALL * .5, SMALL * .5 + 22), "M: map", HORIZONTAL_ALIGNMENT_CENTER, SMALL, 13, PAPER)


func _draw_big() -> void:
	_names.clear()
	var side := minf(size.x - 40, size.y - 112)
	var box := Rect2((size - Vector2(side, side)) * .5 + Vector2(0, 6), Vector2(side, side))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .45))
	draw_rect(box.grow(12), INK)
	draw_rect(box.grow(10), PAPER)
	draw_texture_rect(_tex, box, false, Color(1, .98, .92))
	var k := side / World.SX
	var spot := func(p: Vector3) -> Vector2: return box.position + Vector2(p.x, p.z) * k
	for n in range(1, 8): # a grid to talk about
		var t := side * n / 8
		draw_line(box.position + Vector2(t, 0), box.position + Vector2(t, side), Color(INK, .18), 1)
		draw_line(box.position + Vector2(0, t), box.position + Vector2(side, t), Color(INK, .18), 1)
	var font := get_theme_default_font()
	var big := int(clampf(side / 46, 11, 19))
	for n in 8:
		draw_string(font, box.position + Vector2(side * (n + .5) / 8 - 4, -1), "ABCDEFGH"[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
		draw_string(font, box.position + Vector2(-9, side * (n + .5) / 8 + 4), str(n + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	var here: String = _g.place_at(_me.position).get("name", "")
	var all := _g.world.places.filter(func(p: Dictionary) -> bool: return not p.get("minor", false)) + _g.world.places.filter(func(p: Dictionary) -> bool: return p.get("minor", false))
	for p: Dictionary in all:
		var at: Vector2 = spot.call(p.at)
		if p.get("minor", false):
			_title(font, at, p.name, int(big * .72), Color("ffe08a") if p.name == here else Color("cfc8b4"), box)
			continue
		_title(font, at, p.name, big, Color("ffe08a") if p.name == here else PAPER, box)
		for n: int in p.tier: # how good the pickings are
			draw_circle(at + Vector2((n - (p.tier - 1) * .5) * 10, 9), 4.5, INK)
			draw_circle(at + Vector2((n - (p.tier - 1) * .5) * 10, 9), 3, Items.RARITY_COLOR[p.tier])
	if _g.stacks:
		_title(font, spot.call(_g.box_pos) - Vector2(0, 12), "The Book Tower", big, Color("9fdcff"), box)
	for m: Array in _marks():
		_mark(spot.call(m[0]), m)
	for p: Player in _g.players.values():
		var at: Vector2 = spot.call(p.position)
		_arrow(at, -p.rotation.y, PAPER if p == _me else Color("ffd84a"), 7)
		if p != _me:
			_title(font, at + Vector2(0, 24), _g.names.get(p.peer, ""), 12, Color("ffd84a"), box)
	_title(font, Vector2(size.x * .5, box.end.y + 30), "M: fold the map     dots: how good the loot is     one square: 64 m", 14, PAPER, Rect2(Vector2.ZERO, size))


## Writes a name, moved up or down a line if another one is in the way.
func _title(font: Font, at: Vector2, text: String, s: int, color: Color, keep: Rect2) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var p := Vector2(clampf(at.x - w * .5, keep.position.x + 4, keep.end.x - w - 4), at.y)
	for step: int in [0, 1, -1, 2, -2, 3, -3]:
		var r := Rect2(p.x, at.y + step * 11 - s, w, s)
		if step == -3 or not _names.any(func(o: Rect2) -> bool: return o.intersects(r)):
			p.y = at.y + step * 11
			_names.append(Rect2(p.x, p.y - s, w, s))
			break
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 7, INK)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)
