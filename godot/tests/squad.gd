extends "res://tests/play.gd"
## Exercise the real controls and simulation without reading a player's save.
## Use -- --shots with a display to capture the melee from both directions.

const G = preload("res://game.gd")
const Motion = preload("res://room_motion.gd")
const SAVE := "res://.godot/squad-test.json"


func _shot(tag: String):
	if not shots:
		return
	game.u.hover = -1
	game._process(0)
	await _wait()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png("res://../checks/squad-" + tag + ".png") == OK, "Screenshot " + tag)


func _inventory():
	var s := G.fresh()
	_check(G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Original single-guard layout")
	var legacy := Ledger.read("res://tests/legacy-v4.json", true)
	_check(not legacy.is_empty() and G.foes(legacy.cells[7]) == ["slime"], "Import old web guard")
	for kind in G.TYPES:
		s.stock[kind] = 0
	s.stock.slime = 2
	s.stock.wolf = 1
	game.s = s
	game.load_state()
	await _wait()
	# Slot 7 starts with one slime. Append a duplicate and a different species.
	for kind in ["slime", "wolf"]:
		await _click(game.hud.cards[kind])
		await _click(_tile(7))
	var kinds := ["slime", "slime", "wolf"]
	_check(G.foes(s.cells[7]) == kinds and s.stock.slime == 1 and s.stock.wolf == 0, "Stack cards")
	var full := s.duplicate(true)
	await _click(game.hud.cards.slime)
	await _click(_tile(7))
	_check(s == full, "Full room keeps its occupants and the extra card")
	game.cancel()
	await _wait()
	await _click(game.hud.tools.take)
	await _click(_tile(7))
	_check(G.foes(s.cells[7]) == ["slime", "slime"] and s.stock.wolf == 1, "Take last guard")
	await _click(game.hud.tools.undo)
	_check(game.s == full, "Undo restores the stack")
	_check(Ledger.write(game.s, SAVE) and Ledger.read(SAVE) == full, "Stack survives save/load")
	_check(G.move(full, 7, 2) and G.foes(full.cells[2]) == kinds, "Move all guards")
	G.empty(full)
	_check(full.stock.slime == 3 and full.stock.wolf == 1, "Clear refunds each copy")
	for invalid in [["bat", "imp", "wolf"], ["exit"], "wolf"]:
		var bad: Dictionary = game.s.duplicate(true)
		bad.cells[7].extras = invalid
		_check(G.restore(bad).is_empty(), "Reject invalid extra guards")


func _routes():
	var s := G.fresh()
	G.empty(s)
	for path in [[5, 6, 1, 2, 3, 8, 9], [5, 6, 11, 12, 13, 8, 9]]:
		for i in range(1, path.size()):
			G.road(s, path[i - 1], path[i])
	s.stock.slime = 2
	s.stock.wolf = 1
	G.place(s, 2, "slime")
	G.place(s, 12, "wolf")
	_check(2 in G.routes(s)[0], "Knight prefers slime on equal routes")
	G.place(s, 2, "slime")
	_check(12 in G.routes(s)[0], "Two slimes are more dangerous than one wolf")
	s.round = 5
	_check(2 in G.routes(s)[0], "Berserker counts both slimes")


func _fork(round_no: int, reverse: bool):
	# Branches return from opposite doorways before the final shared facilities.
	var s := G.fresh()
	G.empty(s)
	s.round = round_no
	if reverse:
		G.move(s, 5, 9)
	var a := 9 if reverse else 5
	var b := 5 if reverse else 9
	var direction := -1 if reverse else 1
	var fork := a + direction
	var last := b - direction
	for side in [-5, 5]:
		var path := [a, fork, fork + side, 7 + side, 7, last, b]
		for i in range(1, path.size()):
			G.road(s, path[i - 1], path[i])
	# Paladins and mages differ in their preferred route; both rooms take 1.4s.
	s.stock.spring = 2
	s.stock.shrine = 2
	G.place(s, fork - 5, "shrine")
	G.place(s, fork + 5, "spring")
	G.place(s, 7, "spring")
	G.place(s, last, "shrine")
	var day := G.Day.new(s)
	var peak := {7: 0, last: 0, b: 0}
	var doors := {}
	var stacked := {}
	while day.time < 60 and not day.is_done():
		day.tick(game.STEP)
		var here := {}
		for h in day.team:
			if h.done or not peak.has(h.at) or h.phase != day.map[h.at].room:
				continue
			if h.at == 7:
				doors[h.from] = true
			if not here.has(h.at):
				here[h.at] = []
			for point in here[h.at]:
				if h.local_pos.distance_to(point) < 10:
					stacked[h.phase] = true
			here[h.at].append(h.local_pos)
			peak[h.at] = maxi(peak[h.at], here[h.at].size())
	var scenario := "round %d from %d" % [round_no, a]
	_check(day.is_done() and doors.size() == 2, "Four visitors rejoin from two doors, " + scenario)
	_check(peak.values().all(func(n): return n >= 2), "Concurrent spring, shrine and exit, " + scenario)
	_check(stacked.is_empty(), "Overlapping visitors in %s, %s" % [stacked.keys(), scenario])


func _retarget():
	# After the knight goes down the remaining four actors can end up in a
	# square, each facing a target across the diagonal. They must keep fighting.
	var s := G.fresh()
	G.empty(s)
	s.round = 3
	G.move(s, 5, 2)
	G.move(s, 9, 12)
	G.road(s, 2, 7)
	G.road(s, 7, 12)
	s.levels.slime = 5
	s.levels.forge = 7
	for k in ["slime", "slime", "forge"]:
		s.stock[k] += 1
		G.place(s, 7, k)
	var day := G.Day.new(s)
	while not day.is_done() and day.time < 40:
		day.tick(game.STEP)
	_check(day.is_done(), "Two surviving heroes can break a diagonal standoff")


func _start(round_no: int, guards: Array, reverse := false, level := 1):
	var s := G.fresh()
	G.empty(s)
	s.round = round_no
	if reverse:
		G.move(s, 5, 9)
	for i in range(5, 9):
		G.road(s, i, i + 1)
	var room := 8 if reverse else 6
	for kind in guards + ["chest"]:
		s.stock[kind] += 1
		_check(G.place(s, room, kind), "Place " + kind)
		if kind in G.FOES:
			s.levels[kind] = level
	s.stock.forge += 1
	_check(G.place(s, 7, "forge"), "Place the shared forge")
	game.s = s
	game.load_state()
	await _wait()
	var mobs: Array = game.day.map[room].mobs
	_check(mobs.map(func(m): return m.kind) == guards, "One actor per card")
	var start := mobs.map(func(m): return m.guard.pos)
	for frame in 20:
		game._process(0.1)
	var positions := mobs.map(func(m): return m.guard.pos)
	for i in mobs.size():
		_check(positions[i] != start[i], "Independent patrol " + str(i))
		var center: Vector2 = positions[i] + Vector2(0, mobs[i].guard.lift - 15)
		var screen: Vector2 = game.board.screen(room) + center * game.board._scale
		_check(game.board.pick(screen) == room and game.board.upgrade_kind(room, screen) == mobs[i].kind,
			"Select individual moving guard " + str(i))
	if round_no == 6:
		await _shot("patrol")
	await _click(game.hud.go)
	_check(game.u.mode == "play", "Start expedition")
	_check(game.day.map[room].mobs.map(func(m): return m.guard.pos) == positions, "No reset at opening")


func _pause(mobs: Array):
	var now: float = game.day.time
	var heroes: Array = game.day.team.map(func(h): return h.local_pos)
	var guards := mobs.map(func(m): return m.guard.pos)
	await _click(game.hud.pause)
	game._process(0.1)
	_check(game.paused and game.day.time == now, "Pause the melee")
	_check(game.day.team.map(func(h): return h.local_pos) == heroes, "Pause heroes")
	_check(mobs.map(func(m): return m.guard.pos) == guards, "Pause guards")
	await _click(game.hud.pause)


func _combat(room: int, tag: String):
	var c: Dictionary = game.day.map[room]
	var team: Array = game.day.team
	var entry := {}
	var targets := {}
	var moving := {}
	var guards := {}
	var together := false
	var attack := false
	var cast := false
	var split := false
	var on_floor := true
	while game.day.time < 60 and not game.day.is_done():
		game.day.tick(game.STEP)
		var active := 0
		var selected := {}
		var striking := false
		for h in team:
			if h.at != room or h.phase != "combat":
				continue
			active += 1
			if h.i not in entry:
				entry[h.i] = h.local_pos
			if h.local_pos.distance_to(entry[h.i]) > 4:
				moving[h.i] = true
			on_floor = on_floor and h.local_pos.distance_to(Motion.inside(c, h.local_pos)) < 1
			if h.target_id >= 0:
				selected[h.target_id] = true
			striking = striking or h.pose == "attack"
			if not cast and h.kind == "mage" and h.pose == "attack" and h.pose_p >= 0.33 and h.pose_p < 0.44:
				cast = true
				await _shot("spell")
		for i in c.mobs.size():
			var m: Dictionary = c.mobs[i]
			on_floor = on_floor and m.guard.pos.distance_to(Motion.inside(c, m.guard.pos)) < 1
			if m.target >= 0:
				targets[m.target] = true
				guards[i] = true
		split = split or selected.size() > 1
		if active == team.size() and not together:
			together = true
			_check(not c.open and game.day.gold == 0, "Guarded treasure remains locked")
			if team.size() == 4:
				await _shot("overview")
			game.board.focus(room)
			game.u.zoom = 2.7
			await _shot(tag + "-entry")
			await _pause(c.mobs)
		if together and not attack and striking:
			attack = true
			await _shot(tag + "-battle")
		if together and active == 0:
			break
	_check(together, "All visitors in combat together " + tag)
	_check(on_floor, "Movement stays on the walkable diamond " + tag)
	_check(guards.size() == c.mobs.size(), "All guards engage " + tag)
	if team.size() == 4:
		_check(split and targets.size() > 1, "Both sides can engage several opponents")
		_check(moving.size() >= 2, "Several heroes reposition on the floor")
		_check(attack, "Visitors strike back")


func _finish(gold: int):
	while not game.day.is_done() and game.day.time < 90:
		game.day.tick(game.STEP)
	_check(game.day.is_done(), "No visitor stalled")
	_check(game.day.map.all(func(c): return c.user == -1 and c.fighters.is_empty()), "Release props and targets")
	_check(game.day.gold == gold, "Payout expected %d, received %d" % [gold, game.day.gold])
	game.finish()
	_check(game.u.mode == "report" and game.s.gold == gold, "Single settlement")
	_check(not G.settle(game.s, game.day), "No duplicate settlement")
	_check(Ledger.write(game.s, SAVE) and Ledger.read(SAVE) == game.s, "Report round-trip")


func _party():
	await _start(6, ["slime", "wolf", "slime"])
	await _combat(6, "party")
	var team: Array = game.day.team
	var before := team.map(func(h): return h.local_pos)
	var explored := false
	while not game.day.map[6].open and game.day.time < 60:
		game.day.tick(game.STEP)
		if team.any(func(h): return h.phase == "chest" and h.p > 0.54):
			var companions := team.filter(func(h): return h.phase == "explore" and h.at == 6)
			explored = companions.size() == 3 and companions.any(func(h): return h.local_pos.distance_to(before[h.i]) > 5)
			await _shot("treasure")
			break
	_check(explored, "Companions move around inside while the chest is opened")
	# Three guards pay 15, one chest 6, four forge visits 24, four exits 25.
	_finish(70)
	var c: Dictionary = game.day.map[6]
	_check(c.open and c.mobs.all(func(m): return m.hp == 0 and m.cleared), "Clear every guard")
	var base := G.roster(6)
	var looted := 0
	for h in game.day.team:
		var gain: int = h.atk - base[h.i].atk
		_check(h.hp > 0 and gain in [2, 3], "All survivors use the forge")
		looted += int(gain == 3)
	_check(looted == 1, "Only one visitor takes the treasure")


func _play():
	seed(417)
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(false)
	_routes()
	for round_no in range(6, 12):
		for reverse in [false, true]:
			_fork(round_no, reverse)
	_retarget()
	await _inventory()
	await _party()
	await _start(1, ["wolf"], true)
	await _combat(8, "pair")
	_finish(35)
	await _start(1, ["imp", "wolf", "bat"], false, G.MAX_LEVEL)
	await _combat(6, "outnumbered")
	_finish(0)
	_check(game.day.team.all(func(h): return h.hp == 0 and h.at == 6), "Whole party defeated")
	_check(not game.day.map[6].open, "Surviving guards protect the chest")
	print("Squad checks finished. Failures = ", failures)
	game.queue_free()
	await _wait()
	quit(1 if failures else 0)
