extends RefCounted
## Single-route treasury for live experiments with a pair of timed shutters.
const G = preload("res://game.gd")
const Maze = preload("res://maze.gd")
const LINKS := [
	{"kind":"gate","edge":[-2,-1,-2,1]},
	{"kind":"gate","edge":[2,-1,2,1]},
	{"kind":"bow","edge":[-1,-3,0,-3]},
	{"kind":"gas","target":"item:1"}
]
const TIMED_LINKS := [
	{"kind":"gate","edge":[-3,-1,-3,1],"delay":9},
	{"kind":"gate","edge":[2,-1,2,1]},
	{"kind":"gas","target":"item:1","delay":3},
	{"kind":"bow","edge":[-1,-3,0,-3],"delay":20,"shots":3,"interval":3}
]


static func build(check: Callable) -> Dictionary:
	return _room(check, -2, Vector2(0,-6), Vector2(-6,26), LINKS)


static func timed(check: Callable, connected := true) -> Dictionary:
	# Leave one extra tile at the entrance for the two followers to clear
	# the threshold before the leader reaches the far shutter.
	return _room(check, -3, Vector2(-32,-10), Vector2(-12,16), TIMED_LINKS if connected else [])


static func mutual(check: Callable) -> Dictionary:
	var s := timed(check, false)
	s.round = 6
	s.levels.trap = 1
	check.call(G.remove_decor(s, 7, "item:1"), "Clear the firing lane")
	var walls: Array = s.cells[7].layout.walls.duplicate()
	walls.append_array(Maze.stroke(Vector2i(-1,3), Vector2i(1,3)))
	check.call(not G.set_walls(s, 7, walls), "Build the opposite mounting wall")
	check.call(not G.toggle_link(s, 7, "item:0", LINKS[2].merged({"counter":true})), "Guard the pressure plate")
	check.call(not G.toggle_link(s, 7, "item:0", {"kind":"bow", "edge":[0,3,1,3]}), "Add a second bow")
	check.call(not G.edit_link(s, 7, "item:0", 0, {"partner":1}), "Select mutual protection")
	return s


static func crowd(check: Callable, condition = "all") -> Dictionary:
	# Three treasure targets draw the front three ahead of the last visitor.
	# At level one even the two-person party survives to open the vault.
	var s := _room(check, -3, Vector2(-32,-4), Vector2(-24,34), TIMED_LINKS)
	s.levels.trap = 1
	s.stock.chest += 1
	for pos in [Vector2(86,48), Vector2(88,-56)]:
		check.call(G.decorate(s,7,"chest",Maze.project(pos)), "Treasure beyond the far gate")
	var error := G.set_condition(s,7,"item:0",condition)
	check.call(not error, "Set gate occupancy " + error)
	return s


static func _room(check: Callable, entrance: int, plate: Vector2, vent: Vector2, links: Array) -> Dictionary:
	var s := G.fresh()
	G.empty(s)
	s.round = 5
	s.gold = 600
	s.earned = 600
	s.levels.chest = 8
	s.levels.trap = 2
	for k in G.TYPES:
		s.stock[k] = 0
	s.stock.chest = 2
	s.stock.trap = 7
	s.stock.wolf = 2
	s.stock.bat = 2
	G.move(s,5,6)
	G.move(s,9,8)
	G.road(s,6,7)
	G.road(s,7,8)
	check.call(G.place(s,7,"chest"), "Treasury")
	check.call(G.decorate(s,7,"fixture",Maze.project(Vector2(88,-14))), "Treasure beyond both gates")
	var walls := Maze.stroke(Vector2i(-1,-3),Vector2i(1,-3))
	for x in [entrance,2]:
		walls.append_array(Maze.stroke(Vector2i(x,-5),Vector2i(x,-1)))
		walls.append_array(Maze.stroke(Vector2i(x,1),Vector2i(x,5)))
	var error := G.set_walls(s,7,walls)
	check.call(not error, "Build corridor " + error)
	check.call(G.decorate(s,7,"trap",Maze.project(plate)), "Pressure plate")
	check.call(G.configure_trap(s,7,"item:0","plate"), "Switch")
	check.call(G.decorate(s,7,"trap",Maze.project(vent)), "Fumes beside path")
	check.call(G.configure_trap(s,7,"item:1","poison"), "Vent")
	for link in links:
		error = G.toggle_link(s,7,"item:0",link)
		check.call(not error, "Connect " + str(link) + error)
	return s
