extends SceneTree
## Run with --headless --path godot --script res://tests/wire_data.gd
const G = preload("res://game.gd")
const Maze = preload("res://maze.gd")
const INNER := {"kind":"bow", "edge":[-1, -3, -1, -2]}
const RIM := {"kind":"bow", "edge":[2, -2, 2, -1]}
const DOOR := {"kind":"gate", "edge":[-1, -2, -1, 2]}
const SECOND := {"kind":"gate", "edge":[1, -2, 1, 2]}
const EXTENSION := {"kind":"gate", "edge":[1, -3, 1, -2]}
const GAS := {"kind":"gas", "target":"item:1"}
var failures := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _initialize() -> void:
	seed(618)
	var s := G.fresh()
	_check(G.decorate(s, 6, "fixture", Vector2.ZERO), "Anchor the main plate")
	for y in [-40, 40]:
		_check(G.decorate(s, 6, "trap", Maze.project(Vector2(0, y))), "Install extra trap")
	for key in ["fixture", "item:0"]:
		_check(G.configure_trap(s, 6, key, "plate"), "Configure pressure plate")
	_check(G.configure_trap(s, 6, "item:1", "poison"), "Install gas vent")
	_check(not G.set_walls(s, 6, [INNER.edge, [-1, 2, -1, 3]]), "Leave a gap for the door")
	var original := s.duplicate(true)
	_check(not G.toggle_link(s, 6, "fixture", DOOR, true) and s == original, "Preview is read-only")
	for key in ["fixture", "item:0"]:
		for link in [DOOR, GAS, INNER, RIM]:
			_check(not G.toggle_link(s, 6, key, link), "Wire shared %s from %s" % [link.kind, key])
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s, "Round trip through JSON preserves both plates")
	if copy and copy.cells[6].layout.get("links", []).size() == 4:
		var room: Dictionary = G.Day.new(copy).map[6]
		_check(room.pieces[0].links == [DOOR, GAS, INNER, RIM] and room.pieces[1].links == [], "Runtime links")
		_check(room.bows.size() == 2 and room.gates.size() == 1, "Shared devices are built once")
		_check(room.pieces[0].links[0].edge[1] is int and room.layout.links[2].edge[0] is int, "Restore grid integers")
		_bad_saves(copy)
		_timing(copy.duplicate(true))
		_counter(copy.duplicate(true))
		_partners(copy.duplicate(true))
		_aiming(copy.duplicate(true))
		_conditions(copy.duplicate(true))
		_edit(copy.duplicate(true))
		_remove(copy.duplicate(true))
		_expand(copy)
	_clearance()
	print("Wire data checks finished. Failures = ", failures)
	quit(1 if failures else 0)


