extends RefCounted

const UI = preload("res://ui.gd")
const G = preload("res://game.gd")
const Art = preload("res://art/sprites.gd")
const Types = preload("res://trap_types.gd")
const Traps = preload("res://art/trap_signals.gd")
const Town = G.Town

var game
var turn: Label
var phase: Label
var wallet: Label
var target: Label
var progress: ColorRect
var audio: Button
var leave_trial: Button
var switch_mode: Button
var town_menu: Button
var rewind: Button
var crews := []
var party: VBoxContainer
var tray: VBoxContainer
var hint: Label
var toast: PanelContainer
var message: Label
var team_buttons := []
var tools := {}
var cards := {}
var go: Button
var ring: Button
var pause: Button
var speed: Button
var earnings: Label
var choice: Label
var zoom_out: Button
var zoom_in: Button

func _init(root, board: Control):
	game = root
	var stack := UI.col(root,0)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_header(stack)
	var field := Control.new()
	field.size_flags_vertical = UI.GROW
	stack.add_child(field)
	field.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	party = UI.col(field,9)
	party.position = Vector2(20,17)

	var zoom := UI.row(field,5)
	zoom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	zoom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	zoom.offset_right = -19
	zoom.offset_bottom = -15
	zoom_out = UI.btn(zoom,"−",game.zoom.bind(-0.35),43,40,"quiet",22)
	UI.btn(zoom,"全景",game.cancel,76,40,"quiet",17).tooltip_text = "退出当前工具并返回全景  [Esc]"
	zoom_in = UI.btn(zoom,"＋",game.zoom.bind(0.35),43,40,"quiet",21)

	var center := CenterContainer.new()
	field.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = -68
	center.offset_bottom = -8
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast = UI.panel(center,UI.box(Color("#081122ed"),Color("#455674"),5,17,8))
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message = UI.label(toast,"",18,UI.LIGHT,true)
	toast.hide()

	UI.rule(stack,Color("#465570"),0,2)
	var bottom := UI.panel(stack,UI.box(UI.BASE,UI.CLEAR,0,22,16))
	tray = UI.col(bottom,11)

func _header(stack):
	var band := UI.panel(stack, UI.box(Color("#101b30"),UI.CLEAR,0,21,13))
	var r := UI.row(band,11)
	UI.art(r, Art.portrait("bell"),40)
	var title := UI.label(r,"勇闯地下城",29,UI.GOLD)
	title.add_theme_font_override("font",UI.title_font)
	UI.space(r,10,0,false)
	UI.rule(r,Color("#635443"),2,24).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.space(r,6,0,false)
	turn = UI.label(r,"",21,UI.LIGHT,true)
	phase = UI.label(r,"",17,UI.MINT)
	leave_trial = UI.btn(r,"结束试玩",game.end_trial,114,39,"mint",16)
	leave_trial.hide()
	switch_mode = UI.btn(r,"冒险者小镇",game.toggle_town,123,39,"mint",16)
	town_menu = UI.btn(r,"小镇公会",game.open_town,110,39,"mint",16)
	UI.space(r)
	var meter := UI.col(r,5)
	meter.alignment = BoxContainer.ALIGNMENT_CENTER
	target = UI.label(meter,"",16,UI.DIM,true)
	var bg := UI.rule(meter,Color("#34425a"),200,5)
	progress = UI.rule(bg,UI.GOLD)
	progress.anchor_bottom = 1
	UI.space(r,14,0,false)
	UI.art(r,Art.portrait("coin"),31)
	wallet = UI.label(r,"",24,UI.GOLD,true)
	wallet.custom_minimum_size.x = 90
	wallet.tooltip_text = "可用于升级房间和怪物的金币"
	wallet.mouse_filter = Control.MOUSE_FILTER_PASS
	audio = UI.btn(r,"音效 关",game.toggle_audio,92,39,"quiet",16)
	UI.btn(r,"玩法",game.guide,76,39,"quiet",16)
	UI.rule(stack,Color("#534633"),0,2)

func rebuild():
	team_buttons.clear()
	crews.clear()
	tools.clear()
	cards.clear()
	UI.remove_children(party)
	UI.remove_children(tray)
	party.size = Vector2.ZERO
	if game.u.mode != "report":
		_party()
	match game.u.mode:
		"plan": _plan()
		"play": _play()
		"report": _report()
	refresh()

