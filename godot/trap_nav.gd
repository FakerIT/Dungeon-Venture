extends RefCounted
## Visitors share a second visibility graph for each set of known, armed
## plates. Monsters, line of sight and the layout editor use the original.
const Nav = preload("res://room_nav.gd")
const Maze = preload("res://maze_nav.gd")
const RADIUS := 23.0
# Nav.clear tolerates 0.001 of contact with a solid. Touching a plate
# already counts as a hit, so its navigation boundary sits just outside.
const MARGIN := 0.002


static func _touches(point: Vector2, a: Vector2, b: Vector2) -> bool:
	var center := point * Nav.GROUND
	var near := Geometry2D.get_closest_point_to_segment(center, a * Nav.GROUND, b * Nav.GROUND)
	return center.distance_squared_to(near) <= RADIUS * RADIUS


static func _exposed(c: Dictionary, spike: Dictionary, a: Vector2, b: Vector2) -> bool:
	if not spike.has("fumes"):
		return _touches(spike.pos, a, b)
	var center: Vector2 = spike.pos * Nav.GROUND
	var near := Geometry2D.get_closest_point_to_segment(center, a * Nav.GROUND, b * Nav.GROUND)
	return center.distance_squared_to(near) <= spike.fumes * spike.fumes and Nav.clear(c, spike.pos, near / Nav.GROUND)


static func safe(c: Dictionary, a: Vector2, b: Vector2) -> bool:
	for spike in c.get("spikes", []):
		if spike.known and not spike.disarmed and _exposed(c, spike, a, b):
			return false
	return true


# A sidestep may start inside the hazard that prompted it. Other known
# plates along the escape segment are still off limits.
static func can_leave(c: Dictionary, a: Vector2, b: Vector2) -> bool:
	for spike in c.spikes:
		if spike.known and not spike.disarmed and _exposed(c, spike, a, b) and not _exposed(c, spike, a, a):
			return false
	return true


# Put a tangent parallel to each wall and floor edge, and an extra one
# facing any very close neighbour. Even a narrow gap between two plates
# then has a straight passage through the circumscribed polygons.
static func _ring(floor: Dictionary, plate: Dictionary) -> PackedVector2Array:
	var angles: Array[float] = []
	for i in Nav.SIDES:
		angles.append(TAU * i / Nav.SIDES)
	for other in floor.blocks:
		var d: Vector2 = (other.pos - plate.pos) * Nav.GROUND
		if not d.is_zero_approx() and d.length() < plate.radius + other.radius + 2:
			angles.append(fposmod(d.angle(), TAU))
	if floor.walls:
		var uv := Maze.uv(plate.pos)
		for wall in Maze.walls(floor):
			var d := Maze.project(uv.clamp(wall.position, wall.end) - uv) * Nav.GROUND
			if not d.is_zero_approx() and d.length() < plate.radius + 1:
				angles.append(fposmod(d.angle(), TAU))
	angles.sort()
	angles.append(TAU)
	var points := PackedVector2Array()
	var limit: Vector2 = floor.half - Vector2(8, 8)
	for i in range(1, angles.size()):
		var arc := angles[i] - angles[i - 1]
		if arc < 0.00001:
			continue
		var normal := Vector2.from_angle(angles[i] - arc * 0.5)
		var p: Vector2 = plate.pos + normal * (plate.radius / cos(arc * 0.5)) / Nav.GROUND
		var uv := Maze.uv(p).abs()
		if uv.x <= limit.x and uv.y <= limit.y and Nav.clear(floor, p, p):
			points.append(p)
			floor.padding[p] = normal * 7.0 / Nav.GROUND
	return points


