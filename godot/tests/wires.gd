extends SceneTree
## Controlled shots and door changes, then unscripted expeditions.
const G = preload("res://game.gd")
const Lab = preload("res://tests/wire_lab.gd")
const Maze = preload("res://maze.gd")
const Nav = preload("res://room_nav.gd")
const Wires = preload("res://wires.gd")
const STEP := 1.0 / 120
var failures := 0


func _initialize() -> void:
	seed(54321)
	_bolts()
	_gates()
	_clouds()
	_sequence()
	_headcount()
	_whole_party()
	_deadline()
	_deadline_clearance()
	_thresholds()
	_wait_cancel()
	_overlap()
	_disarm_sequence()
	_travel()
	_interrupt()
	_combat()
	print("Linked mechanism checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _plan(links: Array) -> Dictionary:
	var s := Lab.build(_check)
	for link in Lab.LINKS:
		if link not in links:
			_check(not G.toggle_link(s, 7, "item:0", link), "Unlink " + link.kind)
	return s


func _stand(day, i: int, pos: Vector2) -> Dictionary:
	var h: Dictionary = day.team[i]
	h.at = 7
	day._phase(h, "approach")
	h.local_pos = pos
	h.shield = false
	h.ward = 0
	return h


func _press(day) -> Dictionary:
	var c: Dictionary = day.map[7]
	var h := _stand(day, 0, c.spikes[0].pos)
	day._plates(h, 7)
	return h


func _step(day, n: int) -> void:
	for i in n:
		day.time += STEP
		Wires.tick(day, 7, STEP)


func _bolts() -> void:
	var s := _plan([Lab.LINKS[2]])
	var day := G.Day.new(s)
	var h := _press(day)
	var c: Dictionary = day.map[7]
	_check(h.hp == h.max and c.arrows.size() == 1 and not c.gates and not c.clouds, "A real shot with flight time, only the connected bow")
	var other := _stand(day, 1, c.arrows[0].pos.lerp(h.local_pos, 0.45))
	_step(day, 60)
	_check(other.hp == other.max - 4 and h.hp == h.max and not c.arrows, "A closer teammate intercepts the bolt")
	day._plates(h, 7)
	_check(not c.arrows, "One activation per visitor")
	day = G.Day.new(s)
	h = _press(day)
	h.shield = true
	h.ward = 1
	_step(day, 60)
	_check(h.hp == h.max and not h.shield, "Shield absorbs the arrow")
	day = G.Day.new(s)
	h = _press(day)
	h.hp = 1
	day.map[7].user = 0
	_step(day, 60)
	_check(h.phase == "dead" and day.map[7].user == -1, "Fatal bolt releases the chest")
	var walls: Array = s.cells[7].layout.walls.duplicate()
	walls.append_array(Maze.stroke(Vector2i(-1,-2),Vector2i(1,-2)))
	_check(not G.set_walls(s, 7, walls), "Place wall in line of fire")
	day = G.Day.new(s)
	h = _press(day)
	_step(day, 60)
	_check(h.hp == h.max and not day.map[7].arrows, "Wall stops a bolt")
	s = _plan([Lab.LINKS[0]])
	_check(G.remove_decor(s,7,"item:1"), "Clear space for line of fire")
	_check(G.decorate(s,7,"item:0",Maze.project(Vector2(0,8))), "Line up a clear shot between the wall ends")
	_check(not G.toggle_link(s,7,"item:0",{"kind":"bow","edge":[-5,-2,-5,-1]}), "Aim through open doorway")
	day = G.Day.new(s)
	h = _press(day)
	_step(day, 90)
	_check(h.hp == h.max and not day.map[7].arrows, "Closing gate intercepts an airborne bolt")
	_check(not G.toggle_link(s,7,"item:0",Lab.LINKS[0]), "Disconnect just the gate")
	day = G.Day.new(s)
	h = _press(day)
	_step(day, 90)
	_check(h.hp == h.max - 4, "Same bolt hits when the gate is disconnected")


func _gates() -> void:
	var s := _plan([Lab.LINKS[0],Lab.LINKS[1]])
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var a := Maze.project(Vector2(-65,0))
	var b := Maze.project(Vector2(65,0))
	_check(not Nav.path(c,a,b).is_empty(), "Route initially open")
	var other := _stand(day,1,Maze.project(Vector2(-48,0)))
	_press(day)
	_step(day,12)
	_check(c.gates[0].timer == 0 and c.gates[1].timer > 0 and Nav.clear(c,a,other.local_pos), "Wait for occupied threshold")
	other.local_pos = a
	_step(day,1)
	_check(c.gates[0].timer == 3 and not Nav.clear(c,a,Vector2.ZERO) and Nav.path(c,a,b).is_empty(), "A sealed corridor has no path")
	_step(day,359)
	_check(c.gates[0].timer > 0 and c.gates[1].timer == 0, "Doors keep separate timers")
	_step(day,1)
	_check(c.walls == c.base_walls and not Nav.path(c,a,b).is_empty(), "Path returns three seconds later")
	_check(G.restore(s) == s and G.Day.new(s).map[7].gates[0].timer == 0, "Temporary conditions stay out of the ledger")
	# Reuse one physical door from two independent pressure plates.
	_check(G.configure_trap(s,7,"item:1","plate"), "Second switch")
	_check(not G.toggle_link(s,7,"item:1",Lab.LINKS[0]), "Fan in")
	day = G.Day.new(s)
	c = day.map[7]
	_press(day)
	_step(day,150)
	day._plates(_stand(day,1,c.spikes[1].pos),7)
	_step(day,230)
	_check(c.gates.size() == 2 and c.gates[0].timer > 0 and c.gates[1].timer == 0, "A second plate extends the shared gate only")
	# A single gate with an open side should cause a detour, not a wait.
	_check(not G.set_walls(s,7,[]), "Remove corridor walls")
	day = G.Day.new(s)
	_press(day)
	_step(day,1)
	var route := Nav.path(day.map[7],a,b)
	_check(route.size() > 2, "Actors can route around an isolated door")


func _clouds() -> void:
	var s := _plan([Lab.LINKS[0], Lab.LINKS[3]])
	_check(G.decorate(s,7,"item:1",Maze.project(Vector2(-20,24))), "Place vent closer to threshold")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := _press(day)
	var ally := _stand(day,1,Maze.project(Vector2(-60,0)))
	_step(day,60)
	_check(h.poison > 0 and not ally.poison and c.clouds.size() == 1, "Gate blocks gas within its radius")
	_step(day,310)
	_check(ally.poison > 0 and c.spikes[1].hits == [0,1], "Fresh exposure when gate reopens")
	_step(day,120)
	_check(not c.clouds and c.spikes[1].hits == [0,1], "Cloud expires without repeated hits")
	day = G.Day.new(s)
	day.map[7].spikes[1].disarmed = true
	h = _press(day)
	_step(day,12)
	_check(not day.map[7].clouds and not h.poison and day.map[7].gates[0].timer > 0, "Disarmed vent disabled independently")
	day = G.Day.new(s)
	day.map[7].spikes[0].disarmed = true
	h = _press(day)
	_step(day,12)
	_check(not day.map[7].clouds and not day.map[7].gates[0].timer, "Disarmed pressure plate silences every output")


func _sequence() -> void:
	var s := Lab.build(_check)
	_check(not G.edit_link(s, 7, "item:0", 0, {"delay":10}), "Wait before closing both gates")
	_check(not G.edit_link(s, 7, "item:0", 3, {"move":-1}), "Vent before bow")
	_check(not G.edit_link(s, 7, "item:0", 2, {"delay":5}), "Delay gas")
	_check(not G.edit_link(s, 7, "item:0", 3, {"delay":20, "shots":3, "interval":3}), "Configure volley")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var plate: Dictionary = c.spikes[0]
	var fired := []
	var record := func(key):
		if key == "bow":
			fired.append(roundi(day.time * 120))
	day.sound.connect(record)
	var h := _press(day)
	var aim: Vector2 = h.local_pos
	var paid := day.gold
	_check(plate.get("next_kind") == "gate" and plate.get("next_in") == 1.0, "Countdown starts on press")
	_step(day, 60)
	h.local_pos = Maze.project(Vector2(72,0))
	var follower := _stand(day, 1, aim)
	day._plates(follower, 7)
	Wires.tick(day, 7, 0.0)
	_check(day.gold == paid and paid > 0 and is_equal_approx(plate.get("next_in", 0.0), 0.5), "No restart, pause drift or second payout")
	_step(day, 59)
	_check(not c.clouds and not fired and c.gates.all(func(g): return not g.timer and not g.pending), "Leave time for the rear guard")
	_step(day, 1)
	_check(c.gates.all(func(g): return g.timer == 3.0) and plate.get("next_kind") == "gas", "Zero delay starts both gates on the same tick")
	_step(day, 59)
	_check(not c.clouds and not fired, "Gas still waiting")
	_step(day, 1)
	_check(c.clouds.size() == 1 and follower.poison > 0 and plate.get("next_kind") == "bow", "Gas follows the gates")
	_step(day, 239)
	_check(not fired, "Wait two more seconds after the gas")
	_step(day, 1)
	_check(fired == [420] and c.bows[0].aim == aim and is_equal_approx(plate.get("next_in", 0.0), 0.3), "Remember the original point of contact")
	_step(day, 120)
	day.sound.disconnect(record)
	_check(fired == [420,456,492] and follower.hp == follower.max - 12 and h.hp == h.max, "Three real bolts hit the follower at the original location")
	_check(not plate.has("next_in") and not plate.has("next_kind") and h.log.count("机关联动 · 墙弩（3 连发）") == 1, "Clear countdown and announce a volley once")
	_check(h.log.count("机关联动 · 铁门 ×2") == 1, "Group both gate activations together")
	day._plates(_stand(day, 2, aim), 7)
	_check(plate.get("next_in") == 1.0, "A new visitor can trigger the completed sequence")
	var fresh: Dictionary = G.Day.new(s).map[7]
	_check(s == day.initial and not fresh.spikes[0].has("next_in") and not fresh.arrows and not fresh.clouds, "A new expedition has no pending actions")


func _headcount() -> void:
	var s := Lab.build(_check)
	_check(not G.edit_link(s, 7, "item:0", 0, {"delay":9}), "Old gate delay")
	_check(not G.edit_link(s, 7, "item:0", 3, {"move":-1}), "Gas first")
	_check(not G.edit_link(s, 7, "item:0", 2, {"delay":3}), "Gas after shutters")
	_check(not G.edit_link(s, 7, "item:0", 3, {"delay":20,"shots":3,"interval":3}), "Three arrows")
	_check(not G.set_condition(s, 7, "item:0", 3), "Wait for three visitors")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var leader := _press(day)
	var aim: Vector2 = leader.local_pos
	_check(p.waiting.inside == 1 and p.waiting.needed == 3, "Count the leader on the initial press")
	var second := _stand(day, 1, aim)
	day._plates(second, 7)
	var last := _stand(day, 2, Maze.project(Vector2(0,54)))
	_step(day, 600)
	_check(not p.waiting.has("remaining") and p.waiting.inside == 2 and not day.gold and not c.arrows and not c.clouds and c.gates.all(func(g): return not g.timer), "No timeout, visitor in another lane does not count")
	leader.local_pos = Maze.project(Vector2(72,0))
	last.local_pos = Maze.project(Vector2(20,0))
	_step(day, 1)
	_check(p.waiting.inside == 2 and not p.has("next_in"), "Count simultaneous occupants, not arrivals")
	leader.local_pos = Maze.project(Vector2(-20,0))
	Wires.tick(day, 7, 0)
	_check(p.has("waiting") and not day.gold, "Pause while waiting")
	_step(day, 1)
	_check(not p.has("waiting") and day.gold == 1 and c.gates.all(func(g): return g.timer == 3.0), "Count met, close and bill once without the old 0.9 s delay")
	_check(p.next_kind == "gas" and is_equal_approx(p.next_in, 0.3), "Start clock at closure")
	_step(day, 35)
	_check(not c.clouds, "No early cloud")
	_step(day, 1)
	_check(c.clouds.size() == 1 and p.next_kind == "bow", "Gas starts at +0.3 s")
	_step(day, 239)
	_check(not c.arrows and not c.bows[0].p, "No early arrow")
	_step(day, 1)
	_check(c.arrows.size() == 1 and c.bows[0].aim == aim, "First arrow at +2.3 s uses the original contact point")
	_step(day, 72)
	_check(not p.has("next_in") and c.bows[0].p == 1.0, "Last arrow at +2.9 s")
	_step(day, 12)
	_check(c.walls == c.base_walls, "Synchronized reopening at +3.0 s")
	var fresh := G.Day.new(s)
	var room: Dictionary = fresh.map[7]
	var preview: Dictionary = room.spikes[0]
	fresh.team[0].local_pos = preview.pos
	Wires.trigger(fresh, fresh.team[0], 7, preview, G.stats("trap", 2), true)
	_step(fresh, 1)
	_check(not preview.has("waiting") and room.gates.all(func(g): return g.timer == 3.0), "Empty-room preview simulates the threshold being met")


func _whole_party() -> void:
	var s := _plan([Lab.LINKS[0], Lab.LINKS[1]])
	_check(not G.set_condition(s, 7, "item:0", "all"), "Choose living party")
	for wave in [2,5,7]:
		s.round = wave
		var day := G.Day.new(s)
		var c: Dictionary = day.map[7]
		var p: Dictionary = c.spikes[0]
		_press(day)
		for i in range(1, day.team.size()):
			_stand(day, i, Vector2.ZERO)
		day.team.back().at = 8
		_step(day, 60)
		_check(p.waiting.needed == day.team.size() and p.waiting.inside == day.team.size() - 1, "Wait for absent teammate in wave %d" % wave)
		day.team.back().at = 7
		_step(day, 1)
		_check(c.gates.all(func(g): return g.timer == 3.0), "Same setting closes for %d heroes" % day.team.size())
		day.team.back().local_pos = p.pos
		day._plates(day.team.back(), 7)
		_step(day, 1)
		_check(day.gold == 1 and not p.has("waiting") and c.gates[0].timer < 3.0, "A follower cannot refresh the same ambush")
		for h in day.team:
			h.local_pos = Maze.project(Vector2(65,0))
		_step(day, 1)
		_check(not p.has("latched"), "Empty zone releases the latch")
	s.round = 5
	var survivors := G.Day.new(s)
	_press(survivors)
	_stand(survivors, 1, Vector2.ZERO)
	survivors.team[2].hp = 0
	_step(survivors, 1)
	_check(survivors.map[7].gates[0].timer == 3.0, "All survivors are present")


func _deadline() -> void:
	var s := Lab.timed(_check)
	_check(not G.set_condition(s, 7, "item:0", "all") and not G.set_timeout(s, 7, "item:0", 50), "Allow five seconds for the party")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var events := []
	var record := func(key):
		if key in ["gate", "poison", "bow"]:
			events.append([key, roundi(day.time * 120)])
	day.sound.connect(record)
	var leader := _press(day)
	_check(p.waiting.remaining == 5.0, "Deadline starts on the first contact")
	_step(day, 300)
	var follower := _stand(day, 1, p.pos)
	day._plates(follower, 7)
	Wires.tick(day, 7, 0.0)
	_check(is_equal_approx(p.waiting.remaining, 2.5) and not day.gold, "Second press and pause do not reset the clock")
	leader.at = 8
	follower.at = 8
	_step(day, 299)
	_check(p.waiting.inside == 0 and not events and not day.gold, "Wait the full five seconds even if the party has moved on")
	_step(day, 1)
	_check(not p.has("waiting") and c.gates.all(func(g): return g.timer == 3.0) and day.gold == 1, "Timeout closes both gates and pays once")
	_check(leader.log.count("等待超时 · 铁门 ×2") == 1 and is_equal_approx(p.next_in, 0.3), "Timeout has its own log and starts the gas delay")
	_step(day, 348)
	day.sound.disconnect(record)
	_check(events == [["gate",600],["gate",600],["poison",636],["bow",876],["bow",912],["bow",948]], "All delays and bursts are measured from the actual drop")
	_check(not p.has("sequence") and day.gold == 1 and day.initial == s, "A timeout does not persist to the layout")
	var fresh := G.Day.new(s)
	_check(not fresh.map[7].spikes[0].has("waiting"), "Fresh round has no running clock")
	_press(fresh)
	_stand(fresh, 1, p.pos)
	_stand(fresh, 2, p.pos)
	_step(fresh, 1)
	_check(fresh.team[0].log.has("全队到齐 · 铁门 ×2") and fresh.map[7].gates[0].timer == 3.0, "All arrivals win before the deadline")
	var preview := G.Day.new(s)
	var trigger: Dictionary = preview.map[7].spikes[0]
	Wires.trigger(preview, preview.team[0], 7, trigger, G.stats("trap", 2), true)
	_step(preview, 1)
	_check(not trigger.has("waiting") and preview.map[7].gates[0].timer == 3.0, "Timed conditions still preview the post-arrival sequence")


func _deadline_clearance() -> void:
	var s := _plan([Lab.LINKS[0], Lab.LINKS[1]])
	_check(not G.set_condition(s, 7, "item:0", 2) and not G.set_timeout(s, 7, "item:0", 1), "Allow a tenth of a second for two")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var h := _press(day)
	var third := _stand(day, 2, Maze.project(Vector2(-48,0)))
	_step(day, 60)
	_check(p.waiting.remaining == 0.0 and p.waiting.blocked and p.waiting.timed_out and not day.gold and c.gates.all(func(g): return not g.timer), "Timeout never crushes a visitor or pays while blocked")
	_stand(day, 1, p.pos)
	third.local_pos = Maze.project(Vector2(-75,0))
	_step(day, 1)
	_check(c.gates.all(func(g): return g.timer == 3.0) and h.log.has("等待超时 · 铁门 ×2"), "Late arrivals do not overwrite the timeout")
	day = G.Day.new(s)
	h = _press(day)
	third = _stand(day, 2, Maze.project(Vector2(-48,0)))
	_step(day, 11)
	var second := _stand(day, 1, p.pos)
	_step(day, 1)
	var wait: Dictionary = day.map[7].spikes[0].waiting
	_check(wait.ready and not wait.timed_out and wait.blocked, "An arrival exactly at the deadline wins")
	second.at = 8
	_step(day, 12)
	third.local_pos = Maze.project(Vector2(-75,0))
	_step(day, 1)
	_check(h.log.has("2 人到位 · 铁门 ×2") and day.gold == 1, "Keep the first trigger while waiting for the doorway to clear")
	day = G.Day.new(s)
	_press(day)
	_step(day, 11)
	p = day.map[7].spikes[0]
	p.disarmed = true
	_step(day, 120)
	_check(not p.has("waiting") and not p.has("sequence") and not day.gold and not day.map[7].gates[0].timer, "Disarming cancels an imminent timeout")


func _thresholds() -> void:
	var s := _plan([Lab.LINKS[0], Lab.LINKS[1]])
	_check(not G.set_condition(s, 7, "item:0", 2), "Two of three")
	_check(G.place(s, 7, "wolf"), "Guard at the threshold")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	_press(day)
	var threshold := Maze.project(Vector2(-45,0))
	var third := _stand(day, 2, threshold)
	c.mobs[0].guard.pos = Vector2.ZERO
	_step(day, 1)
	_check(p.waiting.inside == 1 and p.waiting.blocked, "Feet on a threshold and guards do not count")
	_stand(day, 1, Vector2.ZERO)
	_step(day, 10)
	_check(p.waiting.inside == 2 and p.waiting.blocked and not day.gold, "Both gates stay raised while a third visitor crosses")
	third.local_pos = Maze.project(Vector2(-72,0))
	c.mobs[0].guard.pos = Maze.project(Vector2(48,0))
	_step(day, 480)
	_check(p.waiting.blocked and c.gates.all(func(g): return not g.pending and not g.timer), "A guard blocks both gates even beyond normal shutter timeout")
	c.mobs[0].guard.pos = Maze.project(Vector2(75,0))
	_step(day, 1)
	_check(c.gates.all(func(g): return g.timer == 3.0), "Drop as soon as both thresholds are clear")
	_check(G.configure_trap(s, 7, "item:1", "plate") and not G.toggle_link(s, 7, "item:1", Lab.LINKS[0]), "A second plate shares one gate")
	day = G.Day.new(s)
	c = day.map[7]
	c.mobs[0].guard.pos = Vector2.ZERO
	day._plates(_stand(day, 2, c.spikes[1].pos), 7)
	_step(day, 60)
	_check(c.gates[0].timer > 0 and not c.gates[1].timer, "Only the shared shutter closed")
	_press(day)
	_stand(day, 1, Vector2.ZERO)
	_step(day, 1)
	_check(c.gates.all(func(g): return g.timer == 3.0), "Refresh the already closed shared gate in sync")


func _wait_cancel() -> void:
	var s := Lab.build(_check)
	_check(not G.set_condition(s, 7, "item:0", 4), "Set a fixed target above the current party size")
	var day := G.Day.new(s)
	var p: Dictionary = day.map[7].spikes[0]
	_press(day)
	_stand(day, 1, Vector2.ZERO)
	_stand(day, 2, Vector2.ZERO)
	_step(day, 1)
	_check(p.waiting.inside == 3 and p.waiting.needed == 4, "Fixed target never shrinks to fit a smaller party")
	p.disarmed = true
	_step(day, 1)
	_check(not p.has("waiting") and not day.gold and not p.has("sequence"), "Disarming cancels the wait without charge")
	day = G.Day.new(s)
	_check(not day.map[7].spikes[0].has("waiting"), "A new round starts unarmed")
	for tick in 120 * 30:
		day.tick(STEP)
		if day.is_done():
			break
	var c: Dictionary = day.map[7]
	_check(day.is_done() and c.open and c.spikes[0].hits and c.walls == c.base_walls and not c.clouds and not c.arrows, "Unreachable target never blocks the expedition")


func _overlap() -> void:
	var s := _plan([Lab.LINKS[2]])
	_check(not G.edit_link(s, 7, "item:0", 0, {"shots":3}), "Start a volley immediately")
	_check(not G.toggle_link(s, 7, "item:0", Lab.LINKS[0]) and not G.edit_link(s, 7, "item:0", 1, {"delay":2}), "Close a gate during the volley")
	_check(G.configure_trap(s, 7, "item:1", "plate") and not G.toggle_link(s, 7, "item:1", Lab.LINKS[2]), "Share the same bow")
	_check(not G.edit_link(s, 7, "item:1", 0, {"delay":3}), "Second plate's independent clock")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := _press(day)
	var other := _stand(day, 1, c.spikes[1].pos)
	day._plates(other, 7)
	_check(c.arrows.size() == 1 and c.bows.size() == 1 and c.spikes[0].get("next_kind") == "gate", "Later step interleaves with the volley")
	_step(day, 24)
	_check(c.gates[0].timer == 3.0 and c.bows[0].aim == h.local_pos, "Gate delay is relative to the first bolt")
	_step(day, 12)
	_check(c.bows[0].aim == other.local_pos and not c.spikes[1].has("next_in"), "Shared bow takes the other plate's aim")
	_step(day, 12)
	_check(c.bows[0].aim == h.local_pos and is_equal_approx(c.spikes[0].get("next_in", 0.0), 0.4), "First volley keeps its original aim and default interval")
	c.spikes[0].disarmed = true
	_step(day, 60)
	_check(not c.spikes[0].has("next_in") and not c.bows[0].p and c.gates[0].timer > 0, "Disarming cancels remaining bolts and leaves the closed gate in place")


func _disarm_sequence() -> void:
	var s := _plan([Lab.LINKS[3]])
	_check(not G.edit_link(s, 7, "item:0", 0, {"delay":5}), "Queue the vent")
	_check(not G.toggle_link(s, 7, "item:0", Lab.LINKS[2]) and not G.edit_link(s, 7, "item:0", 1, {"delay":5}), "Queue a second device")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	_press(day)
	c.spikes[1].disarmed = true
	_step(day, 119)
	_check(not c.clouds and not c.arrows and c.spikes[0].get("next_kind") == "bow", "Skipping a disarmed vent preserves the next start time")
	_step(day, 1)
	_check(c.arrows.size() == 1 and not c.spikes[0].has("next_kind"), "Delayed bow runs without any active gate or cloud")


func _travel() -> void:
	var s := G.fresh()
	G.empty(s)
	s.round = 5
	s.levels.trap = 8
	for i in range(5,9):
		G.road(s,i,i+1)
	_check(G.place(s,7,"trap") and G.configure_trap(s,7,"fixture","plate"), "Primary switch on the exit leg")
	var n := Maze.bounds(G.Layout.extent(s.cells[7], G.room_scale(8)))
	var walls := Maze.stroke(Vector2i(2,-n.y),Vector2i(2,-1)) + Maze.stroke(Vector2i(2,1),Vector2i(2,n.y))
	_check(not G.set_walls(s,7,walls) and not G.toggle_link(s,7,"fixture",Lab.LINKS[1]), "Close the exit")
	var day := G.Day.new(s)
	var h: Dictionary = day.team[0]
	var waiting := Vector2.INF
	for tick in 120 * 30:
		day.tick(STEP)
		if day.is_done():
			break
		if h.gate_wait:
			if not waiting.is_finite():
				waiting = h.local_pos
			if h.local_pos != waiting or h.phase != "walk" or h.from != 7:
				_check(false, "Suspended bridge leg must not teleport")
				return
	_check(waiting.is_finite() and not waiting.is_zero_approx() and day.is_done() and h.hp > 0, "Visitors wait in place and resume on opening")


func _interrupt() -> void:
	var s := _plan([Lab.LINKS[1]])
	_check(G.place(s,7,"wolf"), "Guard")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := _press(day)
	var m: Dictionary = c.mobs[0]
	m.guard.pos = Maze.project(Vector2(63,0))
	m.target = h.i
	m.phase = "leap"
	m.jump = Maze.project(Vector2(-30,0))
	_step(day,1)
	G.Day.Clash._mob_step(day,c,m,STEP)
	_check(m.phase == "chase" and m.offset == Vector2.ZERO, "The falling door interrupts a leap")
	var start := Maze.project(Vector2(27,0))
	var other := _stand(day,1,start)
	other.push_path = PackedVector2Array([start, m.guard.pos])
	other.push_span = 0.25
	other.push_time = 0.25
	other.push_room = 7
	while other.push_time > 0:
		G.Day.Effects.tick(day,other,STEP)
	_check(Nav.clear(c,start,other.local_pos) and Maze.uv(other.local_pos).x <= 40, "Closed door stops an earlier push")


func _combat() -> void:
	var s := Lab.build(_check)
	_check(G.place(s,7,"wolf") and G.decorate(s,7,"guard:0",Maze.project(Vector2(76,38))), "Ambush across the gates")
	var fighting := false
	var locked := false
	for wave in range(1, 21 if "--stress" in OS.get_cmdline_user_args() else 8):
		s.round = wave
		var day := G.Day.new(s)
		day.keep_patrols(G.Day.new(s))
		var c: Dictionary = day.map[7]
		for tick in 120 * 60:
			day.tick(STEP)
			if day.is_done():
				break
			if c.fighters:
				fighting = true
				if c.gates[0].timer > 0:
					locked = true
				for h in c.fighters:
					if not Nav.clear(c,h.local_pos,h.local_pos):
						_check(false,"Hero inside a wall in combat")
						return
				for m in c.mobs:
					if m.hp and not Nav.clear(c,m.guard.pos,m.guard.pos):
						_check(false,"Guard inside a wall in combat")
						return
		_check(day.is_done(), "Combat ends on wave %d" % wave)
	_check(fighting and locked, "Gates activated while in combat")
