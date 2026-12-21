extends VBoxContainer
## Edit one plate's ordered links. Keep selection on the physical device
## through moves and undo, even when the plate shares it with another plate.
const G = preload("res://game.gd")
const UI = preload("res://ui.gd")
const Wire = preload("res://wire_brush.gd")
const Layout = preload("res://wire_layout.gd")
const Trigger = preload("res://wire_condition.gd")
const Practice = preload("res://wire_practice.gd")
const Art = preload("res://art/wire_art.gd")
const AIM_LABELS := {"contact":"踩板点", "plate":"板中心", "zone":"门间勇者"}
const AIM_TIPS := {
	"contact":"整轮连射都瞄准第一次踩板时勇者脚下的位置。",
	"plate":"整轮连射都瞄准这块压力板的中心。",
	"zone":"每箭按优先级重选蓝区内的可见勇者。无人可瞄就跳过该箭。"
}
const PRIORITY_TIPS := {
	"nearest":"优先瞄准蓝区内离这架弩最近的可见勇者。",
	"low_hp":"优先瞄准剩余血量最低的勇者。血量相同就选最近的。",
	"disarm":"优先瞄准正在拆机关的盗贼。没人动手时选最近的勇者。",
	"spread":"优先瞄准其他墙弩没选的勇者。人少时尽量均分火力。"
}
const SHORT_PRIORITY := {"nearest":"最近", "low_hp":"低血", "disarm":"拆除", "spread":"分散"}
const PARTNER_TIP := "选择同一块板上的另一架墙弩。盗贼动手拆其中一架，搭档就立刻射她。墙和铁门能挡箭。\n每架弩只和一架互保。更换搭档会解除双方原来的配对。"
const COUNTER_TIP := "盗贼一动手拆这块压力板，这架弩就立即瞄准她，不等踩板、人数或延迟。\n沿用连射和箭间隔。她停手就停止发箭。正常踩板仍按原设置联动。\n反击会暴露墙弩。盗贼躲开后会尝试先拆弩，再回来拆板。"
const LIMITS := {"delay":[0, Layout.MAX_DELAY], "shots":[1, Layout.MAX_SHOTS], "interval":[1, Layout.MAX_INTERVAL]}

var editor
var target := {}
var current := 0
var rows := []
var controls := {}
var aim_row: HBoxContainer
var aim_buttons := {}
var priority_row: HBoxContainer
var priority_buttons := {}
var trigger: Trigger
var origin_label: Label
var title: Label
var defense_row: HBoxContainer
var counter_button: Button
var partner_button: OptionButton
var up: Button
var down: Button
var back: Button
var note: Label
var play: Button
var counter_play: Button
var testing_counter := false
var counter_end := 0.0
var sim: G.Day
var floor_data := {}
var plate := {}
var dummies := []
var clock := 0.0


