extends RefCounted
## The first shot leaves while the leader is still escaping the fumes.
## Later bolts can pick different visitors between the two gates.
const Lab = preload("res://tests/wire_lab.gd")
const G = preload("res://game.gd")


static func build(check: Callable, aim := "zone") -> Dictionary:
	var s := Lab.crowd(check)
	var error := G.set_timeout(s, 7, "item:0", 50)
	check.call(not error, "Limit the wait for the party " + error)
	error = G.edit_link(s, 7, "item:0", 3, {"delay":2, "shots":5, "interval":6, "aim":aim})
	check.call(not error, "Configure a five-bolt burst " + error)
	return s
