class_name Rubble
extends Node3D
## Part of a structure coming down. Lopsided pieces swing over their edge, the rest drop.

const PULL := 22.0

var cells := PackedInt32Array()
var blocks := PackedByteArray()
var _lean := Vector3.ZERO
var _axis := Vector3.ZERO
var _turn := 0.0
var _turning := .25
var _fall := 0.0
var _age := 0.0
var _spin := Vector3.ZERO


## Called before the cells are emptied, so their models can be borrowed.
func setup(g: Game, from: PackedInt32Array, lean: Vector3, pivot: Vector3) -> void:
	cells = from
	_lean = lean
	var mid := Vector3.ZERO
	for i in cells:
		mid += (Vector3(World.cell_of(i)) + Vector3.ONE * .5) / cells.size()
	position = pivot if lean != Vector3.ZERO else mid
	_axis = Vector3.UP.cross(lean).normalized() if lean != Vector3.ZERO else Vector3.ZERO
	_spin = Vector3(sin(mid.x * 7), 0, cos(mid.z * 5)) * .5
	for i in cells:
		blocks.append(g.world.vox[i])
		var old: Node3D = g.fort.model(i)
		if old == null and g.power.machines.has(i):
			old = g.power.machines[i].node
		if old is MeshInstance3D:
			var m := MeshInstance3D.new()
			m.mesh = old.mesh
			m.transform = Transform3D(old.transform.basis, old.position - position)
			add_child(m)


func _process(dt: float) -> void:
	dt = minf(dt, .05)
	_age += dt
	if _lean != Vector3.ZERO and _turn < 1.3:
		_turning += sin(maxf(_turn, .1)) * 9.0 * dt + .8 * dt
		_turn += _turning * dt
		basis = Basis(_axis, _turn)
	else:
		_fall += PULL * dt
		position.y -= _fall * dt
		rotation += _spin * dt
	if _age > 4 or _touching():
		_land()


func _touching() -> bool:
	if _age < .12:
		return false
	var w := Game.inst.world
	for m: Node3D in get_children():
		var p := m.global_transform * Vector3(0, .1, 0)
		if p.y < 1 or w.density(p) > World.SOLID_D or w.solid_of[w.block(Vector3i(p.floor()))] & World.FOR_PLAYERS and _turn == 0.0:
			return true
		if _turn > .5 and w.density(m.global_transform * Vector3(0, .9, 0)) > World.SOLID_D:
			return true
	return false


func _land() -> void:
	var g := Game.inst
	var spots := PackedVector3Array()
	for k in get_child_count():
		var p := (get_child(k) as Node3D).global_transform * Vector3(0, .5, 0)
		spots.append(p)
		if k < 14:
			g.burst(p, Looks.dust(blocks[mini(k, blocks.size() - 1)]), 7, 4.5)
	Sfx.at("crack", global_position)
	g.rubble_landed(spots, blocks)
	queue_free()
