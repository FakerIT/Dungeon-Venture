extends "res://tests/aim_preview.gd"
## Four simultaneous bows share the same two gates and practice targets.


func _play():
	await _preview("墙弩选人", "调整优先级", "plate", 8)


func _lab() -> Dictionary:
	var s := Lab.crowd(_check)
	_check(not G.toggle_link(s, 7, "item:0", Lab.TIMED_LINKS[2]), "Free the gas output")
	_check(G.remove_decor(s, 7, "item:1"), "Clear the practice lane")
	var walls: Array = s.cells[7].layout.walls.duplicate()
	walls.append_array(Maze.stroke(Vector2i(-1,3), Vector2i(1,3)))
	_check(not G.set_walls(s, 7, walls), "Build the opposite mounting wall")
	for edge in [[0,-3,1,-3], [-1,3,0,3], [0,3,1,3]]:
		_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow","edge":edge}), "Mount a bow")
	for i in 4:
		var priority: String = ["low_hp","disarm","spread","spread"][i]
		_check(not G.edit_link(s, 7, "item:0", i + 2, {"aim":"zone","priority":priority,
				"delay":6 if not i else 0, "shots":3, "interval":9}), "Program " + priority)
	_check(not G.set_timeout(s, 7, "item:0", 50), "Limit the wait")
	return s


func _wave_hint(wave: int) -> String:
	if wave == 6:
		return "盗贼可能在开火前就拆掉压力板。点「调整优先级」试放，观察她正在拆机关时的选人结果。"
	return "3 号弩瞄准最低血量，4 号弩优先打拆机关的盗贼，5、6 号弩分散射击。"


func _controls_test():
	var panel = editor.timing
	_check(panel.current == 2 and panel.target.get("priority") == "low_hp", "Start on the first bow")
	await _click(panel.rows[3].button)
	_check(panel.target.get("priority") == "disarm", "Select the anti-disarm bow")
	if shots: await _shot("priority")
	await _click(panel.play)
	panel.set_process(false)
	panel._process(0.65)
	var room: Dictionary = panel.floor_data
	_check(panel.dummies.size() == 4, "Four test targets")
	_check(room.arrows.size() == 4, "Four clear firing lanes")
	if panel.dummies.size() == 4 and room.arrows.size() == 4:
		var ids := {}
		for arrow in room.arrows:
			ids[arrow.aim_id] = true
		_check(ids.size() == 4 and room.arrows[0].aim_id == panel.dummies[0].actor.i and room.arrows[1].aim_id == panel.dummies[1].actor.i, "Four distinct marks including the wounded and working targets")
	if shots: await _shot("priority-practice")
	await _click(panel.play)
	await _click(editor.apply_button)
	_refresh()
	_check(game.s.cells == _lab().cells, "Practice leaves the layout unchanged")


func _test_run(wave: int):
	game.start_day()
	var c: Dictionary = game.day.map[7]
	var fired := []
	var record := func(key):
		if key == "bow":
			fired.append(game.day.time)
	game.day.sound.connect(record)
	while game.u.mode == "play" and game.day.time < 45:
		game._process(1.0 / 60)
	game.day.sound.disconnect(record)
	_check(game.u.mode == "report", "The expedition ends")
	if wave == 6:
		_check(c.spikes[0].disarmed and not fired, "Disarming the source stops all four bows")
	else:
		_check(fired.size() >= 4 and fired.count(fired[0]) == 4, "All four bows launch together in combat")
	_refresh()
