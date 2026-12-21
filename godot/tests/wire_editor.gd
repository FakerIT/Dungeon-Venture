extends "res://tests/play.gd"
## Drive the inspector in a trap room with both a fixture and an extra plate.
const G = preload("res://game.gd")
const Maze = preload("res://maze.gd")
var editor


func _point(p: Vector2) -> Vector2:
	return editor.stage.global_position + editor.origin + p * editor.zoom


func _edge(edge: Array) -> Vector2:
	var ends := Maze.segment(edge, editor.room.half)
	return _point((ends[0] + ends[1]) * 0.5)


func _play():
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(false)
	game.try_party(5)
	game.audio.enabled = false
	var s := G.fresh()
	G.empty(s)
	s.stock.trap = 7
	s.levels.trap = 8
	G.move(s,5,6)
	G.move(s,9,8)
	G.road(s,6,7)
	G.road(s,7,8)
	_check(G.place(s,7,"trap"), "Main trap")
	s.round = 5
	game.s = s
	game.load_state()
	await _wait()
	editor = game.editor
	editor.open(7)
	await _wait()
	await _click(editor.buttons.fixture)
	await _click(editor.trap_buttons.poison)
	await _click(editor.buttons.trap)
	await _click(editor.trap_buttons.plate)
	await _click(_point(Vector2(-60,0)))
	await _click(editor.link_buttons.gas)
	var fixture := _point(editor.entries.fixture.pos)
	await _click(fixture)
	_check(editor.room.pieces[0].links == [{"kind":"gas","target":"fixture"}], "Connect a primary poison trap")
	await _click(editor.link_buttons.gate)
	var rail := [2,2,2,3]
	await _click(_edge(rail))
	_check(editor.room.pieces[0].links.size() == 2, "Place a one-tile gate with one click")
	await _click(editor.link_buttons.gate)
	_check(not editor.wire.mode, "Clicking the current tool again exits wiring")
	await _click(fixture)
	await _click(editor.trap_buttons.plate)
	_check(editor.room.pieces[0].links == [{"kind":"gate","edge":rail}], "Converting a vent preserves the other links")
	await _click(editor.link_buttons.gate)
	await _click(_edge(rail))
	_check(editor.entries.fixture.links == editor.room.pieces[0].links, "Two plates share one gate")
	await _click(editor.link_buttons.bow)
	var x := Maze.bounds(editor.room.half).x
	for y in [-4,-3,-2,1,2]:
		await _click(_edge([-x,y,-x,y+1]))
	_check(editor.entries.fixture.links.size() == 6, "Add five perimeter bows without leaving the tool")
	_check(editor.palette.unlink[5].get_global_rect().end.x <= game.size.x, "The sixth disconnect button fits")
	await _click(_edge([x,1,x,2]))
	_check(editor.entries.fixture.links.size() == 6 and editor.error, "Reject a seventh link")
	await _click(editor.palette.timing_button)
	var timing = editor.timing
	_check(timing.visible and not editor.wire.mode, "Enter timing directly from the bow tool")
	_check(timing.trigger.buttons["all"].disabled and timing.trigger.buttons[3].disabled, "A single gate cannot define an area")
	var anchor := _point(editor.wire._anchor(editor.entries.fixture.links[5])) + Vector2(16,-17)
	await _click(anchor)
	_check(timing.current == 5 and timing.target.kind == "bow", "Click a numbered marker on the floor")
	_check(timing.aim_row.visible and timing.aim_buttons.zone.disabled and not timing.aim_buttons.plate.disabled, "One door offers only fixed aim modes")
	await _click(timing.counter_button)
	_check(timing.target.get("counter") == true and timing.counter_play.visible, "Enable protection with no paired gates")
	await _click(timing.controls.delay.buttons[10])
	await _click(timing.controls.shots.buttons[1])
	_check(timing.rows[5].button.get_global_rect().end.x <= game.size.x and timing.play.get_global_rect().end.y <= editor.stage.get_global_rect().end.y, "Six steps plus all burst controls fit")
	if shots: await _shot("timing-six")
	await _click(timing.play)
	_check(timing.sim != null and timing.plate.key == "fixture", "Main plate preview")
	await _click(editor.undo_button)
	_check(not timing.sim and timing.target.delay == 10 and not timing.target.has("shots"), "Undo stops preview and retains the edited link")
	await _click(timing.controls.shots.buttons[1])
	await _click(timing.rows[0].button)
	await _click(timing.controls.delay.buttons[1])
	_check(editor.room.pieces[0].links == [{"kind":"gate","edge":rail}], "Shared gate timing is still private to its source")
	await _click(timing.back)
	await _click(editor.link_buttons.bow)
	await _click(_edge([-x,2,-x,3]))
	_check(editor.entries.fixture.links.size() == 5, "A timed bow can be unlinked with the original tool")
	await _click(editor.undo_button)
	_check(editor.entries.fixture.links[5].shots == 2, "Undo restores the burst")
	await _click(editor.palette.unlink[0])
	_check(editor.entries.fixture.links.size() == 5 and editor.room.pieces[0].links.size() == 1, "Removing a gate leaves its other owner alone")
	await _click(editor.apply_button)
	_check(game.s.stock.trap == 5 and game.s.gold == s.gold, "Only the main and extra trap cards were spent")
	_check(G.restore(JSON.parse_string(JSON.stringify(game.s))) == game.s, "Restore both plates")
	var applied: Dictionary = game.s.duplicate(true)
	editor.open(7)
	await _wait()
	await _click(editor.buttons.fixture)
	await _click(editor.palette.timing_button)
	await _click(editor.timing.rows[4].button)
	_check(editor.timing.target.shots == 2 and editor.timing.target.delay == 10 and editor.timing.target.get("counter") == true, "Reopen with saved timing and protection")
	await _click(editor.timing.controls.shots.buttons[1])
	editor.close(false)
	_check(game.s == applied, "Cancel discards timing edits")
	await _many_gates()
	print("Wiring editor failures = ", failures)
	quit(1 if failures else 0)


