extends RefCounted
## Count feet inside the shaded floor joining two rails. Both rails must
## border the area, so a crossing or two collinear spans cannot form a trap.
const Maze = preload("res://maze.gd")


static func _borders(rail: Array, other: Array) -> bool:
	var axis: Vector2 = rail[1] - rail[0]
	var a := axis.cross(other[0] - rail[0])
	var b := axis.cross(other[1] - rail[0])
	return a * b >= 0 and (a != 0 or b != 0)


static func polygon(a: Array, b: Array, half: Vector2) -> PackedVector2Array:
	var first := Maze.segment(a, half)
	var second := Maze.segment(b, half)
	if not _borders(first, second) or not _borders(second, first):
		return PackedVector2Array()
	var area := Geometry2D.convex_hull(PackedVector2Array(first + second))
	# Godot returns a closed loop. The fill and point test close it themselves.
	if area.size() > 1 and area[0] == area[-1]:
		area.resize(area.size() - 1)
	return area


static func draw(canvas: Control, area: PackedVector2Array, zoom: float) -> void:
	var tint := Color("#70daff")
	canvas.draw_colored_polygon(area, Color("#42baff40"))
	for i in area.size():
		var point := area[i]
		var last := area[i - 1]
		canvas.draw_line(last, point, Color("#0e2034cf"), 4.0 / zoom, true)
		canvas.draw_dashed_line(last, point, tint, 2.0 / zoom, 6.0 / zoom, true, true)
	for point in area:
		canvas.draw_circle(point, 4.0 / zoom, tint)
