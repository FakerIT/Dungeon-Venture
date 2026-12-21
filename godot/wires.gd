extends RefCounted
## Runtime devices belong to the floor, shared even when several pressure
## plates point to the same socket. Only the links live in the saved plan.
const Maze = preload("res://maze.gd")
const Nav = preload("res://room_nav.gd")
const Types = preload("res://trap_types.gd")
const Escape = preload("res://trap_escape.gd")
const WireLayout = preload("res://wire_layout.gd")
const GATE_TIME := 3.0
const ARROW_SPEED := 315.0
const HIT_RADIUS := 16.0
const NAMES := {"gate":"铁门", "bow":"墙弩", "gas":"毒雾"}


static func prepare(c: Dictionary) -> bool:
	c.base_walls = c.walls.duplicate()
	c.gates = []
	c.bows = []
	c.aim_queue = []
	c.arrows = []
	c.clouds = []
	var devices := {}
	for plate in c.spikes:
		if plate.effect == "poison":
			devices[plate.key] = {"kind":"gas", "vent":plate}
	var active := false
	for plate in c.spikes:
		if plate.effect != "plate":
			continue
		plate.devices = []
		for link in plate.links:
			active = true
			if link.kind == "gas":
				plate.devices.append(devices[link.target])
				continue
			var e: Array = link.edge
			var id := Vector4i(e[0], e[1], e[2], e[3])
			if not devices.has(id):
				var ends := Maze.segment(e, c.half)
				var d := {"kind":link.kind, "edge":e, "p":0.0}
				if link.kind == "gate":
					d.merge({"a":ends[0], "b":ends[1], "timer":0.0, "pending":0.0})
					var a := Maze.uv(d.a)
					d.threshold = Rect2(a, Maze.uv(d.b) - a).grow(Nav.Maze.PAD + 0.01)
					c.gates.append(d)
				else:
					d.merge({"pos":(ends[0] + ends[1]) * 0.5, "aim":plate.pos,
							"worker":-1, "work":0.0, "disarmed":false})
					c.bows.append(d)
				devices[id] = d
			plate.devices.append(devices[id])
		# The same physical bow can watch different gates for each plate.
		# Wait until every gate has a threshold, including those after the bow.
		plate.aim_zones = {}
		if plate.get("condition") != null:
			plate.count_zone = _zone(plate, [0, 1], c.half)
			plate.zone = plate.count_zone.area
		for i in plate.links.size():
			var link: Dictionary = plate.links[i]
			if link.get("aim") == "zone":
				if plate.has("count_zone"):
					plate.aim_zones[i] = plate.count_zone
				else:
					var pair := WireLayout.aim_pair(plate.links, null, link, c.half)
					plate.aim_zones[i] = _zone(plate, pair, c.half)
	return active


static func _zone(plate: Dictionary, pair: Array, half: Vector2) -> Dictionary:
	var first: Dictionary = plate.devices[pair[0]]
	var second: Dictionary = plate.devices[pair[1]]
	return {"first":first.threshold, "second":second.threshold,
		"area":WireLayout.GateZone.polygon(first.edge, second.edge, half)}


static func inside_zone(point: Vector2, zone: Dictionary) -> bool:
	var feet := Maze.uv(point)
	return not zone.first.has_point(feet) and not zone.second.has_point(feet) \
			and Geometry2D.is_point_in_polygon(point, zone.area)


static func present(h: Dictionary, index: int) -> bool:
	if h.done or not h.hp or h.phase in ["enter", "exit", "dead"]:
		return false
	if h.phase == "walk":
		return h.detour and ((h.from == index and h.p <= h.out_end) or (h.at == index and h.p >= h.in_start))
	return h.at == index


