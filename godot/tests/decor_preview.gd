extends "res://tests/expansion.gd"
## Disposable playable room, UI regression and recorded walkthrough.
const POSTS := [Vector2(154, 0), Vector2(88, -40), Vector2(15, 31),
	Vector2(-55, -53), Vector2(-140, 12), Vector2(-47, 24)]
const SITE := {"fixture":Vector2(16,-54), "crate":Vector2(-80,-13), "barrel":Vector2(91,15),
	"trap":Vector2(-90,40), "chest":Vector2(14,63)}
var filming := false
var editor


func _frame(tag: String):
	await _wait()
	if shots:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png("res://../checks/decor-" + tag + ".png") == OK, "Capture " + tag)


func _point(pos: Vector2) -> Vector2:
	return editor.stage.global_position + editor.origin + pos * editor.zoom


func _drag_object(a: Vector2, b: Vector2):
	_move(a)
	_mouse(a, true)
	for j in range(1, 26):
		_move(a.lerp(b, smoothstep(0.0, 1.0, j / 25.0)))
		if filming:
			await process_frame
	_mouse(b, false)
	await _wait()


func _try():
	root.title = "勇闯地下城 · 房内布置试玩（不存档）"
	var playing := false
	while game.rehearsal:
		if game.u.mode == "play" and not playing and game.u.follow < 0:
			game.select_hero(0)
		playing = game.u.mode == "play"
		await process_frame
	quit()


func _play():
	seed(742)
	var interactive := "--preview" in OS.get_cmdline_user_args()
	filming = "--record" in OS.get_cmdline_user_args()
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(interactive or filming)
	game.try_party(6)
	game.rehearsal.hint = "点「房内布置」选择宝库。点「开门探险」观察四名勇者绕过障碍。"
	game.audio.enabled = filming
	var s := _vault(8)
	s.stock.trap = 2
	s.stock.chest = 2
	for key in SITE:
		_check(G.decorate(s, 7, key, SITE[key]), key + " " + G.decor_error(s, 7, key, SITE[key]))
	for i in POSTS.size():
		var key := "guard:%d" % i
		_check(G.decorate(s, 7, key, POSTS[i]), key + " " + G.decor_error(s, 7, key, POSTS[i]))
	if interactive:
		_check(G.decorate(s, 7, "pillar", Vector2.ZERO), "Pillar")
	game.s = s
	game.load_state()
	editor = game.editor
	await _wait()
	await _click(game.hud.tools.decor)
	await _click(_tile(7))
	_check(editor.visible, "Open editor")
	if not editor.visible or failures:
		quit(1)
		return
	if interactive:
		await _try()
		return
	await _frame("before")
	var original: Dictionary = game.s.duplicate(true)
	if filming:
		await create_timer(1).timeout
	await _drag_object(editor.buttons.pillar.get_global_rect().get_center(), _point(Vector2.ZERO))
	_check(editor.room.pieces.size() == 5 and editor.entries.has("item:4"), "Drag a pillar from tray")
	await _frame("layout")
	if filming:
		await create_timer(1.3).timeout
	var new_site := Vector2(47, -64)
	await _drag_object(_point(SITE.fixture - Vector2(0, 8)), _point(new_site - Vector2(0, 8)))
	_check(editor.entries.fixture.pos.distance_to(new_site) < 2, "Drag primary chest")
	await _click(editor.buttons["guard:0"])
	await _click(_point(Vector2(132, -8)))
	_check(editor.room.posts[0] == Vector2(132, -8), "Move posted guard by click")
	if not filming:
		var edited: Dictionary = editor.draft.duplicate(true)
		await _click(editor.buttons.barrel)
		await _click(_point(Vector2.ZERO))
		_check(G.decor_error(edited, 7, "barrel", Vector2.ZERO) != "" and editor.draft == edited and editor.placing, "Reject overlapping furniture")
		await _click(editor.buttons["guard:0"])
		await _click(editor.remove_button)
		_check(editor.room.posts[0] == null, "Release guard to patrol")
		await _click(editor.undo_button)
		await _click(editor.reset_button)
		_check(not editor.draft.cells[7].has("layout") and editor.draft.stock.chest == 2 and editor.draft.stock.trap == 2, "Reset and refund")
		await _click(editor.undo_button)
		_check(editor.draft == edited and game.s == original, "Local undo, isolated draft")
		await _click(editor.route_button)
		_check(not editor.show_route, "Toggle route preview")
	else:
		await create_timer(1.3).timeout
	await _click(editor.apply_button)
	_check(not editor.visible and game.s != original and game.history.size() == 1, "Apply as one edit")
	await _frame("placed")
	if not filming:
		var after: Dictionary = game.s.duplicate(true)
		_check(game.windows._count("chest") == 2 and game.windows._count("trap") == 1, "Placed card counts")
		await _click(_tile(7))
		game.windows._decorate(7)
		await _wait()
		await _click(editor.reset_button)
		editor.close()
		await _wait()
		_check(game.s == after, "Cancel discards draft")
		await _click(game.hud.tools.undo)
		_check(game.s == original, "Map undo")
		game.s = after
		game.load_state()
	else:
		await create_timer(1.1).timeout
	game.start_day()
	game.select_hero(0)
	var battle := false
	var disarmed := false
	var open := false
	while game.u.mode == "play" and game.day.time < 70:
		var c: Dictionary = game.day.map[7]
		if not disarmed and c.pieces[2].disarmed:
			disarmed = true
			if shots: await _frame("trap")
		if not battle and c.fighters.size() == 4 and c.fighters.any(func(h): return h.pose == "attack"):
			battle = true
			if shots: await _frame("battle")
		if not open and c.open and c.pieces[3].open:
			open = true
			if shots: await _frame("loot")
		if game.day.team[0].phase == "exit":
			game.reset_camera()
		if filming:
			await process_frame
		else:
			game._process(1.0 / 30.0)
	_check(game.u.mode == "report" and battle and disarmed and open, "Party fight, pressure plate and both chests")
	print("Decorated room: battle=", battle, " disarmed=", disarmed, " opened=", open, " gold=", game.day.gold)
	if filming:
		await create_timer(1.8).timeout
	game.end_trial()
	_check(game.s.round == 1 and game.s.gold == 0, "Campaign isolated")
	print("Editor checks finished. Failures = ", failures)
	quit(1 if failures else 0)
