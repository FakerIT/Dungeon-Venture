extends RefCounted
## Temporary conditions live on visitors, so changing rooms or entering
## combat does not erase a slow or restart the poison clock.
const Types = preload("res://trap_types.gd")
const Nav = preload("res://room_nav.gd")


static func clear(h: Dictionary) -> void:
	h.frost = 0.0
	h.poison = 0.0
	h.push_time = 0.0


static func apply(day, h: Dictionary, index: int, plate: Dictionary, stats: Dictionary) -> void:
	var kind: String = plate.effect
	var name: String = Types.NAMES[kind]
	var relay: bool = h.push_time > 0.0
	var level: int = day.initial.levels.trap
	day.sound.emit("trap" if kind == "spike" else kind)
	# Resolve shields before installing any timed condition or displacement.
	day._hurt(h, kind, stats.atk if kind == "spike" else 0, name)
	if h.blocked:
		return
	if relay:
		day._log(h, "推板连锁 · " + name)
		day._effect(h, "", "hero", "连锁！", Color("#ffda70"), 0.66)
	match kind:
		"ice":
			h.frost = Types.frost_seconds(level)
			day._log(h, "冰冻减速 %.1f 秒" % h.frost)
			day._effect(h, "", "hero", "减速 %d%%" % roundi((1.0 - Types.FROST_SPEED) * 100), Color("#8ceaff"))
		"poison":
			# Refresh the duration, keeping the next scheduled tick. Walking
			# through a second cloud cannot postpone or double a damage tick.
			if h.poison <= 0:
				h.toxin_clock = 0.0
			h.poison = float(Types.POISON_SECONDS)
			h.toxin_tick = 0
			day._log(h, "吸入毒雾")
			day._effect(h, "", "hero", "中毒", Color("#c7ff7d"))
		"push":
			if not relay:
				day._log(h, "触发推板")
			_launch(h, day.map[index], index, plate)
	if stats.gold:
		day._pay(h, stats.gold, "命中" + name)


static func _launch(h: Dictionary, c: Dictionary, index: int, plate: Dictionary) -> void:
	# Crossing the pressure rim seats the feet on the pad. Launch from its
	# centre to match the editor arrow even for an oblique approach.
	var end := Types.endpoint(c, plate.pos, plate.dir)
	h.push_path = PackedVector2Array([h.local_pos, plate.pos, end])
	h.push_dir = Types.direction(plate.dir)
	h.push_room = index
	h.push_span = maxf(0.01, Nav.length(h.push_path) / Types.PUSH_SPEED)
	h.push_time = h.push_span
	h.erase("evade")
	h.pose = "hurt"
	h.pose_p = 0.0
	h.avoiding = false
	h.wait_trap = false
	h.offset = 0.0
	h.facing = -1 if h.push_dir.x > 0 else 1
	h.erase("_via")
	h.erase("_detour")
	if h.phase == "combat":
		h.swing = 0.0
		h.erase("_search")
	elif h.phase == "walk":
		# Contact on the last frame of a floor leg still belongs to it.
		h.p = minf(h.p, (h.out_end if h.from == index else 1.0) - 0.00001)
		h.leg_rev = -1
	elif h.phase == "approach":
		h.approach_rev = -1


static func _move(day, h: Dictionary, dt: float) -> void:
	var remaining := maxf(0.0, h.push_time - dt)
	h.pose_p = 1.0 - remaining / h.push_span
	var next := Nav.sample(h.push_path, h.pose_p)
	var room: Dictionary = day.map[h.push_room]
	if room.gates and not Nav.clear(room, h.local_pos, next):
		# A gate may have closed after this impulse started.
		remaining = 0.0
	else:
		h.local_pos = next
	# Probe along the movement, not just at the predicted endpoint. A
	# second pad may replace this impulse with one in a different direction.
	var previous: PackedVector2Array = h.push_path
	day._plates(h, h.push_room)
	if not h.hp or h.push_path != previous:
		return
	h.push_time = remaining
	if remaining <= 0:
		h.pose_p = -1.0
		h.pose = "idle"
		if h.phase == "walk" and h.push_room == h.at:
			h.arrival = h.local_pos


static func _poison(day, h: Dictionary, dt: float) -> void:
	h.poison = maxf(0, h.poison - dt)
	h.toxin_clock += dt
	if h.toxin_clock >= 1.0 - 0.000001:
		h.toxin_clock = maxf(0, h.toxin_clock - 1.0)
		# Distribute integer damage across four ticks, including upgrades
		# whose total damage is not a multiple of four.
		var per_tick := float(Types.poison_damage(day.initial.levels.trap)) / Types.POISON_SECONDS
		var before := floori(per_tick * h.toxin_tick)
		h.toxin_tick += 1
		var amount := floori(per_tick * h.toxin_tick) - before
		day._hurt(h, "venom", amount, "中毒")
	if h.poison < 0.000001:
		h.poison = 0.0


static func tick(day, h: Dictionary, dt: float) -> bool:
	if h.frost > 0:
		h.frost = maxf(0, h.frost - dt)
	if h.poison > 0:
		_poison(day, h, dt)
		if not h.hp:
			day._fallen(h)
			return true
	if h.push_time > 0:
		_move(day, h, dt)
		return true
	return false
