extends RefCounted

# The persistent dictionary is JSON-compatible. Day owns a separate, disposable
# copy of the dungeon so cancelling an expedition cannot alter the ledger.
const VERSION := 5
const Town = preload("res://town.gd")
const Layout = preload("res://layout.gd")
const WireLayout = preload("res://wire_layout.gd")
const Maze = preload("res://maze.gd")
const TrapNav = preload("res://trap_nav.gd")
const Types = preload("res://trap_types.gd")
const PLATE_RADIUS := TrapNav.RADIUS
const ROOMS := ["chest", "shop", "spring", "trap", "shrine", "forge"]
const FOES := ["slime", "bat", "wolf", "imp"]
const TYPES := ROOMS + FOES
const PRICES := [16, 30, 50, 75, 105, 140, 180]
const MAX_LEVEL := 8
const ROOM_SCALES := [1.0, 1.16, 1.26, 1.40, 1.50, 1.64, 1.73, 1.82]
const GUARD_LIMITS := [3, 4, 4, 5, 5, 6, 6, 6]
const MAX_GUARDS: int = GUARD_LIMITS[MAX_LEVEL - 1]
const NAMES := {
	"entry": "入口", "exit": "出口", "hall": "空厅",
	"chest": "宝库", "shop": "药铺", "spring": "星泉",
	"trap": "陷阱", "shrine": "圣坛", "forge": "锻炉",
	"slime": "史莱姆", "bat": "夜翼蝠", "wolf": "霜牙狼", "imp": "熔火魔",
}
const MONSTERS := {
	"slime": {"hp": 8, "atk": 3, "gold": 4, "move": "黏液扑击"},
	"bat": {"hp": 6, "atk": 2, "gold": 5, "move": "夜翼汲取"},
	"wolf": {"hp": 10, "atk": 4, "gold": 7, "move": "霜牙突袭"},
	"imp": {"hp": 12, "atk": 5, "gold": 9, "move": "熔岩爆裂"},
}
const HEROES := {
	"knight": {"name": "骑士", "max": 12, "atk": 4, "color": Color("#81e2ff"),
		"skill": "苍月斩 · 偶数次攻击伤害 +2", "route": "优先走最短路线", "strike": "苍月斩"},
	"rogue": {"name": "盗贼", "max": 9, "atk": 3, "color": Color("#ffcd67"),
		"skill": "侦查拆陷阱 · 偶数次攻击伤害 +3", "route": "绕路寻找宝库", "strike": "双刃连斩"},
	"ranger": {"name": "游侠", "max": 10, "atk": 4, "color": Color("#88efa3"),
		"skill": "轻身 · 免疫第一处地刺", "route": "避开危险的路", "strike": "追风箭"},
	"mage": {"name": "法师", "max": 9, "atk": 5, "color": Color("#cba4ff"),
		"skill": "星火 · 每场战斗首击伤害 +3", "route": "搜寻星泉与锻炉", "strike": "星火术"},
	"paladin": {"name": "圣骑士", "max": 14, "atk": 4, "color": Color("#fff3ac"),
		"skill": "圣光 · 出发时自带一层护盾", "route": "优先途经圣坛", "strike": "圣锤重击"},
	"berserker": {"name": "狂战士", "max": 15, "atk": 5, "color": Color("#ff8c74"),
		"skill": "狂怒 · 半血及以下伤害 +4", "route": "追猎沿途的怪物", "strike": "开山斧"},
}
const INTRO := [
	["knight", "rogue"],
	["knight", "ranger"],
	["knight", "rogue", "mage"],
	["paladin", "ranger", "rogue"],
	["berserker", "knight", "mage"],
]
const ROTATION := ["rogue", "paladin", "mage", "knight", "ranger", "berserker"]


static func roster(round_number: int) -> Array[Dictionary]:
	var party: Array[Dictionary] = []
	var kinds := []
	if round_number <= INTRO.size():
		kinds = INTRO[round_number - 1]
	else:
		for i in 4:
			kinds.append(ROTATION[(round_number - 6 + i) % ROTATION.size()])
	for kind in kinds:
		var hero: Dictionary = HEROES[kind].duplicate()
		hero.kind = kind
		hero.level = round_number
		hero.elite = party.size() < floori(round_number / 5.0)
		# Rotate attack gains across classes so both party totals grow each round.
		# A returning non-elite has also outgrown its previous elite HP bonus.
		var early: int = 1 if kind in ["rogue", "paladin", "ranger"] else 0
		hero.max += round_number - 1 + floori(maxi(0, round_number - 5) / 3.0) + (3 if hero.elite else 0)
		hero.atk += floori((round_number - 1 + early) / 2.0) + (1 if hero.elite else 0)
		party.append(hero)
	return party


static func label(k: String) -> String:
	return NAMES.get(k, "空地")


static func role(k: String) -> String:
	return "foe" if k in FOES else "room"


# Keep the first guard in the original field so old layouts and single-guard
# saves stay unchanged. The order determines which guard is taken back first.
static func foes(c: Dictionary) -> Array:
	return [c.foe] + c.get("extras", []) if c.foe else []


static func room_scale(level: int) -> float:
	return ROOM_SCALES[clampi(level, 1, MAX_LEVEL) - 1]


static func guard_limit(level: int) -> int:
	return GUARD_LIMITS[clampi(level, 1, MAX_LEVEL) - 1]


static func next_guard_level(level: int) -> int:
	for candidate in range(level + 1, MAX_LEVEL + 1):
		if guard_limit(candidate) > guard_limit(level):
			return candidate
	return 0


# Derive both dimensions and capacity from the shared room level. Bare lairs
# have the base capacity regardless of which monster was placed first.
static func capacity(s: Dictionary, c: Dictionary) -> int:
	return 0 if gate(c) else guard_limit(s.levels.get(c.room, 1))


static func room_fits(s: Dictionary, c: Dictionary, kind: String) -> bool:
	return kind in ROOMS and not gate(c) and foes(c).size() <= guard_limit(s.levels[kind])


static func stats(k: String, level: int) -> Dictionary:
	var n := level - 1
	var values := {"hp": 0, "atk": 0, "gold": 0, "heal": 0, "ward": 0}
	match k:
		"chest":
			values.atk = 1 + n
			values.gold = 6 + 4 * n
		"shop":
			values.heal = 5 + 2 * n
			values.gold = 12 + 4 * n
		"spring":
			values.heal = 4 + 2 * n
			values.gold = 2 * n
		"trap":
			values.atk = 3 + n
			values.gold = n
		"shrine":
			values.ward = 1 + n
			values.gold = 2 * n
		"forge":
			values.atk = 2 + n
			values.gold = 6 + 3 * n
		"slime", "bat", "wolf", "imp":
			values.hp = MONSTERS[k].hp + 3 * n
			values.atk = MONSTERS[k].atk + n
			values.gold = MONSTERS[k].gold + 4 * n
			if k == "bat":
				values.heal = 2 + n
	return values


static func summary(k: String, level: int) -> String:
	var v := stats(k, level)
	var price := " · %d 金" % v.gold if v.gold else ""
	match k:
		"entry": return "勇者从这里出发"
		"exit": return "离开收 5 金，精英 10 金"
		"hall": return "可放房间和怪物"
		"chest", "forge": return "攻 +%d" % v.atk + price
		"shop", "spring": return "回血 %d" % v.heal + price
		"trap": return "五种机关" + price
		"shrine": return "护盾 %d 层" % v.ward + price
		_: return "血%d 攻%d" % [v.hp, v.atk] + price


