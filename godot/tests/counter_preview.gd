extends "res://tests/aim_preview.gd"
## One guarded bow, one unpressed plate, and a rogue leading the party.


func _play():
	await _preview("拆板反击", "调整反击", "plate", 6)


func _lab() -> Dictionary:
	var s := Lab.crowd(_check)
	_check(not G.edit_link(s, 7, "item:0", 3, {"aim":"zone", "priority":"disarm", "counter":true, "interval":2}), "Guard with the fourth link")
	return s


func _wave_hint(wave: int) -> String:
	if wave == 6:
		return "留意盗贼中箭后的路线。她会先去拆反击的墙弩，再回来拆压力板。点「调整反击」可关闭反击，对比同一队的走位。"
	return "没人拆板时按原设置联动。全队进入蓝区后关门，再放毒雾、射箭。"


func _controls_test():
	var panel = editor.timing
	_check(panel.current == 3 and panel.counter_button.visible and panel.target.counter, "Open the guarded bow")
	await _click(panel.counter_button)
	_check(not panel.target.has("counter") and not panel.counter_play.visible and panel.target.priority == "disarm", "Disabling protection preserves the ordinary priority")
	await _click(editor.undo_button)
	_check(panel.target.get("counter") and panel.counter_play.visible and panel.target.delay == 20, "Undo restores counterfire")
	await _click(panel.rows[2].button)
	_check(not panel.counter_button.visible, "Poison has no counter switch")
	await _click(panel.rows[3].button)
	_check(panel.down.get_global_rect().end.x <= game.size.x - 16 and editor.tray.get_global_rect().end.y <= game.size.y - 14, "Controls fit with the priority and burst settings")
	var label: Label = panel.rows[3].nameplate
	_check(label.get_theme_font("font").get_string_size(label.text, UI.CENTER, -1, label.get_theme_font_size("font_size")).x <= label.size.x, "Show priority and shot count without clipping")
	if shots: await _shot("counter")
	var copy: Dictionary = editor.draft.duplicate(true)
	await _click(panel.counter_play)
	panel.set_process(false)
	panel._process(maxf(0.0, 0.17 - panel.sim.time))
	_check(panel.testing_counter and panel.plate.work > 0 and panel.floor_data.arrows and not panel.plate.hits, "Practice fires before contact")
	_check(not panel.floor_data.clouds and not panel.plate.has("waiting") and panel.floor_data.gates.all(func(g): return not g.timer), "Preview does not simulate stepping on the plate")
	if shots: await _shot("counter-practice")
	panel._process(0.75)
	_check(not panel.plate.work and not panel.plate.disarmed and panel.sim.team[0].has("disarm_route"), "Practice bolt interrupts disarm and sends the thief to the bow")
	for i in 60:
		panel._process(0.1)
		if panel.plate.disarmed:
			break
	_check(panel.floor_data.bows[0].disarmed and panel.plate.disarmed, "Practice also demonstrates the return to the plate")
	await _click(panel.play)
	_check(not panel.sim and not panel.testing_counter and panel.counter_play.visible and editor.draft == copy, "Practice leaves no state behind")
	await _click(panel.play)
	_check(not panel.testing_counter and panel.plate.has("sequence"), "Ordinary post-trigger preview still works")
	await _click(panel.play)
	await _click(editor.apply_button)
	_refresh()
	_check(G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Apply and restore the layout")


func _test_run(wave: int):
	# Replay with the same team but the switch off for comparison.
	var guarding: bool = game.s.cells[7].layout.items[0].links[3].get("counter", false)
	game.start_day()
	game.select_hero(0)
	_refresh()
	var day = game.day
	var c: Dictionary = day.map[7]
	var h: Dictionary = day.team[0]
	var plate: Dictionary = c.spikes[0]
	var seen := {}
	while game.u.mode == "play" and day.time < 45:
		if h.disarming and is_same(h.get("job"), plate) and not seen.has("work"):
			seen.work = true
			_check(not plate.hits and not plate.has("waiting") and not c.clouds, "The thief reaches the plate before a press")
			_check(bool(c.arrows.size()) == guarding, "First work and release coincide only when enabled")
		if guarding and h.disarming and c.arrows and plate.work > 0.15 and not seen.has("shot"):
			seen.shot = true
			if shots: await _shot("counter-live")
		if h.has("evade") and h.evade.kind == "bow" and not plate.work:
			seen.interrupted = true
		if h.disarming and is_same(h.get("job"), c.bows[0]) and h.pose_p > 0.45 and not seen.has("bow"):
			seen.bow = true
			_check(seen.has("interrupted") and not plate.disarmed and not plate.work, "Reach the firing bow after the interruption")
			if shots: await _shot("counter-bow")
		if plate.work > 0.4 and c.bows[0].disarmed and not seen.has("return"):
			seen["return"] = true
			_check(seen.has("bow") and h.disarming and is_same(h.job, plate), "Return to work on the original plate")
			if shots: await _shot("counter-return")
		game._process(1.0 / 120)
	_check(game.u.mode == "report" and seen.has("work"), "Thief attempts the disarm and expedition finishes")
	if guarding:
		_check(seen.has("shot") and seen.has("interrupted") and h.log.has("拆板反击 · 4 号墙弩"), "Counterfire strikes the rogue in a real expedition")
		_check(seen.has("return") and plate.disarmed and h.hp > 0 and h.log.count("拆除墙弩") == 1 and h.log.count("拆除压力板") == 1, "The rogue survives and disarms both devices")
		_workbench()
		await _wait()
		await _click(editor.timing.counter_button)
		await _click(editor.apply_button)
	else:
		_check(plate.disarmed and not plate.hits and h.hp == h.max and not seen.has("interrupted") and not c.bows[0].disarmed, "Without counterfire the rogue never seeks the bow")
	_refresh()
