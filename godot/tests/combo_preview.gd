extends "res://tests/trap_preview.gd"
## The two squads share an editable room. No scripting of footsteps,
## damage or trap timing: all results come from the expedition simulator.
const DEVICES := [
	[-91,16,"poison",0], [-62,66,"ice",0],
	[2,-56,"push",0], [44,-94,"push",1], [92,-90,"spike",0]
]


func _wave_hint(wave: int) -> String:
	if wave == 5:
		return "开门跟随狂战士。左边弯道有毒雾和冰冻，右边两块推板连着地刺。"
	return "开门观察盗贼能否拆掉连锁。点「改装陷阱」可调整推板方向。"


func _lab() -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	s.round = 5
	s.gold = 600
	s.earned = 600
	s.levels.chest = 8
	s.levels.trap = 2
	for k in G.TYPES:
		s.stock[k] = 0
	s.stock.chest = 2
	s.stock.trap = 9
	s.stock.wolf = 2
	s.stock.bat = 2
	G.move(s,5,6)
	G.move(s,9,8)
	G.road(s,6,7)
	G.road(s,7,8)
	_check(G.place(s,7,"chest") and G.place(s,7,"wolf"), "Build guarded room")
	_check(G.decorate(s,7,"guard:0",Maze.project(POSTS[2])), "Guard the exit")
	_check(not G.set_walls(s,7,_preset()), "Two bends")
	for i in DEVICES.size():
		var d: Array = DEVICES[i]
		_check(G.decorate(s,7,"trap",Maze.project(Vector2(d[0],d[1])).round()), "Lay plate %d" % i)
		_check(G.configure_trap(s,7,"item:%d" % i,d[2],d[3]), "Install " + d[2])
	return s


func _workbench(focus := "push"):
	if game.u.mode == "report":
		_select_wave(game.s.round)
	var i := 7
	if not G.editable(game.s.cells[i]):
		for j in 20:
			if G.editable(game.s.cells[j]):
				i = j
				break
	if not G.editable(game.s.cells[i]):
		game.flash("先放置一间房或一只守卫，再改装陷阱。")
		return
	editor.open(i)
	for key in editor.entries:
		if editor.entries[key].get("effect") == focus:
			editor.selected = key
			editor._refresh()
			break
	_refresh()


func _plate_point(i: int) -> Vector2:
	return editor.stage.global_position + editor.origin + editor.room.pieces[i].pos * editor.zoom