static func trigger(day, h: Dictionary, index: int, plate: Dictionary, stats: Dictionary, preview := false) -> void:
	# A following visitor cannot restart the clock or stack a second volley.
	if plate.disarmed or plate.has("sequence") or plate.has("waiting") or plate.has("latched"):
		return
	day.sound.emit("plate")
	if plate.devices.is_empty():
		day._log(h, "压力板未连接")
		return
	if plate.has("zone") and not preview:
		plate.waiting = {"hero":h.i, "aim":h.local_pos, "stats":stats, "ready":false, "timed_out":false}
		if plate.get("timeout", 0) > 0:
			plate.waiting.remaining = plate.timeout * 0.1
		_census(day, day.map[index], plate, day.team.filter(func(v): return present(v, index)))
		day._log(h, "踩下压力板 · 等待全队" if plate.condition is String else "踩下压力板 · 等待 %d 人" % plate.condition)
		return
	_start(day, h, index, plate, stats, h.local_pos)
	_launch_direct(day, index)


static func _launch_direct(day, index: int) -> void:
	# Contact and disarm work happen outside tick(). Resolve immediate
	# shots here, using any shutters just commanded to close.
	if day.map[index].aim_queue:
		_launch(day, day.map[index], day.team.filter(func(v): return present(v, index)), true)


static func _disabled(device: Dictionary) -> bool:
	return device.vent.disarmed if device.kind == "gas" else device.get("disarmed", false)


static func _schedule(plate: Dictionary, guarding := false, partner := -1) -> Array:
	# Guarding bows start together. Ordinary delays count from the previous
	# start, so extra bolts never postpone the next link.
	var events := []
	var times := PackedInt32Array() if guarding else WireLayout.start_times(plate.links, plate.get("condition"))
	for i in plate.links.size():
		var link: Dictionary = plate.links[i]
		if partner >= 0 and i != partner:
			continue
		if guarding and partner < 0 and not link.get("counter", false):
			continue
		if _disabled(plate.devices[i]):
			continue
		var start := 0 if guarding else times[i]
		var interval := int(link.get("interval", WireLayout.DEFAULT_INTERVAL))
		for shot in int(link.get("shots", 1)):
			events.append({"at":start + shot * interval, "link":i, "first":shot == 0})
	events.sort_custom(func(a, b): return a.at < b.at if a.at != b.at else a.link < b.link)
	return events


# A disarm attempt owns a separate burst. It never presses the plate,
# starts the occupancy timer, pays a toll or consumes the contact program.
static func counter(day, h: Dictionary, index: int, plate: Dictionary, damage: int, protected_link := -1) -> void:
	var partner := -1
	if protected_link >= 0:
		partner = plate.links[protected_link].get("partner", -1)
		if partner < 0:
			return
	var events := _schedule(plate, true, partner)
	if not events:
		return
	plate.counter_volley = {"events":events, "elapsed":0.0, "hero":h.i, "damage":damage,
			"protect":protected_link, "room":index}
	_advance_counter(day.map[index], plate, 0.0)
	_launch_direct(day, index)


static func _advance_counter(c: Dictionary, plate: Dictionary, dt: float) -> void:
	var burst: Dictionary = plate.counter_volley
	burst.elapsed += dt
	while burst.events and not plate.disarmed:
		var event: Dictionary = burst.events[0]
		if event.at * 0.1 > burst.elapsed + 0.000001:
			return
		burst.events.pop_front()
		if plate.devices[event.link].disarmed:
			continue
		c.aim_queue.append({"bow":plate.devices[event.link], "damage":burst.damage,
				"hero":burst.hero, "priority":"counter", "number":event.link + 1,
				"plate":plate, "protect":burst.protect, "room":burst.room})
	plate.erase("counter_volley")


static func _start(day, h: Dictionary, index: int, plate: Dictionary, stats: Dictionary, aim: Vector2, timed_out := false) -> void:
	var events := _schedule(plate)
	if not events:
		day._log(h, "压力板连接的机关已被拆除")
		return
	var count := events.filter(func(event): return event.first).size()
	plate.sequence = {"events":events, "elapsed":0.0, "hero":h.i, "aim":aim, "damage":stats.atk}
	var title := "踩下压力板"
	if timed_out:
		title = "等待超时"
	elif plate.has("zone"):
		title = "全队到齐" if plate.condition is String else "%d 人到位" % plate.condition
	_advance(day, day.map[index], plate, 0.0, title)
	day._effect(h, "", "room", "超时关门" if timed_out else "联动 ×%d" % count, Color("#ffcc65"))
	if stats.gold:
		day._pay(h, stats.gold, "触发压力板")


