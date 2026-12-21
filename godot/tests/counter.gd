extends "res://tests/wires.gd"
## Drive actual scouting, bolts and evasion without scripting a press.
const Scout = G.Day.Scout


func _initialize():
	_before_contact()
	_gate_wait()
	_volley()
	_shared()
	_blocked()
	_multiple()
	_gate_blocks_route()
	_shared_burst()
	print("Counterfire checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _setup(settings: Dictionary) -> Dictionary:
	var s := _plan([Lab.LINKS[2]])
	s.round = 6
	_check(not G.edit_link(s, 7, "item:0", 0, settings), "Configure the standalone bow")
	return s


func _work(day, h: Dictionary, ticks: int):
	for i in ticks:
		_step(day, 1)
		Scout.think(day, h, STEP)


func _before_contact():
	var s := _setup({"aim":"plate", "delay":30, "counter":true})
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-35, 0)))
	_work(day, h, 32)
	_check(p.known and h.has("job") and not h.disarming and not c.arrows, "Discovery and approach do not fire the bow")
	for i in 40:
		_work(day, h, 1)
		if h.disarming:
			break
	_check(h.disarming and c.arrows.size() == 1 and c.bows[0].get("mark") == h.local_pos, "Immediate first bolt aims at the actual worker")
	_check(((h.local_pos - p.pos) * Nav.GROUND).length() > G.PLATE_RADIUS and not p.hits and not p.p and not p.has("sequence") and not day.gold, "No press or income")
	_step(day, 60)
	_check(h.hp == h.max - G.stats("trap", s.levels.trap).atk and h.has("evade") and not h.disarming and not p.work, "A real bolt interrupts the attempt through evasion")
	_check(not c.arrows and not p.disarmed and day.initial == s, "No permanent changes from counterfire")
	var reached_bow := false
	var returned := false
	var hp: int = h.hp
	for i in 720:
		day.tick(STEP)
		if h.disarming and is_same(h.job, c.bows[0]):
			reached_bow = true
			_check(((h.local_pos - h.job.pos) * Nav.GROUND).length() <= Scout.REACH + 0.01, "Work is done beside the mount")
		if h.disarming and is_same(h.job, p):
			if not returned:
				_check(p.work < 0.02 and c.bows[0].disarmed, "Restart from zero only after disabling the guard")
			returned = true
		if p.disarmed:
			break
	_check(reached_bow and returned and p.disarmed and h.hp == hp and not c.arrows, "After evading, disarm the bow and return instead of taking another hit")
	_check(day.initial == s and not G.Day.new(s).map[7].bows[0].disarmed, "A fresh expedition restores the bow")


func _gate_wait():
	var s := Lab.build(_check)
	s.round = 6
	_check(not G.set_condition(s, 7, "item:0", "all") and not G.set_timeout(s, 7, "item:0", 30), "Keep an independent occupancy program")
	_check(not G.edit_link(s, 7, "item:0", 2, {"aim":"zone","priority":"low_hp","counter":true,"delay":20}), "Guard with a zone bow")
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow","edge":[0,-3,1,-3]}), "An unguarded second bow")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(0,-20)))
	var other := _stand(day, 1, p.pos)
	other.hp = 1
	_work(day, h, 1)
	_check(not Wires.inside_zone(h.local_pos, p.count_zone) and c.arrows.size() == 1 and c.bows[0].aim == h.local_pos and not c.bows[1].p, "Protection ignores the counting zone and normal priorities, only enabled bows react")
	_check(not p.has("waiting") and not p.has("sequence") and not c.clouds and c.gates.all(func(g): return not g.timer and not g.pending), "No other output or countdown starts")
	day._plates(other, 7)
	_check(p.has("waiting") and p.waiting.remaining == 3.0 and p.hits == [1], "A later real press starts the ordinary clock")
	Scout.release(h)
	_work(day, h, 1)
	_check(c.arrows.size() == 1 and is_same(h.get("job"), c.bows[0]) and is_equal_approx(p.waiting.remaining, 3.0 - STEP), "Pursuing the exposed mount leaves the gate clock running")


func _volley():
	var s := _setup({"counter":true, "shots":3, "interval":1})
	var day := G.Day.new(s)
	var p: Dictionary = day.map[7].spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-20,0)))
	var fired := []
	var record := func(key):
		if key == "bow":
			fired.append(roundi(day.time * 120))
	day.sound.connect(record)
	_work(day, h, 26)
	_check(fired == [1, 13, 25], "One burst per attempt at the configured interval")
	day.sound.disconnect(record)
	Scout.release(h)
	_check(day.map[7].arrows.size() == 3, "Launched arrows stay in flight")
	day = G.Day.new(s)
	p = day.map[7].spikes[0]
	h = _stand(day, 0, p.pos + Maze.project(Vector2(-20,0)))
	_work(day, h, 1)
	Scout.release(h)
	_step(day, 24)
	_check(day.map[7].arrows.size() == 1, "Interruption cancels unfired bolts")
	s = _setup({"counter":true,"shots":2,"interval":12})
	day = G.Day.new(s)
	p = day.map[7].spikes[0]
	h = _stand(day, 0, p.pos + Maze.project(Vector2(-20,0)))
	day.bless(0)
	_work(day, h, 150)
	_check(p.disarmed and not h.shield and h.hp == h.max and not day.map[7].arrows and not day.gold, "A blocked hit allows completion, which cancels the last bolt")


