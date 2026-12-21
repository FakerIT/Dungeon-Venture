extends RefCounted
## Only the owning pressure plate stores links. Near-edge picking, previews
## and numbered handles are ephemeral, rebuilt from the draft after an edit.
const Maze = preload("res://maze.gd")
const Zone = preload("res://gate_zone.gd")
const G = preload("res://game.gd")
const WireLayout = preload("res://wire_layout.gd")
const WireArt = preload("res://art/wire_art.gd")
const UI = preload("res://ui.gd")
const NAMES := G.Day.Wires.NAMES
const COLORS := {"bow":UI.GOLD, "gate":UI.SKY, "gas":Color("#a6ea83")}
const TIPS := {
	"bow":"点发亮的墙段安装墙弩。在「顺序与延迟」中选中墙弩，可设置瞄准、拆板反击和两弩互保。",
	"gate":"点击网格边放一格铁门，或沿直线拖动 1 至 4 格。落闸后关门 3 秒。",
	"gas":"点房内的毒雾陷阱。联动启动时远程喷出毒雾，持续 4 秒。"
}

var mode := ""
var preview := {}
var removing := false
var gas := {}
var half: Vector2
var mounts := []
var hardware := []
var down := Vector2.INF
var coverage := {}


func cancel_preview():
	preview = {}
	removing = false
	down = Vector2.INF


func clear():
	cancel_preview()
	mode = ""


func sync(room: Dictionary, entries: Dictionary):
	cancel_preview()
	coverage.clear()
	half = room.half
	gas.clear()
	mounts.clear()
	hardware.clear()
	for key in entries:
		var e: Dictionary = entries[key]
		if e.get("effect") == "poison":
			# The fixture entry uses a StringName, while save targets are Strings.
			gas[str(key)] = e.pos
		for link in e.get("links", []):
			if link.kind != "gas" and WireLayout.find_target(hardware, link) < 0:
				# Clicking shared hardware creates a new link with its own timing.
				hardware.append({"kind":link.kind, "edge":link.edge})
	# Highlight exactly the same sockets that the layout validator accepts.
	var walls: Array = room.get("layout", {}).get("walls", [])
	var edges := walls.duplicate()
	var n := Maze.bounds(half)
	for side in [-1, 1]:
		for axis in 2:
			var a := -n
			a[axis] = side * n[axis]
			var b := n
			b[axis] = a[axis]
			edges.append_array(Maze.stroke(a, b))
	for edge in edges:
		if WireLayout.can_mount(edge, walls, half):
			mounts.append({"kind":"bow", "edge":edge})


func _existing(point: Vector2) -> Dictionary:
	# Catch both the object and the rail at its feet. Ignore raised gate
	# space between the posts so that nearby rails remain reachable.
	for link in hardware:
		if link.kind != mode:
			continue
		var pts := Maze.segment(link.edge, half)
		var lift := WireArt.HEIGHT if mode == "bow" else Vector2(0, WireArt.GATE_TOP - 4)
		var p := point + lift
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, pts[0], pts[1])) < 4:
			return link
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[0], pts[1])) < 6:
			return link
	return {}


func _bow(point: Vector2) -> Dictionary:
	var best := 13.0
	var target := {}
	for link in mounts:
		var pts := Maze.segment(link.edge, half)
		for lift in [0, 10, 20, 30]:
			var p := point + Vector2(0, lift)
			var distance: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[0], pts[1])) + lift * 0.2
			if distance < best:
				target = link
				best = distance
	return target


func _gate(point: Vector2) -> Dictionary:
	var uv := Maze.uv(point).abs()
	if uv.x > half.x + 8 or uv.y > half.y + 8:
		return {}
	var end := Maze.snap(point, half)
	if down.is_finite() and down.distance_to(point) > 6:
		var start := Maze.snap(down, half)
		# Lock a stroke to the dominant grid axis, never a diagonal.
		var delta := (end - start).abs()
		end[delta.min_axis_index()] = start[delta.min_axis_index()]
		if end != start:
			return {"kind":"gate", "edge":Maze.edge(start, end)}
	var best := 12.0
	var target := {}
	var n := Maze.bounds(half)
	for axis in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
		var adjacent: Vector2i = end + axis
		if adjacent.abs().x > n.x or adjacent.abs().y > n.y:
			continue
		var edge := Maze.edge(end, adjacent)
		var pts := Maze.segment(edge, half)
		var distance := point.distance_to(Geometry2D.get_closest_point_to_segment(point, pts[0], pts[1]))
		if distance < best:
			best = distance
			target = {"kind":"gate", "edge":edge}
	return target