static func _floor(c: Dictionary, mask := -1) -> Dictionary:
	if not c.get("spikes"):
		return c
	var rev: int = c.get("danger_rev", 0)
	if not c.has("_avoid") or c._avoid.rev != rev:
		c._avoid = {"rev":rev, "mask":0, "floors":{}}
		for i in c.spikes.size():
			if c.spikes[i].known and not c.spikes[i].disarmed:
				c._avoid.mask |= 1 << i
	mask &= c._avoid.mask
	if not mask:
		return c
	if c._avoid.floors.has(mask):
		return c._avoid.floors[mask]
	var blocks: Array = c.blocks.duplicate()
	for i in c.spikes.size():
		if mask & (1 << i):
			blocks.append({"pos":c.spikes[i].pos, "radius":c.spikes[i].get("fumes", RADIUS) + MARGIN, "bit":1 << i})
	var floor := {"half":c.half, "walls":c.get("walls", []), "blocks":blocks,
		"_routes":{}, "bounded":true, "padding":{}}
	for i in range(c.blocks.size(), blocks.size()):
		blocks[i].ring = _ring(floor, blocks[i])
	c._avoid.floors[mask] = floor
	return floor


# Leave a visible berth in open spaces without closing narrow passages or
# building a second, inflated graph. Only the actual plate turns may move.
static func _padded_path(floor: Dictionary, a: Vector2, b: Vector2) -> PackedVector2Array:
	var route := Nav.path(floor, a, b)
	var limit: Vector2 = floor.half - Vector2(8, 8)
	for i in range(1, route.size() - 1):
		if not floor.padding.has(route[i]):
			continue
		var offset: Vector2 = floor.padding[route[i]]
		for attempt in 3:
			var p := route[i] + offset
			var uv := Maze.uv(p).abs()
			if uv.x <= limit.x and uv.y <= limit.y and Nav.clear(floor, route[i-1], p) and Nav.clear(floor, p, route[i+1]):
				route[i] = p
				break
			offset *= 0.5
	return route


static func path(c: Dictionary, a: Vector2, b: Vector2) -> PackedVector2Array:
	var floor := _floor(c)
	if is_same(floor, c):
		return Nav.path(c, a, b)
	if not safe(c, a, a) or not safe(c, b, b):
		return PackedVector2Array()
	return _padded_path(floor, a, b)


# The mount itself is in a wall, and the plate centre is a known hazard.
# Route to a safe work position with a clear reach to the exposed face.
static func work_path(c: Dictionary, start: Vector2, device: Vector2, contact: Vector2, reach: float) -> PackedVector2Array:
	var delta := (start - device) * Nav.GROUND
	if delta.length() <= reach + 0.01 and safe(c, start, start) and Nav.clear(c, start, contact):
		return PackedVector2Array([start])
	var best := INF
	var result := PackedVector2Array()
	var angle := delta.angle()
	# A tight corner may leave room only very close to the firing face.
	for i in Nav.SIDES + 1:
		var direction := Vector2.from_angle(angle + i * TAU / Nav.SIDES)
		var point := contact if i == Nav.SIDES else Nav.Motion.inside(c, device + direction * reach / Nav.GROUND)
		if ((point - start) * Nav.GROUND).length() >= best or not Nav.clear(c, point, contact):
			continue
		var route := path(c, start, point)
		if route.is_empty():
			continue
		var distance := Nav.length(route)
		if distance < best:
			result = route
			best = distance
			if i == 0 and route.size() == 2:
				break
	return result


