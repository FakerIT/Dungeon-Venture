extends Control
## Isometric playfield. Board coordinates stay fixed when the player edits a road.
## The model owns all game state. Only pan and focus write to the camera dictionary.

const G = preload("res://game.gd")
const Art = preload("res://art/sprites.gd")
const Atlas = preload("res://art/atlas.gd")
const Expanded = preload("res://art/expanded.gd")
const Props = preload("res://art/props.gd")
const Wall = preload("res://art/maze_wall.gd")
const Traps = preload("res://art/trap_signals.gd")
const WireArt = preload("res://art/wire_art.gd")
const GateZone = preload("res://gate_zone.gd")
const Maze = preload("res://maze.gd")
const Nav = preload("res://room_nav.gd")
const PITCH = Atlas.PITCH
const HERO_SCALE := 0.64
const TOWN_SCALE := {"rogue":0.68,"knight":0.72,"mage":0.66,"paladin":0.72,"ranger":0.64,"berserker":0.70}
const FOE_SCALE := 0.72
const FX_SCALE := 0.64
const HEIGHTS = [14, 0, -8, -16]
const NW := 1
const NE := 2
const SW := 4
const SE := 8
const LAKE := Vector2(1680, 1120)
const INK := Color("#0b1022")
const AMBER := Color("#ffda7b")
const MINT := Color("#8bffca")
const CORAL := Color("#ff927f")
const ROOMS := Color("#74edd7")
const FOES := Color("#e5b3ff")
const HANDOFFS := ["shop", "chest", "forge", "extra_chest"]
const LANTERNS := {
	"exit":Color("#49defa"), "slime":Color("#4fefbd"), "wolf":Color("#75d5ff"),
	"spring":Color("#4be3ea"), "bat":Color("#c083ff"), "shrine":Color("#ffc86a"),
	"forge":Color("#ff6b30"), "imp":Color("#ff5934"), "trap":Color("#ff613f"),
}
const Motion = preload("res://room_motion.gd")
const Guard = preload("res://guard.gd")
const Exchange = preload("res://exchange.gd")

var _state: Dictionary
var _day: G.Day
var _ui: Dictionary
var _time := 0.0
var _points := PackedVector2Array()
var _rooms := PackedStringArray()
var _used: Array[int] = []
var _doors := PackedInt32Array()
var _expansions := {}
var _bridges := {}
var _lights: Array = []
var _glow: GradientTexture2D
var _default_frame: Rect2
var _grid_frame: Rect2
var _pick_pitch := PITCH
var _scale := 1.0
var _origin := Vector2.ZERO
var _fx_anchors := {}
var _trap_chains := {}
var _cloud_regions := {}
var _gauges := []
var _work_sites := {}


func _init() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_points.resize(20)
	_glow = GradientTexture2D.new()
	_glow.width = 96
	_glow.height = 96
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0)])
	_glow.gradient = ramp


func configure(s: Dictionary, day: G.Day, u: Dictionary) -> void:
	_state = s
	_day = day
	_ui = u
	_fx_anchors.clear()
	_trap_chains.clear()
	_cloud_regions.clear()
	_doors.resize(20)
	_doors.fill(0)
	_lights.clear()
	_bridges.clear()
	var expanded := {}
	_used.clear()
	_rooms.clear()
	_pick_pitch = PITCH
	var mid: Vector2 = day.map[19].grid * 0.5
	for i in 20:
		var cell: Dictionary = s.cells[i]
		var info: Dictionary = day.map[i]
		var grid: Vector2 = info.grid - mid
		if i % 5:
			_pick_pitch = maxf(_pick_pitch, info.grid.x - day.map[i - 1].grid.x)
		if i >= 5:
			_pick_pitch = maxf(_pick_pitch, info.grid.y - day.map[i - 5].grid.y)
		_points[i] = Vector2(840, 556) + _project(grid.x, grid.y, HEIGHTS[floori(i / 5.0)])
		if info.growth > 1.0:
			expanded[i] = Expanded.new(s.levels[cell.room], G.ROOMS.find(cell.room), i % 3, info.half)
		_rooms.append(cell.room if cell.room else (cell.foe if cell.foe else "hall"))
		if G.used(s, i):
			_used.append(i)
		if i % 5 != 4 and G.key(i, i + 1) in s.roads:
			_doors[i] |= SE
			_doors[i + 1] |= NW
		if i < 15 and G.key(i, i + 5) in s.roads:
			_doors[i] |= SW
			_doors[i + 5] |= NE
	_expansions = expanded
	_grid_frame = _frame_for(range(20))
	_used.sort_custom(func(a, b): return _points[a].y < _points[b].y)
	_default_frame = _frame_for(_used)
	for i in _used:
		var kind := _rooms[i]
		var hue: Color = LANTERNS.get(kind, Color("#ffa030"))
		if kind == "trap":
			hue = Traps.HUES[day.map[i].spikes[0].get("effect", "spike")]
		var half: Vector2 = day.map[i].half - Vector2(3,3)
		for axis in 2:
			if not _doors[i] & (SE if axis == 0 else SW):
				continue
			var dst: int = i + (1 if axis == 0 else 5)
			if i in expanded or dst in expanded or absf(_points[dst].x - _points[i].x) != PITCH:
				_bridges[G.key(i,dst)] = Expanded.Bridge.new().build(_points[i], _points[dst],
						day.map[i].half[axis], day.map[dst].half[axis])
		for side in [-1,1]:
			var base := _project(half.x * side, -half.y * side, 32)
			_lights.append([_points[i] + base, hue, i * 1.8 + side])
		if kind in ["entry", "chest", "exit"]:
			_lights.append([_points[i] + _project(-half.x, -half.y, 54), hue, i * 1.5])
	render(0)


func _project(u: float, v: float, z := 0.0) -> Vector2:
	return Vector2(u - v, (u + v) * 0.5 - z)


func render(t: float) -> void:
	_time = t
	queue_redraw()


func _grid_visible() -> bool:
	return _ui.mode == "plan" and _ui.tool not in ["look", "upgrade", "decor"]


func _frame_for(ids: Array) -> Rect2:
	var bounds := Rect2(_points[ids[0]], Vector2.ZERO)
	for i in ids:
		var half: Vector2 = _day.map[i].half
		var extra := maxf(0.0, half.x + half.y - 135.0)
		var pad := Vector2(extra, extra * 0.5)
		bounds = bounds.expand(_points[i] - pad).expand(_points[i] + pad)
	var extent := bounds.size + Vector2(310, 290)
	extent.x = maxf(extent.x, 742)
	return Rect2(bounds.get_center() + Vector2(0, 5) - extent * 0.5, extent)