static func detail(k: String, level: int) -> String:
	var v := stats(k, level)
	match k:
		"chest":
			return "每个宝箱每轮开一次。开箱者攻击 +%d，赚 %d 金。盗贼会为它绕路。" % [v.atk, v.gold]
		"shop":
			return "半血及以下的勇者买药，恢复 %d 点生命，赚 %d 金。" % [v.heal, v.gold]
		"spring":
			return "每人恢复 %d 点生命，%s。" % [v.heal, "免费" if not v.gold else "赚 %d 金" % v.gold]
		"trap":
			return "地刺 %d 伤、冰冻 %.1f 秒、毒雾 4 秒共 %d 伤、定向推板。压力板可联动墙弩、铁门和毒雾。" % [v.atk, Types.frost_seconds(level), Types.poison_damage(level)]
		"shrine":
			return "将护盾补至 %d 层，每层抵挡一次伤害%s。" % [v.ward, "，赚 %d 金" % v.gold if v.gold else ""]
		"forge":
			return "为每位勇者锻造，当轮攻击 +%d，赚 %d 金。" % [v.atk, v.gold]
		"slime", "bat", "wolf", "imp":
			var extra := "，吸血 %d" % v.heal if v.heal else ""
			if level >= 2:
				extra += "，每挨两击反攻"
			return "生命 %d，%s造成 %d 伤害%s。击败赚 %d 金。" % [v.hp, MONSTERS[k].move, v.atk, extra, v.gold]
	return summary(k, level)


static func cost(s: Dictionary, k: String) -> int:
	if k not in TYPES or s.levels[k] >= MAX_LEVEL:
		return 0
	return PRICES[s.levels[k] - 1]


static func upgrade(s: Dictionary, k: String) -> bool:
	var price := cost(s, k)
	if s.report != null or price == 0 or s.gold < price:
		return false
	if k in ROOMS:
		for c in s.cells:
			if c.room == k and c.has("layout"):
				var before := Layout.extent(c, room_scale(s.levels[k]))
				var after := Layout.extent(c, room_scale(s.levels[k] + 1))
				if c.layout.has("walls"):
					Maze.extend(c.layout.walls, before, after)
				WireLayout.expand(c.layout, before, after)
	s.gold -= price
	s.levels[k] += 1
	return true


static func _deal(s: Dictionary) -> void:
	var rooms := ROOMS.duplicate()
	var guards := FOES.slice(1 if s.round == 1 else 0)
	rooms.shuffle()
	guards.shuffle()
	s.draw = [rooms[0], rooms[1], guards[0], guards[1]]
	for k in s.draw:
		s.stock[k] += 1


static func fresh() -> Dictionary:
	var s := {
		"version": VERSION, "round": 1, "gold": 0, "earned": 0, "total": 0,
		"levels": {}, "stock": {}, "cells": [], "report": null,
		"roads": ["5-6", "6-7", "7-8", "8-9", "1-6", "1-2", "2-7", "2-3", "3-8"],
	}
	for k in TYPES:
		s.stock[k] = 0
		s.levels[k] = 1
	for i in 20:
		s.cells.append({"room": "", "foe": ""})
	var initial := {5: "entry", 6: "trap", 7: "slime", 8: "shop", 9: "exit", 2: "chest"}
	for i in initial:
		var k: String = initial[i]
		s.cells[i][role(k)] = k
	_deal(s)
	# Leave enough spare cards for combinations in a fresh dungeon.
	s.stock.trap += 3
	return s


static func town_start() -> Dictionary:
	var s := fresh()
	empty(s)
	s.town = Town.found()
	s.gold = 60
	s.earned = 60
	for k in TYPES: s.stock[k] = 3
	s.stock.trap = 9
	s.levels.merge({"chest":8,"shrine":6,"trap":3,"shop":2,"wolf":3,"bat":2,"imp":2},true)
	for path in [[5,6,7,8,9],[5,0,1,2,3,8],[5,10,11,12,13,8]]:
		for i in range(1,path.size()): road(s,path[i-1],path[i])
	for item in [[0,"trap"],[1,"wolf"],[2,"imp"],[3,"trap"],[7,"chest"],[8,"shop"],[10,"bat"],[11,"shrine"],[12,"trap"],[13,"slime"]]:
		place(s,item[0],item[1])
	place(s,1,"slime")
	configure_trap(s,3,"fixture","poison")
	configure_trap(s,12,"fixture","ice")
	decorate(s,7,"fixture",Maze.project(Vector2(88,-14)))
	var walls := Maze.stroke(Vector2i(-1,-3),Vector2i(1,-3))
	walls.append_array(Maze.stroke(Vector2i(-1,3),Vector2i(1,3)))
	set_walls(s,7,walls)
	decorate(s,7,"trap",Maze.project(Vector2(-32,-10)))
	configure_trap(s,7,"item:0","plate")
	toggle_link(s,7,"item:0",{"kind":"bow","edge":[-1,-3,0,-3],"counter":true})
	toggle_link(s,7,"item:0",{"kind":"bow","edge":[0,3,1,3]})
	edit_link(s,7,"item:0",0,{"partner":1})
	return s


static func _valid(i: int) -> bool:
	return i >= 0 and i < 20


static func _near(a: int, b: int) -> bool:
	return absi(a - b) == 5 or (absi(a - b) == 1 and mini(a, b) % 5 != 4)


static func neighbors(i: int) -> Array:
	var out := []
	for j in [i - 5, i + 1, i + 5, i - 1]:
		if _valid(j) and _near(i, j):
			out.append(j)
	return out


static func key(a: int, b: int) -> String:
	return "%d-%d" % [mini(a, b), maxi(a, b)]


static func gate(c: Dictionary) -> bool:
	return c.room in ["entry", "exit"]


static func linked(s: Dictionary, i: int) -> bool:
	for j in neighbors(i):
		if key(i, j) in s.roads:
			return true
	return false


static func used(s: Dictionary, i: int) -> bool:
	return _valid(i) and (s.cells[i].room != "" or s.cells[i].foe != "" or linked(s, i))


static func road(s: Dictionary, a: int, b: int, remove := false) -> bool:
	if not _valid(a) or not _valid(b) or not _near(a, b):
		return false
	var edge := key(a, b)
	if remove != (edge in s.roads):
		return false
	if remove:
		s.roads.erase(edge)
	else:
		s.roads.append(edge)
	return true


static func line(a: int, b: int) -> Array:
	if not _valid(a) or not _valid(b):
		return []
	var path := [a]
	while a % 5 != b % 5:
		a += signi(b % 5 - a % 5)
		path.append(a)
	while a != b:
		a += signi(b - a) * 5
		path.append(a)
	return path


static func editable(c: Dictionary) -> bool:
	return c.room in ROOMS or (not c.room and c.foe in FOES)


static func decor_error(s: Dictionary, i: int, key: String, pos: Vector2) -> String:
	if not _valid(i) or not editable(s.cells[i]) or s.report != null or not pos.is_finite():
		return "请先选择一间房或巢穴"
	if key in Layout.CARDS and not s.stock[key]:
		return "手中没有对应的房间牌"
	var c: Dictionary = s.cells[i]
	var data := Layout.candidate(c, key, pos)
	if not data:
		return "请先选择物件"
	return Layout.validate(c, data, Layout.extent(c, room_scale(s.levels.get(c.room, 1))))


static func decorate(s: Dictionary, i: int, key: String, pos: Vector2) -> bool:
	if decor_error(s, i, key, pos):
		return false
	var c: Dictionary = s.cells[i]
	c.layout = Layout.candidate(c, key, pos)
	if key in Layout.CARDS:
		s.stock[key] -= 1
	return true


