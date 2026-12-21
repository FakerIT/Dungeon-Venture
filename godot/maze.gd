extends RefCounted
## A wall is one edge between adjacent grid intersections. Store integer grid
## coordinates, then project using this room's real extents at its current level.
const Nav = preload("res://room_nav.gd")
const STEP := 24
const MARGIN := 4.0
const INVALID := "墙段必须沿地砖网格连接相邻的两个点"


static func uv(p: Vector2) -> Vector2:
	return Vector2(p.y + p.x * 0.5, p.y - p.x * 0.5)


static func project(p: Vector2) -> Vector2:
	return Vector2(p.x - p.y, (p.x + p.y) * 0.5)


static func bounds(half: Vector2) -> Vector2i:
	# An interior edge needs eight units for feet on each side, plus a
	# corridor. Otherwise expansion can expose a sealed sliver of new floor.
	return Vector2i(((half - Vector2(19, 19)) / STEP).floor()) + Vector2i.ONE


static func vertex(node: Vector2i, half: Vector2) -> Vector2:
	var n := bounds(half)
	var p := Vector2(node * STEP)
	for axis in 2:
		if absi(node[axis]) == n[axis]:
			p[axis] = signi(node[axis]) * (half[axis] - MARGIN)
	return project(p)


static func snap(point: Vector2, half: Vector2) -> Vector2i:
	var n := bounds(half)
	var p := uv(point)
	var node := Vector2i((p / STEP).round()).clamp(-n, n)
	for axis in 2:
		# The final tile is shortened or stretched to finish flush at the wall.
		if absf(p[axis]) >= (half[axis] - MARGIN + (n[axis] - 1) * STEP) * 0.5:
			node[axis] = signf(p[axis]) * n[axis]
		else:
			node[axis] = clampi(node[axis], 1 - n[axis], n[axis] - 1)
	return node


static func edge(a: Vector2i, b: Vector2i) -> Array:
	return [a.x, a.y, b.x, b.y] if a < b else [b.x, b.y, a.x, a.y]


static func stroke(start: Vector2i, end: Vector2i) -> Array:
	var result := []
	var p := start
	for axis in [0, 1] if absi(end.x - start.x) >= absi(end.y - start.y) else [1, 0]:
		while p[axis] != end[axis]:
			var next := p
			next[axis] += signi(end[axis] - p[axis])
			result.append(edge(p, next))
			p = next
	return result


static func segment(e: Array, half: Vector2) -> Array:
	return [vertex(Vector2i(e[0], e[1]), half), vertex(Vector2i(e[2], e[3]), half)]


static func segments(edges: Array, half: Vector2) -> Array:
	var spans := []
	for e in edges:
		spans.append(segment(e, half))
	spans.sort_custom(func(a, b): return a[0].y + a[1].y < b[0].y + b[1].y)
	return spans


static func changed(old: Array, edits: Array, erase: bool) -> Array:
	var candidate := old.duplicate()
	for e in edits:
		if erase:
			candidate.erase(e)
		elif e not in candidate:
			candidate.append(e)
	return candidate


# Preserve boundary attachments after an expansion adds new rows of tiles.
static func extend(edges: Array, before: Vector2, after: Vector2) -> void:
	var prev := bounds(before)
	var next := bounds(after)
	if prev == next:
		return
	for e in edges.duplicate():
		var axis := 0 if e[0] != e[2] else 1
		for node in [Vector2i(e[0], e[1]), Vector2i(e[2], e[3])]:
			if absi(node[axis]) == prev[axis]:
				var dest: Vector2i = node
				dest[axis] = next[axis] * signi(node[axis])
				edges.append_array(stroke(node, dest))


static func valid_span(e, n: Vector2i, limit := 1) -> bool:
	if not e is Array or e.size() != 4:
		return false
	for j in 4:
		var v = e[j]
		if not (v is float or v is int) or not is_finite(v) or v != floor(v) or absf(v) > n[j % 2]:
			return false
	var dx: int = e[2] - e[0]
	var dy: int = e[3] - e[1]
	return (dx == 0 or dy == 0) and dx + dy >= 1 and dx + dy <= limit