func _update_camera() -> void:
	if not _day or size.x <= 0 or size.y <= 0:
		return
	var grid := _grid_visible()
	var frame := _grid_frame if grid else _default_frame
	var base_scale := minf((size.x - 240) / frame.size.x, size.y / frame.size.y)
	var shift := maxf(0, 224 - (size.x - frame.size.x * base_scale) * 0.5)
	var center := frame.get_center()
	_scale = base_scale
	if not grid:
		_scale *= _ui.zoom
		center += _ui.pan
		if _ui.mode == "play" and _ui.follow >= 0 and _ui.follow < _day.team.size():
			var h: Dictionary = _day.team[_ui.follow]
			if h.at >= 0:
				# Follow footsteps but don't shake the camera on hits and jumps.
				center = _hero_position(h) - Vector2(h.offset * h.facing * 1.34, h.lift * 0.68 + 17)
				var growth: float = _day.map[h.at].growth
				var floor_center := _points[h.at]
				if h.phase == "walk":
					var progress: float = h.p
					if _day.map[h.from].walls or _day.map[h.at].walls:
						progress = smoothstep(h.out_end * 0.82, h.in_start + (1.0 - h.in_start) * 0.18, h.p)
					growth = lerpf(_day.map[h.from].growth, growth, progress)
					floor_center = _points[h.from].lerp(floor_center, progress)
				center = center.lerp(floor_center - Vector2(0, 17), (growth - 1.0) * 0.86)
				_scale = maxf(base_scale * 1.4, minf(size.x / 445.0, size.y / 205.0) / lerpf(1, growth, 0.56))
				if _day.expedition:
					_scale = clampf(_scale,2.34,2.78)
					shift = 109.0
	_scale = maxf(_scale, 0.01)
	_origin = (size * 0.5 + Vector2(shift, 0) - center * _scale).round()


func screen(id: int) -> Vector2:
	_update_camera()
	return _origin + _points[id] * _scale


func pick(local_pos: Vector2) -> int:
	if not _day or not Rect2(Vector2.ZERO, size).has_point(local_pos):
		return -1
	_update_camera()
	var point := (local_pos - _origin) / _scale
	# Invert the isometric projection. The platforms leave different amounts of
	# open water around them, but a road drag still needs continuous targets.
	for i in _used:
		var d := point - _points[i]
		var uv := Vector2(d.y + d.x * 0.5, d.y - d.x * 0.5).abs()
		var ext: Vector2 = _day.map[i].half
		if uv.x <= ext.x + 3 and uv.y <= ext.y + 3:
			return i
	# Allow a drag to cross the widest gap, but ignore open water beyond the grid.
	var best := _pick_pitch + 6.0
	var found := -1
	for i in 20:
		var dist := (_points[i] - point - Vector2(0, 5)).abs()
		var score := dist.x + dist.y * 2
		if score < best:
			best = score
			found = i
	if not _grid_visible():
		if found not in _used:
			return -1
		var d := point - _points[found]
		var ext: Vector2 = _day.map[found].half
		# Include raised furniture and the strip of coping along the front.
		var u := d.y + d.x * 0.5
		var v := d.y - d.x * 0.5
		if maxf(maxf(-ext.x-u, -ext.y-v), -7) > minf(minf(ext.x-u, ext.y-v), 30):
			return -1
	return found


func _mob_feet(m: Dictionary) -> Vector2:
	return m.guard.pos + m.offset


func _mob_pin(m: Dictionary) -> Vector2:
	return _mob_feet(m) + Vector2(13, 6)


func _room_pin(c: Dictionary) -> Vector2:
	if c.get("layout", {}).has("fixture"):
		return G.Layout.xy(c.layout.fixture) + Vector2(-26, -9)
	return Vector2(-34, -25 if c.foe else 15)


func _show_stack(i: int) -> bool:
	return _ui.hover == i and _ui.tool == "look" and _day.map[i].mobs.size() > 1


func upgrade_kind(i: int, local_pos: Vector2) -> String:
	var c: Dictionary = _day.map[i]
	if not c.foe:
		return c.room
	if not local_pos.is_finite():
		return c.foe
	var d := (local_pos - screen(i)) / _scale
	# Aim at the nearest body, or at the level badge attached to its feet.
	# A click elsewhere in a mixed room still selects its fixture.
	var selection: String = c.room if c.room else c.foe
	var best := INF
	if c.room and (_state.levels[c.room] > 1 or _ui.tool == "upgrade"):
		var badge := _room_pin(c).distance_to(d)
		if badge < 13:
			best = badge
	for m in c.mobs:
		var center := _mob_feet(m) + Vector2(0, m.guard.lift - 15)
		var dist := center.distance_to(d)
		if _show_stack(i) or _ui.tool == "upgrade" or _state.levels[m.kind] > 1:
			var pin := _mob_pin(m).distance_to(d)
			if pin < 13:
				dist = minf(dist, pin)
		if dist < best and (dist <= 20 or not c.room):
			best = dist
			selection = m.kind
	return selection


func zoom_at(pos: Vector2, value: float) -> void:
	_update_camera()
	var world := (pos - _origin) / _scale
	_ui.zoom = value
	_update_camera()
	pan(pos - (_origin + world * _scale))


func pan(delta: Vector2) -> void:
	_update_camera()
	var limit := _default_frame.size * 0.5
	_ui.pan = (_ui.pan - delta / _scale).clamp(-limit, limit)
	queue_redraw()


func focus(id: int) -> void:
	if id >= 0 and id < 20:
		_ui.zoom = 1.92
		_ui.pan = _points[id] - Vector2(0, 18) - _default_frame.get_center()
		queue_redraw()


func _world() -> void:
	draw_set_transform(_origin, 0.0, Vector2.ONE * _scale)


func _draw() -> void:
	if not _day or size.x <= 0 or size.y <= 0:
		return
	_update_camera()
	_world()
	_draw_lake()
	_draw_masonry()
	if _ui.mode == "plan":
		_draw_ground_hints()
	_work_sites.clear()
	for i in _used:
		_draw_room(i)
	_draw_actors()
	if _ui.mode == "plan":
		_draw_selection()
	_draw_effects()
	if _day.expedition and _ui.mode=="play":
		_draw_parties()


func _draw_parties():
	draw_set_transform(Vector2.ZERO)
	var occupied: Array[Rect2] = []
	var close := _scale>1.55
	for group in _day.initial.town.orders.size():
		var leader := {}
		var low := -INF
		for i in range(group*3,group*3+3):
			var hero: Dictionary = _day.team[i]
			if hero.done or hero.alpha<0.2 or hero.hp<=0: continue
			var feet := _origin+_hero_position(hero)*_scale
			if close:
				if _ui.follow>=0 and group!=_day.team[_ui.follow].group: continue
				_marker(feet+Vector2(0,18*_scale),hero.name,hero.color,occupied,i==_ui.follow)
			elif feet.y>low:
				low = feet.y
				leader = hero
		if leader:
			var feet := _origin+_hero_position(leader)*_scale
			_marker(feet+Vector2(0,21),G.Town.PARTIES[group]+"队",leader.color,occupied,false)


