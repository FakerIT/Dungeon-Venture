extends RefCounted
## A hit gives the visitor a short local move, even when the route to the
## next room is sealed. Only visible hazards influence the choice of cover.
const Nav = preload("res://room_nav.gd")
const TrapNav = preload("res://trap_nav.gd")
const Types = preload("res://trap_types.gd")
const Scout = preload("res://trap_scout.gd")
const STRIDE := 121.0


static func _exposure(c: Dictionary, point: Vector2) -> float:
	var depth := 0.0
	for cloud in c.clouds:
		var r: float = ((point - cloud.pos) * Nav.GROUND).length()
		if r <= cloud.radius and Nav.clear(c, point, cloud.pos):
			depth += cloud.radius - r + 12.0
	return depth


static func _goal(c: Dictionary, h: Dictionary, origin: Vector2, bolt: Vector2) -> Vector2:
	var start: Vector2 = h.local_pos
	var depth := _exposure(c, start)
	var heading := Vector2.ZERO
	if h.has("_via"):
		heading = h._via - start
	elif h.phase == "walk":
		heading = h.walk_dir
	elif h.phase == "approach" and h.has("target"):
		heading = h.target - start
	heading = (heading * Nav.GROUND).normalized()
	var best := start
	var best_score := -INF
	var line := (bolt * Nav.GROUND).normalized()
	# Probe whole segments. A safe endpoint across a thin gate is unusable.
	for i in Nav.SIDES:
		var dir := Vector2.from_angle(i * TAU / Nav.SIDES)
		for length in ([18, 32, 48, 64, 80] if depth > 0 else [32, 18]):
			var p := Nav.Motion.inside(c, start + dir * length / Nav.GROUND)
			var step := (p - start) * Nav.GROUND
			if step.length() < 10 or not Nav.clear(c, start, p) or not TrapNav.can_leave(c, start, p):
				continue
			var danger := _exposure(c, p)
			if danger > depth or (depth > 0 and danger >= depth and bolt.is_zero_approx()):
				continue
			var score := heading.dot(step.normalized()) * 10.0 - danger * 3.0
			if depth > 0:
				# Prefer a short run into clear air, or the least exposed tile
				# if the whole accessible part of the room is filled.
				score -= absf(step.length() - 32.0) * 0.45
			if not bolt.is_zero_approx():
				score += absf(line.cross(step)) * 2.0
			elif depth <= 0:
				# Keep running through a compulsory crossing if there is no
				# room to step aside without doubling back.
				if not h.gate_wait and not heading.is_zero_approx() and heading.dot(step) < 4.0:
					continue
				var away := (p - origin) * Nav.GROUND
				if away.length() <= TrapNav.RADIUS:
					continue
				score += heading.dot(step) + minf(away.length(), 30.0) + 0.2 * step.length()
			if score > best_score:
				best_score = score
				best = p
	return best


static func react(day, h: Dictionary, index: int, kind: String, origin: Vector2, bolt := Vector2.ZERO) -> void:
	if not h.hp or h.push_time > 0 or h.phase in ["dead", "exit", "enter"]:
		return
	var c: Dictionary = day.map[index]
	var goal := _goal(c, h, origin, bolt)
	if goal == h.local_pos:
		return
	Scout.release(h)
	h.erase("_via")
	h.erase("_detour")
	if h.phase == "walk":
		# A contact can occur exactly at the end of the floor leg.
		h.p = minf(h.p, (h.out_end if h.from == index else 1.0) - 0.00001)
		h.leg_rev = -1
	elif h.phase == "combat":
		h.swing = 0.0
		h.erase("_search")
	elif h.phase != "explore":
		if h.phase != "approach":
			# Return to the station and resume the same interaction, so a
			# late hit cannot repeat a payment or lose a reserved chest.
			h.resume_service = {"phase":h.phase, "p":h.p, "a":h.a}
			day._phase(h, "approach")
		h.approach_rev = -1
	h.evade = {"room":index, "start":h.local_pos, "goal":goal, "kind":kind}
	h.gate_wait = false
	h.wait_trap = false
	h.avoiding = false
	h.offset = 0.0
	h.pose_p = -1.0
	h.pose = "run"


static func tick(day, h: Dictionary, dt: float) -> bool:
	var move: Dictionary = h.evade
	var c: Dictionary = day.map[move.room]
	var start: Vector2 = h.local_pos
	if start == move.goal or not Nav.clear(c, start, move.goal) or not TrapNav.can_leave(c, start, move.goal):
		# The entry lane is flexible. Don't run back to the old arrival
		# marker after the sidestep has already carried us into this room.
		if h.phase == "walk" and h.at == move.room:
			h.arrival = start
		h.erase("evade")
		return false
	if h.phase == "combat" and h.stun > 0:
		h.stun -= dt
		h.pose = "hurt"
		return true
	var step: Vector2 = (move.goal - start) * Nav.GROUND
	var reach := dt * STRIDE * Types.speed(h)
	h.local_pos = move.goal if step.length() <= reach else start + step.normalized() * reach / Nav.GROUND
	h.walk_dir = h.local_pos - start
	h.pose = "run"
	if absf(step.x) > 0.01:
		h.facing = signf(step.x)
	day._plates(h, move.room)
	return true
