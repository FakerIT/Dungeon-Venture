extends "res://tests/wire_preview.gd"
## The same plate sees a split party, an early arrival and a disarming rogue.
## Normal expedition logic controls all paths, countdowns and device hits.
const TimeoutLab = preload("res://tests/timeout_lab.gd")


func _play():
	await _preview("最长等待", "调整等待", "plate", 2)


func _lab() -> Dictionary:
	return TimeoutLab.split(_check)


func _controls():
	waves = {2:"两人分路", 5:"三人同行", 6:"盗贼拆除"}
	super._controls()
	for b in buttons.values():
		b.custom_minimum_size.x = 124


func _wave_hint(wave: int) -> String:
	if wave == 2:
		return "游侠走旁路，骑士独自进宝库。点击「开门探险」看等待超时后如何关门、放雾、连射。"
	if wave == 5:
		return "三名勇者都走宝库。全队进入蓝色区域后立即关门，沿用相同的毒雾和墙弩延迟。"
	return "盗贼会提前拆除压力板。换队保留布置，点「调整等待」可以修改触发条件和时限。"


func _controls_test():
	var panel = editor.timing
	var trigger = panel.trigger
	var limit: Dictionary = trigger.limit_buttons
	_check(panel.visible and trigger.mode == "all" and trigger.timeout == 50, "Five-second limit on the whole party")
	if not filming:
		await _click(limit[10])
		await _click(limit[-1])
		_check(trigger.timeout == 59, "Adjust by seconds and tenths")
		await _click(limit[1])
		await _click(limit[-10])
		await _click(trigger.buttons[3])
		_check(trigger.timeout == 50 and trigger.mode == 3, "Changing headcount keeps the wait")
		await _click(trigger.buttons[0])
		_check(not trigger.limit_row.visible and not trigger.timeout, "Plain timer clears the limit")
		await _click(editor.undo_button)
		_check(trigger.limit_row.visible and trigger.timeout == 50, "Undo restores the limit")
		await _click(trigger.buttons["all"])
	await _click(limit[0])
	_check(not trigger.timeout and limit[0].text == "不限", "Switch off the limit")
	if filming: await create_timer(1.0).timeout
	await _click(limit[0])
	_check(trigger.timeout == 50 and trigger.mode == "all", "Restore five-second preset")
	if filming: await create_timer(1.4).timeout
	await _click(panel.rows[3].button)
	_check(panel.target.shots == 3 and is_equal_approx(panel.rows[3].start, 2.3), "Burst clock still relative to closure")
	if shots: await _shot("timeout-editor")
	if filming: await create_timer(1.3).timeout
	await _click(editor.apply_button)
	_refresh()
	_check(game.s.cells == _lab().cells and G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Apply and save the deadline")


func _test_run(wave: int):
	await _expedition(wave)
	if wave == 2:
		await _wait()
		await _click(buttons[5])
		_check(game.s.round == 5 and game.s.cells[7].layout.items[0].timeout == 50, "Change party without retiming")
		await _expedition(5)


func _expedition(wave: int):
	if filming: await create_timer(1.1).timeout
	game.start_day()
	game.select_hero(0)
	_refresh()
	var day = game.day
	var room: Dictionary = day.map[7]
	var plate: Dictionary = room.spikes[0]
	var leader: Dictionary = day.team[0]
	var moments := {"plate":[], "gate":[], "poison":[], "bow":[]}
	var record := func(key):
		if key in moments:
			moments[key].append(day.time)
	day.sound.connect(record)
	var seen := {}
	while game.u.mode == "play" and day.time < 45:
		if plate.has("waiting") and not seen.has("wait") and plate.waiting.remaining <= 2.6:
			seen.wait = true
			_check(plate.waiting.inside == 1 and plate.waiting.needed == 2 and 7 not in day.team[1].path, "Ranger takes the bypass")
			_check(not moments.gate and not moments.poison and not moments.bow, "No devices start early")
			if shots: await _shot("timeout-wait")
			if not filming:
				await _wait()
				var remaining: float = plate.waiting.remaining
				await _click(game.hud.pause)
				game._process(0.1)
				_check(game.paused and plate.waiting.remaining == remaining, "Pausing freezes the wait")
				if game.paused: game.toggle_pause()
		if room.gates[0].timer > 0 and not seen.has("gate"):
			seen.gate = true
			_check(room.gates[0].timer == room.gates[1].timer and not plate.has("waiting"), "Both gates close together")
		if room.clouds and not seen.has("gas"):
			seen.gas = leader.local_pos
			_check(room.gates[0].timer > 0 and room.spikes[1].hits, "Cloud reaches a trapped visitor")
		if shots and wave == 2 and leader.has("evade") and seen.has("gas") and not seen.has("escape") and leader.local_pos.distance_to(seen.gas) > 5:
			seen.escape = true
			await _shot("timeout-escape")
		if shots and wave == 5 and room.arrows and not seen.has("burst"):
			seen.burst = true
			await _shot("timeout-burst")
		if filming:
			var elapsed: float = day.time - moments.gate[0] if moments.gate else -1.0
			var slow := (elapsed > 0.2 and elapsed < 1.0) or (elapsed > 2.3 and elapsed < 3.1)
			game.rate = 0.5 if slow else (3.0 if elapsed > 3.5 else 1.0)
			await process_frame
		else:
			game._process(1.0 / 60)
	day.sound.disconnect(record)
	_check(game.u.mode == "report" and room.open, "Visitors reach the treasure and finish")
	if wave == 6:
		_check(plate.disarmed and not moments.gate and not moments.poison and not moments.bow, "Disarming bypasses the circuit")
	else:
		_check(moments.plate.size() == 1 and moments.gate.size() == 2 and seen.has("gas") and moments.bow.size() == 3, "One circuit with a three-shot burst")
		if moments.plate and moments.gate and moments.poison:
			var start: float = moments.gate[0]
			var wait: float = start - moments.plate[0]
			if wave == 2:
				_check(seen.has("wait") and is_equal_approx(wait, 5.0) and "等待超时 · 铁门 ×2" in leader.log, "Split party times out after five seconds")
			else:
				_check(wait < 5.0 and "全队到齐 · 铁门 ×2" in leader.log, "Whole party arrives before the deadline")
			_check(is_equal_approx(moments.poison[0] - start, 0.3), "Gas follows the gates by 0.3 s")
			for j in moments.bow.size():
				_check(is_equal_approx(moments.bow[j] - start, 2.3 + j * 0.3), "Same burst timing after either trigger")
	print("Wave ", wave, " ", moments)
	game.rate = 1.0
	_refresh()
	if filming: await create_timer(0.85).timeout
