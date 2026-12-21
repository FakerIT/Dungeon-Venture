extends SceneTree
## Run with --headless --path godot --script res://tests/combos.gd
## Optional -- --stress plays another 60 mixed, guarded layouts.
const G = preload("res://game.gd")
const Maze = preload("res://maze.gd")
const Nav = preload("res://room_nav.gd")
const Types = preload("res://trap_types.gd")
const STEP := 1.0 / 120.0
var failures := 0


func _initialize() -> void:
	seed(4242)
	_persistence()
	_plain_switch()
	_freeze()
	_poison()
	_mixed()
	_relay()
	_blocked()
	_shields()
	_scout()
	if "--stress" in OS.get_cmdline_user_args():
		_stress()
	print("Combination checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _room(wave := 5, level := 1) -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	s.round = wave
	s.stock.trap = 4
	s.levels.trap = level
	for i in range(5, 9):
		G.road(s, i, i + 1)
	_check(G.place(s, 6, "trap"), "Build trap hall")
	s.stock.forge = 1
	_check(G.place(s, 7, "forge"), "Install a forge past the traps")
	return s


func _put(s: Dictionary, key: String, u: int, v: int) -> void:
	_check(G.decorate(s, 6, key, Maze.project(Vector2(u,v))), "Set %s at %d,%d" % [key, u, v])


func _lane(s: Dictionary, blocked := false) -> void:
	# The decorative wall makes every visitor start at the threshold. A
	# second, optional wall crosses the push arrow, not the entrance lane.
	var walls := Maze.stroke(Vector2i(-1,-2),Vector2i(-1,-1)) if s.levels.trap == 1 else Maze.stroke(Vector2i(-1,-3), Vector2i(-1,-2))
	if blocked:
		walls.append_array(Maze.stroke(Vector2i(-2,0), Vector2i(-1,0)))
	_check(not G.set_walls(s, 6, walls), "Build hallway")


func _single(effect: String, wave := 5) -> Dictionary:
	var s := _room(wave)
	_put(s, "fixture", 0, -12)
	_lane(s)
	_check(G.configure_trap(s, 6, "fixture", effect, 3), "Configure " + effect)
	return s


func _bend(wave := 5, blocked := false) -> Dictionary:
	# First pad sends the leader across the room. The second turns him
	# ninety degrees, toward spikes that no ordinary walking lane crosses.
	var s := _room(wave, 8)
	_put(s, "fixture", -34, -14)
	_put(s, "trap", -34, 36)
	_put(s, "trap", 16, 36)
	_lane(s, blocked)
	_check(G.configure_trap(s, 6, "fixture", "push", 3), "First launcher")
	_check(G.configure_trap(s, 6, "item:0", "push", 1), "Second launcher")
	return s


func _contact(s: Dictionary) -> G.Day:
	var day := G.Day.new(s)
	while not day.is_done() and day.time < 7 and day.map[6].hits.is_empty():
		day.tick(STEP)
	_check(day.map[6].hits == [0], "Leader steps on the first trap")
	return day


func _finish(day: G.Day) -> void:
	while not day.is_done() and day.time < 60:
		day.tick(STEP)
	_check(day.is_done() and day.map.all(func(c): return c.fighters.is_empty() and c.user < 0), "No stuck visitors or reservations")


func _persistence() -> void:
	var s := _bend()
	var original := s.duplicate(true)
	_check(not G.configure_trap(s, 6, "item:0", "push", 8) and not G.configure_trap(s, 6, "fixture", "fire"), "Reject invalid controls")
	_check(not G.configure_trap(s, 7, "fixture", "ice") and s == original, "A forge cannot be configured as a trap")
	_put(s, "item:0", -36, 36)
	_check(G.configure_trap(s, 6, "item:1", "poison"), "Switch an existing trap")
	_check(s.stock.trap == 1, "Changing mechanisms spends no extra cards")
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s, "Save and restore mixed traps")
	if not copy:
		return
	var plates: Array = G.Day.new(copy).map[6].spikes
	_check(plates[0].dir == 3 and plates[1].dir == 1 and plates[2].effect == "poison", "Turning and dragging retain configuration")
	for bad in [-1, 8, 1.5, "1", null]:
		var corrupt := copy.duplicate(true)
		corrupt.cells[6].layout.items[0].dir = bad
		_check(not G.restore(corrupt), "Reject invalid saved direction")
	var broken := copy.duplicate(true)
	broken.cells[6].layout.effect = "unknown"
	_check(not G.restore(broken), "Reject unknown mechanisms")
	_check(G.remove_decor(copy, 6, "item:0") and copy.stock.trap == 2, "Refund a rotated launcher once")
	_check(G.take(copy, 6) and copy.stock.trap == 4, "Taking the room returns every remaining card")
	var plain := _room()
	_check(G.configure_trap(plain, 6, "fixture", "ice") and G.configure_trap(plain, 6, "fixture", "spike"), "Revert mechanism")
	_check(not plain.cells[6].has("layout") and G.Day.new(plain).map[6].spikes[0].effect == "spike", "Unmodified legacy rooms still use spikes")
	plain.stock.slime = 1
	_check(G.place(plain, 6, "slime"), "Guard the default plate")
	var origin: Vector2 = G.Day.new(plain).map[6].spikes[0].pos
	_check(G.configure_trap(plain, 6, "fixture", "push", 5) and G.Day.new(plain).map[6].spikes[0].pos == origin, "A rotation preserves the guarded fixture's position")


