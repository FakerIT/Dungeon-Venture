extends SceneTree
const G = preload("res://game.gd")
const Town = G.Town
var failures := 0

func check(ok: bool,desc: String):
	if not ok:
		push_error(desc)
		failures += 1

func _initialize():
	seed(342)
	var s := G.town_start()
	check(G.restore(JSON.parse_string(JSON.stringify(s)))==s,"initial town roundtrip")
	for visit in 3:
		var day := G.Day.new(s)
		for i in range(0,day.team.size(),3): print(day.team[i].name," ",day.team[i].path)
		for frame in 120*95:
			day.tick(1.0/120)
			if day.is_done(): break
		print("End ",day.time," gold ",day.gold," bottles ",day.expedition.bottles)
		for event in day.expedition.events: print(snapped(event.time,0.01)," ",event.text)
		for h in day.team:
			if not visit or not h.done:
				print(h.name," ",h.hp," ",h.at," ",h.phase," ",h.log)
		check(day.is_done(),"expedition ends")
		if not day.is_done(): break
		check(G.settle(s,day) and not G.settle(s,day),"single settlement")
		check(G.restore(JSON.parse_string(JSON.stringify(s)))==s,"report roundtrip")
		check(G.advance(s),"return to town")
	print("Town failures = ",failures)
	quit(1 if failures else 0)