func _init(host):
	editor = host
	hide()
	add_theme_constant_override("separation", 6)
	var head := UI.row(self)
	UI.label(head, "触发顺序", 21, UI.GOLD, true)
	UI.space(head)
	back = UI.btn(head, "返回接线", leave, 96, 36, "quiet", 16)
	back.tooltip_text = "返回压力板，保留当前设置    [Esc]"
	trigger = Trigger.new(host)
	add_child(trigger)
	var table := UI.col(self, 3)
	var labels := UI.row(table, 0)
	UI.space(labels, 12, 0, false)
	UI.fit(UI.label(labels, "联动机关", 15, UI.DIM))
	_column(labels, "延迟")
	origin_label = _column(labels, "踩板后")
	UI.space(labels, 10, 0, false)
	for i in Layout.LIMIT:
		var button := UI.btn(table, "", select.bind(i), 0, 39)
		var row := UI.contents(button, 8)
		row.add_theme_constant_override("separation", 0)
		UI.space(row, 32, 0, false)
		var nameplate := UI.fit(UI.label(row, "", 17, UI.TEXT, true))
		rows.append({"button":button, "nameplate":nameplate, "delay":_column(row), "at":_column(row)})
		button.draw.connect(_badge.bind(button, i))
	UI.rule(self)
	var line := UI.row(self, 4)
	title = UI.label(line, "", 17, UI.TEXT, true)
	UI.space(line)
	up = UI.btn(line, "上移", _change.bind({"move":-1}), 52, 31, "", 16)
	down = UI.btn(line, "下移", _change.bind({"move":1}), 52, 31, "", 16)
	defense_row = UI.row(self, 5)
	UI.label(defense_row, "防拆", 16, UI.TEXT, true)
	UI.space(defense_row)
	counter_button = UI.btn(defense_row, "", _toggle_counter, 108, 32, "quiet", 15)
	counter_button.tooltip_text = COUNTER_TIP
	partner_button = OptionButton.new()
	partner_button.custom_minimum_size = Vector2(117, 32)
	partner_button.focus_mode = Control.FOCUS_NONE
	partner_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	partner_button.add_theme_font_size_override("font_size", 15)
	partner_button.add_theme_font_override("font", UI.strong)
	partner_button.get_popup().add_theme_stylebox_override("panel", UI.box(UI.BASE, UI.EDGE, 5, 6, 6))
	partner_button.item_selected.connect(_choose_partner)
	defense_row.add_child(partner_button)
	aim_row = UI.row(self, 5)
	UI.label(aim_row, "瞄准", 16, UI.TEXT, true)
	UI.space(aim_row)
	for key in AIM_LABELS:
		var b := UI.btn(aim_row, "", _aim.bind(key), 88 if key == "zone" else 66, 34, "quiet", 16)
		b.text = AIM_LABELS[key]
		b.tooltip_text = AIM_TIPS[key]
		aim_buttons[key] = b
	priority_row = UI.row(self, 4)
	UI.label(priority_row, "优先", 16, UI.TEXT, true)
	UI.space(priority_row)
	for key in Layout.PRIORITIES:
		var caption: String = Layout.PRIORITIES[key]
		var b := UI.btn(priority_row, "", _priority.bind(key), caption.length() * 15 + 16, 32, "quiet", 15)
		b.text = caption
		b.tooltip_text = PRIORITY_TIPS[key]
		priority_buttons[key] = b
	_setting("delay", "延迟")
	_setting("shots", "连射")
	_setting("interval", "箭间隔")
	note = UI.para(self, "", 15, UI.DIM)
	UI.space(self).size_flags_vertical = UI.GROW
	var previews := UI.row(self, 6)
	play = UI.btn(previews, "试放联动", _toggle_preview, 0, 44, "mint")
	play.size_flags_horizontal = UI.GROW
	play.icon = UI.glyph("play", UI.MINT)
	play.tooltip_text = "在空房间里模拟踩板，不消耗手牌，不改变探险进度"
	counter_play = UI.btn(previews, "试放反击", _toggle_preview.bind(true), 117, 44, "mint", 17)
	counter_play.tooltip_text = "模拟盗贼在入口一侧拆板，观察她躲箭后能否靠近反击的墙弩。实战站位可能不同。"


func _ready():
	set_process(false)


func _column(parent: Control, caption := "") -> Label:
	var label := UI.label(parent, caption, 16, UI.DIM, false, UI.RIGHT)
	label.custom_minimum_size.x = 69
	return label


func _setting(key: String, caption: String):
	var row := UI.row(self, 5)
	UI.label(row, caption, 16, UI.TEXT, true)
	UI.space(row)
	var field := {"row":row, "buttons":{}}
	for change in ([-10, -1, 0, 1, 10] if key == "delay" else [-1, 0, 1]):
		if not change:
			field.value = UI.label(row, "", 18, UI.LIGHT, true, UI.CENTER)
			field.value.custom_minimum_size.x = 68
			continue
		var big := absi(change) == 10
		var button := UI.btn(row, "", _adjust.bind(key, change), 37 if big else 33, 32, "quiet" if big else "", 17 if big else 21)
		button.text = ("−" if change < 0 else "+") + ("1" if big else "")
		button.tooltip_text = ("减少" if change < 0 else "增加") + (" 1 支" if key == "shots" else (" 1 秒" if big else " 0.1 秒"))
		field.buttons[change] = button
	controls[key] = field


func open():
	editor._wire_mode("")
	editor.side_list.hide()
	show()
	select(0)
	editor._hint()