func _bad_saves(s: Dictionary) -> void:
	for links in [null, {}, [null], [1], [{}], [DOOR, DOOR], [GAS, GAS], [RIM, RIM],
			[DOOR, DOOR.merged({"delay":5})], [GAS, GAS.merged({"delay":9})], [RIM, RIM.merged({"shots":2})],
			[DOOR.merged({"shots":1})], [GAS.merged({"interval":1})], [DOOR.merged({"delay":-1})],
			[GAS.merged({"delay":101})], [RIM.merged({"delay":0.1})], [RIM.merged({"delay":true})],
			[RIM.merged({"shots":7})], [RIM.merged({"shots":0})], [RIM.merged({"shots":"2"})],
			[INNER.merged({"interval":0})], [INNER.merged({"interval":21})], [INNER.merged({"interval":INF})],
			[{"kind":"gas", "target":"item:01"}], [{"kind":"gas", "target":"fixture"}],
			[{"kind":"gas", "target":0}], [{"kind":"gas", "target":"item:1", "hits":[]}],
			[{"kind":"bow", "edge":null}], [{"kind":"bogus", "edge":RIM.edge}],
			[{"kind":"bow", "edge":[2, 0, 2, 1]}], [{"kind":"bow", "edge":[1, 1, 1, 2]}],
			[{"kind":"gate", "edge":INNER.edge}], [{"kind":"gate", "edge":RIM.edge}],
			[{"kind":"gate", "edge":[-1, -1, -1, 2]}], [{"kind":"gate", "edge":[0, 0, 0, 1]}]]:
		var bad := s.duplicate(true)
		bad.cells[6].layout.links = links
		_check(not G.restore(bad), "Reject invalid links: %s" % str(links))
	for edge in [[], [1, 0, 1], [1, 1, 1, 1], [1, 0, 1, 0.5], [1, "0", 1, 1], [1, false, 1, 1],
			[1, INF, 1, 1], [1, -3, 1, 2], [1, -1, 1, -2], [1, 1, 2, 2], [1, 1, 1, 999999]]:
		var bad := s.duplicate(true)
		bad.cells[6].layout.items[0].links = [{"kind":"gate", "edge":edge}]
		_check(not G.restore(bad), "Reject malformed edge: %s" % str(edge))
	var wrong := s.duplicate(true)
	wrong.cells[6].layout.items[1].links = [RIM]
	_check(not G.restore(wrong), "Only pressure plates may have links")
	var overlap := s.duplicate(true)
	overlap.cells[6].layout.links = [{"kind":"gate", "edge":INNER.edge}]
	_check(not G.restore(JSON.parse_string(JSON.stringify(overlap))), "JSON wall edges block overlapping integer rails")


func _timing(s: Dictionary) -> void:
	var volley := {"delay":100, "shots":6, "interval":20}
	_check(not G.edit_link(s, 6, "fixture", 0, {"delay":10}), "Delay first shutter")
	_check(not G.edit_link(s, 6, "fixture", 1, {"delay":5}), "Wait before gas")
	_check(not G.edit_link(s, 6, "fixture", 3, volley), "Configure a burst")
	_check(not G.edit_link(s, 6, "fixture", 3, {"move":-1}), "Swap adjacent steps")
	_check(not G.edit_link(s, 6, "item:0", 3, {"shots":2}), "Separate burst on shared socket")
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s, "Preserve timing and order through JSON")
	var links: Array = copy.cells[6].layout.links
	_check(links[2] == RIM.merged(volley) and links[3] == INNER, "Timing travels with a moved link")
	_check(links[2].delay is int and links[2].interval is int and links[2].shots is int, "Restore integer settings")
	var room: Dictionary = G.Day.new(copy).map[6]
	_check(room.bows.size() == 2 and room.pieces[0].links[3] == RIM.merged({"shots":2}), "Two independent programs for the same bow")
	for changes in [{}, {"kind":"gas"}, {"edge":INNER.edge}, {"delay":7, "shots":0}, {"move":1, "delay":1}, {"move":2}]:
		_check(G.edit_link(copy, 6, "fixture", 2, changes) != "" and copy == s, "Reject partial or invalid edit " + str(changes))
	for index in [-1, 0, 3, 4]:
		_check(G.edit_link(copy, 6, "fixture", index, {"move":-1 if index < 2 else 1}) != "" and copy == s, "Respect list boundaries")
	_check(G.edit_link(copy, 6, "fixture", 0, {"shots":3}) != "" and copy == s, "Only bows accept shot counts")
	_check(G.edit_link(copy, 6, "item:1", 0, {"delay":3}) != "" and copy == s, "Only plates own programs")
	_check(not G.edit_link(copy, 6, "fixture", 2, {"move":1}), "Move later")
	_check(not G.edit_link(copy, 6, "fixture", 3, {"delay":0, "shots":1, "interval":4}) and copy.cells[6].layout.links[3] == RIM, "Return to single instant shot")
	for link in [DOOR, GAS, RIM]:
		_check(not G.toggle_link(s, 6, "fixture", link), "Disconnect timed device by address")
	_check(s.cells[6].layout.links == [INNER] and s.cells[6].layout.items[0].links.size() == 4, "Only disconnect this plate")


