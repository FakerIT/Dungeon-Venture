extends "res://tests/play.gd"
## Draw the same two switchbacks with real editor controls or load them for play.
const G = preload("res://game.gd")
const Maze = preload("res://maze.gd")
const Nav = preload("res://room_nav.gd")
const Motion = preload("res://room_motion.gd")
const LEFT := [Vector2i(-2,-5), Vector2i(-2,2), Vector2i(-1,2)]
const RIGHT := [Vector2i(2,5), Vector2i(2,-2), Vector2i(1,-2)]
const POSTS := [Vector2(-15,75), Vector2(0,-91), Vector2(88,4)]
const PLATES := [Vector2(-62,67), Vector2(61,-65)]
const SAVE := "res://.godot/maze-test.json"
var editor
var filming := false


func _room() -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	s.round = 6
	s.gold = 600
	s.earned = 600
	s.levels.chest = 8
	for k in G.TYPES:
		s.stock[k] = 0
	s.stock.chest = 2
	s.stock.trap = 4
	s.stock.bat = 2
	G.move(s, 5, 6)
	G.move(s, 9, 8)
	G.road(s, 6, 7)
	G.road(s, 7, 8)
	_check(G.place(s, 7, "chest"), "Build treasury")
	for k in ["wolf", "imp", "slime"]:
		s.stock[k] += 1
		_check(G.place(s, 7, k), "Assign " + k)
	for j in POSTS.size():
		_check(G.decorate(s, 7, "guard:%d" % j, Maze.project(POSTS[j]).round()), "Post guard")
	for pos in PLATES:
		_check(G.decorate(s, 7, "trap", Maze.project(pos).round()), "Place pressure plate")
	return s


func _preset() -> Array:
	var walls := []
	for path in [LEFT, RIGHT]:
		for j in range(1, path.size()):
			walls.append_array(Maze.stroke(path[j-1], path[j]))
	return walls


func _rules():
	var s := _room()
	var plain := s.duplicate(true)
	var full := Maze.stroke(Vector2i(-2,-5), Vector2i(-2,5))
	var box := [[-4,2,-3,2], [-4,2,-4,3], [-4,3,-3,3], [-3,2,-3,3]]
	for bad in [full, box, [[-5,0,-4,0]], [[0,0,0,1]], [[1,0,2,1]], [[2,2,2,4]], [[-6,3,-5,3]], [[3,0,4,0],[3,0,4,0]]]:
		_check(G.set_walls(s, 7, bad) != "" and s == plain, "Illegal walls rejected atomically " + str(bad))
	_check(not G.set_walls(s, 7, _preset()), "Two switchbacks")
	var c: Dictionary = G.Day.new(s).map[7]
	var from := Maze.project(Vector2(-127,0))
	var to := Maze.project(Vector2(127,0))
	var path := Nav.path(c, from, to)
	_check(not Nav.clear(c, from, to) and Nav.length(path) > 500, "Real path around two walls")
	for i in range(1, path.size()):
		_check(Nav.clear(c, path[i-1], path[i]), "Every route segment has clearance")
	_check(not G.decorate(s, 7, "guard:0", Maze.project(Vector2(-48,0))), "No guard inside a wall")
	_check(not G.decorate(s, 7, "trap", Maze.project(Vector2(-48,0))), "No plate inside a wall")
	_check(Ledger.write(s, SAVE) and Ledger.read(SAVE) == s, "JSON wall round-trip")
	for bad in ["bad", [[1.3,1,2,1]], [[null,1,2,1]], [[1,1]], full, box]:
		var corrupt := s.duplicate(true)
		corrupt.cells[7].layout.walls = bad
		_check(G.restore(corrupt).is_empty(), "Reject invalid saved wall geometry")
	_check(G.move(s,7,2) and s.cells[2].layout.walls == _preset(), "Move maze with the room")
	_check(G.move(s,2,7) and not G.set_walls(s,7,[]) and s == plain, "Erase without spending cards")
	var small := _room()
	G.Layout.refund(small, small.cells[7])
	small.levels.chest = 1
	var initial := Maze.bounds(G.Layout.extent(small.cells[7], 1.0))
	_check(not G.set_walls(small,7,[[-2,-initial.y,-2,1-initial.y]]), "Build against original boundary")
	for i in range(2,9):
		_check(G.upgrade(small,"chest") and G.restore(small) == small, "Keep walls on expansion %d" % i)
	_check(small.cells[7].layout.walls.has([-2,-5,-2,-4]), "Extend wall to new boundary")
	for kind in G.ROOMS:
		for level in range(1, 9):
			var half := G.Layout.extent({"room":kind}, G.room_scale(level))
			var gap := half - Vector2(Maze.bounds(half) - Vector2i.ONE) * Maze.STEP
			_check(minf(gap.x, gap.y) >= 19, "An outer aisle stays open at every size")


func _point(node: Vector2i) -> Vector2:
	return editor.stage.global_position + editor.origin + Maze.vertex(node, editor.room.half) * editor.zoom


func _draw_path(nodes: Array):
	var a := _point(nodes[0])
	_move(a)
	_mouse(a, true)
	for j in range(1, nodes.size()):
		var b := _point(nodes[j])
		var steps := maxi(10, roundi(a.distance_to(b) / 8))
		for i in range(1, steps+1):
			_move(a.lerp(b, float(i) / steps))
			if filming:
				await process_frame
		a = b
	_mouse(a, false)
	await _wait()