func leave():
	stop()
	hide()
	editor.side_list.show()
	editor._hint()


func select(i: int):
	target = editor.entries[editor.selected].links[i]
	refresh(editor.entries[editor.selected].links)
	editor._hint()


func _aim(key: String):
	if target.get("aim", "contact") == key:
		return
	var changes := {"aim":key}
	if key == "zone" and trigger.mode == null:
		changes.pair = trigger.pairs[trigger.options.selected]
	_change(changes)


func _priority(key: String):
	if key != target.get("priority", "nearest"):
		_change({"priority":key})


func _toggle_counter():
	_change({"counter":not target.get("counter", false)})


func _choose_partner(item: int):
	var other := partner_button.get_item_id(item) - 1
	if other != target.get("partner", -1):
		_change({"partner":other})


func _partners(links: Array):
	partner_button.clear()
	partner_button.add_item("互保 关", 0)
	for i in links.size():
		if i == current or links[i].kind != "bow":
			continue
		partner_button.add_item("互保 %d 号" % (i + 1), i + 1)
		if links[i].has("partner") and links[i].partner != current:
			partner_button.get_popup().set_item_tooltip(partner_button.item_count - 1,
					"将解除它与 %d 号的互保" % (links[i].partner + 1))
	partner_button.disabled = partner_button.item_count == 1
	partner_button.tooltip_text = "再接一架墙弩就能互相保护。" if partner_button.disabled else PARTNER_TIP
	partner_button.select(partner_button.get_item_index(target.get("partner", -1) + 1))
	_highlight(partner_button, target.has("partner"))


func hint() -> String:
	if testing_counter:
		if plate.has("covered"):
			if counter_end:
				return "盗贼拆掉了压力板。" if plate.disarmed else "盗贼没找到安全的拆除路线，绕开了这块板。压力板仍然有效。"
			return "盗贼动手拆弩，搭档立即反击。若两架弩都能掩护对方，她会放弃拆板。"
		return "模拟盗贼在板旁动手。躲开后，她会找路拆掉反击的墙弩，再返回压力板。绿勾表示墙弩已失效。"
	if target.get("kind") != "bow" or (trigger.mode is int and trigger.mode > editor.game.day.team.size()):
		return trigger.hint()
	if target.has("partner"):
		var other: Dictionary = editor.entries[editor.selected].links[target.partner]
		var tip := "%d 号和 %d 号互保。盗贼动手拆其中一架，另一架就瞄准她。" % [current + 1, target.partner + 1]
		if not target.get("counter", false) and not other.get("counter", false):
			return tip + "给其中一架开启「拆板反击」，盗贼才会发现它。"
		return tip + "墙和关上的铁门能挡箭。"
	if target.get("counter", false):
		return "拆这块板时立即射盗贼，停手就停射。踩板时仍按「%s」瞄准。" % AIM_LABELS[target.get("aim", "contact")]
	var aim: String = target.get("aim", "contact")
	if aim == "zone":
		return PRIORITY_TIPS[target.get("priority", "nearest")] + "每箭只选蓝区内看得见的人。"
	var tip: String = AIM_TIPS[aim]
	if trigger.pairs.is_empty():
		return tip + "接上两扇能围出区域的铁门即可瞄准门间勇者。"
	return tip + "箭离弦后直飞，墙和铁门能挡箭。"


func _adjust(key: String, change: int):
	var old: int = target.get(key, Layout.DEFAULTS[key])
	_change({key:clampi(old + change, LIMITS[key][0], LIMITS[key][1])})


func _change(changes: Dictionary):
	editor._edit_link(current, changes)


func _badge(button: Button, i: int):
	if not visible or not button.visible:
		return
	var item: Dictionary = rows[i]
	var tint: Color = item.tint
	var center := Vector2(22, button.size.y * 0.5)
	button.draw_circle(center, 11, tint)
	button.draw_string(UI.strong, center + Vector2(-10, 6), str(i + 1), UI.CENTER, 20, 16, UI.INK)
	if sim and (item.guarding if testing_counter else sim.time + 0.00001 >= item.start):
		var width := button.size.x - 10
		button.draw_line(Vector2(5, button.size.y - 2), Vector2(width + 5, button.size.y - 2), tint, 2)