func _party():
	if game.s.has("town"):
		_town_party()
		return
	var playing: bool = game.u.mode == "play"
	for h in game.day.team:
		var b := UI.btn(party,"",game.select_hero.bind(h.i),195,71,"quiet")
		b.tooltip_text = "%s  ·  %s\n%s" % [h.name, h.route,h.skill]
		b.tooltip_text += "\n点击跟随并选为庇护目标" if playing else "\n点击预览路线"
		var inside := UI.contents(b,5,2 if playing else 6)
		UI.rule(inside,h.color,3)
		UI.art(inside,Art.portrait(h.kind),55)
		var col := UI.col(inside,0,true)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		var n := UI.row(col,5)
		UI.label(n,("★" if h.elite else "")+h.name,18,h.color,true)
		var level := UI.fit(UI.label(n,"",14,UI.DIM,false,UI.RIGHT))
		var stats := UI.row(col,5)
		UI.art(stats,UI.glyph("heart",Color("#fa847b")),15)
		var hp := UI.label(stats,"",16,UI.LIGHT,true)
		UI.space(stats,2,0,false)
		UI.art(stats,UI.glyph("attack",UI.GOLD),15)
		var atk := UI.label(stats,"",16,UI.LIGHT,true)
		var timers := UI.row(col,7)
		var slow := UI.label(timers,"",13,Traps.HUES.ice,true)
		var poison := UI.label(timers,"",13,Traps.HUES.poison,true)
		timers.hide()
		var normal := UI.box(Color("#0b162cea"), Color(h.color,0.40),6)
		var active := UI.box(Color("#132537").lerp(h.color,0.18),h.color,6)
		b.add_theme_stylebox_override("hover",active)
		team_buttons.append({"button":b,"hp":hp,"atk":atk,"level":level,"normal":normal,"active":active,
			"timers":timers,"slow":slow,"poison":poison})
	if not playing:
		var forecast := UI.btn(party,"来访预告" if game.rehearsal else "来访预告  ·  试玩",game.forecast,195,39,"quiet",16)
		forecast.icon = UI.glyph("flag",UI.GOLD)
		forecast.tooltip_text = "查看勇者能力与未来回合的队伍" if game.rehearsal else "可任选一队试玩，额外提供 100 金，不影响存档"

func _town_party():
	var groups: int = game.s.town.orders.size()
	var scroller := ScrollContainer.new()
	scroller.custom_minimum_size = Vector2(221,mini(groups*132,510 if game.u.mode=="plan" else 649))
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	party.add_child(scroller)
	var list := UI.col(scroller,8)
	for g in groups:
		var tint := Town.color(g)
		var box := UI.panel(list,UI.box(Color("#0b162cf7"),Color(tint,0.46),6,7,6))
		var stack := UI.col(box,4)
		var header := UI.row(stack,4)
		UI.label(header,Town.PARTIES[g]+"队",16,tint,true)
		UI.space(header)
		var status := UI.label(header,Town.ORDERS[game.s.town.orders[g]],15,UI.DIM)
		var row := UI.row(stack,4)
		var buttons := []
		for j in Town.SIZE:
			var h: Dictionary = game.day.team[g*3+j]
			var b := UI.btn(row,"",game.select_hero.bind(h.i),59,80)
			b.tooltip_text = "%s  ·  %s  Lv.%d  ·  %s\n%s\n%s"%[h.name,G.HEROES[h.kind].name,h.level,h.trait,h.skill,
				"跟随并选为庇护目标" if game.u.mode=="play" else "预览全队路线"]
			var body := UI.col(UI.contents(b,1,1),0,true)
			body.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.art(body,Art.portrait(h.kind),36)
			var nameplate := UI.label(body,h.name,14,UI.LIGHT,true,UI.CENTER)
			nameplate.clip_text = true
			nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var hp := UI.label(body,"",13,UI.MINT,true,UI.CENTER)
			hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var normal := UI.box(Color("#17243a"),UI.EDGE,4)
			var active := UI.box(Color("#24445d"),tint,4)
			b.add_theme_stylebox_override("hover",active)
			buttons.append({"b":b,"hp":hp,"normal":normal,"active":active})
		crews.append({"buttons":buttons,"status":status})

