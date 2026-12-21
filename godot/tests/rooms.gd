extends "res://tests/play.gd"
## Reuse the interaction runner's viewport and input helpers, but keep this
## fixture in memory. Use -- --shots for screenshots, -- --preview to play it.
const G = preload("res://game.gd")
const ROOMS := {1:"shrine", 2:"chest", 3:"forge", 6:"shop", 7:"trap", 12:"spring"}
const LAIRS := {11:"wolf", 8:"imp"}


func _shot(tag: String):
	await _wait()
	game._process(0)
	if shots:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png("res://../checks/rooms-" + tag + ".png") == OK, "Capture " + tag)


func _check_picking(editing := false):
	for i in 20:
		var point: Vector2 = game.board.screen(i)
		var expected := i if editing or G.used(game.s,i) else -1
		# Check all four quadrants in addition to the exact ground anchor.
		for offset in [Vector2.ZERO, Vector2(-16,8), Vector2(16,8), Vector2(-16,-8), Vector2(16,-8)]:
			if Rect2(Vector2.ZERO, game.board.size).has_point(point + offset):
				_check(game.board.pick(point + offset) == expected, "Picking %d at %s" % [i, offset])
		if editing or expected >= 0:
			_check(Rect2(Vector2.ZERO, game.board.size).has_point(point), "Tile %d off screen" % i)
	_check(game.board.pick(Vector2(-1, -1)) == -1, "Outside playfield")


func _layout() -> Dictionary:
	var state := G.fresh()
	G.empty(state)
	G.move(state,5,10)
	G.move(state,9,4)
	# The three loops give visitors a choice of routes across both axes.
	for path in [[10,11,6,7,2,3,4], [6,1,2], [7,8,3], [11,12,7]]:
		for i in range(1,path.size()):
			G.road(state,path[i-1],path[i])
	for inventory in [ROOMS, LAIRS]:
		for i in inventory:
			var kind: String = inventory[i]
			state.stock[kind] += 1
			_check(G.place(state,i,kind), "Place " + kind)
	state.round = 6
	state.total = 13
	state.gold = 193
	state.earned = 225
	return state


func _select(i: int, kind: String):
	var before: int = game.s.levels[kind]
	await _click(_tile(i))
	_check(game.windows.visible(), "Open " + kind)
	if game.windows.visible():
		await _click(game.windows.buy)
		_check(game.s.levels[kind] == before + 1, "Correct upgrade target " + kind)
		await _click(game.windows.close_button)
		game.undo()
		await _wait()
		game.flash("")
		_check(game.s.levels[kind] == before, "Restore " + kind)


func _battle():
	game.start_day()
	await _wait()
	game.select_hero(0)
	_check(game.u.follow == 0, "Follow first hero")
	var crossing := false
	var lunge := false
	var strike := false
	for frame in 120 * 15:
		game.day.tick(game.STEP)
		var h: Dictionary = game.day.team[0]
		var wolf: Dictionary = game.day.map[11].mobs[0]
		if not crossing and h.phase == "walk" and h.p >= 0.65:
			crossing = true
			var feet := PackedVector2Array()
			var lanes := PackedInt32Array()
			var center: Vector2 = game.board._points[10].lerp(game.board._points[11], 0.5)
			for visitor in game.day.team:
				_check(visitor.phase == "walk" and visitor.from == 10 and visitor.at == 11, "Party crosses together")
				var pos: Vector2 = game.board._hero_position(visitor)
				for other in feet:
					_check(pos.distance_to(other) > 20, "Distinct footsteps while crossing")
				feet.append(pos)
				# Compare all four at the same progress, independent of start time.
				var probe: Dictionary = visitor.duplicate()
				probe.p = 0.5
				var offset: Vector2 = game.board._hero_position(probe) - center
				_check(absf(offset.x) < 16 and absf(offset.x + 2 * offset.y) < 0.1, "Stay on the bridge deck")
				_check(roundi(offset.x) not in lanes, "Distinct bridge lane")
				lanes.append(roundi(offset.x))
			await _shot("bridge")
		if wolf.phase == "leap" and wolf.p >= 0.85 and not lunge:
			lunge = true
			await _shot("lunge")
		if h.phase == "combat" and h.pose == "attack" and h.pose_p >= 0.53:
			strike = true
			_check(game.board.pick(game.board.screen(h.at)) == h.at, "Picking during follow")
			await _shot("combat")
			break
	_check(crossing, "Four visitors on one crossing")
	_check(lunge and strike, "Close combat and counterattack")
	game.select_hero(0)
	_check(game.u.follow == -1, "Return to overview")
	for frame in 120 * 5:
		game.day.tick(game.STEP)
	await _shot("crossing")
	game.back()