static func _activate(day, c: Dictionary, d: Dictionary, plate: Dictionary, i := 0) -> void:
	match d.kind:
		"bow":
			var aim: Vector2 = plate.pos if plate.links[i].get("aim") == "plate" else plate.sequence.aim
			_fire(c, d, aim, plate.sequence.damage)
			day.sound.emit("bow")
		"gate":
			if d.timer > 0:
				d.timer = GATE_TIME
			else:
				d.pending = GATE_TIME
		"gas":
			if d not in c.clouds:
				d.pos = d.vent.pos
				d.radius = Types.CLOUD_RADIUS
				d.reacted = []
				c.clouds.append(d)
				d.vent.fumes = d.radius
				if d.vent.known:
					c.danger_rev += 1
			d.timer = float(Types.POISON_SECONDS)
			d.vent.p = 1.0
			day.sound.emit("poison")


static func _advance(day, c: Dictionary, plate: Dictionary, dt: float, title := "机关联动") -> void:
	var sequence: Dictionary = plate.sequence
	sequence.elapsed += dt
	var actions := {}
	while sequence.events and not plate.disarmed:
		var event: Dictionary = sequence.events[0]
		var d: Dictionary = plate.devices[event.link]
		if _disabled(d):
			sequence.events.pop_front()
			continue
		var wait: float = event.at * 0.1 - sequence.elapsed
		if wait > 0.000001:
			plate.next_in = wait
			plate.next_kind = d.kind
			break
		sequence.events.pop_front()
		if event.link in plate.aim_zones:
			# Resolve all shutter changes this tick before checking lines of
			# sight. Do not wait an extra tick or reserve a target in advance.
			c.aim_queue.append({"bow":d, "zone":plate.aim_zones[event.link], "damage":sequence.damage,
					"hero":sequence.hero, "priority":plate.links[event.link].get("priority", "nearest")})
			continue
		_activate(day, c, d, plate, event.link)
		if event.first:
			var shots := int(plate.links[event.link].get("shots", 1))
			var label: String = NAMES[d.kind] + ("（%d 连发）" % shots if shots > 1 else "")
			actions[label] = actions.get(label, 0) + 1
	if actions or dt == 0.0:
		var names := PackedStringArray()
		for label in actions:
			names.append(label + (" ×%d" % actions[label] if actions[label] > 1 else ""))
		day._log(day.team[sequence.hero], title + (" · " + "、".join(names) if names else ""))
	if plate.disarmed or not sequence.events:
		plate.erase("sequence")
		plate.erase("next_in")
		plate.erase("next_kind")


static func _occupied(c: Dictionary, gate: Dictionary, visitors: Array) -> bool:
	var bounds: Rect2 = gate.threshold
	for h in visitors:
		if bounds.has_point(Maze.uv(h.local_pos)):
			return true
	for m in c.mobs:
		if m.hp and bounds.has_point(Maze.uv(m.guard.pos)):
			return true
	return false


static func _census(day, c: Dictionary, plate: Dictionary, visitors: Array) -> void:
	var wait: Dictionary = plate.waiting
	var first: Dictionary = plate.devices[0]
	var second: Dictionary = plate.devices[1]
	var group = day.team[wait.hero].get("group")
	wait.inside = 0
	wait.needed = plate.condition
	if plate.condition is String:
		wait.needed = 0
		for h in day.team:
			if h.hp > 0 and h.phase != "dead" and h.get("group") == group:
				wait.needed += 1
	for h in visitors:
		if (not plate.condition is String or h.get("group")==group) and inside_zone(h.local_pos, plate.count_zone):
			wait.inside += 1
	wait.blocked = _occupied(c, first, visitors) or _occupied(c, second, visitors)
	if wait.needed and wait.inside >= wait.needed:
		wait.ready = true


