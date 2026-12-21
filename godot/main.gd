extends Control

const G = preload("res://game.gd")
const Board = preload("res://board.gd")
const UI = preload("res://ui.gd")
const Hud = preload("res://hud.gd")
const Windows = preload("res://windows.gd")
const DecorEditor = preload("res://decor_editor.gd")
const Chimes = preload("res://chimes.gd")
const Ledger = preload("res://ledger.gd")
const STEP = 1.0/120.0

var s: Dictionary
var u: Dictionary
var day: G.Day
var board := Board.new()
var audio := Chimes.new()
var hud: Hud
var windows: Windows
var editor: DecorEditor
var save_path := Ledger.SAVE
var town_path := "user://town.json"
var classic_run := {}
var review := {}
var history := []
var focus := 0
var page := 0
var paused := false
var rate := 1.0
var clock := 0.0
var idle_time := 0.0
var flash_time := 0.0
var drag := {}
var card_drag := {}
var rehearsal := {}

func _ready():
	theme = UI.skin()
	get_window().min_size = Vector2i(960,600)
	add_child(audio)
	hud = Hud.new(self,board)
	editor = DecorEditor.new(self)
	windows = Windows.new(self)
	board.gui_input.connect(board_input)
	board.mouse_exited.connect(_leave_board)
	get_window().files_dropped.connect(import_files)
	var recovered := false
	if not save_path.is_empty():
		s = Ledger.read(save_path)
		if s.is_empty() and FileAccess.file_exists(save_path+".bak"):
			s = Ledger.read(save_path+".bak")
			recovered = not s.is_empty()
	if s.is_empty():
		s = G.fresh()
		if "--town" not in OS.get_cmdline_user_args() and not FileAccess.file_exists(save_path):
			save()
	load_state()
	if "--town" in OS.get_cmdline_user_args():
		toggle_town()
		return
	if recovered:
		flash("上次存档损坏，已恢复备份。")

func load_state():
	history.clear()
	page = 0
	setup("report" if s.report != null else "plan")
	# A resumed report is read-only. Reconstruct the final poses without booking again.
	if u.mode == "report":
		if s.report.get("legacy",false):
			for h in day.team:
				h.alpha = 0.0
		else:
			var bell = s.report.bell
			while not day.is_done() and day.time < 600:
				if bell != null and day.bell and day.time+STEP*0.5 >= bell.time:
					day.bless(bell.i)
				day.tick(STEP)
			day.fx.clear()
			hud.rebuild()
		board.render(day.time)

func setup(mode := "plan"):
	var previous := day if u.get("mode") == "plan" else null
	u = {"mode":mode,"tool":"look","src":-1,"hover":-1,"selected":"","path":-1,
		"trail":[],"follow":-1,"zoom":1.0,"pan":Vector2.ZERO}
	focus = 0
	paused = false
	clock = 0
	drag.clear()
	card_drag.clear()
	flash("")
	day = G.Day.new(s)
	if previous != null and mode != "report" and not s.has("town"):
		day.keep_patrols(previous)
	if mode == "play":
		day.sound.connect(audio.play)
	board.configure(s,day,u)
	hud.rebuild()

func _process(delta):
	if day == null or editor.visible:
		return
	if flash_time > 0:
		flash_time -= delta
		if flash_time <= 0:
			hud.show_message("")
	if u.mode == "play":
		if not paused and not windows.visible():
			clock += minf(delta,0.1)*rate
			while clock >= STEP and not day.is_done():
				clock -= STEP
				if review:
					_replay_bell()
				day.tick(STEP)
				if review and (day.time+STEP*0.5 >= review.stop or day.is_done()):
					end_review()
					return
			if day.is_done():
				finish()
			else:
				if day.team[focus].done:
					for h in day.team:
						if not h.done:
							focus = h.i
							if u.follow >= 0:
								u.follow = focus
							break
				hud.refresh()
		board.render(day.time)
	elif u.mode == "plan":
		if not windows.visible():
			idle_time += delta
			# Keep the clicked guard under the cursor until the button is released.
			if not drag:
				day.roam(minf(delta, 0.1))
		board.render(idle_time)
	else:
		board.render(day.time)