func _plain_switch() -> void:
	# A mechanism-only edit must preserve the original approach from the
	# bridge. Check all bearings, including those clipped by the outer walls.
	var s := _room()
	for effect in ["ice", "poison", "push", "spike"]:
		for dir in (8 if effect == "push" else 1):
			_check(G.configure_trap(s, 6, "fixture", effect, dir), "Configure unmodified trap room")
			var day := _contact(s)
			var h := day.team[0]
			var c: Dictionary = day.map[6]
			_check(h.at == 6 and h.from == 5 and c.spikes[0].effect == effect, "Visitor activates the central mechanism on arrival")
			if effect == "push":
				var target := Types.endpoint(c, c.spikes[0].pos, dir)
				var last: Vector2 = h.local_pos
				var frames := 0
				var smooth := true
				while h.push_time > 0 and frames < 120:
					day.tick(STEP)
					var distance: float = ((h.local_pos - last) * Nav.GROUND).length()
					smooth = smooth and distance <= Types.PUSH_SPEED * STEP + 0.01 and Nav.clear(c, last, h.local_pos)
					last = h.local_pos
					frames += 1
				_check(smooth and frames > 1 and last.distance_to(target) < 0.1, "Airborne visitor lands on the preview marker, bearing %d" % dir)
				for i in 5:
					day.tick(STEP)
				_check(((h.local_pos - target) * Nav.GROUND).length() < 6, "No snap back to the original landing point")
			_finish(day)


func _freeze() -> void:
	var day := _contact(_single("ice"))
	var h := day.team[0]
	_check(is_equal_approx(h.frost, 3.0) and h.hp == h.max, "Ice starts a three-second slow without damage")
	var start: Vector2 = h.local_pos
	for i in 48:
		day.tick(STEP)
	var distance: float = ((h.local_pos - start) * Nav.GROUND).length()
	_check(absf(distance - 121 * 0.4 * 0.45) < 0.7, "The leader actually moves at 45% speed")
	_finish(day)
	_check(h.frost == 0 and day.map[6].hits == [0], "Slow expires and companions avoid the marked plate")