func _shared():
	var s := _setup({"counter":true})
	_check(G.configure_trap(s, 7, "item:1", "plate") and not G.toggle_link(s, 7, "item:1", Lab.LINKS[2]), "An unguarded plate shares the mount")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := _stand(day, 0, c.spikes[1].pos + Maze.project(Vector2(0,20)))
	_work(day, h, 111)
	_check(c.spikes[1].disarmed and not c.spikes[0].disarmed and h.hp == h.max and not c.arrows, "Disarming a different plate never alerts this link")
	_press(day)
	_check(c.arrows.size() == 1 and day.gold == 1, "The guarded plate still fires normally on contact")


func _blocked():
	var s := _setup({"counter":true})
	var walls: Array = s.cells[7].layout.walls.duplicate()
	walls.append_array(Maze.stroke(Vector2i(-2,-2), Vector2i(1,-2)))
	_check(not G.set_walls(s, 7, walls), "Block firing lane")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var h := _stand(day, 0, c.spikes[0].pos + Maze.project(Vector2(-20,0)))
	_work(day, h, 1)
	_check(h.disarming and not c.arrows and not c.bows[0].p, "Do not shoot through a wall or switch to another target")
	_work(day, h, 115)
	_check(c.spikes[0].disarmed and not c.spikes[0].has("defenders") and not c.bows[0].disarmed, "A concealed bow that did not fire remains unknown")


func _scout_step(day, h: Dictionary):
	_step(day, 1)
	if G.Day.Effects.tick(day, h, STEP) or (h.has("evade") and G.Day.Escape.tick(day, h, STEP)):
		return
	Scout.think(day, h, STEP)


func _multiple():
	var s := _setup({"counter":true})
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow", "edge":[0,-3,1,-3], "counter":true}), "Add second defender")
	_check(not G.toggle_link(s, 7, "item:0", {"kind":"bow", "edge":[2,1,2,2]}), "Add ordinary bow")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-20,0)))
	var smooth := true
	var order := []
	for i in 1200:
		var start: Vector2 = h.local_pos
		_scout_step(day, h)
		smooth = smooth and Nav.clear(c, start, h.local_pos) and ((h.local_pos - start) * Nav.GROUND).length() <= 121 * STEP + 0.001
		if h.disarming and h.job.get("kind") == "bow":
			var id: int = c.bows.find(h.job)
			if id not in order:
				order.append(id)
		if p.disarmed:
			break
	_check(order.size() == 2 and h.log.count("拆除墙弩") == 2 and c.bows[0].disarmed and c.bows[1].disarmed, "Both exposed bows are dismantled")
	_check(smooth and p.disarmed and not p.hits and not c.bows[2].disarmed and h.hp > 0, "Walk around the plate, leave an ordinary bow alone, then finish safely")


func _gate_blocks_route():
	var s := _setup({"counter":true})
	_check(G.configure_trap(s, 7, "item:1", "plate"), "Set up an independent shutter switch")
	_check(not G.toggle_link(s, 7, "item:1", {"kind":"gate", "edge":[-2,-2,2,-2]}), "Seal the bow inside a temporary alcove")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-20,0)))
	for i in 120:
		_scout_step(day, h)
		if h.has("disarm_route"):
			break
	_check(h.has("disarm_route") and not h.disarming, "Walking to the protected mount")
	day._plates(_stand(day, 1, c.spikes[1].pos), 7)
	var hp: int = h.hp
	for i in 300:
		_scout_step(day, h)
	_check(c.gates[0].timer > 0 and not h.has("job") and p.worker == -1 and c.bows[0].worker == -1, "Release both reservations when the shutter blocks the route")
	_check(not p.disarmed and not c.bows[0].disarmed and h.hp == hp and h.log.count("拆板反击 · 1 号墙弩") == 1, "No remote disarm or repeated attempts against the guarded plate")
	for i in 700:
		_scout_step(day, h)
		if p.disarmed:
			break
	_check(c.bows[0].disarmed and p.disarmed and h.hp == hp, "Opening the gate gives a safe route back to the bow")


func _shared_burst():
	var s := _setup({"counter":true})
	_check(G.configure_trap(s, 7, "item:1", "plate"), "Another plate shares the guard")
	_check(not G.toggle_link(s, 7, "item:1", Lab.LINKS[2].merged({"delay":45, "counter":true})), "Queue a normal delayed shot")
	_check(not G.toggle_link(s, 7, "item:1", Lab.LINKS[1].merged({"delay":5})), "Add a later independent gate")
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	var p: Dictionary = c.spikes[0]
	var other: Dictionary = c.spikes[1]
	var h := _stand(day, 0, p.pos + Maze.project(Vector2(-20,0)))
	day._plates(_stand(day, 1, other.pos), 7)
	var shots := []
	var record := func(key):
		if key == "bow":
			shots.append(day.time)
	day.sound.connect(record)
	for i in 599:
		if p.disarmed:
			_step(day, 1)
		else:
			_scout_step(day, h)
	_check(c.bows.size() == 1 and c.bows[0].disarmed and shots.size() == 1 and not c.gates[0].timer, "Shared mount cancels outstanding shots on every plate")
	_step(day, 1)
	_check(c.gates[0].timer == Wires.GATE_TIME, "Other steps keep their launch time")
	h.local_pos = other.pos + Maze.project(Vector2(0,20))
	_work(day, h, 115)
	_check(other.disarmed and shots.size() == 1 and not other.has("defenders"), "A second plate cannot make a dismantled guard fire")
	day.sound.disconnect(record)