func save():
	if rehearsal or review:
		return
	if not save_path.is_empty() and not Ledger.write(s,save_path):
		flash("无法写入存档，请检查游戏数据目录。",6.0)

func flash(value, duration := 2.5):
	flash_time = duration if value else 0.0
	hud.show_message(value)

func hand() -> Array:
	var out := []
	for k in s.draw + G.TYPES:
		if s.stock[k] > 0 and k not in out:
			out.append(k)
	return out

func change_page(delta: int):
	page += delta
	set_tool("look")

func describe(i: int) -> String:
	var c: Dictionary = s.cells[i]
	var names := G.foes(c).map(G.label)
	if c.room:
		names.push_front(G.label(c.room))
	return "·".join(names) if names else ("空厅" if G.used(s,i) else "空地")

func _guard_slots(c: Dictionary) -> String:
	return "守卫 %d/%d" % [G.foes(c).size(), G.capacity(s, c)]

func _full_room(c: Dictionary) -> String:
	var warning := _guard_slots(c) + "，已满。"
	if not c.room:
		return warning + "放入 2 级以上的房间可增加守卫位。"
	var level := G.next_guard_level(s.levels[c.room])
	if level:
		return warning + "将%s升至 %d 级可增至 %d 只。" % [G.label(c.room), level, G.guard_limit(level)]
	return warning + "可用「收回」取走最后放入的守卫。"

func _too_small(c: Dictionary, k: String) -> String:
	var limit := G.guard_limit(s.levels[k])
	return "%s只能容纳 %d 只守卫。请先收回 %d 只，或升级%s。" % [G.label(k), limit, G.foes(c).size() - limit, G.label(k)]

func tip() -> String:
	match u.tool:
		"decor": return "选一间房，点陷阱可改装压力板，连接墙弩、铁门或毒雾。右键退出。"
		"move": return "先选一格，再点目标交换内容。道路保留在原地。" if u.src < 0 else "已选"+describe(u.src)+"，点击目标地块交换。"
		"road","erase": return ("拖动或依次点两格" if u.src < 0 else "再点一格") + ("修路" if u.tool == "road" else "拆路") + "，右键结束。"
		"take":
			if u.hover >= 0 and s.cells[u.hover].foe:
				var c: Dictionary = s.cells[u.hover]
				return _guard_slots(c) + "　·　点击收回" + G.label(G.foes(c).back()) + "。右键结束。"
			return "点地块收回手牌。先取最后放入的守卫，再取房间。右键结束。"
		"card":
			var k: String = u.selected
			if u.hover >= 0:
				var c: Dictionary = s.cells[u.hover]
				if G.gate(c):
					return "入口和出口不能放牌。"
				if k in G.FOES:
					if G.foes(c).size() >= G.capacity(s, c):
						return _full_room(c)
					return _guard_slots(c) + "　·　点击加入" + G.label(k) + "，可放多只同类怪物。"
				if not G.room_fits(s, c, k):
					return _too_small(c, k)
				if c.room != k and c.has("layout"):
					return "更换房间会重置本格布置，额外宝箱与陷阱退回手牌，守卫保留。"
				if c.room:
					return "已放置同类房间，请选其他地块。" if c.room == k else "替换%s后可容纳 %d 只守卫。旧房间退回手中，守卫留在原地。" % [G.label(c.room), G.guard_limit(s.levels[k])]
			if k in G.FOES:
				return "初始可放 %d 只守卫，扩建后最多 %d 只　·　%s" % [G.guard_limit(1), G.MAX_GUARDS, G.detail(k,s.levels[k])]
			return "放置%s　·　守卫位 %d　·　%s" % [G.label(k), G.guard_limit(s.levels[k]), G.detail(k,s.levels[k])]
	if day.team[0].path.is_empty():
		return "道路中断，请先用「修路」连通入口与出口。"
	if u.path >= 0:
		var h := day.team[u.path]
		return h.name+" · "+h.route+"　　"+" → ".join(h.path.map(describe))
	if u.hover >= 0:
		var details := []
		var c: Dictionary = s.cells[u.hover]
		if c.room in G.ROOMS:
			var level: int = s.levels[c.room]
			if c.room == "trap":
				var effect: String = c.get("layout", {}).get("effect", "spike")
				details.append("%s Lv.%d　按 D 改装陷阱" % [G.Types.NAMES[effect], level])
			else:
				details.append("%s Lv.%d　边长 %d%%　%s" % [G.label(c.room), level, roundi(100 * G.room_scale(level)), G.summary(c.room,level)])
		elif c.room:
			details.append("%s  %s" % [G.label(c.room), G.summary(c.room,1)])
		if c.foe or c.room in G.ROOMS:
			details.append(_guard_slots(c))
			if c.get("layout", {}).get("items", []):
				details.append("加放物件 %d" % c.layout.items.size())
				var devices := PackedStringArray()
				for piece in c.layout.items:
					if piece.kind == "trap":
						devices.append(G.Types.NAMES[piece.get("effect", "spike")])
				if devices:
					details.append("、".join(devices))
			if c.get("layout", {}).get("walls", []):
				details.append("迷宫墙 %d 段" % c.layout.walls.size())
			var guards := G.foes(c)
			var seen := []
			for k in guards:
				if k in seen:
					continue
				seen.append(k)
				var copies := guards.count(k)
				var nameplate := G.label(k) + (" ×%d" % copies if copies > 1 else "")
				details.append(nameplate + ("  " + G.summary(k,s.levels[k]) if guards.size() <= 3 else ""))
		if details:
			return "　 ".join(details) + ("　·　点击升级" if not G.gate(c) else "")
	var skipped := 0
	for i in 20:
		var c: Dictionary = s.cells[i]
		if (c.room or c.foe) and not G.gate(c) and not day.team.any(func(h): return i in h.path):
			skipped += 1
	if skipped:
		return "%d 处房间或怪物不在勇者路线上，点头像查看路线。"%skipped
	if rehearsal:
		return rehearsal.get("hint", "试玩额外获得 100 金。可自由升级和调整地图，结束试玩后恢复原局。")
	return "每间房初始可放 %d 只守卫，升至 2、4、6 级各增加一位。点房间或怪物升级。" % G.guard_limit(1)

