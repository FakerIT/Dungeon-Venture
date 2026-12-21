extends RefCounted
## The timing preview runs the real shooting code in a disposable Day.
## Priority demonstrations use several targets on a shared clear track.
const Nav = preload("res://room_nav.gd")
const Wires = preload("res://wires.gd")
const Scout = preload("res://trap_scout.gd")


# Pick a reachable work position near the door the editor uses for its
# route. Don't bias the result towards a clear line of fire for the bow.
static func prepare_thief(day, room: int, plate: Dictionary, route: PackedVector2Array):
	var c: Dictionary = day.map[room]
	var h: Dictionary = day.team[0]
	var entrance: Vector2 = route[0] if route else Vector2.ZERO
	var angle: float = ((entrance - plate.pos) * Nav.GROUND).angle()
	var best := INF
	for i in Nav.SIDES:
		var dir := Vector2.from_angle(angle + TAU * i / Nav.SIDES)
		var point := Nav.Motion.inside(c, plate.pos + dir * Scout.REACH / Nav.GROUND)
		var distance := ((point - entrance) * Nav.GROUND).length_squared()
		if distance < best and Nav.clear(c, point, plate.pos):
			best = distance
			h.local_pos = point
	plate.known = true
	plate.worker = h.i
	h.merge({"kind":"rogue", "name":"盗贼", "phase":"approach", "at":room, "done":false,
			"job":plate, "shield":false, "ward":0, "hp":1000}, true)


# Find a clear run along the floor, preferring positions the bow can see.
# Check the whole run against all shutters so it stays valid as they close.
static func _track(floor: Dictionary, zone: Dictionary, bow: Dictionary) -> PackedVector2Array:
	var bounds := Rect2(Nav.Maze.uv(zone.area[0]), Vector2.ZERO)
	for p in zone.area:
		bounds = bounds.expand(Nav.Maze.uv(p))
	var best := -INF
	var track := PackedVector2Array()
	for axis in 2:
		for lane in range(1, 8):
			var start := Vector2.INF
			for j in range(1, 20):
				var uv := Vector2(j / 20.0, lane / 8.0)
				if axis:
					uv = Vector2(uv.y, uv.x)
				var p := Nav.Maze.project(bounds.position + uv * bounds.size)
				if not Wires.inside_zone(p, zone) or not Nav.clear(floor, p, p):
					start = Vector2.INF
					continue
				var muzzle := Wires.muzzle(bow, p)
				var visible := muzzle.is_finite() and Nav.clear(floor, muzzle, p)
				if not start.is_finite() or not Nav.clear(floor, start, p):
					start = p
				var score := ((p - start) * Nav.GROUND).length() - absf(lane - 4) * 2.0
				if visible:
					score += 100.0
				if score > best:
					best = score
					track = PackedVector2Array([start, p])
				if not visible:
					start = Vector2.INF
	return track


static func prepare(day, room: int, plate: Dictionary) -> Array:
	var targets := []
	if not plate.aim_zones:
		return targets
	var c: Dictionary = day.map[room]
	var floor := {"walls":c.walls.duplicate(), "blocks":c.blocks, "half":c.half}
	for gate in c.gates:
		floor.walls.append([gate.a, gate.b])
	for i in plate.aim_zones:
		var zone: Dictionary = plate.aim_zones[i]
		if targets.any(func(t): return t.area == zone.area):
			continue
		var track := _track(floor, zone, plate.devices[i])
		if track.is_empty():
			continue
		var count := 1
		for j in plate.aim_zones:
			if plate.aim_zones[j].area == zone.area and (i != j or plate.links[i].has("priority")):
				count = mini(int(Nav.length(track) / 36.0) + 1, Wires.WireLayout.MAX_VISITORS)
				break
		for slot in count:
			var actor: Dictionary = day.team[0].duplicate(true)
			var wounded := count > 1 and slot == 0
			var thief := slot == 1
			var label := "低血" if wounded else ("拆除" if thief else "")
			var start := 0.0 if count == 1 else 0.92 * slot / (count - 1)
			var end := 1.0 if count == 1 else start + 0.08
			var run := PackedVector2Array([track[0].lerp(track[1], start), track[0].lerp(track[1], end)])
			actor.merge({"name":label + "移动靶", "i":day.team.size(), "at":room, "done":false,
					"phase":"approach", "hp":500 if wounded else 1000, "shield":false,
					"kind":"rogue" if thief else "knight", "disarming":thief, "local_pos":run[0]}, true)
			day.team.append(actor)
			targets.append({"actor":actor, "track":run, "area":zone.area, "label":label, "first":slot == 0})
	return targets


static func move(targets: Array, time: float):
	for t in targets:
		# A hit can interrupt real disarm work. Keep the demonstration
		# thief working at its station for the next practice volley.
		if t.actor.kind == "rogue":
			t.actor.disarming = true
			continue
		var duration := maxf(0.45, Nav.length(t.track) / 96.0)
		t.actor.local_pos = Nav.sample(t.track, pingpong(time / duration, 1.0))
