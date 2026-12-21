extends "res://tests/expansion.gd"
## Start with a full vault. Switching presets resets only this temporary map.

const UI = preload("res://ui.gd")
const LEVELS := [1, 4, 8]
var selector: HBoxContainer
var buttons := {}


func _preset(level: int):
	game.s = _vault(level)
	game.load_state()
	_focus_vault()


func _controls():
	selector = UI.row(game.board, 7)
	selector.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	selector.grow_vertical = Control.GROW_DIRECTION_BEGIN
	selector.offset_left = 20
	selector.offset_bottom = -15
	for level in LEVELS:
		var caption := "%d 级 · %d 只" % [level, G.guard_limit(level)]
		var b := UI.btn(selector, caption, _preset.bind(level), 118, 40, "quiet", 17)
		b.tooltip_text = "重置试玩地图，查看 %d 级满员宝库" % level
		b.toggle_mode = true
		b.add_theme_stylebox_override("pressed", UI.box(UI.GOLD, Color("#ffdf95"), 5, 10, 0))
		b.add_theme_color_override("font_pressed_color", UI.INK)
		buttons[level] = b


func _update_controls():
	selector.visible = game.u.mode == "plan" and game.u.tool == "look" and not game.windows.visible() and not game.hud.toast.visible
	if selector.visible:
		var c: Dictionary = game.s.cells[7]
		for level in LEVELS:
			var match_level: bool = c.room == "chest" and game.s.levels.chest == level
			buttons[level].set_pressed_no_signal(match_level and G.foes(c).size() == G.guard_limit(level))


func _play():
	seed(417)
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.try_party(6)
	game.rehearsal.hint = "左下角切换宝库会重置试玩布局。点「开门探险」跟随四人小队。"
	root.title = "勇闯地下城 · 扩建试玩（不存档）"
	var interactive := "--preview" in OS.get_cmdline_user_args()
	var filming := "--record" in OS.get_cmdline_user_args()
	game.set_process(interactive or filming)
	game.audio.enabled = filming
	_controls()
	await _wait()
	_preset(8 if interactive else 1)
	_update_controls()
	if interactive:
		var playing := false
		while game.rehearsal:
			if game.u.mode == "play" and not playing and game.u.follow < 0:
				game.select_hero(0)
			playing = game.u.mode == "play"
			_update_controls()
			await process_frame
		quit()
		return
	await _wait()
	for level in LEVELS:
		if level != 1 or not filming:
			await _click(buttons[level])
			_update_controls()
		_check(game.s.levels.chest == level and game.day.map[7].mobs.size() == G.guard_limit(level), "Preset %d" % level)
		if filming:
			await create_timer(2.1).timeout
	selector.hide()
	game.start_day()
	game.select_hero(0)
	while game.u.mode == "play" and game.day.time < 70:
		if game.day.team[0].phase == "exit":
			game.reset_camera()
		if filming:
			await process_frame
		else:
			game._process(1.0 / 30.0)
	_check(game.u.mode == "report" and game.day.map[7].open and game.day.gold == 95, "Complete trial")
	if filming:
		await create_timer(2.0).timeout
	game.end_trial()
	_check(game.s.round == 1 and game.s.gold == 0, "Restore original run")
	print("Vault preview checks finished. Failures = ", failures)
	quit(1 if failures else 0)