static func configure_trap(s: Dictionary, i: int, key: String, effect: String, dir := 0) -> bool:
	if not _valid(i) or s.report != null or effect not in Types.NAMES or dir < 0 or dir >= 8:
		return false
	var c: Dictionary = s.cells[i]
	var data: Dictionary = c.get("layout", {}).duplicate(true)
	if key == "fixture" and c.room == "trap":
		Types.configure(data, effect, dir)
	elif key.begins_with("item:"):
		var id := key.trim_prefix("item:")
		if not id.is_valid_int() or id.to_int() < 0 or id.to_int() >= data.get("items", []).size():
			return false
		var item: Dictionary = data.items[id.to_int()]
		if item.kind != "trap":
			return false
		Types.configure(item, effect, dir)
	else:
		return false
	var half := Layout.extent(c, room_scale(s.levels.get(c.room, 1)))
	WireLayout.prune(c, data, half)
	if Layout.validate(c, data, half):
		return false
	if data:
		c.layout = data
	else:
		c.erase("layout")
	return true


static func remove_decor(s: Dictionary, i: int, key: String) -> bool:
	return _valid(i) and s.report == null and Layout.remove(s, s.cells[i], key)


static func toggle_link(s: Dictionary, i: int, source: String, link: Dictionary, preview := false) -> String:
	if not _valid(i) or s.report != null or not editable(s.cells[i]):
		return "请先选择一间房或巢穴"
	var c: Dictionary = s.cells[i]
	var data: Dictionary = c.get("layout", {}).duplicate(true)
	var half := Layout.extent(c, room_scale(s.levels.get(c.room, 1)))
	var error := WireLayout.toggle(c, data, source, link, half)
	if not error:
		error = Layout.validate(c, data, half)
	if not error and not preview:
		c.layout = Layout.restored(data, half)
	return error


static func edit_link(s: Dictionary, i: int, source: String, index: int, changes: Dictionary) -> String:
	if not _valid(i) or s.report != null or not editable(s.cells[i]):
		return "请先选择一间房或巢穴"
	var c: Dictionary = s.cells[i]
	var data: Dictionary = c.get("layout", {}).duplicate(true)
	var error := WireLayout.edit(c, data, source, index, changes)
	if not error and (changes.has("aim") or changes.has("pair") or changes.has("priority")):
		var half := Layout.extent(c, room_scale(s.levels.get(c.room, 1)))
		error = Layout.validate(c, data, half)
		if not error:
			c.layout = Layout.restored(data, half)
	elif not error:
		c.layout = data
	return error


static func set_condition(s: Dictionary, i: int, source: String, condition, pair: Array = []) -> String:
	if not _valid(i) or s.report != null or not editable(s.cells[i]):
		return "请先选择一间房或巢穴"
	var c: Dictionary = s.cells[i]
	var data: Dictionary = c.get("layout", {}).duplicate(true)
	var error := WireLayout.set_condition(c, data, source, condition, pair)
	if not error:
		error = Layout.validate(c, data, Layout.extent(c, room_scale(s.levels.get(c.room, 1))))
	if not error:
		c.layout = data
	return error


static func set_timeout(s: Dictionary, i: int, source: String, tenths) -> String:
	if not _valid(i) or s.report != null or not editable(s.cells[i]):
		return "请先选择一间房或巢穴"
	var c: Dictionary = s.cells[i]
	var data: Dictionary = c.get("layout", {}).duplicate(true)
	var error := WireLayout.set_timeout(c, data, source, tenths)
	if not error:
		c.layout = data
	return error


static func set_walls(s: Dictionary, i: int, edges: Array, preview := false) -> String:
	if not _valid(i) or not editable(s.cells[i]) or s.report != null:
		return "请先选择一间房或巢穴"
	var c: Dictionary = s.cells[i]
	var data: Dictionary = c.get("layout", {}).duplicate(true)
	if edges:
		data.walls = edges
	else:
		data.erase("walls")
	var half := Layout.extent(c, room_scale(s.levels.get(c.room, 1)))
	WireLayout.prune(c, data, half)
	var error := Layout.validate(c, data, half)
	if not error and not preview:
		if data:
			c.layout = Layout.restored(data, half)
		else:
			c.erase("layout")
	return error


static func place(s: Dictionary, i: int, k: String) -> bool:
	if not _valid(i) or gate(s.cells[i]) or k not in TYPES or not s.stock[k]:
		return false
	var c: Dictionary = s.cells[i]
	if k in FOES:
		if foes(c).size() >= capacity(s, c):
			return false
		if not c.foe:
			c.foe = k
		else:
			c.extras = c.get("extras", []) + [k]
	else:
		if c.room == k or not room_fits(s, c, k):
			return false
		if c.room:
			s.stock[c.room] += 1
		Layout.refund(s, c)
		c.room = k
	s.stock[k] -= 1
	return true


static func take(s: Dictionary, i: int) -> bool:
	if not _valid(i) or gate(s.cells[i]):
		return false
	var c: Dictionary = s.cells[i]
	if c.foe:
		Layout.remove(s, c, "guard:%d" % (foes(c).size() - 1))
	if c.get("extras", []):
		var k: String = c.extras.pop_back()
		if c.extras.is_empty():
			c.erase("extras")
		s.stock[k] += 1
		return true
	var layer := "foe" if c.foe else "room"
	if not c[layer]:
		return false
	s.stock[c[layer]] += 1
	c[layer] = ""
	if not c.room:
		Layout.refund(s, c)
	return true


static func move(s: Dictionary, a: int, b: int) -> bool:
	if not _valid(a) or not _valid(b) or a == b or not (s.cells[a].room or s.cells[a].foe):
		return false
	var c: Dictionary = s.cells[a]
	s.cells[a] = s.cells[b]
	s.cells[b] = c
	return true


static func empty(s: Dictionary) -> void:
	for i in 20:
		while take(s, i):
			pass
	s.roads.clear()


# JSON turns integers into floats. Validate before converting and rebuilding
# only game fields, including when importing a browser save.
static func _whole(value, low := 0, high := 9007199254740991) -> bool:
	return (value is int or value is float) and value >= low and value <= high and value == floor(value)


static func restore(data) -> Dictionary:
	return _load_state(data, false)


static func import_legacy(data) -> Dictionary:
	return _load_state(data, true)