func _counter(s: Dictionary) -> void:
	var original := s.duplicate(true)
	for i in [0, 1]:
		_check(G.edit_link(s, 6, "fixture", i, {"counter":true}) != "" and s == original, "Only a bow can counter")
	for bad in [0, 1, "true", null, []]:
		_check(G.edit_link(s, 6, "fixture", 2, {"counter":bad}) != "" and s == original, "Reject non-boolean counter setting")
		var corrupt := s.duplicate(true)
		corrupt.cells[6].layout.links[2].counter = bad
		_check(not G.restore(corrupt), "Reject a malformed saved counter setting")
	_check(not G.edit_link(s, 6, "fixture", 2, {"counter":true}), "Guard the fixture without a gate pair")
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s and copy.cells[6].layout.links[2].get("counter") == true and not copy.cells[6].layout.items[0].links[2].has("counter"), "A shared bow guards only the selected plate")
	_check(not G.edit_link(s, 6, "fixture", 2, {"counter":false}) and s == original, "Turning protection off restores the legacy format")


func _partners(s: Dictionary) -> void:
	var original := s.duplicate(true)
	for bad in [-2, 0, 1, 2, 4, 3.5, "3", true, null]:
		_check(G.edit_link(s, 6, "fixture", 2, {"partner":bad}) != "" and s == original, "Reject non-bow or invalid partner")
		var corrupt := s.duplicate(true)
		corrupt.cells[6].layout.links[2].partner = bad
		_check(not G.restore(corrupt), "Reject invalid partner in save")
	_check(not G.edit_link(s, 6, "fixture", 2, {"partner":3}), "Pair two bows")
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s and copy.cells[6].layout.links[3].partner is int and copy.cells[6].layout.links[3].partner == 2, "Restore reciprocal partner numbers")
	_check(not copy.cells[6].layout.items[0].links[2].has("partner"), "A shared bow keeps independent settings")
	copy.cells[6].layout.links[2].erase("partner")
	_check(not G.restore(copy), "Reject a one-way pairing")
	_check(not G.edit_link(s, 6, "fixture", 3, {"partner":-1}) and s == original, "Unpair both from either end")
	for edge in [[-1,2,-1,3], [-2,1,-2,2]]:
		_check(not G.toggle_link(s, 6, "fixture", {"kind":"bow","edge":edge}), "Mount another bow")
	for i in [2, 4]:
		_check(not G.edit_link(s, 6, "fixture", i, {"partner":i+1}), "Two independent pairs")
	_check(not G.edit_link(s, 6, "fixture", 2, {"partner":4}), "Replace both partners")
	var links: Array = s.cells[6].layout.links
	_check(links[2].partner == 4 and links[4].partner == 2 and not links[3].has("partner") and not links[5].has("partner"), "Former partners detach")
	_check(not G.edit_link(s, 6, "fixture", 2, {"move":-1}) and s.cells[6].layout.links[4].partner == 1, "Reorder keeps the same bow")
	_check(not G.toggle_link(s, 6, "fixture", GAS) and s.cells[6].layout.links[1].partner == 3, "Disconnect preceding link")
	_check(not G.toggle_link(s, 6, "fixture", SECOND) and not G.set_condition(s, 6, "fixture", 2, [0,5]), "Move gates to front")
	links = s.cells[6].layout.links
	_check(links[2].partner == 4 and links[4].partner == 2 and G.restore(s) == s, "Preserve partners when changing the condition")
	_check(not G.set_walls(s, 6, [INNER.edge]) and not s.cells[6].layout.links[2].has("partner"), "Deleting a mounting wall cancels the pairing")