func _update_crews(playing: bool):
	for g in crews.size():
		var crew: Dictionary = crews[g]
		var active := 0
		var done := 0
		var alive := 0
		for j in Town.SIZE:
			var h: Dictionary = game.day.team[g*3+j]
			var f: Dictionary = crew.buttons[j]
			var on: bool = game.focus==h.i if playing else game.u.path==h.i
			f.b.add_theme_stylebox_override("normal",f.active if on else f.normal)
			f.hp.text = ("离开" if h.hp else "倒下") if playing and h.done else "%d/%d"%[h.hp,h.max]
			f.hp.add_theme_color_override("font_color",UI.RED if h.hp*2<=h.max else UI.MINT)
			active += int(h.alpha>0)
			done += int(h.done)
			alive += int(h.hp>0)
		if playing:
			var title: String = Town.ORDERS[game.s.town.orders[g]]
			crew.status.text = title+" · "+("%d 人归还"%alive if done==3 else ("在途" if active+done>0 else "待命"))

func _plan():
	var s: Dictionary = game.s
	var bar := UI.row(tray,9)
	var upgrade := UI.btn(bar,"金币升级",game.show_upgrade,162,51,"mint",20)
	upgrade.icon = UI.glyph("upgrade",UI.MINT)
	upgrade.tooltip_text = "升级所有同类房间或怪物  [U]"
	var decorate := UI.btn(bar,"房内布置",game.set_tool.bind("decor"),152,51,"mint",19)
	decorate.icon = UI.glyph("decor",UI.MINT)
	decorate.tooltip_text = "选择房间，摆放物件和安排哨位  [D]"
	if game.u.tool == "decor":
		decorate.add_theme_stylebox_override("normal", UI.box(Color("#2d5260"), UI.GOLD))
	tools.decor = decorate
	UI.space(bar,3,0,false)
	for info in [["move","移动"],["road","修路"],["erase","拆路"],["take","收回"],["undo","撤销"],["clear","清空"]]:
		var key: String = info[0]
		var cb: Callable = game.set_tool.bind(key)
		if key == "undo":
			cb = game.undo
		if key == "clear":
			cb = game.clear_board
		var b := UI.btn(bar,info[1],cb,101,48,"" if key not in ["undo","clear"] else "quiet")
		b.icon = UI.glyph(key,UI.DIM)
		if key == "undo":
			b.disabled = game.history.is_empty()
			b.tooltip_text = "撤销本轮上一步，包括金币升级  [Ctrl + Z]"
		if key == game.u.tool:
			b.add_theme_stylebox_override("normal",UI.box(Color("#2d5260"),UI.MINT))
		tools[key] = b
	UI.space(bar)
	var open: bool = not game.day.team[0].path.is_empty()
	go = UI.btn(bar,"开门探险" if open else "道路未通",game.start_day,275,51,"gold",22)
	if open:
		go.icon = UI.glyph("play",UI.INK)
		go.icon_alignment = UI.RIGHT
		go.add_theme_constant_override("h_separation",18)
	go.disabled = not open
	go.tooltip_text = "开始本回合探险  [空格]" if open else "修路连通入口与出口"
	var row := UI.row(tray,17)
	UI.label(row,"我的手牌",18,UI.GOLD,true)
	hint = UI.fit(UI.label(row,"",16,UI.DIM))
	var keys: Array = game.hand()
	var last := maxi(0,ceili(keys.size()/5.0)-1)
	game.page = clampi(game.page,0,last)
	if last:
		UI.btn(row,"‹",game.change_page.bind(-1),37,29,"quiet").disabled = game.page == 0
		UI.label(row,"%d / %d"%[game.page+1,last+1],16)
		UI.btn(row,"›",game.change_page.bind(1),37,29,"quiet").disabled = game.page == last
	var hand := UI.row(tray,12)
	hand.custom_minimum_size.y = 100
	if keys.is_empty():
		var empty := UI.panel(hand,UI.box(UI.PANEL,UI.EDGE),true)
		UI.label(empty,"手牌已放完　·　下一回合再抽两间房和两只怪物",18,UI.DIM,false,UI.CENTER)
	for k in keys.slice(game.page*5,(game.page+1)*5):
		var lvl: int = s.levels[k]
		var monster: bool = k in G.FOES
		var color := UI.PINK if monster else UI.MINT
		var bg := Color("#28213c") if monster else Color("#142d3b")
		var b := UI.btn(hand,"",Callable(),0,99)
		b.size_flags_horizontal = UI.GROW
		b.gui_input.connect(game.card_input.bind(k))
		var active: bool = game.u.selected == k
		b.add_theme_stylebox_override("normal", UI.box(bg.lightened(0.13) if active else bg, UI.GOLD if active else Color(color,0.38),6))
		b.add_theme_stylebox_override("hover",UI.box(bg.lightened(0.1),color,6))
		b.tooltip_text = "%s  ·  %d 级\n%s" % [G.label(k),lvl,G.detail(k,lvl)]
		if not monster:
			b.tooltip_text += "\n边长为 1 级的 %d%%　·　守卫位 %d" % [roundi(100 * G.room_scale(lvl)), G.guard_limit(lvl)]
		b.tooltip_text += "\n左键放置，右键升级"
		var c := UI.contents(b,9)
		UI.art(c,Art.portrait(k),80 if keys.size() <= 4 else 68)
		var v := UI.col(c,2,true)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var top := UI.row(v,5)
		UI.label(top,"怪物" if monster else "房间",14,color,true)
		UI.label(top,"·  Lv.%d"%lvl,14,color)
		UI.fit(UI.label(top,"×%d"%s.stock[k],16,UI.GOLD,true,UI.RIGHT))
		UI.label(v,G.label(k),20,UI.LIGHT,true)
		UI.fit(UI.label(v,G.summary(k,lvl),16))
		cards[k] = b
	for i in maxi(0,4-keys.size()):
		UI.space(hand)