func _poison() -> void:
	var day := _contact(_single("poison"))
	var h := day.team[0]
	var start := day.time
	_check(h.hp == h.max and h.poison > 0, "Poison applies before its first tick")
	var ticks := 0
	var punctual := true
	while day.time - start < 4.5:
		day.tick(STEP)
		if h.hp != h.max - ticks:
			ticks += 1
			punctual = punctual and h.hp == h.max - ticks and absf(day.time - start - ticks) < 2 * STEP
	_check(punctual and ticks == 4 and h.poison == 0, "Poison deals one damage each second for four seconds, including after changing rooms")
	_finish(day)
	_check(h.hp == h.max - 4, "No fifth tick")
	for hp in [1, 4]:
		day = _contact(_single("poison"))
		day.team[0].hp = hp
		if hp == 4:
			for i in 460:
				day.tick(STEP)
			_check(day.map[7].user == 0, "The final poison tick is due while the leader owns the forge")
		_finish(day)
		_check(day.team[0].hp == 0 and day.team[2].hp > 0 and day.team[2].log.any(func(line): return line.contains("锻造")), "A poison death does not lock out the next customer")
		if hp == 1:
			_check(day.team[0].get("fall_fraction", 0.0) > 0 and day.team[0].fall_fraction < 1, "Bridge death remains at its crossing point")


func _mixed() -> void:
	var s := _bend()
	_put(s, "item:0", -34, 16)
	_put(s, "item:1", -34, 46)
	_check(G.configure_trap(s, 6, "item:0", "poison") and G.configure_trap(s, 6, "item:1", "ice"), "Two pressure plates on one push")
	var day := _contact(s)
	var h := day.team[0]
	for i in 80:
		day.tick(STEP)
	_check(h.poison > 0 and h.frost > 0 and h.hp == h.max, "Mid-flight poison and ice can coexist")
	_finish(day)
	_check(h.hp == h.max - Types.poison_damage(8), "The upgraded poison pays out damage over its full lifetime")
	var pair := _single("poison")
	_put(pair, "fixture", -12, -12)
	_put(pair, "trap", 20, -12)
	_check(G.configure_trap(pair, 6, "item:0", "poison"), "Two poison plates on the same lane")
	day = _contact(pair)
	_finish(day)
	_check(day.map[6].spikes.all(func(p): return p.hits == [0]) and day.team[0].hp == day.team[0].max - 4, "A second poison trap refreshes the effect without double ticks")


func _relay() -> void:
	var s := _bend()
	var day := _contact(s)
	var c: Dictionary = day.map[6]
	var h := day.team[0]
	var start := day.time
	var last: Vector2 = h.local_pos
	var smooth := true
	var turned := false
	for i in 120:
		day.tick(STEP)
		var step: Vector2 = (h.local_pos - last) * Nav.GROUND
		smooth = smooth and step.length() <= Types.PUSH_SPEED * STEP + 0.5 and Nav.clear(c, last, h.local_pos)
		last = h.local_pos
		if 0 in c.spikes[1].hits:
			turned = true
		if 0 in c.spikes[2].hits:
			break
	_check(smooth and turned and day.time - start < 1.0, "A continuous push reaches the second pad and changes direction")
	_check(c.spikes.all(func(p): return p.hits == [0]), "The leader triggers the off-route spikes and companions avoid the chain")
	_check(h.hp == h.max - G.stats("trap", 8).atk and day.gold == 3 * G.stats("trap", 8).gold, "One reward for each actual trigger, spike damage only")
	_finish(day)
	_check(c.spikes.all(func(p): return p.hits.count(0) == 1), "No repeated hits when walking back")
	_check(G.configure_trap(s, 6, "item:0", "push", 7), "Turn the second launcher back toward the first")
	day = _contact(s)
	_finish(day)
	c = day.map[6]
	_check(c.hits == [0] and c.spikes[1].hits == [0] and not c.spikes[2].hits, "Opposing launchers cannot loop or trigger unrelated spikes")