func reset_camera():
	u.zoom = 1.0
	u.pan = Vector2.ZERO
	u.follow = -1

func cancel():
	if windows.visible():
		windows.close()
		return
	drag.clear()
	card_drag.clear()
	reset_camera()
	u.path = -1
	if u.mode == "plan":
		set_tool("look")
	else:
		hud.refresh()

func set_tool(tool, k := ""):
	if u.mode != "plan":
		return
	if tool == u.tool and u.selected == k:
		tool = "look"
		k = ""
	flash("")
	reset_camera()
	u.merge({"tool":tool,"src":-1,"selected":k,"path":-1,"trail":[],"hover":-1},true)
	hud.rebuild()

func remember(before: Dictionary):
	history.append(before)
	if history.size() > 50:
		history.pop_front()
	hud.tools.undo.disabled = false
	save()

func commit(before: Dictionary, msg := "", tool := "look", src := -1):
	if before == s:
		u.src = -1
		u.trail = []
		flash("布局没有变化")
		return
	setup()
	if tool != "look":
		set_tool(tool)
		u.src = src
		hud.refresh()
	if msg:
		flash(msg)
	remember(before)
	audio.play("deal")

func undo():
	if history.is_empty() or u.mode != "plan":
		return
	s = history.pop_back()
	setup()
	flash("已撤销上一步")
	save()

func clear_board():
	windows.confirm("清空地牢","收回全部房间和怪物，拆除所有道路。已购买的升级会保留，本轮可以撤销。","清空",_clear)

func _clear():
	var before := s.duplicate(true)
	G.empty(s)
	commit(before,"请重新连通入口和出口","road")

func draw_road(seq: Array):
	var before := s.duplicate(true)
	for i in range(1,seq.size()):
		G.road(s,seq[i-1],seq[i],u.tool=="erase")
	commit(before,"",u.tool)

