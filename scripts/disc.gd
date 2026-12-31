class_name Disc
extends Node3D
## A ricocheting trial CD. Everyone sees it; only the shooter's copy deals damage.

var vel := Vector3.ZERO
var mine := false
var _bounces := 0
var _life := 3.0
var _recent := {}


func setup(from: Vector3, v: Vector3, is_mine: bool) -> void:
	position = from
	vel = v
	mine = is_mine
	var m := MeshInstance3D.new()
	m.mesh = Models.disc()
	add_child(m)


func _process(dt: float) -> void:
	rotate_y(dt * 25)
	_life -= dt
	var g := Game.inst
	if _life <= 0 or not g.started:
		queue_free()
		return
	var dir := vel.normalized()
	var go := vel.length() * dt
	if mine:
		var info: Dictionary = Items.WEAPONS[Items.DISCS]
		var e := g.enemy_on_ray(position, dir, go + .3)
		if e and Time.get_ticks_msec() - _recent.get(e.id, -9999) > 400:
			_recent[e.id] = Time.get_ticks_msec()
			g.req_hit.rpc_id(1, e.id, info.dmg, dir * info.force, info.pct)
	var hit := g.world.raycast(position, dir, go + .1)
	if hit:
		_bounces += 1
		if _bounces > 5:
			queue_free()
			return
		var n: Vector3 = hit.normal
		vel = vel.bounce(n)
		position += dir * maxf(0, hit.dist - .1) + n * .05
		Sfx.at("ping", position, 1.0 + _bounces * .12)
	else:
		position += dir * go
