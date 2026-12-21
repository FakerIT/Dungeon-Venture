extends "res://tests/play.gd"
## Real controls, board geometry and a six-guard expedition. With -- --shots
## the three vault close-ups have identical screen scale and room centre.

const G = preload("res://game.gd")
const Atlas = preload("res://art/atlas.gd")
const Motion = preload("res://room_motion.gd")
const SAVE := "res://.godot/expansion-test.json"
const PACK := ["slime", "wolf", "imp", "bat", "wolf", "slime"]
const LIMITS := [3, 4, 4, 5, 5, 6, 6, 6]
const GROWTH := [1.0, 1.16, 1.26, 1.40, 1.50, 1.64, 1.73, 1.82]


func _shot(tag: String, hover := -1):
	game.u.hover = hover
	game.hud.refresh()
	game._process(0)
	await _wait()
	if shots:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png("res://../checks/expansion-" + tag + ".png") == OK, "Capture " + tag)


func _vault(level: int) -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	s.round = 6
	s.gold = 600
	s.earned = 600
	s.levels.chest = level
	for i in range(5, 9):
		G.road(s, i, i + 1)
	for kind in G.TYPES:
		s.stock[kind] = 0
	s.stock.chest = 2
	s.stock.spring = 1
	s.stock.bat = 2
	_check(G.place(s, 7, "chest"), "Place vault")
	for i in LIMITS[level - 1]:
		var kind: String = PACK[i]
		s.stock[kind] += 1
		_check(G.place(s, 7, kind), "Vault level %d guard %d" % [level, i + 1])
	return s


