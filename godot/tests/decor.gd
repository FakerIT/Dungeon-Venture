extends SceneTree
## Run with --headless --path godot --script res://tests/decor.gd.
## This exercises the same serialized state and fixed-step simulation as a real run.
const G = preload("res://game.gd")
const Ledger = preload("res://ledger.gd")
const Motion = preload("res://room_motion.gd")
const Nav = preload("res://room_nav.gd")
const STEP := 1.0 / 120.0
const SAVE := "res://.godot/decor-test.json"
const POST := Vector2(92, 8)
const FIXTURE := Vector2(0, -53)
var failures := 0


func _initialize() -> void:
	seed(7783)
	_inventory()
	_hazards()
	_shared_service()
	_expedition()
	print("Room decoration checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _room(kind := "chest", guards := 0, level := 8) -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	s.gold = 600
	s.earned = s.gold
	s.round = 6
	for k in G.TYPES:
		s.stock[k] = 4
	G.move(s, 5, 6)
	G.move(s, 9, 8)
	G.road(s, 6, 7)
	G.road(s, 7, 8)
	if kind:
		s.levels[kind] = level
		_check(G.place(s, 7, kind), "Build room")
	for i in guards:
		_check(G.place(s, 7, G.FOES[i % G.FOES.size()]), "Place guard %d" % i)
	return s


func _put(s: Dictionary, key: String, point: Vector2) -> void:
	_check(G.decorate(s, 7, key, point), "Cannot place %s at %s" % [key, point])


func _inventory() -> void:
	var s := _room("chest", 2, 7)
	var before := s.duplicate(true)
	for i in [-1, 5, 6, 8, 20]:
		_check(not G.decorate(s, i, "pillar", Vector2.ZERO), "Reject empty tile, gate or invalid index")
	_check(not G.decorate(s, 7, "guard:2", POST), "Missing guard")
	_check(not G.decorate(s, 7, "fixture", Vector2(200, 200)), "Outside floor")
	_check(s == before, "Rejected coordinates must not alter cards or layout")
	_put(s, "fixture", FIXTURE)
	_put(s, "guard:0", POST)
	_put(s, "guard:1", -POST)
	_put(s, "barrel", Vector2.ZERO)
	_put(s, "item:0", Vector2(8, 4))
	_put(s, "trap", Vector2(0, 50))
	if failures:
		return
	_check(s.stock.trap == 3 and s.stock.chest == 3, "One room, one trap card")
	var full := s.duplicate(true)
	_check(not G.decorate(s, 7, "chest", Vector2(8, 4)), "No overlapping solid items")
	_check(not G.decorate(s, 7, "item:1", POST) and s == full, "Protect guard posts and inventory")
	var layout: Dictionary = full.cells[7].layout
	_check(G.upgrade(s, "chest") and s.cells[7].layout == layout, "Upgrading keeps local positions")
	_check(Ledger.write(s, SAVE) and Ledger.read(SAVE) == s, "Save and restore the custom room")
	for bad in [
		{"items":[{"kind":"wolf", "at":[0, 0]}]}, {"items":[{"kind":"trap", "at":[300, 2]}]},
		{"posts":{"5":[0, 0]}}, {"fixture":[1]}, {"fixture":"broken"}
	]:
		var corrupt := s.duplicate(true)
		corrupt.cells[7].layout = bad
		_check(G.restore(corrupt).is_empty(), "Reject malformed layout %s" % bad)
	_check(G.remove_decor(s, 7, "item:1") and s.stock.trap == 4, "Refund trap once")
	_check(not G.remove_decor(s, 7, "item:1") and s.stock.trap == 4, "No duplicate refund")
	_check(G.take(s, 7) and G.restore(s) == s, "Recall removes its guard post")
	_check(G.remove_decor(s, 7, "guard:0") and G.foes(s.cells[7]).size() == 1, "Free patrol keeps guard")
	_check(G.move(full, 7, 2) and full.cells[2].layout == layout, "Move room with interior intact")
	_check(G.place(full, 2, "shop") and full.stock.trap == 4 and full.stock.chest == 4, "Replacement returns both cards")
	G.empty(full)
	_check(full.stock.values().all(func(n): return n == 4), "Clearing returns all cards exactly once")
	var lair := _room("", 1)
	_put(lair, "guard:0", Vector2(22, 5))
	_check(G.take(lair, 7) and not lair.cells[7].has("layout"), "No orphan layout when the last guard leaves")
	var empty := _room()
	empty.stock.trap = 0
	_check(not G.decorate(empty, 7, "trap", Vector2(0, 50)), "No free traps")
	var limit := _room()
	for x in [-72, 0, 72]:
		for y in [-40, 40]:
			_put(limit, "crate", Vector2(x, y))
	_check(not G.decorate(limit, 7, "pillar", Vector2(98, 0)), "No seventh item even if space remains")


func _hazards() -> void:
	# A visitor crosses one plate. In the second scenario all lanes miss it.
	var s := _room()
	s.round = 8 # Mage leads, no thief to disarm it first.
	var floor_cell: Dictionary = G.Day.new(s).map[7]
	var landing := Motion.arrival(floor_cell, 1, 0, 4).round()
	_put(s, "trap", landing)
	var day := G.Day.new(s)
	if day.map[7].pieces.is_empty():
		return
	while not day.is_done() and day.time < 45:
		day.tick(STEP)
	var hits: Array = day.map[7].pieces[0].hits
	_check(day.is_done() and hits.count(0) == 1, "Trigger placed spikes exactly once on contact")
	_check(day.team[0].hp == day.team[0].max - G.stats("trap", 1).atk, "Spikes apply actual damage")
	s = _room("trap")
	_put(s, "fixture", Vector2(0, -47))
	day = G.Day.new(s)
	while not day.is_done() and day.time < 45:
		day.tick(STEP)
	_check(day.is_done() and day.team.all(func(h): return h.hp == h.max), "Avoid relocated spikes off the route")


func _shared_service() -> void:
	# A visitor approaching a side chest doesn't claim a spot at the spring.
	var s := _room("spring")
	_put(s, "chest", Vector2(76, 0))
	var day := G.Day.new(s)
	var sharing := false
	while not day.is_done() and day.time < 45:
		day.tick(STEP)
		if day.team[0].phase == "approach" and day.team[0].loot_id == 0:
			sharing = sharing or day.team[1].phase == "approach"
	_check(sharing, "A second visitor can approach the spring during looting")
	_check(day.is_done() and day.map[7].pieces[0].open, "Loot the second fixture")
	_check(day.gold == 25 + G.stats("chest", 1).gold + 4 * G.stats("spring", 8).gold, "All four use the spring")


func _outside_blocks(c: Dictionary, p: Vector2) -> bool:
	for block in c.blocks:
		if ((p - block.pos) * Vector2(1, 2)).length() < block.radius - 0.05:
			return false
	return true


func _expedition() -> void:
	var s := _room("chest", 6)
	_put(s, "fixture", FIXTURE)
	_put(s, "guard:0", POST)
	_put(s, "pillar", Vector2.ZERO)
	_put(s, "crate", Vector2(-84, -16))
	_put(s, "chest", Vector2(0, 52))
	var day := G.Day.new(s)
	var c: Dictionary = day.map[7]
	if c.pieces.size() != 3:
		_check(false, "All objects materialize")
		return
	var start := Vector2(-52, 0)
	var end := Vector2(52, 0)
	var path := Nav.path(c, start, end)
	_check(not Nav.clear(c, start, end) and path.size() > 2, "A pillar requires a detour")
	_check(Nav.sample(path, 0).is_equal_approx(start) and Nav.sample(path, 1).is_equal_approx(end), "Path endpoints")
	for j in range(1, path.size()):
		_check(Nav.clear(c, path[j - 1], path[j]), "Every path segment clears obstacles")
	_check(c.posts[0] == POST and c.mobs[0].guard.pos == POST, "Materialize guard post")
	var safe := true
	var reached := false
	var together := false
	for i in 50:
		day.roam(0.05)
		for m in c.mobs:
			safe = safe and _outside_blocks(c, m.guard.pos)
	while not day.is_done() and day.time < 60:
		day.tick(STEP)
		together = together or c.fighters.size() == 4
		for m in c.mobs:
			safe = safe and _outside_blocks(c, m.guard.pos + m.offset)
		for h in day.team:
			if h.phase == "walk":
				if (h.at == 7 and h.p >= h.in_start) or (h.from == 7 and h.p <= h.out_end):
					safe = safe and _outside_blocks(c, h.local_pos)
				continue
			if h.at != 7:
				continue
			safe = safe and _outside_blocks(c, h.local_pos + Vector2(h.offset * h.facing * 1.34, 0))
			if h.phase == "chest" and h.local_pos.distance_to(Motion.station(c)) < 1:
				reached = true
	_check(safe, "Combat, patrol and interaction feet stay clear of obstacles")
	_check(day.is_done() and together and c.cleared, "Four visitors against six guards")
	_check(reached and c.open and c.pieces[2].open, "Reach the moved fixture and open both chests")
	_check(day.gold == 25 + 34 + 2 * G.stats("chest", 8).gold, "Six guards, two chests, four exits")
	_check(G.settle(s, day) and not G.settle(s, day), "Single settlement after custom expedition")
	_check(G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Save the custom expedition report")
