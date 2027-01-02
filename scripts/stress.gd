class_name Stress
## Works out whether a structure stands up. Everything built has weight.
## 1. Pieces with nothing underneath hang off their neighbours, and every joint has a limit to how much it can bend.
## 2. Everything above any level has to keep its centre of gravity over what carries it.
## 3. Weight runs down to the ground, and can crush what is at the bottom.
## Pure: the same world gives the same answer on every computer.

const LIMIT := 1500 # cells looked at in one go

## By tier: scrap wood, brick, steel and car doors, firewall, concrete.
const WEIGHT := [40.0, 200.0, 90.0, 260.0, 300.0] # kg for one square of wall
const NAILED := [45.0, 60.0, 100.0, 70.0, 260.0] # kg-metres a plain joint takes
const WELDED := [200.0, 250.0, 600.0, 600.0, 900.0]
const CRUSH := [900.0, 4000.0, 2500.0, 5000.0, 12000.0] # kg one cell can carry
const SIDES := [1, -1, World.SX, -World.SX]
const AROUND := [1, -1, World.SX, -World.SX, World.LAYER, -World.LAYER]


static func bonds(b: int) -> bool:
	return World.shape_of[b] in Fort.JOINED


static func fixed(b: int) -> bool:
	return b != World.AIR and b <= World.BEDROCK or b == World.SLAB or World.is_old(b)


## Is something from the old world right beside this, for a piece to hang on to?
static func anchored(w: World, i: int) -> bool:
	for d: int in SIDES:
		if w.vox[i + d] >= World.OLD and (bonds(w.vox[i + d]) or w.vox[i + d] == World.MASS):
			return true
	return false


static func weight(b: int) -> float:
	var s := World.shape_of[b]
	var t := World.tier_of[b] - 1
	match s:
		Fort.NONE:
			var total := 0
			for n: int in Builds.of(b).get("cost", {}).values():
				total += n
			return clampf(total * 7.0, 8, 260)
		Fort.FLOOR, Fort.HALF: return WEIGHT[t] * .5
		Fort.ROOF: return 9.0
		Fort.PILLAR, Fort.BEAM: return [25.0, 60.0, 60.0, 60.0, 140.0][t]
		Fort.DECK: return WEIGHT[t] * .7
		Fort.POST: return 60.0
		Fort.HOG: return 200.0
		Fort.JERSEY: return 400.0
		Fort.BAGS: return 120.0
	return WEIGHT[t]


static func _strong(b: int, welded: bool) -> float:
	var t := World.tier_of[b] - 1
	return (WELDED if welded else NAILED)[t] * (8.0 if World.shape_of[b] in [Fort.PILLAR, Fort.BEAM] else 1.0)


static func _carries(b: int) -> float:
	if World.tier_of[b] == 0:
		return INF
	return CRUSH[World.tier_of[b] - 1] * (2.4 if World.shape_of[b] == Fort.PILLAR else 1.0)


