extends Node3D
## Practice range: every weapon, endless ammo, and one of every enemy standing still in a row.
## Nothing here counts toward unlocks, and nothing fights back.

const ROW := -14.0 # how far in front of the start the enemies stand
const RESPAWN := 1.5
const CHARACTER_PREVIEW := preload("res://assets/human/combined_preview.glb")
## Platforms, in cells from the start: [corner, size]. Steps up to a deck facing the row, and islands to hop between.
const PLATFORMS := [
	[Vector3i(-3, 0, 6), Vector3i(6, 1, 3)], [Vector3i(-3, 1, 9), Vector3i(6, 1, 3)], [Vector3i(-3, 2, 12), Vector3i(6, 1, 3)],
	[Vector3i(-16, 3, 15), Vector3i(32, 1, 5)],
	[Vector3i(-15, 0, 2), Vector3i(4, 1, 4)], [Vector3i(-21, 2, 0), Vector3i(4, 1, 4)], [Vector3i(-27, 4, -3), Vector3i(4, 1, 4)],
	[Vector3i(-22, 7, -8), Vector3i(6, 1, 4)],
	[Vector3i(11, 0, 2), Vector3i(4, 1, 4)], [Vector3i(17, 2, 0), Vector3i(4, 1, 4)], [Vector3i(23, 4, -3), Vector3i(4, 1, 4)],
	[Vector3i(16, 7, -8), Vector3i(6, 1, 4)],
]

const LOT := Vector2i(-40, 45) # the front of the building creator's lot, from the start. It faces east
const LOT_MOST := 40

var _building := {} # what Maker said about the one that stands there now
var _maker: Maker
var _ladders := PackedInt32Array()
var _stands: Array = [] # {kind, at, id, sign, wait, burn}


static func blocks() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for p: Array in PLATFORMS:
		for y in p[1].y:
			for z in p[1].z:
				for x in p[1].x:
					out.append(p[0] + Vector3i(x, y, z))
	return out


static func arsenal() -> Array[int]:
	var out: Array[int] = []
	for i in Items.WEAPONS.size():
		if Items.WEAPONS[i].rarity >= 0: # the rest are projectiles
			out.append(i)
	return out


func start(g: Game, me: Player) -> void:
	me.bag = arsenal()
	me.position = g.box_pos + Vector3.UP * .1
	me.rotation.y = 0
	me.set_tool(Items.PISTOL)
	me.cam.environment = _air()
	_add_character_preview(g)
	# Ordinary slop in the middle, then siege works, with the bosses at the ends.
	var kinds := range(Foes.LIST.size()).filter(func(k: int) -> bool: return not Foes.LIST[k].boss and not Foes.LIST[k].siege and not Foes.LIST[k].rack)
	for k in Foes.LIST.size():
		if Foes.LIST[k].siege or Foes.LIST[k].rack:
			kinds.append(k)
	kinds.push_front(Foes.BOSS)
	kinds.append(Foes.CEO)
	var widths := kinds.map(func(k: int) -> float: return maxf(3.0, Models.enemy(k).get_aabb().size.x + 1.2))
	var x: float = widths.reduce(func(a: float, b: float) -> float: return a + b) * -.5
	for i in kinds.size():
		var k: int = kinds[i]
		var at := g.box_pos + Vector3(x + widths[i] * .5, 0, ROW)
		x += widths[i]
		var sign := Label3D.new()
		sign.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		sign.pixel_size = .006
		sign.font_size = 40
		sign.outline_size = 12
		sign.width = (widths[i] - .3) / sign.pixel_size
		sign.autowrap_mode = TextServer.AUTOWRAP_WORD
		sign.modulate = Color("bff2ff")
		add_child(sign)
		if k in [Foes.FLYER, Foes.SPAM]:
			at.y += 1.3
		# Above the damage percent, and above the label siege works carry.
		sign.position = at + Vector3.UP * (maxf(Foes.LIST[k].h, Models.enemy(k).get_aabb().end.y) + (1.7 if Foes.LIST[k].siege else .85))
		_stands.append({kind = k, at = at, id = 0, sign = sign, wait = 0.0, burn = 0.0})


func _add_character_preview(g: Game) -> void:
	var preview := CHARACTER_PREVIEW.instantiate() as Node3D
	preview.name = "CharacterPreview"
	add_child(preview)
	preview.position = g.box_pos + Vector3(2.8, 0.0, -5.0)
	preview.position.y = g.world.ground(preview.position.x, preview.position.z)
	preview.rotation.y = -.40
	var sign := Label3D.new()
	sign.text = "CHARACTER PREVIEW"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = .004
	sign.font_size = 32
	sign.modulate = Color("bff2ff")
	sign.position.y = 2.04
	preview.add_child(sign)