func _play():
	var bar := UI.row(tray,10)
	if game.review:
		UI.btn(bar,"返回现场" if game.review.u.mode=="play" else "返回结算",game.end_review,144,49,"mint")
	else:
		UI.btn(bar,"返回布置",game.back,128,49,"quiet").tooltip_text = "放弃本次探险，不结算金币"
	pause = UI.btn(bar,"暂停",game.toggle_pause,109,49)
	pause.tooltip_text = "暂停或继续  [P]"
	speed = UI.btn(bar,"1×",game.change_speed,86,49)
	if game.s.has("town") and not game.review:
		rewind = UI.btn(bar,"回看 6 秒",game.review_last,126,49,"mint")
	earnings = UI.label(bar,"",22,UI.GOLD,true)
	UI.space(bar)
	choice = UI.label(bar,"",17,UI.DIM)
	ring = UI.btn(bar,"",game.bless,265,49,"gold",20)
	ring.icon = Art.portrait("bell")
	ring.add_theme_constant_override("icon_max_width",30)
	ring.tooltip_text = "全队每轮一次，抵挡下一击  [B]"
	hint = UI.label(tray,"",18,UI.TEXT)

func _report():
	var s: Dictionary = game.s
	var r: Dictionary = s.report
	var bar := UI.row(tray,15)
	var n := 0
	for hero in r.heroes:
		n += int(hero.hp > 0)
	UI.label(bar,"本轮收入  +%d 金"%r.gold,25,UI.GOLD,true)
	UI.label(bar,"  %d / %d 人平安离开"%[n,r.heroes.size()],18,UI.MINT,true)
	UI.space(bar)
	if s.has("town"):
		UI.label(bar,"声望 +%d　·　救援 %d 次"%[r.home.renown-s.town.renown,game.day.expedition.rescues],17,UI.SKY,true)
		UI.btn(bar,"战况回放",game.open_town,159,50,"mint")
		UI.btn(bar,"回镇过夜  ›",game.advance,216,50,"gold",21)
		UI.rule(tray)
		var highlights := UI.row(tray,8)
		for i in mini(3,r.home.news.size()):
			var text: String = r.home.news[i]
			var news := UI.fit(UI.label(highlights,text,16,UI.DIM))
			news.tooltip_text = text
			news.mouse_filter = Control.MOUSE_FILTER_PASS
		return
	if s.round == 5 and not game.rehearsal:
		UI.label(bar,"五轮挑战达成！" if s.earned >= 180 else "五轮挑战结束，仍可继续经营",19,UI.GOLD)
	UI.btn(bar,"结束试玩" if game.rehearsal else "下一回合  ·  抽牌  ›",game.advance,280,50,"gold",21)
	UI.rule(tray)
	for h in r.heroes:
		var line := UI.row(tray,9)
		UI.art(line,Art.portrait(h.kind),32)
		UI.label(line,h.name,18,UI.LIGHT,true).custom_minimum_size.x = 85
		UI.label(line,"剩 %d 血"%h.hp if h.hp else "倒下",16,UI.MINT if h.hp else UI.RED).custom_minimum_size.x = 88
		var log_line := UI.fit(UI.label(line,h.line,16,UI.TEXT))
		log_line.mouse_filter = Control.MOUSE_FILTER_PASS
		log_line.tooltip_text = h.line.replace(" · ","\n")
	if game.rehearsal:
		UI.label(tray,"本次试玩不计入营收，原局的手牌、金币和地图保持不变。",17,UI.DIM)
		return
	var next := UI.row(tray,9)
	UI.label(next,"下轮来访",17,UI.GOLD,true)
	for h in G.roster(s.round+1):
		UI.art(next,Art.portrait(h.kind),35)
		UI.label(next,("精英" if h.elite else "") + h.name,17,h.color,true)
	UI.space(next)
	UI.label(next,"下一轮可用 %d 金升级房间和怪物"%s.gold,17,UI.DIM)

