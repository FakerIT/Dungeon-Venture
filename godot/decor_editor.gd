extends Control
## Each editing session has an isolated, undoable draft. Apply commits one
## campaign operation, including the hand cards used for extra chests/spikes.
const G = preload("res://game.gd")
const Layout = preload("res://layout.gd")
const UI = preload("res://ui.gd")
const Art = preload("res://art/sprites.gd")
const Props = preload("res://art/props.gd")
const Motion = preload("res://room_motion.gd")
const Guard = preload("res://guard.gd")
const Nav = preload("res://room_nav.gd")
const Expanded = preload("res://art/expanded.gd")
const Wall = preload("res://art/maze_wall.gd")
const Brush = preload("res://wall_brush.gd")
const Clash = preload("res://skirmish.gd")
const Types = preload("res://trap_types.gd")
const Traps = preload("res://art/trap_signals.gd")
const Palette = preload("res://trap_palette.gd")
const WireBrush = preload("res://wire_brush.gd")
const WireTiming = preload("res://wire_timing.gd")
const INFO := {
	"crate":"阻挡通行", "pillar":"阻挡通行", "barrel":"阻挡通行",
	"chest":"战后开箱", "trap":"五选一",
}
var game
var index: int
var draft: Dictionary
var edits := []
var room: Dictionary
var tiles: Expanded
var doors: int
var entries := {}
var route := PackedVector2Array()
var show_route := true
var selected := ""
var placing := false
var held := {}
var hover := ""
var ghost := Vector2.INF
var error := ""
var age := 0.0

var stage: Control
var fixtures: VBoxContainer
var bank: VBoxContainer
var tray: HBoxContainer
var status: Label
var counter: Label
var remove_button: Button
var undo_button: Button
var reset_button: Button
var route_button: Button
var apply_button: Button
var buttons := {}
var zoom := 1.0
var origin := Vector2.ZERO
var brush := Brush.new()
var sight_origin := Vector2.INF
var sight := PackedVector2Array()
var route_note: Label
var plate_positions := PackedVector2Array()
var palette := Palette.new()
var trap_buttons: Dictionary
var wire := WireBrush.new()
var side_list: VBoxContainer
var timing: WireTiming
var link_buttons: Dictionary
var rotate_button: Button
var trap_effect := "spike"
var trap_dir := 0
var launches := {}


func _init(host):
	game = host
	host.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hide()
	set_process(false)


func open(i: int):
	if game.u.mode != "plan" or not G.editable(game.s.cells[i]):
		return
	game.flash("")
	index = i
	draft = game.s.duplicate(true)
	edits.clear()
	doors = game.board._doors[i]
	tiles = game.board._expansions.get(i)
	selected = ""
	hover = ""
	held.clear()
	age = 0
	show()
	set_process(true)
	_build()
	_sync()


func close(apply := false):
	timing.stop()
	hide()
	set_process(false)
	held.clear()
	entries.clear()
	buttons.clear()
	launches.clear()
	tiles = null
	brush.clear()
	wire.clear()
	UI.remove_children(self)
	if apply and draft != game.s:
		var before: Dictionary = game.s
		game.s = draft
		game.commit(before, "房内布置已保存")
	else:
		game.cancel()
	if apply:
		game.board.focus(index)
		game.hud.refresh()
	draft = {}
	room = {}
	edits.clear()