func _capacities():
	var legacy := Ledger.read("res://tests/legacy-v4.json", true)
	_check(not legacy.is_empty() and G.capacity(legacy, legacy.cells[7]) == 3, "Legacy lair")
	var original := G.fresh()
	original.levels.slime = 8
	_check(G.capacity(original, original.cells[7]) == 3, "Monster levels do not expand bare lairs")
	_check(G.capacity(original, original.cells[5]) == 0 and G.capacity(original, original.cells[9]) == 0, "Gates")
	for level in range(1, 9):
		var s := _vault(level)
		var c: Dictionary = s.cells[7]
		var n: int = LIMITS[level - 1]
		_check(G.guard_limit(level) == n and G.capacity(s, c) == n, "Capacity at level " + str(level))
		_check(is_equal_approx(G.room_scale(level), GROWTH[level - 1]), "Scale at level " + str(level))
		_check(G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Load full vault level " + str(level))
		var snapshot := s.duplicate(true)
		_check(not G.place(s, 7, "bat") and s == snapshot, "Overfilling never spends a card")
		if n > 3:
			_check(not G.place(s, 7, "spring") and s == snapshot, "Do not replace with a smaller room")
		snapshot.cells[7].extras.append("bat")
		_check(G.restore(snapshot).is_empty(), "Reject over-capacity saves at level " + str(level))
		_check(G.move(s, 7, 8) and G.foes(s.cells[8]) == PACK.slice(0, n), "Move the entire garrison")
		for j in range(n - 1, 2, -1):
			var count: int = s.stock[PACK[j]]
			_check(G.take(s, 8) and s.stock[PACK[j]] == count + 1, "Return guard " + str(j))
		_check(G.place(s, 8, "spring") and G.foes(s.cells[8]) == PACK.slice(0, 3), "Replace after recall")


func _upgrade():
	var s := _vault(3)
	_check(G.place(s, 6, "chest"), "Place second vault")
	var before := s.duplicate(true)
	game.s = s
	game.load_state()
	await _wait()
	await _click(_tile(6))
	_check(game.windows.visible(), "Open upgrade by clicking vault")
	if not game.windows.visible():
		return
	await _shot("upgrade")
	await _click(game.windows.buy)
	await _click(game.windows.close_button)
	_check(game.s.gold == before.gold - G.cost(before, "chest"), "Pay once for all copies")
	for i in [6, 7]:
		_check(G.capacity(game.s, game.s.cells[i]) == 5, "Same-category capacity")
		_check(game.day.map[i].half.distance_to(Atlas.EXTENTS.chest * 1.4) < 1, "Same-category area")
	await _click(game.hud.cards.bat)
	# Place the fifth guard on the strip built between levels three and four.
	var edge: Vector2 = _tile(7) + game.board._project(94, 0) * game.board._scale
	_move(edge)
	await _shot("placement", 7)
	await _click(edge)
	_check(game.day.map[7].mobs.size() == 5, "Use the newly opened slot")
	var full: Dictionary = game.s.duplicate(true)
	var actions: int = game.history.size()
	await _click(game.hud.cards.spring)
	await _click(_tile(7))
	_check(game.s == full and game.history.size() == actions, "Cannot displace a full room with a smaller card")
	game.cancel()
	await _wait()
	await _click(game.hud.tools.undo)
	_check(game.day.map[7].mobs.size() == 4 and game.s.levels.chest == 4, "Undo placement first")
	await _click(game.hud.tools.undo)
	_check(game.s == before and game.day.map[7].half.distance_to(Atlas.EXTENTS.chest * 1.26) < 1,
		"Undo the upgrade, restore the floor, inventory and wallet")


func _focus_vault():
	var board: Control = game.board
	board.focus(7)
	game.u.zoom = 1.0
	board.screen(7)
	game.u.zoom = 1.65 / board._scale
	board.pan(board.size * 0.5 + Vector2(80, 37) - board.screen(7))
	_check(absf(board._scale - 1.65) < 0.01, "Identical zoom for comparison")


func _geometry():
	var board: Control = game.board
	var visible := Rect2(Vector2.ZERO, board.size)
	for i in board._used:
		var center: Vector2 = board.screen(i)
		var cell: Dictionary = game.day.map[i]
		var a: Vector2 = cell.half
		var growth: float = GROWTH[game.s.levels.get(cell.room, 1) - 1]
		_check(is_equal_approx(cell.growth, growth) and a == (Atlas.EXTENTS[board._rooms[i]] * growth).round(),
			"Floor size matches level %d" % i)
		_check(visible.has_point(center) and board.pick(center) == i, "Pick centre %d" % i)
		# The inverse isometric projection puts every floor into axis-aligned
		# u/v space, including the height difference between rows.
		for j in board._used:
			if i >= j:
				continue
			var d: Vector2 = board._points[j] - board._points[i]
			var extent: Vector2 = a + game.day.map[j].half
			var u := absf(d.y + d.x * 0.5)
			var v := absf(d.y - d.x * 0.5)
			_check(u >= extent.x - 0.1 or v >= extent.y - 0.1, "Overlapping floors %d and %d" % [i, j])
		for axis in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var uv: Vector2 = axis * (a - Vector2(4, 4))
			var edge: Vector2 = center + board._project(uv.x, uv.y) * board._scale
			_check(visible.has_point(edge) and board.pick(edge) == i, "Pick floor %d near %s edge" % [i, axis])


func _mixed():
	var s := G.fresh()
	G.empty(s)
	s.round = 6
	s.levels.merge({"chest":8, "spring":2, "shop":6, "shrine":7, "forge":4, "trap":3}, true)
	for i in 20:
		for j in G.neighbors(i):
			if j > i:
				G.road(s, i, j)
		if G.gate(s.cells[i]):
			continue
		var kind: String = G.ROOMS[i % G.ROOMS.size()]
		s.stock[kind] += 1
		_check(G.place(s, i, kind), "Fill mixed grid")
	game.s = s
	game.load_state()
	await _shot("mixed")
	_geometry()
	game.set_tool("card", "bat")
	await _wait()
	_geometry()
	_check(game.board.pick(Vector2(10, 10)) == -1, "No accidental placement in open water")
	game.cancel()
	# Check the largest possible connected grid at the default camera.
	for c in s.cells:
		if not G.gate(c):
			c.room = "chest"
	game.load_state()
	await _wait()
	_geometry()


func _beyond_old_floor(pos: Vector2) -> bool:
	var uv := Vector2(pos.y + pos.x * 0.5, pos.y - pos.x * 0.5).abs()
	return uv.x > Atlas.EXTENTS.chest.x or uv.y > Atlas.EXTENTS.chest.y


func _battle():
	await _click(game.hud.go)
	_check(game.u.mode == "play", "Open expanded dungeon")
	_focus_vault()
	var c: Dictionary = game.day.map[7]
	var joined := false
	var attacked := false
	var guard_outside := false
	var hero_outside := false
	var in_bounds := true
	var longest_step := 0.0
	var knight: Dictionary = game.day.team[3]
	while game.day.time < 60 and not game.day.is_done():
		var crossing: bool = knight.phase == "walk"
		var origin: Vector2 = game.board._hero_position(knight)
		game.day.tick(game.STEP)
		if crossing or knight.phase == "walk":
			longest_step = maxf(longest_step, origin.distance_to(game.board._hero_position(knight)))
		if c.fighters.is_empty():
			continue
		if not joined and c.fighters.size() == 4 and c.mobs.all(func(m): return m.hp > 0 and m.target >= 0):
			joined = true
			await _shot("entry")
		for h in c.fighters:
			in_bounds = in_bounds and h.local_pos.distance_to(Motion.inside(c, h.local_pos)) < 1
			hero_outside = hero_outside or _beyond_old_floor(h.local_pos)
			if joined and not attacked and h.pose == "attack" and h.pose_p > 0.35:
				attacked = true
				await _shot("battle")
		for m in c.mobs:
			if m.cleared:
				continue
			var pos: Vector2 = m.guard.pos
			in_bounds = in_bounds and pos.distance_to(Motion.inside(c, pos)) < 1
			guard_outside = guard_outside or _beyond_old_floor(pos)
	_check(longest_step < 8, "Continuous movement over long and short bridges")
	_check(joined and attacked, "Four visitors fight six guards inside the same room")
	_check(guard_outside and hero_outside and in_bounds, "Heroes and guards both use the extra walkable floor")
	_check(game.day.is_done() and c.cleared and c.open, "Defeat all guards before opening the chest")
	# Guards pay 36, one level-eight chest pays 34, four safe exits pay 25.
	_check(game.day.gold == 95, "Distinct guard rewards, one chest and four exits")
	game.finish()
	_check(game.u.mode == "report" and game.s.gold == 695, "Settlement")
	_check(not G.settle(game.s, game.day), "No double settlement")
	_check(Ledger.write(game.s, SAVE) and Ledger.read(SAVE) == game.s, "Expanded report saves")
	game.load_state()
	_check(game.day.is_done() and game.day.gold == 95 and game.s.gold == 695, "Replay without rebooking")


func _play():
	seed(417)
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(false)
	_capacities()
	await _upgrade()
	await _mixed()
	for level in [1, 4, 8]:
		game.s = _vault(level)
		game.load_state()
		await _wait()
		_geometry()
		_focus_vault()
		await _shot("lv" + str(level))
	await _battle()
	print("Expansion checks finished. Failures = ", failures)
	game.queue_free()
	await _wait()
	quit(1 if failures else 0)
