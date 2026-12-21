extends VBoxContainer
## A condition belongs to one pressure plate. The game and the stage both
## use the polygon between the two selected rails, in local floor space.
const UI = preload("res://ui.gd")
const Zone = preload("res://gate_zone.gd")
const Layout = preload("res://wire_layout.gd")

var editor
var buttons := {}
var options: OptionButton
var description: Label
var pairs := []
var mode = null
var area := PackedVector2Array()
var limit_row: HBoxContainer
var limit_buttons := {}
var timeout := 0


func _init(host):
	editor = host
	add_theme_constant_override("separation", 5)
	var head := UI.row(self, 6)
	UI.label(head, "触发条件", 17, UI.LIGHT, true)
	UI.space(head)
	description = UI.label(head, "", 15, UI.DIM)
	options = OptionButton.new()
	options.focus_mode = Control.FOCUS_NONE
	options.custom_minimum_size = Vector2(136, 29)
	options.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	options.add_theme_font_size_override("font_size", 15)
	options.add_theme_color_override("font_color", UI.SKY)
	options.add_theme_stylebox_override("normal", UI.box(UI.PANEL, UI.EDGE, 5, 9))
	options.get_popup().add_theme_stylebox_override("panel", UI.box(UI.BASE, UI.EDGE, 5, 6, 6))
	options.tooltip_text = "选择围出计数区域的两扇门。启用人数条件后，它们会排到最前面。"
	options.item_selected.connect(_pick)
	head.add_child(options)
	var row := UI.row(self, 4)
	for key in range(Layout.MAX_VISITORS + 1) + ["all"]:
		var b := UI.btn(row, "", _choose.bind(key), 0, 34, "quiet", 16)
		b.size_flags_horizontal = UI.GROW
		if key is String:
			b.text = "全队"
			b.tooltip_text = "等所有存活的勇者同时进入蓝色区域，随队伍人数调整"
		elif key == 0:
			b.text = "定时"
			b.tooltip_text = "踩板时开始计时，恢复两扇铁门原有的延迟"
		else:
			b.text = "%d人" % key
			b.tooltip_text = "蓝色区域内同时有至少 %d 名勇者时关门" % key
		buttons[key] = b
	limit_row = UI.row(self, 4)
	UI.label(limit_row, "最长等待", 16, UI.TEXT, true)
	UI.space(limit_row)
	for delta in [-10, -1, 0, 1, 10]:
		var big := absi(delta) == 10
		var b := UI.btn(limit_row, "", _adjust.bind(delta), 64 if not delta else 33, 34, "quiet" if big else "", 16 if big or not delta else 20)
		if delta:
			b.text = ("−" if delta < 0 else "+") + ("1" if big else "")
			b.tooltip_text = ("减少" if delta < 0 else "增加") + (" 1 秒" if big else " 0.1 秒")
		limit_buttons[delta] = b


func _adjust(delta: int):
	# The central button switches between an unlimited wait and a 5 s preset.
	var next := clampi(timeout + delta, 0, Layout.MAX_TIMEOUT) if delta else (0 if timeout else 50)
	editor._set_timeout(next)


func refresh(links: Array, condition, target: Dictionary):
	mode = condition
	limit_row.visible = mode != null
	timeout = editor.entries[editor.selected].get("timeout", 0)
	limit_buttons[0].text = "%.1f 秒" % (timeout * 0.1) if timeout else "不限"
	limit_buttons[0].tooltip_text = "点击取消时限，等到人数满足" if timeout else "点击设为 5 秒，超时自动关门"
	for delta in limit_buttons:
		limit_buttons[delta].disabled = (delta < 0 and not timeout) or (delta > 0 and timeout == Layout.MAX_TIMEOUT)
	options.clear()
	pairs.clear()
	for i in links.size():
		if links[i].kind != "gate":
			continue
		for j in range(i + 1, links.size()):
			if links[j].kind != "gate" or Zone.polygon(links[i].edge, links[j].edge, editor.room.half).is_empty():
				continue
			pairs.append([i, j])
			options.add_item("%d、%d 号铁门" % [i + 1, j + 1])
	options.visible = pairs.size() > 1
	description.visible = not options.visible
	area = PackedVector2Array()
	if pairs.is_empty():
		description.text = "需两扇门围出区域"
	else:
		var aiming: bool = target.get("aim") == "zone"
		var pair := Layout.aim_pair(links, mode, target, editor.room.half) if aiming else (pairs[0] as Array)
		options.select(maxi(pairs.find(pair), 0))
		if mode != null or aiming:
			area = Zone.polygon(links[pair[0]].edge, links[pair[1]].edge, editor.room.half)
		options.tooltip_text = "更改这架墙弩的瞄准区域，不改变铁门顺序" if mode == null and aiming else "选择围出蓝色区域的两扇门。启用人数条件后，它们会排到最前面。"
		description.text = options.get_item_text(0)
	for key in buttons:
		var b: Button = buttons[key]
		b.disabled = pairs.is_empty() and not is_same(key, 0)
		var active := is_same(key, 0 if mode == null else mode)
		var color := UI.SKY if active else UI.DIM
		b.add_theme_color_override("font_color", color)
		b.add_theme_stylebox_override("normal", UI.box(Color("#204761") if active else UI.BASE, UI.SKY if active else UI.EDGE, 5))


func _choose(key):
	var value = null if is_same(key, 0) else key
	if is_same(mode, value):
		return
	editor._set_condition(value, pairs[options.selected] if value != null else [])


func _pick(index: int):
	if mode != null and index > 0:
		editor._set_condition(mode, pairs[index])
	elif mode == null:
		if editor.timing.target.get("aim") == "zone":
			editor._edit_link(editor.timing.current, {"aim":"zone", "pair":pairs[index]})
			return
		var links: Array = editor.entries[editor.selected].links
		var pair: Array = pairs[index]
		area = Zone.polygon(links[pair[0]].edge, links[pair[1]].edge, editor.room.half)


func hint() -> String:
	if mode == null:
		return "踩板后按顺序计时。连接两扇铁门可设置人数条件。点编号选机关，右键返回接线。"
	if mode is int and mode > editor.game.day.team.size():
		if timeout:
			return "本轮只有 %d 名勇者。踩板后等满 %.1f 秒就会关门，后续延迟从关门时算起。" % [editor.game.day.team.size(), timeout * 0.1]
		return "本轮只有 %d 名勇者，无法满足 %d 人的条件。可选「全队」自动匹配来访人数。" % [editor.game.day.team.size(), mode]
	var who := "所有存活勇者" if mode is String else "至少 %d 名勇者" % mode
	if timeout:
		return "踩板后，%s同时进入蓝区或等满 %.1f 秒就关门。点时间可改回「不限」。" % [who, timeout * 0.1]
	return "踩板后，等%s同时进入蓝色区域再关门。点「不限」可设为最多等 5 秒。" % who