func _marker(center: Vector2, title: String, tint: Color, occupied: Array[Rect2], active: bool):
	var width := maxf(58.0,get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+17)
	var r := Rect2((center-Vector2(width*0.5,13)).round(),Vector2(width,26))
	if not Rect2(Vector2.ZERO,size).intersects(r): return
	for other in occupied:
		if other.intersects(r): r.position.y = other.end.y+3
	occupied.append(r)
	draw_rect(r,Color("#071123e8"))
	draw_rect(r,Color(AMBER if active else tint,0.84),false,1.5)
	_text_centered(r.get_center(),title,AMBER if active else tint,16)


func _light(pos: Vector2, radius: float, color: Color, ratio := 1.0) -> void:
	var r := Vector2(radius, radius * ratio)
	draw_texture_rect(_glow, Rect2(pos - r, r * 2), false, color)


func _draw_lake() -> void:
	# Expanded layouts can extend beyond both edges of the original lake.
	var tile := LAKE * _scale
	var start := (-_origin / tile).floor()
	var end := ((size - _origin) / tile).ceil()
	for x in range(int(start.x), int(end.x)):
		for y in range(int(start.y), int(end.y)):
			var flip := Vector2(posmod(x, 2), posmod(y, 2))
			var pos := _origin + (Vector2(x,y) + flip) * tile
			draw_set_transform(pos, 0, (Vector2.ONE - flip * 2) * _scale)
			Art.abyss(self)
	_world()
	for i in 125:
		var a := sin(i * 2.3 + _time * 1.7)
		if a > 0.35:
			var p := Vector2((i * 719) % 1680 + sin(i + _time) * 3, (i * 137) % 1120)
			draw_rect(Rect2(p.round(), Vector2((i % 11 + 4) * a, 1)), Color(0.61, 0.85, 1, (a - 0.35) * 0.3))
	for p in [Vector2(687, 673), Vector2(1248, 496), Vector2(825, 825), Vector2(379, 490)]:
		for i in 8:
			var phase := i * 12.8 + _time
			var v: Vector2 = p + Vector2(sin(phase) * 27, cos(phase * 1.3) * 22 - 16)
			draw_rect(Rect2(v.round(), Vector2(2, 1)), Color(0.45, 0.85, 1, 0.38 + 0.35 * sin(phase)))


func _draw_masonry() -> void:
	for i in _used:
		var half: Vector2 = _day.map[i].half
		_light(_points[i] + Vector2(0, 65), half.x + half.y + 42, Color("#020411e8"), 0.54)
	for i in _used:
		if i in _expansions:
			_expansions[i].base(self, _points[i])
		else:
			Art.terrain(self, _points[i], "towers", _rooms[i], i % 3)
	for i in _used:
		if i not in _expansions:
			Art.terrain(self, _points[i], "floors", _rooms[i], i % 3)
	if _ui.mode == "plan":
		_draw_hover()
	for i in _used:
		if _doors[i] & SE and G.key(i,i+1) not in _bridges:
			Art.bridge(self, _points[i], 0, _rooms[i], _rooms[i+1])
		if _doors[i] & SW and G.key(i,i+5) not in _bridges:
			Art.bridge(self, _points[i], 14 if i < 5 else 8, _rooms[i], _rooms[i+5])
	for bridge in _bridges.values():
		draw_mesh(bridge, null)
	for i in _used:
		if i in _expansions:
			_expansions[i].walls(self, _points[i], _doors[i])
			continue
		var kind := _rooms[i]
		var level: int = _state.levels.get(kind, 1)
		var tier := 2 if level >= 6 else (1 if level >= 3 else 0)
		Art.terrain(self, _points[i], "walls", kind, _doors[i])
		Art.terrain(self, _points[i], "interiors", kind, tier * 3 + i % 3)
	for item in _lights:
		_draw_fire(item[0], item[1], item[2] + _time * 7.5)


func _draw_fire(p: Vector2, hue: Color, k: float) -> void:
	var center := p - Vector2(0, 5)
	_light(center, 45 + sin(k) * 4, Color(hue, 0.33))
	_light(center, 19 + 2 * cos(k), Color(hue.lightened(0.15), 0.56))
	var base := hue.darkened(0.14)
	var mid := hue.lightened(0.36)
	for j in range(-4, 5):
		var height := roundi((5 - absi(j)) * (2.1 + 0.84 * cos(floorf(k * 1.6) + j)))
		draw_rect(Rect2(p + Vector2(j, -height), Vector2(1, height + 1)), base)
		draw_rect(Rect2(p + Vector2(j, -roundi(height * 0.68)), Vector2(1, roundi(height * 0.68))), mid)
	draw_rect(Rect2(p + Vector2(-1, -6), Vector2(3, 6)), Color("#fff9c1"))
	for j in 3:
		var t := fmod(k * 0.1 + j * 0.27, 1.0)
		var pos := p + Vector2(4 * sin(j + t * 9), -6 - t * 17)
		draw_rect(Rect2(pos.round(), Vector2(1, 2)), mid)


func _outline(i: int, margin: float, fill: Color, edge: Color, dashed := false) -> void:
	var p := _points[i]
	var half: Vector2 = _day.map[i].half if i in _used else Vector2(59,59)
	half += Vector2.ONE * margin
	var x := _project(half.x, 0)
	var y := _project(0, half.y)
	var points := PackedVector2Array([p-x+y, p-x-y, p+x-y, p+x+y])
	draw_colored_polygon(points, fill)
	if dashed:
		for side in 4:
			draw_dashed_line(points[side], points[(side+1)%4], edge, 2.4, 7)
	else:
		points.append(points[0])
		draw_polyline(points, edge, clampf(2.8 / _scale, 1.3, 3.0))


func _fits(i: int) -> bool:
	var c: Dictionary = _state.cells[i]
	if _ui.selected in G.FOES:
		return _day.map[i].mobs.size() < G.capacity(_state, c)
	return G.room_fits(_state, c, _ui.selected)


func _draw_hover() -> void:
	for i in [_ui.src, _ui.hover]:
		if i < 0 or i not in _used:
			continue
		var color := CORAL if _ui.tool in ["erase", "take"] else Color("#aff3ff")
		if _ui.tool == "card" and not _fits(i):
			color = CORAL
		if i == _ui.src:
			color = AMBER
		_outline(i, -7, Color(color, 0.16), color)