func _edit():
	await _click(editor.brush.build_button)
	_check(editor.selected == "wall", "Wall tool")
	if filming:
		await create_timer(0.8).timeout
	await _draw_path(LEFT)
	_check(editor.room.walls.size() == 8, "Draw a left bend")
	if filming:
		await create_timer(0.7).timeout
	await _draw_path(RIGHT)
	_check(editor.room.walls.size() == 16 and editor.edits.size() == 2, "Second drag adds eight edges")
	if not filming:
		await _draw_path([Vector2i(-2,2), Vector2i(-2,5)])
		_check(editor.room.walls.size() == 16 and editor.edits.size() == 2, "Refuse sealed passage")
		await _click(editor.brush.erase_button)
		await _draw_path([Vector2i(2,1),Vector2i(2,3)])
		_check(editor.room.walls.size() == 14, "Remove two wall segments by drag")
		await _click(editor.undo_button)
		_check(editor.room.walls.size() == 16 and not game.s.cells[7].layout.has("walls"), "Local undo")
		await _click(editor.brush.build_button)
		await _shot("maze-grid")
	else:
		await create_timer(0.65).timeout
	_move(editor.apply_button.get_global_rect().get_center())
	editor._restore_selection()
	await _shot("maze-layout")
	_check(editor.route_note.text.contains("2 / 2") or DisplayServer.get_name() == "headless", "Route crosses both plates")
	await _click(editor.buttons["guard:0"])
	await _shot("maze-sight")
	if shots:
		_check(editor.sight.size() > 2, "Peek around corner in editor")
	if filming:
		await create_timer(1.2).timeout
	editor._restore_selection()
	await _click(editor.apply_button)
	_check(game.day.map[7].walls.size() == 16 and game.history.size() == 1, "Apply")
	if not filming:
		var after: Dictionary = game.s.duplicate(true)
		await _click(game.hud.tools.undo)
		_check(game.day.map[7].walls.is_empty(), "Undo entire edit")
		game.s = after
		game.load_state()
		await _wait()
	else:
		await create_timer(1.25).timeout


func _battle():
	game.start_day()
	game.select_hero(0)
	var c: Dictionary = game.day.map[7]
	var waves := []
	var timing := []
	var safe := true
	var concealed := false
	var hit := false
	var box := false
	while game.u.mode == "play" and game.day.time < 75:
		for m in c.mobs:
			if m.phase == "ambush":
				safe = safe and m.target == -1 and m.guard.pos.distance_to(c.posts[m.slot]) < 1
			if m.phase == "alert" and m.slot not in waves:
				waves.append(m.slot)
				timing.append(snappedf(game.day.time,0.01))
				if shots: await _shot("maze-ambush-%d" % waves.size())
		for h in c.fighters:
			safe = safe and Nav.clear(c, h.local_pos, h.local_pos)
			if h.target_id >= 0:
				safe = safe and c.mobs[h.target_id].phase != "ambush"
		if not concealed and c.fighters.size() >= 2 and waves.is_empty():
			concealed = true
			if shots: await _shot("maze-hidden")
		if not hit and c.pieces[0].disarmed:
			hit = true
			if shots: await _shot("maze-disarm")
		if c.open and not box:
			box = true
			if shots: await _shot("maze-chest")
		if filming:
			await process_frame
		else:
			game._process(1.0/30)
	print("Ambushes ", waves, " at ", timing, " spikes ", c.pieces[0].hits, " ", c.pieces[1].hits, " gold ", game.day.gold)
	_check(safe and concealed and waves.size() == 3, "Wait for line of sight before engaging")
	_check(hit and c.pieces[0].hits.is_empty() and c.pieces[1].disarmed, "Rogue clears the two bends")
	_check(c.cleared and c.open and game.u.mode == "report", "Maze cleared and treasure opened")
	_check(G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Report round-trip")
	if filming:
		await create_timer(1.6).timeout


func _play():
	seed(94942)
	filming = "--record" in OS.get_cmdline_user_args()
	var preview := "--preview" in OS.get_cmdline_user_args()
	if not preview and not filming:
		_rules()
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(preview or filming)
	game.try_party(6)
	game.rehearsal.hint = "点「房内布置」修改迷宫，再点「开门探险」跟随勇者。"
	game.audio.enabled = filming
	game.s = _room()
	if preview:
		_check(not G.set_walls(game.s,7,_preset()), "Sample maze")
	game.load_state()
	await _wait()
	editor = game.editor
	editor.open(7)
	await _wait()
	if preview:
		root.title = "勇闯地下城 · 迷宫伏击试玩（不存档）"
		var playing := false
		while game.rehearsal:
			if game.u.mode == "play" and not playing and game.u.follow < 0:
				game.select_hero(0)
			playing = game.u.mode == "play"
			await process_frame
		quit()
		return
	await _edit()
	if not failures:
		await _battle()
	game.end_trial()
	_check(game.s.round == 1 and game.s.gold == 0, "Isolated rehearsal")
	print("Maze checks finished. Failures = ", failures)
	quit(1 if failures else 0)