func _many_gates():
	var s: Dictionary = game.s.duplicate(true)
	# Leave three wall bows and connect three more gates to the main plate.
	for j in 2:
		_check(not G.toggle_link(s, 7, "fixture", s.cells[7].layout.links[0]), "Free an output")
	for x in [-2, -1, 2]:
		var issue := G.toggle_link(s, 7, "fixture", {"kind":"gate", "edge":[x,-2,x,0]})
		_check(not issue, "Connect gate at %d: %s" % [x, issue])
		if issue:
			return
	game.s = s
	game.load_state()
	await _wait()
	editor.open(7)
	await _wait()
	await _click(editor.buttons.fixture)
	await _click(editor.palette.timing_button)
	var timing = editor.timing
	var trigger = timing.trigger
	_check(trigger.options.visible and trigger.pairs.size() == 3, "Offer three pairs from three gates")
	trigger.options.select(1)
	trigger.options.item_selected.emit(1)
	await _click(trigger.buttons["all"])
	var links: Array = editor.entries.fixture.links
	_check(links[0].edge[0] == -2 and links[1].edge[0] == 2 and trigger.mode == "all", "Put the two selected gates first")
	_check(editor.entries["item:0"].condition == null, "Independent extra pressure plate")
	await _click(trigger.limit_buttons[0])
	_check(editor.entries.fixture.timeout == 50 and editor.entries["item:0"].timeout == 0, "Only the main plate has a deadline")
	await _click(timing.rows[4].button)
	await _click(timing.aim_buttons.zone)
	_check(timing.target.aim == "zone" and not timing.target.has("pair") and trigger.options.selected == 0, "Share the counting gates")
	_check(timing.priority_row.visible, "Zone aim offers a target priority")
	await _click(timing.priority_buttons.low_hp)
	_check(timing.target.get("priority") == "low_hp" and "低血" in timing.rows[4].nameplate.text, "Identify a low-health bow in the list")
	await _click(timing.priority_buttons.disarm)
	_check(timing.target.get("priority") == "disarm", "Prioritize a working thief")
	await _click(editor.undo_button)
	_check(timing.target.get("priority") == "low_hp", "Undo just the priority")
	_check(timing.play.get_global_rect().end.y <= editor.stage.get_global_rect().end.y and editor.tray.get_global_rect().end.y <= game.size.y - 14, "The gate picker and burst controls fit together")
	if shots: await _shot("aim-six")
	await _click(trigger.buttons[4])
	_check("只有 3 名" in editor.status.text and "5.0 秒" in editor.status.text, "Show the fallback for an impossible count")
	await _click(trigger.limit_buttons[0])
	_check("无法满足" in editor.status.text, "Warn about an impossible count without a timeout")
	await _click(trigger.buttons[0])
	_check(trigger.mode == null and timing.up.visible, "Free the pair in timed mode")
	_check(timing.target.pair == [0, 1] and trigger.area.size() == 4, "The same gates still bound the aiming zone")
	var first_area: PackedVector2Array = trigger.area
	trigger.options.select(2)
	trigger.options.item_selected.emit(2)
	await _wait()
	_check(timing.target.pair == trigger.pairs[2] and trigger.options.selected == 2 and trigger.area != first_area, "Pick another gate pair for just this bow")
	var second_area: PackedVector2Array = trigger.area
	await _click(timing.down)
	_check(timing.current == 5 and trigger.area == second_area and timing.target.aim == "zone" and timing.target.get("priority") == "low_hp", "Carry the sight setting with the bow")
	await _click(timing.rows[2].button)
	_check(not timing.target.has("aim"), "Other bow keeps default aim")
	await _click(timing.aim_buttons.zone)
	await _click(timing.priority_buttons.spread)
	_check(timing.target.get("priority") == "spread", "Spread the other bow")
	_check(trigger.area == first_area, "Independent gate pairs on two bows")
	await _click(timing.rows[5].button)
	_check(trigger.area == second_area, "Show the saved pair when switching bows")
	await _click(timing.aim_buttons.plate)
	_check(not timing.priority_row.visible and not timing.target.has("priority") and not timing.target.has("pair") and trigger.area.is_empty(), "Fixed aim clears priority and zone")
	await _click(editor.undo_button)
	_check(trigger.area == second_area, "Undo restores the aim pair")
	editor.close(false)