static func check_edges(data, half: Vector2) -> String:
	var n := bounds(half)
	if not data is Array or data.size() > (n.x * 2 + 1) * (n.y * 2 + 1) * 2:
		return INVALID
	var seen := {}
	for e in data:
		if not valid_span(e, n):
			return INVALID
		var a := Vector2i(e[0], e[1])
		var b := Vector2i(e[2], e[3])
		if seen.has(Vector4i(a.x, a.y, b.x, b.y)):
			return INVALID
		seen[Vector4i(a.x, a.y, b.x, b.y)] = true
		if (a.x == b.x and absi(a.x) == n.x) or (a.y == b.y and absi(a.y) == n.y):
			return "这里已有房间外墙，请往里面挪一格"
		for p in [a, b]:
			if (absi(p.x) == n.x and p.y == 0) or (absi(p.y) == n.y and p.x == 0):
				return "请在门口留出通道"
	return ""


# Shutters share the clearance of walls, but may temporarily seal a passage.
static func validate_clearance(walls: Array, placed: Array) -> String:
	for item in placed:
		var point := uv(item.pos)
		var touch := uv(item.touch)
		var actor: bool = item.kind == "guard"
		var plate: bool = item.kind == "trap"
		for wall in walls:
			var start := uv(wall[0]) - Vector2(8, 8)
			var end := uv(wall[1]) + Vector2(8, 8)
			var distance := point.distance_to(point.clamp(start, end))
			var clearance: float = 2.0 if actor else (5.0 if plate else item.radius / sqrt(2) + 2.0)
			if distance < clearance:
				return "请让墙与物件和守卫错开，给脚下留出空间"
			if touch.distance_to(touch.clamp(start, end)) < 2:
				return "这里是设施的互动位置，请在旁边留出通道"
	return ""


static func validate_floor(room: Dictionary, placed: Array) -> String:
	var error := validate_clearance(room.walls, placed)
	if error:
		return error
	var goals := []
	# Check all sides. Moving this room later or adding a road must stay safe.
	var bound: Vector2 = room.half - Vector2.ONE * 9
	for direction in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		for lane in [-14, 0, 14]:
			goals.append(project(direction * bound + direction.orthogonal() * lane))
	for item in placed:
		if item.kind in ["guard", "trap"] or item.pos != item.touch:
			goals.append(item.touch)
	if not Nav.connected(room, goals):
		return "这道墙会封住通路，请在拐角或墙尾留一个缺口"
	return ""


static func through(route: PackedVector2Array, pos: Vector2, radius: float) -> bool:
	for i in range(1, route.size()):
		var p := pos * Nav.GROUND
		var closest := Geometry2D.get_closest_point_to_segment(p, route[i-1] * Nav.GROUND, route[i] * Nav.GROUND)
		if p.distance_to(closest) <= radius:
			return true
	return false


# Preview the same sight test used on the next combat tick. Clip the rays
# to the walkable floor so they never spill over the outer parapet.
static func sight(c: Dictionary, origin: Vector2, radius: float) -> PackedVector2Array:
	var region := PackedVector2Array()
	var limit: Vector2 = c.half - Vector2(8,8)
	if not Nav.clear(c, origin, origin):
		return region
	for j in 88:
		var dir := Vector2.from_angle(TAU * j / 88) / Nav.GROUND
		var lo := 0.0
		var hi := radius
		for attempt in 9:
			var distance := hi if not attempt else (lo + hi) * 0.5
			var end := origin + dir * distance
			var u := uv(end).abs()
			if u.x <= limit.x and u.y <= limit.y and Nav.clear(c, origin, end):
				lo = distance
				if not attempt:
					break
			else:
				hi = distance
		region.append(origin + dir * maxf(0.1, lo))
	return region
