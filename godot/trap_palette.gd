extends RefCounted
## Contextual inspector for both placed mechanisms and an unspent trap card.
const UI = preload("res://ui.gd")
const Types = preload("res://trap_types.gd")
const Traps = preload("res://art/trap_signals.gd")
const Wire = preload("res://wire_brush.gd")
const COLORS := {"spike":UI.RED, "ice":UI.SKY, "poison":Color("#a6ea83"), "push":UI.GOLD, "plate":UI.PINK}
const DIRECTIONS := ["右", "右下", "下", "左下", "左", "左上", "上", "右上"]
const CELLS := [Vector2i(2,1),Vector2i(2,2),Vector2i(1,2),Vector2i(0,2),
		Vector2i(0,1),Vector2i(0,0),Vector2i(1,0),Vector2i(2,0)]

var panel: VBoxContainer
var buttons := {}
var icons := {}
var title: Label
var caption: Label
var detail: Label
var rotate: Button
var directions: HBoxContainer
var arrows: Array[Button] = []
var facing: Label
var contact: Label
var distance: Label
var controls_wire: VBoxContainer
var link_buttons := {}
var disconnects: HBoxContainer
var unlink: Array[Button] = []
var legend: Label
var timing_button: Button


func setup(parent: Control, pick: Callable, orient: Callable, turn: Callable, close: Callable, connect_tool: Callable, cut: Callable, timing: Callable):
	panel = UI.col(parent, 8)
	panel.hide()
	var top := UI.row(panel)
	title = UI.label(top, "", 19, UI.LIGHT, true)
	UI.space(top)
	UI.btn(top, "返回", close, 72, 35, "quiet", 16).tooltip_text = "返回设施与守卫    [Esc]"
	var row: HBoxContainer
	for effect in ["spike", "ice", "poison", "push", "plate"]:
		if effect in ["spike", "poison", "plate"]:
			row = UI.row(panel, 10)
		var b := UI.btn(row, "", pick.bind(effect), 0, 55)
		b.size_flags_horizontal = UI.GROW
		var content := UI.contents(b, 8)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		icons[effect] = UI.art(content, Traps.icon(effect), 54, 48)
		UI.label(content, Types.NAMES[effect], 18, COLORS[effect], true)
		if effect == "plate":
			UI.label(content, "  联动机关", 16, UI.DIM)
		buttons[effect] = b
	UI.rule(panel)
	var heading := UI.row(panel, 4)
	caption = UI.label(heading, "", 18, UI.LIGHT, true)
	UI.space(heading)
	timing_button = UI.btn(heading, "顺序与延迟", timing, 126, 37, "mint", 17)
	timing_button.tooltip_text = "设置人数、最长等待、顺序、延迟、墙弩瞄准、拆板反击和互保，试放整套机关"
	detail = UI.para(panel, "", 16, UI.TEXT)
	controls_wire = UI.col(panel, 9)
	var tools := UI.row(controls_wire, 8)
	for kind in Wire.NAMES:
		var tool := UI.btn(tools, Wire.NAMES[kind], connect_tool.bind(kind), 0, 43)
		tool.size_flags_horizontal = UI.GROW
		tool.tooltip_text = Wire.TIPS[kind]
		link_buttons[kind] = tool
	legend = UI.label(controls_wire, "", 16, UI.DIM)
	disconnects = UI.row(controls_wire, 7)
	for i in Wire.WireLayout.LIMIT:
		var cut_button := UI.btn(disconnects, str(i + 1), cut.bind(i), 41, 35, "quiet", 17)
		unlink.append(cut_button)
	directions = UI.row(panel, 16)
	var pad := UI.space(directions, 122, 122, false)
	for i in 8:
		var button := UI.btn(pad, "", orient.bind(i), 38, 38, "quiet")
		button.position = Vector2(CELLS[i]) * 42
		button.size = Vector2(38, 38)
		button.tooltip_text = "向" + DIRECTIONS[i] + "推"
		button.draw.connect(_draw_arrow.bind(button, i))
		arrows.append(button)
	var controls := UI.col(directions, 6, true)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	facing = UI.label(controls, "", 17, UI.GOLD, true, UI.CENTER)
	rotate = UI.btn(controls, "旋转    R", turn, 0, 40, "quiet", 17)
	rotate.tooltip_text = "顺时针旋转 45°    [R]"
	distance = UI.label(controls, "", 15, UI.DIM, false, UI.CENTER)
	contact = UI.fit(UI.label(panel, "", 17, UI.MINT, true, UI.CENTER))
	contact.mouse_filter = Control.MOUSE_FILTER_PASS


func _draw_arrow(button: Button, dir: int):
	var axis := Vector2.from_angle(dir * PI * 0.25)
	var tip := button.size * 0.5 + axis * 9
	var color := UI.INK if button.button_pressed else UI.LIGHT
	button.draw_line(tip - axis * 18, tip, color, 2.5, true)
	for side in [-1, 1]:
		button.draw_line(tip - axis * 8 + axis.orthogonal() * side * 8, tip, color, 2.5, true)