## seeds: cells to start from. extra: pieces to imagine as already built.
## Returns {strain: {cell: 0..1+}, falls: [{cells, lean, pivot}], weight}.
static func solve(w: World, seeds: Array, extra := {}) -> Dictionary:
	var vox := w.vox
	var kind := {} # every cell in the structure -> block
	var open := seeds.duplicate()
	while not open.is_empty() and kind.size() < LIMIT:
		var i: int = open.pop_back()
		if kind.has(i) or i < World.LAYER or i >= vox.size() - World.LAYER:
			continue
		var b: int = extra.get(i, vox[i])
		if b <= World.TRUNK or b == World.SITE or fixed(b) or b == World.FILL:
			continue
		kind[i] = b
		open.append(i + World.LAYER) # whatever stands on it
		if bonds(b):
			open.append(i - World.LAYER)
			for d: int in SIDES:
				if bonds(extra.get(i + d, vox[i + d])):
					open.append(i + d)
		elif not fixed(extra.get(i - World.LAYER, vox[i - World.LAYER])):
			open.append(i - World.LAYER)
	var strain := {}
	var falls := []
	var total := 0.0
	# What stands on its own feet, lowest first.
	var order := kind.keys()
	order.sort()
	var depth := {}
	var line := []
	for i: int in order:
		total += weight(kind[i])
		var b: int = kind[i]
		var u := i - World.LAYER
		var under: int = kind.get(u, vox[u])
		var ok := fixed(under) or (depth.has(u) and Fort.holds(under))
		if World.shape_of[b] in Fort.HANGS:
			ok = false
		ok = ok or bonds(b) and anchored(w, i)
		ok = ok or b == World.ROPE # it holds, whatever it is tied to
		if b == World.LADDER and not ok: # ladders hook onto each other and onto walls
			ok = under == World.LADDER and depth.has(u)
			for d: int in SIDES:
				ok = ok or fixed(vox[i + d]) or bonds(kind.get(i + d, vox[i + d]))
		if ok:
			depth[i] = 0
			line.append(i)
	# The rest hangs, nearest first. Standing on something beats beams, beams beat floor, and walls come last.
	var queue := {0: line.duplicate()}
	line.clear()
	var settled := {}
	var far := 0
	while not queue.is_empty():
		if not queue.has(far):
			far += 1
			continue
		var batch: Array = queue[far]
		queue.erase(far)
		for i: int in batch:
			if settled.has(i) or depth[i] != far:
				continue
			settled[i] = true
			line.append(i)
			if not bonds(kind[i]):
				continue
			for d: int in AROUND:
				var j := i + d
				if not kind.has(j) or settled.has(j):
					continue
				var step := 30
				if d == World.LAYER and Fort.holds(kind[i]):
					step = 1
				elif not bonds(kind[j]):
					continue
				elif World.shape_of[kind[j]] == Fort.BEAM:
					step = 10
				elif World.shape_of[kind[j]] == Fort.FLOOR:
					step = 20
				if far + step < depth.get(j, 1 << 20):
					depth[j] = far + step
					if not queue.has(far + step):
						queue[far + step] = []
					queue[far + step].append(j)
		far += 1
	var loose := PackedInt32Array()
	for i: int in order:
		if not depth.has(i):
			loose.append(i)
	if not loose.is_empty():
		falls.append({cells = loose, lean = Vector3.ZERO, pivot = Vector3.ZERO})
	# Bending: hand each hanging piece's weight inward, splitting it between everything it holds on to.
	var load := {} # cell -> Vector3(weight, weight * x, weight * z)
	var snapped := {}
	var carried := {} # cell -> weight passed to it
	for i: int in line:
		var c := World.cell_of(i)
		load[i] = Vector3(1, c.x, c.z) * weight(kind[i])
	for n in range(line.size() - 1, -1, -1):
		var i: int = line[n]
		if depth[i] == 0:
			carried[i] = load[i].x
			continue
		var held := _held_by(i, kind, depth)
		var c := World.cell_of(i)
		for j: int in held:
			var share: Vector3 = load[i] / held.size()
			var q := World.cell_of(j)
			var bend := Vector2(share.y - share.x * (c.x + q.x) * .5, share.z - share.x * (c.z + q.z) * .5).length()
			var most := 1e9
			if bonds(kind[i]):
				var welded: bool = w.welds.has(i) or w.welds.has(j)
				most = minf(_strong(kind[i], welded), _strong(kind[j], welded))
			var s := bend / most
			strain[i] = maxf(strain.get(i, 0), s)
			strain[j] = maxf(strain.get(j, 0), s)
			load[j] += share
			if s > 1:
				snapped[i] = true
	# Anything further out than a snapped joint comes down with it.
	if not snapped.is_empty():
		var gone := {}
		for i: int in line:
			if depth[i] == 0:
				continue
			if snapped.has(i) or _held_by(i, kind, depth).all(func(j: int) -> bool: return gone.has(j)):
				gone[i] = true
		falls.append({cells = PackedInt32Array(gone.keys()), lean = Vector3.ZERO, pivot = Vector3.ZERO})
	# Crushing: top to bottom down each column.
	for n in range(order.size() - 1, -1, -1):
		var i: int = order[n]
		if depth.get(i, 1) != 0:
			continue
		var s: float = carried[i] / _carries(kind[i])
		strain[i] = maxf(strain.get(i, 0), s)
		if s > 1:
			falls.append({cells = PackedInt32Array([i]), lean = Vector3.ZERO, pivot = Vector3.ZERO})
		var u := i - World.LAYER
		if depth.get(u, 1) == 0:
			carried[u] += carried[i]
	_balance(w, kind, depth, order, strain, falls)
	return {strain = strain, falls = falls, weight = total}


