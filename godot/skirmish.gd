extends RefCounted
## One room runs on the shared expedition clock. Each combatant has its own
## target, movement, attack and recovery. Only living visitors join a melee.

const Motion = preload("res://room_motion.gd")
const Nav = preload("res://room_nav.gd")
const TrapNav = preload("res://trap_nav.gd")
const Scout = preload("res://trap_scout.gd")
const Types = preload("res://trap_types.gd")
const Guard = preload("res://guard.gd")
const DEPTH := Vector2(1.0, 1.2)
const SPEED := {"slime": 68.0, "bat": 104.0, "wolf": 95.0, "imp": 62.0}
const SIGHT := 90.0


static func monster(c: Dictionary, room: int, kind: String, slot: int, count: int,
		stats: Dictionary, level: int) -> Dictionary:
	var posted: bool = not c.get("walls", []).is_empty() and c.posts[slot] != null
	return {"kind":kind, "slot":slot, "level":level, "stats":stats, "hp":stats.hp, "max":stats.hp,
		"guard":Guard.new(c, room, kind, slot, count), "cleared":false, "target":-1,
		"phase":"ambush" if posted else "patrol", "a":0.0, "p":0.0, "last":-1.0, "hits":0, "counter":false,
		"offset":Vector2.ZERO, "lift":0.0, "jump":Vector2.ZERO}


static func _phase(m: Dictionary, state: String) -> void:
	m.phase = state
	m.a = 0.0
	m.p = 0.0
	m.offset = Vector2.ZERO
	m.lift = 0.0


static func join_room(day, c: Dictionary, h: Dictionary) -> void:
	day._phase(h, "combat")
	h.target_id = -1
	h.strikes = 0
	h.swing = 0.0
	h.stun = 0.0
	h.cool = 1.34 if c.fighters.is_empty() else 1.18
	h.ranged = h.kind in ["mage", "ranger"]
	h.erase("_via")
	c.fighters.append(h)
	if c.get("walls", []) or c.get("gates", []):
		h.sweeping = false
		h.erase("_search")
		for m in c.mobs:
			if m.phase == "patrol":
				m.guard.lift = 0.0
				_phase(m, "ambush")
		return
	for m in c.mobs:
		if m.phase == "patrol":
			m.erase("_via")
			m.guard.lift = 0.0
			m.target = h.i
			m.guard.dir = 1 if h.local_pos.x > m.guard.pos.x else -1
			_phase(m, "alert")
	if c.fighters.size() == 1:
		day.sound.emit("alert")


static func _watch(day, c: Dictionary, m: Dictionary) -> void:
	var distance := SIGHT
	for h in c.fighters:
		if not h.hp:
			continue
		var d: float = ((h.local_pos - m.guard.pos) * Nav.GROUND).length()
		if d <= distance and Nav.clear(c, m.guard.pos, h.local_pos):
			m.target = h.i
			distance = d
	if m.target < 0:
		return
	var victim: Dictionary = day.team[m.target]
	m.guard.dir = _face(victim.local_pos - m.guard.pos, m.guard.dir)
	m.erase("_via")
	_phase(m, "alert")
	if victim.target_id < 0:
		victim.cool = maxf(victim.cool, 1.05)
	day._effect(victim, "", "foe", "伏击", Color("#ffc279"), 0.85, m)
	if day.time - c.get("last_alert", -1.0) > 0.18:
		c.last_alert = day.time
		day._say("拐角伏击 · %s 遇袭" % victim.name)
		day.sound.emit("alert")


# First traverse the passage to the next door. Only after checking the
# main route do visitors sweep side passages for concealed threats. There
# is no combat target until the sentry and a visitor have line of sight.
static func _search(c: Dictionary, h: Dictionary, dt: float) -> void:
	h.pose = "idle"
	if not h.has("_search"):
		var goal: Vector2 = h.get("search_goal", Vector2.ZERO)
		if h.local_pos.distance_to(goal) < 1:
			h.sweeping = true
		if h.sweeping:
			var closest := INF
			for m in c.mobs:
				if m.phase != "ambush":
					continue
				var distance: float = ((m.guard.pos - h.local_pos) * Nav.GROUND).length_squared()
				if distance < closest:
					closest = distance
					goal = m.guard.pos
			if closest == INF:
				return
		h._search = TrapNav.landing(c, Nav.free_point(c, goal))
		h.erase("_via")
	elif c.danger_rev > 0:
		h._search = TrapNav.landing(c, h._search)
	var last: Vector2 = h.local_pos
	var speed: float = 65 * sqrt(c.growth)
	var step := Scout.advance(c, h, last, h._search, speed * dt)
	h.local_pos = _follow(c, h, last, step, true)
	if last.distance_to(h.local_pos) > 0.01:
		h.pose = "run"
		h.facing = _face((h.local_pos - last) / dt, h.facing)
	if h.local_pos.distance_to(h._search) < 0.25:
		h.sweeping = true
		h.erase("_search")


