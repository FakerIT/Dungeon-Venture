extends SceneTree
## Test movement in the expedition clock. No timeouts, shield bonuses or
## damage cancellation are granted by a sidestep.
const G = preload("res://game.gd")
const Lab = preload("res://tests/timeout_lab.gd")
const Nav = preload("res://room_nav.gd")
const TrapNav = preload("res://trap_nav.gd")
const Wires = preload("res://wires.gd")
const Escape = preload("res://trap_escape.gd")
const STEP := 1.0 / 120
var failures := 0


func _initialize():
	_split()
	_burst()
	_floor_hits()
	_after_push()
	_interrupt_loot()
	_cover()
	print("Escape checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, why: String):
	if not ok:
		failures += 1
		push_error(why)


func _split():
	var day := G.Day.new(Lab.split(_check))
	var c: Dictionary = day.map[7]
	var h := day.team[0]
	var last := Vector2.INF
	var reaction := Vector2.INF
	var outside := false
	var smooth := true
	var ticks := 0
	while not day.is_done() and day.time < 35:
		day.tick(STEP)
		if not Wires.present(h, 7):
			continue
		if h.has("evade") and h.evade.kind == "poison":
			reaction = h.evade.start
			ticks += 1
			_check(h.poison > 0 and not h.gate_wait and h.pose == "run", "Poisoned visitor actively moves")
		if last.is_finite() and reaction.is_finite():
			smooth = smooth and Nav.clear(c, last, h.local_pos) and ((h.local_pos - last) * Nav.GROUND).length() <= 1.1
		if c.clouds and c.gates[0].timer > 0 and reaction.is_finite():
			if ((h.local_pos - c.clouds[0].pos) * Nav.GROUND).length() > c.clouds[0].radius:
				outside = true
			_check(Nav.Maze.uv(h.local_pos).x < 41.0, "No escape through a closed shutter")
		last = h.local_pos
	_check(outside and smooth and ticks > 10, "Run out of the fumes while trapped, then resume from the new position")
	_check(c.spikes[1].hits == [0] and h.log.count("中毒 −1") == 4, "Stepping clear does not cure poison")
	_check(day.is_done() and h.log.count("开箱 +34 金") == 3 and not h.has("evade"), "All three chests opened exactly once")


func _burst():
	var s := Lab.split(_check)
	s.round = 5
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := day.team[0]
	# A stationary target waits for the far gate while a real volley flies.
	h.at = 7
	h.local_pos = c.spikes[0].pos
	h.loot_id = -1
	h.shield = false
	day._approach(h, c, h.local_pos)
	var to: Vector2 = h.local_pos
	var hit := Vector2.INF
	var line := Vector2.ZERO
	for j in 3:
		var before: int = c.arrows.size()
		Wires._fire(c, c.bows[0], to, 3)
		_check(c.arrows.size() == before + 1, "Bolt fired")
		line = c.arrows.back().dir * Nav.GROUND
		for i in (90 if j == 2 else 36):
			day.time += STEP
			Wires.tick(day, 7, STEP)
			if h.has("evade"):
				if not hit.is_finite():
					hit = h.local_pos
				Escape.tick(day, h, STEP)
	_check(h.hp == h.max - 3 and hit.is_finite(), "First bolt hits, the rest miss")
	_check(absf(line.cross((h.local_pos - hit) * Nav.GROUND)) > Wires.HIT_RADIUS, "The sidestep actually clears the firing line")


func _floor_hits():
	for kind in ["spike", "poison", "ice"]:
		var day := G.Day.new(Lab.split(_check))
		var h := day.team[0]
		var c: Dictionary = day.map[7]
		var p: Dictionary = c.spikes[0]
		p.effect = kind
		h.at = 7
		h.local_pos = p.pos
		day._approach(h, c, p.pos)
		h.gate_wait = true
		day._plates(h, 7)
		_check(h.has("evade") and h.evade.kind == kind, "React to " + kind)
		var ticks := 0
		while h.has("evade") and ticks < 150:
			ticks += 1
			var prev: Vector2 = h.local_pos
			day.tick(STEP)
			var max_step := 0.46 if kind == "ice" else 1.05
			_check(((h.local_pos - prev) * Nav.GROUND).length() < max_step and Nav.clear(c, prev, h.local_pos), "Respect slow and walls")
		_check(ticks < 150 and ((h.local_pos - p.pos) * Nav.GROUND).length() > TrapNav.RADIUS, "Get off " + kind)
		_check(p.hits == [0], "No second charge for same trap")


func _after_push():
	var day := G.Day.new(Lab.split(_check))
	var c: Dictionary = day.map[7]
	var h := day.team[0]
	h.at = 7
	var vent: Dictionary = c.spikes[1]
	h.local_pos = vent.pos
	day._approach(h, c, h.local_pos)
	var gas: Dictionary = c.spikes[0].devices[2]
	Wires._activate(day, c, gas, {})
	h.push_time = 0.2
	Wires.tick(day, 7, STEP)
	var paid := day.gold
	_check(h.poison > 0 and not h.has("evade"), "An impulse takes precedence")
	h.push_time = 0.0
	Wires.tick(day, 7, STEP)
	_check(h.has("evade") and h.evade.kind == "poison", "Find a way out after landing")
	h.erase("evade")
	Wires.tick(day, 7, STEP)
	_check(not h.has("evade"), "One reaction to this cloud")
	gas.timer = STEP
	Wires.tick(day, 7, STEP)
	_check(not vent.has("fumes"), "The extra danger radius expires")
	Wires._activate(day, c, gas, {})
	Wires.tick(day, 7, STEP)
	_check(h.has("evade") and day.gold == paid and vent.hits == [0], "Another cloud can prompt movement without double charging")


func _interrupt_loot():
	for progress in [0.3, 0.8]:
		var day := G.Day.new(Lab.split(_check))
		var h := day.team[0]
		while day.time < 7.0 and not (h.phase == "extra_chest" and h.p >= progress):
			day.tick(STEP)
		_check(h.phase == "extra_chest", "Reach an interactive prop")
		Escape.react(day, h, 7, "bow", h.local_pos, Vector2.RIGHT)
		_check(h.has("resume_service") and h.has("evade"), "Temporarily interrupt looting")
		while not day.is_done() and day.time < 35:
			day.tick(STEP)
		_check(day.is_done() and h.log.count("开箱 +34 金") == 3 and not h.has("resume_service"), "Resume without double loot or lost reservations")


func _cover():
	var c := {"half":Vector2(115,115), "walls":[], "blocks":[], "danger_rev":1, "spikes":[
		{"pos":Vector2.ZERO, "known":true, "disarmed":false, "fumes":72.0}]}
	var a := Vector2(-95, 15)
	var b := Vector2(95, 15)
	var path := TrapNav.detour(c, Nav.path(c, a, b))
	_check(path.size() > 2, "A known cloud diverts a later arrival before contact")
	for i in range(1, path.size()):
		_check(TrapNav.safe(c, path[i-1], path[i]), "Each detour segment clears the active cloud")
	c.spikes[0].erase("fumes")
	c.danger_rev += 1
	_check(TrapNav.detour(c, Nav.path(c, a, b)).is_empty(), "Resume the short path once the fumes disperse")
