extends RefCounted
## Paths are local to one floor. Stretch the isometric projection back to
## ground coordinates before measuring a footprint or finding a route.
const Motion = preload("res://room_motion.gd")
const Maze = preload("res://maze_nav.gd")
const GROUND := Vector2(1, 2)
const SIDES := 16


static func clear(c: Dictionary, a: Vector2, b: Vector2) -> bool:
	if not c.blocks:
		return not c.get("walls") or Maze.clear(c, a, b)
	var origin := a * GROUND
	var segment := (b - a) * GROUND
	var len2 := segment.length_squared()
	for block in c.blocks:
		var relative: Vector2 = block.pos * GROUND - origin
		var t := clampf(relative.dot(segment) / len2, 0, 1) if len2 > 0 else 0.0
		var r: float = block.radius - 0.001
		if (relative - segment * t).length_squared() < r * r:
			return false
	return not c.get("walls") or Maze.clear(c, a, b)


static func connected(c: Dictionary, targets: Array) -> bool:
	# Layout rules leave a gap around each circular obstacle, so only
	# joined walls or walls touching the edges can split the floor.
	if c.get("walls") and not Maze.connected(c):
		return false
	for p in targets:
		if not clear(c, p, p):
			return false
	return true


static func free_point(c: Dictionary, p: Vector2) -> Vector2:
	p = Motion.inside(c, p)
	if c.get("walls"):
		p = Maze.nearest(c, p)
	for block in c.blocks:
		var delta: Vector2 = (p - block.pos) * GROUND
		if delta.length_squared() < block.radius * block.radius:
			var normal := Vector2.RIGHT if delta.is_zero_approx() else delta.normalized()
			p = block.pos + normal * (block.radius + 0.25) / GROUND
	return p


# Only geometry is shared with patrols. Holding on to the room itself would
# create a cycle from the room to its guards and back to the room.
static func floor_data(c: Dictionary) -> Dictionary:
	if not c.has("_routes"):
		c._routes = {}
	return {"half":c.half, "blocks":c.get("blocks", []), "walls":c.get("walls", []), "_routes":c._routes}


static func _connect(c: Dictionary, graph: AStar2D, id: int, p: Vector2, count: int) -> void:
	graph.add_point(id, p * GROUND)
	for i in count:
		if clear(c, p, graph.get_point_position(i) / GROUND):
			graph.connect_points(id, i)


static func _graph(c: Dictionary) -> AStar2D:
	if not c.has("_routes"):
		c._routes = {}
	if not c._routes.has("graph"):
		var graph := AStar2D.new()
		if c.get("walls"):
			for p in Maze.corners(c):
				_connect(c, graph, graph.get_point_count(), p, graph.get_point_count())
		for block in c.blocks:
			if block.has("ring"):
				for p in block.ring:
					_connect(c, graph, graph.get_point_count(), p, graph.get_point_count())
				continue
			# Circumscribe each footprint so even the chords between adjacent
			# corners stay outside. The editor keeps a corridor around each.
			var r: float = (block.radius + 0.15) / cos(PI / SIDES)
			for i in SIDES:
				var p: Vector2 = block.pos + Vector2.from_angle(TAU * i / SIDES) * r / GROUND
				_connect(c, graph, graph.get_point_count(), p, graph.get_point_count())
		c._routes.graph = graph
	return c._routes.graph


static func _path(c: Dictionary, a: Vector2, b: Vector2) -> PackedVector2Array:
	if clear(c, a, b):
		return PackedVector2Array([a, b])
	var graph := _graph(c)
	var n := graph.get_point_count()
	_connect(c, graph, n, a, n)
	_connect(c, graph, n + 1, b, n)
	var points := graph.get_point_path(n, n + 1)
	graph.remove_point(n + 1)
	graph.remove_point(n)
	for i in points.size():
		points[i] /= GROUND
	return points


static func path(c: Dictionary, a: Vector2, b: Vector2) -> PackedVector2Array:
	if not c.get("walls") and not c.get("bounded", false):
		return _path(c, a, b)
	# Approach thresholds head-on. Everything but those last eight units
	# stays within the walkable floor, even beside a wall reaching an edge.
	var start := Motion.inside(c, a)
	var end := Motion.inside(c, b)
	if not clear(c, a, start) or not clear(c, b, end):
		return PackedVector2Array()
	var route := _path(c, start, end)
	if not route.is_empty():
		if not a.is_equal_approx(start):
			route.insert(0, a)
		if not b.is_equal_approx(end):
			route.append(b)
	return route


static func length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += ((points[i] - points[i - 1]) * GROUND).length()
	return total


static func sample(points: PackedVector2Array, t: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	if points.size() == 2:
		return points[0].lerp(points[1], t)
	var remaining := length(points) * clampf(t, 0, 1)
	for i in range(1, points.size()):
		var d := ((points[i] - points[i - 1]) * GROUND).length()
		if remaining <= d and d > 0:
			return points[i - 1].lerp(points[i], remaining / d)
		remaining -= d
	return points[-1]


# Moving targets need a detour only until they are back in sight. Keep the
# chosen side of the obstacle stable between simulation ticks.
static func advance(c: Dictionary, actor: Dictionary, start: Vector2, target: Vector2, distance: float) -> Vector2:
	var goal := free_point(c, target)
	if clear(c, start, goal):
		actor.erase("_via")
		return start.move_toward(goal, distance)
	if not actor.has("_via") or start.is_equal_approx(actor._via) or not clear(c, start, actor._via):
		var route := path(c, start, goal)
		var i := 1
		while i < route.size() and start.is_equal_approx(route[i]):
			i += 1
		if i >= route.size():
			return start
		actor._via = route[i]
	return start.move_toward(actor._via, distance)


# Keep sidesteps and knockback tangent to a solid footprint.
static func slide(c: Dictionary, start: Vector2, toward: Vector2) -> Vector2:
	if clear(c, start, toward):
		return toward
	var move := (toward - start) * GROUND
	for block in c.blocks:
		var normal: Vector2 = (start - block.pos) * GROUND
		if normal.length() <= block.radius + move.length():
			normal = normal.normalized()
			move -= normal * minf(0, move.dot(normal))
	var end := Motion.inside(c, start + move / GROUND)
	if clear(c, start, end):
		return end
	if c.get("walls"):
		# Keep the component parallel to the wall when the other component
		# of the step would cross its face.
		var p := Maze.uv(start)
		var q := Maze.uv(end)
		for tangent in [Vector2(p.x, q.y), Vector2(q.x, p.y)]:
			var candidate := Maze.project(tangent)
			if not start.is_equal_approx(candidate) and clear(c, start, candidate):
				return candidate
	return start
