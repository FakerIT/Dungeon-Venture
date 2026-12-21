extends "res://tests/play.gd"
## Run headless for assertions, or with a display and -- --shots for close-ups.
const G = preload("res://game.gd")
const Motion = preload("res://room_motion.gd")
const TREASURE := [[6, "trap"], [7, "chest"], [7, "slime"], [8, "shop"]]
const TOUR := [10, 11, 6, 7, 12, 13, 8, 9]


func _tour():
	game.try_party(1)
	var s: Dictionary = game.s
	G.empty(s)
	G.move(s, 5, TOUR[0])
	for i in range(1, TOUR.size()):
		G.road(s, TOUR[i - 1], TOUR[i])
	for pair in [[11, "trap"], [6, "chest"], [6, "slime"], [7, "shop"],
			[12, "wolf"], [12, "forge"], [13, "spring"], [8, "shrine"]]:
		var kind: String = pair[1]
		s.stock[kind] = maxi(1, s.stock[kind])
		_check(G.place(s, pair[0], kind), "Place " + kind)
	game.setup()


func _preview():
	root.title = "勇闯地下城 · 互动试玩（不存档）"
	_tour()
	game.flash("点击「开门探险」跟随骑士，先别摇铃，看看他怎么开箱和买药。", 10)
	var playing := false
	while game.rehearsal:
		if game.u.mode == "play" and not playing and game.u.follow < 0:
			game.select_hero(0)
		playing = game.u.mode == "play"
		await process_frame
	quit()


func _record_tour():
	# Intended for Godot's --write-movie at a fixed frame rate.
	_tour()
	game.audio.enabled = true
	game.hud.refresh()
	await create_timer(2.0).timeout
	game.start_day()
	game.select_hero(0)
	while game.u.mode == "play":
		if game.day.team[0].phase == "exit" and game.u.follow == 0:
			game.reset_camera()
		await process_frame
	await create_timer(2.0).timeout
	quit()


func _test_tour():
	_tour()
	_check(game.day.team[0].path == TOUR, "Single route through all services")
	await _shot("tour")
	game.start_day()
	game.select_hero(0)
	var h: Dictionary = game.day.team[0]
	_seek("shop", 0.49)
	_check(h.hp == 6 and h.atk == 5, "Knight has looted the chest and needs medicine")
	await _shot("tour-shop")
	_seek("forge", 0.29)
	_check(h.hp == 7 and game.day.map[12].cleared, "Heal before fighting the wolf")
	await _shot("tour-forge")
	_finish()
	_check(h.hp == 11 and h.shield and h.atk == 7, "Knight used all services")
	game.finish()
	_check(game.s.report.gold == 51, "Tour pays out once")
	game.end_trial()
	_check(game.s.gold == 0 and game.s.report == null, "Trial leaves no progress")


func _shot(tag: String):
	if not shots:
		return
	game.u.hover = -1
	game._process(0)
	await _wait()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png("res://../checks/interaction-" + tag + ".png") == OK, "Capture " + tag)


func _corridor(cards: Array, levels := {}, reverse := false):
	var s := G.fresh()
	G.empty(s)
	if reverse:
		_check(G.move(s, 5, 9), "Reverse corridor gates")
	s.levels.merge(levels, true)
	for i in range(5, 9):
		G.road(s, i, i + 1)
	for pair in cards:
		s.stock[pair[1]] += 1
		_check(G.place(s, pair[0], pair[1]), "Place " + pair[1])
	game.s = s
	game.load_state()
	game.start_day()
	await _wait()
	_check(game.u.mode == "play", "Open test corridor")


func _focus(i: int):
	game.board.focus(i)
	game.u.zoom = 2.7


func _seek(phase: String, progress := 0.0):
	var h: Dictionary = game.day.team[0]
	while not h.done and game.day.time < 60:
		if h.phase == phase and h.p >= progress:
			return
		game.day.tick(game.STEP)
	_check(false, "Missed %s at %.2f" % [phase, progress])


func _finish():
	while not game.day.is_done() and game.day.time < 60:
		game.day.tick(game.STEP)
	_check(game.day.is_done(), "All visitors finished")
	_check(game.day.map.all(func(c): return c.user == -1 and c.fighters.is_empty()), "All services and battles finished")


func _planning():
	var guard = game.day.map[7].mobs[0].guard
	var start: Vector2 = guard.pos
	for i in 10:
		game._process(0.1)
	var before: Vector2 = guard.pos
	_check(start.distance_to(before) > 3 and game.day.time == 0, "Patrol before opening")
	game.start_day()
	guard = game.day.map[7].mobs[0].guard
	_check(guard.pos == before, "Opening preserves patrol position")