func _build():
	var background := UI.panel(self, UI.box(UI.BASE))
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := UI.col(background, 0)
	var head := UI.row(UI.panel(stack, UI.box(UI.BASE, UI.CLEAR, 0, 22, 13)), 14)
	var c: Dictionary = draft.cells[index]
	var kind: String = c.room if c.room else c.foe
	UI.art(head, Art.portrait(kind), 48)
	UI.label(head, G.label(kind) + ("巢穴" if not c.room else "") + "  ·  房内布置", 26, UI.GOLD, true)
	UI.label(head, "Lv.%d" % draft.levels[kind], 18, UI.MINT, true)
	if game.rehearsal:
		UI.label(head, "试玩中  ·  不保存进度", 16, UI.DIM)
	UI.space(head)
	undo_button = UI.btn(head, "撤销", undo, 96, 44, "quiet")
	undo_button.icon = UI.glyph("undo", UI.DIM)
	reset_button = UI.btn(head, "恢复默认", reset, 114, 44, "quiet")
	UI.btn(head, "取消", close, 90, 44)
	apply_button = UI.btn(head, "完成布置", close.bind(true), 166, 46, "gold", 20)
	UI.rule(stack, UI.EDGE)
	var middle := UI.row(stack, 0)
	middle.size_flags_vertical = UI.GROW
	stage = Control.new()
	stage.clip_contents = true
	stage.size_flags_horizontal = UI.GROW
	middle.add_child(stage)
	stage.draw.connect(_draw_floor)
	stage.gui_input.connect(_floor_input)
	stage.mouse_exited.connect(_leave)
	stage.resized.connect(_measure)
	brush.setup(stage, _choose_wall)
	UI.rule(middle, UI.EDGE)
	var side := UI.panel(middle, UI.box(Color("#111e33"), UI.CLEAR, 0, 18, 18))
	side.custom_minimum_size.x = 322
	side_list = UI.col(side, 10)
	timing = WireTiming.new(self)
	side.add_child(timing)
	fixtures = UI.col(side_list, 10)
	UI.label(fixtures, "设施与守卫", 20, UI.LIGHT, true)
	bank = UI.col(fixtures, 6)
	palette = Palette.new()
	palette.setup(side_list, _change_effect, _orient, _turn, _restore_selection, _wire_mode, _unlink, timing.open)
	trap_buttons = palette.buttons
	link_buttons = palette.link_buttons
	rotate_button = palette.rotate
	UI.space(side_list).size_flags_vertical = UI.GROW
	route_note = UI.label(side_list, "", 16, UI.MINT, true, UI.CENTER)
	route_note.tooltip_text = "试走线按尚未发现陷阱估算。陷阱暴露后勇者会尝试绕行，盗贼还会靠近拆除。"
	remove_button = UI.btn(side_list, "收回选中物件", remove_selected, 0, 44, "danger", 17)
	route_button = UI.btn(side_list, "", toggle_route, 0, 44, "mint", 17)
	route_button.tooltip_text = "用同一套寻路规则演示穿过房间的路线。实战时会根据目标重新寻路。"
	UI.rule(stack, UI.EDGE)
	var bottom := UI.col(UI.panel(stack, UI.box(UI.BASE, UI.CLEAR, 0, 22, 16)), 12)
	var title := UI.row(bottom, 20)
	counter = UI.label(title, "", 18, UI.GOLD, true)
	status = UI.fit(UI.label(title, "", 17, UI.TEXT))
	tray = UI.row(bottom, 12)


func _measure():
	var half: Vector2 = game.day.map[index].half
	var width := half.x + half.y
	zoom = minf((stage.size.x - 70) / (width * 2 + 42), (stage.size.y - 38) / (width + 87))
	origin = (stage.size * 0.5 + Vector2(0, 8) * zoom).round()


func _process(dt):
	age += dt
	stage.queue_redraw()


func _sync():
	timing.stop()
	held.clear()
	placing = false
	ghost = Vector2.INF
	error = ""
	hover = ""
	entries.clear()
	var cell: Dictionary = draft.cells[index]
	room = cell.duplicate(true)
	room.half = game.day.map[index].half
	room.growth = game.day.map[index].growth
	var guards := G.foes(cell)
	Layout.prepare(room, guards.size())
	brush.sync(room)
	sight_origin = Vector2.INF
	sight.clear()
	plate_positions.clear()
	if room.room:
		var v := Motion.anchor(room)
		entries.fixture = {"pos":Vector2(v.x, v.y), "kind":room.room, "size":v.z}
		if room.room == "trap":
			entries.fixture.effect = room.get("layout", {}).get("effect", "spike")
			entries.fixture.dir = room.get("layout", {}).get("dir", 0)
			entries.fixture.links = cell.get("layout", {}).get("links", [])
			entries.fixture.condition = cell.get("layout", {}).get("condition")
			entries.fixture.timeout = cell.get("layout", {}).get("timeout", 0)
	for j in room.pieces.size():
		var part: Dictionary = room.pieces[j]
		var item := {"kind":part.kind, "pos":part.pos, "size":0.62 if part.kind == "trap" else 0.8}
		if part.kind == "trap":
			item.effect = part.effect
			item.dir = part.dir
			item.links = part.get("links", [])
			item.condition = part.get("condition")
			item.timeout = part.get("timeout", 0)
		entries["item:%d" % j] = item
	for j in guards.size():
		var guard := Guard.new(room, index, guards[j], j, guards.size())
		entries["guard:%d" % j] = {"kind":guards[j], "pos":guard.pos, "size":0.72}
	for e in entries.values():
		if e.kind == "trap":
			plate_positions.append(e.pos)
	if selected not in entries and not _walls():
		selected = ""
	wire.sync(room, entries)
	_preview_route()
	_rebuild_buttons(guards)
	_refresh()


