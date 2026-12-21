extends "res://tests/wires.gd"
## Move visitors between exact clock ticks. Only the expedition's real
## devices, ray tests and projectile collisions decide where the bolts go.


func _initialize():
	_fixed()
	_retarget()
	_missed_slots()
	_cover()
	_shutters()
	_two_zones()
	_shared()
	_priorities()
	_spread()
	_limited_view()
	print("Bow aiming checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _fixed():
	for mode in ["contact", "plate"]:
		var s := _plan([Lab.LINKS[2]])
		_check(not G.edit_link(s, 7, "item:0", 0, {"delay":1, "shots":2, "interval":1, "aim":mode}), "Fixed mode " + mode)
		var day := G.Day.new(s)
		var c: Dictionary = day.map[7]
		var center: Vector2 = c.spikes[0].pos
		var feet := center + Vector2(17, 0)
		var h := _stand(day, 0, feet)
		day._plates(h, 7)
		h.at = 8
		_step(day, 24)
		_check(c.arrows.size() == 2 and c.arrows[0].dir == c.arrows[1].dir, "Two fixed shots, even in an empty room")
		_check(not c.bows[0].has("mark") and c.bows[0].aim == (center if mode == "plate" else feet), "Distinguish pressure plate centre from contact point")


func _priorities():
	var s := _plan(Lab.LINKS.slice(0, 3))
	s.round = 6
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow","edge":[0,-3,1,-3]}), "Install second bow")
	for i in 2:
		_check(not G.edit_link(s, 7, "item:0", 2 + i, {"aim":"zone", "priority":["low_hp","disarm"][i],
				"shots":3, "interval":1, "delay":1 if not i else 0}), "Two priority bursts")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var thief := _press(day)
	thief.local_pos = Maze.project(Vector2(-6, 17))
	var near := _stand(day, 1, Maze.project(Vector2(0, -19)))
	var far := _stand(day, 2, Maze.project(Vector2(32, 11)))
	far.hp = 3
	_step(day, 12)
	_check(c.bows[0].aim == far.local_pos and c.bows[1].aim == near.local_pos, "Lowest absolute health and fallback to nearest while thief is idle")
	near.hp = 3
	_check(G.Day.Scout.think(day, thief, STEP) and thief.disarming and thief.job.key == "item:1", "Thief actually starts dismantling the other trap")
	_step(day, 12)
	_check(c.bows[0].aim == near.local_pos and c.bows[1].aim == thief.local_pos, "Health tie breaks by distance and the working thief takes priority")
	G.Day.Scout.release(thief)
	near.hp = 0
	_step(day, 12)
	_check(c.bows[0].aim == far.local_pos and c.bows[1].aim == far.local_pos, "Stop prioritizing an interrupted thief, skip a fallen hero and allow explicit focus fire")


func _spread():
	var s := _plan(Lab.LINKS.slice(0, 3))
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone","priority":"spread"}), "Spread fires first in link order")
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow","edge":[0,-3,1,-3],"aim":"zone","priority":"low_hp"}), "Second bow picks lowest health")
	for delay in [0, 1]:
		_check(not G.edit_link(s, 7, "item:0", 3, {"delay":delay}), "Set second bow delay")
		if delay:
			_check(not G.edit_link(s, 7, "item:0", 3, {"move":-1}), "Fire lowest health first")
			_check(not G.edit_link(s, 7, "item:0", 3, {"delay":1}), "Stagger the spread shot")
		var day := G.Day.new(s)
		var c: Dictionary = day.map[7]
		var wounded := _stand(day, 1, Maze.project(Vector2(-12, -19)))
		wounded.hp = 1
		var leader := _press(day)
		_step(day, 24 if delay else 0)
		_check(c.arrows.size() == 2 and c.bows[delay].aim == leader.local_pos and c.bows[1 - delay].aim == wounded.local_pos, "Avoid the priority target even when spread is first or a bolt is still flying")
		var solo := G.Day.new(s)
		var h := _press(solo)
		_step(solo, 24 if delay else 0)
		_check(solo.map[7].arrows.size() == 2 and solo.map[7].bows.all(func(b): return b.aim == h.local_pos), "Only one visible visitor still draws both shots")


func _limited_view():
	var s := _plan(Lab.LINKS.slice(0, 3))
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow","edge":[0,-3,1,-3]}), "Two spread bows")
	for i in [2, 3]:
		_check(not G.edit_link(s, 7, "item:0", i, {"aim":"zone","priority":"spread"}), "Enable spread")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var plate: Dictionary = c.spikes[0]
	# The second bow only sees the left half. The first must relinquish
	# the nearby target to cover both, even though it is first in the list.
	plate.aim_zones[3] = plate.aim_zones[3].duplicate()
	plate.aim_zones[3].area = G.WireLayout.GateZone.polygon(plate.links[0].edge, [0,-1,0,1], c.half)
	var left := _stand(day, 1, Maze.project(Vector2(-14, -18)))
	var right := _stand(day, 0, Maze.project(Vector2(28, 12)))
	Wires.trigger(day, right, 7, plate, G.stats("trap", 1))
	_check(c.bows[0].aim == right.local_pos and c.bows[1].aim == left.local_pos, "Reassign a flexible bow for maximum coverage")


func _retarget():
	var s := _plan(Lab.LINKS.slice(0, 3))
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone", "shots":3, "interval":1, "delay":2}), "Aim between two timed shutters")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var bow: Dictionary = c.bows[0]
	var leader := _press(day)
	leader.local_pos = Maze.project(Vector2(28, 17))
	var front := _stand(day, 1, Maze.project(Vector2(-14, -15)))
	var back := _stand(day, 2, Maze.project(Vector2(21, -8)))
	_step(day, 24)
	_check(not c.spikes[0].has("waiting") and c.arrows.size() == 1 and bow.get("mark") == front.local_pos, "Timed zone shot picks nearest at launch, not on press")
	if not c.arrows:
		return
	var first: Dictionary = c.arrows[0]
	var start: Vector2 = first.pos
	var dir: Vector2 = first.dir
	front.local_pos = Maze.project(Vector2(-35, -17))
	_step(day, 12)
	_check(c.arrows.size() == 2 and bow.aim == front.local_pos and c.arrows[1].dir != dir, "New position of the same target for shot two")
	front.at = 8
	_step(day, 12)
	_check(c.arrows.size() == 3 and bow.aim == back.local_pos, "Switch targets before shot three")
	_check(first.dir == dir and first.pos.distance_to(start + dir * Wires.ARROW_SPEED * 24 * STEP) < 0.001, "Airborne arrow does not turn when the bow turns")
	_step(day, 90)
	_check(back.hp == back.max - 4 and front.hp == front.max and leader.hp == leader.max and not bow.has("mark"), "Only the third shot lands, then the marker fades")
	_check(s == day.initial and not G.Day.new(s).map[7].bows[0].has("mark"), "Aiming state never enters a save or a fresh encounter")


func _missed_slots():
	var s := Lab.build(_check)
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone", "shots":3, "interval":1, "delay":1}), "Three attempts")
	_check(not G.edit_link(s, 7, "item:0", 3, {"delay":4}), "Gas clock follows first attempt")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var fired := []
	var record := func(key):
		if key == "bow":
			fired.append(roundi(day.time * 120))
	day.sound.connect(record)
	var h := _press(day)
	h.local_pos = Maze.project(Vector2(0, -34))
	var other := _stand(day, 1, Maze.project(Vector2(-45, 0)))
	var last := _stand(day, 2, Vector2.ZERO)
	last.at = 8
	_step(day, 12)
	_check(not c.arrows and not c.bows[0].p and not fired, "Ignore other rooms, the doorway and visitors outside the blue area")
	other.hp = 0
	other.local_pos = Vector2.ZERO
	last.merge({"phase":"walk", "from":7, "detour":true, "p":0.5, "out_end":0.2, "in_start":0.8}, true)
	_step(day, 12)
	_check(not c.arrows and not fired, "Dead and crossing heroes are not targets")
	last.p = 0.1
	_step(day, 12)
	_check(fired == [36] and c.bows[0].aim == last.local_pos, "Visitor on the departing floor leg is eligible on the next scheduled shot")
	last.p = 0.5
	_step(day, 23)
	_check(not c.clouds and h.log.count("墙弩无目标，跳过本箭") == 2, "Empty slots are skipped and reported, never fired or postponed")
	_step(day, 1)
	_check(c.clouds.size() == 1 and not c.spikes[0].has("sequence"), "Skipping does not shift the gas clock")
	day.sound.disconnect(record)


func _cover():
	var s := _plan(Lab.LINKS.slice(0, 3))
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone", "delay":1}), "Select by visibility")
	var walls: Array = s.cells[7].layout.walls.duplicate()
	walls.append_array(Maze.stroke(Vector2i(-2,-2), Vector2i(-1,-2)))
	_check(not G.set_walls(s, 7, walls), "Occlude part of the chamber")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := _press(day)
	h.local_pos = Maze.project(Vector2(-28, -16))
	var visible := _stand(day, 1, Maze.project(Vector2(25, 8)))
	_step(day, 12)
	_check(c.bows[0].get("mark") == visible.local_pos, "Prefer a farther visible visitor over a hidden one")
	if c.arrows:
		var blocker := _stand(day, 2, c.arrows[0].pos.lerp(visible.local_pos, 0.45))
		_step(day, 75)
		_check(blocker.hp == blocker.max - 4 and visible.hp == visible.max, "A passerby can still intercept a re-aimed bolt")


func _shutters():
	var s := _plan(Lab.LINKS.slice(0, 2))
	_check(G.remove_decor(s,7,"item:1") and G.decorate(s,7,"item:0",Maze.project(Vector2(0,8))), "Clear the firing lane")
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow","edge":[-5,-2,-5,-1]}), "Install outside the chamber")
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone"}), "Watch the gate from outside")
	for i in [2, 1]:
		_check(not G.edit_link(s, 7, "item:0", i, {"move":-1}), "Order bow before simultaneous shutters")
	for delay in [0, 2]:
		_check(not G.edit_link(s, 7, "item:0", 0, {"delay":delay}), "Synchronous shutter test")
		var day := G.Day.new(s)
		var c: Dictionary = day.map[7]
		var h := _press(day)
		_step(day, 24)
		_check(not c.arrows and not c.bows[0].p and h.log.has("墙弩无目标，跳过本箭"), "Simultaneous gate blocks sight, delay %d" % delay)
	_check(not G.set_condition(s, 7, "item:0", 1, [1, 2]), "Pair closes at once")
	_check(not G.edit_link(s, 7, "item:0", 2, {"delay":30}), "Shoot on the opening tick")
	var day := G.Day.new(s)
	var h := _press(day)
	_step(day, 361)
	_check(day.map[7].arrows.size() == 1 and day.map[7].bows[0].get("mark") == h.local_pos, "Opening restores sight on the correct tick")


func _two_zones():
	var s := _plan(Lab.LINKS.slice(0, 3))
	_check(G.remove_decor(s,7,"item:1") and G.decorate(s,7,"item:0",Maze.project(Vector2(-24,0))), "Clear the middle gate")
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"gate","edge":[0,-1,0,1]}), "Partition the chamber")
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow","edge":[0,-3,1,-3]}), "Mount the other bow")
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone", "pair":[0, 3]}), "Watch the left half")
	_check(not G.edit_link(s, 7, "item:0", 4, {"aim":"zone", "pair":[1, 3]}), "Watch the right half")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var right := _stand(day, 1, Maze.project(Vector2(15, -20)))
	var left := _press(day)
	_check(c.arrows.size() == 2 and c.bows[0].get("mark") == left.local_pos and c.bows[1].get("mark") == right.local_pos, "The two bows on one plate each see their own chamber")


