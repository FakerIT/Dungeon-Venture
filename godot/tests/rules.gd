extends SceneTree

# Run with the Godot console executable and --headless --path godot --script res://tests/rules.gd
const G = preload("res://game.gd")
const STRAIGHT := [5, 6, 7, 8, 9]
var failures := 0


func _initialize() -> void:
	seed(779)
	_construction()
	_expedition()
	_upgrades()
	_professions()
	_progression()
	_saves()
	_random_boards()
	if failures == 0:
		print("Rules passed: construction, combat, upgrading, progression, migration and 96 generated layouts.")
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run(day: G.Day) -> G.Day:
	while not day.is_done() and day.time < 450:
		day.tick(1.0 / 120)
	_check(day.is_done(), "Party stalled")
	_check(day.map.all(func(c): return c.user == -1 and c.fighters.is_empty()), "Combat or service still active")
	_check(day.team.all(func(h): return h.done and h.hp >= 0 and h.hp <= h.max), "Invalid hero end state")
	return day


func _link(s: Dictionary, path: Array) -> void:
	for j in range(1, path.size()):
		G.road(s, path[j - 1], path[j])


func _corridor(cards: Array) -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	_link(s, STRAIGHT)
	for pair in cards:
		s.stock[pair[1]] += 1
		_check(G.place(s, pair[0], pair[1]), "Placement failed")
	return s


func _construction() -> void:
	var s := G.fresh()
	_check(G.routes(s) == [STRAIGHT, [5, 6, 1, 2, 3, 8, 9]], "Opening routes changed")
	_check(G.line(0, 13) == [0, 1, 2, 3, 8, 13] and G.line(19, 5) == [19, 18, 17, 16, 15, 10, 5], "Road bends")
	for edge in [[-1, 0], [4, 5], [9, 10], [19, 20], [2, 2], [4, 8], [0, 2], [6, 5]]:
		_check(not G.road(s, edge[0], edge[1]), "Invalid edge")
	_check(G.road(s, 6, 5, true) and G.routes(s) == [[], []], "Road removal")
	var day := G.Day.new(s)
	_check(day.is_done() and not G.settle(s, day) and not G.advance(s), "Disconnected settlement")
	_check(G.move(s, 5, 0) and G.move(s, 9, 19), "Moving gates")
	G.empty(s)
	var original: Dictionary = s.stock.duplicate()
	_check(G.used(s, 0) and not G.used(s, 5), "Road cleanup")
	_check(G.place(s, 6, "chest") and G.place(s, 6, "slime") and G.place(s, 6, "shop"), "Layers")
	_check(s.stock.chest == original.chest and not G.place(s, 6, "shop"), "Room refund")
	_check(not G.place(s, 0, "chest") and not G.take(s, 19), "Gate protection")
	_check(G.move(s, 6, 7) and G.take(s, 7) and s.cells[7].room == "shop", "Take guard first")
	G.empty(s)
	_check(original == s.stock, "Stock conservation")
	_link(s, G.line(0, 19))
	_check(_run(G.Day.new(s)).gold == 10, "Unimpeded departure fees")


func _expedition() -> void:
	var s := G.fresh()
	var before := s.duplicate(true)
	var day := G.Day.new(s)
	_check(not G.settle(s, day), "Premature settlement")
	_run(day)
	_check(before == s and day.gold == 32 and day.team[0].hp == 11 and day.team[1].hp == 9, "First round balance")
	_check(day.map[6].hits == [0] and day.map[6].spikes[0].disarmed, "Rogue disarms the revealed plate")
	_check(G.settle(s, day) and not G.settle(s, day) and s.gold == 32 and s.total == 2, "Single settlement")
	_check(G.advance(s) and not G.advance(s) and not G.settle(s, day), "Round transition")
	day = G.Day.new(before)
	_check(not day.bless(2) and day.bless(0) and not day.bless(1), "Bell uses")
	_check(_run(day).gold == 20 and day.team[0].hp == 9, "Bell skips pharmacy")
	day = _run(G.Day.new(_corridor([[6, "chest"], [6, "slime"]])))
	_check(day.gold == 20 and day.team[0].atk == 5 and day.team[1].atk == 3, "Shared guard and treasure")
	day = _run(G.Day.new(_corridor([[6, "shrine"], [7, "bat"], [7, "forge"]])))
	_check(day.gold == 27 and day.team[0].hp == 12 and day.team[1].atk == 5, "Shield and forge")
	day = _run(G.Day.new(_corridor([[6, "imp"], [6, "trap"], [7, "wolf"], [8, "spring"]])))
	_check(day.gold == 26 and day.team[0].hp == 7 and day.team[1].hp == 9 and day.map[6].hits.is_empty(), "Disarm under guard and recover")