static func _check_pair(day, index: int, plate: Dictionary, visitors: Array, dt: float) -> void:
	if plate.disarmed:
		plate.erase("waiting")
		return
	_census(day, day.map[index], plate, visitors)
	var wait: Dictionary = plate.waiting
	# Count first so that arrivals on the deadline win the tie. Once either
	# condition is met, only the physical clearance of the doors can delay it.
	if not wait.ready and wait.has("remaining"):
		wait.remaining -= dt
		if wait.remaining <= 0.000001:
			wait.remaining = 0.0
			wait.timed_out = true
			wait.ready = true
	if wait.blocked or not wait.ready:
		return
	# Start at t=0 immediately before _gates, with no actor movement between
	# the occupancy check and the drop. Charge only when both can close.
	plate.erase("waiting")
	plate.latched = true
	# Also queue the drop for a gate already closed by a different plate.
	# Both three-second timers must begin together on this tick.
	for i in 2:
		if plate.devices[i].timer > 0:
			plate.devices[i].pending = GATE_TIME
	var first: int = day.fx.size()
	_start(day, day.team[wait.hero], index, plate, wait.stats, wait.aim, wait.timed_out)
	# The original visitor may have walked away while the plate was armed.
	for j in range(first, day.fx.size()):
		day.fx[j].at = index
		day.fx[j].anchor = plate.pos


static func _gates(day, c: Dictionary, visitors: Array, dt: float) -> void:
	var changed := false
	for gate in c.gates:
		if gate.timer > 0 and gate.pending > 0:
			gate.timer = GATE_TIME
			gate.pending = 0.0
		elif gate.timer > 0:
			gate.timer = maxf(0.0, gate.timer - dt)
			if gate.timer <= 0.000001:
				gate.timer = 0.0
				day.sound.emit("door")
				changed = true
		elif gate.pending > 0:
			gate.pending = maxf(0.0, gate.pending - dt)
			if not _occupied(c, gate, visitors):
				gate.timer = GATE_TIME
				gate.pending = 0.0
				day.sound.emit("gate")
				changed = true
		gate.p = move_toward(gate.p, 1.0 if gate.timer > 0 else 0.0, dt * 6)
	if not changed:
		return
	# Patrols share these arrays and caches through Nav.floor_data.
	c.walls.clear()
	c.walls.append_array(c.base_walls)
	for gate in c.gates:
		if gate.timer > 0:
			c.walls.append([gate.a, gate.b])
	if c.has("_routes"):
		c._routes.clear()
	c.danger_rev += 1
	for actor in visitors + c.mobs:
		actor.erase("_via")
		actor.erase("_detour")
	for m in c.mobs:
		if m.phase == "patrol":
			m.guard.replan()


# Test line of sight from the same point that the arrow leaves, just
# outside the collision margin on the target's side of the mounting wall.
static func muzzle(bow: Dictionary, target: Vector2) -> Vector2:
	var base := Maze.uv(bow.pos)
	var axis := 0 if bow.edge[0] == bow.edge[2] else 1
	var side := signf(Maze.uv(target)[axis] - base[axis])
	if is_zero_approx(side):
		return Vector2.INF
	base[axis] += side * (Nav.Maze.PAD + 0.01)
	return Maze.project(base)


static func _candidates(c: Dictionary, visitors: Array, shot: Dictionary, airborne: Dictionary) -> Array:
	var choices := []
	for h in visitors:
		if shot.priority == "counter":
			if h.i != shot.hero or not h.disarming:
				continue
		elif not inside_zone(h.local_pos, shot.zone):
			continue
		var pos := muzzle(shot.bow, h.local_pos)
		if not pos.is_finite() or not Nav.clear(c, pos, h.local_pos):
			continue
		var rank := 0
		match shot.priority:
			"low_hp": rank = h.hp
			"disarm": rank = 0 if h.kind == "rogue" and h.disarming else 1
			"spread": rank = airborne.get(h.i, 0)
		var distance: float = ((h.local_pos - shot.bow.pos) * Nav.GROUND).length_squared()
		choices.append({"hero":h, "rank":rank, "distance":distance})
	choices.sort_custom(func(a, b):
		if a.rank != b.rank:
			return a.rank < b.rank
		if a.distance != b.distance:
			return a.distance < b.distance
		return a.hero.i < b.hero.i)
	return choices