static func _pick_hero(c: Dictionary, m: Dictionary, nearest := false) -> int:
	var best := INF
	var result := -1
	for h in c.fighters:
		if not h.hp:
			continue
		var score: float = ((m.guard.pos - h.local_pos) * DEPTH).length()
		if not Nav.clear(c, m.guard.pos, h.local_pos):
			score += 65
		if nearest:
			if score < best:
				best = score
				result = h.i
			continue
		if h.target_id == m.slot:
			score -= 90 # Meet the attacker instead of crossing another duel.
		if h.ranged:
			score += 50
		for other in c.mobs:
			if other.hp and other.slot != m.slot and other.target == h.i and other.phase != "alert":
				score += 160
		if score < best:
			best = score
			result = h.i
	return result


static func _pick_guard(c: Dictionary, h: Dictionary, nearest := false) -> int:
	var best := INF
	var result := -1
	for m in c.mobs:
		if not m.hp or m.phase == "ambush":
			continue
		var score: float = ((h.local_pos - m.guard.pos) * DEPTH).length()
		if not Nav.clear(c, h.local_pos, m.guard.pos):
			score += 65
		if not nearest:
			for friend in c.fighters:
				if friend.hp and friend.i != h.i and friend.target_id == m.slot:
					score += 145
		if score < best:
			best = score
			result = m.slot
	return result


static func _push(delta: Vector2, spacing: float) -> Vector2:
	# A sprite is taller than its footprints in perspective. Measure free
	# space on screen here, keeping reaches and speeds in floor coordinates.
	var d := delta * Vector2(1, 0.93)
	if d.length_squared() >= spacing * spacing:
		return Vector2.ZERO
	return d.normalized() * (spacing - d.length()) * 7.0


static func _follow(c: Dictionary, actor: Dictionary, start: Vector2, step: Vector2, hero: bool) -> Vector2:
	# Several paths may share an exact corner. Shorten a trailing stride
	# behind a nearby ally without pushing either one through the wall.
	var direction := start.direction_to(step)
	var fraction := 1.0
	for ally in c.fighters if hero else c.mobs:
		if not ally.hp or is_same(ally, actor) or (not hero and ally.phase == "ambush"):
			continue
		var delta: Vector2 = (ally.local_pos if hero else ally.guard.pos) - start
		var distance := delta.length()
		if distance < 23 and delta.dot(direction) > distance * 0.2 and Nav.clear(c, start, start + delta):
			fraction = minf(fraction, clampf((distance - 9) / 14, 0.13, 1.0))
	return start.lerp(step, fraction)


static func _steer(c: Dictionary, actor: Dictionary, point: Vector2, target: Vector2, reach: float,
		speed: float, sidestep: float, dt: float, hero: bool, press := false) -> Vector2:
	# Follow corners until the target is in sight. Applying the usual attack
	# distance to a corner would stop the fighter short of the turn.
	var danger: bool = hero and c.danger_rev > 0
	if hero:
		actor.avoiding = false
	if not Nav.clear(c, point, target) or (danger and ((target - point) * DEPTH).length() > reach + 4 and not TrapNav.safe(c, point, target)):
		var step := Scout.advance(c, actor, point, TrapNav.landing(c, target), speed * dt) if hero else Nav.advance(c, actor, point, target, speed * dt)
		return _follow(c, actor, point, step, hero) if c.get("walls", []) else step
	actor.erase("_via")
	var delta := (target - point) * DEPTH
	var axis := delta.normalized()
	var velocity := axis * clampf((delta.length() - reach) * 4.8, -speed, speed)
	velocity += axis.orthogonal() * sidestep
	# Separate allies as well as opponents. No actor owns a fixed combat slot.
	var crowded: bool = not press and c.mobs.size() + c.fighters.size() > 3
	# Spend the larger floor on flanking and wider gaps between allies.
	# Reach stays in world units. Relax separation when closing on a blocker.
	var extra: float = 0.0 if press else c.growth - 1.0
	var ally := (50.0 if crowded else 39.0) + extra * 24
	var rival := (38.0 if crowded else 30.0) + extra * 5
	if press and c.get("walls", []):
		ally = 23.0
		rival = 17.0
	for h in c.fighters:
		if h.hp and (not c.get("walls", []) or Nav.clear(c, point, h.local_pos)):
			velocity += _push(point - h.local_pos, ally if hero else rival)
	for m in c.mobs:
		if m.hp and m.phase != "ambush" and (not c.get("walls", []) or Nav.clear(c, point, m.guard.pos)):
			velocity += _push(point - m.guard.pos, rival if hero else ally)
	if c.room and crowded and not c.get("blocks", []):
		velocity += _push(point - Vector2(0, -12), 30 + extra * 12) * 0.65
	var next := Motion.inside(c, point + velocity.limit_length(speed) * dt / DEPTH)
	next = Nav.slide(c, point, next)
	if danger and TrapNav.safe(c, point, point) and not TrapNav.safe(c, point, next):
		# Do not let ally separation or a sidestep push a fighter onto spikes.
		if delta.length() <= reach + 4:
			return point
		return Scout.advance(c, actor, point, TrapNav.landing(c, target), speed * dt)
	return next


