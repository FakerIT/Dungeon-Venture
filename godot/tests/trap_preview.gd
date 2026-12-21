extends "res://tests/maze_preview.gd"
## Compare two expeditions through the same editable switchbacks.
const UI = preload("res://ui.gd")
var waves := {8:"法师带队  ·  绕行", 6:"盗贼带队  ·  拆除"}
var selector: HBoxContainer
var buttons := {}


func _wave_hint(wave: int) -> String:
	return "点「开门探险」看法师踩中后队友绕行。左下角可换队，保留当前布置。" if wave == 8 else "点「开门探险」看盗贼侦查并拆除地刺。左下角可换队，保留当前布置。"


func _select_wave(wave: int):
	# Retain the user's maze edits for the comparison, without accumulating
	# earnings from replays or carrying the previous team's discoveries over.
	if game.u.mode == "report":
		game.s = game.day.initial.duplicate(true)
	game.s.round = wave
	game.rehearsal.hint = _wave_hint(wave)
	game.load_state()
	game.board.focus(7)
	game.u.zoom = 1.0
	game.board.screen(7)
	game.u.zoom = 1.65 / game.board._scale
	game.board.pan(game.board.size * 0.5 + Vector2(80, 28) - game.board.screen(7))
	_refresh()


func _controls():
	selector = UI.row(game.board, 7)
	selector.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	selector.grow_vertical = Control.GROW_DIRECTION_BEGIN
	selector.offset_left = 20
	selector.offset_bottom = -15
	for wave in waves:
		var b := UI.btn(selector, waves[wave], _select_wave.bind(wave), 172, 40, "quiet", 17)
		b.tooltip_text = "保留布置，用第 %d 回合的小队重试" % wave
		b.toggle_mode = true
		b.add_theme_stylebox_override("pressed", UI.box(UI.GOLD, Color("#ffdf95"), 5, 10, 0))
		b.add_theme_color_override("font_pressed_color", UI.INK)
		buttons[wave] = b


func _refresh():
	selector.visible = game.u.mode in ["plan", "report"] and game.u.tool == "look" and not game.windows.visible() and not game.editor.visible
	if selector.visible:
		for wave in waves:
			buttons[wave].set_pressed_no_signal(wave == game.s.round)


func _compare(wave: int):
	if filming:
		await create_timer(1.6).timeout
	game.start_day()
	game.select_hero(0)
	_refresh()
	var c: Dictionary = game.day.map[7]
	var seen := {}
	var avoiding := {}
	var waiting := false
	while game.u.mode == "play" and game.day.time < 48:
		var h: Dictionary = game.day.team[0]
		for visitor in game.day.team:
			if visitor.avoiding:
				avoiding[visitor.i] = true
			if visitor.wait_trap:
				waiting = true
		if wave == 8 and c.spikes[0].p > 0.3 and not seen.has("alert"):
			seen.alert = true
			if shots: await _shot("trap-alert")
		if wave == 8 and game.day.time > 2.85 and not seen.has("around"):
			seen.around = true
			if shots: await _shot("trap-around")
		if h.disarming and h.pose_p > 0.48 and not seen.has("pick"):
			seen.pick = true
			if shots: await _shot("trap-disarm")
		if c.spikes[0].disarmed and not seen.has("safe"):
			seen.safe = true
			if shots: await _shot("trap-safe")
		if filming:
			game.rate = 2.0 if game.day.time > 7.6 else 1.0
			await process_frame
		else:
			game._process(1.0 / 30.0)
	print("Wave ", wave, " hits ", c.spikes[0].hits, " ", c.spikes[1].hits, " diverted ", avoiding.keys(), " waiting ", waiting)
	if wave == 8:
		_check(c.spikes.all(func(p): return p.hits == [0] and p.known and not p.disarmed), "Followers avoid both plates")
		_check(1 in avoiding and 2 in avoiding and 3 in avoiding, "All three companions divert")
	else:
		_check(c.spikes.all(func(p): return p.hits.is_empty() and p.disarmed), "Both plates disarmed before contact")
		_check(seen.has("pick") and waiting, "Work and wait animations")
	_check(game.u.mode == "report" and c.cleared and c.open, "Survive ambush, open treasure, leave")
	_refresh()
	game.rate = 1.0
	if filming:
		await create_timer(1.1).timeout


func _play():
	seed(94942)
	filming = "--record" in OS.get_cmdline_user_args()
	var interactive := "--preview" in OS.get_cmdline_user_args()
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(interactive or filming)
	game.try_party(6)
	game.audio.enabled = filming
	game.s = _room()
	game.s.levels.trap = 2
	# Keep just one sentry beyond the second corner for a clear view.
	_check(G.take(game.s,7) and G.take(game.s,7), "Reduce patrol")
	_check(G.decorate(game.s,7,"guard:0",Maze.project(POSTS[2]).round()), "Post by the exit")
	_check(not G.set_walls(game.s,7,_preset()), "Two bends")
	root.title = "勇闯地下城 · 拆陷阱试玩（不存档）"
	_controls()
	await _wait()
	_select_wave(8)
	await _wait()
	if interactive:
		var playing := false
		while game.rehearsal:
			if game.u.mode == "play" and not playing and game.u.follow < 0:
				game.select_hero(0)
			playing = game.u.mode == "play"
			_refresh()
			await process_frame
		quit()
		return
	if shots: await _shot("trap-teams")
	await _compare(8)
	await _wait()
	await _click(buttons[6])
	_check(game.s.round == 6 and game.day.map[7].danger_rev == 0 and game.s.gold == 600, "New team, same maze")
	await _compare(6)
	game.end_trial()
	_check(game.s.round == 1 and game.s.gold == 0, "Separate campaign")
	print("Trap preview checks finished. Failures = ", failures)
	quit(1 if failures else 0)
