extends RefCounted
## Layout matches tools/bake-expansion.cjs. A full floor and its four walls
## are stamped at native pixel size, independent of the actors and fixtures.
const ROW := 376
const PANEL := Vector2(520, ROW)
const EDGE := Vector2(280, 188)
const TREAD := ["#6b7081", "#696d80", "#66677d", "#737689", "#5e647b"]

var texture: Texture2D
var row: int
var variant: int
var half: Vector2


func _init(level: int, room: int, style: int, extents: Vector2) -> void:
	texture = load("res://art/expansion_%d.png" % level)
	row = room * ROW
	variant = style
	half = extents


func base(c: CanvasItem, pos: Vector2) -> void:
	c.draw_texture_rect_region(texture, Rect2(pos.round() - Vector2(260, 140), PANEL),
			Rect2(Vector2(0, row), PANEL))


func walls(c: CanvasItem, pos: Vector2, doors: int) -> void:
	var a := half.x - 3
	var b := half.y - 3
	var offsets: Array[Vector2] = [Vector2(-a, -a/2), Vector2(b, -b/2), Vector2(-b, b/2), Vector2(a, a/2)]
	for i in 4:
		var y := row + (188 if doors & (1 << i) else 0)
		var origin := Vector2(140, 114) - (offsets[i] + Vector2(0, 0.5)).floor()
		c.draw_texture_rect_region(texture, Rect2(pos.round() - origin, EDGE),
				Rect2(Vector2(2080 + 280 * i, y), EDGE))
	c.draw_texture_rect_region(texture, Rect2(pos.round() - Vector2(260, 198), PANEL),
			Rect2(Vector2((variant + 1) * 520, row), PANEL))


# Build one static mesh per span. The two thresholds can move independently
# and their heights can differ, even between rooms that have the same level.
class Bridge:
	var _vertices := PackedVector2Array()
	var _indices := PackedInt32Array()
	var _colors := PackedColorArray()
	var _start: Vector2
	var _along: Vector2
	var _across: Vector2

	func _point(distance: float, lateral: float, height: float) -> Vector2:
		return (_start + _along * distance + _across * lateral + Vector2(0, height)).round()

	func _quad(p: Vector2, q: Vector2, r: Vector2, s: Vector2, tint: Color) -> void:
		var i := _vertices.size()
		_vertices.append_array(PackedVector2Array([p,q,r,s]))
		_indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))
		for n in 4:
			_colors.append(tint)

	func build(src: Vector2, dst: Vector2, a: float, b: float) -> ArrayMesh:
		var span := absf(dst.x - src.x)
		var run := span - a - b
		var drop := dst.y - src.y - span * 0.5
		var sign_x := signf(dst.x - src.x)
		_along = Vector2(sign_x, 0.5)
		_across = Vector2(-sign_x, 0.5)
		_start = src + _along * a
		var steps := maxi(1, maxi(ceili(drop / 3), roundi(run / 6)))
		for i in steps:
			var s := run * i / steps
			var t := run * (i + 1) / steps
			var z := drop * i / steps
			var next := drop * (i + 1) / steps
			var thickness := 9 + 14 * pow(absf((s+t)/run - 1), 3)
			var p := _point(s, 18, z)
			var q := _point(t, 18, next)
			_quad(p, q, q + Vector2(0, thickness), p + Vector2(0, thickness), Color("#171b31"))
			_quad(p, q, q + Vector2(0, 7), p + Vector2(0, 7), Color("#383851"))
			for side in [0, 1]:
				var l: float = (side - 1) * 16.0
				var x := _point(s, l, z)
				var y := _point(t, l, z)
				var end := _point(t, l + 16, z)
				var corner := _point(s, l + 16, z)
				_quad(x, y, end, corner, Color(TREAD[(i + side) % TREAD.size()]))
				_quad(x, corner, corner + Vector2.DOWN, x + Vector2.DOWN, Color("#9293aa"))
				var riser := Vector2(0, next - z + 1)
				_quad(y, end, end + riser, y + riser, Color("#2d3149"))
			for rail in [-19, 15]:
				var x := _point(s, rail, z - 3)
				var y := _point(t, rail, z - 3)
				var edge := _point(t, rail + 4, z - 3)
				var inner := _point(s, rail + 4, z - 3)
				_quad(inner, edge, edge + Vector2(0, 6), inner + Vector2(0, 6), Color("#424356"))
				_quad(y, edge, edge + Vector2(0, 6), y + Vector2(0, 6), Color("#34364a"))
				_quad(x, y, edge, inner, Color("#727287"))
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _vertices
		data[Mesh.ARRAY_COLOR] = _colors
		data[Mesh.ARRAY_INDEX] = _indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		return mesh