func _blocked() -> void:
	var day := _contact(_bend(5, true))
	var c: Dictionary = day.map[6]
	var h := day.team[0]
	var stop := Types.endpoint(c, c.spikes[0].pos, 3)
	var nearest := INF
	var clear := true
	while h.push_time > 0 and day.time < 4:
		day.tick(STEP)
		nearest = minf(nearest, h.local_pos.distance_to(stop))
		clear = clear and Nav.clear(c, h.local_pos, h.local_pos) and Maze.uv(h.local_pos).y < 0
	_check(clear and nearest < 1.5 and Maze.uv(stop).y < 0, "The editor's projected stop matches actual collision with a thin wall")
	_finish(day)
	_check(not c.spikes[1].hits and not c.spikes[2].hits and h.hp == h.max, "The wall breaks the chain")


func _shields() -> void:
	for effect in ["ice", "poison", "push"]:
		var day := _contact(_single(effect, 4))
		var h := day.team[0]
		_check(not h.shield and h.frost == 0 and h.poison == 0 and h.push_time == 0 and day.gold == 0, "Shield absorbs the full " + effect + " effect")
		_finish(day)
		_check(h.hp == h.max, "No delayed damage after blocking " + effect)


func _scout() -> void:
	var s := _bend(6)
	_check(G.configure_trap(s, 6, "item:0", "ice") and G.configure_trap(s, 6, "item:1", "poison"), "Set a mixed room")
	var day := G.Day.new(s)
	_finish(day)
	_check(day.map[6].spikes.all(func(p): return p.disarmed and not p.hits), "A rogue can detect and disarm each new mechanism")
	_check(G.settle(s, day) and G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Mixed-trap report round-trip")
	_check(not G.configure_trap(s, 6, "fixture", "ice") and G.advance(s), "Report is immutable, then a new expedition can start")
	var fresh := G.Day.new(s)
	_check(fresh.map[6].spikes.all(func(p): return not p.known and not p.disarmed and not p.hits), "Next round re-arms every plate")
	_check(fresh.team.all(func(h): return h.frost == 0 and h.poison == 0 and h.push_time == 0), "No status persists into the next party")


func _stress() -> void:
	seed(7504)
	var count := 0
	var launches := 0
	for i in 60:
		var s := _bend(5 + i % 7, i % 3 == 0)
		s.stock.trap = 5
		s.stock.slime = 1
		_check(G.place(s, 6, "slime"), "Guard the room")
		for j in range(2, G.Layout.LIMIT):
			for attempt in 35:
				var p := Maze.project(Vector2(randi_range(-58,58), randi_range(-90,90)))
				if G.decorate(s, 6, "trap", p):
					var key := "item:%d" % (s.cells[6].layout.items.size() - 1)
					_check(G.configure_trap(s, 6, key, ["push", "poison", "ice", "spike"][(i+j)%4], randi_range(0,7)), "Set mixed trigger")
					break
		var day := G.Day.new(s)
		var c: Dictionary = day.map[6]
		count += c.spikes.size()
		var in_flight := {}
		var clear := true
		while not day.is_done() and day.time < 60:
			day.tick(STEP)
			for h in day.team:
				if in_flight.has(h.i):
					var last: Vector2 = in_flight[h.i]
					var d: float = ((h.local_pos - last) * Nav.GROUND).length()
					clear = clear and d <= Types.PUSH_SPEED * STEP + 1.2 and Nav.clear(c, last, h.local_pos)
				elif h.push_time > 0:
					launches += 1
				if h.push_time > 0:
					in_flight[h.i] = h.local_pos
				else:
					in_flight.erase(h.i)
		_check(clear, "No launcher jumps or passes through a wall in room %d" % i)
		_finish(day)
		for plate in c.spikes:
			_check(plate.worker == -1 and plate.hits.all(func(id): return plate.hits.count(id) == 1), "Each trap fires at most once per hero and releases its worker")
	_check(launches > 0, "Generated layouts launched visitors")
	print("Mixed stress test 60 rooms, ", count, " mechanisms, ", launches, " launches")