# A bow with a narrow view can borrow another spread bow's target if
# that bow can switch. Never displace a player's explicit first choice.
static func _assign_unique(shot: Dictionary, claimed: Dictionary, owners: Dictionary, seen: Dictionary) -> bool:
	for retry in [false, true]:
		for choice in shot.choices:
			var id: int = choice.hero.i
			if id in claimed or id in seen or owners.has(id) != retry:
				continue
			seen[id] = true
			if not retry or _assign_unique(owners[id], claimed, owners, seen):
				owners[id] = shot
				shot.target = choice.hero
				return true
	return false


static func _assign_targets(c: Dictionary, floor: Dictionary, visitors: Array) -> void:
	var airborne := {}
	for arrow in c.arrows:
		if arrow.has("aim_id"):
			airborne[arrow.aim_id] = airborne.get(arrow.aim_id, 0) + 1
	var claimed := {}
	var spread := []
	for shot in c.aim_queue:
		shot.choices = _candidates(floor, visitors, shot, airborne)
		if not shot.choices:
			continue
		if shot.priority == "spread":
			spread.append(shot)
		else:
			shot.target = shot.choices[0].hero
			claimed[shot.target.i] = claimed.get(shot.target.i, 0) + 1
	var owners := {}
	var extra := []
	for shot in spread:
		if not _assign_unique(shot, claimed, owners, {}):
			extra.append(shot)
	# More bows than visible targets. Balance the remaining shots instead
	# of skipping them, with airborne counts and distance breaking ties.
	for id in owners:
		claimed[id] = 1
	for shot in extra:
		var least := INF
		for choice in shot.choices:
			var count: int = claimed.get(choice.hero.i, 0)
			if count < least:
				least = count
				shot.target = choice.hero
		claimed[shot.target.i] = int(least) + 1


static func _launch(day, c: Dictionary, visitors: Array, direct := false) -> void:
	var floor := c
	if direct:
		for gate in c.gates:
			if gate.pending > 0 and not gate.timer and not _occupied(c, gate, visitors):
				if is_same(floor, c):
					floor = {"walls":c.walls.duplicate(), "blocks":c.blocks, "half":c.half}
				floor.walls.append([gate.a, gate.b])
	_assign_targets(c, floor, visitors)
	for shot in c.aim_queue:
		var target: Dictionary = shot.get("target", {})
		var guarding: bool = shot.priority == "counter"
		if not target:
			day._log(day.team[shot.hero], "%d 号墙弩反击受阻" % shot.number if guarding else "墙弩无目标，跳过本箭")
			continue
		_fire(c, shot.bow, target.local_pos, shot.damage, target.i)
		shot.bow.mark = target.local_pos
		var message := "墙弩瞄准" + str(target.name)
		if guarding:
			# Only a bolt that actually leaves reveals a protecting socket.
			# Remember its firing face, never a route through the mounting wall.
			var plate: Dictionary = shot.plate
			if not plate.has("defenders"):
				plate.defenders = {}
			plate.defenders[shot.number - 1] = muzzle(shot.bow, target.local_pos)
			message = "拆板反击 · %d 号墙弩" % shot.number
			if shot.protect >= 0:
				if not plate.has("covered"):
					plate.covered = {}
				var cover := "%d 号掩护 %d 号" % [shot.number, shot.protect + 1]
				if not plate.covered.has(shot.protect):
					day._effect(target, "", "room", cover, Color("#87f5c3"), 0.8)
					day.fx[-1].anchor = shot.bow.pos
					day.fx[-1].cover = true
					day.fx[-1].at = shot.room
				plate.covered[shot.protect] = shot.number - 1
				message = "墙弩互保 · " + cover
		day.sound.emit("bow")
		day._log(day.team[shot.hero], message)
	c.aim_queue.clear()


static func _fire(c: Dictionary, bow: Dictionary, target: Vector2, damage: int, aim_id := -1) -> void:
	bow.p = 1.0
	bow.aim = target
	bow.erase("mark")
	var pos := muzzle(bow, target)
	if not pos.is_finite():
		return
	var dir := ((target - pos) * Nav.GROUND).normalized() / Nav.GROUND
	if dir.is_zero_approx():
		var axis := 0 if bow.edge[0] == bow.edge[2] else 1
		var side := signf(Maze.uv(pos - bow.pos)[axis])
		dir = Maze.project(Vector2.RIGHT if axis == 0 else Vector2.DOWN) * side / sqrt(2.0)
	# The ID helps later spread shots. Flight uses only the fixed direction.
	var arrow := {"pos":pos, "dir":dir, "damage":damage}
	if aim_id >= 0:
		arrow.aim_id = aim_id
	c.arrows.append(arrow)