func _activity(h: Dictionary) -> String:
	if h.has("group"):
		if h.done: return h.name+("已离开地牢" if h.hp else "倒下了")
		if h.alpha==0: return h.name+"正在入口集合"
		if h.has("shoot_since"): return h.name+"瞄准了地刺开关"
		if h.has("cover_for"):
			return h.name+("正在施法协助" if h.kind=="mage" else "正在举盾掩护")+game.day.team[h.cover_for].name
	if h.get("push_time", 0.0) > 0:
		return h.name + "被推板弹开"
	if h.has("evade"):
		if h.evade.kind == "bow":
			return h.name + "正在侧身躲箭"
		return h.name + "正在避开" + Types.NAMES[h.evade.kind]
	if h.disarming:
		var device: String = "墙弩" if h.job.get("kind") == "bow" else Types.NAMES[h.job.effect]
		return "%s正在拆除%s　·　%d%%" % [h.name, device, floori(h.pose_p * 100)]
	if h.has("disarm_route"):
		return h.name + ("正赶往反击的墙弩" if h.job.get("kind") == "bow" else "正返回压力板")
	if h.get("gate_wait", false):
		return h.name + "被铁门挡住，正等待开闸"
	if h.wait_trap:
		return h.name + "在安全处等盗贼拆除陷阱"
	if h.avoiding:
		return h.name + "正绕开小队标记的陷阱"
	var c: Dictionary = game.day.map[h.at]
	match h.phase:
		"combat":
			if c.walls and game.day.until > game.day.time and game.day.alert.begins_with("拐角伏击"):
				return game.day.alert
			if h.target_id >= 0:
				var m: Dictionary = c.mobs[h.target_id]
				var alive: int = c.mobs.filter(func(other): return other.hp > 0).size()
				return "%s 对战 %s　·　%d 名勇者，%d 只守卫" % [h.name, G.label(m.kind), c.fighters.size(), alive]
			if c.walls:
				return "%s 正在搜索迷宫　·　%d 只守卫等待伏击" % [h.name, c.mobs.filter(func(m): return m.phase == "ambush").size()]
		"explore":
			return h.name + "正在" + G.label(c.room) + "里探索"
		"extra_chest":
			return h.name + "正在打开加放的宝箱"
		"chest":
			if not c.open:
				return h.name + ("正在打开宝箱" if h.p < 0.54 else "从宝箱里取出武器")
		"shop":
			if h.p < 0.80:
				return h.name + ("在柜台付款" if h.p < 0.32 else ("接过药剂" if h.p < 0.58 else "喝下药剂"))
		"forge", "shrine", "spring":
			if h.p < 0.62:
				return h.name + {"forge":"正在锻造武器", "shrine":"在圣坛前祈福", "spring":"俯身取水"}[h.phase]
	if game.day.until > game.day.time:
		return game.day.alert
	return "%s　%s" % [h.name, h.skill]