func action(i: int, pos := Vector2.INF):
	if i < 0 or u.mode != "plan":
		return
	var c: Dictionary = s.cells[i]
	var before := s.duplicate(true)
	match u.tool:
		"decor":
			if G.editable(c):
				editor.open(i)
			else:
				flash("请点一间已建房间或巢穴")
		"card":
			var k: String = u.selected
			if G.gate(c):
				flash("入口和出口不能放牌")
			elif k in G.FOES and G.foes(c).size() >= G.capacity(s, c):
				flash(_full_room(c))
			elif k in G.ROOMS and not G.room_fits(s, c, k):
				flash(_too_small(c, k))
			elif not G.place(s,i,k):
				flash("这里已有"+G.label(k) if s.stock[k] else "手中没有"+G.label(k))
			elif G.linked(s,i):
				commit(before,"已放置"+G.label(k) + "　·　"+_guard_slots(c))
			else:
				commit(before,"再点一格，接通道路","road",i)
		"take":
			var title := G.label(G.foes(c).back() if c.foe else c.room)
			if G.take(s,i):
				commit(before,"已收回"+title,"take")
			else:
				flash("请选择有房间或怪物的地块")
		"move","road","erase":
			if u.src < 0 and u.tool == "move" and not (c.room or c.foe):
				flash("先选要移动的房间或怪物")
			elif u.src < 0 or u.src == i:
				u.src = -1 if u.src == i else i
				u.trail = []
				hud.refresh()
			elif u.tool == "move":
				G.move(s,u.src,i)
				commit(before,"已交换位置","move")
			else:
				draw_road(G.line(u.src,i))
		"look":
			if c.foe or c.room in G.ROOMS:
				show_upgrade(board.upgrade_kind(i,pos),i)
			elif G.used(s,i):
				if u.zoom > 1:
					reset_camera()
				else:
					board.focus(i)
				hud.refresh()

func show_upgrade(k := "", cell := -1):
	if u.mode != "plan":
		return
	if k == "":
		for c in s.cells:
			for candidate in G.foes(c) + [c.room]:
				if G.cost(s,candidate) > 0 and s.gold >= G.cost(s,candidate):
					k = candidate
					break
			if k:
				break
	windows.upgrade(k if k else "trap",cell)

func purchase(k: String, cell: int):
	var before := s.duplicate(true)
	if u.mode != "plan" or not G.upgrade(s,k):
		return
	setup()
	remember(before)
	audio.play("upgrade")
	windows.upgrade(k,cell,true)

func start_day():
	if u.mode != "plan" or day.team[0].path.is_empty():
		return
	setup("play")
	save()
	audio.play("door")

func toggle_town():
	if rehearsal or u.mode=="play" or editor.visible: return
	windows.close()
	if classic_run:
		s = classic_run.state
		save_path = classic_run.path
		rate = classic_run.rate
		history = classic_run.history
		page = classic_run.page
		classic_run = {}
		if s.report != null:
			load_state()
		else:
			day = null
			setup()
		return
	var stored := {}
	var recovered := false
	if town_path:
		stored = Ledger.read(town_path)
		if not stored and FileAccess.file_exists(town_path+".bak"):
			stored = Ledger.read(town_path+".bak")
			recovered = not stored.is_empty()
		if not stored.has("town") and (FileAccess.file_exists(town_path) or FileAccess.file_exists(town_path+".bak")):
			windows.notice("无法读取小镇","存档和备份均无法载入。文件已保留，经典经营可以继续游玩。")
			return
	classic_run = {"state":s,"history":history,"page":page,"rate":rate,"path":save_path}
	history = []
	save_path = town_path
	rate = 1.0
	s = stored if stored else G.town_start()
	load_state()
	if not stored or recovered: save()
	if u.mode=="plan": windows.town()
	if recovered: flash("已从备份恢复冒险者小镇。")

func open_town():
	if not s.has("town"): return
	if u.mode=="plan":
		windows.town(floori(maxi(0,u.path)/3.0),maxi(0,u.path)%3)
	elif not review:
		windows.events()

func review_last():
	review_from(day.time-6.0,focus)