func _summary(effect: String, level: int, attack: int) -> String:
	match effect:
		"spike": return "踩中立刻受到 %d 点伤害。放在推板箭头经过的位置可连招。" % attack
		"ice": return "移动速度降低 %d%%，持续 %.1f 秒。让勇者在伏兵附近多停留一会儿。" % [roundi(100 * (1 - Types.FROST_SPEED)), Types.frost_seconds(level)]
		"poison": return "中毒后每秒掉血，%d 秒共 %d 点伤害。再次中毒刷新持续时间。" % [Types.POISON_SECONDS, Types.poison_damage(level)]
		"push": return "沿箭头把勇者推出去，途中可触发其他陷阱。墙和障碍会挡住推力。"
		"plate": return "放下压力板，连接墙弩、铁门或毒雾。每个机关都能单独设定延迟。"
	return ""


func _wiring(links: Array, mode: String, has_gas: bool, condition, timeout: int):
	caption.text = "联动机关    %d / %d" % [links.size(), Wire.WireLayout.LIMIT]
	var tip := "选一种机关，再点房内目标。连好后可以调整顺序、延迟和墙弩连射。"
	if links:
		var timed := links.any(func(link): return link.get("delay", 0) > 0 or link.get("shots", 1) > 1)
		tip = "已按编号设置联动。点「顺序与延迟」可改装或试放。" if timed else "当前同时触发。点「顺序与延迟」分步启动，或设置墙弩瞄准和连射。"
		if condition != null:
			var who := "全队到齐" if condition is String else "满 %d 人" % condition
			var limit := "或等满 %.1f 秒" % (timeout * 0.1) if timeout else ""
			tip = "两门之间%s%s后关门。点「顺序与延迟」可改条件和瞄准方式。" % [who, limit]
		elif links.filter(func(link): return link.kind == "gate").size() >= 2:
			tip = "点「顺序与延迟」，可等指定人数或全队进入两扇铁门之间再关门。"
	detail.text = Wire.TIPS.get(mode, tip)
	if mode == "gas" and not has_gas:
		detail.text = "房间里还没有毒雾。先加放毒雾陷阱，再选中压力板连接。"
	for kind in link_buttons:
		var b: Button = link_buttons[kind]
		var active: bool = mode == kind
		var tint: Color = Wire.COLORS[kind]
		var face := UI.PANEL.lerp(tint, 0.18 if active else 0.0)
		b.add_theme_color_override("font_color", tint)
		b.add_theme_stylebox_override("normal", UI.box(face, tint if active else UI.EDGE, 6))
		b.add_theme_stylebox_override("hover", UI.box(face.lightened(0.09), tint, 6))
	legend.text = "点下方编号断开对应连线" if links else "尚未连接，单独踩板不会造成伤害"
	disconnects.visible = not links.is_empty()
	for i in unlink.size():
		var b := unlink[i]
		b.visible = i < links.size()
		if b.visible:
			var kind: String = links[i].kind
			var tint: Color = Wire.COLORS[kind]
			b.add_theme_stylebox_override("normal", UI.box(UI.PANEL.lerp(tint, 0.15), tint, 6))
			b.add_theme_color_override("font_color", tint)
			b.tooltip_text = "断开 %d 号%s    [Ctrl+Z 撤销]" % [i + 1, Wire.NAMES[kind]]


func refresh(effect: String, dir: int, level: int, attack: int, placed: bool, links: Array, mode: String, has_gas: bool, condition = null, timeout := 0):
	panel.show()
	title.text = ("切换陷阱" if placed else "选择陷阱") + "   Lv.%d" % level
	caption.text = Types.NAMES[effect] + ("   ·   免费切换" if placed else "   ·   消耗 1 张陷阱牌")
	caption.add_theme_color_override("font_color", COLORS[effect])
	for key in buttons:
		var b: Button = buttons[key]
		var tint: Color = COLORS[key]
		var active: bool = key == effect
		var fill := UI.PANEL.lerp(tint, 0.15 if active else 0.0)
		b.add_theme_stylebox_override("normal", UI.box(fill, tint if active else UI.EDGE, 6))
		b.add_theme_stylebox_override("hover", UI.box(fill.lightened(0.09), tint, 6))
		b.tooltip_text = _summary(key, level, attack)
	detail.text = buttons[effect].tooltip_text
	controls_wire.visible = placed and effect == "plate"
	timing_button.visible = controls_wire.visible and not links.is_empty()
	if controls_wire.visible:
		_wiring(links, mode, has_gas, condition, timeout)
	directions.visible = effect == "push"
	contact.visible = directions.visible
	if directions.visible:
		icons.push.texture = Traps.icon("push", dir)
		facing.text = "向" + DIRECTIONS[dir] + "推"
		for i in arrows.size():
			var b := arrows[i]
			b.toggle_mode = true
			b.set_pressed_no_signal(i == dir)
			b.add_theme_stylebox_override("pressed", UI.box(UI.GOLD, UI.LIGHT, 5))
			b.add_theme_stylebox_override("hover_pressed", UI.box(UI.GOLD, UI.LIGHT, 5))
			b.queue_redraw()


func projection(length: float, blocked: bool, effects: Array):
	if not panel.visible or not directions.visible:
		return
	distance.text = "等待放置" if length < 0 else ("推距 %d  ·  受阻" if blocked else "推距 %d") % roundi(length)
	distance.add_theme_color_override("font_color", UI.RED if blocked else UI.DIM)
	var text := "沿箭头放置其他陷阱" if not blocked else "前方受阻，试试旋转推板"
	if effects:
		text = "预计连锁   " + " → ".join(effects)
	contact.text = text
	contact.tooltip_text = text
	contact.add_theme_color_override("font_color", UI.MINT if effects else (UI.RED if blocked else UI.DIM))