# Prefer a completely safe route. A mandatory crossing in one corridor
# must not stop visitors from dodging the other plates. Keep every plate
# the original route avoided, then try each remaining plate in walk order.
# Each accepted restriction strictly reduces the original set of hits.
static func detour(c: Dictionary, direct: PackedVector2Array) -> PackedVector2Array:
	var floor := _floor(c)
	if direct.size() < 2 or is_same(floor, c):
		return PackedVector2Array()
	var keep: int = c._avoid.mask
	var crossed: Array[int] = []
	for j in range(1, direct.size()):
		for i in c.spikes.size():
			var bit: int = 1 << i
			if keep & bit and _exposed(c, c.spikes[i], direct[j - 1], direct[j]):
				keep ^= bit
				crossed.append(bit)
	if crossed.is_empty():
		return PackedVector2Array()
	var route := path(c, direct[0], direct[-1])
	if not route.is_empty() or crossed.size() == 1:
		return route

	# A plate with its entire ring exposed is usually easy to pass. Try
	# these together before building separate graphs for each restriction.
	var batch := keep
	for i in range(c.blocks.size(), floor.blocks.size()):
		var plate: Dictionary = floor.blocks[i]
		if plate.ring.size() >= Nav.SIDES and ((plate.pos - direct[0]) * Nav.GROUND).length() > plate.radius \
				and ((plate.pos - direct[-1]) * Nav.GROUND).length() > plate.radius:
			batch |= plate.bit
	if batch != keep and batch != c._avoid.mask:
		route = _padded_path(_floor(c, batch), direct[0], direct[-1])
		if not route.is_empty():
			keep = batch
	for bit in crossed:
		if keep & bit:
			continue
		var trial := keep | bit
		if trial == c._avoid.mask:
			break
		var next := _padded_path(_floor(c, trial), direct[0], direct[-1])
		if not next.is_empty():
			keep = trial
			route = next
	return route


# Only flexible destinations (arrival lanes and idle wandering) may move.
# Try the nearest edge, or another exposed point on a ring when that edge
# lies in a wall or a neighbouring plate. Stay on this side of every wall.
static func landing(c: Dictionary, point: Vector2) -> Vector2:
	if safe(c, point, point):
		return point
	var floor := _floor(c)
	var best := INF
	var result := point
	for i in range(c.blocks.size(), floor.blocks.size()):
		var plate: Dictionary = floor.blocks[i]
		var delta: Vector2 = (point - plate.pos) * Nav.GROUND
		if delta.length() > plate.radius or not Nav.clear(c, point, plate.pos):
			continue
		var candidates: PackedVector2Array = plate.ring.duplicate()
		if not delta.is_zero_approx():
			var radial: Vector2 = plate.pos + delta.normalized() * plate.radius / Nav.GROUND
			candidates.append(Nav.Motion.inside(c, radial))
		for p in candidates:
			var d := ((point - p) * Nav.GROUND).length_squared()
			if d < best and Nav.clear(floor, p, p) and Nav.clear(c, point, p):
				best = d
				result = p
	return result


static func advance(c: Dictionary, actor: Dictionary, start: Vector2, target: Vector2, distance: float) -> Vector2:
	var floor := _floor(c)
	if is_same(floor, c):
		if actor.erase("_detour"):
			actor.erase("_via")
		return Nav.advance(c, actor, start, target, distance)
	var goal := Nav.free_point(c, target)
	var plan: Dictionary = actor.get("_detour", {})
	var following: bool = actor.has("_via") and is_same(plan.get("floor"), floor) \
			and ((plan.goal - goal) * Nav.GROUND).length_squared() <= 144
	# Finish padded turns before taking a shortcut tangent to the spikes.
	if (not following or plan.fallback or plan.i >= plan.route.size() - 1) and Nav.clear(floor, start, goal):
		actor.erase("_detour")
		actor.erase("_via")
		return start.move_toward(goal, distance)

	# Keep the chosen side while following a moving target. If a plate
	# seals the passage, follow the ordinary route until clear of it.
	var exposed := not safe(c, start, start) or not safe(c, goal, goal)
	var reuse: bool = following and plan.exposed == exposed \
			and Nav.clear(c if plan.crossing else floor, start, actor._via)
	if not reuse:
		var direct := Nav.path(c, start, goal)
		var route := detour(c, direct)
		var fallback := route.is_empty()
		if fallback:
			route = direct
		plan = {"floor":floor, "route":route, "goal":goal, "i":1, "exposed":exposed, "fallback":fallback}
		actor._detour = plan
	while plan.i < plan.route.size() and start.is_equal_approx(plan.route[plan.i]):
		plan.i += 1
	if plan.i >= plan.route.size():
		actor.erase("_detour")
		actor.erase("_via")
		return start
	actor._via = plan.route[plan.i]
	plan.crossing = not safe(c, start, actor._via)
	return start.move_toward(actor._via, distance)
