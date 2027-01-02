class_name BookTower
extends Node3D
## The last boxes of real books, stacked up. Boxes pop in and out as they come home or get stolen.

const LAYERS: Array[int] = [4, 3, 2, 1]
var _boxes: Array[MeshInstance3D] = []
var _kept := {} # key -> things shown around the boxes


func _process(_dt: float) -> void:
	var n := mini(Game.inst.books, 46)
	while _boxes.size() < n:
		var b := MeshInstance3D.new()
		b.mesh = Models.book_box()
		b.transform = spot(_boxes.size())
		add_child(b)
		_boxes.append(b)
		b.scale = Vector3.ONE * .2
		b.create_tween().tween_property(b, "scale", Vector3.ONE, .35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	while _boxes.size() > n:
		var b: MeshInstance3D = _boxes.pop_back()
		var tw := b.create_tween()
		tw.tween_property(b, "position", b.position + Vector3.UP * .7, .12)
		tw.tween_property(b, "scale", Vector3.ONE * .01, .12)
		tw.tween_callback(b.queue_free)
	for k: String in Game.inst.hoard:
		var line: Array = _kept.get_or_add(k, [])
		var many := mini(Game.inst.hoard[k], 8)
		while line.size() > many:
			line.pop_back().queue_free()
		while line.size() < many:
			var m := MeshInstance3D.new()
			m.mesh = Models.prop(Items.kind_of(k))
			m.transform = corner(k, line.size())
			add_child(m)
			line.append(m)


## Everything else has its place: parts on the near side, art leaning on the boxes, people standing around it.
static func corner(k: String, i: int) -> Transform3D:
	var n := Items.PARTS.keys().find(Items.kind_of(k))
	var a := n * 1.05 + i * .16
	var r := 1.35 + (i % 2) * .3
	if k == "art":
		a = PI + i * .5
	elif k == "expert":
		a = i * TAU / 8 + .4
		r = 2.9
	var p := Vector3(cos(a) * r, 0, sin(a) * r)
	return Transform3D(Basis(Vector3.UP, atan2(-p.x, -p.z) + (PI if k == "expert" else 0.0) + sin(i * 3.1) * .2), p)


static func spot(i: int) -> Transform3D:
	if i >= 10: # a growing library: stacks of three in a ring around the first tower
		@warning_ignore("integer_division")
		var s := (i - 10) / 3
		var a := s * TAU / 12 + PI / 2 + .26
		return Transform3D(Basis(Vector3.UP, -a + sin(i * 5.1) * .15), Vector3(cos(a) * 2.2, ((i - 10) % 3) * .52, sin(a) * 2.2))
	var layer := 0
	var at := i
	while layer < LAYERS.size() - 1 and at >= LAYERS[layer]:
		at -= LAYERS[layer]
		layer += 1
	var n := LAYERS[layer]
	var p := Vector3.UP * layer * .52
	if n == 4:
		p += Vector3((at % 2 - .5) * .82, 0, (at / 2 - .5) * .68)
	elif n == 3:
		p += Vector3((at - 1) * .5, 0, .3 if at == 1 else -.3)
	elif n == 2:
		p += Vector3((at - .5) * .7, 0, 0)
	return Transform3D(Basis(Vector3.UP, sin(i * 5.1) * .22), p)