func _controls_test():
	_check(editor.selected == "item:2" and editor.launches["item:2"].names == ["推板", "地刺"], "The arrows predict both contacts")
	if shots: await _shot("combo-layout")
	if filming:
		await create_timer(2.2).timeout
	await _click(_plate_point(0))
	_check(editor.trap_effect == "poison", "Select the cloud")
	if filming: await create_timer(1.2).timeout
	await _click(_plate_point(1))
	_check(editor.trap_effect == "ice", "Select ice")
	if filming: await create_timer(1.2).timeout
	await _click(_plate_point(2))
	await _click(editor.rotate_button)
	_check(editor.trap_dir == 1 and editor.launches["item:2"].names.is_empty(), "Rotation breaks the relay")
	if filming: await create_timer(1.2).timeout
	await _click(editor.palette.arrows[0])
	_check(editor.launches["item:2"].names == ["推板", "地刺"], "Point the launcher back")
	if not filming:
		await _click(editor.trap_buttons.ice)
		_check(editor.room.pieces[2].effect == "ice", "Swap without consuming a card")
		await _click(editor.undo_button)
		_check(editor.room.pieces[2].effect == "push" and editor.draft.stock.trap == 4, "Undo keeps the card count")
		await _click(_plate_point(3))
		var event := InputEventKey.new()
		event.keycode = KEY_R
		event.pressed = true
		root.push_input(event,true)
		await _wait()
		_check(editor.trap_dir == 2, "R rotates one step")
		await _click(editor.palette.arrows[1])
		await _click(_plate_point(2))
	if filming: await create_timer(1.8).timeout
	await _click(editor.apply_button)
	_refresh()
	_check(game.day.map[7].spikes.size() == 5 and game.s.stock.trap == 4, "Mixed devices ready")
	_check(G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Save the setup")
	if not filming:
		game.show_upgrade("trap", 7)
		await _shot("combo-upgrade")
		_check(game.windows.buy.get_global_rect().end.y < game.size.y, "Trap upgrade fits")
		await _click(game.windows.close_button)
		game.guide()
		await _shot("combo-guide")
		_check(game.windows.close_button.global_position.y >= 0, "Guide fits")
		await _click(game.windows.close_button)
	if filming: await create_timer(1.4).timeout


func _test_run(wave: int):
	game.start_day()
	game.select_hero(0)
	_refresh()
	var c: Dictionary = game.day.map[7]
	var observed := {}
	var h: Dictionary = game.day.team[0]
	while game.u.mode == "play" and game.day.time < 60:
		if not observed.has("both") and h.frost > 0 and h.poison > 0 and game.day.time >= 2.36:
			observed.both = true
			if shots: await _shot("combo-cold")
		# A slowed leader can be overtaken before the second bend.
		if not observed.has("push") and c.spikes[3].hits and game.day.team[c.spikes[3].hits[0]].push_time > 0:
			observed.push = c.spikes[3].hits[0]
			if shots: await _shot("combo-push")
		if not observed.has("relay") and observed.get("push", -1) in c.spikes[4].hits and c.spikes[4].p < 0.78:
			observed.relay = true
			if shots: await _shot("combo-chain")
		if filming:
			var t: float = game.day.time
			game.rate = 0.5 if (t > 1.35 and t < 3.25) or (t > 5.9 and t < 7.8) else (2.0 if t > 8.0 else 1.0)
			await process_frame
		else:
			game._process(1.0/30)
	_check(game.u.mode == "report" and c.open and c.cleared, "Dungeon resolved")
	if wave == 5:
		_check(observed.size() == 3 and c.spikes.slice(0, 2).all(func(p): return p.hits == [0]) and c.spikes.slice(2).all(func(p): return p.hits == [observed.push]), "Slow and poison the leader, one visitor takes both launchers and the spikes")
	else:
		_check(c.spikes.all(func(p): return p.hits.is_empty() and p.disarmed), "The thief dismantles all five devices")
	print("Combo wave ", wave, " hits ", c.spikes.map(func(p): return p.hits), " leader ", h.hp, " gold ", game.day.gold)
	game.rate = 1.0
	_refresh()
	if filming: await create_timer(1.6).timeout


func _play():
	await _preview("连锁陷阱", "改装陷阱", "push")


func _preview(title: String, edit: String, focus: String, first_wave := 5):
	seed(7133)
	filming = "--record" in OS.get_cmdline_user_args()
	var interactive := "--preview" in OS.get_cmdline_user_args()
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(interactive or filming)
	game.try_party(5)
	game.audio.enabled = filming
	game.s = _lab()
	editor = game.editor
	root.title = "勇闯地下城 · %s试玩（不存档）" % title
	waves = {5:"狂战士  ·  闯阵", 6:"盗贼  ·  拆除"}
	_controls()
	UI.btn(selector, edit, _workbench.bind(focus), 128, 40, "mint", 17)
	await _wait()
	_select_wave(first_wave)
	await _wait()
	_workbench(focus)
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
	await _controls_test()
	await _test_run(first_wave)
	if not filming:
		await _wait()
		await _click(buttons[6])
		_check(game.s.round == 6 and game.s.gold == 600 and game.day.map[7].danger_rev == 0, "Replay with new party")
		await _test_run(6)
	game.end_trial()
	_check(game.s.round == 1 and game.s.gold == 0, "Separate campaign")
	print(title, " preview checks finished. Failures = ", failures)
	quit(1 if failures else 0)