static func _face(delta: Vector2, previous: int) -> int:
	return previous if absf(delta.x) < 2 else (1 if delta.x > 0 else -1)


static func _mob_step(day, c: Dictionary, m: Dictionary, dt: float) -> void:
	m.a += dt
	if m.phase == "ambush":
		_watch(day, c, m)
		return
	if m.phase == "die":
		m.p = minf(1, m.a / 0.48)
		m.cleared = m.p >= 1
		return
	if m.phase == "alert":
		var interval := 0.3 / maxi(2, c.mobs.size() - 1)
		m.p = minf(1, m.a / (0.23 if c.get("walls", []) else 0.32 + interval * m.slot))
		if m.p < 1:
			return
		if c.get("walls", []):
			_phase(m, "chase")
		else:
			m.target = -1
	if m.target < 0 or not day.team[m.target].hp:
		m.target = _pick_hero(c, m)
		if m.target < 0:
			return
		_phase(m, "chase")
	var press: bool = (m.phase == "chase" and m.a > 1.35) or (m.phase == "rest" and m.a > 3.35)
	if press:
		m.target = _pick_hero(c, m, true)
		if m.target < 0:
			return
	var h: Dictionary = day.team[m.target]
	var g = m.guard
	var delta: Vector2 = h.local_pos - g.pos
	var distance := (delta * DEPTH).length()
	g.dir = _face(delta, g.dir)
	match m.phase:
		"chase", "rest":
			var ready: bool = m.phase == "chase" or m.counter or m.a >= 2.0
			var speed: float = (SPEED[m.kind] if ready else 38.0) * sqrt(c.growth)
			var sidestep := 15 * sin(day.time * 3.6 + m.slot * 2) * sqrt(c.growth)
			g.pos = _steer(c, m, g.pos, h.local_pos, 37 if ready else 50, speed, sidestep, dt, false, press)
			if m.has("_via"):
				g.dir = _face(m._via - g.pos, g.dir)
			g.lift = -absf(sin(m.a * 11)) * (5.0 if m.kind in ["bat", "slime"] else 2.0)
			if ready and distance <= (49 if c.mobs.size() + c.fighters.size() > 3 else 44) and Nav.clear(c, g.pos, h.local_pos):
				g.lift = 0.0
				_phase(m, "windup")
				day._announce_attack(m)
		"windup":
			m.p = minf(1, m.a / (0.31 if m.counter else 0.49))
			if distance > 60 or not Nav.clear(c, g.pos, h.local_pos):
				_phase(m, "chase")
			elif m.p >= 1:
				_phase(m, "leap")
				m.jump = delta.limit_length(maxf(0, delta.length() - 15))
				day.sound.emit("swing")
		"leap":
			if c.gates and not Nav.clear(c, g.pos, g.pos + m.jump):
				_phase(m, "chase")
				return
			m.p = minf(1, m.a / 0.32)
			m.offset = m.jump * m.p
			m.lift = -12 * sin(PI * m.p)
			if m.p >= 1:
				if (g.pos + m.jump).distance_to(h.local_pos) <= 32 and Nav.clear(c, g.pos + m.jump, h.local_pos):
					day._mob_hit(h, m)
				m.counter = false
				_phase(m, "recover")
				m.offset = m.jump
		"recover":
			if c.gates and not Nav.clear(c, g.pos, g.pos + m.offset):
				_phase(m, "rest")
				return
			m.p = minf(1, m.a / 0.31)
			m.offset = m.jump * (1.0 - m.p)
			m.lift = -5 * sin(PI * m.p)
			if m.p >= 1:
				_phase(m, "rest")