func _draw_ground_hints() -> void:
	if _grid_visible():
		for i in 20:
			var p := _points[i]
			if i not in _used:
				_outline(i, 0, Color("#132940b0"), Color("#75b5d6aa"), true)
				var color := Color("#88c4e38a")
				draw_rect(Rect2(p - Vector2(10, 1), Vector2(20, 3)), color)
				draw_rect(Rect2(p - Vector2(1, 8), Vector2(3, 17)), color)
			elif _ui.tool == "card" and not G.gate(_state.cells[i]):
				var edge := AMBER if _state.cells[i].room else MINT
				if not _fits(i):
					edge = CORAL
				elif _ui.selected in G.FOES:
					edge = MINT
				_outline(i, -4, Color(edge, 0.10), Color(edge, 0.67))
	elif _ui.tool == "decor":
		for i in _used:
			if G.editable(_state.cells[i]):
				_outline(i, -4, Color(MINT, 0.07), MINT)
	elif _ui.tool == "upgrade":
		for i in _used:
			var c: Dictionary = _state.cells[i]
			var color := Color("#aac4df")
			var available := false
			for kind in [c.room] + G.foes(c):
				var cost := G.cost(_state, kind)
				if cost > 0:
					available = true
					if cost <= _state.gold:
						color = AMBER
			if available:
				_outline(i, -4, Color(color, 0.12), Color(color, 0.68 + 0.20 * sin(_time * 4)))
	if _ui.path >= 0 and _ui.path < _day.team.size():
		var h: Dictionary = _day.team[_ui.path]
		_draw_path(h.path, h.color, 5)
	if not _ui.trail.is_empty():
		_draw_path(_ui.trail, CORAL if _ui.tool == "erase" else MINT, 7)


func _draw_path(ids: Array, color: Color, width: float) -> void:
	if ids.size() < 2:
		return
	var points := PackedVector2Array()
	for i in ids:
		points.append(_points[i] + Vector2(0, 2))
	draw_polyline(points, Color("#0c1028bc"), width + 4)
	draw_polyline(points, color, width)
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var p := a.lerp(b, 0.39 + fmod(0.7 * _time, 1.0) * 0.22)
		var u := a.direction_to(b)
		var v := u.orthogonal()
		draw_colored_polygon(PackedVector2Array([p - 6*u - 7*v, p + 8*u, p - 6*u + 7*v]), Color("#fff4d5"))


func _draw_selection() -> void:
	for i in _used:
		var c: Dictionary = _state.cells[i]
		if not G.gate(c):
			if c.room:
				_level_pin(_points[i] + _room_pin(c), c.room, ROOMS)
			for m in _day.map[i].mobs:
				_level_pin(_points[i] + _mob_pin(m), m.kind, FOES, _show_stack(i))
	var selection := [_ui.src]
	if _ui.hover != _ui.src:
		selection.append(_ui.hover)
	for i in selection:
		if i < 0 or (not _grid_visible() and i not in _used):
			continue
		var p := _points[i]
		var color := CORAL if _ui.tool in ["erase", "take"] else Color("#d1faff")
		if i == _ui.src:
			color = AMBER
		if i not in _used:
			_outline(i, 1, Color(color, 0.12), color)
		if i == _ui.hover and _ui.tool == "card" and not G.gate(_state.cells[i]):
			if _ui.selected in G.FOES:
				var count: int = _day.map[i].mobs.size()
				if _fits(i):
					var preview := Vector2(21 if count == 0 else 0, 24 if _state.cells[i].room else 10)
					if count == 1:
						preview.x = -36 if _day.map[i].mobs[0].guard.pos.x > 0 else 36
					elif count >= 3:
						# The first three guards patrol the front. Show reinforcements behind them.
						var cell: Dictionary = _day.map[i]
						var arc: Vector2 = Guard.PATROL_ARCS[-1 if count == 3 else count]
						preview = Motion.inside(cell, arc * Motion.spread(cell))
					Art.foe(self, p + preview, _ui.selected, _time, "idle", 0.0, FOE_SCALE, 0.75)
			elif _fits(i):
				var v: Vector3 = _fixture(_ui.selected, _state.cells[i].foe != "")
				Art.room(self, p + Vector2(v.x,v.y), _ui.selected, _time, 0.0, v.z, 0.75)


func _level_pin(p: Vector2, kind: String, color: Color, show_base := false) -> void:
	var level: int = _state.levels[kind]
	if level == 1 and _ui.tool != "upgrade" and not show_base:
		return
	# Keep small labels legible at the farthest zoom.
	var pos := (_origin + p * _scale).round()
	draw_set_transform(Vector2.ZERO)
	var width := clampf(roundf(10 * _scale), 10, 14)
	var box := Rect2(pos - Vector2.ONE * width, Vector2.ONE * width * 2)
	draw_rect(box.grow(2), INK)
	draw_rect(box, color)
	draw_rect(box.grow(-2), Color("#172538"))
	_text_centered(pos, str(level), color, roundi(width * 1.55))
	_world()


func _fixture(kind: String, guarded: bool) -> Vector3:
	return Motion.fixture(kind, guarded)


func _ambience(i: int, center: Vector2) -> void:
	var kind := _rooms[i]
	var t := _time + i * 1.37
	match kind:
		"shop", "forge":
			# Same mirrored corners as the cauldron and the quench bucket.
			var side := -1 if i % 3 == 1 else 1
			if kind == "forge":
				side *= -1
			var inset := 20 if i % 3 == 2 else 17
			var half: Vector2 = _day.map[i].half - Vector2.ONE * inset
			var bowl := center + _project(half.x * side, -half.y * side, 14)
			var color := Color("#ffad54") if kind == "forge" else Color(["#65ffb8","#ff90ac","#cda1ff"][i % 3])
			_light(bowl, 17 + sin(t * 3) * 3, Color(color, 0.23))
			for j in 5:
				var age := fposmod(t * 0.54 + j * 0.2, 1)
				var pos := bowl + Vector2(6 * sin(j * 7 + age * 5), -26 * age)
				if kind == "shop":
					draw_circle(pos.round(), 1.1 + age, Color(color, 1 - age), false, 1)
				else:
					draw_rect(Rect2(pos.round(), Vector2(2,3)), Color(color, 1 - age))
		"slime", "spring":
			var slime := kind == "slime"
			var hue := MINT if slime else Color("#88eaff")
			for j in 3:
				var age := fposmod(t * 0.57 + j * 0.34, 1)
				var ripple := Vector2(cos(j * 2.1) * 39, sin(j * 2.1) * 20) - Vector2(0,3)
				if slime:
					ripple = Vector2(-8 + 13 * cos(j * 2.1), -6 + 8 * sin(j * 2.1))
				var radius := 2.0 + 8.0 * age
				_ellipse(center + ripple, Vector2(radius, radius * 0.45), Color(hue, 0.85 * (1 - age)), 1.2)
		"imp", "wolf", "bat", "shrine":
			var snow := kind == "wolf"
			var hue: Color = LANTERNS[kind].lightened(0.34)
			for j in 12:
				var age := fposmod(t * (0.48 if kind == "imp" else 0.24) + j * 0.37, 1)
				var x := 49 * cos(j * 8.4) + 5 * sin(t + j)
				var y := 10 * sin(j * 7) + (age - 0.85 if snow else -age) * 51
				draw_rect(Rect2((center + Vector2(x,y)).round(), Vector2(2,2)), Color(hue, sin(age * PI) * 0.86))