func _highlight(button: Button, active: bool):
	button.add_theme_color_override("font_color", UI.GOLD if active else UI.DIM)
	button.add_theme_color_override("font_hover_color", UI.GOLD if active else UI.LIGHT)
	var pad := 10 if button is OptionButton else 0
	button.add_theme_stylebox_override("hover", UI.box(Color("#584332") if active else UI.PANEL, UI.GOLD if active else UI.DIM, 5, pad))
	button.add_theme_stylebox_override("normal", UI.box(Color("#483629") if active else UI.BASE, UI.GOLD if active else UI.EDGE, 5, pad))


func refresh(links: Array):
	if not links:
		leave()
		return
	current = maxi(0, Layout.find_target(links, target))
	target = links[current]
	var condition = editor.entries[editor.selected].get("condition")
	var conditional := condition != null
	trigger.refresh(links, condition, target)
	# Reserve space for the longest controls on this plate. Switching
	# between a bow and a gate must not move the numbered rows or the tray.
	var height_budget := links.size() + int(conditional)
	var row_height: int = {5:33, 6:29, 7:26}.get(height_budget, 39)
	add_theme_constant_override("separation", 2 if height_budget >= 6 else (4 if height_budget >= 5 else 6))
	aim_row.visible = target.kind == "bow"
	defense_row.visible = aim_row.visible
	counter_button.visible = aim_row.visible
	if aim_row.visible:
		_partners(links)
		var guarding: bool = target.get("counter", false)
		counter_button.text = "拆板反击 开" if guarding else "拆板反击 关"
		_highlight(counter_button, guarding)
		for key in aim_buttons:
			var button: Button = aim_buttons[key]
			var active: bool = key == target.get("aim", "contact")
			button.disabled = key == "zone" and trigger.pairs.is_empty()
			button.tooltip_text = "请先连接两扇能围出区域的铁门" if button.disabled else AIM_TIPS[key]
			_highlight(button, active)
	priority_row.visible = target.get("aim") == "zone"
	if priority_row.visible:
		for key in priority_buttons:
			_highlight(priority_buttons[key], key == target.get("priority", "nearest"))
	origin_label.text = "关门后" if conditional else "踩板后"
	var times := Layout.start_times(links, condition)
	if not sim:
		_preview_buttons(links)
	play.tooltip_text = "假设人数已达标，在空房间里从关门开始试放" if conditional else "在空房间里模拟踩板，不消耗手牌，不改变探险进度"
	if links.any(func(link): return link.get("aim") == "zone"):
		play.tooltip_text = "在蓝区放入移动靶，演示每箭瞄准和直线飞行。试放不改变探险进度。"
	for i in rows.size():
		var item: Dictionary = rows[i]
		var b: Button = item.button
		b.visible = i < links.size()
		if not b.visible:
			continue
		b.custom_minimum_size.y = row_height
		var link: Dictionary = links[i]
		var tint: Color = Wire.COLORS[link.kind]
		var shots: int = link.get("shots", 1)
		var delay: int = link.get("delay", 0)
		item.start = times[i] * 0.1
		item.guarding = link.get("counter", false)
		item.tint = tint
		var nameplate: String = "反击弩" if item.guarding else Wire.NAMES[link.kind]
		b.tooltip_text = AIM_TIPS[link.get("aim", "contact")] if link.kind == "bow" else ""
		if link.get("aim") == "zone":
			var priority: String = link.get("priority", "nearest")
			nameplate += "·" + SHORT_PRIORITY[priority]
			b.tooltip_text += PRIORITY_TIPS[priority]
		if item.guarding:
			b.tooltip_text += "\n" + COUNTER_TIP
		if link.has("partner"):
			b.tooltip_text += "\n与 %d 号墙弩互保" % (link.partner + 1)
		var compact: bool = item.guarding and link.get("aim") == "zone"
		var font_size := 15 if link.get("aim") == "zone" else 17
		item.nameplate.add_theme_font_size_override("font_size", 14 if compact else font_size)
		item.nameplate.text = nameplate
		if shots > 1:
			item.nameplate.text += ("×%d" if compact else " ×%d") % shots
		item.nameplate.add_theme_color_override("font_color", tint)
		item.delay.text = "+%.1f 秒" % (delay * 0.1) if delay else ("同时" if i else "立即")
		if conditional and i < 2:
			item.delay.text = "同步关门" if trigger.timeout else "达标即关"
		item.at.text = "%.1f 秒" % item.start
		item.at.add_theme_color_override("font_color", UI.LIGHT)
		var face := UI.PANEL.lerp(tint, 0.16 if current == i else 0.0)
		var outline := UI.MINT if target.get("partner", -1) == i else UI.EDGE
		b.add_theme_stylebox_override("normal", UI.box(face, tint if current == i else outline, 6))
		b.add_theme_stylebox_override("hover", UI.box(face.lightened(0.09), tint, 6))
		b.queue_redraw()
	title.text = "%d 号%s" % [current + 1, Wire.NAMES[target.kind]]
	title.add_theme_color_override("font_color", Wire.COLORS[target.kind])
	var paired := conditional and current < 2
	up.visible = not paired
	down.visible = not paired
	up.disabled = current <= (2 if conditional else 0)
	down.disabled = current == links.size() - 1
	for key in controls:
		var field: Dictionary = controls[key]
		field.row.visible = not paired and (key == "delay" or target.kind == "bow")
		var value: int = target.get(key, Layout.DEFAULTS[key])
		field.value.text = "%d 支" % value if key == "shots" else "%.1f 秒" % (value * 0.1)
		var single: bool = key == "interval" and target.get("shots", 1) == 1
		field.row.modulate.a = 0.45 if single else 1.0
		for delta in field.buttons:
			field.buttons[delta].disabled = single or value == LIMITS[key][0 if delta < 0 else 1]
	note.visible = not (target.kind == "bow" and height_budget >= (4 if priority_row.visible else 5))
	if paired:
		var party := "全队进入蓝色区域" if condition is String else "蓝色区域内满 %d 人" % condition
		var deadline := "或踩板后等满 %.1f 秒" % (trigger.timeout * 0.1) if trigger.timeout else ""
		note.text = "%s%s，两扇门一起关闭 3 秒。门下有人时暂缓落闸。后续延迟从关门时算起。" % [party, deadline]
		return
	var origin := "从踩板时开始计时。" if not current else "从上一步启动时计时。"
	if conditional and current == 2:
		origin = "从两扇门关上时计时。"
	note.text = origin + {"gate":"门下有人时暂缓落闸，关门持续 3 秒。", "gas":"喷雾持续 4 秒，遇墙或关上的铁门会被挡住。",
			"bow":"试放时用移动靶演示逐箭瞄准。" if target.get("aim") == "zone" else "箭离弦后沿直线飞行。"}[target.kind]


