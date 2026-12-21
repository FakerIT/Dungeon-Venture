extends RefCounted

const UI = preload("res://ui.gd")
const G = preload("res://game.gd")
const Art = preload("res://art/sprites.gd")
const Guild = preload("res://guild.gd")

var game
var veil: ColorRect
var buy: Button
var upgrade_tabs := {}
var ok: Button
var close_button: Button
var actions := {}

func _init(root):
	game = root
	veil = UI.rule(root,Color("#030817c5"))
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.hide()
	veil.gui_input.connect(_dismiss)

func _dismiss(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		close()

func visible() -> bool:
	return veil.visible

func close():
	veil.hide()
	actions.clear()
	UI.remove_children(veil)
	upgrade_tabs.clear()
	game.hud.refresh()

func _frame(title: String, width: int, sub := "") -> VBoxContainer:
	actions.clear()
	game.drag.clear()
	game.card_drag.clear()
	game.u.hover = -1
	game.u.trail = []
	UI.remove_children(veil)
	veil.show()
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	var outline := UI.box(Color("#111d31"),Color("#897352"),9,27,22)
	outline.shadow_size = 15
	outline.shadow_color = Color("#03091390")
	var panel := UI.panel(center,outline)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size.x = width
	var stack := UI.col(panel,17)
	var top := UI.row(stack,13)
	UI.art(top,Art.portrait("bell"),32)
	var head := UI.label(top,title,26,UI.GOLD,true)
	head.add_theme_font_override("font",UI.title_font)
	UI.space(top)
	if sub:
		UI.label(top,sub,17,UI.DIM)
	close_button = UI.btn(top,"×",close,41,39,"quiet",26)
	close_button.tooltip_text = "关闭  [Esc]"
	UI.rule(stack,UI.EDGE)
	return stack

func confirm(title: String, text: String, action: String, callback: Callable):
	var body := _frame(title,625)
	UI.para(body,text,19,UI.TEXT)
	var row := UI.row(body)
	UI.space(row)
	UI.btn(row,"取消",close,110)
	ok = UI.btn(row,action,_confirmed.bind(callback),148,46,"gold")

func _confirmed(callback: Callable):
	close()
	callback.call()

func notice(title: String, text: String):
	var body := _frame(title,620)
	UI.para(body,text,19,UI.TEXT)
	UI.btn(body,"知道了",close,100,44,"gold")

func town(group := 0, seat := 0):
	Guild.show_town(self,group,seat)

func events():
	Guild.events(self)

func guide():
	var body := _frame("地牢经营手册",800)
	var lines := [
		["五轮赚到 180 金","勇者平安离开收 5 金，精英收 10 金。挑战按累计营收计算，花掉的金币仍计入目标。五轮后可一直经营。"],
		["布置地牢","点选或拖放手牌。每格放一间房，守卫可重复。移动会交换整格内容，收回先取最后放的守卫。拖动或连点两格可修路、拆路。"],
		["房内布置","按 D 选房，拖动设施与守卫。加放宝箱和陷阱消耗手牌，收回可返还。按 W 筑墙，E 拆墙。拐角处可埋伏守卫。"],
		["陷阱连锁","点陷阱可改装地刺、冰冻、毒雾、推板或压力板。按 R 转动推板，让它把勇者推向另一处机关。"],
		["压力板联动","连接铁门、墙弩或毒雾，点「顺序与延迟」设置时序。「门间勇者」可设选人优先级。「拆板反击」让弩在盗贼拆板时开火。两弩选「互保」，拆一架，另一架就射她。"],
		["侦查与躲避","勇者会绕开已知陷阱，中毒会跑出雾区，中箭会尝试侧移。离开毒雾仍会掉血。盗贼能拆除视线内的机关。金色叹号表示危险，绿勾表示本轮失效。"],
		["扩建房间","巢穴和 1 级房间可放 %d 只守卫。房间每次升级都会变大，升到 2、4、6 级时各增加一个守卫位，最多放 %d 只。" % [G.guard_limit(1), G.MAX_GUARDS]],
		["开门迎客","勇者同时出发，能并肩在房内战斗。点头像看路线，探险时点头像跟随。受击前可摇铃挡一次伤害，全队每轮一次。清完守卫才能使用房间，宝箱每轮只开一次，半血及以下才买药。"],
		["投资升级","结算后点「下一回合」，再点地图上的房间、怪物或「金币升级」。同类牌一起变强，升级会保留到本局结束。怪物从 2 级开始会反攻。"],
		["迁移旧存档","在旧网页的「玩法」中点击「导出至 Godot」，将下载的 JSON 文件拖进本窗口，确认后导入。"],
	]
	if game.s.has("town"):
		lines[0] = ["冒险者小镇","在公会更改委托、招募小队、补充药水。每人平安离开增加 1 声望，每次救援再加 2。活着回镇的勇者会成长，阵亡者由新人替补。"]
		lines[7] = ["并肩作战","游侠射停地刺，骑士和圣骑士掩护拆弩，法师缩短挡箭间隔。同队两人可合开未改装的无守卫圣坛。每队一份急救绷带。"]
		lines[8] = ["共享地牢","先来的队伍可以清怪、拆机关、拿走宝物。药水全场共用，半血及以下才购买，每夜到货 1 瓶。每天可摇铃一次。"]
		lines[9] = ["回看现场","点头像跟随。探险中点「冒险见闻」或结算后点「战况回放」跳到事件发生前。回放中原进度暂停。经典经营与小镇分开存档。"]
	for item in lines:
		var r := UI.row(body,18)
		var name := UI.label(r,item[0],18,UI.MINT,true)
		name.custom_minimum_size.x = 158
		name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		UI.para(r,item[1],17,UI.TEXT).size_flags_horizontal = UI.GROW
	UI.rule(body)
	UI.label(body,"空格  开门 / 暂停　　U  升级　　B  庇护　　Ctrl+Z  撤销　　Esc  返回　　F11  全屏",16,UI.DIM)
	var row := UI.row(body)
	if game.review:
		UI.btn(row,"结束回放",_confirmed.bind(game.end_review),133,45,"mint")
	elif not game.rehearsal:
		UI.btn(row,"重新开局",_ask_restart,133,45,"danger")
	else:
		UI.btn(row,"结束试玩",game.end_trial,133,45,"quiet")
	UI.space(row)
	UI.btn(row,"继续经营",close,173,45,"gold")

func _ask_restart():
	if game.s.has("town"):
		confirm("重建小镇","将重置小镇的地牢、金币、居民、声望和往事。经典经营进度会保留。","重建小镇",game.restart)
		return
	confirm("重新开局","将重置本局地图、金币、升级和所有手牌，从第一回合开始。","确认重开",game.restart)

func forecast(round_no: int):
	var body := _frame("来访预告",981,"点选回合查看阵容")
	var tabs := UI.row(body,8)
	for n in range(game.s.round,game.s.round+6):
		var tab := UI.btn(tabs,"第 %d 回合"%n,forecast.bind(n),0,46,"mint" if n==round_no else "quiet",17)
		tab.size_flags_horizontal = UI.GROW
	var roster := G.roster(round_no)
	var names := UI.col(body,8)
	names.custom_minimum_size.y = 384
	for h in roster:
		var panel := UI.panel(names,UI.box(UI.PANEL,Color(h.color,0.3),5,12,6))
		var r := UI.row(panel,13)
		UI.art(r,Art.portrait(h.kind),74)
		var identity := UI.col(r,2)
		identity.custom_minimum_size.x = 141
		identity.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.label(identity,("★ 精英" if h.elite else "")+h.name,20,h.color,true)
		UI.label(identity,"Lv.%d"%h.level,16,UI.DIM)
		var stats := UI.col(r,4)
		stats.alignment = BoxContainer.ALIGNMENT_CENTER
		stats.custom_minimum_size.x = 125
		_stat(stats,"heart",UI.RED,"生命   %d"%h.max)
		_stat(stats,"attack",UI.GOLD,"攻击   %d"%h.atk)
		UI.rule(r)
		var traits := UI.col(r,6)
		traits.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.label(traits,h.skill,18,UI.LIGHT,true)
		UI.label(traits,h.route,17,UI.DIM)
	UI.rule(body)
	UI.label(body,"勇者逐轮成长。第 3 轮扩为三人，第 5 轮出现精英，第 6 轮起每队四人。",17,UI.DIM)
	if not game.rehearsal:
		var trial := UI.row(body)
		UI.label(trial,"用当前地牢迎战，额外提供 100 金体验升级。试玩不影响存档。",17,UI.MINT)
		UI.space(trial)
		ok = UI.btn(trial,"试玩第 %d 回合"%round_no,game.try_party.bind(round_no),204,48,"gold",19)

func _stat(parent: Control, icon: String, tint: Color, text: String):
	var line := UI.row(parent,10)
	UI.art(line,UI.glyph(icon,tint),17)
	UI.label(line,text,17,UI.TEXT,true)

func _copies(c: Dictionary, k: String) -> int:
	if k in G.FOES:
		return G.foes(c).count(k)
	var copies := int(c.room == k)
	for piece in c.get("layout", {}).get("items", []):
		copies += int(piece.kind == k)
	return copies

func _count(k: String) -> int:
	var count := 0
	for c in game.s.cells:
		count += _copies(c,k)
	return count

func upgrade(selected: String, cell := -1, purchased := false):
	var s: Dictionary = game.s
	var body := _frame("金币升级",1050,"已放置、手牌和以后抽到的同类牌一起升级")
	var split := UI.row(body,24)
	var catalog := UI.col(split,10)
	catalog.custom_minimum_size.x = 474
	upgrade_tabs.clear()
	for group in [G.ROOMS,G.FOES]:
		var is_room: bool = group == G.ROOMS
		var tint := UI.MINT if is_room else UI.PINK
		UI.label(catalog,"房间" if is_room else "怪物",19,tint,true)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation",9)
		grid.add_theme_constant_override("v_separation",8)
		catalog.add_child(grid)
		for k in group:
			var b := UI.btn(grid,"",upgrade.bind(k,cell),232,76)
			var copies := _copies(s.cells[cell],k) if cell >= 0 else 0
			var on_tile := copies > 0
			var active: bool = selected == k
			var bg := Color("#1d3542") if is_room else Color("#2b2440")
			var line := UI.GOLD if active else (tint if on_tile else Color(tint,0.26))
			b.add_theme_stylebox_override("normal",UI.box(bg.lightened(0.10) if active else bg,line,6))
			b.add_theme_stylebox_override("hover",UI.box(bg.lightened(0.14),tint,6))
			upgrade_tabs[k] = b
			var r := UI.contents(b,7,5)
			UI.art(r,Art.portrait(k),59)
			var stack := UI.col(r,2,true)
			stack.alignment = BoxContainer.ALIGNMENT_CENTER
			var name := UI.row(stack,4)
			UI.label(name,G.label(k),18,UI.LIGHT,true)
			UI.fit(UI.label(name,"Lv.%d"%s.levels[k],15,tint,true,UI.RIGHT))
			var count := _count(k)
			var info := "本格 ×%d"%copies if on_tile else ("已放 %d"%count if count else ("手牌 ×%d"%s.stock[k] if s.stock[k] else "未持有"))
			var price := G.cost(s,k)
			var meta := UI.row(stack,4)
			UI.label(meta,info,15,tint if on_tile else UI.DIM)
			UI.fit(UI.label(meta,"%d 金"%price if price else "满级",15,UI.GOLD if price and s.gold>=price else UI.DIM,false,UI.RIGHT))
	var info_panel := UI.panel(split,UI.box(Color("#0a1426"),UI.EDGE,6,22,19),true)
	var desc := UI.col(info_panel,8 if selected == "trap" else 12)
	var level: int = s.levels[selected]
	var next_level: int = mini(level+1,G.MAX_LEVEL)
	var cost := G.cost(s,selected)
	var title := UI.row(desc,16)
	UI.art(title,Art.portrait(selected),92)
	var nameplate := UI.col(title,4,true)
	nameplate.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.label(nameplate,G.label(selected),26,UI.LIGHT,true)
	UI.label(nameplate,("已升至 " if purchased else "")+"Lv.%d"%level+"  /  %d"%G.MAX_LEVEL,17,UI.MINT if purchased else UI.GOLD,true)
	var bars := UI.row(desc,5)
	for i in G.MAX_LEVEL:
		var tick := UI.rule(bars,UI.GOLD if i < level else UI.EDGE,8,6)
		tick.size_flags_horizontal = UI.GROW
	var detail := G.detail(selected,level)
	if selected == "trap":
		detail = "五种陷阱共用等级。压力板可联动铁门、毒雾和墙弩。弩箭与地刺伤害相同。冰冻减速 %d%%，推板最多推出 %d。" % [roundi(100 * (1 - G.Types.FROST_SPEED)), G.Types.PUSH_DISTANCE]
	UI.para(desc,detail,17,UI.TEXT).custom_minimum_size.y = 62
	UI.rule(desc)
	var stat := G.stats(selected,level)
	var future := G.stats(selected,next_level)
	var key_names := {"hp":"生命","atk":"伤害" if selected in G.FOES or selected == "trap" else "攻击加成","heal":"吸血" if selected=="bat" else "治疗","ward":"护盾层数","gold":"收入"}
	if selected == "trap":
		key_names = {"atk":"地刺伤害", "frost":"冰冻时长", "poison":"毒雾总伤害", "gold":"每次触发收入"}
		stat.frost = "%.1f 秒" % G.Types.frost_seconds(level)
		future.frost = "%.1f 秒" % G.Types.frost_seconds(next_level)
		stat.poison = G.Types.poison_damage(level)
		future.poison = G.Types.poison_damage(next_level)
	if selected in G.ROOMS:
		key_names["scale"] = "房间边长（相对 1 级）"
		key_names["guards"] = "守卫位"
		var unlock := G.next_guard_level(level)
		if not unlock:
			key_names.guards += "（已达上限）"
		elif unlock > next_level:
			key_names.guards += "（%d 级扩容）" % unlock
		stat.scale = "%d%%" % roundi(G.room_scale(level) * 100)
		future.scale = "%d%%" % roundi(G.room_scale(next_level) * 100)
		stat.guards = G.guard_limit(level)
		future.guards = G.guard_limit(next_level)
	for prop in key_names:
		if not stat[prop] and not future[prop]:
			continue
		var r := UI.row(desc,15)
		UI.label(r,key_names[prop],18,UI.MINT if prop in ["scale", "guards"] else UI.DIM)
		UI.space(r)
		UI.label(r,str(stat[prop]),19,UI.LIGHT,true,UI.RIGHT).custom_minimum_size.x = 66
		if cost:
			UI.label(r,"→",18,UI.DIM)
			UI.label(r,str(future[prop]),19,UI.MINT if future[prop] != stat[prop] else UI.LIGHT,true,UI.RIGHT).custom_minimum_size.x = 66
	if selected in G.FOES and level == 1:
		UI.label(desc,"解锁反攻　·　每挨两击反击一次",16,UI.PINK,true)
	UI.space(desc).size_flags_vertical = UI.GROW
	var coins := UI.row(desc,8)
	UI.art(coins,Art.portrait("coin"),26)
	UI.label(coins,"持有 %d 金"%s.gold,17,UI.GOLD,true)
	UI.space(coins)
	if cost:
		UI.label(coins,("升级后剩 %d 金"%(s.gold-cost)) if s.gold >= cost else ("还差 %d 金"%(cost-s.gold)),16,UI.DIM if s.gold >= cost else UI.RED)
	buy = UI.btn(desc,("升至 Lv.%d     ·     %d 金"%[next_level,cost]) if cost else "已达最高级",game.purchase.bind(selected,cell),0,54,"gold",20)
	buy.disabled = not cost or s.gold < cost
	var bottom := UI.row(body)
	var footnote := "已放置 %d 张，手牌 %d 张。升级后，本轮开门前可撤销。"%[_count(selected),s.stock[selected]]
	if _count(selected) + s.stock[selected] == 0:
		footnote = "你还没有这张牌。升级后，抽到它时才会生效。"
	if purchased:
		footnote = "升级成功！所有%s都已升至 %d 级。"%[G.label(selected),level]
		if selected in G.ROOMS:
			footnote = "所有%s已扩建至 %d 级，每间可放 %d 只守卫。" % [G.label(selected), level, G.guard_limit(level)]
	UI.label(bottom,footnote,17,UI.MINT if purchased else UI.DIM)
	UI.space(bottom)
	if cell >= 0 and G.editable(s.cells[cell]):
		UI.btn(bottom,"布置这间房",_decorate.bind(cell),155,44,"mint")
	UI.btn(bottom,"返回布置",close,155,44)

func _decorate(cell: int):
	close()
	game.editor.open(cell)