static func _fly(day, c: Dictionary, index: int, shot: Dictionary, visitors: Array, dt: float) -> bool:
	var start: Vector2 = shot.pos
	var end: Vector2 = start + shot.dir * ARROW_SPEED * dt
	var nearest := INF
	var victim := {}
	for h in visitors:
		if not h.hp:
			continue
		var feet: Vector2 = h.local_pos * Nav.GROUND
		var point := Geometry2D.get_closest_point_to_segment(feet, start * Nav.GROUND, end * Nav.GROUND)
		if point.distance_squared_to(feet) <= HIT_RADIUS * HIT_RADIUS:
			var dist := point.distance_squared_to(start * Nav.GROUND)
			if dist < nearest and Nav.clear(c, start, point / Nav.GROUND) and Nav.clear(c, point / Nav.GROUND, h.local_pos):
				nearest = dist
				victim = h
	if victim:
		if day.expedition and day.expedition.intercept(day,victim,index):
			return false
		day._hurt(victim, "", shot.damage, "墙弩")
		day.fx[-1].at = index
		if not victim.hp:
			day._fallen(victim)
		elif not victim.blocked:
			Escape.react(day, victim, index, "bow", start, shot.dir)
		return false
	var uv := Maze.uv(end).abs()
	if uv.x >= c.half.x or uv.y >= c.half.y or not Nav.clear(c, start, end):
		return false
	shot.pos = end
	return true


static func tick(day, index: int, dt: float) -> void:
	if dt <= 0.0:
		return
	var c: Dictionary = day.map[index]
	for bow in c.bows:
		bow.p = maxf(0, bow.p - dt * 2.5)
		if not bow.p:
			bow.erase("mark")
	var visitors: Array = day.team.filter(func(h): return present(h, index))
	for plate in c.spikes:
		if plate.has("counter_volley"):
			_advance_counter(c, plate, dt)
		if plate.has("sequence"):
			_advance(day, c, plate, dt)
		elif plate.has("waiting"):
			_check_pair(day, index, plate, visitors, dt)
		elif plate.has("latched"):
			# Even a gate-only program should not restart on the same group.
			if not visitors.any(func(h): return Geometry2D.is_point_in_polygon(h.local_pos, plate.zone)):
				plate.erase("latched")
	if not c.gates and not c.arrows and not c.clouds and not c.aim_queue:
		return
	_gates(day, c, visitors, dt)
	if c.aim_queue:
		_launch(day, c, visitors)
	for i in range(c.arrows.size() - 1, -1, -1):
		if not _fly(day, c, index, c.arrows[i], visitors, dt):
			c.arrows.remove_at(i)
	for i in range(c.clouds.size() - 1, -1, -1):
		var cloud: Dictionary = c.clouds[i]
		if not cloud.vent.disarmed:
			for h in visitors:
				if not h.hp or h.i in cloud.reacted:
					continue
				if h.i not in cloud.vent.hits:
					day._trigger(h, index, cloud.vent, cloud.pos, cloud.radius)
					if h.i in cloud.vent.hits and h.push_time <= 0:
						cloud.reacted.append(h.i)
				# A shove can end in the cloud. Someone who already stepped
				# on this vent may also want cover, without another payout.
				elif h.push_time <= 0 and ((h.local_pos - cloud.pos) * Nav.GROUND).length() <= cloud.radius and Nav.clear(c, h.local_pos, cloud.pos):
					cloud.reacted.append(h.i)
					Escape.react(day, h, index, "poison", cloud.pos)
		cloud.timer -= dt
		if cloud.timer <= 0.000001 or cloud.vent.disarmed:
			cloud.vent.erase("fumes")
			if cloud.vent.known:
				c.danger_rev += 1
			c.clouds.remove_at(i)