static func _hero_step(day, c: Dictionary, h: Dictionary, dt: float) -> void:
	h.avoiding = false
	h.cool -= dt
	h.stun -= dt
	h.offset = 0.0
	h.pose_p = 0.0
	if h.target_id < 0 or not c.mobs[h.target_id].hp:
		h.target_id = _pick_guard(c, h)
		h.swing = 0.0
	elif h.swing == 0 and h.cool < -0.85:
		h.target_id = _pick_guard(c, h, true)
	if h.target_id < 0:
		if (c.get("walls", []) or c.get("gates", [])) and c.mobs.any(func(m): return m.phase == "ambush"):
			_search(c, h, dt * Types.speed(h))
		else:
			h.pose = "idle"
		return
	if h.has("_search"):
		h.erase("_search")
		h.erase("_via")
		h.cool = maxf(h.cool, 0.55)
	var m: Dictionary = c.mobs[h.target_id]
	var delta: Vector2 = m.guard.pos - h.local_pos
	h.facing = _face(delta, h.facing)
	if h.swing > 0:
		var fast: bool = h.kind in ["rogue", "ranger"]
		var before: float = h.swing
		h.swing = minf(1.0, h.swing + dt / (0.51 if fast else 0.63))
		h.pose = "attack"
		h.pose_p = h.swing
		if not h.ranged:
			h.offset = 11 * sin(PI * h.swing) * absf(delta.normalized().x)
			if not Nav.clear(c, h.local_pos, h.local_pos + Vector2(h.offset * h.facing * 1.34, 0)):
				h.offset = 0.0
		if before < 0.5 and h.swing >= 0.5:
			if (delta * DEPTH).length() <= (110 if h.ranged else 60) and Nav.clear(c, h.local_pos, m.guard.pos):
				day._strike(h, m)
				if not m.hp:
					m.target = -1
					m.guard.lift = 0.0
					_phase(m, "die")
		if h.swing >= 1:
			h.swing = 0.0
			h.cool = 0.52 if fast else 0.64
		return
	if h.stun > 0:
		h.pose = "block" if h.blocked else "hurt"
		h.pose_p = 1.0 - h.stun / 0.28
		h.offset = -5 * sin(h.pose_p * PI)
		if not Nav.clear(c, h.local_pos, h.local_pos + Vector2(h.offset * h.facing * 1.34, 0)):
			h.offset = 0.0
		return
	var reach := 85.0 if h.ranged else 40.0
	if h.ranged and m.target == h.i:
		reach = 44.0 # Hold ground when pursued instead of kiting forever.
	var sidestep := 22 * sin(h.a * 3.1 + h.i * 2.1) * sqrt(c.growth)
	var last: Vector2 = h.local_pos
	h.local_pos = _steer(c, h, last, m.guard.pos, reach, 70 * sqrt(c.growth), sidestep, dt * Types.speed(h), true, h.cool < -0.85)
	if h.has("_via"):
		h.facing = _face(h._via - h.local_pos, h.facing)
	h.pose = "run" if last.distance_to(h.local_pos) > dt * 25 else "block"
	if h.cool <= 0 and (delta * DEPTH).length() <= (95 if h.ranged else 50) and Nav.clear(c, h.local_pos, m.guard.pos):
		h.swing = 0.001


static func _give_space(c: Dictionary, h: Dictionary, dt: float) -> void:
	# Spread the onlookers out on their side of the corner. Only the
	# moving allies yield, never the thief kneeling by the mechanism.
	var at: Vector2 = h.local_pos
	var push := Vector2.ZERO
	for friend in c.fighters:
		if h.i != friend.i and friend.hp and Nav.clear(c, at, friend.local_pos):
			push += _push(at - friend.local_pos, 34)
	var goal := Motion.inside(c, at + push.limit_length(60) * dt)
	var next := Nav.slide(c, at, goal)
	if TrapNav.safe(c, at, next):
		h.local_pos = next
		h.erase("_via")


static func tick(day, c: Dictionary, dt: float) -> void:
	for m in c.mobs:
		if not m.cleared and m.phase != "patrol":
			_mob_step(day, c, m, dt)
	for h in c.fighters:
		if h.hp and not h.has("job") and not h.has("evade") and h.push_time <= 0:
			if h.wait_trap:
				_give_space(c, h, dt * Types.speed(h))
			else:
				_hero_step(day, c, h, dt)
			if c.spikes:
				day._plates(h, h.at)
	for i in range(c.fighters.size() - 1, -1, -1):
		var h: Dictionary = c.fighters[i]
		if h.hp <= 0:
			c.fighters.remove_at(i)
			day._phase(h, "dead")
	if c.mobs.all(func(m): return m.cleared) and not c.fighters.any(func(h): return h.push_time > 0 or h.has("evade")):
		c.cleared = true
		for h in c.fighters:
			h.target_id = -1
			day._begin_room(h, c)
		c.fighters.clear()
	elif c.fighters.is_empty():
		for m in c.mobs:
			if m.hp and m.phase != "patrol":
				m.target = -1
				m.guard.release()
				_phase(m, "patrol")