func refresh():
	var s: Dictionary = game.s
	var u: Dictionary = game.u
	var playing: bool = u.mode == "play"
	turn.text = "第 %d 回合" % s.round
	phase.text = {"play":"已暂停" if game.paused else "探险中","plan":"布置中","report":"已结算"}[u.mode]
	wallet.text = "%d 金" % s.gold
	audio.text = "音效 开" if game.audio.enabled else "音效 关"
	leave_trial.visible = not game.rehearsal.is_empty()
	switch_mode.visible = not playing and not game.rehearsal
	switch_mode.text = "经典经营" if s.has("town") else "冒险者小镇"
	town_menu.visible = s.has("town") and u.mode!="report" and not game.review
	town_menu.text = "冒险见闻" if playing else "小镇公会"
	if s.has("town"):
		_update_crews(playing)
		turn.text = "第 %d 天"%s.round
		if game.review: phase.text = "回放中" if not game.paused else "回放暂停"
		var fame: int = s.report.home.renown if u.mode=="report" else s.town.renown
		target.text = "声望 %d    ·    药水 %d 瓶"%[fame,game.day.expedition.bottles]
		progress.get_parent().hide()
	elif game.rehearsal:
		target.text = "试玩中    ·    不保存进度"
		progress.get_parent().hide()
	elif s.round <= 5:
		target.text = "五轮营收    %d / 180 金" % s.earned
		progress.anchor_right = minf(1.0, s.earned/180.0)
		progress.get_parent().show()
	else:
		target.text = "累计营收   %d 金     ·     已送别 %d 人" % [s.earned,s.total]
		progress.get_parent().hide()
	zoom_in.disabled = u.zoom >= 2.7
	zoom_out.disabled = u.zoom <= 1 and u.follow < 0
	for i in team_buttons.size():
		var f: Dictionary = team_buttons[i]
		var h: Dictionary = game.day.team[i]
		var on: bool = game.focus == i if playing else u.path == i
		f.button.add_theme_stylebox_override("normal",f.active if on else f.normal)
		f.hp.text = str(h.hp)
		f.atk.text = str(h.atk)
		if not playing:
			f.level.text = "Lv.%d"%h.level
		else:
			var slow: float = h.get("frost", 0.0)
			var poison: float = h.get("poison", 0.0)
			f.timers.visible = h.hp > 0 and not h.done and (slow > 0 or poison > 0)
			if f.timers.visible:
				f.slow.visible = slow > 0
				f.poison.visible = poison > 0
				f.slow.text = "减速%d秒" % ceili(slow)
				f.poison.text = "中毒%d秒" % ceili(poison)
			var status := "护盾" if h.shield else ""
			var color := UI.DIM
			if h.done:
				status = "离开" if h.hp else "倒下"
			elif h.get("push_time", 0.0) > 0:
				status = "击退"
				color = Traps.HUES.push
			elif h.has("evade"):
				status = "躲避"
				color = UI.SKY
			elif h.disarming:
				status = "拆弩" if h.job.get("kind") == "bow" else "拆除"
				color = UI.MINT
			elif h.has("disarm_route"):
				status = "寻弩" if h.job.get("kind") == "bow" else "返回"
				color = UI.MINT
			elif h.get("gate_wait", false):
				status = "受困"
				color = UI.GOLD
			elif h.wait_trap:
				status = "等候"
				color = UI.GOLD
			elif h.avoiding:
				status = "绕行"
				color = UI.GOLD
			if status != f.level.text:
				f.level.text = status
				f.level.add_theme_color_override("font_color", color)
	if playing:
		var h: Dictionary = game.day.team[game.focus]
		pause.text = "继续" if game.paused else "暂停"
		speed.text = str(game.rate).trim_suffix(".0") + "×"
		earnings.text = "   本轮  +%d 金" % game.day.gold
		ring.disabled = not game.day.bell or h.done or h.hp <= 0 or h.phase == "exit" or h.shield
		ring.text = ("已有护盾" if h.shield else "庇护"+h.name) if game.day.bell else "本轮已摇铃"
		choice.text = "点击头像跟随勇者，每轮可摇铃一次"
		if s.has("town"):
			choice.text = "点击头像跟随　·　全场可庇护一次"
			if game.review:
				ring.hide()
				choice.text = "回放  %.1f / %.1f 秒　　现场已暂停"%[game.day.time,game.review.stop]
			else:
				rewind.disabled = game.day.time<0.1
		var activity := _activity(h)
		if not h.done and h.hp > 0:
			if h.get("frost", 0.0) > 0:
				activity += "　·　减速 %d%%  %.1f 秒" % [roundi(100 * (1.0 - Types.FROST_SPEED)), ceilf(h.frost * 10) * 0.1]
			if h.get("poison", 0.0) > 0:
				activity += "　·　中毒 %.1f 秒" % (ceilf(h.poison * 10) * 0.1)
		hint.text = ("已暂停　" if game.paused else "") + activity
		if s.has("town") and game.day.expedition.events:
			var latest: Dictionary = game.day.expedition.events[-1]
			if game.day.time-latest.time < 2.4 and not activity in latest.text:
				hint.text += "　　　"+latest.text
	if u.mode == "plan":
		hint.text = game.tip()

func show_message(value: String):
	toast.visible = not value.is_empty()
	message.text = value