func _pick(point: Vector2) -> Dictionary:
	if mode == "gas":
		var best := 23.0
		var target := {}
		for key in gas:
			var distance: float = ((point - gas[key] + Vector2(0, 3)) * Vector2(1, 1.5)).length()
			if distance < best:
				target = {"kind":"gas", "target":key}
				best = distance
		return target
	if not down.is_finite() or down.distance_to(point) <= 6:
		var link := _existing(point)
		if link:
			return link
	return _bow(point) if mode == "bow" else _gate(point)


func update(editor, point: Vector2, pressed := false):
	if pressed:
		down = point
	var next := _pick(point)
	if next == preview and not pressed and (preview or not editor.error):
		return
	preview = next
	removing = WireLayout.find_target(editor.entries[editor.selected].links, preview) >= 0
	editor.error = G.toggle_link(editor.draft, editor.index, editor.selected, preview, true) if preview else ""
	editor._hint()


func finish(editor, point: Vector2):
	if not down.is_finite():
		return
	update(editor, point)
	down = Vector2.INF
	if not preview:
		editor.error = {"bow":"请点发亮的墙段，并避开门口", "gate":"请沿房内网格边放置铁门", "gas":"请选择房内已有的毒雾陷阱"}[mode]
		editor._hint()
	elif not editor.error:
		editor._toggle_link(preview)


func _midpoint(link: Dictionary) -> Vector2:
	if link.kind == "gas":
		return gas[link.target]
	var pts := Maze.segment(link.edge, half)
	return (pts[0] + pts[1]) * 0.5


func _device(stage: Control, link: Dictionary, origin: Vector2):
	if link.kind == "bow":
		WireArt.bow(stage, _midpoint(link), origin)
	elif link.kind == "gate":
		var pts := Maze.segment(link.edge, half)
		WireArt.gate(stage, pts[0], pts[1])


# The footprint is for the instant gas starts, assuming empty thresholds.
# Gates tied with this vent close in time to block it on the same tick.
func draw_coverage(editor):
	var source: Dictionary = editor.entries.get(editor.selected, {})
	if source.get("effect") != "plate":
		return
	var links: Array = source.links.duplicate()
	if preview and not editor.error and not removing and preview.kind in ["gas", "gate"]:
		links.append(preview)
	for i in links.size():
		var link: Dictionary = links[i]
		if link.kind != "gas":
			continue
		var key := [editor.selected, link.target]
		if preview.get("kind") == "gate" and preview in links:
			key.append(preview.edge)
		if key not in coverage:
			var room: Dictionary = editor.room.duplicate()
			# The route preview has already cached the floor with open gates.
			room.erase("_routes")
			room.walls = room.walls.duplicate()
			var times := WireLayout.start_times(links, source.get("condition"))
			for j in links.size():
				var connected: Dictionary = links[j]
				var age := times[i] - times[j]
				if connected.kind == "gate" and age >= 0 and age < G.Day.Wires.GATE_TIME * 10:
					room.walls.append(Maze.segment(connected.edge, half))
			coverage[key] = Maze.sight(room, gas[link.target], G.Types.CLOUD_RADIUS)
		var area: PackedVector2Array = coverage[key]
		if area.size() > 2:
			editor.stage.draw_colored_polygon(area, Color(COLORS.gas, 0.14))
			editor.stage.draw_polyline(area, Color(COLORS.gas, 0.85), 2.0 / editor.zoom, true)


func _anchor(link: Dictionary) -> Vector2:
	var point := _midpoint(link)
	if link.kind == "bow":
		point -= WireArt.HEIGHT
	elif link.kind == "gate":
		point.y -= WireArt.GATE_TOP - 4
	return point