func _aiming(s: Dictionary) -> void:
	var original := s.duplicate(true)
	_check(not G.edit_link(s, 6, "fixture", 2, {"aim":"contact"}) and s == original, "Default contact aim matches legacy links")
	_check(G.edit_link(s, 6, "fixture", 2, {"aim":"zone"}) != "" and s == original, "A single shutter cannot define a target zone")
	_check(not G.edit_link(s, 6, "item:0", 2, {"aim":"plate"}), "Shared bow can shoot straight at the plate centre")
	_check(G.edit_link(s, 6, "item:0", 2, {"priority":"spread"}) != "", "Fixed aim cannot select visitors")
	for gate in [SECOND, EXTENSION]:
		_check(not G.toggle_link(s, 6, "fixture", gate), "Wire a third shutter")
	_check(not G.edit_link(s, 6, "fixture", 2, {"aim":"zone", "priority":"low_hp", "shots":3, "interval":6, "delay":9, "counter":true}), "Set priority, aim, counter and volley together")
	_check(not G.edit_link(s, 6, "fixture", 3, {"aim":"zone", "pair":[5, 0]}), "Another bow can choose another timed pair")
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s, "Save both aim modes and normalize JSON pair indices")
	if not copy:
		return
	var room: Dictionary = G.Day.new(copy).map[6]
	var links: Array = room.spikes[0].links
	_check(links[2].get("pair") == [0, 4] and links[3].get("pair") == [0, 5], "Default and explicit pair are independent")
	_check(room.spikes[1].links[2].get("aim") == "plate" and links[2].get("aim") == "zone", "A shared mount retains per-plate aim")
	_check(links[2].get("priority") == "low_hp" and not room.spikes[1].links[2].has("priority"), "Priority belongs to one plate link")
	_check(not G.edit_link(copy, 6, "fixture", 3, {"priority":"nearest"}) and copy == s, "Nearest keeps legacy data unchanged")
	var implied := s.duplicate(true)
	implied.cells[6].layout.links[2].erase("pair")
	_check(G.restore(implied) == s, "Pin the first valid pair when a timed program omits it")
	var expanded := s.duplicate(true)
	expanded.gold = 1000
	expanded.earned = 1000
	_check(G.upgrade(expanded, "trap") and expanded.cells[6].layout.links[3].get("pair") == [0, 5] and G.restore(JSON.parse_string(JSON.stringify(expanded))) == expanded, "Expanding the room preserves the outer bow's aim")
	for change in [{"priority":"unknown"}, {"priority":false}, {"priority":null}, {"priority":[]}, {"priority":"disarm","aim":"plate"},
			{"aim":"unknown"}, {"aim":true}, {"aim":null}, {"aim":7}, {"aim":[]}, {"aim":"plate","pair":[0,4]},
			{"pair":"bad"}, {"pair":[0]}, {"pair":[0, 2]}, {"pair":[0,0]}, {"pair":[0,6]}, {"pair":[4,5]},
			{"pair":[0,3.75]}, {"pair":[0,INF]}, {"pair":[0,"4"]}, {"pair":[false,4]}, {"pair":[null,4]}]:
		_check(G.edit_link(copy, 6, "fixture", 2, change) != "" and copy == s, "Reject invalid aim edit " + str(change))
		var bad := s.duplicate(true)
		bad.cells[6].layout.links[2].merge(change, true)
		_check(not G.restore(bad), "Reject invalid saved aim " + str(change))
	for i in [0, 1]:
		_check(G.edit_link(copy, 6, "fixture", i, {"priority":"spread"}) != "" and copy == s, "No priority on a gate or vent")
		_check(G.edit_link(copy, 6, "fixture", i, {"aim":"plate"}) != "" and copy == s, "No aim setting on a gate or vent")
	_check(not G.edit_link(copy, 6, "fixture", 0, {"move":1}), "Move the first gate")
	_check(not G.edit_link(copy, 6, "fixture", 3, {"move":1}), "Swap a bow and the other gate")
	_check(G.remove_decor(copy, 6, "item:1"), "Remove an earlier vent")
	links = copy.cells[6].layout.links
	_check(links[1].get("pair") == [0, 2] and links[3].get("pair") == [0, 4], "Both bows retain their physical pairs through renumbering")
	_check(not G.toggle_link(copy, 6, "fixture", SECOND), "Remove one selected gate")
	links = copy.cells[6].layout.links
	_check(not links[1].has("priority"), "Removing the watched gate also clears priority")
	_check(links[1].get("counter") == true, "Independent protection survives reordering and gate removal")
	_check(not links[1].has("pair") and not links[1].has("aim") and links[1].shots == 3 and links[2].get("pair") == [0, 3], "Reset only the affected aim, keep the volley")
	_check(not G.set_condition(s, 6, "fixture", "all", [5, 0]), "Retarget both bows to the occupancy zone")
	links = s.cells[6].layout.links
	_check(not links[3].has("pair") and G.WireLayout.aim_pair(links, "all", links[3], room.half) == [0, 1], "Conditional aim follows the locked pair")
	_check(G.edit_link(s, 6, "fixture", 3, {"pair":[1,5]}) != "", "An aim edit cannot override the active occupancy zone")
	_check(not G.set_timeout(s, 6, "fixture", 50) and G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Deadline, burst, and zone survive together")
	var timed := s.duplicate(true)
	_check(not G.set_condition(timed, 6, "fixture", null) and timed.cells[6].layout.links[3].get("pair") == [0, 1], "Return to timed mode keeping the active pair")
	_check(not G.edit_link(timed, 6, "fixture", 3, {"pair":[1,5]}) and timed.cells[6].layout.links[3].get("pair") == [1,5], "Switch timed pair without changing the shots")
	_check(not G.edit_link(timed, 6, "fixture", 3, {"aim":"plate"}) and not timed.cells[6].layout.links[3].has("pair"), "Fixed aim clears the zone binding")
	_check(not G.set_walls(timed, 6, []) and timed.cells[6].layout.links[3].get("pair") == [0, 1], "Removing the mounting wall leaves the other zone intact")
	_check(not G.toggle_link(s, 6, "fixture", EXTENSION), "Disconnect an occupancy gate")
	links = s.cells[6].layout.links
	_check(not links[2].has("aim") and not links[3].has("aim") and G.restore(s) == s, "Loss of the zone resets both aims without re-pairing")


func _conditions(s: Dictionary) -> void:
	_check(G.set_condition(s, 6, "fixture", 3) != "", "Require two connected gates")
	_check(G.set_condition(s, 6, "item:1", "all") != "", "Conditions belong to pressure plates")
	for source in ["fixture", "item:0"]:
		_check(not G.toggle_link(s, 6, source, SECOND), "Connect second door")
	_check(not G.toggle_link(s, 6, "fixture", EXTENSION), "Third gate sharing a line with the second")
	var original := s.duplicate(true)
	for pair in [[0], [0, 0], [0, 1], [1, 4], [4, 5], [0, 6], [-1, 4], ["0", 4], [0, true], [0, 4, 5]]:
		_check(G.set_condition(s, 6, "fixture", "all", pair) != "" and s == original, "Reject invalid pair " + str(pair))
	_check(not G.edit_link(s, 6, "fixture", 0, {"delay":9}), "Normal gate delay")
	_check(not G.edit_link(s, 6, "fixture", 4, {"delay":8}), "Second gate delay")
	_check(not G.edit_link(s, 6, "fixture", 1, {"delay":3}), "Gas delay")
	_check(not G.edit_link(s, 6, "fixture", 2, {"delay":20, "shots":3}), "Arrow delay and volley")
	_check(not G.set_condition(s, 6, "fixture", 3, [4, 0]), "Select gates from anywhere in the list")
	_check(not G.set_condition(s, 6, "item:0", "all", [0, 4]), "Shared gates have independent conditions")
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s, "Conditions survive JSON")
	if not copy:
		return
	var layout: Dictionary = copy.cells[6].layout
	_check(layout.get("condition") is int and layout.get("condition") == 3 and layout.items[0].get("condition") == "all", "Restore only the configured modes")
	var room: Dictionary = G.Day.new(copy).map[6]
	_check(room.spikes[0].get("condition") == 3 and room.spikes[1].get("condition") == "all" and room.spikes[2].get("condition") == null, "Fixture and extra plate receive their conditions")
	_check(room.spikes[0].get("timeout") == 0 and room.spikes[1].get("timeout") == 0, "Older saves keep waiting without a deadline")
	_timeouts(copy.duplicate(true))
	_check(layout.links[0].edge == SECOND.edge and layout.links[1].edge == DOOR.edge and layout.links[2].kind == "gas" and layout.links[3].shots == 3 and layout.links[4] == RIM and layout.links[5] == EXTENSION, "Move gates first, preserve all other settings and relative order")
	_check(G.WireLayout.start_times(layout.links, layout.condition) == PackedInt32Array([0,0,3,23,23,23]), "Both gates fire at the threshold, then original delays apply")
	for index in [0, 1, 2]:
		_check(G.edit_link(copy, 6, "fixture", index, {"move":1 if index == 0 else -1}) != "" and copy == s, "Lock the gate pair against moves")
	_check(G.edit_link(copy, 6, "fixture", 1, {"delay":10}) != "" and copy == s, "Gate delays are temporarily locked")
	_check(not G.edit_link(copy, 6, "fixture", 3, {"move":-1}) and not G.edit_link(copy, 6, "fixture", 3, {"delay":7}), "Later steps can still move and change delay")
	for value in [1, 2, 3, 4, "all"]:
		_check(not G.set_condition(copy, 6, "fixture", value) and copy.cells[6].layout.condition == value, "Switch mode without selecting gates again")
	_check(not G.set_condition(copy, 6, "fixture", null) and not copy.cells[6].layout.has("condition"), "Disable only the main plate condition")
	_check(G.WireLayout.start_times(copy.cells[6].layout.links) == PackedInt32Array([8,17,37,44,44,44]), "Return to original gate delays")
	for invalid in [null, true, false, "3", "any", [], {}, 0, -1, 5, 1.5, NAN, INF]:
		var bad := s.duplicate(true)
		bad.cells[6].layout.items[0].condition = invalid
		_check(not G.restore(bad), "Reject invalid saved threshold " + str(invalid))
		if invalid != null:
			_check(G.set_condition(copy, 6, "fixture", invalid) != "", "Reject invalid mode in editor")
	for links in [[], [DOOR], [DOOR, GAS], [SECOND, EXTENSION], [DOOR, {"kind":"gate", "edge":null}]]:
		var bad := s.duplicate(true)
		bad.cells[6].layout.links = links
		_check(not G.restore(bad), "Reject malformed saved pair " + str(links))
	var wrong := s.duplicate(true)
	wrong.cells[6].layout.erase("links")
	_check(not G.restore(wrong), "Condition without links")
	wrong = s.duplicate(true)
	wrong.cells[6].layout.items[1].condition = 3
	_check(not G.restore(wrong), "Condition on a vent")
	wrong = s.duplicate(true)
	wrong.cells[6].layout.items[0].visitors = 3
	_check(not G.restore(wrong), "Never accept runtime fields")
	_check(not G.toggle_link(s, 6, "fixture", EXTENSION) and s.cells[6].layout.condition == 3, "Removing the third gate keeps the condition")
	_check(not G.toggle_link(s, 6, "item:0", SECOND) and not s.cells[6].layout.items[0].has("condition") and s.cells[6].layout.condition == 3, "Disconnect a selected gate from one plate")
	_check(G.remove_decor(s, 6, "item:0") and s.cells[6].layout.links[2].target == "item:0" and s.cells[6].layout.condition == 3, "Renumber vent under an active condition")
	_check(not G.set_walls(s, 6, []) and s.cells[6].layout.condition == 3, "Keep condition when pruning a bow")
	s.gold = 1000
	s.earned = 1000
	_check(G.upgrade(s, "trap") and G.restore(JSON.parse_string(JSON.stringify(s))) == s and s.cells[6].layout.condition == 3, "Expand room and reload condition")
	_check(G.configure_trap(s, 6, "fixture", "push") and not s.cells[6].layout.has("condition") and G.restore(s) == s, "Reconfigure clears condition")


