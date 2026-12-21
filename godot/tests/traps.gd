extends SceneTree
## Run with --headless --path godot --script res://tests/traps.gd.
## Append -- --stress to run a further 60 generated mazes.
const G = preload("res://game.gd")
const Maze = preload("res://maze.gd")
const Nav = preload("res://room_nav.gd")
const STEP := 1.0 / 120.0
var failures := 0


func _initialize() -> void:
	seed(393)
	_warning()
	_no_bypass()
	_disarm()
	_sight()
	_plain_room()
	_interrupted()
	_gauntlet()
	if "--stress" in OS.get_cmdline_user_args():
		_stress()
	print("Trap checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _room(wave: int) -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	s.round = wave
	s.levels.trap = 8
	s.stock.trap = 2
	G.move(s, 5, 6)
	G.move(s, 9, 8)
	G.road(s, 6, 7)
	G.road(s, 7, 8)
	_check(G.place(s, 7, "trap"), "Build spike room")
	return s


func _hall(wave: int, narrow := false, column := -1) -> Dictionary:
	var s := _room(wave)
	_check(G.decorate(s, 7, "fixture", Maze.project(Vector2(column * Maze.STEP, 0))), "Center the plate")
	var walls := Maze.stroke(Vector2i(column, -5), Vector2i(column, -1))
	if narrow:
		# Two wall ends leave a 32-unit aisle after accounting for clearance.
		# The pressure plate spans 32.53 units in these floor coordinates.
		walls.append_array(Maze.stroke(Vector2i(column, 1), Vector2i(column, 5)))
	_check(not G.set_walls(s, 7, walls), "Build the crossing")
	return s


func _hidden() -> Dictionary:
	var s := _hall(6)
	_check(G.decorate(s, 7, "fixture", Maze.project(Vector2(0, 84))), "Move first plate aside")
	_check(G.decorate(s, 7, "trap", Maze.project(Vector2(-2, -6))), "Set a hidden plate")
	_check(not G.set_walls(s, 7, Maze.stroke(Vector2i(-1, -5), Vector2i(-1, 0))), "Hide the plate behind a corner")
	return s


func _in_hall(h: Dictionary) -> bool:
	if h.phase != "walk":
		return h.at == 7
	return (h.at == 7 and h.p >= h.in_start) or (h.from == 7 and h.p <= h.out_end)


func _distance(h: Dictionary, plate: Dictionary) -> float:
	return ((h.local_pos - plate.pos) * Nav.GROUND).length()


func _warning() -> void:
	# All three straight lanes intersect this plate. Both followers are
	# already walking towards it when the first visitor steps on it.
	var s := _hall(5)
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var plate: Dictionary = c.spikes[0]
	var passing := {}
	var clear := true
	while not day.is_done() and day.time < 20:
		day.tick(STEP)
		if not plate.known:
			continue
		for i in [1, 2]:
			var h := day.team[i]
			if not _in_hall(h):
				continue
			clear = clear and _distance(h, plate) > G.PLATE_RADIUS and Nav.clear(c, h.local_pos, h.local_pos)
			var uv := Maze.uv(h.local_pos)
			if absf(uv.x + 24) < 1 and uv.y > 16:
				passing[i] = true
	_check(day.is_done() and c.danger_rev == 1 and plate.known and not plate.disarmed, "A shared warning leaves the trap armed")
	_check(plate.hits == [0] and c.hits == [0], "Only the leader steps on the plate")
	_check(clear and passing.size() == 2, "Both followers physically curve around the raised spikes")
	var stats := G.stats("trap", s.levels.trap)
	_check(day.team[0].hp == day.team[0].max - stats.atk, "The first hit still hurts")
	_check(day.gold == 20 + stats.gold, "Charge for one actual hit only")


func _no_bypass() -> void:
	var s := _hall(5, true)
	var day := G.Day.new(s)
	while not day.is_done() and day.time < 20:
		day.tick(STEP)
	var plate: Dictionary = day.map[7].spikes[0]
	_check(day.is_done() and plate.hits == [0, 1, 2], "A narrow crossing allows no safe route but never stalls")
	_check(day.gold == 20 + 3 * G.stats("trap", s.levels.trap).gold, "One toll per visitor at a mandatory plate")


func _disarm() -> void:
	var s := _hall(6, true)
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var plate: Dictionary = c.spikes[0]
	var scout := day.team[0]
	var found := false
	var working := 0
	var waited := false
	var within_reach := true
	while not day.is_done() and day.time < 20:
		day.tick(STEP)
		var distance := _distance(scout, plate)
		if plate.known and not found:
			found = true
			_check(_in_hall(scout) and distance > G.PLATE_RADIUS and not plate.disarmed, "Scout detects the trap before stepping on it")
		if plate.work > 0 and plate.work < 1:
			working += 1
			within_reach = within_reach and plate.worker == scout.i and scout.disarming and distance > G.PLATE_RADIUS and distance < 40
			waited = waited or day.team.any(func(h): return h.wait_trap)
	_check(day.is_done() and found and working > 1 and within_reach, "Rogue approaches and works beside the plate over time")
	_check(waited and plate.worker == -1 and c.danger_rev == 2 and plate.disarmed, "Teammates wait in a choke point, then pass")
	_check(plate.hits.is_empty() and day.gold == 25 and day.team.all(func(h): return h.hp == h.max), "No hits or tolls on a disabled plate")
	_check(G.settle(s, day) and G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Room layout and report survive a save round-trip")
	_check(G.advance(s), "Advance after the disarm")
	var tomorrow := G.Day.new(s)
	var reset: Dictionary = tomorrow.map[7].spikes[0]
	_check(not reset.known and not reset.disarmed and reset.worker == -1 and reset.work == 0 and reset.hits.is_empty(), "Knowledge and disarming last one expedition")
	while not tomorrow.is_done() and tomorrow.time < 20:
		tomorrow.tick(STEP)
	_check(tomorrow.is_done() and reset.hits.size() == 4 and plate.hits.is_empty(), "The next team encounters armed spikes again")
	_check(tomorrow.gold == 25 + 2 * G.stats("trap", s.levels.trap).gold, "No toll on the paladin's shield or ranger's dodge")


func _sight() -> void:
	var day := G.Day.new(_hidden())
	var c: Dictionary = day.map[7]
	var plate: Dictionary = c.pieces[0]
	var scout := day.team[0]
	var hidden := false
	var revealed := false
	while not day.is_done() and day.time < 20:
		day.tick(STEP)
		if not _in_hall(scout) or revealed:
			continue
		var visible := Nav.clear(c, scout.local_pos, plate.pos)
		if not visible and _distance(scout, plate) < 45:
			hidden = true
		if plate.known:
			revealed = true
			_check(visible, "Walls conceal a trap even within scouting range")
	_check(day.is_done() and hidden and revealed and plate.disarmed and plate.hits.is_empty(), "Scout rounds the corner and disables the extra plate")
	_check(not c.spikes[0].known and c.spikes[1].disarmed, "Discovering one plate does not reveal another")


func _plain_room() -> void:
	for wave in [5, 6]:
		var s := _room(wave)
		var day := G.Day.new(s)
		while not day.is_done() and day.time < 20:
			day.tick(STEP)
		var plate: Dictionary = day.map[7].spikes[0]
		_check(day.is_done() and plate.hits == ([0] if wave == 5 else []), "Default rooms support warnings and scouting")
		_check(plate.disarmed == (wave == 6), "Only a rogue can disarm the default plate")


func _interrupted() -> void:
	# Put the crossing after the entrance so the scout joins the fight first.
	var s := _hall(6, true, 1)
	s.stock.slime = 1
	_check(G.place(s, 7, "slime"), "Add an ambusher")
	_check(G.decorate(s, 7, "guard:0", Maze.project(Vector2(60, 64))), "Guard the far corner")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var plate: Dictionary = c.spikes[0]
	var scout := day.team[0]
	var interrupted := false
	while not day.is_done() and day.time < 30:
		day.tick(STEP)
		if not interrupted and scout.phase == "combat" and plate.work > 0 and plate.work < 1:
			# Inject a fatal blow during the work animation.
			interrupted = true
			scout.hp = 1
			day._mob_hit(scout, c.mobs[0])
	_check(interrupted and not scout.hp and not plate.disarmed and plate.worker == -1, "A fallen rogue releases the armed plate")
	_check(day.is_done() and c.cleared and not plate.hits.is_empty(), "The remaining team resumes its search")


func _gauntlet() -> void:
	# No bypass for the first plate. A second, avoidable one is exposed
	# while someone at the back is still in the first plate's footprint.
	for wave in [5, 6, 7, 10]:
		var s := _hall(wave, true)
		_check(G.decorate(s, 7, "trap", Maze.project(Vector2(24, 0))), "Lay another trap")
		var day := G.Day.new(s)
		var c: Dictionary = day.map[7]
		while not day.is_done() and day.time < 30:
			day.tick(STEP)
		_check(day.is_done(), "Finish double trap room")
		if wave in [5, 7]:
			_check(c.hits.size() == day.team.size(), "The whole team crosses the mandatory plate")
			_check(c.pieces[0].hits == [0], "Replan after clearing a mandatory hazard, round %d" % wave)
		else:
			_check(c.spikes.all(func(p): return p.disarmed), "Disarm both plates, even when alerted by a teammate")
			if wave == 6:
				_check(c.hits.is_empty() and c.pieces[0].hits.is_empty(), "Lead scout protects the group twice")
			else:
				_check(c.hits == [0], "Rogue can disable an already triggered plate")


func _stress() -> void:
	seed(17347)
	var count := 0
	for index in 60:
		var s := _room(5 + index % 7)
		s.stock.trap = 6
		if index % 2:
			s.stock.chest = 1
			s.levels.chest = 8
			_check(G.place(s, 7, "chest"), "Change room to treasury")
		if index % 3:
			s.stock.slime = 1
			_check(G.place(s, 7, "slime"), "Add a guard")
			_check(G.decorate(s, 7, "guard:0", Maze.project(Vector2(64, 34))), "Assign guard post")
		var walls := Maze.stroke(Vector2i(-2, -5), Vector2i(-2, randi_range(-2, 2)))
		walls.append_array(Maze.stroke(Vector2i(2, 5), Vector2i(2, randi_range(-2, 2))))
		_check(not G.set_walls(s, 7, walls), "Random wall")
		for _plate in G.Layout.LIMIT:
			for attempt in 16:
				var pos := Maze.project(Vector2(randi_range(-60, 60), randi_range(-84, 84)))
				if G.decorate(s, 7, "trap", pos):
					break
		var day := G.Day.new(s)
		var c: Dictionary = day.map[7]
		count += c.spikes.size()
		var last := {}
		var jump := 0.0
		var clear := true
		while not day.is_done() and day.time < 60:
			day.tick(STEP)
			for h in day.team:
				if not _in_hall(h):
					last.erase(h.i)
					continue
				if last.has(h.i):
					var d: float = ((h.local_pos - last[h.i]) * Nav.GROUND).length()
					jump = maxf(jump, d)
				clear = clear and Nav.clear(c, h.local_pos, h.local_pos)
				last[h.i] = h.local_pos
		var released: bool = c.spikes.all(func(p): return p.worker == -1)
		_check(day.is_done() and jump < 3.5 and clear and released,
			"Stress #%d done=%s jump=%.2f clear=%s released=%s" % [index, day.is_done(), jump, clear, released])
	print("Stress test 60 rooms, ", count, " pressure plates")