func step_at(links: Array, point: Vector2, zoom: float) -> int:
	var best := INF
	var found := -1
	for i in links.size():
		var offset := (point - _anchor(links[i])) * zoom
		var distance := minf(offset.length() / (15 * zoom), offset.distance_to(Vector2(16, -17)) / 14)
		if distance <= 1 and distance < best:
			best = distance
			found = i
	return found


func _line(editor, start: Vector2, link: Dictionary, number: int):
	var stage: Control = editor.stage
	var zoom: float = editor.zoom
	var tint: Color = COLORS[link.kind]
	var highlighted: bool = WireLayout.same_target(preview, link) or (number > 0 and editor.palette.unlink[number - 1].is_hovered())
	if highlighted:
		tint = UI.RED if number > 0 or editor.error else UI.MINT
	if editor.timing.visible:
		highlighted = number == editor.timing.current + 1 or editor.timing.rows[number - 1].button.is_hovered()
		tint = COLORS[link.kind] if highlighted else Color(COLORS[link.kind], 0.68)
	var target := _anchor(link)
	if link.kind == "gate":
		var pts := Maze.segment(link.edge, half)
		stage.draw_line(pts[0], pts[1], tint, 3.0 / zoom, true)
	var axis := start.direction_to(target)
	var begin := start + axis * minf(15.0, start.distance_to(target) * 0.4)
	if begin.distance_to(target) > 1:
		stage.draw_line(begin, target, UI.BASE, 4.5 / zoom, true)
		stage.draw_dashed_line(begin, target, tint, 2.4 / zoom, 7.0 / zoom, true, true)
		var pulse := begin.lerp(target, fposmod(editor.age, 1))
		stage.draw_circle(pulse, 3.5 / zoom, tint)
		stage.draw_circle(pulse, 1.8 / zoom, UI.LIGHT)
	stage.draw_arc(target, 14, 0, TAU, 32, tint, (3.0 if highlighted else 1.5) / zoom, true)
	if number > 0:
		var p: Vector2 = editor.origin + target * zoom + Vector2(16, -17)
		stage.draw_set_transform(Vector2.ZERO)
		if highlighted and editor.timing.visible:
			stage.draw_circle(p, 16, UI.LIGHT)
		stage.draw_circle(p, 13, UI.BASE)
		stage.draw_circle(p, 11, tint)
		stage.draw_string(UI.strong, p + Vector2(-10, 6), str(number), UI.CENTER, 20, 16, UI.INK)
		stage.draw_set_transform(editor.origin, 0, Vector2.ONE * zoom)


func draw(editor):
	var stage: Control = editor.stage
	var source: Dictionary = editor.entries.get(editor.selected, {})
	if mode == "bow":
		for link in mounts:
			var pts := Maze.segment(link.edge, half)
			stage.draw_line(pts[0], pts[1], Color(UI.GOLD, 0.64), 2.0 / editor.zoom, true)
			stage.draw_circle((pts[0] + pts[1]) * 0.5, 3.4 / editor.zoom, UI.GOLD)
	elif mode == "gas":
		for pos in gas.values():
			editor._ring(pos, G.PLATE_RADIUS, COLORS.gas)
	var start: Vector2 = source.get("pos", Vector2.ZERO)
	if editor.placing and editor.ghost.is_finite() and not editor.error:
		start = editor.ghost
	for link in hardware:
		_device(stage, link, start if WireLayout.find_target(source.get("links", []), link) >= 0 else Vector2.ZERO)
	if source.get("effect") != "plate":
		return
	if editor.timing.visible and editor.timing.target.has("partner"):
		var a := _anchor(editor.timing.target)
		var b := _anchor(source.links[editor.timing.target.partner])
		var inset := a.direction_to(b) * minf(14, a.distance_to(b) * 0.35)
		stage.draw_line(a + inset, b - inset, UI.BASE, 4.5 / editor.zoom, true)
		stage.draw_dashed_line(a + inset, b - inset, UI.MINT, 2.4 / editor.zoom, 6.0 / editor.zoom, true, true)
		stage.draw_arc(b, 16, 0, TAU, 32, UI.MINT, 2.0 / editor.zoom, true)
	for i in source.links.size():
		_line(editor, start, source.links[i], i + 1)
	if preview and not removing:
		if preview not in hardware and not editor.error:
			_device(stage, preview, start)
		_line(editor, start, preview, 0)