func _preview_buttons(links: Array):
	counter_play.visible = links.any(func(link): return link.get("counter", false))
	play.text = "试放联动" if trigger.mode == null or counter_play.visible else "试放达标后的联动"


# Tick only the test room's devices and practice targets.
func _toggle_preview(guarding := false):
	if sim:
		stop()
		return
	sim = G.Day.new(editor.draft)
	floor_data = sim.map[editor.index]
	floor_data.mobs.clear()
	for spike in floor_data.spikes:
		if spike.key == editor.selected:
			plate = spike
			break
	var hero: Dictionary = sim.team[0]
	hero.at = editor.index
	hero.local_pos = plate.pos
	sim.sound.connect(_sound)
	testing_counter = guarding
	counter_play.hide()
	if testing_counter:
		Practice.prepare_thief(sim, editor.index, plate, editor.route)
	else:
		dummies = Practice.prepare(sim, editor.index, plate)
		G.Day.Wires.trigger(sim, hero, editor.index, plate, G.stats("trap", editor.draft.levels.trap), true)
	editor._hint()
	clock = 0.0
	set_process(true)
	_process(0)


func _sound(key: String):
	if key != "coin" and (not dummies or key in ["plate", "gate", "bow", "poison"]):
		editor.game.audio.play(key)


func stop():
	if not sim:
		return
	set_process(false)
	_preview_buttons(plate.links)
	sim = null
	floor_data = {}
	plate = {}
	dummies = []
	testing_counter = false
	counter_end = 0.0
	editor._hint()
	for item in rows:
		item.button.queue_redraw()