func _draw_room(i: int) -> void:
	var cell: Dictionary = _day.map[i]
	var p := _points[i]
	if cell.has("pads"):
		var sealed: bool = _day.expedition.seals.has(i)
		for j in 2:
			var pad: Vector2 = p+cell.pads[j]
			var on: bool = sealed or _day.team.any(func(h): return h.at==i and h.phase=="shrine" and h.station_id==j)
			var hue := MINT if on else AMBER
			_light(pad,32,Color(hue,0.6 if on else 0.23),0.6)
			Traps.Plates.draw(self,pad,"plate",0,0.63,_time,1.0 if on else 0.0,1)
			_ellipse(pad,Vector2(18,9),Color(hue,0.93),1.5)
			if on: draw_line(pad,p,Color(MINT,0.65),1.8)
	if cell.room != "trap":
		var moved: bool = cell.get("layout", {}).has("fixture") and cell.room in ["spring", "shrine"]
		_ambience(i, p + G.Layout.xy(cell.layout.fixture) if moved else p)
	for spike in cell.spikes:
		var site: Vector2 = p + spike.pos
		if spike.has("waiting") and _ui.mode == "play":
			draw_set_transform(_origin + p * _scale, 0, Vector2.ONE * _scale)
			GateZone.draw(self, spike.zone, _scale)
			_world()
		if not spike.disarmed:
			var hue: Color = Traps.HUES[spike.get("effect", "spike")]
			_light(site, 39 if spike.primary else 32, Color(hue, 0.2 + spike.p * 0.62), 0.65)
		# During an outbound walk the hero's destination is already the next
		# room. Keep the tool anchored to the actual plate until work ends.
		if spike.worker >= 0:
			_work_sites[spike.worker] = site
		elif spike.known and not spike.disarmed and _ui.mode == "play":
			Traps.bypass(self, p, spike, _day.team, i, _day.time)
		Traps.plate(self, site, spike, Motion.anchor(cell).z if spike.primary else 0.62, _time)
	for cloud in cell.clouds:
		_draw_cloud(i, cloud)
	if cell.room == "trap":
		return
	if cell.room:
		var v := Motion.anchor(cell)
		var pos := p + Vector2(v.x, v.y)
		if not cell.has("layout"):
			Art.room(self, pos, cell.room, _time, cell.p, v.z)
		if cell.room in ["exit", "chest"] and not cell.open:
			var hue := AMBER if cell.room == "chest" else Color("#6dfcfa")
			for j in 10:
				var q := pos + Vector2(31 * sin(j * 2.33 + _time * 0.2), 6 - fmod(j * 9 + _time * 14, 39))
				draw_rect(Rect2(q.round(), Vector2(2, 2)), Color(hue, 0.5 + 0.46 * sin(_time * 3 + j)))
	elif cell.cleared:
		for j in 10:
			var q := p + Vector2(19 + sin(j * 7.1) * 19, 12 + cos(j * 2.0) * 8)
			draw_rect(Rect2(q.round(), Vector2(4, 2)), Color("#b6d6da70"))


func _draw_cloud(i: int, cloud: Dictionary) -> void:
	# Recompute the occlusion polygon only when a gate changes the room.
	var c: Dictionary = _day.map[i]
	var key := [i, cloud.pos, cloud.radius]
	var walls: int = c.walls.hash()
	if key not in _cloud_regions or _cloud_regions[key].walls != walls:
		var outline := Maze.sight(c, cloud.pos, cloud.radius)
		for j in outline.size():
			outline[j] += _points[i]
		_cloud_regions[key] = {"walls":walls, "outline":outline}
	WireArt.cloud(self, _cloud_regions[key].outline, _points[i] + cloud.pos, cloud.timer, _day.time)


func _hero_position(h: Dictionary) -> Vector2:
	if h.has("fall_pos"):
		return _points[h.from].lerp(_points[h.at], h.fall_fraction) + h.fall_pos
	var dest := _points[h.at]
	var offset: Vector2 = h.local_pos
	var p: float = h.p
	if h.phase == "walk" and h.detour:
		if p <= h.out_end:
			return _points[h.from] + h.local_pos
		if p >= h.in_start:
			return dest + h.local_pos
		var fraction: float = (p - h.out_end) / (h.in_start - h.out_end)
		return (_points[h.from] + h.leave).lerp(dest + h.enter, fraction)
	if h.phase == "walk":
		# Reach each doorway before ascending, even when the two rooms differ in size.
		var prev: Dictionary = _day.map[h.from]
		var src := _points[h.from]
		var rise := float(HEIGHTS[floori(h.at / 5.0)] - HEIGHTS[floori(h.from / 5.0)])
		var axis := 0 if absi(h.from - h.at) == 1 else 1
		var a: float = prev.half[axis]
		var b: float = _day.map[h.at].half[axis]
		var span := absf(dest.x - src.x)
		var stair := clampf((p * span - a) / (span - a - b), 0, 1)
		var begin := maxf(0, 1 - p * span / (a-6))
		var finish := maxf(0, 1 - (1-p) * span / (b-6))
		# Fan out across the 32-unit bridge deck, then converge on the
		# distinct arrival points. Never delay another hero's progress.
		var lane := clampf(h.lane * 12, -14, 14) * signf(dest.x - src.x)
		var side := Vector2(-1, 0.5 if axis == 0 else -0.5)
		dest = src.lerp(dest, p)
		offset = h.depart * begin + h.arrival * finish + side * lane * (1 - begin - finish)
		offset.y += rise * (p - stair)
		if prev.room and prev.room != "trap":
			offset.y += sin(PI * begin) * (17 if h.depart.x * (dest.x - src.x) < 0 else 7)
	return dest + offset + Vector2(h.offset * h.facing * 1.34, h.lift * 0.68)