# Re-simulate inputs on a separate day. The original play clock stays frozen.
func review_from(start: float, who: int):
	if review or not s.has("town") or u.mode=="plan" or day.time<STEP: return
	windows.close()
	review = {"day":day,"u":u,"focus":focus,"clock":clock,"paused":paused,"rate":rate,
		"stop":day.time,"bell":day.bell_use}
	setup("play")
	day.sound.disconnect(audio.play)
	while day.time < minf(start,review.stop-STEP) and not day.is_done():
		_replay_bell()
		day.tick(STEP)
	day.sound.connect(audio.play)
	rate = 1.0
	focus = who
	u.follow = who
	board.render(day.time)
	hud.refresh()

func _replay_bell():
	if review.bell != null and day.bell and day.time+STEP*0.5 >= review.bell.time:
		day.bless(review.bell.i)

func end_review():
	if not review: return
	day = review.day
	u = review.u
	focus = review.focus
	paused = review.paused
	clock = review.clock
	rate = review.rate
	review = {}
	drag.clear()
	board.configure(s,day,u)
	hud.rebuild()
	board.render(day.time)

func finish():
	if not G.settle(s,day):
		back()
		flash("本轮未结算，请重新确认布局")
		return
	history.clear()
	reset_camera()
	u.mode = "report"
	day.fx.clear()
	hud.rebuild()
	save()

func advance():
	if rehearsal:
		end_trial()
		return
	if G.advance(s):
		page = 0
		setup()
		flash("新手牌　"+"　·　".join(s.draw.map(G.label)),3.4)
		audio.play("deal")
		save()
		if s.has("town"): windows.town()

func back():
	if review:
		end_review()
		return
	if u.mode == "play":
		setup()
		flash("已返回布置，本次探险未结算")

func select_hero(i: int):
	if u.mode == "plan":
		u.path = -1 if u.path == i else i
	elif u.mode == "play":
		focus = i
		u.follow = -1 if u.follow == i else i
	hud.refresh()

func toggle_pause():
	if u.mode == "play":
		paused = not paused
		hud.refresh()

func bless():
	if u.mode == "play" and not review:
		day.bless(focus)
		hud.refresh()

func change_speed():
	rate = 0.5 if rate == 3.0 else (1.0 if rate == 0.5 else rate+1.0)
	hud.refresh()

func toggle_audio():
	audio.enabled = not audio.enabled
	audio.play("bell")
	hud.refresh()

func guide():
	windows.guide()

func forecast():
	windows.forecast(s.round)

# Keep the entire real run, including its undo stack, out of the trial.
func try_party(round_no: int):
	if s.has("town") or rehearsal or u.mode != "plan" or round_no < s.round or round_no > s.round+5:
		return
	windows.close()
	rehearsal = {"state":s,"history":history,"page":page,"rate":rate}
	s = s.duplicate(true)
	s.round = round_no
	s.gold += 100
	history = []
	setup()
	flash("试玩第 %d 回合　·　额外获得 100 金，进度不保存"%round_no,4.0)

func end_trial():
	if not rehearsal:
		return
	windows.close()
	s = rehearsal.state
	history = rehearsal.history
	page = rehearsal.page
	rate = rehearsal.rate
	rehearsal = {}
	setup()
	flash("已返回第 %d 回合，金币和布局已恢复"%s.round)

func restart():
	if review: end_review()
	if rehearsal:
		end_trial()
		return
	s = G.town_start() if s.has("town") else G.fresh()
	rate = 1.0
	load_state()
	save()
	audio.play("deal")
	if s.has("town"): windows.town()

func import_files(paths: PackedStringArray):
	if editor.visible:
		return
	if s.has("town"):
		windows.notice("正在经营小镇","请切回经典经营，再导入网页存档。")
		return
	if rehearsal:
		windows.notice("正在试玩","请先结束试玩，再导入网页存档。")
		return
	if paths.size() != 1 or paths[0].get_extension().to_lower() != "json":
		flash("请拖入网页版导出的单个 JSON 存档")
		return
	var imported := Ledger.read(paths[0],true)
	if imported.is_empty():
		windows.notice("无法导入","文件不符合网页版勇闯地下城的存档格式，当前进度已保留。")
		return
	windows.confirm("导入网页版存档","将使用第 %d 回合、%d 金的存档替换当前进度。所有房间和怪物从 1 级开始，原网页存档会保留。"%[imported.round,imported.gold],"确认导入",_import.bind(imported))