static func _load_state(data, legacy: bool) -> Dictionary:
	var version := 4 if legacy else VERSION
	if not data is Dictionary or not _whole(data.get("version"), version, version):
		return {}
	if not _whole(data.get("round"), 1) or not _whole(data.get("gold")) or not _whole(data.get("total")):
		return {}
	if not legacy and (not data.get("levels") is Dictionary or not _whole(data.get("earned"), int(data.gold))):
		return {}
	if not data.get("cells") is Array or data.cells.size() != 20 or not data.get("roads") is Array or data.roads.size() > 31:
		return {}
	if not data.get("stock") is Dictionary or not data.get("draw") is Array or data.draw.size() != 4:
		return {}
	var s := {
		"version": VERSION, "round": int(data.round), "gold": int(data.gold),
		"earned": int(data.gold if legacy else data.earned), "total": int(data.total),
		"levels": {}, "stock": {}, "cells": [], "roads": [], "draw": [], "report": null,
	}
	for k in TYPES:
		if not _whole(data.stock.get(k)) or (not legacy and not _whole(data.levels.get(k), 1, MAX_LEVEL)):
			return {}
		s.stock[k] = int(data.stock[k])
		s.levels[k] = 1 if legacy else int(data.levels[k])
	for i in 4:
		var k = data.draw[i]
		if k not in (ROOMS if i < 2 else FOES) or k in s.draw:
			return {}
		s.draw.append(k)
	var gates := {"entry": 0, "exit": 0}
	for c in data.cells:
		if not c is Dictionary or not c.has_all(["room", "foe"]):
			return {}
		var room = "" if legacy and c.room == null else c.room
		var foe = "" if legacy and c.foe == null else c.foe
		if room not in (ROOMS + ["", "entry", "exit"]) or foe not in (FOES + [""]):
			return {}
		var cell := {"room": room, "foe": foe}
		var extras = c.get("extras", [])
		if not extras is Array:
			return {}
		if extras:
			if not foe or legacy or extras.size() + 1 > capacity(s, cell):
				return {}
			for kind in extras:
				if kind not in FOES:
					return {}
			cell.extras = extras.duplicate()
		if room in gates:
			if foe:
				return {}
			gates[room] += 1
		if c.has("layout"):
			if legacy or not editable(cell):
				return {}
			var half := Layout.extent(cell, room_scale(s.levels.get(room, 1)))
			if Layout.validate(cell, c.layout, half):
				return {}
			if c.layout:
				cell.layout = Layout.restored(c.layout, half)
		s.cells.append(cell)
	if gates.entry != 1 or gates.exit != 1:
		return {}
	for edge in data.roads:
		if not edge is String or edge.length() > 5:
			return {}
		var parts: PackedStringArray = edge.split("-")
		if parts.size() != 2:
			return {}
		var a := parts[0].to_int()
		var b := parts[1].to_int()
		if key(a, b) != edge or not road(s, a, b):
			return {}
	if not legacy and data.has("town"):
		s.town = Town.restore(data.town)
		if not s.town: return {}
	if data.get("report") == null:
		return s
	var report = data.report
	if not report is Dictionary or not _whole(report.get("gold"), 0, s.earned) or not report.get("heroes") is Array:
		return {}
	var imported: bool = legacy or (report.get("legacy") is bool and report.legacy)
	if imported and s.has("town"): return {}
	var party := Town.party(s.town,HEROES) if s.has("town") else roster(1 if imported else s.round)
	if report.heroes.size() != party.size():
		return {}
	s.report = {"gold": int(report.gold), "bell": null, "heroes": []}
	if s.has("town"):
		s.report.home = Town.restore(report.get("home"))
		if not s.report.home or s.report.home.orders != s.town.orders: return {}
	if imported:
		s.report.legacy = true
	if report.get("bell") != null:
		var bell = report.bell
		if not bell is Dictionary or not _whole(bell.get("i"), 0, party.size() - 1):
			return {}
		if typeof(bell.get("time")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(bell.time) or bell.time < 0:
			return {}
		s.report.bell = {"i": int(bell.i), "time": float(bell.time)}
	for i in party.size():
		var h = report.heroes[i]
		if not h is Dictionary or not h.get("line") is String or not _whole(h.get("hp"), 0, party[i].max):
			return {}
		if not legacy and (h.get("kind") not in [party[i].kind] or h.get("name") not in [party[i].name]):
			return {}
		s.report.heroes.append({"hp": int(h.hp), "line": h.line, "kind": party[i].kind, "name": party[i].name})
	return s


static func _route_trap(p: Dictionary, trap: Dictionary, level: int) -> void:
	match trap.get("effect", "spike"):
		"spike":
			p.trap = stats("trap", level).atk # One free dodge for the ranger.
			p.danger += p.trap
		"poison": p.danger += Types.poison_damage(level)
		"ice", "push": p.danger += 1
		"plate":
			for link in trap.get("links", []):
				p.danger += stats("trap", level).atk * link.get("shots", 1) if link.kind == "bow" else 1


static func _paths(s: Dictionary, path: Array, edges: Array, dist: Array, out: Array) -> void:
	var current: int = path.back()
	if dist[current] == 0:
		var p := {"path": path, "danger": 0, "chest": 0, "magic": 0, "shrine": 0, "foe": 0, "trap": 0}
		for i in path:
			var c: Dictionary = s.cells[i]
			for kind in foes(c):
				p.foe += 1
				p.danger += stats(kind, s.levels[kind]).atk
			for item in c.get("layout", {}).get("items", []):
				if item.kind == "chest":
					p.chest += 1
				elif item.kind == "trap":
					_route_trap(p, item, s.levels.trap)
			match c.room:
				"trap": _route_trap(p, c.get("layout", {}), s.levels.trap)
				"chest": p.chest += 1
				"shrine": p.shrine += 1
				"spring", "forge": p.magic += 1
		out.append(p)
		return
	for j in edges[current]:
		if j not in path and path.size() + dist[j] <= dist[path[0]] + 4:
			_paths(s, path + [j], edges, dist, out)


static func _score(p: Dictionary, kind: String, first: Array) -> int:
	var score: int = p.path.size() * 10000 + p.danger
	match kind:
		"rogue":
			score -= p.chest * 1000000
			for i in p.path:
				if i in first:
					score += 500
		"ranger": score = (p.danger - p.trap) * 100 + p.path.size()
		"mage": score -= p.magic * 1000000
		"paladin": score -= p.shrine * 1000000
		"berserker": score -= p.foe * 1000000
	return score


static func routes(s: Dictionary) -> Array:
	var first := -1
	var last := -1
	var edges := []
	var dist := []
	for i in 20:
		match s.cells[i].room:
			"entry": first = i
			"exit": last = i
		edges.append([])
		dist.append(99)
		for j in neighbors(i):
			if key(i, j) in s.roads:
				edges[i].append(j)
	# Precompute remaining distance, then search only simple paths within
	# four steps of the shortest one, even for a fully roaded grid.
	dist[last] = 0
	var queue := [last]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for j in edges[i]:
			if dist[j] == 99:
				dist[j] = dist[i] + 1
				queue.append(j)
	var candidates := []
	if dist[first] < 99:
		_paths(s, [first], edges, dist, candidates)
	if s.has("town"):
		return Town.paths(s.town,candidates)
	var best := []
	for hero in roster(s.round):
		var path := []
		var score := 100000000
		for p in candidates:
			var rank := _score(p, hero.kind, [] if best.is_empty() else best[0])
			if rank < score:
				score = rank
				path = p.path
		best.append(path)
	return best


static func advance(s: Dictionary) -> bool:
	if s.report == null:
		return false
	if s.has("town"):
		s.town = s.report.home
	s.round += 1
	s.report = null
	_deal(s)
	return true


static func settle(s: Dictionary, day: Day) -> bool:
	if day.booked or s.report != null or not day.is_done() or s != day.initial:
		return false
	if day.team[0].path.is_empty():
		return false
	day.booked = true
	s.gold += day.gold
	s.earned += day.gold
	s.report = {"gold": day.gold, "bell": day.bell_use, "heroes": []}
	if s.has("town"):
		s.report.home = Town.returned(s.town,day)
	for h in day.team:
		if h.hp > 0:
			s.total += 1
		s.report.heroes.append({"hp": h.hp, "name": h.name, "kind": h.kind, "line": " · ".join(h.log)})
	return true


class Day:
	signal sound(key: String)
	const G = preload("res://game.gd")
	const Motion = preload("res://room_motion.gd")
	const Nav = preload("res://room_nav.gd")
	const Clash = preload("res://skirmish.gd")
	const Expedition = preload("res://expedition.gd")
	const Scout = preload("res://trap_scout.gd")
	const Effects = preload("res://trap_effects.gd")
	const Escape = preload("res://trap_escape.gd")
	const Wires = preload("res://wires.gd")
	const Atlas = preload("res://art/atlas.gd")

	var initial: Dictionary
	var time := 0.0
	var gold := 0
	var bell := true
	var bell_use = null
	var booked := false
	var fx := []
	var alert := ""
	var until := 0.0
	var map := []
	var guards := []
	var wired_rooms: Array[int] = []
	var team: Array[Dictionary]
	var expedition: Expedition

	func _init(s: Dictionary) -> void:
		initial = s.duplicate(true)
		for base in s.cells:
			var c: Dictionary = base.duplicate(true)
			var room := G.stats(c.room, s.levels.get(c.room, 1))
			var floor_kind: String = c.room if c.room else (c.foe if c.foe else "hall")
			var growth := G.room_scale(s.levels.get(c.room, 1))
			c.merge({"user": -1, "cleared": false, "p": 0.0, "open": false, "fixture":room,
				"mobs":[], "fighters":[], "crossings":{}, "growth":growth,
				"half": (Atlas.EXTENTS[floor_kind] * growth).round()})
			var kinds := G.foes(c)
			Layout.prepare(c, kinds.size())
			Scout.prepare(c)
			if Wires.prepare(c):
				wired_rooms.append(map.size())
			for kind in kinds:
				var level: int = s.levels[kind]
				c.mobs.append(Clash.monster(c, map.size(), kind, c.mobs.size(), kinds.size(), G.stats(kind, level), level))
			if c.foe:
				guards.append(map.size())
			map.append(c)
		_layout_grid()
		var paths := G.routes(s)
		team = G.Town.party(s.town,G.HEROES) if s.has("town") else G.roster(s.round)
		if s.has("town"):
			expedition = Expedition.new(self)
		for i in team.size():
			var h := team[i]
			var seat := i%3 if expedition else i
			var first: int = -1 if paths[i].is_empty() else paths[i][0]
			h.merge({"i": i, "path": paths[i], "step": 0, "at": first, "from": first,
				"hp": h.max, "shield": h.kind == "paladin", "ward": 1 if h.kind == "paladin" else 0,
				"dodge": h.kind == "ranger", "blocked": false, "done": first == -1,
				"local_pos": Motion.entry(3 if expedition else team.size(), seat), "facing": 1,
				"delay": seat*0.19+(h.group*1.52 if expedition else 0.0), "log": [], "strikes": 0, "alpha": 0.0 if expedition else 1.0, "target_id": -1,
				"slot": seat, "lane": 0.0, "disarming":false, "avoiding":false, "wait_trap":false,
				"frost":0.0, "poison":0.0, "push_time":0.0, "push_dir":Vector2.ZERO})
			_phase(h, "enter")

	func _layout_grid() -> void:
		# Enlarge only affected rows and columns. Keep four units on each
		# side for the steps, including between two maximum-size rooms.
		var cols := PackedFloat32Array([74, 74, 74, 74, 74])
		var rows := PackedFloat32Array([74, 74, 74, 74])
		for i in map.size():
			var row := floori(i / 5.0)
			cols[i % 5] = maxf(cols[i % 5], map[i].half.x + 4)
			rows[row] = maxf(rows[row], map[i].half.y + 4)
		var v := 0.0
		for y in rows.size():
			if y:
				v += rows[y - 1] + rows[y]
			var u := 0.0
			for x in cols.size():
				if x:
					u += cols[x - 1] + cols[x]
				map[y * 5 + x].grid = Vector2(u, v)

	func keep_patrols(previous: Day) -> void:
		for i in guards:
			var old: Dictionary = previous.map[i]
			var c: Dictionary = map[i]
			if c.room == old.room and c.half == old.half and G.foes(c) == G.foes(old) and c.get("layout") == old.get("layout"):
				for m in c.mobs:
					m.guard = old.mobs[m.slot].guard
					m.guard.bind_floor(c)

	func roam(dt: float) -> void:
		for i in guards:
			for m in map[i].mobs:
				if m.phase == "patrol":
					m.guard.tick(dt)

	func is_done() -> bool:
		for h in team:
			if not h.done:
				return false
		return true

	func _say(text: String) -> void:
		alert = text
		until = time + 1.8

	func _effect(h: Dictionary, kind: String, who: String, text: String, color := Color("#ffdb76"), duration := 0.68, mob := {}) -> void:
		fx.append({"h": h, "at": h.at, "kind": kind, "who": who, "text": text,
			"color": color, "t": time, "duration": duration, "facing": h.facing, "mob":mob})

	func bless(i: int) -> bool:
		if not bell or i < 0 or i >= team.size():
			return false
		var h := team[i]
		if h.done or h.hp <= 0 or h.phase == "exit" or h.shield:
			return false
		bell = false
		bell_use = {"i": i, "time": time}
		h.ward = 1
		h.shield = true
		_effect(h, "block", "hero", "庇护")
		sound.emit("bell")
		_say("铜铃庇护 · " + h.name + "将抵挡下一击")
		return true

	func _phase(h: Dictionary, phase: String) -> void:
		if phase == "dead":
			Scout.release(h)
			if expedition: expedition.record(self,h,h.name+"倒在"+expedition.location(self,h.at))
		if phase in ["dead", "exit"]:
			Effects.clear(h)
			h.erase("evade")
			h.erase("resume_service")
		h.avoiding = false
		h.wait_trap = false
		h.gate_wait = false
		h.phase = phase
		h.a = 0.0
		h.p = 0.0
		h.once = false
		h.pose = "idle"
		h.pose_p = -1.0
		h.offset = 0.0
		h.lift = 0.0

	func _log(h: Dictionary, msg: String) -> void:
		h.log.append(msg)
		_say(h.name + " · " + msg)

	func _pay(h: Dictionary, amount: int, title: String, mob := {}) -> void:
		gold += amount
		_log(h, "%s +%d 金" % [title, amount])
		_effect(h, "coin", "foe" if mob else "room", "+%d 金" % amount, Color("#ffdb75"), 1.15, mob)
		sound.emit("coin")

	func _hurt(h: Dictionary, kind: String, amount: int, title: String) -> void:
		var dodged: bool = h.dodge and kind == "spike"
		h.blocked = h.shield or dodged
		if h.blocked:
			if dodged:
				h.dodge = false
			else:
				h.ward -= 1
				h.shield = h.ward > 0
			sound.emit("block")
			_effect(h, "block", "hero", "闪避" if dodged else "格挡")
			_log(h, ("闪避" if dodged else "挡下") + title)
			return
		if not amount:
			return
		if expedition and amount>=h.hp and h.hp>0 and expedition.save_ally(self,h):
			h.blocked = true
			return
		h.hp = maxi(0, h.hp - amount)
		if kind == "venom":
			sound.emit("venom")
			_effect(h, "", "hero", "毒 −%d" % amount, Color("#bcff76"), 0.78)
		else:
			sound.emit("ouch")
			_effect(h, kind, "hero", "−%d" % amount, Color("#ff906e"), 0.76)
		_log(h, "%s −%d" % [title, amount])

	func _next(h: Dictionary) -> void:
		var c: Dictionary = map[h.at]
		if c.user == h.i:
			c.user = -1
			if c.room != "chest":
				c.p = 0.0
		h.depart = h.local_pos
		h.from = h.at
		h.step += 1
		h.at = h.path[h.step]
		# Only visitors sharing the next bridge need distinct lanes.
		var count := 0
		h.slot = 0
		for other in team:
			if expedition and h.group != other.group: continue
			var idx: int = other.path.find(h.from)
			if idx >= 0 and idx + 1 < other.path.size() and other.path[idx + 1] == h.at:
				count += 1
				if other.i < h.i:
					h.slot += 1
		h.lane = h.slot - (count - 1) * 0.5
		# Match stride after a shared victory. Everyone starts moving now,
		# reaching the narrowest part of the bridge a few steps apart.
		var span: float = c.grid.distance_to(map[h.at].grid)
		h.second_leg = 0.65 * span / Atlas.PITCH
		var middle := maxf(time + h.second_leg, c.crossings.get(h.at, -1.0) + 0.16)
		c.crossings[h.at] = middle
		h.first_leg = middle - time
		h.arrival = Motion.arrival(map[h.at], h.at - h.from, h.slot, count)
		h.watch_walk = h.poison > 0 or not c.spikes.is_empty() or not map[h.at].spikes.is_empty()
		h.detour = h.watch_walk or c.has("layout") or map[h.at].has("layout") or not c.blocks.is_empty() or not map[h.at].blocks.is_empty()
		if h.detour:
			_crossing(h, c, map[h.at], span)
		_phase(h, "walk")
		h.pose = "run"

	# Use the same lane on both thresholds. The two floor paths are local to
	# their rooms. Only the bridge is interpolated in world space by the board.
	func _crossing(h: Dictionary, src: Dictionary, dst: Dictionary, span: float) -> void:
		var step: int = h.at - h.from
		var axis := 0 if absi(step) == 1 else 1
		var along := Vector2(1 if axis == 0 else -1, 0.5) * signi(step)
		h.walk_dir = along
		var side := Vector2(-1, 0.5 if axis == 0 else -0.5)
		var lane := side * clampf(h.lane * 12, -14, 14) * signf(along.x)
		h.leave = along * src.half[axis] + lane
		h.enter = -along * dst.half[axis] + lane
		if dst.walls or dst.gates:
			# Start searching at the threshold rather than crossing a maze on
			# the short bridge timer. Keep each visitor's lane through the door.
			h.arrival = h.enter + along * 10.0
			var exit_step: int = h.path[h.step + 1] - h.at
			var dir := Vector2.RIGHT if absi(exit_step) == 1 else Vector2.DOWN
			h.search_goal = Maze.project(dir * signi(exit_step) * (dst.half - Vector2(10, 10)))
		elif dst.room == "trap" and not dst.foe and not dst.get("layout", {}).has("fixture") and not dst.pieces:
			# The ordinary room funnels arrivals towards the centre. A warning
			# moves that waypoint to the safe edge before they step on it.
			h.arrival = -along * 14.0 + lane * 0.4
		h.arrival = Nav.free_point(dst, h.arrival)
		h.leg_rev = -1
		h.leg_base = 0.0
		h.out_route = Nav.path(src, h.depart, h.leave)
		h.in_route = Nav.path(dst, h.enter, h.arrival)
		h.out_end = src.half[axis] / span
		h.in_start = 1.0 - dst.half[axis] / span
		if src.walls or dst.walls or h.watch_walk:
			# Constant floor speed for long detours and precise trap contacts.
			var t_out := maxf(0.01, Nav.length(h.out_route) / 121.0)
			var t_in := maxf(0.01, Nav.length(h.in_route) / 121.0)
			if src.room == "entry" and h.watch_walk:
				t_out = h.first_leg * src.half[axis] * 2.0 / span
			var t_bridge := maxf(0.14, (span - src.half[axis] - dst.half[axis]) / 140.0)
			var duration := t_out + t_bridge + t_in
			h.out_end = t_out / duration
			h.in_start = (t_out + t_bridge) / duration
			h.first_leg = duration * 0.5
			h.second_leg = duration * 0.5

	func _approach(h: Dictionary, c: Dictionary, dest: Vector2) -> void:
		h.arrival = h.local_pos
		h.target = dest
		if c.has("layout") or c.blocks or c.spikes:
			h.erase("_via")
			h.target = Nav.free_point(c, dest)
			h.route_in_room = Scout.route(c, h, h.arrival, h.target)
			h.approach_rev = c.danger_rev
			h.travel = maxf(0.32, Nav.length(h.route_in_room) / 125.0)
		else:
			h.travel = clampf(h.arrival.distance_to(h.target) / 88.0, 0.32, 1.05 * c.growth)
		h.facing = -1 if h.target.x < h.arrival.x else 1
		_phase(h, "approach")
		h.avoiding = h.get("route_detour", false) and not c.spikes.is_empty()
		h.pose = "run"

	func _begin_room(h: Dictionary, c: Dictionary) -> void:
		h.loot_id = -1
		for i in c.pieces.size():
			var box: Dictionary = c.pieces[i]
			if box.kind == "chest" and not box.open and box.user == -1:
				box.user = h.i
				h.loot_id = i
				_approach(h, c, box.pos + Motion.contact("chest", 0.8))
				return
		if not c.room or c.room == "trap":
			_next(h)
			return
		var single: bool = c.room in ["shop", "chest", "forge"]
		var skip: bool = c.room == "chest" and (c.open or c.user >= 0)
		if c.room == "shop" and (h.hp == h.max if expedition else h.hp * 2 > h.max):
			_log(h, "略过药铺")
			skip = true
		if expedition and c.room == "shop" and not skip and not expedition.bottles:
			expedition.sold_out(self,h)
			_next(h)
			return
		# Only the prop is exclusive. Companions are already inside and can
		# explore while a visitor opens the chest or uses the forge.
		if single and (c.user >= 0 or (skip and _customer_near(h, c))):
			_look_around(h, not skip)
			return
		if skip:
			_next(h)
			return
		if single:
			c.user = h.i
		# Two different bridges may merge here. Claim a free spot around the
		# fixture using actual arrivals, independent of bridge lanes.
		h.station_id = 0
		if not single:
			var occupied := []
			for other in team:
				if other.i != h.i and other.at == h.at and not other.done and other.phase in ["approach", c.room] and other.loot_id < 0:
					occupied.append(other.station_id)
			while h.station_id in occupied:
				h.station_id += 1
		_approach(h, c, Motion.station(c, h.station_id))

	func _customer_near(h: Dictionary, c: Dictionary) -> bool:
		if c.room != "shop":
			return false
		for other in team:
			if other.at == h.at and other.hp > 0 and (other.hp < other.max if expedition else other.hp*2<=other.max):
				if other.phase == "combat" or (other.phase == "walk" and other.p > 0.35):
					return true
		return false

	func _look_around(h: Dictionary, wants: bool) -> void:
		h.erase("_via")
		h.wants_service = wants
		h.poi = 0
		var occupied := []
		for other in team:
			if other.phase == "explore" and other.at == h.at:
				occupied.append(other.poi)
		while h.poi in occupied:
			h.poi += 1
		_phase(h, "explore")

	func _finish_service(h: Dictionary, c: Dictionary) -> void:
		# Pass the counter or anvil to the next customer. Stay together for
		# the upcoming encounter instead of sending one hero on alone.
		for other in team:
			if other.at == h.at and other.phase == "explore" and other.wants_service and not other.has("evade"):
				c.user = -1
				c.p = 0.0
				_begin_room(other, c)
				_look_around(h, false)
				return
		_next(h)

	func _explore(h: Dictionary, c: Dictionary, dt: float) -> void:
		if c.user == -1 and not _customer_near(h, c):
			if h.wants_service:
				_begin_room(h, c)
			else:
				_next(h)
			return
		var goal := Motion.explore(c, h.poi, h.a)
		var last: Vector2 = h.local_pos
		if c.spikes:
			h.local_pos = Scout.advance(c, h, last, TrapNav.landing(c, Nav.free_point(c, goal)), dt * 50.0)
		else:
			h.local_pos = Nav.advance(c, h, last, goal, dt * 50.0) if c.blocks or c.walls else last.move_toward(goal, dt * 50.0)
		h.pose = "run" if last.distance_to(h.local_pos) > dt * 25 else "idle"
		if absf(h.local_pos.x - last.x) > dt * 4:
			h.facing = signf(h.local_pos.x - last.x)
		if c.spikes:
			_plates(h, h.at)

	func _progress(h: Dictionary, seconds: float) -> bool:
		h.prev_p = h.p
		h.p = minf(1.0, h.a / seconds)
		return h.p >= 1.0

	func _beat(h: Dictionary, point: float) -> bool:
		return h.prev_p < point and h.p >= point

	func _reach(p: float, hold: float) -> float:
		# Hold the outstretched hand at frame two until the exchange ends.
		return minf(smoothstep(0, 0.1, p), 1 - smoothstep(hold, hold + 0.2, p)) * (2.0 / 15)

	func _once(h: Dictionary, at: float) -> bool:
		if h.once or h.a < at:
			return false
		h.once = true
		return true

	# Keep the bridge fraction for the camera, but use actual path lengths
	# for both floor legs. Replan from the feet when an ally gives warning.
	func _watched_walk(h: Dictionary, dt: float) -> bool:
		var leaving: bool = h.p < h.out_end
		if not leaving and h.p < h.in_start:
			h.p = minf(h.in_start, h.p + dt / (h.first_leg + h.second_leg))
			h.walk_dir = h.leave - h.enter
			h.leg_rev = -1
			h.avoiding = false
			if h.p >= h.in_start:
				h.local_pos = h.enter
			return false
		var index: int = h.from if leaving else h.at
		var floor_cell: Dictionary = map[index]
		var end: float = h.out_end if leaving else 1.0
		if h.leg_rev != floor_cell.danger_rev:
			h.leg_base = h.p
			h.leg_rev = floor_cell.danger_rev
			if not leaving:
				h.arrival = TrapNav.landing(floor_cell, h.arrival)
			h.leg = Scout.route(floor_cell, h, h.local_pos, h.leave if leaving else h.arrival)
			h.avoiding = h.route_detour
			var duration := maxf(0.01, Nav.length(h.leg) / 121.0)
			if floor_cell.room == "entry":
				duration = h.out_end * (h.first_leg + h.second_leg)
			h.leg_rate = (end - h.leg_base) / duration
		h.gate_wait = h.leg.is_empty()
		if h.gate_wait:
			h.pose = "idle"
			return true
		var last: Vector2 = h.local_pos
		h.p = minf(end, h.p + h.leg_rate * dt)
		h.local_pos = Nav.sample(h.leg, inverse_lerp(h.leg_base, end, h.p))
		h.walk_dir = h.local_pos - last
		if floor_cell.danger_rev and not TrapNav.safe(floor_cell, last, last) and TrapNav.safe(floor_cell, h.local_pos, h.local_pos):
			h.leg_rev = -1
		return _plates(h, index)

	func _walk(h: Dictionary, c: Dictionary, dt: float) -> void:
		h.pose = "run"
		h.prev_p = h.p
		if h.watch_walk:
			if _watched_walk(h, dt):
				return
		else:
			h.p = h.a * 0.5 / h.first_leg if h.a < h.first_leg else minf(1, 0.5 + (h.a - h.first_leg) * 0.5 / h.second_leg)
		if h.detour and not h.watch_walk:
			if h.p <= h.out_end:
				var last: Vector2 = h.local_pos
				h.local_pos = Nav.sample(h.out_route, h.p / h.out_end)
				h.walk_dir = h.local_pos - last
			elif h.p >= h.in_start:
				var last: Vector2 = h.enter if h.prev_p < h.in_start else h.local_pos
				h.local_pos = Nav.sample(h.in_route, (h.p - h.in_start) / (1.0 - h.in_start))
				h.walk_dir = h.local_pos - last
			else:
				h.walk_dir = h.leave - h.enter
		if _beat(h, 0.22):
			for m in c.mobs:
				if m.phase == "patrol":
					m.guard.reserve(c, h.arrival, h.first_leg + h.second_leg - h.a)
		if h.p < 1.0:
			return
		h.local_pos = h.arrival
		if expedition: expedition.arrive(self,h,c)
		if c.foe and not c.cleared:
			Clash.join_room(self, c, h)
		else:
			_begin_room(h, c)

	func _disarm_started(h: Dictionary, index: int, plate: Dictionary, protected_link := -1) -> void:
		if expedition: expedition.on_work(self,h,index,plate,protected_link)
		Wires.counter(self, h, index, plate, G.stats("trap", initial.levels.trap).atk, protected_link)

	func _plates(h: Dictionary, index: int) -> bool:
		var c: Dictionary = map[index]
		for plate in c.spikes:
			if not plate.disarmed and _trigger(h, index, plate, plate.pos):
				return true
		return false

	func _trigger(h: Dictionary, index: int, plate: Dictionary, pos: Vector2, radius := G.PLATE_RADIUS) -> bool:
		if h.i in plate.hits or ((h.local_pos - pos) * Layout.DEPTH).length() > radius:
			return false
		if not Nav.clear(map[index], h.local_pos, pos):
			return false
		plate.hits.append(h.i)
		plate.p = 1.0
		if plate.primary:
			map[index].p = 1.0
		Scout.reveal(self, h, index, plate, false)
		var first := fx.size()
		var stats := G.stats("trap", initial.levels.trap)
		if plate.effect == "plate":
			Wires.trigger(self, h, index, plate, stats)
		else:
			Effects.apply(self, h, index, plate, stats)
			if not h.blocked and plate.effect != "push":
				Escape.react(self, h, index, plate.effect, pos)
		for j in range(first, fx.size()):
			fx[j].at = index
			fx[j].anchor = pos
			fx[j].trap = plate.effect
			if fx[j].kind == "coin":
				fx[j].trap_gold = stats.gold
		if not h.hp:
			_fallen(h)
			return true
		return h.push_time > 0 or h.has("evade")

	func _fallen(h: Dictionary) -> void:
		if h.phase == "combat":
			return # The room removes all dead combatants after this tick.
		if h.phase == "walk" and h.detour:
			if h.p <= h.out_end:
				h.at = h.from
			elif h.p < h.in_start:
				h.fall_fraction = inverse_lerp(h.out_end, h.in_start, h.p)
				h.fall_pos = h.leave.lerp(h.enter, h.fall_fraction)
		var c: Dictionary = map[h.at]
		if c.user == h.i:
			c.user = -1
			c.p = 1.0 if c.open else 0.0
		for item in c.pieces:
			if item.user == h.i:
				item.user = -1
				item.p = 1.0 if item.open else 0.0
		_phase(h, "dead")

	func _extra_chest(h: Dictionary, c: Dictionary) -> void:
		var box: Dictionary = c.pieces[h.loot_id]
		_progress(h, 1.55)
		h.pose = "loot"
		h.pose_p = _reach(h.p, 0.68)
		box.p = smoothstep(0.22, 0.54, h.p)
		if _beat(h, 0.22):
			sound.emit("latch")
		if _beat(h, 0.68):
			var loot := G.stats("chest", initial.levels.chest)
			box.open = true
			h.atk += loot.atk
			_effect(h, "buff", "hero", "攻击 +%d" % loot.atk)
			_pay(h, loot.gold, "开箱")
			fx[-1].anchor = box.pos
		if h.p >= 1:
			box.user = -1
			_begin_room(h, c)

	func _announce_attack(m: Dictionary) -> void:
		_say(G.label(m.kind) + " · " + ("反攻" if m.counter else MONSTERS[m.kind].move))

	func _mob_hit(h: Dictionary, m: Dictionary) -> void:
		_hurt(h, m.kind, m.stats.atk, MONSTERS[m.kind].move)
		h.stun = 0.28
		if m.kind == "bat" and not h.blocked:
			m.hp = mini(m.stats.hp + m.stats.heal, m.hp + m.stats.heal)
			m.max = maxi(m.max, m.hp)

	func _strike(h: Dictionary, m: Dictionary) -> void:
		var damage: int = h.atk
		if h.kind == "mage" and h.strikes == 0:
			damage += 3
		elif h.kind == "berserker" and h.hp * 2 <= h.max:
			damage += 4
		elif h.kind in ["knight", "rogue"] and h.strikes % 2 == 1:
			damage += 3 if h.kind == "rogue" else 2
		h.strikes += 1
		m.hits += 1
		m.hp = maxi(0, m.hp - damage)
		m.last = time
		_effect(h, h.kind, "foe", "−%d" % damage, h.color, 0.57, m)
		sound.emit("cut")
		_say("%s · %s −%d" % [h.name, h.strike, damage])
		if not m.hp:
			_pay(h, m.stats.gold, "击败" + G.label(m.kind), m)
			if expedition: expedition.record(self,h,h.name+"击败了"+G.label(m.kind))
			sound.emit("splat")
		elif m.level >= 2 and m.hits % 2 == 0:
			m.counter = true

	func _service(h: Dictionary, c: Dictionary) -> void:
		var v: Dictionary = c.fixture
		match c.room:
			"chest", "forge":
				h.atk += v.atk
				c.open = c.room == "chest"
				_effect(h, "buff", "hero", "攻击 +%d" % v.atk)
				_pay(h, v.gold, "开箱" if c.open else "锻造")
			"shrine":
				h.ward = maxi(h.ward, v.ward)
				h.shield = true
				_effect(h, "block", "hero", "圣盾 ×%d" % h.ward)
				if v.gold:
					_pay(h, v.gold, "祈福")
				else:
					_log(h, "获得圣盾")
				sound.emit("bell")
			"spring", "shop":
				if expedition and c.room == "shop":
					if not expedition.bottles:
						expedition.sold_out(self,h)
						return
					expedition.sell(self,h)
				var n := mini(h.max - h.hp, v.heal)
				h.hp += n
				sound.emit("heal")
				_effect(h, "heal", "hero", "+%d" % n if n else "满血", Color("#83ffba"), 0.79)
				if v.gold:
					_pay(h, v.gold, "买药" if c.room == "shop" else "星泉")
				else:
					_log(h, "星泉 +%d" % n)

	func tick(dt: float) -> void:
		time += dt
		if expedition: expedition.tick(self)
		for i in wired_rooms:
			Wires.tick(self, i, dt)
		roam(dt)
		for c in map:
			if c.room in ["shrine", "spring", "exit"]:
				c.p = 0.0
			for plate in c.spikes:
				plate.p = maxf(0, plate.p - dt * (1.8 if plate.effect == "spike" else 1.18))
				if plate.primary:
					c.p = plate.p
		for i in range(fx.size() - 1, -1, -1):
			if time - fx[i].t >= fx[i].duration:
				fx.remove_at(i)
		for h in team:
			if h.done or time < h.delay or (h.hp <= 0 and h.phase == "combat"):
				continue
			var c: Dictionary = map[h.at]
			if expedition and h.phase == "enter": h.alpha = 1.0
			if Effects.tick(self, h, dt) or (h.has("evade") and Escape.tick(self, h, dt)):
				continue
			if (expedition and expedition.assist(self,h)) or Scout.think(self, h, dt):
				continue
			var move_dt := dt * Types.speed(h)
			h.a += move_dt if h.phase in ["walk", "approach"] else dt
			match h.phase:
				"enter":
					if h.i == 0 and _once(h, 0.0):
						sound.emit("door")
					if _progress(h, 0.55):
						_next(h)
				"walk":
					_walk(h, c, move_dt)
				"explore":
					_explore(h, c, move_dt)
				"combat":
					pass # All fighters move after this tick's arrivals.
				"approach":
					if c.spikes and h.approach_rev != c.danger_rev:
						_approach(h, c, h.target)
					h.gate_wait = c.gates and h.route_in_room.is_empty()
					if h.gate_wait:
						h.pose = "idle"
						continue
					h.pose = "run"
					_progress(h, h.travel)
					if c.has("layout") or c.blocks or c.spikes:
						var prev: Vector2 = h.local_pos
						h.local_pos = Nav.sample(h.route_in_room, h.p)
						if c.danger_rev and not TrapNav.safe(c, prev, prev) and TrapNav.safe(c, h.local_pos, h.local_pos):
							h.approach_rev = -1
						if absf(h.local_pos.x - prev.x) > 0.05:
							h.facing = signf(h.local_pos.x - prev.x)
					else:
						h.local_pos = Motion.approach(h.arrival, h.target, h.p)
					if c.spikes and _plates(h, h.at):
						continue
					if h.p >= 1:
						h.facing = 1 if h.loot_id >= 0 or c.room in ["shop","forge","chest"] else (-1 if h.target.x > 10 else 1)
						_phase(h, "extra_chest" if h.loot_id >= 0 else c.room)
						if h.has("resume_service"):
							if h.phase == h.resume_service.phase:
								h.p = h.resume_service.p
								h.a = h.resume_service.a
							h.erase("resume_service")
				"extra_chest":
					_extra_chest(h, c)
				"dead":
					h.pose = "die"
					_progress(h, 0.77)
					if _once(h, 0.15):
						sound.emit("death")
						_log(h, "倒下")
					if h.a > 1.35:
						h.done = true
						h.alpha = 0.36
				"chest":
					_progress(h, 1.55)
					h.pose = "loot"
					h.pose_p = _reach(h.p, 0.68)
					c.p = smoothstep(0.22, 0.54, h.p)
					if _beat(h, 0.22):
						sound.emit("latch")
					if _beat(h, 0.68):
						_service(h, c)
					if h.p >= 1:
						_next(h)
				"shop":
					_progress(h, 2.05)
					# The merchant lets go of the flask at frame 11 of 16.
					c.p = minf(1, h.p * 0.70 / 0.45)
					if h.p < 0.58:
						h.pose = "loot"
						h.pose_p = _reach(h.p, 0.58)
					else:
						h.pose = "drink"
						h.pose_p = maxf(1.0 / 15, (h.p - 0.58) / 0.42)
					if _beat(h, 0.31):
						sound.emit("tender")
					if _beat(h, 0.67):
						sound.emit("sip")
					if _beat(h, 0.80):
						_service(h, c)
					if h.p >= 1:
						_finish_service(h, c)
				"forge":
					_progress(h, 1.65)
					var elapsed: float = h.p - (0.62 if h.p >= 0.62 else 0.27)
					c.p = elapsed / 0.17 if elapsed >= 0 and elapsed < 0.17 else 0.0
					if h.p < 0.79:
						h.pose = "loot"
						h.pose_p = (2.0 if elapsed >= 0 and elapsed < 0.05 else 1.0) / 15
					else:
						h.pose = "idle"
					if _beat(h, 0.27) or _beat(h, 0.62):
						sound.emit("anvil")
					if _beat(h, 0.62):
						_service(h, c)
					if h.p >= 1:
						_finish_service(h, c)
				"shrine", "spring":
					if expedition and c.room=="shrine" and expedition.pray(self,h,c):
						h.a = minf(h.a,2.0)
						continue
					_progress(h, 1.4)
					c.p = maxf(c.p, h.p)
					if h.phase == "spring":
						if h.p < 0.33:
							h.pose = "loot"
							h.pose_p = _reach(h.p, 0.16)
						else:
							h.pose = "drink"
							h.pose_p = maxf(1.0 / 15, (h.p - 0.33) / 0.67)
						if _beat(h, 0.51):
							sound.emit("sip")
					else:
						h.pose = "loot" if h.p < 0.62 else "block"
						h.pose_p = 0.24 * sin(PI * minf(h.p / 0.62, 1))
					if _beat(h, 0.62):
						_service(h, c)
					if h.p >= 1:
						_next(h)
				"exit":
					_progress(h, 1.0)
					h.alpha = minf(1, (1 - h.p) * 1.4)
					c.p = maxf(c.p, h.p)
					if _once(h, 0.12):
						sound.emit("door")
						_pay(h, 10 if h.elite else 5, "离开")
					if h.p >= 1:
						h.done = true
		for i in guards:
			var c: Dictionary = map[i]
			if not c.cleared and (c.fighters or c.mobs.any(func(m): return m.phase == "die" and not m.cleared)):
				Clash.tick(self, c, dt)
