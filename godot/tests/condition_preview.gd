extends "res://tests/wire_preview.gd"
## Keep one circuit and change either the requirement or the visiting squad.
## All foot positions, gate timings, clouds and shots come from Day.tick.


func _play():
	await _preview("人数触发", "调整条件", "plate", 8)


func _lab() -> Dictionary:
	return Lab.crowd(_check)


func _controls():
	waves = {2:"两人队", 5:"三人队", 8:"四人队", 6:"盗贼拆除"}
	super._controls()
	for b in buttons.values():
		b.custom_minimum_size.x = 114


func _wave_hint(wave: int) -> String:
	if wave == 6:
		return "盗贼会提前拆掉压力板。换队会保留机关和人数条件。"
	return "点击「开门探险」观察两门之间的人数。换队保留布置，点「调整条件」可以改关门时机。"


func _controls_test():
	var panel = editor.timing
	_check(panel.visible and panel.trigger.mode == "all", "Start on the all-party condition")
	_check(panel.trigger.area.size() == 4 and not panel.controls.delay.row.visible, "Show the two doors as a pair")
	if shots:
		var area: PackedVector2Array = editor.wire.coverage[["item:0", "item:1"]]
		for point in area:
			_check(absf(Maze.uv(point).x + 12) <= 52.01, "Gas preview stops at the closed shutters")
	_check(not panel.down.visible and not panel.up.visible, "Cannot detach a paired gate by moving it")
	if shots: await _shot("condition-all")
	if filming: await create_timer(1.8).timeout
	await _click(panel.trigger.buttons[3])
	_check(panel.trigger.mode == 3 and editor.entries["item:0"].condition == 3, "Change to a three-person ambush")
	if shots: await _shot("condition-three")
	if filming: await create_timer(1.6).timeout
	await _click(panel.rows[2].button)
	_check(panel.up.disabled and not panel.down.disabled and is_equal_approx(panel.rows[2].start, 0.3), "Gas follows gate closure")
	await _click(panel.rows[3].button)
	_check(is_equal_approx(panel.rows[3].start, 2.3) and panel.target.shots == 3, "Preserve burst after gas")
	if shots: await _shot("condition-editor")
	if filming: await create_timer(1.8).timeout
	if not filming:
		var before: Dictionary = editor.draft.duplicate(true)
		await _click(panel.play)
		panel.set_process(false)
		_check(panel.floor_data.gates.all(func(g): return g.timer > 0) and not panel.plate.has("waiting"), "Preview starts with occupied zone")
		panel._process(0.35)
		_check(panel.floor_data.clouds.size() == 1 and before == editor.draft, "Preview honors post-gate timing")
		await _click(panel.play)
		await _click(panel.back)
		await _click(editor.palette.unlink[0])
		_check(editor.entries["item:0"].condition == null, "Taking a gate away cancels the condition")
		await _click(editor.undo_button)
		await _click(editor.palette.timing_button)
		_check(panel.trigger.mode == 3, "Undo restores gate pair and condition")
	await _click(editor.apply_button)
	_refresh()
	_check(game.s.cells == Lab.crowd(_check, 3).cells and G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Save the fixed count and order")


func _test_run(wave: int):
	if wave == 6:
		await _expedition(0, "disarm")
		return
	var first: float = await _expedition(3, "three")
	_workbench("plate")
	await _wait()
	_check(editor.timing.trigger.mode == 3, "Reopening keeps fixed count")
	if filming: await create_timer(0.9).timeout
	await _click(editor.timing.trigger.buttons["all"])
	if filming: await create_timer(1.6).timeout
	await _click(editor.apply_button)
	_refresh()
	var second: float = await _expedition(4, "all")
	_check(second > first + 0.2, "Same four visitors, later closure when waiting for everyone")
	if not filming:
		for alternate in [2, 5]:
			await _click(buttons[alternate])
			_check(game.s.cells[7].layout.items[0].condition == "all", "New party keeps setting")
			await _expedition(game.day.team.size(), str(alternate))


func _expedition(expected: int, tag: String) -> float:
	if filming: await create_timer(0.8).timeout
	game.start_day()
	game.select_hero(0)
	_refresh()
	var day = game.day
	var room: Dictionary = day.map[7]
	var plate: Dictionary = room.spikes[0]
	var moments := {"gate":[], "poison":[], "bow":[]}
	var record := func(key):
		if key in moments:
			moments[key].append(day.time)
	day.sound.connect(record)
	var seen := {}
	while game.u.mode == "play" and day.time < 50:
		if plate.has("waiting") and not seen.has("waiting") and plate.waiting.inside == expected - 1 and (tag != "all" or day.time >= 2.90):
			seen.waiting = true
			_check(not room.clouds and not room.arrows and not moments.gate, "Hold the circuit while waiting")
			if shots and tag == "all": await _shot("condition-wait")
		if not seen.has("closed") and room.gates[0].timer > 0:
			seen.closed = true
			var count := 0
			for hero in day.team:
				if G.Day.Wires.present(hero, 7) and Geometry2D.is_point_in_polygon(hero.local_pos, plate.zone):
					count += 1
			_check(count == expected and room.gates[1].timer == room.gates[0].timer, "Both gates closed around %d visitors" % expected)
		if not seen.has("cloud") and room.clouds and room.clouds[0].timer < 3.5:
			seen.cloud = true
			if tag in ["all", "three"]:
				_check(room.spikes[1].hits.size() >= 2, "The cloud reaches trapped visitors before the doors reopen")
			if shots and tag in ["all", "three"]: await _shot("condition-locked-" + tag)
		if filming:
			var t: float = day.time
			game.rate = 0.35 if t > 2.15 and not moments.gate else (0.5 if room.arrows else (3.0 if t > 6.5 else 1.0))
			await process_frame
		else:
			game._process(1.0 / 60)
	day.sound.disconnect(record)
	_check(game.u.mode == "report" and room.open, "Expedition finishes with open treasure")
	if not expected:
		_check(plate.disarmed and not moments.gate and not moments.bow and not moments.poison, "Rogue disarms the circuit")
	else:
		_check(moments.gate.size() == 2 and moments.poison.size() > 0 and moments.bow.size() == 3, "One gas and one volley")
		if moments.gate and moments.poison and moments.bow:
			var start: float = moments.gate[0]
			_check(is_equal_approx(moments.poison[0] - start, 0.3), "Gas clock begins at the gate")
			for j in moments.bow.size():
				_check(is_equal_approx(moments.bow[j] - start, 2.3 + j * 0.3), "Burst clock follows gas")
		if tag in ["all", "three"]:
			var hits := 0
			for h in day.team:
				hits += h.log.count("墙弩 −3")
			_check(hits == (1 if tag == "all" else 2) and seen.has("cloud"), "Visitors sidestep the volley, only physical collisions deal damage")
		if tag == "all":
			_check(seen.has("waiting"), "Show three of four inside while the rear visitor approaches")
	print("Party ", day.team.size(), " / ", tag, " ", moments)
	game.rate = 1.0
	_refresh()
	if filming: await create_timer(0.85).timeout
	return moments.gate[0] if moments.gate else 0.0