func _timeouts(s: Dictionary) -> void:
	_check(not G.set_timeout(s, 6, "fixture", 1) and not G.set_timeout(s, 6, "item:0", 600), "Allow both timeout limits")
	_check(not G.set_timeout(s, 6, "fixture", 50), "Set a five-second deadline")
	var copy := G.restore(JSON.parse_string(JSON.stringify(s)))
	_check(copy == s, "Independent deadlines survive JSON")
	if not copy:
		return
	var room: Dictionary = G.Day.new(copy).map[6]
	_check(room.spikes[0].timeout is int and room.spikes[0].timeout == 50 and room.spikes[1].timeout is int and room.spikes[1].timeout == 600, "Integer tenths for fixture and extra plate")
	_check(not room.spikes[2].has("timeout"), "No deadline on a poison vent")
	for invalid in [null, true, false, "50", [], {}, -1, 601, 1.5, NAN, INF]:
		var bad := s.duplicate(true)
		bad.cells[6].layout.items[0].timeout = invalid
		_check(not G.restore(bad), "Reject invalid saved timeout " + str(invalid))
		_check(G.set_timeout(copy, 6, "fixture", invalid) != "" and copy == s, "Reject invalid timeout edit " + str(invalid))
	_check(G.set_timeout(copy, 6, "item:1", 50) != "" and copy == s, "Vents cannot own deadlines")
	_check(not G.set_condition(copy, 6, "fixture", "all") and copy.cells[6].layout.timeout == 50, "Changing the threshold retains the timeout")
	_check(not G.set_timeout(copy, 6, "fixture", 0) and not copy.cells[6].layout.has("timeout") and copy.cells[6].layout.condition == "all", "Remove the deadline alone")
	_check(not G.set_condition(copy, 6, "item:0", null) and not copy.cells[6].layout.items[0].has("timeout"), "Switching to timed mode clears deadline")
	_check(G.set_timeout(copy, 6, "item:0", 50) != "", "Timed plates cannot own deadlines")
	copy.cells[6].layout.items[0].timeout = 50
	_check(not G.restore(copy), "Reject a deadline without a threshold")
	_check(not G.toggle_link(s, 6, "item:0", SECOND) and not s.cells[6].layout.items[0].has("timeout"), "Disconnecting a paired gate clears its deadline")
	_check(not G.toggle_link(s, 6, "fixture", EXTENSION) and s.cells[6].layout.timeout == 50 and G.restore(s) == s, "Unrelated edits leave the deadline intact")
	_check(G.configure_trap(s, 6, "fixture", "push") and not s.cells[6].layout.has("timeout") and G.restore(s) == s, "Changing trap type clears deadline")