func _preview_route():
	var half: Vector2 = room.half
	var a := Vector2(half.x, half.x * 0.5)
	var b := Vector2(-half.y, half.y * 0.5)
	var points := [-a, -b, b, a]
	var ends := []
	# Prefer a real inbound/outbound pair on the first visiting hero's path.
	for h in game.day.team:
		var at: int = h.path.find(index)
		if at > 0 and at + 1 < h.path.size():
			for i in [at - 1, at + 1]:
				ends.append(points[[-1, -5, 5, 1].find(h.path[i] - index)])
			break
	for j in [0, 3, 1, 2]:
		if ends.size() >= 2:
			break
		if doors & (1 << j):
			ends.append(points[j])
	if ends.is_empty():
		ends.append(-a)
	if ends.size() == 1:
		ends.append(-ends.front())
	route = Nav.path(room, ends[0], ends[1])


func _slot(parent: Control, key: String, kind: String, nameplate: String, sub: String, tint: Color, big := false) -> Button:
	var b := UI.btn(parent, "", Callable(), 0, 84 if big else 53)
	b.size_flags_horizontal = UI.GROW
	var row := UI.contents(b, 10)
	var texture := Props.icon(kind) if kind in Layout.PROPS else Art.portrait(kind)
	if key == "fixture" and kind == "trap":
		texture = Traps.icon(entries.fixture.effect, entries.fixture.dir)
	UI.art(row, texture, 60 if big else 42)
	if big:
		var lines := UI.col(row, 3, true)
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.label(lines, nameplate, 19, UI.LIGHT, true)
		UI.label(lines, sub, 16, tint)
	else:
		UI.fit(UI.label(row, nameplate, 17, UI.LIGHT, true))
		UI.label(row, sub, 15, tint)
	b.gui_input.connect(_button_input.bind(key, b))
	buttons[key] = b
	return b


func _rebuild_buttons(guards: Array):
	UI.remove_children(bank)
	UI.remove_children(tray)
	buttons.clear()
	if room.room:
		var nameplate: String = {"shop":"药铺柜台", "chest":"宝箱"}.get(room.room, G.label(room.room))
		if room.room == "trap":
			nameplate = Types.NAMES[entries.fixture.effect]
		_slot(bank, "fixture", room.room, nameplate, "切换类型" if room.room == "trap" else "主设施", UI.GOLD)
	for j in guards.size():
		var fixed: bool = room.posts[j] != null
		var duty := "拐角伏击" if room.walls else "定点巡逻"
		_slot(bank, "guard:%d" % j, guards[j], "%d  %s" % [j + 1, G.label(guards[j])],
				duty if fixed else "自由巡逻", UI.MINT if fixed else UI.DIM)
	if not guards:
		UI.para(bank, "先在地图上放入怪物牌，再来这里指定巡逻位置。", 16)
	if not plate_positions.is_empty() and guards.size() < 6:
		UI.para(bank, "点选地面的陷阱，可切换类型或调整推板方向。", 16, UI.SKY)
	for kind in Layout.PROPS + Layout.CARDS:
		var card: bool = kind in Layout.CARDS
		var note: String = INFO[kind] + ("  ·  手牌 ×%d" % draft.stock[kind] if card else "  ·  免费")
		var b := _slot(tray, kind, kind, Layout.NAMES[kind], note, UI.GOLD if card else UI.MINT, true)
		if kind == "trap":
			b.tooltip_text = "消耗 1 张陷阱牌，可切换地刺、冰冻、毒雾、推板或压力板。"
		b.disabled = room.pieces.size() >= Layout.LIMIT or card and not draft.stock[kind]
		if b.disabled:
			b.modulate = Color("#8490a5")
			b.tooltip_text = "先收回一件物品" if room.pieces.size() >= Layout.LIMIT else "需要一张%s牌，收回时返还" % G.label(kind)
	undo_button.disabled = edits.is_empty()
	reset_button.disabled = not room.has("layout")
	counter.text = "加放物件   %d / %d" % [room.pieces.size(), Layout.LIMIT]