## What a hanging piece puts its weight on: whatever it stands on, or else all that hold it from the side.
static func _held_by(i: int, kind: Dictionary, depth: Dictionary) -> Array:
	var u := i - World.LAYER
	if depth.get(u, 1 << 20) < depth[i] and Fort.holds(kind[u]) and World.shape_of[kind[i]] not in Fort.HANGS:
		return [u]
	var out := []
	for d: int in AROUND:
		if depth.get(i + d, 1 << 20) < depth[i] and bonds(kind[i]) and bonds(kind[i + d]):
			out.append(i + d)
	return out


## Top level downward: is the centre of gravity of everything up here over what carries it?
static func _balance(w: World, kind: Dictionary, depth: Dictionary, order: Array, strain: Dictionary, falls: Array) -> void:
	var boss := {} # union-find
	var sums := {} # root -> Vector3(weight, weight * x, weight * z)
	var feet := {} # root -> cells of it that stand on solid ground
	var cells := {} # root -> every cell of it
	var find := func(i: int) -> int:
		while boss[i] != i:
			boss[i] = boss[boss[i]]
			i = boss[i]
		return i
	var at := order.size() - 1
	while at >= 0:
		@warning_ignore("integer_division")
		var y: int = order[at] / World.LAYER
		var level := []
		while at >= 0 and order[at] >= y * World.LAYER:
			var i: int = order[at]
			at -= 1
			if not depth.has(i):
				continue
			level.append(i)
			var c := World.cell_of(i)
			boss[i] = i
			sums[i] = Vector3(1, c.x + .5, c.z + .5) * weight(kind[i])
			feet[i] = [i] if depth[i] == 0 and (fixed(w.vox[i - World.LAYER]) or anchored(w, i)) else []
			cells[i] = [i]
		for i: int in level:
			for d: int in [1, World.SX, World.LAYER]:
				var j := i + d
				if not boss.has(j) or not (d == World.LAYER or bonds(kind[i]) and bonds(kind[j])):
					continue
				var a: int = find.call(i)
				var b: int = find.call(j)
				if a == b:
					continue
				if cells[a].size() < cells[b].size():
					var t := a
					a = b
					b = t
				boss[b] = a
				sums[a] += sums[b]
				feet[a].append_array(feet[b])
				cells[a].append_array(cells[b])
		var stand := {} # root -> [cells carrying it at this level, how much their joints resist tipping]
		for i: int in level:
			var r: int = find.call(i)
			if not stand.has(r):
				stand[r] = [feet[r].duplicate(), 0.0]
			var u := i - World.LAYER
			if depth[i] == 0 and kind.has(u):
				stand[r][0].append(i)
				if bonds(kind[i]) and bonds(kind[u]):
					var welded: bool = w.welds.has(i) or w.welds.has(u)
					stand[r][1] += minf(_strong(kind[i], welded), _strong(kind[u], welded))
		for r: int in stand:
			if stand[r][0].is_empty():
				continue # hangs from something lower down: it gets counted there
			var mass: Vector3 = sums[r]
			var cog := Vector2(mass.y, mass.z) / mass.x
			var corners := PackedVector2Array()
			for i: int in stand[r][0]:
				var c := World.cell_of(i)
				corners.append_array([Vector2(c.x, c.z), Vector2(c.x + 1, c.z), Vector2(c.x, c.z + 1), Vector2(c.x + 1, c.z + 1)])
			var hull := Geometry2D.convex_hull(corners)
			if Geometry2D.is_point_in_polygon(cog, hull):
				continue
			var edge := hull[0]
			for k in hull.size() - 1:
				var p := Geometry2D.get_closest_point_to_segment(cog, hull[k], hull[k + 1])
				if p.distance_to(cog) < edge.distance_to(cog):
					edge = p
			var tip: float = mass.x * edge.distance_to(cog)
			var s: float = tip / maxf(stand[r][1], 15.0)
			for i: int in stand[r][0]:
				strain[i] = maxf(strain.get(i, 0), s)
			if s > 1:
				var lean := (cog - edge).normalized()
				falls.append({cells = PackedInt32Array(cells[r]), lean = Vector3(lean.x, 0, lean.y), pivot = Vector3(edge.x, y, edge.y)})
				return # the rest gets looked at again once this is down