func _practice_step(dt: float):
	var thief: Dictionary = sim.team[0]
	if G.Day.Effects.tick(sim, thief, dt) or (thief.has("evade") and G.Day.Escape.tick(sim, thief, dt)):
		return
	var known: bool = plate.has("covered")
	if plate.disarmed or not G.Day.Scout.think(sim, thief, dt):
		counter_end = sim.time + 1.0
	if counter_end or known != plate.has("covered"):
		editor._hint()


func _process(dt: float):
	clock += dt
	while clock >= editor.game.STEP:
		clock -= editor.game.STEP
		sim.time += editor.game.STEP
		Practice.move(dummies, sim.time)
		G.Day.Wires.tick(sim, editor.index, editor.game.STEP)
		if testing_counter and not counter_end:
			_practice_step(editor.game.STEP)
	play.text = "停止试放    %.1f 秒" % sim.time
	for item in rows:
		if item.button.visible and absf(item.start - sim.time) < dt + 0.02:
			item.button.queue_redraw()
	if testing_counter and (not counter_end or sim.time < counter_end):
		return
	if not plate.has("next_in") and not floor_data.arrows and not floor_data.clouds and floor_data.gates.all(func(g): return not (g.p or g.pending or g.timer)) and floor_data.bows.all(func(b): return not b.p):
		stop()


func draw_clouds(stage: Control):
	for t in dummies:
		if t.first:
			Layout.GateZone.draw(stage, t.area, editor.zoom)
	for cloud in floor_data.clouds:
		if cloud.get("revision", -1) != floor_data.danger_rev:
			cloud.revision = floor_data.danger_rev
			cloud.area = G.Maze.sight(floor_data, cloud.pos, cloud.radius)
		Art.cloud(stage, cloud.area, cloud.pos, cloud.timer, sim.time)


func _thief_label(thief: Dictionary) -> String:
	if thief.has("evade"):
		return "躲避"
	if plate.disarmed:
		return "已拆板"
	if not thief.has("job"):
		return "绕开"
	if not thief.disarming:
		return "前往墙弩" if thief.job.get("kind") == "bow" else "返回"
	var action := "拆弩" if thief.job.get("kind") == "bow" else ("拆板" if is_same(thief.job, plate) else "拆除")
	return "%s %d%%" % [action, floori(100 * thief.job.work)]


func draw_devices(stage: Control):
	for gate in floor_data.gates:
		Art.gate(stage, gate.a, gate.b, gate.p)
	if testing_counter:
		var thief: Dictionary = sim.team[0]
		var label := _thief_label(thief)
		var p: Vector2 = (thief.local_pos - Vector2(34, 34)).round()
		Art.practice_target(stage, thief.local_pos)
		stage.draw_rect(Rect2(p - Vector2(0, 13), Vector2(68, 18)), UI.BASE)
		stage.draw_string(UI.strong, p, label, UI.CENTER, 68, 13, UI.RED if plate.disarmed else UI.MINT)
	for t in dummies:
		Art.practice_target(stage, t.actor.local_pos)
		if t.label:
			var p: Vector2 = (t.actor.local_pos - Vector2(16, 32)).round()
			stage.draw_rect(Rect2(p - Vector2(0, 12), Vector2(32, 16)), UI.BASE)
			stage.draw_string(UI.strong, p, t.label, UI.CENTER, 32, 12, UI.SKY if t.actor.kind == "rogue" else UI.RED)
	for bow in floor_data.bows:
		if bow.disarmed:
			Art.disabled_bow(stage, bow.pos)
			continue
		Art.bow(stage, bow.pos, bow.aim, bow.p)
		if bow.has("mark"):
			if testing_counter or (dummies.size() > 1 and Layout.same_target(bow, target)):
				stage.draw_dashed_line(bow.pos - Art.HEIGHT, bow.mark - Art.HEIGHT, Color(UI.GOLD, bow.p), 1.5, 4.0)
			Art.reticle(stage, bow.mark, bow.p)
	for arrow in floor_data.arrows:
		Art.arrow(stage, arrow.pos, arrow.dir)