func _import(imported):
	s = imported
	load_state()
	save()
	flash("已导入网页版进度")

func zoom(delta, anchor := Vector2.INF):
	if u.tool != "look":
		set_tool("look")
	if u.follow >= 0:
		board.focus(day.team[u.follow].at)
		u.follow = -1
	var new_zoom := clampf(u.zoom+delta,1.0,2.7)
	if anchor.is_finite() and new_zoom > 1.0:
		board.zoom_at(anchor,new_zoom)
	else:
		u.zoom = new_zoom
	if u.zoom == 1.0:
		reset_camera()
	hud.refresh()

func card_input(event: InputEvent, k: String):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			card_drag = {"k":k,"start":get_global_mouse_position(),"moving":false}
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			show_upgrade(k)

func _input(event):
	if windows == null or windows.visible() or not card_drag:
		return
	if event is InputEventMouseMotion:
		if not card_drag.moving and card_drag.start.distance_to(event.position)>7:
			card_drag.moving = true
			if u.selected != card_drag.k:
				set_tool("card",card_drag.k)
		if card_drag.moving:
			u.hover = board.pick(event.position-board.global_position)
			hud.refresh()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var held := card_drag
		card_drag = {}
		get_viewport().set_input_as_handled()
		if held.moving:
			action(board.pick(event.position-board.global_position))
		else:
			set_tool("card",held.k)

func _leave_board():
	if not drag:
		u.hover = -1
		u.trail = []
		hud.refresh()

func board_input(event: InputEvent):
	if windows.visible() or card_drag:
		return
	var i := board.pick(event.position) if event is InputEventMouse else -1
	var roads: bool = u.tool in ["road","erase"]
	if event is InputEventMouseMotion:
		if drag:
			drag.dist += event.relative.length()
			if drag.dist > 5 and u.zoom > 1 and u.tool == "look":
				board.pan(event.relative)
				return
			if i >= 0 and drag.start >= 0 and roads:
				if drag.seq[-1] != i:
					drag.seq.append_array(G.line(drag.seq[-1],i).slice(1))
				u.trail = drag.seq
			if drag.dist > 5 and u.tool == "move" and drag.start >= 0 and drag.start != i:
				var c: Dictionary = s.cells[drag.start]
				if c.room or c.foe:
					u.src = drag.start
		if u.mode == "plan" and i != u.hover:
			u.hover = i
			if roads and not drag and u.src >= 0:
				u.trail = G.line(u.src,i)
			hud.refresh()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and event.pressed:
			if u.tool == "look":
				zoom(0.21 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.21,event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				drag = {"start":i,"dist":0.0,"seq":[i]}
				return
			if not drag:
				return
			var last := drag
			drag = {}
			u.hover = -1
			u.trail = []
			if i < 0 or (u.tool=="look" and last.dist>5):
				return
			if roads and last.dist > 5 and last.start >= 0 and last.start != i:
				last.seq.append_array(G.line(last.seq[-1],i).slice(1))
				draw_road(last.seq)
			elif u.mode == "plan":
				action(i,event.position)
			else:
				if u.zoom > 1 or u.follow >= 0:
					reset_camera()
				else:
					board.focus(i)
				hud.refresh()

func _unhandled_key_input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if editor.visible and event.keycode != KEY_F11:
		editor.key_input(event)
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_ESCAPE:
		cancel()
	elif event.keycode == KEY_F11:
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif not windows.visible():
		match event.keycode:
			KEY_Z:
				if event.ctrl_pressed or event.meta_pressed:
					undo()
			KEY_SPACE:
				match u.mode:
					"play": toggle_pause()
					"plan": start_day()
					"report": advance()
			KEY_U: show_upgrade()
			KEY_D: set_tool("decor")
			KEY_P: toggle_pause()
			KEY_B: bless()
			KEY_1,KEY_2,KEY_3,KEY_4:
				var index: int = event.keycode - KEY_1
				if index < day.team.size():
					select_hero(index)
