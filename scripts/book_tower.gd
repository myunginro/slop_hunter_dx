class_name BookTower
extends Node3D
## The last boxes of real books, stacked up. Boxes pop in and out as they come home or get stolen.

const LAYERS: Array[int] = [4, 3, 2, 1]
var _boxes: Array[MeshInstance3D] = []


func _process(_dt: float) -> void:
	var n := Game.inst.books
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


static func spot(i: int) -> Transform3D:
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