func _full_grid():
	var state := G.fresh()
	G.empty(state)
	state.round = 8
	# Reversed gates exercise walking up the screen. Cycle through all room
	# and den types, including mixed cells and empty junctions.
	G.move(state,5,19)
	G.move(state,9,0)
	for i in 20:
		for neighbor in G.neighbors(i):
			if neighbor > i:
				G.road(state,i,neighbor)
		if not G.gate(state.cells[i]):
			var k: String = G.TYPES[(i-1) % G.TYPES.size()]
			if i not in [4,10,16]:
				state.cells[i][G.role(k)] = k
			if i in [2,13]:
				state.cells[i].foe = "bat"
	_check(state.roads.size() == 31, "Full grid connectivity")
	game.s = state
	game.load_state()
	await _shot("full")
	_check_picking()
	for i in [2,13]:
		var board: Control = game.board
		var scale_x: float = (board.screen(i+1).x-board.screen(i).x)/148.0
		var p: Vector2 = board.screen(i)
		var guard = game.day.map[i].mobs[0].guard
		for frame in 36:
			game._process(0.1)
			var actor: Vector2 = p + (guard.pos + Vector2(0, guard.lift - 15)) * scale_x
			_check(board.pick(actor) == i, "Pick moving guard's tile")
			_check(board.upgrade_kind(i,actor) == "bat", "Pick moving guard")
			_check(board.upgrade_kind(i,p + Vector2(0,-30)*scale_x)==state.cells[i].room, "Pick the guarded room")
	game.start_day()
	await _wait()
	game.select_hero(0)
	for frame in 120 * 3:
		game.day.tick(game.STEP)
		var h: Dictionary = game.day.team[0]
		if h.phase == "walk" and h.p >= 0.5:
			_check(h.at < h.from, "Walking away from viewer")
			await _shot("reverse")
			return
	_check(false, "Missing reverse walk")


func _play():
	seed(417)
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	if "--preview" in OS.get_cmdline_user_args():
		# Reuse the single-round trial so visitors can inspect the whole set
		# without a second instance opening the campaign's save file.
		root.title = "勇闯地下城 · 房间试玩（不存档）"
		game.try_party(6)
		game.s = _layout()
		game.s.gold = 100
		game.setup()
		game.flash("房间试玩　·　滚轮放大查看，拖动平移，结束试玩可关闭窗口",5.0)
		while not game.rehearsal.is_empty():
			await process_frame
		quit()
		return
	game.set_process(false)
	await _shot("start")
	_check(game.day.team.size() == 2, "Opening party")
	_check_picking()
	game.try_party(6)
	game.flash("")
	await _shot("party")
	_check(game.day.team.size() == 4, "Four visitors")
	game.end_trial()
	game.s = _layout()
	game.load_state()
	await _shot("interiors")
	_check_picking()
	var where: Vector2 = game.board.screen(2)
	game.zoom(0.4,where)
	_check(where.distance_to(game.board.screen(2)) < 2, "Zoom around pointer")
	game.cancel()
	await _wait()
	for inventory in [ROOMS, LAIRS]:
		for i in inventory:
			await _select(i,inventory[i])
	game.set_tool("card",game.s.draw[0])
	await _wait()
	_check_picking(true)
	_move(_tile(13))
	await _shot("edit")
	game.cancel()
	for kind in G.TYPES:
		game.s.levels[kind] = 3
	game.setup()
	await _shot("level3")
	await _battle()
	for kind in G.TYPES:
		game.s.levels[kind] = 6
	game.setup()
	await _shot("level6")
	_check_picking()
	for i in ROOMS:
		game.board.focus(i)
		game.u.hover = -1
		game.u.zoom = 2.7
		await _shot(ROOMS[i])
		_check(game.board.pick(game.board.screen(i)) == i, "Close view " + ROOMS[i])
	await _full_grid()
	print("Room presentation checks finished. Failures = ",failures)
	game.queue_free()
	await _wait()
	quit(1 if failures else 0)