func _clearance() -> void:
	var s := G.fresh()
	s.stock.slime = 1
	_check(G.place(s, 6, "slime") and G.configure_trap(s, 6, "fixture", "plate"), "Guard plate")
	var pos := Maze.project(Vector2(-22, 24))
	for key in ["guard:0", "trap"]:
		var candidate := s.duplicate(true)
		_check(G.decorate(candidate, 6, key, pos), "Place before shutter")
		_check(G.toggle_link(candidate, 6, "fixture", DOOR) != "", "Cannot build through " + key)
	_check(not G.toggle_link(s, 6, "fixture", DOOR), "Install shutter first")
	_check(not G.decorate(s, 6, "guard:0", pos) and not G.decorate(s, 6, "trap", pos), "Keep rails clear when decorating")
	var link: Dictionary = JSON.parse_string(JSON.stringify(DOOR))
	_check(not G.toggle_link(s, 6, "fixture", link) and not s.cells[6].layout.has("links"), "Toggle off a saved edge and remove the empty key")


func _edit(s: Dictionary) -> void:
	var before := s.duplicate(true)
	_check(G.toggle_link(s, 6, "item:1", RIM) != "", "Only plates can be wired")
	_check(G.set_walls(s, 6, [[-1, -1, -1, 0]]) != "" and s == before, "Reject building across a shutter")
	_check(not G.toggle_link(s, 6, "fixture", RIM) and RIM not in s.cells[6].layout.links, "Remove a link by repeating it")
	_check(RIM in s.cells[6].layout.items[0].links, "Other plate stays wired")
	for y in [-3, -2, 1]:
		_check(not G.toggle_link(s, 6, "fixture", {"kind":"bow", "edge":[-2, y, -2, y+1]}), "Add up to six links")
	_check(G.toggle_link(s, 6, "fixture", RIM) != "", "Limit per plate")
	s.cells[6].layout.links.append(RIM)
	_check(not G.restore(s), "Limit on load")
	s.cells[6].layout.links.pop_back()
	_check(not G.set_walls(s, 6, []), "Dismantle wall")
	_check(INNER not in s.cells[6].layout.links and s.cells[6].layout.items[0].links == [DOOR, GAS, RIM], "Remove only detached bows")
	_check(G.configure_trap(s, 6, "item:1", "ice") and GAS not in s.cells[6].layout.links, "Remove dead gas references")
	_check(G.configure_trap(s, 6, "fixture", "poison") and not s.cells[6].layout.has("links"), "Changing a plate clears its links")
	_check(not G.toggle_link(s, 6, "item:0", {"kind":"gas", "target":"fixture"}), "Connect main vent")
	_check(G.configure_trap(s, 6, "fixture", "spike") and s.cells[6].layout.items[0].links == [DOOR, RIM], "Remove main vent")
	_check(G.restore(s) == s, "Edits produce a valid save")