# --- Building creator -----------------------------------------------------------

func has_building() -> bool:
	return not _building.is_empty()


## Clears the lot and puts up something new. size: how wide it is along the street, and how deep.
func raise(g: Game, recipe: Dictionary, size: Vector2i) -> Dictionary:
	_raze(g)
	var w := g.world
	var mid := Vector3i(g.box_pos.floor())
	@warning_ignore("integer_division")
	var lot := Rect2i(mid.x + LOT.x - size.y, mid.z + LOT.y - size.x / 2, size.y, size.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = recipe.seed
	var arch := Architect.new(w, rng)
	arch._place("", Vector3(lot.get_center().x, mid.y, lot.get_center().y), Vector2(lot.size) * .5, 2)
	var o := recipe.duplicate()
	o.merge({lot = lot, y = mid.y, front = Architect.EAST}, true)
	_maker = Maker.new(arch)
	_building = _maker.make(o)
	_building.size = size
	w.decor.prune(w)
	arch._tidy()
	w.decor.show(w)
	_refresh(w)
	_ladders = w.made.duplicate()
	for i in _ladders:
		if w.vox[i] == World.LADDER:
			g.power.add(i, World.LADDER)
	for s: Dictionary in w.places[0].spots:
		g._fill_spot(s)
	return _building


func _raze(g: Game) -> void:
	var w := g.world
	for p in w.places:
		for s: Dictionary in p.spots:
			g.take_prop(s.get("prop", -1))
	w.places.clear()
	for i in _ladders:
		g.power.remove(i)
	w.made.clear()
	w.decor.clear()
	w.restore(_ground(g))
	_building = {}


## The lot and the strip around it where canopies, ladders and eaves may reach.
func _ground(g: Game) -> Rect2i:
	var mid := Vector3i(g.box_pos.floor())
	@warning_ignore("integer_division")
	return Rect2i(mid.x + LOT.x - LOT_MOST, mid.z + LOT.y - LOT_MOST / 2, LOT_MOST, LOT_MOST).grow(4)


func _refresh(w: World) -> void:
	w.redraw(_ground(Game.inst))


## Stands you in front of it: at the door, or far enough back to see it all.
func visit(near: bool) -> void:
	if _building.is_empty():
		return
	var g := Game.inst
	var me := g._me
	var high: float = _building.storeys * Maker.STYLES[_building.style].h
	var back := 4.0 if near else maxf(high * 1.3, _building.size.x * .95) + 6
	me.position = Vector3(g.box_pos.x + LOT.x + back, g.box_pos.y + .1, _building.door.z if near and _building.door != Vector3.ZERO else g.box_pos.z + LOT.y + (0.0 if near else back * .45))
	me.vel = Vector3.ZERO
	var to := Vector3(g.box_pos.x + LOT.x - _building.size.y * .5, 0, _building.door.z if near else g.box_pos.z + LOT.y) - me.position
	me.rotation.y = atan2(-to.x, -to.z) + (0.0 if near else .2) # leaves room for the panel
	me.pitch = 0.0 if near else atan2(high * .4, back)


## Host tick, in place of waves and enemy minds.
func step(dt: float, g: Game) -> void:
	g._me.ammo = 999
	for s: Dictionary in _stands:
		if not g.enemies.has(s.id):
			s.wait -= dt
			if s.wait <= 0:
				_stand_up(s, g)
			continue
		var e: Enemy = g.enemies[s.id]
		e.stun -= dt
		e.slow -= dt
		e.burn -= dt
		s.burn -= dt
		if e.burn > 0 and s.burn <= 0:
			s.burn = .5
			g.hurt_enemy(e, 5)
		s.sign.text = "%s\n%d / %d" % [e.foe.name, maxi(0, e.hp), e.max_hp]


func _stand_up(s: Dictionary, g: Game) -> void:
	var e := g._make_enemy(g._take_id(), s.kind, s.at)
	e.rotation.y = PI # facing you
	e.buried = false
	if e.foe.siege:
		e.pct = 100 # finished
	s.id = e.id
	s.wait = RESPAWN


func _air() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("15181b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfe3ea")
	env.ambient_light_energy = .75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = .6
	env.fog_enabled = true
	env.fog_light_color = Color("15181b")
	env.fog_density = .009
	return env