func _refresh():
	brush.refresh(selected)
	var existing: bool = selected in entries and entries[selected].kind == "trap"
	if existing:
		trap_effect = entries[selected].effect
		trap_dir = entries[selected].dir
	if not existing or trap_effect != "plate":
		wire.clear()
	if existing or selected == "trap":
		var level: int = draft.levels.trap
		var links: Array = entries[selected].links if existing else []
		var entry: Dictionary = entries.get(selected, {})
		palette.refresh(trap_effect, trap_dir, level, G.stats("trap", level).atk, existing, links, wire.mode, not wire.gas.is_empty(), entry.get("condition"), entry.get("timeout", 0))
	else:
		palette.panel.hide()
	if timing.visible:
		timing.refresh(entries[selected].links if existing and trap_effect == "plate" else [])
	fixtures.visible = not palette.panel.visible
	for key in buttons:
		var active: bool = key == selected
		var style := UI.box(Color("#254250") if active else UI.PANEL, UI.GOLD if active else UI.EDGE, 6)
		buttons[key].add_theme_stylebox_override("normal", style)
		buttons[key].add_theme_stylebox_override("hover", UI.box(Color("#243750"), UI.MINT, 6))
	var post := selected.begins_with("guard:")
	remove_button.text = "恢复自由巡逻" if post else "收回选中物件"
	remove_button.disabled = not (selected.begins_with("item:") or post and room.posts[selected.get_slice(":", 1).to_int()] != null)
	route_button.text = "隐藏试走路线" if show_route else "显示试走路线"
	_projection()
	_hint()


func _hint():
	var text := "点左上角「筑墙」画迷宫，拖动守卫到转角布置伏击。右键取消选择。" if room.walls else "拖动物件和守卫。点左上角「筑墙」画迷宫，右键取消选择。"
	if selected == "wall":
		text = "沿网格拖动画墙，拐弯可连续画。绿线预览绕行，右键退出。墙不占物件位。"
	elif selected == "erase_wall":
		text = "点击墙身或沿墙脚拖动拆墙。右键退出，Ctrl+Z 撤销。"
	elif selected:
		var kind: String = entries[selected].kind if selected in entries else selected
		var label: String = Layout.NAMES.get(kind, G.label(kind))
		if selected.begins_with("guard:"):
			text = label + ("　·　金色区域是伏击视野。守卫会等勇者绕过遮挡、进入视野再出击。" if room.walls else "　·　指定哨位后会在附近巡逻，接敌时主动出击。")
		elif kind == "trap":
			if trap_effect == "push":
				text = "推板　·　点右侧方向键或按 R 旋转。金色箭头表示推力，红色横线表示受阻。"
			elif timing.visible:
				text = timing.hint()
			elif wire.mode:
				text = WireBrush.NAMES[wire.mode] + "　·　" + ("点击断开此连线" if wire.removing else "可连续连接，点已连目标断开") + "。右键或 Esc 退出连线，Ctrl+Z 撤销。"
			elif trap_effect == "plate":
				text = "压力板　·　选右侧机关免费连线。盗贼可以拆除压力板。"
				if selected == "trap":
					text = "压力板　·　点地面放下压力板，再从右侧连接机关。"
				elif entries[selected].links.any(func(link): return link.kind == "bow"):
					text = "压力板　·　点「顺序与延迟」选中墙弩，可开启「拆板反击」。接上两架墙弩，还能让它们互保。"
				elif entries[selected].links.any(func(link): return link.kind == "gas"):
					text = "压力板　·　绿色区域预览放雾时的范围。点「顺序与延迟」可调整时间、试放机关。"
			else:
				text = Types.NAMES[trap_effect] + "　·　点右侧切换类型，拖动调整位置。盗贼会尝试拆除，队友会绕开已发现的陷阱。"
		elif selected == "fixture":
			text = label + "　·　勇者会走到新位置互动。"
		elif kind == "chest":
			text = "宝箱　·　消耗一张宝库牌，收回时返还。每个宝箱每轮可以打开一次。"
		else:
			text = label + "　·　勇者和怪物都需要绕行。选中已放置的物件后可按 Delete 收回。"
	status.text = error if error else text
	status.add_theme_color_override("font_color", UI.RED if error else UI.TEXT)


func toggle_route():
	show_route = not show_route
	_refresh()


func _restore_selection():
	if timing.visible:
		timing.leave()
	brush.clear()
	wire.clear()
	selected = ""
	placing = false
	held.clear()
	ghost = Vector2.INF
	error = ""
	_refresh()


func _walls() -> bool:
	return selected in ["wall", "erase_wall"]


func _wire_mode(kind: String):
	var previous := wire.mode
	wire.clear()
	if previous != kind:
		wire.mode = kind
	held.clear()
	hover = ""
	error = ""
	placing = false
	ghost = Vector2.INF
	stage.mouse_default_cursor_shape = CURSOR_CROSS if wire.mode else CURSOR_ARROW
	_refresh()


