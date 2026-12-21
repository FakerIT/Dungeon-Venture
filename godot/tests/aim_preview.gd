extends "res://tests/wire_preview.gd"
## Compare two real expeditions. Only the selected bow's aim changes.
const AimLab = preload("res://tests/aim_lab.gd")


func _play():
	await _preview("墙弩瞄准", "调整瞄准", "plate")


func _lab() -> Dictionary:
	return AimLab.build(_check)


func _controls():
	waves = {5:"三人同行", 8:"四人同行", 6:"盗贼拆除"}
	super._controls()
	for b in buttons.values():
		b.custom_minimum_size.x = 120


func _workbench(focus := "plate"):
	super._workbench(focus)
	if editor.visible and editor.timing.visible:
		for i in editor.entries[editor.selected].links.size():
			if editor.entries[editor.selected].links[i].kind == "bow":
				editor.timing.select(i)
				break


func _wave_hint(wave: int) -> String:
	if wave == 6:
		return "盗贼会尝试拆除压力板。点「调整瞄准」可修改墙弩设置。"
	return "点「开门探险」观察连射。金色准星标出发箭时的瞄准位置，勇者移开后弩箭仍沿直线飞行。"


func _controls_test():
	var panel = editor.timing
	_check(panel.visible and panel.aim_row.visible and panel.target.aim == "zone", "Open at a bow watching the gates")
	_check(panel.trigger.timeout == 50 and panel.trigger.area.size() == 4, "Use the whole party and the five second limit")
	if not filming:
		await _click(panel.trigger.buttons[0])
		_check(panel.priority_row.visible and editor.tray.get_global_rect().end.y <= game.size.y - 14, "Priority controls fit a timed four-link circuit")
		await _click(editor.undo_button)
		await _click(panel.aim_buttons.contact)
		_check(not panel.target.has("aim") and panel.target.shots == 5, "Restore legacy mode without changing the burst")
		await _click(editor.undo_button)
		_check(panel.current == 3 and panel.target.aim == "zone", "Undo aim change on this bow")
		await _click(panel.rows[2].button)
		_check(not panel.aim_row.visible, "A poison vent has no sight control")
		await _click(panel.rows[3].button)
	await _click(panel.aim_buttons.plate)
	_check(panel.target.aim == "plate", "Fixed plate center")
	if filming: await create_timer(1.6).timeout
	if shots: await _shot("aim-fixed")
	await _click(editor.apply_button)
	_refresh()
	_check(game.s.cells == AimLab.build(_check, "plate").cells, "Apply fixed aim")


func _test_run(wave: int):
	if wave == 6:
		await _expedition("disarm")
		return
	await _expedition("plate")
	_workbench()
	await _wait()
	var panel = editor.timing
	_check(panel.target.aim == "plate", "Reopen in fixed mode")
	if filming: await create_timer(0.85).timeout
	await _click(panel.aim_buttons.zone)
	_check(panel.target.aim == "zone" and panel.target.interval == 6, "Reacquire for each bolt")
	_check(editor.tray.get_global_rect().end.y <= game.size.y - 14 and panel.aim_buttons.zone.get_global_rect().end.x <= game.size.x - 16, "Full tray and aim buttons fit at design size")
	if shots: await _shot("aim-zone")
	if filming: await create_timer(1.65).timeout
	var before: Dictionary = editor.draft.duplicate(true)
	await _click(panel.play)
	_check(panel.dummies.size() == 1, "Place a moving target in the paired zone")
	if filming:
		await create_timer(4.5).timeout
	else:
		panel.set_process(false)
		var bow: Dictionary = panel.floor_data.bows[0]
		panel._process(0.55)
		var first: Vector2 = bow.get("mark", Vector2.INF)
		_check(first.is_finite() and panel.floor_data.arrows.size() == 1, "Training shot at a real moving target")
		if shots: await _shot("aim-practice")
		panel._process(0.6)
		_check(bow.has("mark") and bow.mark.distance_to(first) > 2, "Aim changes between test shots")
		await _click(panel.play)
	_check(not panel.sim and before == editor.draft and game.s.cells[7].layout.items[0].links[3].aim == "plate", "Practice has no effect on real targets or saved state")
	await _click(editor.apply_button)
	_refresh()
	_check(game.s.cells == _lab().cells and G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Save the aim without affecting anything else")
	await _expedition("zone")


func _expedition(mode: String):
	if filming: await create_timer(0.85).timeout
	game.start_day()
	game.select_hero(0)
	_refresh()
	var day = game.day
	var c: Dictionary = day.map[7]
	var bow: Dictionary = c.bows[0]
	var targets := []
	var times := []
	var gates := []
	var record := func(key):
		if key == "gate":
			gates.append(day.time)
		elif key == "bow":
			times.append(day.time)
			targets.append(bow.aim)
	day.sound.connect(record)
	var seen := {}
	while game.u.mode == "play" and day.time < 35:
		if mode == "zone" and times.size() == 1 and bow.has("mark") and day.time > times[0] + 0.14 and not seen.has("first"):
			seen.first = true
			_check(bow.mark == targets[0] and bow.mark.distance_to(day.team[0].local_pos) > 3, "The first mark stays behind as the leader evades")
			if shots: await _shot("aim-dodge")
		if mode == "zone" and times.size() == 3 and not seen.has("next") and day.time > times[2] + 0.07:
			seen.next = true
			if shots: await _shot("aim-reacquire")
		if filming:
			var elapsed: float = day.time - gates[0] if gates else -1.0
			game.rate = 0.4 if elapsed > 0.15 and elapsed < 3.25 else (3.0 if elapsed >= 3.25 else 1.0)
			await process_frame
		else:
			game._process(1.0 / 60)
	day.sound.disconnect(record)
	_check(game.u.mode == "report" and c.open, "Finish the expedition")
	var hits := 0
	for h in day.team:
		hits += h.log.count("墙弩 −3")
	if mode == "disarm":
		_check(not times and not gates and c.spikes[0].disarmed, "Disarming prevents all shots")
	else:
		_check(times.size() == 5 and gates.size() == 2, "Both modes use the same full burst")
		for i in times.size():
			_check(is_equal_approx(times[i] - gates[0], 0.5 + i * 0.6), "Release time is unchanged")
		if mode == "plate":
			_check(targets.all(func(p): return p == c.spikes[0].pos) and hits == 0, "Five straight shots at the center miss the dispersed party")
		else:
			_check(seen.has("first") and hits == 4 and targets.size() == 5, "One of five aimed bolts misses")
			for p in targets:
				_check(targets.count(p) == 1, "Five different release positions")
	print("Bow ", mode, " shots ", times.size(), " hits ", hits, " targets ", targets)
	game.rate = 1.0
	_refresh()
	if filming: await create_timer(0.85).timeout
