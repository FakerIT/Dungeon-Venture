extends "res://tests/combo_preview.gd"
## Interactive play starts with the circuit connected. The UI test / film
## builds the very same circuit from scratch using the real wiring tools.
const Lab = preload("res://tests/wire_lab.gd")


func _play():
	await _preview("机关联动", "调整连线", "plate")


func _wave_hint(wave: int) -> String:
	if wave == 5:
		return "开门跟随狂战士。看队友进门、双闸落下、毒雾扩散，最后墙弩连射。"
	return "开门观察盗贼拆除压力板。点「调整连线」可改装，再换队试闯。"


func _lab() -> Dictionary:
	return Lab.timed(_check, "--preview" in OS.get_cmdline_user_args())


func _workbench(focus := "plate"):
	super._workbench(focus)
	if editor.visible and editor.palette.timing_button.is_visible_in_tree():
		editor.timing.open()


func _controls_test():
	_check(editor.selected == "item:0", "Choose the switch")
	if not filming:
		await _click(editor.trap_buttons.spike)
		await _click(editor.trap_buttons.plate)
	_check(editor.trap_effect == "plate", "Pressure plate tool")
	if filming: await create_timer(1.6).timeout
	await _click(editor.link_buttons.gate)
	for x in [-3,2]:
		await _draw_path([Vector2i(x,-1), Vector2i(x,1)])
		if filming: await create_timer(0.72).timeout
	_check(editor.room.pieces[0].links.size() == 2, "Drag both shutters")
	await _click(editor.link_buttons.bow)
	var wall := (_point(Vector2i(-1,-3)) + _point(Vector2i(0,-3))) * 0.5
	_move(wall)
	if filming: await create_timer(1.25).timeout
	await _click(wall)
	_check(editor.room.pieces[0].links.size() == 3, "Install crossbow")
	if filming: await create_timer(0.8).timeout
	await _click(editor.link_buttons.gas)
	_move(_plate_point(1))
	if filming: await create_timer(1.3).timeout
	await _click(_plate_point(1))
	await _click(editor.link_buttons.gas)
	if not filming:
		await _click(editor.palette.unlink[0])
		_check(editor.room.pieces[0].links.size() == 3, "Disconnect gate")
		await _click(editor.undo_button)
	_check(editor.room.pieces[0].links.size() == 4, "Restore all four links")
	if shots: await _shot("timing-wiring")
	if filming: await create_timer(1.0).timeout
	await _timing_test()
	await _click(editor.apply_button)
	_refresh()
	var lab := Lab.timed(_check)
	_check(game.s.cells == lab.cells and game.s.stock == lab.stock, "Same configuration and stock as the interactive lab")
	_check(G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Save and reload the links")
	if filming: await create_timer(1.2).timeout


func _timing_test():
	var panel = editor.timing
	await _click(editor.palette.timing_button)
	_check(panel.visible and panel.up.disabled and not editor.wire.mode, "Inspect the first step")
	if filming: await create_timer(1.0).timeout
	var delay: Dictionary = panel.controls.delay.buttons
	await _click(delay[10])
	await _click(delay[-1])
	await _click(panel.rows[3].button)
	if filming: await create_timer(0.7).timeout
	await _click(panel.up)
	_check(panel.current == 2 and panel.target.kind == "gas", "Move vent ahead of bow")
	if not filming:
		await _click(panel.down)
		await _click(editor.undo_button)
		_check(panel.visible and panel.current == 2 and panel.target.kind == "gas", "Undo keeps the same target")
	for i in 3:
		await _click(delay[1])
	if filming: await create_timer(0.75).timeout
	await _click(panel.rows[3].button)
	_check(panel.down.disabled and panel.controls.interval.buttons[1].disabled, "Last step, no interval until burst enabled")
	for i in 2:
		await _click(delay[10])
		await _click(panel.controls.shots.buttons[1])
	await _click(panel.controls.interval.buttons[-1])
	_check(editor.entries["item:0"].links == Lab.TIMED_LINKS, "Delays and shot spacing applied independently")
	_check(is_equal_approx(panel.rows[3].start, 3.2), "Cumulative launch time")
	if not filming:
		await _click(panel.trigger.buttons[3])
		_check(panel.trigger.mode == 3 and panel.trigger.area.size() == 4, "Choose the two gates for three simultaneous visitors")
		_check(is_equal_approx(panel.rows[3].start, 2.3), "Threshold replaces gate delay only")
		await _click(panel.trigger.buttons["all"])
		_check(panel.trigger.mode == "all", "Switch to full squad")
		await _click(editor.undo_button)
		_check(panel.trigger.mode == 3, "Undo restores the fixed number")
		await _click(panel.trigger.buttons[0])
		_check(panel.trigger.mode == null and is_equal_approx(panel.rows[3].start, 3.2), "Clock mode restores planned timing")
	if shots: await _shot("timing-editor")
	if filming: await create_timer(1.7).timeout
	var draft: Dictionary = editor.draft.duplicate(true)
	await _click(panel.play)
	if filming:
		await create_timer(5.6).timeout
	else:
		panel.set_process(false)
		panel._process(1.25)
		_check(panel.floor_data.gates.all(func(g): return g.timer > 0) and panel.floor_data.clouds.size() == 1, "Preview closes gates and releases gas")
		panel._process(2.0)
		_check(not panel.floor_data.arrows.is_empty(), "Preview fires a real bolt")
		if shots: await _shot("timing-test")
		await _click(panel.play)
	_check(not panel.sim and draft == editor.draft and game.s.cells[7].layout.items[0].get("links", []).is_empty(), "Preview never alters draft or campaign")


func _test_run(wave: int):
	game.start_day()
	game.select_hero(0)
	_refresh()
	var c: Dictionary = game.day.map[7]
	var h: Dictionary = game.day.team[0]
	var seen := {}
	var launches := []
	var record := func(sound):
		if sound == "bow":
			launches.append(game.day.time)
	game.day.sound.connect(record)
	while game.u.mode == "play" and game.day.time < 40:
		var t: float = game.day.time
		if not seen.has("delay") and c.spikes[0].has("next_in") and not c.gates[0].timer and t > 2.75:
			seen.delay = true
			_check(not c.clouds and not c.arrows, "Followers enter before doors close")
			if shots: await _shot("timing-wait")
		if not seen.has("arrow") and c.arrows.size() == 2 and c.clouds:
			seen.arrow = true
			if shots: await _shot("timing-volley")
		if not seen.has("locked") and h.gate_wait and t > 4.08 and h.poison > 0:
			seen.locked = true
			_check(c.gates.all(func(g): return g.timer > 0) and game.day.team.all(func(v): return v.poison > 0), "Entire party behind closed gates in cloud")
			if shots: await _shot("timing-locked")
		if not seen.has("free") and seen.has("locked") and not h.gate_wait and t >= 6.42:
			seen.free = true
			if shots: await _shot("timing-open")
		if not seen.has("pick") and h.disarming and h.pose_p > 0.55:
			seen.pick = true
			if shots: await _shot("timing-disarm")
		if filming:
			game.rate = 0.25 if t >= 5.35 and t < 6.42 else (2.0 if t >= 6.55 else 1.0)
			await process_frame
		else:
			game._process(1.0/30.0)
	game.day.sound.disconnect(record)
	_check(game.u.mode == "report" and c.open, "Party escapes and opens the treasure")
	if wave == 5:
		_check(seen.has("delay") and seen.has("arrow") and seen.has("locked") and seen.has("free"), "Wait, trap, fire and release")
		_check(launches.size() == 3 and is_equal_approx(launches[2] - launches[0], 0.6), "The bow fires the entire burst even after a sidestep")
		_check(h.hp == h.max - 5 and game.day.team[2].log.count("墙弩 −4") == 1 and game.day.team[1].log.count("墙弩 −4") == 1, "Poison persists and the rear guard evades follow-up bolts")
	else:
		_check(seen.size() == 1 and seen.has("pick") and c.spikes.all(func(p): return p.disarmed and not p.hits), "Rogue disconnects the trap")
	print("Wave ", wave, " ", seen, " leader HP ", h.hp)
	game.rate = 1.0
	_refresh()
	if filming: await create_timer(1.4).timeout