func _remove(s: Dictionary) -> void:
	_check(not G.edit_link(s, 6, "fixture", 1, {"delay":9}), "Delay vent")
	_check(G.remove_decor(s, 6, "item:0"), "Take back first additional plate")
	var vent: Dictionary = s.cells[6].layout.links[1]
	_check(vent.target == "item:0" and vent.delay == 9 and G.restore(s) == s, "Renumber surviving timed gas link")
	_check(G.remove_decor(s, 6, "item:0") and s.cells[6].layout.links == [DOOR, INNER, RIM], "Take back gas vent")
	_check(G.restore(s) == s, "No dangling links after taking back both traps")


func _expand(s: Dictionary) -> void:
	s.gold = 1000
	s.earned = 1000
	_check(not G.edit_link(s, 6, "fixture", 3, {"shots":3, "interval":2}), "Program the outer wall bow")
	for level in range(2, G.MAX_LEVEL + 1):
		_check(G.upgrade(s, "trap"), "Upgrade trap room")
		var c: Dictionary = s.cells[6]
		var n := Maze.bounds(G.Layout.extent(c, G.room_scale(level)))
		for plate in [c.layout, c.layout.items[0]]:
			_check(plate.links[2] == INNER and plate.links[3].edge == [n.x, -2, n.x, -1], "Wall attachments after expansion")
		_check(c.layout.links[3].shots == 3 and c.layout.links[3].interval == 2, "Expansion preserves the burst")
		_check(G.restore(JSON.parse_string(JSON.stringify(s))) == s, "Load expanded room at level %d" % level)