func _unlink(i: int):
	var links: Array = entries[selected].links
	if i < links.size():
		_toggle_link(links[i])


func _toggle_link(link: Dictionary):
	var before := draft.duplicate(true)
	error = G.toggle_link(draft, index, selected, link)
	_finish_link_edit(before)


func _edit_link(i: int, changes: Dictionary):
	var before := draft.duplicate(true)
	error = G.edit_link(draft, index, selected, i, changes)
	_finish_link_edit(before)


func _set_condition(value, pair: Array):
	var before := draft.duplicate(true)
	error = G.set_condition(draft, index, selected, value, pair)
	_finish_link_edit(before)


func _set_timeout(tenths: int):
	var before := draft.duplicate(true)
	error = G.set_timeout(draft, index, selected, tenths)
	_finish_link_edit(before)


func _finish_link_edit(before: Dictionary):
	if error:
		_hint()
		return
	edits.append(before)
	if edits.size() > 50:
		edits.pop_front()
	game.audio.play("deal")
	_sync()


func _change_effect(effect: String):
	_configure_trap(effect, trap_dir if effect == "push" else 0)


func _turn():
	if palette.panel.visible and trap_effect == "push":
		_orient((trap_dir + 1) % 8)


func _orient(dir: int):
	_configure_trap("push", dir)


func _configure_trap(effect: String, dir: int):
	if selected == "trap":
		trap_effect = effect
		trap_dir = dir
		_refresh()
		return
	var before := draft.duplicate(true)
	if G.configure_trap(draft, index, selected, effect, dir) and before != draft:
		edits.append(before)
		if edits.size() > 50:
			edits.pop_front()
		game.audio.play("deal")
		_sync()
	else:
		_refresh()


# Work in the same ground units as collision and stop at the first wall,
# prop or room edge. Update on edits and drag events, not every draw call.
func _projection():
	launches.clear()
	var plates := {}
	for key in entries:
		if entries[key].kind == "trap":
			plates[key] = entries[key]
	if placing and ghost.is_finite() and palette.panel.visible:
		plates.erase(selected)
		if not error:
			plates[selected] = {"pos":ghost, "effect":trap_effect, "dir":trap_dir}
	var floor_data := room
	if not plates.is_empty() and placing and ghost.is_finite() and not error and not palette.panel.visible and not selected.begins_with("guard:"):
		floor_data = room.duplicate()
		floor_data.layout = Layout.candidate(room, selected, ghost)
		Layout.prepare(floor_data, 0)
	for key in plates:
		var plate: Dictionary = plates[key]
		if plate.effect != "push":
			continue
		var a: Vector2 = plate.pos
		var b := Types.endpoint(floor_data, a, plate.dir)
		var reach := ((b - a) * Nav.GROUND).length()
		var contacts := []
		for target in plates:
			if target == key:
				continue
			var pos: Vector2 = plates[target].pos
			var t := Geometry2D.segment_intersects_circle(a * Nav.GROUND, b * Nav.GROUND, pos * Nav.GROUND, G.PLATE_RADIUS)
			if t >= 0 and Nav.clear(floor_data, a.lerp(b, t), pos):
				contacts.append({"key":target, "pos":pos, "t":t, "effect":plates[target].effect})
		contacts.sort_custom(func(x, y): return x.t < y.t)
		launches[key] = {"start":a, "end":b, "contact":contacts, "names":[], "length":reach,
				"blocked":reach < Types.PUSH_DISTANCE - 0.01}
	# A second plate can redirect the shove. Follow its arrow, ignoring
	# mechanisms this visitor already triggered, including circular chains.
	for key in launches:
		var path: Dictionary = launches[key]
		path.legs = []
		var used := {}
		var current: String = key
		while current:
			path.legs.append(current)
			used[current] = true
			var contacts: Array = launches[current].contact
			current = ""
			for hit in contacts:
				if used.has(hit.key):
					continue
				path.names.append(Types.NAMES[hit.effect])
				used[hit.key] = true
				if hit.effect == "push":
					current = hit.key
					break
	if selected in launches:
		var info: Dictionary = launches[selected]
		palette.projection(info.length, info.blocked and info.legs.size() == 1, info.names)
	elif palette.panel.visible:
		palette.projection(-1, false, [])


