extends RefCounted
## Snap a stroke to grid edges. Keep it reversible until mouse-up, when the
## complete stroke is tested and committed as one undoable operation.
const Maze = preload("res://maze.gd")
const Wall = preload("res://art/maze_wall.gd")
const G = preload("res://game.gd")
const UI = preload("res://ui.gd")
const Nav = preload("res://room_nav.gd")
const NONE := Vector2i(999, 999)
var panel: HBoxContainer
var build_button: Button
var erase_button: Button
var count: Label
var start := NONE
var nodes: Array[Vector2i] = []
var preview := []
var prospective := []
var route := PackedVector2Array()
var cursor := NONE
var edges := []
var lines := []
var half: Vector2


func setup(stage: Control, pick: Callable):
	panel = UI.row(stage, 8)
	panel.position = Vector2(17, 16)
	build_button = UI.btn(panel, "筑墙", pick.bind("wall"), 112, 45, "mint", 18)
	build_button.icon = Wall.icon()
	build_button.add_theme_constant_override("icon_max_width", 34)
	build_button.tooltip_text = "沿网格拖动筑墙，可拐弯。每次拖动都可以撤销。  [W]"
	erase_button = UI.btn(panel, "拆墙", pick.bind("erase_wall"), 100, 45, "quiet", 18)
	erase_button.icon = UI.glyph("erase", UI.DIM)
	erase_button.tooltip_text = "点击或沿墙脚拖动，拆掉选中的墙段。  [E]"
	count = UI.label(panel, "", 16, UI.DIM, true)


func sync(c: Dictionary):
	clear()
	half = c.half
	edges = c.get("layout", {}).get("walls", [])
	count.text = "  %d 段" % edges.size() if edges else ""
	panel.size = Vector2.ZERO
	var n := Maze.bounds(half)
	lines.clear()
	for x in range(1 - n.x, n.x):
		lines.append([Maze.vertex(Vector2i(x, -n.y), half), Maze.vertex(Vector2i(x, n.y), half)])
	for y in range(1 - n.y, n.y):
		lines.append([Maze.vertex(Vector2i(-n.x, y), half), Maze.vertex(Vector2i(n.x, y), half)])


func clear():
	nodes.clear()
	preview = []
	prospective = []
	route = PackedVector2Array()
	start = NONE
	cursor = NONE


func refresh(mode: String):
	for b in [build_button, erase_button]:
		var active: bool = (mode == "wall" if b == build_button else mode == "erase_wall")
		var tint := UI.MINT if b == build_button else UI.RED
		var bg := Color("#18372f") if b == build_button else Color("#361e2b")
		b.add_theme_stylebox_override("normal", UI.box(bg if active else Color("#101d32f5"), UI.GOLD if active else tint, 5, 9))
		b.add_theme_color_override("font_color", UI.LIGHT if active else tint)


func _nearest(point: Vector2, node: Vector2i, erase: bool) -> Array:
	var best := 13.0
	var target := []
	var candidates := []
	if erase:
		candidates = edges
	else:
		var n := Maze.bounds(half)
		for d in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var b: Vector2i = node + d
			if b.abs().x <= n.x and b.abs().y <= n.y:
				candidates.append(Maze.edge(node, b))
	for e in candidates:
		var ends := Maze.segment(e, half)
		var d := point.distance_to(Geometry2D.get_closest_point_to_segment(point, ends[0], ends[1]))
		if erase:
			# The top and the vertical face are both clickable, but prefer the foot.
			for lift in [9, 18, 22]:
				var p := point + Vector2(0, lift)
				d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, ends[0], ends[1])) + lift * 0.17)
		if d < best:
			target = e
			best = d
	return target


func _extend(node: Vector2i):
	var last := nodes.back() as Vector2i
	for e in Maze.stroke(last, node):
		var next := Vector2i(e[0], e[1])
		if next == last:
			next = Vector2i(e[2], e[3])
		if nodes.size() > 1 and next == nodes[-2]:
			nodes.pop_back()
		else:
			nodes.append(next)
		last = next


func update(editor, point: Vector2, down := false):
	var erase: bool = editor.selected == "erase_wall"
	var uv := Maze.uv(point).abs()
	if uv.x > half.x + 10 or uv.y > half.y + 10:
		if start == NONE:
			clear()
			editor.error = ""
			editor._hint()
		return
	cursor = Maze.snap(point, half)
	if down:
		nodes = [cursor]
		start = cursor
	if start != NONE:
		_extend(cursor)
	var next := []
	if nodes.size() > 1:
		for j in range(1, nodes.size()):
			var e := Maze.edge(nodes[j-1], nodes[j])
			if e not in next and (erase == (e in edges)):
				next.append(e)
	else:
		var e := _nearest(point, cursor, erase)
		if e:
			next.append(e)
	if next == preview:
		return
	preview = next
	prospective = Maze.changed(edges, preview, erase)
	route = PackedVector2Array()
	editor.error = ""
	if prospective != edges:
		editor.error = G.set_walls(editor.draft, editor.index, prospective, true)
		if not editor.error and editor.route.size() >= 2 and editor.show_route:
			var test := {"half":half, "blocks":editor.room.blocks, "walls":Maze.segments(prospective, half)}
			route = Nav.path(test, editor.route[0], editor.route[-1])
	editor._hint()


func finish(editor, point: Vector2):
	if start == NONE:
		return
	update(editor, point)
	if not editor.error and preview and prospective != edges:
		var before: Dictionary = editor.draft.duplicate(true)
		editor.error = G.set_walls(editor.draft, editor.index, prospective)
		if not editor.error:
			editor.edits.append(before)
			if editor.edits.size() > 50:
				editor.edits.pop_front()
			editor.game.audio.play("deal")
			editor._sync()
			return
	clear()
	editor._hint()


func draw_grid(stage: Control, zoom: float):
	for line in lines:
		stage.draw_line(line[0], line[1], Color("#91f6e02c"), 1.2 / zoom, true)
	var n := Maze.bounds(half)
	for x in range(-n.x, n.x + 1):
		for y in range(-n.y, n.y + 1):
			var p := Maze.vertex(Vector2i(x, y), half)
			stage.draw_circle(p, 2.4 / zoom, Color("#b1ffe7aa"))


func draw_preview(stage: Control, zoom: float, erase: bool, invalid: bool):
	var tint := UI.RED if erase or invalid else UI.MINT
	for e in preview:
		var pts := Maze.segment(e, half)
		if not erase:
			Wall.draw(stage, pts[0], pts[1], 0.6)
		for shift in [Vector2.ZERO, Vector2(0, 22)]:
			stage.draw_line(pts[0] - shift, pts[1] - shift, tint, 3.3 / zoom, true)
		for p in pts:
			stage.draw_circle(p, 4.2 / zoom, tint)
	if cursor != NONE:
		var center := Maze.vertex(cursor, half)
		stage.draw_circle(center, 6.5 / zoom, tint)
		stage.draw_circle(center, 3.2 / zoom, UI.BASE)