func _draw_actors() -> void:
	var order := []
	var feet := PackedVector2Array()
	var maze_rooms := []
	_gauges.clear()
	for i in _used:
		var c: Dictionary = _day.map[i]
		if c.base_walls:
			maze_rooms.append(i)
		for gate in c.gates:
			WireArt.queue_gate(order, _points[i] + gate.a, _points[i] + gate.b, gate.p,
					gate.timer / G.Day.Wires.GATE_TIME)
		for bow in c.bows:
			var mount: Vector2 = _points[i] + bow.pos
			if bow.worker >= 0:
				_work_sites[bow.worker] = mount - WireArt.HEIGHT
			# A brick course extends beyond its grid node into the next.
			# Keep both bow limbs visible on an uninterrupted run of wall.
			order.append([mount.y + Maze.STEP * 0.5 + 1, "bow_off" if bow.disarmed else "bow", mount, _points[i] + bow.aim, bow.p])
		for arrow in c.arrows:
			var point: Vector2 = _points[i] + arrow.pos
			order.append([point.y + 1, "arrow", point, arrow.dir, 0])
		if c.has("layout") and c.room and c.room != "trap":
			var v := Motion.anchor(c)
			var pos := _points[i] + Vector2(v.x, v.y)
			order.append([pos.y, c.room, pos, c.p, v.z])
		for item in c.pieces:
			if item.kind != "trap":
				var pos: Vector2 = _points[i] + item.pos
				order.append([pos.y, item.kind, pos, item.p, 0.8])
		for m in _day.map[i].mobs:
			if not m.cleared:
				var ground := _points[i] + _mob_feet(m)
				order.append([ground.y, m, ground, i])
				if c.walls:
					feet.append(ground)
	for h in _day.team:
		if h.at >= 0 and h.alpha > 0:
			var pos := _hero_position(h)
			if maze_rooms:
				feet.append(pos)
			# Keep a chest, potion or hammer within view while allies cross.
			var bias := 48 if h.phase in HANDOFFS or h.disarming else 4
			order.append([pos.y + bias - h.lift * 0.68, h, pos])
	for i in maze_rooms:
		var cell: Dictionary = _day.map[i]
		for wall in cell.base_walls:
			var a: Vector2 = _points[i] + wall[0]
			var b: Vector2 = _points[i] + wall[1]
			var mid := (a + b) * 0.5
			var opacity := 1.0
			for plate in _day.map[i].spikes:
				if Wall.covers_plate(wall[0], wall[1], plate.pos):
					opacity = 0.34
					break
			for p in feet:
				if absf(mid.x - p.x) < absf(a.x - mid.x) + 14 and mid.y >= p.y and mid.y < p.y + 26:
					opacity = minf(0.48, opacity)
					break
			order.append([mid.y, "wall", a, b, opacity])
	order.sort_custom(func(a, b): return a[0] < b[0])
	for item in order:
		if item.size() == 5:
			if item[1] == "wall":
				Wall.draw(self, item[2], item[3], item[4])
			elif item[1] == "gate":
				draw_texture_rect_region(item[2], item[3], item[4])
			elif item[1] == "bow":
				WireArt.bow(self, item[2], item[3], item[4])
			elif item[1] == "bow_off":
				WireArt.disabled_bow(self, item[2])
			elif item[1] == "arrow":
				WireArt.arrow(self, item[2], item[3])
			elif item[1] in G.Layout.PROPS:
				Props.draw(self, item[2], item[1])
			else:
				Art.room(self, item[2], item[1], _time, item[3], item[4])
		elif item.size() == 4:
			_draw_foe(item[1], item[2], item[3])
		else:
			_draw_hero(item[1], item[2])
	for h in _day.team:
		if h.phase == "combat" and h.pose == "attack" and h.kind in ["ranger", "mage"]:
			_projectile(h)
	if _day.expedition:
		_draw_support()
	for i in _day.wired_rooms:
		for bow in _day.map[i].bows:
			if bow.has("mark"):
				WireArt.reticle(self, _points[i] + bow.mark, bow.p)
	_draw_gauges()


func _draw_support():
	for shot in _day.expedition.shots:
		var p := _points[shot.room]
		var start: Vector2 = p+shot.origin-Vector2(0,20)
		var end: Vector2 = p+shot.target.pos
		var ratio := clampf((_day.time-shot.start-0.32)/0.4,0,1)
		draw_dashed_line(start,end,Color(MINT,0.6),1.2,4)
		if ratio>0: WireArt.arrow(self,start.lerp(end,ratio),(end-start).normalized())
	for h in _day.team:
		if h.done or h.hp<=0 or not h.has("cover_for"): continue
		var mate: Dictionary = _day.team[h.cover_for]
		if not mate.disarming or not mate.get("can_cover",false): continue
		var caster: bool = h.kind=="mage"
		var hue := Color("#deb1ff") if caster else Color("#80edff")
		var target := _hero_position(mate)-Vector2(0,18)
		var start := _hero_position(h)-Vector2(0,24)
		var pulse := fposmod(_time*1.82,1.0)
		draw_line(start,target,Color(hue,0.32),2.0)
		for j in 3:
			var point := start.lerp(target,fposmod(pulse+float(j)/3,1))
			draw_circle(point,1.8,hue)
			_light(point,7,Color(hue,0.75))
		if not caster:
			var flash := maxf(0,1-(_time-mate.get("guard_flash",-1.0))*2.8)
			_light(target,32,Color(hue,0.24+flash*0.5))
			_ellipse(target,Vector2(20,24),Color(hue,0.64+flash*0.35),1.6+flash)


func _ellipse(p: Vector2, radius: Vector2, color: Color, width := -1.0) -> void:
	draw_set_transform(_origin + p * _scale, 0, radius * _scale)
	if width > 0:
		draw_arc(Vector2.ZERO, 1.0, 0.0, TAU, 45, color, width / radius.x, true)
	else:
		draw_circle(Vector2.ZERO, 1.0, color)
	_world()


func _shadow(pos: Vector2, radius: float, alpha := 1.0) -> void:
	_ellipse(pos, Vector2(radius, 4), Color(0.03, 0.04, 0.09, 0.66 * alpha))
	_ellipse(pos, Vector2(radius * 0.62, 3), Color(0.03, 0.04, 0.11, 0.38 * alpha))


func _crowded(room: int) -> bool:
	return _day.team.size() > 2 or _day.map[room].mobs.size() > 1


func _gauge(pos: Vector2, hp: int, maximum: int, color: Color, compact := false) -> void:
	var extent := Vector2(20, 2) if compact else Vector2(28, 3)
	var p := pos.round() - Vector2(extent.x * 0.5, 0)
	draw_rect(Rect2(p, extent).grow(1), INK)
	draw_rect(Rect2(p, extent), Color("#56303b"))
	var w := ceilf(extent.x * hp / maxi(1, maximum))
	draw_rect(Rect2(p, Vector2(w, extent.y)), color)
	draw_rect(Rect2(p, Vector2(w, 1)), Color("#ffffff73"))