func _draw_launches():
	var focus: String = selected if selected in launches else hover
	var legs: Array = launches[focus].legs if focus in launches else []
	for key in launches:
		var info: Dictionary = launches[key]
		var leg := legs.find(key)
		var active := leg >= 0
		if not active and not show_route:
			continue
		var tint := Color(UI.GOLD, 1.0 if active else 0.72)
		var a: Vector2 = info.start
		var b: Vector2 = info.end
		var relay := false
		for hit in info.contact:
			if hit.effect == "push" and active and legs.find(hit.key) <= leg:
				continue
			_ring(hit.pos, G.PLATE_RADIUS, Color(UI.GOLD, 0.92 if active else 0.5))
			if hit.effect == "push":
				b = hit.pos
				relay = true
				break
		var axis := a.direction_to(b)
		var along := axis.orthogonal()
		var length := a.distance_to(b)
		# Keep the plate's etched arrow visible under the animated guide.
		var line_start := a + axis * minf(13.0, length * 0.35)
		if length > 3:
			stage.draw_line(line_start, b, UI.BASE, 5 / zoom, true)
			stage.draw_line(line_start, b, tint, 2 / zoom, true)
			var count := maxi(1, roundi(length * zoom / 35.0))
			for i in count:
				var point := line_start.lerp(b, (i + fposmod(age * 1.6, 1)) / count)
				for side in [-1, 1]:
					stage.draw_line(point, point + (along * 5 * side - axis * 7) / zoom, tint, 2.5 / zoom, true)
		if info.blocked and not relay:
			stage.draw_line(b - along * 9 / zoom, b + along * 9 / zoom, UI.BASE, 6 / zoom, true)
			stage.draw_line(b - along * 9 / zoom, b + along * 9 / zoom, UI.RED, 4 / zoom, true)
		else:
			stage.draw_circle(b, 5 / zoom, UI.BASE)
			stage.draw_circle(b, 3.4 / zoom, tint)


func _choose_wall(tool: String):
	var active := selected == tool
	_restore_selection()
	if not active:
		selected = tool
		_refresh()


func undo():
	if edits:
		draft = edits.pop_back()
		if not timing.visible and not palette.controls_wire.is_visible_in_tree():
			selected = ""
		_sync()


func reset():
	if room.has("layout"):
		edits.append(draft.duplicate(true))
		Layout.refund(draft, draft.cells[index])
		selected = ""
		_sync()


func remove_selected():
	var before := draft.duplicate(true)
	if G.remove_decor(draft, index, selected):
		edits.append(before)
		selected = ""
		_sync()


func _move_preview(point: Vector2):
	ghost = ((point - origin) / zoom + held.get("offset", Vector2.ZERO)).round()
	error = G.decor_error(draft, index, selected, ghost)
	_projection()
	_hint()


func _drop(point: Vector2):
	_move_preview(point)
	held.clear()
	if error:
		ghost = Vector2.INF
		_projection()
		return
	var before := draft.duplicate(true)
	if G.decorate(draft, index, selected, ghost):
		if selected == "trap" and trap_effect != "spike":
			if not G.configure_trap(draft, index, "item:%d" % room.pieces.size(), trap_effect, trap_dir):
				draft = before
				error = "陷阱设置失败，请重新选择"
				_hint()
				return
		if draft != before:
			edits.append(before)
			if edits.size() > 50:
				edits.pop_front()
			game.audio.play("deal")
		if selected in Layout.NAMES:
			selected = "item:%d" % room.pieces.size()
		_sync()


func _button_input(event: InputEvent, key: String, b: Button):
	if b.disabled or not event is InputEventMouse:
		return
	var point: Vector2 = b.global_position + event.position - stage.global_position
	var over := Rect2(Vector2.ZERO, stage.size).has_point(point)
	if event is InputEventMouseMotion and selected == key and placing:
		if over:
			_move_preview(point)
		else:
			_leave()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_restore_selection()
			if key == "trap":
				trap_effect = "spike"
				trap_dir = 0
			selected = key
			placing = true
			_refresh()
		elif over and placing and selected == key:
			_drop(point)


func _leave():
	if wire.mode:
		wire.cancel_preview()
		error = ""
	if _walls() and brush.start == Brush.NONE:
		brush.clear()
	if not held:
		hover = ""
		if ghost.is_finite():
			error = ""
		ghost = Vector2.INF
		_projection()
		_hint()


func _hit(local: Vector2) -> String:
	var best := 1.0
	var target := ""
	for key in entries:
		var item: Dictionary = entries[key]
		var height := 9 if item.kind == "trap" else (23 if item.kind == "pillar" else 16)
		var delta: Vector2 = local - item.pos + Vector2(0, height - 3)
		var d := (delta / Vector2(21, height + 6)).length_squared()
		if d < best:
			best = d
			target = key
	return target