func _seek_mob(m: Dictionary, phase: String, progress := 0.0):
	while game.day.time < 60 and not game.day.is_done():
		if m.phase == phase and m.p >= progress:
			return
		game.day.tick(game.STEP)
	_check(false, "Missed guard action " + phase)


func _guard():
	var h: Dictionary = game.day.team[0]
	var c: Dictionary = game.day.map[7]
	var m: Dictionary = c.mobs[0]
	var guard = m.guard
	var start: Vector2 = guard.pos
	var drift := 0.0
	while game.day.time < 2.0:
		game.day.tick(game.STEP)
		drift = maxf(drift, start.distance_to(guard.pos))
	_check(drift > 3 and guard.phase in ["patrol", "pause"], "Guard patrols an empty room")
	await _shot("patrol")
	# A sidestep in the trap room can pause that floor leg at 99%.
	# Sample the approach to this guard, not the previous room.
	while h.at != 7 and game.day.time < 15:
		game.day.tick(game.STEP)
	_seek("walk", 0.99)
	_check(h.at == 7 and h.from == 6, "Measure guard position just before combat")
	var before: Vector2 = guard.pos
	_seek("combat")
	_check(guard.pos.distance_to(before) < 3, "No teleport when visitor enters")
	_seek_mob(m, "alert", 0.3)
	_check(h.at == 7 and m.target == h.i, "Guard spots the first visitor")
	await _shot("alert")
	_seek_mob(m, "chase")
	var pursuit: Vector2 = guard.pos
	_check(pursuit.distance_to(h.local_pos) > 55, "Guard starts outside melee range")
	while m.phase == "chase" and m.a < 0.09 and game.day.time < 15:
		game.day.tick(game.STEP)
	_check(m.phase == "chase" and h.hp == 9, "Chasing does not deal damage")
	game.toggle_pause()
	var mid_chase: Vector2 = guard.pos
	var paused_at: float = game.day.time
	game._process(0.1)
	_check(guard.pos == mid_chase and game.day.time == paused_at, "Pause freezes pursuit")
	game.toggle_pause()
	await _shot("chase")
	_seek_mob(m, "windup")
	_check(pursuit.x - guard.pos.x > 6, "Guard closes in from the right")
	_check(guard.pos.distance_to(h.local_pos) <= 45, "Guard stops at melee distance")
	_check(guard.dir * (h.local_pos.x - guard.pos.x) > 0, "Guard faces the knight")
	_seek_mob(m, "leap", 0.88)
	_check(h.hp == 9 and m.hp == m.max and not c.open and c.p == 0, "No early hit or loot")
	await _shot("attack")
	_seek_mob(m, "recover")
	_check(h.hp == 6, "The melee attack lands")
	_seek_mob(m, "die")
	_check(m.hp == 0 and not c.open and c.p == 0 and h.atk == 4, "No treasure during battle")


func _approach(i: int, touch: Vector2):
	var h: Dictionary = game.day.team[0]
	var c: Dictionary = game.day.map[i]
	_seek("approach")
	_check(h.at == i and (not c.foe or c.cleared), "Approach only after clearing " + c.room)
	var start: Vector2 = h.local_pos
	_seek("approach", 0.45)
	await _shot(c.room + "-approach")
	_seek(c.room)
	var v := Motion.fixture(c.room, c.foe != "")
	var goal := Vector2(v.x, v.y) + touch * v.z + Vector2(-15, 12)
	_check(start.distance_to(h.local_pos) > 4, "Walk to " + c.room)
	var feet: Vector2 = game.board._hero_position(h) - game.board._points[i]
	_check(goal.distance_to(h.local_pos) < 1, "Within arm's reach of " + c.room)
	_check(feet.distance_to(h.local_pos) < 1, "Render visitor at " + c.room + " interaction point")


