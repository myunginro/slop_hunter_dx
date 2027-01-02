class_name Shot
extends Node3D
## Any projectile. Everyone sees it; only the owner's copy deals damage.

var vel := Vector3.ZERO
var w: Dictionary
var mine := false
var boom := 0.0
var _bounces := 0
var _hops := 0
var _life := 3.0
var _recent := {}


func setup(index: int, from: Vector3, v: Vector3, is_mine: bool, booming: bool) -> void:
	w = Items.WEAPONS[index]
	position = from
	vel = v
	mine = is_mine
	boom = w.boom if w.boom > 0 else (2.6 if booming else 0.0)
	_life = w.life
	var m := MeshInstance3D.new()
	m.mesh = Models.disc() if index == Items.DISCS else (Models.from_parts("t%d" % index, w.throws) if w.throws else Models.tool(index))
	m.scale = Vector3.ONE * .7 * w.size
	add_child(m)


func _process(dt: float) -> void:
	rotate_y(dt * 18)
	_life -= dt
	var g := Game.inst
	if not g.started:
		queue_free()
		return
	if _life <= 0:
		_end(g)
		return
	vel.y -= w.grav * dt
	var dir := vel.normalized()
	var go := vel.length() * dt
	if mine:
		var e := g.enemy_on_ray(position - dir * w.size * .3, dir, go + .3 * w.size)
		if e and Time.get_ticks_msec() - _recent.get(e.id, -9999) > 400:
			_recent[e.id] = Time.get_ticks_msec()
			if w.boom <= 0:
				g._me.land_hit(g, e, w, dir)
			if _skip(g, e):
				return
			if boom > 0 or not w.pierce:
				_end(g)
				return
	var hit := g.world.raycast(position, dir, go + .1)
	if hit:
		_bounces += 1
		if _bounces > w.bounce:
			_end(g)
			return
		var n: Vector3 = hit.normal
		vel = vel.bounce(n) * (.6 if w.grav > 0 else 1.0)
		position += dir * maxf(0, hit.dist - .1) + n * .05
		Sfx.at("ping", position, 1.0 + _bounces * .1)
	else:
		position += dir * go


## Records skip from one target to the next.
func _skip(g: Game, from: Enemy) -> bool:
	if _hops >= w.hop:
		return false
	var next: Enemy = null
	var near := 11.0
	for e: Enemy in g.enemies.values():
		var d := e.chest().distance_to(from.chest())
		if e != from and d < near and not e.hidden() and not _recent.has(e.id):
			near = d
			next = e
	if next == null:
		return false
	_hops += 1
	position = from.chest()
	vel = (next.chest() - position).normalized() * w.speed
	_life = maxf(_life, 1.0)
	Sfx.at("ping", position, 1.0 + _hops * .12)
	return true


func _end(g: Game) -> void:
	if mine and boom > 0:
		g.req_blast.rpc_id(1, position, boom, int(w.dmg * g._me.power(w)) if w.boom > 0 else 40)
		var to := g._me.position + Vector3.UP * .5 - position
		if to.length() < boom: # rocket jumping
			g._me.vel += to.normalized() * 13.0 * (1.0 - to.length() / boom * .5)
	queue_free()