func _upgrades() -> void:
	var s := G.fresh()
	_check(not G.upgrade(s, "shop") and not G.upgrade(s, "entry"), "Unaffordable and invalid cards")
	G.settle(s, _run(G.Day.new(s)))
	_check(not G.upgrade(s, "slime"), "Upgrade outside planning")
	G.advance(s)
	_check(G.upgrade(s, "trap") and G.upgrade(s, "chest") and s.gold == 0 and s.earned == 32, "Separate gross receipts")
	for k in G.TYPES:
		s = G.fresh()
		s.gold = 999
		s.earned = 999
		for level in range(1, G.MAX_LEVEL):
			var old: int = s.gold
			var price := G.cost(s, k)
			_check(price > 0 and G.upgrade(s, k) and s.gold == old - price and s.levels[k] == level + 1, "Upgrade " + k)
			_check(G.detail(k, level) != G.detail(k, level + 1) and G.summary(k, level) != G.summary(k, level + 1), "Card description " + k)
		_check(not G.upgrade(s, k) and G.cost(s, k) == 0, "Maximum level")
		_check(G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Upgrade save " + k)
	# Two copies and two parties share one permanent upgrade.
	s = _corridor([[6, "forge"], [8, "forge"]])
	s.gold = 16
	s.earned = 16
	G.upgrade(s, "forge")
	var day := _run(G.Day.new(s))
	_check(day.gold == 46 and day.team[0].atk == 10 and day.team[1].atk == 9, "All copies upgraded")
	s = _corridor([[6, "slime"]])
	s.levels.slime = 2
	day = _run(G.Day.new(s))
	_check(day.map[6].mobs[0].max == 11 and day.team[0].hp == 4 and day.gold == 18, "Stronger guard and counterattack")
	s = _corridor([[6, "shrine"], [7, "trap"], [8, "trap"]])
	s.levels.shrine = 2
	day = _run(G.Day.new(s))
	_check(day.gold == 14 and day.team[0].hp == 12 and day.team[1].hp == 9, "Two shield charges per visitor")
	s = _corridor([[6, "trap"], [7, "trap"], [8, "shop"]])
	s.levels.shop = 2
	day = _run(G.Day.new(s))
	_check(day.gold == 26 and day.team[0].hp == 12 and day.team[1].hp == 9, "Only the wounded knight needs the upgraded shop")


func _professions() -> void:
	var s := _corridor([[6, "trap"], [7, "trap"]])
	s.round = 2
	var day := _run(G.Day.new(s))
	_check(day.team[1].hp == day.team[1].max and day.team[1].dodge, "Walking around a plate saves the ranger's dodge")
	day = G.Day.new(s)
	var ranger := day.team[1]
	for i in [6, 7]:
		ranger.local_pos = day.map[i].spikes[0].pos
		day._plates(ranger, i)
	_check(not ranger.dodge and ranger.hp == ranger.max - 3, "Ranger dodges only the first physical contact")
	s = G.fresh()
	s.round = 3
	s.cells[2] = {"room": "spring", "foe": "slime"}
	day = _run(G.Day.new(s))
	_check(2 in day.team[2].path and day.team[2].strikes == 1, "Mage seeks springs and gains extra first strike damage")
	s.round = 4
	s.cells[2].room = "shrine"
	day = _run(G.Day.new(s))
	_check(2 in day.team[0].path and day.team[0].log[0] == "挡下地刺", "Paladin route and protection")
	s = _corridor([[6, "trap"], [7, "trap"], [8, "imp"]])
	s.round = 5
	s.levels.trap = 4
	day = _run(G.Day.new(s))
	_check(day.team[0].hp == 5 and day.team[0].strikes == 1, "Berserker rage at low health")


func _progression() -> void:
	var s := G.fresh()
	var seen := {}
	var first_five := []
	var prev_hp := 0
	var prev_atk := 0
	for r in range(1, 26):
		var team := G.roster(r)
		var hp := 0
		var atk := 0
		_check(team.size() == (2 if r < 3 else (3 if r < 6 else 4)), "Party size")
		_check(team[0].elite == (r >= 5), "Elite arrivals")
		for h in team:
			hp += h.max
			atk += h.atk
			if h.kind in seen:
				_check(h.max > seen[h.kind].max and h.atk >= seen[h.kind].atk, "Hero progression " + h.kind)
			seen[h.kind] = h
		_check(hp > prev_hp and atk > prev_atk, "Party difficulty in round %d" % r)
		prev_hp = hp
		prev_atk = atk
		# Spend only earned coins. Diversify now that repeat hits are rare.
		if r == 2:
			G.upgrade(s, "chest")
			G.upgrade(s, "slime")
		elif r == 3:
			G.upgrade(s, "shop")
		elif r == 4:
			G.upgrade(s, "trap")
		var day := _run(G.Day.new(s))
		if r <= 5:
			first_five.append(day.gold)
		_check(G.settle(s, day), "Settlement in round %d" % r)
		_check(G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Report round-trip")
		_check(G.advance(s), "Deal in round %d" % r)
	_check(seen.size() == 6, "All professions must appear")
	_check(first_five.reduce(func(a, b): return a + b) >= 180, "Five-round challenge should be reachable by upgrading")
	print("First five rounds on starter layout, with four upgrades: ", first_five)


func _saves() -> void:
	var s := G.fresh()
	for corrupt in [
		func(d): d.roads.append("4-5"),
		func(d): d.roads.append("6-7"),
		func(d): d.cells[5].foe = "slime",
		func(d): d.cells[9].room = "hall",
		func(d): d.levels.imp = G.MAX_LEVEL + 1,
		func(d): d.stock.bat = -1,
		func(d): d.gold = NAN,
		func(d): d.draw.pop_back(),
		func(d): d.earned = "none",
		func(d): d.report = {},
	]:
		var broken := s.duplicate(true)
		corrupt.call(broken)
		_check(G.restore(broken).is_empty(), "Accepted invalid save")
	G.settle(s, _run(G.Day.new(s)))
	s.version = 4
	s.round = 7
	s.erase("levels")
	s.erase("earned")
	for c in s.cells:
		for layer in ["room", "foe"]:
			if not c[layer]:
				c[layer] = null
	for h in s.report.heroes:
		h.erase("kind")
		h.erase("name")
	var imported := G.import_legacy(JSON.parse_string(JSON.stringify(s)))
	_check(imported.round == 7 and imported.earned == 32 and imported.report.heroes.size() == 2, "Legacy settlement")
	_check(imported == G.restore(imported) and not G.settle(imported, _run(G.Day.new(imported))), "No second payout on import")
	_check(G.advance(imported) and imported.round == 8 and imported.gold == 32 and G.roster(imported.round).size() == 4, "Legacy advance")


func _random_boards() -> void:
	for n in 96:
		var s := G.fresh()
		G.empty(s)
		s.round = n % 25 + 1
		G.move(s, 5, randi_range(0, 19))
		G.move(s, s.cells.find_custom(func(c): return c.room == "exit"), randi_range(0, 19))
		var a: int = s.cells.find_custom(func(c): return c.room == "entry")
		var b: int = s.cells.find_custom(func(c): return c.room == "exit")
		_link(s, G.line(a, b))
		for i in 20:
			for j in G.neighbors(i):
				if j > i and randf() < 0.68:
					G.road(s, i, j)
			if not G.gate(s.cells[i]):
				for pool in [G.ROOMS, G.FOES]:
					if randf() < 0.7:
						var k: String = pool.pick_random()
						s.stock[k] += 1
						s.levels[k] = randi_range(1, G.MAX_LEVEL)
						G.place(s, i, k)
		var day := _run(G.Day.new(s))
		for h in day.team:
			_check(h.path.front() == a and h.path.back() == b, "Path endpoints")
			for i in range(1, h.path.size()):
				_check(G.key(h.path[i - 1], h.path[i]) in s.roads, "Walked through wall")
		_check(G.settle(s, day) and G.restore(s) == s, "Random settlement")
