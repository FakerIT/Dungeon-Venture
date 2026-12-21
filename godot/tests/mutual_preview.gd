extends "res://tests/aim_preview.gd"
## One exposed guard draws the scout out. The second bow waits for her.


func _play():
	await _preview("墙弩互保", "调整互保", "plate", 6)


func _lab() -> Dictionary:
	return Lab.mutual(_check)


func _wave_hint(wave: int) -> String:
	if wave == 6:
		return "1 号弩保护压力板。盗贼动手拆 1 号弩时，看对面的 2 号弩如何掩护它。点「调整互保」可换搭档或关闭互保。"
	return "没有盗贼拆弩时，两架弩按原来的踩板设置射击。"


func _pick(item: int):
	var button: OptionButton = editor.timing.partner_button
	button.select(item)
	button.item_selected.emit(item)
	await _wait()


func _controls_test():
	var panel = editor.timing
	_check(panel.current == 0 and panel.target.counter and panel.partner_button.get_selected_id() == 2, "Open at the plate defender")
	await _pick(0)
	_check(editor.entries["item:0"].links.all(func(link): return not link.has("partner")) and panel.target.counter, "One click unpairs both without altering counterfire")
	await _click(editor.undo_button)
	await _click(panel.rows[1].button)
	_check(panel.partner_button.get_selected_id() == 1 and not panel.target.has("counter"), "Undo and inspect the other direction")
	await _pick(0)
	await _pick(1)
	await _click(panel.rows[0].button)
	_check(panel.target.partner == 1 and panel.partner_button.get_global_rect().end.x <= game.size.x - 16, "Configure the pair from either bow")
	if shots: await _shot("mutual")
	var copy: Dictionary = editor.draft.duplicate(true)
	await _click(panel.counter_play)
	panel.set_process(false)
	for i in 100:
		panel._process(0.05)
		if panel.plate.has("covered"):
			break
	_check(panel.plate.has("covered") and panel.floor_data.arrows and panel.floor_data.bows[0].work > 0, "Practice shows a live covering shot")
	panel._process(0.18)
	if shots: await _shot("mutual-practice")
	for i in 120:
		panel._process(0.05)
		if panel.counter_end:
			break
	_check(panel.counter_end and not panel.plate.disarmed and panel.plate.get("covered") == {0:1, 1:0}, "The practice thief retreats after seeing both partners")
	await _click(panel.play)
	_check(not panel.sim and editor.draft == copy, "Preview never changes the plan")
	await _click(editor.apply_button)
	_refresh()
	_check(G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Save and restore the paired plan")


func _test_run(_wave: int):
	var paired: bool = game.s.cells[7].layout.items[0].links[0].has("partner")
	game.start_day()
	game.select_hero(0)
	_refresh()
	var day = game.day
	var c: Dictionary = day.map[7]
	var h: Dictionary = day.team[0]
	var p: Dictionary = c.spikes[0]
	var seen := {}
	while game.u.mode == "play" and day.time < 45:
		if h.disarming and h.job.get("kind") == "bow" and c.arrows and h.pose_p > 0.17:
			var id: int = c.bows.find(h.job)
			if id not in seen:
				seen[id] = true
				_check(paired and p.covered[id] == 1 - id and c.arrows[0].aim_id == 0, "Partner fires at the thief")
				if shots: await _shot("mutual-live" if id == 0 else "mutual-reverse")
		game._process(1.0 / 120)
	_check(game.u.mode == "report" and h.log.has("拆板反击 · 1 号墙弩"), "Thief reaches the plate and the expedition finishes")
	if paired:
		_check(seen.size() == 2 and not p.disarmed and h.hp > 0 and h.log.has("墙弩有掩护，绕开压力板"), "Discover both sides and withdraw")
		_check(h.log.count("墙弩互保 · 2 号掩护 1 号") == 1 and h.log.count("墙弩互保 · 1 号掩护 2 号") == 1, "No loop or recursive salvos")
		_workbench()
		await _wait()
		await _pick(0)
		await _click(editor.apply_button)
	else:
		_check(p.disarmed and c.bows[0].disarmed and not c.bows[1].disarmed and not p.has("covered"), "Unpaired replay dismantles only the exposed guard and plate")
	_refresh()