func _floor_input(event: InputEvent):
	if not event is InputEventMouse:
		return
	var point: Vector2 = event.position
	var local := (point - origin) / zoom
	if timing.visible:
		var step := wire.step_at(entries[selected].links, local, zoom)
		stage.mouse_default_cursor_shape = CURSOR_POINTING_HAND if step >= 0 else CURSOR_ARROW
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				timing.leave()
			elif event.button_index == MOUSE_BUTTON_LEFT and step >= 0:
				timing.select(step)
		return
	if wire.mode:
		if event is InputEventMouseMotion:
			wire.update(self, local)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_wire_mode("")
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				wire.update(self, local, true)
			else:
				wire.finish(self, local)
		return
	if _walls():
		stage.mouse_default_cursor_shape = CURSOR_CROSS
		if event is InputEventMouseMotion:
			brush.update(self, local)
		elif event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
				_restore_selection()
			elif event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					brush.update(self, local, true)
				else:
					brush.finish(self, local)
		return
	if event is InputEventMouseMotion:
		hover = _hit(local)
		if held and point.distance_to(held.start) > 5:
			placing = true
		stage.mouse_default_cursor_shape = CURSOR_CROSS if placing else (CURSOR_POINTING_HAND if hover else CURSOR_ARROW)
		if placing:
			_move_preview(point)
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_restore_selection()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if placing:
				held = {"start":point}
			else:
				var hit := _hit(local)
				if not hit and selected:
					placing = true
					held = {"start":point}
				else:
					_restore_selection()
					selected = hit
					if hit:
						held = {"start":point, "offset":entries[hit].pos - local}
					_refresh()
		elif held:
			if placing:
				_drop(point)
			else:
				held.clear()


func key_input(event: InputEventKey):
	match event.keycode:
		KEY_W: _choose_wall("wall")
		KEY_E: _choose_wall("erase_wall")
		KEY_R: _turn()
		KEY_ESCAPE:
			if timing.visible:
				timing.leave()
			elif wire.mode:
				_wire_mode("")
			elif selected:
				_restore_selection()
			else:
				close()
		KEY_Z:
			if event.ctrl_pressed or event.meta_pressed:
				undo()
		KEY_DELETE:
			if timing.visible:
				_unlink(timing.current)
			else:
				remove_selected()
		KEY_ENTER, KEY_KP_ENTER: close(true)


func _draw_object(kind: String, pos: Vector2, scale_factor: float, alpha: float):
	if kind in Layout.PROPS:
		Props.draw(stage, pos, kind, alpha)
	elif kind in G.FOES:
		Art.foe(stage, pos, kind, age, "idle", 0, scale_factor, alpha, pos.x < 0)
	else:
		Art.room(stage, pos, kind, age, 0, scale_factor, alpha)


func _ring(pos: Vector2, radius: float, color: Color):
	stage.draw_set_transform(origin + pos * zoom, 0, Vector2(zoom, zoom * 0.5))
	stage.draw_circle(Vector2.ZERO, radius, Color(color, 0.16))
	stage.draw_arc(Vector2.ZERO, radius, 0, TAU, 48, color, 3.0 / zoom, true)
	stage.draw_set_transform(origin, 0, Vector2.ONE * zoom)


func _draw_tactics(path: PackedVector2Array):
	var visible: bool = show_route and not plate_positions.is_empty()
	route_note.visible = visible
	if visible:
		var count := 0
		for p in plate_positions:
			if G.Maze.through(path, p, G.PLATE_RADIUS):
				_ring(p, G.PLATE_RADIUS, Color("#ff9265cb"))
				count += 1
		route_note.text = "试走经过  %d / %d  处陷阱" % [count, plate_positions.size()]
	var key := selected if selected else hover
	if not room.walls or not key.begins_with("guard:"):
		return
	var p: Vector2 = ghost if placing and ghost.is_finite() else entries[key].pos
	if error:
		return
	if p != sight_origin:
		sight_origin = p
		sight = G.Maze.sight(room, p, Clash.SIGHT)
	if sight.size() > 2:
		stage.draw_colored_polygon(sight, Color("#fcb64241"))
		stage.draw_polyline(sight, UI.GOLD, 2.2 / zoom, true)


