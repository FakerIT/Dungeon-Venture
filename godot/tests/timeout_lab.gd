extends RefCounted
## The ranger takes the bypass. The knight stops to open both chests in
## the corridor and is still between the gates when the five seconds expire.
const Lab = preload("res://tests/wire_lab.gd")
const G = preload("res://game.gd")
const Maze = preload("res://maze.gd")


static func split(check: Callable) -> Dictionary:
	var s := Lab.crowd(check)
	s.round = 2
	for step in [[6, 11], [11, 12], [12, 13], [13, 8]]:
		check.call(G.road(s, step[0], step[1]), "Build bypass")
	check.call(G.decorate(s, 7, "item:2", Maze.project(Vector2(18, -34))), "First treasure inside")
	check.call(G.decorate(s, 7, "item:3", Maze.project(Vector2(-45, -39))), "Second treasure inside")
	check.call(G.decorate(s, 7, "item:0", Maze.project(Vector2(-32, 0))), "Set pressure plate")
	check.call(G.decorate(s, 7, "item:1", Maze.project(Vector2(-12, 26))), "Set vent")
	var error := G.set_timeout(s, 7, "item:0", 50)
	check.call(not error, "Set timeout " + error)
	return s