func _shared():
	var s := _plan(Lab.LINKS.slice(0, 3))
	_check(not G.set_condition(s, 7, "item:0", "all") and not G.set_timeout(s, 7, "item:0", 1), "Fallback deadline")
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone","shots":3,"interval":2}), "Set a dynamic burst")
	_check(G.configure_trap(s, 7, "item:1", "plate") and not G.toggle_link(s, 7, "item:1", Lab.LINKS[2]), "Another source, same socket")
	_check(not G.edit_link(s, 7, "item:1", 0, {"aim":"plate"}), "Keep the second source fixed")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := _press(day)
	h.local_pos = Maze.project(Vector2(18, -8))
	_step(day, 12)
	_check(c.bows[0].get("mark") == h.local_pos and c.arrows.size() == 1, "Re-aim on timeout, not at the old contact")
	var other := _stand(day, 1, c.spikes[1].pos + Vector2(9, 0))
	day._plates(other, 7)
	_check(not c.bows[0].has("mark") and c.bows[0].aim == c.spikes[1].pos and c.arrows.size() == 2, "Second source uses its own centre")
	h.local_pos = Maze.project(Vector2(-25, -5))
	_step(day, 24)
	_check(c.bows[0].get("mark") == h.local_pos and c.bows.size() == 1, "Shared bow changes back on the next slot")
	c.spikes[0].disarmed = true
	_step(day, 24)
	_check(c.bows[0].p < 1.0 and not c.spikes[0].has("sequence"), "Disarming cancels remaining dynamic shots")