func _draw_hero(h: Dictionary, pos: Vector2) -> void:
	var dir = h.facing
	if h.phase == "walk" and not h.disarming and h.get("push_time", 0.0) <= 0 and not h.has("cover_for") and not h.has("shoot_since"):
		var travel := _points[h.at] - _points[h.from]
		if h.detour and not h.walk_dir.is_zero_approx():
			travel = h.walk_dir
		dir = "up" if travel.y < -absf(travel.x) * 0.35 else signf(travel.x)
	var feet := pos - Vector2(0, h.lift * 0.68)
	_shadow(feet, 11, h.alpha)
	if h.hp > 0:
		_ellipse(feet, Vector2(11, 4), Color(h.color, h.alpha), 2.0)
	var stature: float = TOWN_SCALE[h.kind] if _day.expedition else HERO_SCALE
	Art.hero(self, pos, h.kind, _time, h.pose, h.pose_p if h.pose_p >= 0 else h.p, dir, stature, h.alpha)
	if h.hp > 0:
		Traps.status(self, h, feet, _day.time)
	if h.disarming and h.i in _work_sites:
		Traps.pick(self, h, pos, _work_sites[h.i], stature)
	elif h.phase in HANDOFFS:
		var c: Dictionary = _day.map[h.at]
		if h.phase == "extra_chest":
			Exchange.draw(self, h, c, pos, _points[h.at] + c.pieces[h.loot_id].pos, 0.8)
		else:
			var v := Motion.anchor(c)
			Exchange.draw(self, h, c, pos, _points[h.at] + Vector2(v.x, v.y), v.z)
	if h.shield and h.hp > 0:
		var center := pos - Vector2(0, 17)
		_ellipse(center, Vector2(17, 22), Color("#fff390c9"), 1.5)
		for j in 8:
			var angle := _time * 3 + j * PI / 4
			draw_circle(center + Vector2(17 * sin(angle), 22 * cos(angle)), 1.4, Color("#ffe593"))
	var active: bool = _ui.mode == "play" and _day.time >= h.delay and h.hp > 0
	if active and _crowded(h.at):
		# Keep faces clear. In a crowd the team panel shows full health,
		# and a small gauge follows each wounded actor's feet.
		if h.hp < h.max:
			_gauge(feet + Vector2(0, 6), h.hp, h.max, Color(h.color, h.alpha), true)
	elif active:
		var gauge_pos := pos - Vector2(0, 42)
		if h.phase == "combat":
			gauge_pos.x = _points[h.at].x + h.local_pos.x
		_gauges.append([gauge_pos, h.hp, h.max, Color(h.color, h.alpha), h.elite])
	elif h.elite and h.hp > 0:
		_draw_crown(pos - Vector2(0, 40), h.alpha)


func _draw_crown(p: Vector2, alpha: float) -> void:
	var shape := PackedVector2Array()
	for xy in [Vector2(-9,-4), Vector2(-4,0), Vector2(0,-6), Vector2(4,0), Vector2(9,-4), Vector2(7,5), Vector2(-7,5)]:
		shape.append(p + (xy * 0.72).round())
	draw_colored_polygon(shape, Color(AMBER, alpha))
	shape.append(shape[0])
	draw_polyline(shape, Color(INK, alpha), 1.5)
	draw_rect(Rect2(p + Vector2(-1, 0), Vector2(2, 3)), Color(CORAL, alpha))


func _draw_foe(m: Dictionary, ground: Vector2, i: int) -> void:
	var pos := ground
	var pose := "idle"
	var p: float = m.p
	var facing: int = m.guard.dir
	match m.phase:
		"windup":
			pose = "windup"
			if m.target >= 0:
				var target: Vector2 = _points[i] + _day.team[m.target].local_pos
				_ellipse(target, Vector2(15, 6), Color("#ff583665"))
				_ellipse(target, Vector2(15, 6) * maxf(p, 0.05), CORAL, 1.8)
		"leap", "die":
			pose = m.phase
		_:
			if _day.time - m.last < 0.29:
				pose = "hurt"
				p = (_day.time - m.last) / 0.29
				pos.x -= facing * 3 * sin(PI * p)
	_shadow(ground, 14)
	pos.y += m.guard.lift + m.lift
	Art.foe(self, pos, m.kind, _time, pose, p, FOE_SCALE, 0.73 if m.phase == "ambush" else 1.0, facing > 0)
	if m.phase == "ambush":
		# Concealed sentries remain visible to their owner.
		_ellipse(ground, Vector2(14, 6), Color(FOES, 0.76), 1.4)
	elif m.phase == "alert":
		var mark := (pos - Vector2(0, 46 if m.kind == "bat" else 38)).round()
		_light(mark, 23, Color(CORAL, 0.62))
		draw_rect(Rect2(mark - Vector2(4, 11), Vector2(8, 22)), INK)
		draw_rect(Rect2(mark - Vector2(2, 9), Vector2(4, 11)), AMBER)
		draw_rect(Rect2(mark + Vector2(-2, 5), Vector2(4, 4)), AMBER)
	elif m.phase != "patrol" and m.hp > 0:
		if _crowded(i):
			if m.hp < m.max:
				_gauge(ground + Vector2(0, 6), m.hp, m.max, Color("#ff7f71"), true)
		else:
			var anchor := Vector2(_points[i].x + m.guard.pos.x, pos.y - 40)
			_gauges.append([anchor, m.hp, m.max, Color("#ff7f71"), false])


func _projectile(h: Dictionary) -> void:
	if h.target_id < 0 or h.pose_p < 0.15 or h.pose_p >= 0.50:
		return
	var m: Dictionary = _day.map[h.at].mobs[h.target_id]
	if m.hp <= 0 or not Nav.clear(_day.map[h.at], h.local_pos, m.guard.pos):
		return
	var mage: bool = h.kind == "mage"
	var t: float = (h.pose_p - 0.15) / 0.35
	var start := _hero_position(h) + Vector2(19 * h.facing, -31 if mage else -15)
	var end := _points[h.at] + _mob_feet(m) + Vector2(0, m.guard.lift + m.lift - 15)
	var arc := Vector2(0, -8 if mage else -4)
	var tip := start.lerp(end, t) + arc * sin(PI * t)
	var direction := (end - start + arc * PI * cos(PI * t)).normalized()
	var tail := tip - direction * minf(16, start.distance_to(tip))
	_light(tip, 14, Color(h.color, 0.65))
	draw_line(tail, tip, INK, 4)
	draw_line(tail, tip, h.color, 2)
	if mage:
		draw_circle(tip.round(), 5, Color("#9a5ffb"))
		draw_circle(tip.round(), 3, Color("#abf5ff"))
		draw_circle(tip.round(), 1, Color.WHITE)
	else:
		for side in [-1, 1]:
			var wing: Vector2 = tip - direction * 6 + direction.orthogonal() * side * 4
			draw_line(wing, tip, INK, 4)
			draw_line(wing, tip, Color("#deffb8"), 2)


# Resolve collisions in the same coordinate system as the label being placed.
# Each move puts it above a blocker, so this also handles several simultaneous hits.
func _stack_label(rect: Rect2, occupied: Array[Rect2]) -> float:
	var initial := rect.position.y
	while true:
		var y := rect.position.y
		for other in occupied:
			if other.intersects(rect):
				rect.position.y = other.position.y - rect.size.y
		if rect.position.y == y:
			break
	occupied.append(rect)
	return rect.position.y - initial


func _draw_gauges() -> void:
	var occupied: Array[Rect2] = []
	for item in _gauges:
		var pos: Vector2 = item[0]
		var crown := 10 if item[4] else 0
		pos.y += _stack_label(Rect2(pos - Vector2(16, 2 + crown), Vector2(32, 8 + crown)), occupied)
		_gauge(pos, item[1], item[2], item[3])
		if crown:
			_draw_crown(pos - Vector2(0, 9), item[3].a)


