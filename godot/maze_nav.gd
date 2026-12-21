extends RefCounted
## The walls are horizontal or vertical in floor coordinates. Expand each
## face by the radius of a pair of feet, then route around its outside corners.
const PAD := 8.0
const EDGE := 0.04
const EPS := 0.001


static func uv(p: Vector2) -> Vector2:
	return Vector2(p.y + 0.5 * p.x, p.y - 0.5 * p.x)


static func project(p: Vector2) -> Vector2:
	return Vector2(p.x - p.y, (p.x + p.y) * 0.5)


# Combine adjacent strokes on the same line. Keep the exact footprint where
# segments meet at a corner or form a T junction.
static func walls(c: Dictionary) -> Array[Rect2]:
	if not c.has("_routes"):
		c._routes = {}
	if not c._routes.has("walls"):
		var lines := {}
		for stroke in c.walls:
			var a := uv(stroke[0])
			var b := uv(stroke[1])
			var vertical := a.x == b.x
			var key := Vector2(1, a.x) if vertical else Vector2(0, a.y)
			if not lines.has(key):
				lines[key] = []
			var span := Rect2(a.min(b), (a - b).abs())
			for i in range(lines[key].size() - 1, -1, -1):
				var other: Rect2 = lines[key][i]
				if span.intersects(other, true):
					span = span.merge(other)
					lines[key].remove_at(i)
			lines[key].append(span)
		var rects: Array[Rect2] = []
		var limit: Vector2 = c.half - Vector2(8, 8)
		for row in lines.values():
			for span in row:
				var rect: Rect2 = span.grow(PAD)
				var lo := rect.position
				var hi := rect.end
				# A flush wall continues through the outer margin. Even a
				# hero on the threshold cannot slip around that end.
				for axis in 2:
					if lo[axis] <= -limit[axis]:
						lo[axis] = -c.half[axis] - 1
					if hi[axis] >= limit[axis]:
						hi[axis] = c.half[axis] + 1
				rects.append(Rect2(lo, hi - lo))
		c._routes.walls = rects
	return c._routes.walls


# Separating axes for a segment and a rectangle are the two floor axes
# and the segment normal. This covers point queries and axis-parallel rays.
static func clear(c: Dictionary, a: Vector2, b: Vector2) -> bool:
	var p := uv(a)
	var q := uv(b)
	var lo := p.min(q) + Vector2(EPS, EPS)
	var hi := p.max(q) - Vector2(EPS, EPS)
	var delta := q - p
	var normal := Vector2(-delta.y, delta.x)
	var reach := normal.abs() * 0.5
	for rect in walls(c):
		if hi.x < rect.position.x or hi.y < rect.position.y or lo.x > rect.end.x or lo.y > rect.end.y:
			continue
		if absf((rect.get_center() - p).dot(normal)) <= rect.size.dot(reach):
			return false
	return true


static func corners(c: Dictionary) -> PackedVector2Array:
	var result := PackedVector2Array()
	var bound: Vector2 = c.half - Vector2(8, 8)
	for box in walls(c):
		var r := box.grow(EDGE)
		for p in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
			if absf(p.x) <= bound.x and absf(p.y) <= bound.y:
				var point := project(p)
				if point not in result and clear(c, point, point):
					result.append(point)
	return result


# The faces partition the floor into open rectangles. Four-neighbour flood
# fill checks the entire floor, including pockets with no player-placed props.
# The same rectangles give an exact closest free point at a wall junction.
static func _cells(c: Dictionary) -> Array[Rect2]:
	var rects := walls(c)
	if c._routes.has("cells"):
		return c._routes.cells
	var bound: Vector2 = c.half - Vector2(8, 8)
	var xs := [-bound.x, bound.x]
	var ys := [-bound.y, bound.y]
	for r in rects:
		for p in [r.position, r.end]:
			if absf(p.x) < bound.x and p.x not in xs:
				xs.append(p.x)
			if absf(p.y) < bound.y and p.y not in ys:
				ys.append(p.y)
	xs.sort()
	ys.sort()
	var cells: Array[Rect2] = []
	var open := {}
	for x in xs.size() - 1:
		for y in ys.size() - 1:
			var cell := Rect2(xs[x], ys[y], xs[x + 1] - xs[x], ys[y + 1] - ys[y])
			var p := cell.get_center()
			var free := true
			for r in rects:
				if r.has_point(p):
					free = false
					break
			if free:
				cells.append(cell)
				open[Vector2i(x, y)] = true
	var stack: Array[Vector2i] = []
	if not open.is_empty():
		stack.append(open.keys()[0])
		open.erase(stack[0])
	while stack:
		var point: Vector2i = stack.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if open.erase(point + d):
				stack.append(point + d)
	c._routes.connected = not cells.is_empty() and open.is_empty()
	c._routes.cells = cells
	return cells


static func connected(c: Dictionary) -> bool:
	_cells(c)
	return c._routes.connected


static func nearest(c: Dictionary, point: Vector2) -> Vector2:
	if clear(c, point, point):
		return point
	var origin := uv(point)
	var best := INF
	var result := point
	for cell in _cells(c):
		var inner := cell.grow(-EDGE)
		var p := origin.clamp(inner.position, inner.end)
		var score := p.distance_squared_to(origin)
		if score < best:
			best = score
			result = project(p)
	return result
