extends "res://tests/counter.gd"
## Simulate scouting and flying bolts on both sides of the same pair.


func _initialize():
	_crossfire()
	_volley_cancel()
	_obstructed()
	_shield()
	_no_counter()
	print("Mutual protection checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _crossfire():
	var s := Lab.mutual(_check)
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-20, 0)))
	var order := []
	var shots := []
	var record := func(key):
		if key == "bow":
			shots.append(day.time)
	day.sound.connect(record)
	for i in 1400:
		_scout_step(day, h)
		if h.disarming and h.job.get("kind") == "bow" and h.pose_p < 0.01:
			var id: int = c.bows.find(h.job)
			order.append(id)
			_check(shots.size() == 1 + order.size() and is_equal_approx(shots.back(), day.time), "One immediate shot when work begins")
			_check(c.bows[1 - id].get("mark") == h.local_pos and c.arrows.size() == 1 and c.arrows[0].aim_id == h.i, "Only the partner fires at the worker")
	day.sound.disconnect(record)
	_check(order == [0, 1] and shots.size() == 3 and h.hp > 0, "One plate shot, one from each partner, no repeated attempts")
	_check(p.get("covered") == {0:1, 1:0} and p.has("defer_rev") and not p.disarmed and not p.hits and not day.gold, "Both directions discovered without a press")
	_check(not h.has("job") and p.worker == -1 and c.bows.all(func(b): return not b.disarmed and b.worker == -1 and not b.work), "Release both mounts and leave them armed")
	_check(day.initial == s and not G.Day.new(s).map[7].spikes[0].has("covered"), "Knowledge is local to this expedition")


func _first_job(day) -> Dictionary:
	var p: Dictionary = day.map[7].spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-20, 0)))
	for i in 480:
		_scout_step(day, h)
		if h.disarming and h.job.get("kind") == "bow":
			break
	_check(h.disarming and is_same(h.get("job"), p.devices[0]), "Reach the first bow")
	return h


func _volley_cancel():
	var s := Lab.mutual(_check)
	_check(not G.edit_link(s, 7, "item:0", 1, {"delay":90, "shots":4, "interval":1}), "Delayed ordinary program")
	var day := G.Day.new(s)
	var h := _first_job(day)
	var c: Dictionary = day.map[7]
	_check(c.arrows.size() == 1 and c.spikes[0].has("counter_volley"), "Ignore normal delay and start the partner's burst")
	_work(day, h, 12)
	_check(c.arrows.size() == 2, "Respect partner interval")
	Scout.release(h)
	_step(day, 24)
	_check(c.arrows.size() == 2 and not c.spikes[0].has("counter_volley"), "Cancel remaining shots on release but keep flying bolts")


func _obstructed():
	for disabled in [false, true]:
		var s := Lab.mutual(_check)
		if not disabled:
			var walls: Array = s.cells[7].layout.walls.duplicate()
			walls.append_array(Maze.stroke(Vector2i(-1,2), Vector2i(1,2)))
			_check(not G.set_walls(s, 7, walls), "Block the partner's line of sight")
		var day := G.Day.new(s)
		var c: Dictionary = day.map[7]
		c.bows[1].disarmed = disabled
		var h := _first_job(day)
		_check(not c.arrows and not c.spikes[0].has("covered") and c.spikes[0].defenders.size() == 1, "A blocked or disarmed partner remains silent and unknown")
		for i in 600:
			_scout_step(day, h)
		_check(c.bows[0].disarmed and c.spikes[0].disarmed, "Without support the first bow and plate can be disarmed")


func _shield():
	var day := G.Day.new(Lab.mutual(_check))
	var c: Dictionary = day.map[7]
	var h := _first_job(day)
	var hp: int = h.hp
	day.bless(0)
	for i in 800:
		_scout_step(day, h)
	_check(not h.shield and h.hp == hp and c.bows.all(func(b): return b.disarmed) and c.spikes[0].disarmed, "A shield can break the pair, the dismantled bow cannot return fire")


func _no_counter():
	var s := Lab.mutual(_check)
	_check(not G.edit_link(s, 7, "item:0", 0, {"counter":false}), "Switch off plate counterfire")
	var day := G.Day.new(s)
	var p: Dictionary = day.map[7].spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-20, 0)))
	_work(day, h, 120)
	_check(p.disarmed and h.hp == h.max and not p.has("defenders"), "Mutual protection by itself does not fire on plate work")
