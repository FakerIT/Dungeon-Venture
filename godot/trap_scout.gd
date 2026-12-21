extends RefCounted
## Short-lived, shared intelligence for one expedition. No changes here are
## written to the layout, and an unseen plate never influences a local path.
const Motion = preload("res://room_motion.gd")
const Nav = preload("res://room_nav.gd")
const TrapNav = preload("res://trap_nav.gd")
const Types = preload("res://trap_types.gd")
const SIGHT := 75.0
const REACH := 30.0
const WORK_TIME := 0.92


static func prepare(c: Dictionary) -> void:
	c.spikes = []
	c.danger_rev = 0
	c.hits = []
	if c.room == "trap":
		var p := Motion.anchor(c)
		var data: Dictionary = c.get("layout", {})
		c.spikes.append({"pos":Vector2(p.x, p.y), "primary":true, "hits":c.hits, "p":0.0,
			"key":"fixture", "links":data.get("links", []),
			"effect":data.get("effect", "spike"), "dir":data.get("dir", 0)})
		if data.has("condition"):
			c.spikes.back().condition = data.condition
			c.spikes.back().timeout = data.get("timeout", 0)
	for i in c.pieces.size():
		var item: Dictionary = c.pieces[i]
		if item.kind == "trap":
			item.key = "item:%d" % i
			item.primary = false
			c.spikes.append(item)
	for plate in c.spikes:
		plate.merge({"known":false, "disarmed":false, "worker":-1, "work":0.0})


static func reveal(day, h: Dictionary, index: int, plate: Dictionary, spotted: bool) -> void:
	if plate.known:
		return
	plate.known = true
	day.map[index].danger_rev += 1
	var label: String = Types.NAMES[plate.effect]
	if spotted:
		day._log(h, "发现" + label)
		day.sound.emit("tender")
	else:
		day._say(label + "暴露 · 已提醒同伴")
	day._effect(h, "", "room", ("发现" if spotted else "当心") + label, Color("#ffca67"), 0.83)
	# Let the warning sit beside the impact and income labels.
	day.fx[-1].anchor = plate.pos + Vector2(-83 if plate.pos.x < 0 else 22, 4)
	day.fx[-1].at = index
	if not spotted:
		day.fx[-1].trap = plate.effect
		day.fx[-1].warning = true


static func release(h: Dictionary) -> void:
	if h.has("disarm_route"):
		h.disarm_route.plate.worker = -1
		h.disarm_route.plate.erase("counter_volley")
		h.erase("disarm_route")
	if h.has("job"):
		h.job.worker = -1
		h.job.erase("counter_volley")
		if not h.job.disarmed:
			h.job.work = 0.0
		h.erase("job")
	h.disarming = false
	h.erase("observed")


# Counterfire reveals individual bows on one plate. The thief finishes
# evading first, then tackles reachable mounts in walking-distance order.
static func _guarded_job(day, c: Dictionary, h: Dictionary) -> void:
	for plate in c.spikes:
		if plate.disarmed or not plate.has("defenders") or plate.worker >= 0 or plate.get("defer_rev") == c.danger_rev:
			continue
		var job: Dictionary = plate
		var contact: Vector2 = plate.pos
		var route := PackedVector2Array()
		var guarded := false
		var guarded_link := -1
		var covered := false
		var best := INF
		for i in plate.defenders:
			var bow: Dictionary = plate.devices[i]
			if bow.disarmed:
				continue
			guarded = true
			# Only an actual covering shot gives away the other bow.
			# Never alternate between two known, live lines of fire.
			var shooter: int = plate.get("covered", {}).get(i, -1)
			if shooter >= 0 and not plate.devices[shooter].disarmed:
				covered = true
				continue
			var path := TrapNav.work_path(c, h.local_pos, bow.pos, plate.defenders[i], REACH)
			if path.is_empty():
				continue
			var length := Nav.length(path)
			if length < best:
				best = length
				job = bow
				guarded_link = i
				contact = plate.defenders[i]
				route = path
		if not guarded:
			route = TrapNav.work_path(c, h.local_pos, plate.pos, plate.pos, REACH)
		if route.is_empty():
			# Leave the plate armed. A gate opening or another trap being
			# removed gives us a reason to look for a route again.
			plate.defer_rev = c.danger_rev
			if covered:
				day._log(h, "墙弩有掩护，绕开压力板")
			else:
				day._log(h, "无法安全靠近墙弩，绕开压力板" if guarded else "无法安全返回压力板")
			continue
		plate.worker = h.i
		job.worker = h.i
		h.job = job
		h.disarm_route = {"plate":plate, "link":guarded_link, "contact":contact, "points":route, "next":1, "rev":c.danger_rev}
		h.leg_rev = -1
		h.approach_rev = -1
		h.gate_wait = false
		h.erase("_via")
		h.erase("_detour")
		day._log(h, "发现反击来源，前往拆除墙弩" if guarded else "返回拆除压力板")
		return


static func _follow(day, h: Dictionary, index: int, dt: float) -> bool:
	var plan: Dictionary = h.disarm_route
	if plan.next >= plan.points.size():
		return false
	var next: Vector2 = plan.points[plan.next]
	var delta: Vector2 = (next - h.local_pos) * Nav.GROUND
	h.pose = "run"
	h.pose_p = -1.0
	h.walk_dir = delta / Nav.GROUND
	h.facing = 1 if delta.x >= 0 else -1
	h.local_pos += delta.limit_length(dt * 105 * Types.speed(h)) / Nav.GROUND
	if h.local_pos.is_equal_approx(next):
		h.local_pos = next
		plan.next += 1
	# A route avoids known hazards, but can still expose a hidden one.
	if day._plates(h, index) and h.has("job"):
		release(h)
	return true