func _treasure_and_shop():
	# Both visitors must pass through the same rooms. Only the first fights
	# the guard, finds treasure and reaches the shop at exactly half health.
	await _corridor(TREASURE)
	var h: Dictionary = game.day.team[0]
	var rogue: Dictionary = game.day.team[1]
	var chest: Dictionary = game.day.map[7]
	_focus(7)
	await _guard()
	await _approach(7, Vector2(-10, -8))
	_seek("chest", 0.20)
	_check(h.pose == "loot" and chest.p == 0 and not chest.open, "Chest closed while reaching for lock")
	await _shot("chest-lock")
	_seek("chest", 0.38)
	_check(chest.p > 0 and chest.p < 1, "Chest lid moves")
	_seek("chest", 0.58)
	_check(chest.p >= 0.99 and h.atk == 4 and game.day.gold == 4, "Lid opens before loot")
	await _shot("chest")
	_seek("chest", 0.72)
	_check(chest.open and h.atk == 5 and game.day.gold == 10, "Knight receives treasure")
	_check(chest.user == 0 and rogue.at == 7 and rogue.phase == "explore", "Companion explores inside")
	await _shot("loot")
	_focus(8)
	await _approach(8, Vector2(-33, -15))
	_seek("shop", 0.21)
	_check(h.hp * 2 == h.max and game.day.gold == 10, "Half-health customer at counter")
	await _shot("payment")
	_seek("shop", 0.49)
	_check(h.pose == "loot" and game.day.map[8].p >= 0.70 and h.hp == 6, "Handoff precedes healing")
	await _shot("handoff")
	_seek("shop", 0.75)
	_check(h.pose == "drink" and h.hp == 6, "Knight drinks the potion")
	await _shot("drink")
	_seek("shop", 0.84)
	_check(h.hp == 11 and game.day.gold == 22, "Healing and shop income")
	await _shot("heal")
	_finish()
	_check(chest.open and chest.cleared and rogue.atk == 3, "Guard and chest only resolve once")
	_check(rogue.hp == rogue.max and game.day.map[6].hits == [0] and game.day.gold == 32, "Thief avoids spikes and skips purchase")


func _locked_chest():
	await _corridor(TREASURE, {"slime": G.MAX_LEVEL})
	_finish()
	var c: Dictionary = game.day.map[7]
	_check(game.day.team.all(func(h): return h.hp == 0 and h.at == 7), "Guard repels both visitors")
	_check(not c.cleared and not c.open and c.p == 0 and game.day.gold == 0, "Guard protects chest")
	_check(c.mobs[0].guard.phase in ["patrol", "pause"], "Surviving guard resumes patrol")


func _from_right():
	await _corridor([[8, "wolf"]], {}, true)
	_focus(8)
	var h: Dictionary = game.day.team[0]
	var m: Dictionary = game.day.map[8].mobs[0]
	var wolf = m.guard
	_seek("combat")
	_check(h.from == 9 and h.at == 8 and h.local_pos.x > 0, "Visitor enters from the right")
	var start: Vector2 = wolf.pos
	_seek_mob(m, "leap", 0.88)
	_check(wolf.pos.x + m.offset.x - start.x > 25, "Wolf charges from the left")
	_check(wolf.dir == 1 and h.facing == -1 and wolf.pos.x < h.local_pos.x, "Wolf attacks right")
	await _shot("attack-right")
	_seek_mob(m, "recover")
	_check(h.hp == 8, "Right-facing attack lands")
	_finish()


func _services():
	await _corridor([[6, "spring"], [6, "bat"], [7, "shrine"], [8, "forge"]])
	var h: Dictionary = game.day.team[0]
	_focus(6)
	_seek("spring")
	_check(h.hp == 10 and game.day.map[6].cleared, "Wounded knight reaches spring after battle")
	_seek("spring", 0.82)
	_check(h.hp == h.max, "Spring heals up to max HP")
	await _shot("spring")
	_focus(7)
	_seek("shrine")
	_check(not h.shield, "No shield on arrival")
	_seek("shrine", 0.82)
	_check(h.shield and h.ward == 1, "Shrine grants one ward")
	await _shot("shrine")
	_focus(8)
	_seek("forge")
	_check(h.atk == 4, "No forge bonus on arrival")
	_seek("forge", 0.16)
	await _shot("hammer")
	_seek("forge", 0.29)
	_check(h.pose == "loot" and game.day.map[8].p > 0 and h.atk == 4, "First blow heats the blade")
	await _shot("anvil")
	_seek("forge", 0.63)
	_check(h.atk == 6, "Second blow finishes forging")
	_seek("forge", 0.82)
	_check(h.atk == 6, "Forge grants its attack bonus")
	await _shot("forge")
	_finish()
	_check(game.day.team[1].atk == 5 and game.day.gold == 27, "Reusable services for both visitors")


func _play():
	seed(417)
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	if "--preview" in OS.get_cmdline_user_args():
		await _preview()
		return
	if "--record" in OS.get_cmdline_user_args():
		await _record_tour()
		return
	game.set_process(false)
	_planning()
	await _treasure_and_shop()
	await _locked_chest()
	await _from_right()
	await _services()
	game.load_state()
	await _test_tour()
	print("Interaction checks finished. Failures = ", failures)
	game.queue_free()
	await _wait()
	quit(1 if failures else 0)