func _text_centered(pos: Vector2, value: String, color: Color, pixels: int, outline := 0) -> void:
	var font := get_theme_font("font")
	var top := font.get_ascent(pixels)
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var baseline := (pos + Vector2(-width * 0.5, top - font.get_height(pixels) * 0.5)).round()
	if outline:
		draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, outline, Color(INK, color.a))
	draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func _draw_effects() -> void:
	var occupied: Array[Rect2] = []
	var labels := []
	if _ui.mode == "play":
		_draw_countdowns(occupied)
	Traps.collect_chains(_trap_chains, _day.fx)
	for f in _day.fx:
		var chain: Dictionary = _trap_chains.get(Vector2i(f.at, f.h.i), {}) if f.has("trap") else {}
		var linked: bool = not chain.is_empty() and chain.names.size() > 1 and f.t >= chain.start
		if linked and f.kind == "coin" and f.t < chain.paid:
			continue
		var key := "%d-%s-%f-%d-%s" % [f.h.i, f.kind, f.t, f.mob.get("slot", -1), f.who]
		if key not in _fx_anchors:
			if f.has("anchor"):
				_fx_anchors[key] = _points[f.at] + f.anchor
			elif f.who == "hero":
				_fx_anchors[key] = _hero_position(f.h)
			elif f.who == "foe":
				_fx_anchors[key] = _points[f.at] + _mob_feet(f.mob) + Vector2(0, f.mob.guard.lift + f.mob.lift)
			else:
				var cell: Dictionary = _day.map[f.at]
				var center := Vector2.ZERO
				if f.who == "room" and cell.room:
					var fix := Motion.anchor(cell)
					center = Vector2(fix.x,fix.y)
				_fx_anchors[key] = _points[f.at] + center
		var pos: Vector2 = _fx_anchors[key]
		var p := clampf((_day.time - f.t) / f.duration, 0, 1)
		var crowded := _crowded(f.at)
		match f.kind:
			"coin":
				for j in (5 if crowded else 11):
					var offset := Vector2(sin(j * 12) * 35 * p, -30 - (j % 5 + 3) * 39 * p + 196 * p * p) * 0.72
					if offset.y <= 0:
						_ellipse(pos + offset, Vector2(3, 4), Color("#a15a13"))
						_ellipse(pos + offset - Vector2(0, 1), Vector2(2, 3), Color("#ffdc53"))
			"spike":
				for j in 12:
					var offset := Vector2(sin(j * 7) * 42 * p, -21 + cos(j * 7) * p * 37) * FX_SCALE
					draw_circle(pos + offset, 3 * (1 - p), Color("#ff9158"))
			_:
				var impact := pos - Vector2(0, 5) if crowded else pos
				Art.effect(self, impact, f.kind, p, -f.facing if f.who == "hero" else f.facing, 0.42 if crowded else FX_SCALE)
		if f.text:
			var caption: String = f.text
			var color: Color = f.color
			var title := false
			if linked:
				if f.kind == "coin":
					caption = "+%d 金" % chain.gold
				elif not f.kind:
					if f.t != chain.last or chain.shown:
						continue
					chain.shown = true
					title = true
					color = Traps.AMBER
					var label: String = chain.get("link", "%d 连锁" % chain.names.size())
					caption = label + "   " + " → ".join(chain.names.slice(-4))
			var text_pos := pos + Vector2(0, -60 if f.who == "hero" else -52)
			if title:
				text_pos = _points[f.at] + chain.anchor + Vector2(0, -83)
			elif crowded:
				text_pos.y = minf(text_pos.y, _points[f.at].y - 62)
			if f.who == "room" and not title:
				text_pos.x += maxf(31, 43 / _scale)
			elif f.kind == "coin":
				text_pos.x += f.facing * maxf(22, 31 / _scale)
			elif f.kind in ["heal", "buff"]:
				text_pos.x -= maxf(9, 14 / _scale)
			text_pos.y -= p * 23
			if f.get("cover", false):
				# Place the callout on the outside of the firing lane.
				text_pos = pos + Vector2(0, 28 + p * 12 if f.anchor.y > 0 else -50 - p * 12)
			var pixels := clampi(roundi(_scale * (15 if f.who == "room" else 16)), 15, 24 if title else 29)
			var at := _origin + text_pos * _scale
			var extent := Vector2(get_theme_font("font").get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 8, pixels * 1.25)
			if title:
				at.x = clampf(at.x, 225 + extent.x * 0.5, size.x - extent.x * 0.5)
			at.y += _stack_label(Rect2(at - extent * 0.5, extent), occupied)
			at.y = maxf(at.y, pixels * 0.65)
			labels.append([at, caption, Color(color, minf(1, (1 - p) * 4)), pixels])
	if labels:
		draw_set_transform(Vector2.ZERO)
		for label in labels:
			_text_centered(label[0], label[1], label[2], label[3], 5)
		_world()


func _draw_countdowns(occupied: Array[Rect2]) -> void:
	draw_set_transform(Vector2.ZERO)
	for i in _day.wired_rooms:
		for plate in _day.map[i].spikes:
			if not plate.has("next_in") and not plate.has("waiting"):
				continue
			var at: Vector2 = _origin + (_points[i] + plate.pos) * _scale
			var pos := (at + Vector2(0, maxf(36, 49 * _scale))).round()
			var waiting: bool = plate.has("waiting")
			var limited: bool = waiting and plate.waiting.has("remaining")
			var extent := Vector2(98 if limited else (68 if waiting else 53), 15)
			var rect := Rect2(pos - extent, extent * 2)
			if not Rect2(Vector2.ZERO, size).intersects(rect):
				continue
			rect.position.y += _stack_label(rect, occupied)
			var tint := Color("#8bdbff")
			var caption: String
			if waiting:
				var status := "等全队" if plate.condition is String else "等勇者"
				var wait: Dictionary = plate.waiting
				caption = "%s   %d / %d" % [status, wait.inside, wait.needed]
				if wait.blocked and wait.ready:
					caption = "已超时 · 门下有人" if wait.timed_out else "人已齐 · 门下有人"
					tint = AMBER
				elif limited:
					caption += "  ·  %.1f 秒" % (ceilf(wait.remaining * 10 - 0.00001) * 0.1)
					if wait.remaining <= 1.0:
						tint = AMBER
			else:
				tint = {"gate":tint, "gas":Color("#a6ea83"), "bow":AMBER}[plate.next_kind]
				caption = "%s  %.1f 秒" % [G.Day.Wires.NAMES[plate.next_kind], ceilf(plate.next_in * 10 - 0.00001) * 0.1]
			draw_rect(rect, Color("#0b1022eb"))
			draw_rect(rect, tint, false, 1.5)
			_text_centered(rect.get_center(), caption, tint, 16)
	_world()
