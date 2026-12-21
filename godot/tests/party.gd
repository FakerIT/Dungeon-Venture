extends "res://tests/play.gd"
## A playable two-encounter demonstration, isolated from campaign saves.
const G = preload("res://game.gd")
const TOUR := [10, 11, 6, 7, 12, 13, 8, 9]
const CARDS := {
	11: ["chest", "slime", "wolf", "imp"],
	6: ["trap"], 7: ["shop"], 12: ["bat", "slime", "wolf"],
	13: ["spring"], 8: ["shrine"],
}


func _layout():
	game.try_party(6)
	var state: Dictionary = game.s
	G.empty(state)
	G.move(state, 5, TOUR.front())
	for j in range(1, TOUR.size()):
		G.road(state, TOUR[j - 1], TOUR[j])
	state.levels.merge({"slime":3, "wolf":2, "bat":2, "imp":2}, true)
	for i in CARDS:
		for k in CARDS[i]:
			state.stock[k] += 1
			_check(G.place(state, i, k), "Place " + k)
	for k in G.FOES:
		state.stock[k] = maxi(1, state.stock[k])
	game.setup()


func _preview():
	root.title = "勇闯地下城 · 小队试玩（不存档）"
	game.flash("点击「开门探险」跟随四人小队。选中勇者，可以为他摇铃挡下一击。", 10)
	var playing := false
	while game.rehearsal:
		if game.u.mode == "play" and not playing and game.u.follow < 0:
			game.select_hero(0)
		playing = game.u.mode == "play"
		await process_frame
	quit()


func _play():
	seed(416)
	game = Main.instantiate()
	game.save_path = ""
	root.add_child(game)
	_layout()
	if "--preview" in OS.get_cmdline_user_args():
		await _preview()
		return
	var filming := "--record" in OS.get_cmdline_user_args()
	if filming:
		game.audio.enabled = true
		game.hud.refresh()
		await create_timer(1.7).timeout
	else:
		game.set_process(false)
	game.start_day()
	game.select_hero(0)
	var peak := {11:0, 12:0}
	while game.u.mode == "play" and game.day.time < 90:
		for i in peak:
			peak[i] = maxi(peak[i], game.day.map[i].fighters.size())
		if game.day.team[0].phase == "exit":
			game.reset_camera()
		if filming:
			await process_frame
		else:
			game._process(1.0 / 30.0)
	print("Shared fights ", peak, "  time ", game.day.time, "  gold ", game.day.gold)
	for h in game.day.team:
		print(h.name, " ", h.hp, "  ", h.log)
	_check(peak[11] == 4 and peak[12] >= 2, "Adventure as a team in both rooms")
	_check(game.u.mode == "report" and game.day.map[11].open, "Complete tour")
	_check(game.day.map[11].cleared and game.day.map[12].cleared, "Clear both packs")
	if filming:
		await create_timer(2.0).timeout
	game.end_trial()
	_check(game.s.round == 1 and game.s.gold == 0, "Trial does not affect campaign")
	quit(1 if failures else 0)
