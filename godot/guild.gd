extends RefCounted

const UI = preload("res://ui.gd")
const Art = preload("res://art/sprites.gd")
const G = preload("res://game.gd")
const Town = G.Town
const Street = preload("res://town_view.gd")
const JOBS := ["挑宝库最多的路","寻找怪物巢穴","前往圣坛","尽量走短路","绕开高危房间","寻找锻炉与星泉"]

static func show_town(w, group: int, seat: int):
	var game = w.game
	var s: Dictionary = game.s
	if not s.has("town") or game.u.mode!="plan": return
	var town: Dictionary = s.town
	var n: int = town.orders.size()
	var index := group*Town.SIZE+seat
	var h: Dictionary = game.day.team[index]
	var m: Dictionary = town.members[index]
	var body: VBoxContainer = w._frame("铜铃镇 · 冒险者公会",1100,
		"第 %d 天　　声望 %d　　%d 支小队　　%d 名勇者　　%d 金"%[s.round,town.renown,n,town.members.size(),s.gold])
	var split := UI.row(body,24)
	var left := UI.col(split,12)
	var street := Street.new()
	street.company = game.day.team.slice(group*3,group*3+3)
	street.tint = h.color
	left.add_child(street)
	var stock := UI.row(left)
	UI.art(stock,Art.portrait("shop"),45)
	var shop := UI.col(stock,1)
	UI.label(shop,"药铺 · 还剩 %d 瓶"%town.bottles,18,UI.MINT,true)
	UI.label(shop,"各队共用，每夜到货 1 瓶",15,UI.DIM)
	UI.space(stock)
	var supply := UI.btn(stock,"进货 3 瓶  ·  %d 金"%Town.SHIPMENT,_buy.bind(w,group,seat,false),180,44,"mint",16)
	supply.disabled = town.bottles+3>Town.MAX_STOCK or s.gold<Town.SHIPMENT
	supply.tooltip_text = "最多存放 %d 瓶。半血及以下的勇者会在地牢药铺买药。"%Town.MAX_STOCK
	w.actions.supply = supply
	UI.rule(left)
	var call_row := UI.row(left)
	UI.art(call_row,Art.portrait("entry"),45)
	var hall := UI.col(call_row,1)
	UI.label(hall,"公会 · %d / %d 队"%[n,Town.PARTIES.size()],18,UI.GOLD,true)
	UI.label(hall,"每份契约招来 3 名常驻勇者",15,UI.DIM)
	UI.space(call_row)
	var hire := UI.btn(call_row,"公会已满" if n>=10 else "招募小队  ·  %d 金"%Town.CONTRACT,_buy.bind(w,group,seat,true),180,44,"",16)
	hire.disabled = n>=10 or s.gold<Town.CONTRACT
	hire.tooltip_text = "获得 %d 金后可招募常驻小队。"%Town.CONTRACT
	w.actions.hire = hire
	UI.rule(split,UI.EDGE,1,1)
	var right := UI.col(split,10,true)
	var top := UI.row(right,8)
	w.actions.prev = UI.btn(top,"‹",w.town.bind(posmod(group-1,n),0),43,39,"quiet",24)
	UI.label(top,"%s队　%d / %d"%[Town.PARTIES[group],group+1,n],21,h.color,true)
	w.actions.next = UI.btn(top,"›",w.town.bind((group+1)%n,0),43,39,"quiet",24)
	UI.space(top)
	w.actions.route = UI.btn(top,"预览路线",_route.bind(w,index),110,39,"mint",16)
	var order: int = town.orders[group]
	var heading := UI.row(right)
	UI.label(heading,"今日委托",17,UI.GOLD,true)
	UI.label(heading,JOBS[order],16,UI.DIM)
	var tabs := UI.row(right,5)
	for k in Town.ORDERS.size():
		var tab := UI.btn(tabs,Town.ORDERS[k],_order.bind(w,group,seat,k),0,36,"mint" if order==k else "quiet",16)
		tab.size_flags_horizontal = UI.GROW
		tab.tooltip_text = JOBS[k]
		w.actions["order%d"%k] = tab
	UI.rule(right)
	var members := UI.row(right,8)
	for j in Town.SIZE:
		var hero: Dictionary = game.day.team[group*3+j]
		var b := UI.btn(members,hero.name,w.town.bind(group,j),0,53,"mint" if j==seat else "",17)
		b.icon = Art.portrait(hero.kind)
		b.add_theme_constant_override("icon_max_width",43)
		b.size_flags_horizontal = UI.GROW
		b.clip_text = true
		b.tooltip_text = hero.name+" · "+G.HEROES[hero.kind].name
		w.actions["member%d"%j] = b
	var detail := UI.panel(right,UI.box(Color("#0d1729"),UI.EDGE,5,14,11))
	detail.size_flags_vertical = UI.GROW
	var book := UI.col(detail,7)
	var stats := UI.row(book)
	UI.label(stats,"%s　Lv.%d　·　%s"%[G.HEROES[h.kind].name,h.level,h.trait],18,h.color,true)
	UI.space(stats)
	UI.label(stats,"生命 %d　 攻击 %d"%[h.max,h.atk],16,UI.TEXT)
	UI.label(book,h.skill,16,UI.TEXT)
	var bond := "还没有默契搭档" if m.friend<0 else "与%s的信赖 %d"%[Town.name_of(m.friend),m.trust]
	UI.label(book,"归来 %d 次　·　%s"%[m.visits,bond],16,UI.MINT)
	UI.rule(book)
	if m.stories:
		for story in m.stories.slice(0,2):
			_fit_line(book,story)
	else:
		UI.para(book,"第一次出发。归来后，这里会记下同行者、救援和她学会的机关破解方法。" if h.kind=="rogue" else "第一次出发。活着回来会变强，守护过的伙伴也会记住这段经历。",16,UI.DIM)
	w.actions.journal = UI.btn(right,"查看%s的完整经历"%h.name,_chronicle.bind(w,group,seat,true),0,37,"quiet",16)
	UI.rule(body)
	var bottom := UI.row(body,12)
	w.actions.news = UI.btn(bottom,"酒馆见闻  ·  纪念册",_chronicle.bind(w,group,seat,false),192,49,"quiet",17)
	UI.fit(UI.label(bottom,"点头像看往事，点委托为整队选路。",16,UI.DIM))
	w.actions.build = UI.btn(bottom,"布置地牢",w.close,144,49,"",18)
	var ready: bool = not h.path.is_empty()
	w.actions.go = UI.btn(bottom,"开门探险  ›" if ready else "道路未通",w._confirmed.bind(game.start_day),183,49,"gold",20)
	w.actions.go.disabled = not ready