static func _work(day, h: Dictionary, index: int, dt: float) -> void:
	var job: Dictionary = h.job
	h.offset = 0.0
	h.avoiding = false
	var contact: Vector2 = job.pos
	if h.has("disarm_route"):
		if _follow(day, h, index, dt):
			return
		contact = h.disarm_route.contact
	if not Nav.clear(day.map[index], h.local_pos, contact):
		release(h)
		return
	var d: Vector2 = (job.pos - h.local_pos) * Nav.GROUND
	h.facing = 1 if d.x >= 0 else -1
	if d.length() > REACH + 0.01:
		h.pose = "run"
		h.walk_dir = d / Nav.GROUND
		h.local_pos += d.normalized() * minf(d.length() - REACH, dt * 105 * Types.speed(h)) / Nav.GROUND
		return
	var starting: bool = not h.disarming
	h.disarming = true
	h.pose = "loot"
	job.work = minf(1.0, job.work + dt / WORK_TIME)
	h.pose_p = job.work
	if starting and job.get("effect") == "plate":
		day._disarm_started(h, index, job)
	elif starting and job.get("kind") == "bow":
		day._disarm_started(h, index, h.disarm_route.plate, h.disarm_route.link)
	if job.work < 1.0:
		return
	job.disarmed = true
	job.p = 0.0
	job.erase("mark")
	day.map[index].danger_rev += 1
	var bow: bool = job.get("kind") == "bow"
	if day.expedition:
		day.expedition.record(day,h,h.name+("拆掉了墙弩" if bow else "拆除了"+Types.NAMES[job.effect]))
		var feat: String = "拆除了"+("墙弩" if bow else Types.NAMES[job.effect])
		if feat not in h.notes: h.notes.append(feat)
	day._log(h, "拆除墙弩" if bow else "拆除" + Types.NAMES[job.effect])
	day._effect(h, "", "room", "墙弩已拆除" if bow else "已拆除", Color("#87f5c3"), 0.85)
	day.fx[-1].anchor = job.pos
	day.fx[-1].at = index
	day.sound.emit("latch")
	release(h)
	h.pose = "idle"
	h.pose_p = -1.0
	h.erase("_via")


# This runs before ordinary motion. Work pauses just the thief's movement
# clock. Enemies still see and can attack a thief working on a plate.
static func think(day, h: Dictionary, dt: float) -> bool:
	var waiting: bool = h.wait_trap
	h.wait_trap = false
	var index: int = h.at
	if h.phase == "walk":
		if not h.watch_walk:
			return false
		if h.p < h.out_end:
			index = h.from
		elif h.p < h.in_start:
			return false
	elif h.phase not in ["approach", "explore", "combat"]:
		return false
	var c: Dictionary = day.map[index]
	if not c.spikes or h.hp <= 0:
		return false
	if h.has("disarm_route") and not h.disarming and h.disarm_route.rev != c.danger_rev:
		release(h)
	var rogue: bool = h.kind == "rogue"
	if rogue and not h.has("job") and (h.phase != "combat" or (h.swing <= 0 and h.stun <= 0)):
		_guarded_job(day, c, h)
	if h.has("job"):
		_work(day, h, index, dt)
		return true
	var near := SIGHT
	var candidate := {}
	for plate in c.spikes:
		if plate.disarmed or (plate.worker < 0 and (not rogue or plate.has("defenders"))):
			continue
		var delta: Vector2 = (plate.pos - h.local_pos) * Nav.GROUND
		var dist := delta.length()
		if dist > near or not Nav.clear(c, h.local_pos, plate.pos):
			continue
		if plate.worker >= 0:
			# Leave room for the thief's tools. Combatants keep fighting
			# instead of standing still within striking distance of a guard.
			var occupied: bool = h.phase == "combat" and (h.swing > 0 or h.target_id >= 0)
			var stand_off: float = 47.0 + 9.0 * posmod(h.i - plate.worker - 1, 4)
			if (waiting or dist <= stand_off) and h.i not in plate.hits and not occupied:
				h.wait_trap = true
				h.avoiding = false
				h.facing = 1 if delta.x >= 0 else -1
				h.walk_dir = delta / Nav.GROUND
				h.pose = "idle"
				h.pose_p = -1.0
				return true
			continue
		near = dist
		candidate = plate
	if candidate.is_empty():
		h.erase("observed")
		return false
	# A glimpse at long range takes a moment to confirm. A thief about to
	# step on a plate spots it immediately, even on a blind corner.
	if not is_same(h.get("observed"), candidate):
		h.observed = candidate
		h.spot_at = day.time + 0.24
	if not candidate.known:
		if near > 38 and day.time < h.spot_at:
			return false
		reveal(day, h, index, candidate, true)
	if h.phase == "combat" and (h.swing > 0 or h.stun > 0):
		return false
	candidate.worker = h.i
	h.job = candidate
	_work(day, h, index, dt)
	return true


static func route(c: Dictionary, h: Dictionary, start: Vector2, goal: Vector2) -> PackedVector2Array:
	var direct := Nav.path(c, start, goal)
	var around := TrapNav.detour(c, direct)
	h.route_detour = not around.is_empty()
	return around if h.route_detour else direct


static func advance(c: Dictionary, h: Dictionary, start: Vector2, goal: Vector2, distance: float) -> Vector2:
	var step := TrapNav.advance(c, h, start, goal, distance)
	h.avoiding = h.has("_detour") and not h._detour.fallback
	return step
