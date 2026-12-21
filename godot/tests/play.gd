extends SceneTree
## Drive the real controls using a disposable save. Add -- --shots to record the playthrough.
const Main = preload("res://main.tscn")
const Ledger = preload("res://ledger.gd")
var game
var failures := 0
var shots := false

func _initialize():
	shots = "--shots" in OS.get_cmdline_user_args()
	root.content_scale_size = Vector2i(1440,900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_play.call_deferred()

func _check(ok: bool, why: String):
	if not ok:
		failures += 1
		push_error(why)

func _wait():
	for i in 3:
		await process_frame

func _shot(tag: String):
	await _wait()
	if shots:
		game._process(0)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		_check(img.save_png("res://../checks/godot-"+tag+".png") == OK, "Saving screenshot")

func _mouse(pos: Vector2, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.global_position = pos
	event.pressed = down
	root.push_input(event,true)

func _move(pos: Vector2):
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.relative = Vector2(12,24)
	root.push_input(event,true)

func _click(point):
	var pos: Vector2 = point if point is Vector2 else point.get_global_rect().get_center()
	_move(pos)
	_mouse(pos,true)
	_mouse(pos,false)
	await _wait()

func _tile(i: int) -> Vector2:
	return game.board.global_position+game.board.screen(i)

func _play():
	seed(417)
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(false)
	game.save_path = "res://.godot/input-test.json"
	await _shot("start")
	print("Layout ",game.size," / board ",game.board.size)
	await _click(game.hud.team_buttons[1].button)
	_check(game.u.path == 1,"Route preview")
	await _shot("route")
	var k: String = game.s.draw[2]
	await _click(game.hud.cards[k])
	_check(game.u.selected == k,"Card selection")
	_move(_tile(2))
	await _shot("placing")
	await _click(_tile(2))
	_check(game.s.cells[2].foe == k and not game.hud.tools.undo.disabled,"Placement and undo")
	await _click(game.hud.tools.undo)
	_check(not game.s.cells[2].foe,"Placement refund")
	await _click(game.hud.tools.road)
	_mouse(_tile(9),true)
	_move(_tile(19))
	_mouse(_tile(19),false)
	await _wait()
	_check("9-14" in game.s.roads and "14-19" in game.s.roads,"Road drag")
	game.undo()
	await _wait()
	var first: String = game.s.draw[0]
	_mouse(game.hud.cards[first].get_global_rect().get_center(),true)
	_move(_tile(3))
	await _wait()
	_mouse(_tile(3),false)
	await _wait()
	_check(game.s.cells[3].room == first,"Card drag")
	game.undo()
	await _wait()
	await _click(game.hud.go)
	_check(game.u.mode == "play","Open dungeon")
	await _click(game.hud.pause)
	await _click(game.hud.speed)
	_check(game.rate == 2 and game.paused,"Pause and speed")
	await _click(game.hud.team_buttons[1].button)
	await _click(game.hud.ring)
	_check(game.day.team[1].shield and not game.day.bell and game.u.follow == 1,"Bless and follow")
	game.back()
	_check(game.s.gold == 0 and game.u.mode == "plan","Cancel exploration")
	game.start_day()
	var slime: Dictionary = game.day.map[7].mobs[0]
	while game.day.time < 15 and slime.phase != "leap":
		game.day.tick(game.STEP)
	_check(slime.phase == "leap", "First guard attacks")
	for frame in 26:
		game.day.tick(game.STEP)
	game._process(0)
	await _shot("battle")
	for i in 1200:
		if game.u.mode != "play":
			break
		game._process(0.1)
	_check(game.u.mode == "report" and game.s.gold == 32,"First payout")
	await _shot("report")
	_check(Ledger.read(game.save_path) == game.s,"Read report")
	game.load_state()
	_check(game.s.gold == 32 and game.day.is_done(),"No double settlement")
	game.advance()
	await _shot("deal")
	await _click(_tile(7))
	_check(game.windows.visible(),"Open upgrade panel")
	await _shot("upgrade")
	await _click(game.windows.buy)
	_check(game.s.levels.slime == 2 and game.s.gold == 16 and game.s.earned == 32,"Monster upgrade")
	_check(game.windows.buy.disabled,"Prevent overspending")
	await _click(game.windows.upgrade_tabs.shop)
	await _click(game.windows.buy)
	_check(game.s.levels.shop == 2 and game.s.gold == 0,"Room upgrade")
	await _click(game.windows.close_button)
	await _click(game.hud.tools.undo)
	_check(game.s.levels.shop == 1 and game.s.gold == 16,"Upgrade refund")
	_check(Ledger.read(game.save_path) == game.s,"Upgrades persist")
	game.forecast()
	game.windows.forecast(6)
	await _shot("forecast")
	var before: Dictionary = game.s.duplicate(true)
	var steps: int = game.history.size()
	await _click(game.windows.ok)
	_check(game.s.round == 6 and game.s.gold == 116,"Try later party with practice coins")
	await _click(_tile(6))
	await _click(game.windows.buy)
	await _click(game.windows.close_button)
	_check(game.s.gold == 100 and game.s.levels.trap == 2,"Trial upgrades")
	await _shot("trial")
	game.start_day()
	for i in 1200:
		if game.u.mode != "play":
			break
		game._process(0.1)
	_check(game.u.mode == "report" and Ledger.read(game.save_path) == before, "Trial does not write progress")
	game.advance()
	_check(game.s == before and steps == game.history.size() and not game.rehearsal, "Return from trial")
	game.guide()
	await _shot("guide")
	game.windows.close()
	while game.s.round < 6:
		game.start_day()
		for j in 1500:
			if game.u.mode != "play":
				break
			game._process(0.1)
		if game.u.mode != "report":
			_check(false,"Campaign must progress")
			break
		game.advance()
	game.flash("")
	await _shot("round6")
	_check(game.day.team.size() == 4 and game.day.team[0].elite,"Four visitors with elite")
	game.start_day()
	for i in 45:
		game._process(0.1)
	await _shot("wave")
	for i in 1200:
		if game.u.mode != "play":
			break
		game._process(0.1)
	await _shot("report6")
	_check(game.u.mode=="report" and game.s.report.heroes.size()==4,"Four hero report")
	game.guide()
	game.windows._ask_restart()
	await _wait()
	await _click(game.windows.ok)
	_check(game.u.mode=="plan" and game.s.round==1 and not game.s.gold,"Restart confirmation")
	game.clear_board()
	await _wait()
	await _click(game.windows.ok)
	_check(game.s.roads.is_empty() and game.hud.go.disabled, "Empty and guard invalid map")
	game.undo()
	_check(game.s.roads.size()==9 and not game.hud.go.disabled, "Restore valid map")
	for sound in game.audio.TONES:
		_check(game.audio._build(sound).get_length()>0,"Sound generation")
	# Produced by src/guild.js after six rounds with the original default board.
	var path := "res://tests/legacy-v4.json"
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	game.import_files(PackedStringArray([path]))
	await _wait()
	await _click(game.windows.ok)
	_check(game.s.round == int(old.round) and game.s.gold == int(old.gold) and game.u.mode == "report","Import settled browser round")
	_check(game.s.report.heroes.size() == 2 and Ledger.read(game.save_path)==game.s,"Import old heroes without repayment")
	game.advance()
	_check(game.s.round == int(old.round)+1 and game.s.gold==int(old.gold) and game.day.team.size()==4,"Resume with progressive team")
	print("Playthrough complete. Failures = ",failures)
	game.queue_free()
	await _wait()
	quit(1 if failures else 0)