static func _fit_line(box, text: String):
	var line := UI.fit(UI.label(box,text,16,UI.DIM))
	line.tooltip_text = text
	line.mouse_filter = Control.MOUSE_FILTER_PASS

static func _buy(w,group: int,seat: int,hire: bool):
	var before: Dictionary = w.game.s.duplicate(true)
	if hire:
		if not Town.hire(w.game.s): return
		group = w.game.s.town.orders.size()-1
		seat = 0
	elif not Town.restock(w.game.s): return
	w.game.commit(before)
	w.town(group,seat)

static func _route(w,index: int):
	w.close()
	w.game.set_tool("look")
	w.game.select_hero(index)

static func _order(w,group: int,seat: int,order: int):
	if w.game.s.town.orders[group]==order: return
	var before: Dictionary = w.game.s.duplicate(true)
	w.game.s.town.orders[group] = order
	w.game.commit(before)
	w.town(group,seat)

static func _scroll(body) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 445
	body.add_child(scroll)
	return UI.col(scroll,9,true)

static func _chronicle(w,group: int,seat: int,personal: bool):
	var town: Dictionary = w.game.s.town
	var m: Dictionary = town.members[group*3+seat]
	var body: VBoxContainer = w._frame(Town.name_of(m.id)+"的冒险日记" if personal else "铜铃酒馆 · 旅人见闻",834)
	var list := _scroll(body)
	if personal:
		UI.label(list,"最近六次远征　·　记住了 %d 处机关"%m.memories.size(),18,UI.MINT,true)
		if not m.stories: UI.label(list,"这本日记还没有写下第一行。",17,UI.DIM)
		for story in m.stories: UI.para(list,story,17,UI.TEXT)
	else:
		UI.label(list,"昨日传闻",19,UI.MINT,true)
		if not town.news: UI.label(list,"等到第一批勇者回镇，酒馆就有新故事了。",17,UI.DIM)
		for story in town.news: UI.para(list,story,17,UI.TEXT)
		UI.rule(list)
		UI.label(list,"阵亡纪念册",19,UI.GOLD,true)
		if not town.fallen: UI.label(list,"还没有人在地牢牺牲。",17,UI.DIM)
		for text in town.fallen: UI.para(list,text,17,UI.TEXT)
	w.actions.guild = UI.btn(body,"回到公会",w.town.bind(group,seat),0,45,"mint")

static func events(w):
	var game = w.game
	var day = game.day
	if not day.expedition or game.review: return
	var body: VBoxContainer = w._frame("第 %d 天 · 冒险见闻"%game.s.round,902,"点事件跟随当事人，从事发前 2 秒开始回看")
	var list := _scroll(body)
	var entries: Array = day.expedition.events.duplicate()
	if entries.is_empty(): UI.label(list,"队伍刚刚出发，还没有新的见闻。",18,UI.DIM)
	entries.reverse()
	for i in entries.size():
		var e: Dictionary = entries[i]
		var hero: Dictionary = day.team[e.hero]
		var row := UI.row(list,15)
		UI.art(row,Art.portrait(hero.kind),42)
		UI.label(row,"%5.1f 秒"%e.time,16,hero.color,true).custom_minimum_size.x = 85
		var b := UI.btn(row,e.text,game.review_from.bind(maxf(0.0,e.time-2.0),e.hero),0,45,"quiet",17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = UI.GROW
		w.actions["event%d"%i] = b
	w.actions.begin = UI.btn(body,"从头回放",game.review_from.bind(0.0,0),0,45,"mint")
	w.actions.begin.disabled = day.time<=0