func _draw_floor():
	var bg := maxf(stage.size.x / 1680.0, stage.size.y / 1120.0)
	stage.draw_set_transform((stage.size - Vector2(1680,1120) * bg) * 0.5, 0, Vector2.ONE * bg)
	Art.abyss(stage)
	stage.draw_set_transform(origin, 0, Vector2.ONE * zoom)
	var kind: String = room.room if room.room else room.foe
	if tiles:
		tiles.base(stage, Vector2.ZERO)
		tiles.walls(stage, Vector2.ZERO, doors)
	else:
		Art.terrain(stage, Vector2.ZERO, "towers", kind, index % 3)
		Art.terrain(stage, Vector2.ZERO, "floors", kind, index % 3)
		Art.terrain(stage, Vector2.ZERO, "walls", kind, doors)
		var tier := 2 if draft.levels[kind] >= 6 else (1 if draft.levels[kind] >= 3 else 0)
		Art.terrain(stage, Vector2.ZERO, "interiors", kind, tier * 3 + index % 3)
	for key in entries:
		var e: Dictionary = entries[key]
		if e.kind == "trap":
			Traps.preview(stage, e.pos, e.effect, e.dir, e.size, age, 0.45 if selected == key and placing and ghost.is_finite() else 1.0)
	if _walls() or wire.mode == "gate":
		brush.draw_grid(stage, zoom)
	var path := brush.route if not brush.route.is_empty() else route
	_draw_tactics(path)
	if timing.sim:
		timing.draw_clouds(stage)
	else:
		if timing.visible and not timing.trigger.area.is_empty():
			WireBrush.Zone.draw(stage, timing.trigger.area, zoom)
		wire.draw_coverage(self)
	if show_route and path.size() >= 2 and not timing.sim:
		stage.draw_polyline(path, Color("#102238ba"), 4.0 / zoom, true)
		stage.draw_polyline(path, Color("#72f4d9ca"), 1.8 / zoom, true)
		var count := maxi(1, roundi(Nav.length(path) / 18))
		for j in count:
			var p := Nav.sample(path, (j + fposmod(age * 1.5, 1.0)) / count)
			stage.draw_circle(p, 3.4 / zoom, UI.MINT)
	for span in room.walls:
		var opacity := 0.86 if _walls() else 1.0
		for plate in plate_positions:
			if Wall.covers_plate(span[0], span[1], plate):
				opacity = 0.30
				break
		Wall.draw(stage, span[0], span[1], opacity)
	if not _walls() and not timing.visible and not palette.controls_wire.is_visible_in_tree():
		_draw_launches()
	var keys := entries.keys()
	keys.sort_custom(func(a, b): return entries[a].pos.y < entries[b].pos.y)
	for key in keys:
		var e: Dictionary = entries[key]
		var is_guard: bool = e.kind in G.FOES
		if key == selected or key == hover or is_guard:
			var color := UI.GOLD if selected == key else UI.MINT
			if is_guard and key != selected and key != hover:
				color = Color(UI.PINK, 0.7)
			_ring(e.pos, 15 if is_guard else Layout.RADII[e.kind], color)
		if e.kind != "trap":
			_draw_object(e.kind, e.pos, e.size, 0.45 if selected == key and placing else 1.0)
		if is_guard and (key == selected or key == hover):
			var num := str(int(key.get_slice(":", 1)) + 1)
			var badge: Vector2 = origin + (e.pos + Vector2(14, 4)) * zoom
			stage.draw_set_transform(Vector2.ZERO)
			stage.draw_circle(badge, 13, UI.BASE)
			stage.draw_circle(badge, 11, UI.GOLD)
			stage.draw_string(UI.strong, badge + Vector2(-10, 6), num, UI.CENTER, 20, 16, UI.INK)
			stage.draw_set_transform(origin, 0, Vector2.ONE * zoom)
	if timing.sim:
		timing.draw_devices(stage)
	else:
		wire.draw(self)
	if _walls():
		brush.draw_preview(stage, zoom, selected == "erase_wall", not error.is_empty())
	elif selected and placing and ghost.is_finite():
		var e: Dictionary = entries.get(selected, {"kind":selected, "size":0.62 if selected == "trap" else 0.8})
		_ring(ghost, Layout.RADII.get(e.kind, 15), UI.RED if error else UI.MINT)
		if e.kind == "trap":
			Traps.preview(stage, ghost, trap_effect, trap_dir, e.size, age, 0.5 if error else 0.92)
		else:
			_draw_object(e.kind, ghost, e.size, 0.5 if error else 0.92)
	stage.draw_set_transform(Vector2.ZERO)
