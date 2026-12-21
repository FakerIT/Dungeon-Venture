extends RefCounted
## The town owns identities, never live actors. A visit is committed once, on return.
const PARTIES := ["苍盾", "赤羽", "金狮", "银月", "紫藤", "青岚", "白塔", "夜航", "铁松", "烛火"]
const COLORS := ["#71dfff","#ff927e","#ffdb78","#cbb6ff","#fdb3df","#79efbd","#e9f3ff","#839dff","#9bdca9","#ffb75c"]
const ORDERS := ["寻宝","狩猎","祈福","近道","避险","锻造"]
const JOBS := [
	["rogue","knight","mage"], ["ranger","berserker","knight"], ["paladin","mage","rogue"],
	["mage","ranger","knight"], ["rogue","paladin","berserker"], ["ranger","knight","mage"]
]
const NAMES := ["莉娅","雷恩","伊芙","洛林","巴克","温妮","塞拉","莫里","菲恩","薇拉","里奥","索恩",
	"妮可","诺亚","亚瑟","凯尔","海伦","兰斯","艾琳","希尔","科林","维克","琥珀","加文","卡娅","罗恩","艾达","里德","弗雷","米娅"]
const TEMPER := ["好奇","重义","沉着","谨慎","尚武","热心","仁慈","谨慎","逐利"]
const MAX_STOCK := 20
const SIZE := 3
const CONTRACT := 80
const SHIPMENT := 24

static func hire(s: Dictionary) -> bool:
	if s.report!=null or s.gold<CONTRACT or s.town.orders.size()>=PARTIES.size(): return false
	s.gold -= CONTRACT
	recruit(s.town)
	return true

static func restock(s: Dictionary) -> bool:
	if s.report!=null or s.gold<SHIPMENT or s.town.bottles+3>MAX_STOCK: return false
	s.gold -= SHIPMENT
	s.town.bottles += 3
	return true

static func name_of(id: int) -> String:
	var n: String = NAMES[id%NAMES.size()]
	return n if id<NAMES.size() else n+"·"+str(1+floori(id/float(NAMES.size())))

static func color(group: int) -> Color:
	return Color(COLORS[group])

static func _newcomer(town: Dictionary, slot: int) -> Dictionary:
	var id: int = town.serial
	town.serial += 1
	return {"id":id,"kind":JOBS[floori(slot/3.0)%JOBS.size()][slot%SIZE],"visits":0,
		"memories":[],"stories":[],"friend":-1,"trust":0}

static func found() -> Dictionary:
	var town := {"serial":0,"members":[],"orders":[],"renown":0,"bottles":2,"fallen":[],"news":[]}
	for i in 3:
		recruit(town)
	return town

static func recruit(town: Dictionary):
	var g: int = town.orders.size()
	if g >= PARTIES.size(): return
	town.orders.append(g%ORDERS.size())
	for j in SIZE:
		town.members.append(_newcomer(town,g*SIZE+j))

static func party(town: Dictionary, roles: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in town.members.size():
		var m: Dictionary = town.members[i]
		var h: Dictionary = roles[m.kind].duplicate()
		var group := floori(i/3.0)
		var visits: int = m.visits
		var level := 1+mini(11,visits)
		h.merge({"group":group, "kind":m.kind, "id":m.id, "level":level, "elite":visits>=4,
			"trait":TEMPER[m.id%TEMPER.size()], "color":color(group), "name":name_of(m.id),
			"route":PARTIES[group]+"队 · "+ORDERS[town.orders[group]],"learned":[], "notes":[],
			"friend":m.friend,"trust":m.trust,"rescued":false},true)
		h.max += 4 + level
		h.atk += 1 + floori(level/3.0)
		out.append(h)
	return out

static func paths(town: Dictionary, options: Array) -> Array:
	var result := []
	var counts := {}
	for i in town.orders.size():
		var best := []
		var value := -INF
		for p in options:
			var merit: float = -10*p.path.size()-p.danger
			match town.orders[i]:
				0: merit += p.chest*180
				1: merit += p.foe*130
				2: merit += p.shrine*185
				3: merit -= 55*p.path.size()
				4: merit -= 40*p.danger
				5: merit += 140*p.magic
			merit -= 18*counts.get(str(p.path),0)
			if merit>value:
				best = p.path
				value = merit
		counts[str(best)] = counts.get(str(best),0)+1
		for seat in SIZE: result.append(best)
	return result

static func returned(town: Dictionary, day) -> Dictionary:
	var home := town.duplicate(true)
	var alive := 0
	for h in day.team:
		var m: Dictionary = home.members[h.i]
		if not h.hp:
			home.fallen.push_front("第 %d 天　%s队的%s倒在%s，曾平安归来 %d 次" % [
				day.initial.round,PARTIES[h.group],h.name,day.expedition.location(day,h.at),m.visits])
			home.members[h.i] = _newcomer(home,h.i)
			continue
		alive += 1
		m.visits += 1
		m.friend = h.friend
		m.trust = h.trust
		for place in h.learned:
			m.memories.erase(place)
			m.memories.push_front(place)
		m.memories = m.memories.slice(0,12)
		var story: String = "平安归来" if not h.notes else "。".join(h.notes.slice(0,2))
		m.stories.push_front("第 %d 天　%s"%[day.initial.round,story])
		m.stories = m.stories.slice(0,6)
	home.fallen = home.fallen.slice(0,32)
	home.renown += alive + 2*day.expedition.rescues
	home.bottles = mini(MAX_STOCK,day.expedition.bottles+1)
	home.news = []
	for event in day.expedition.events:
		home.news.push_front(event.text)
	home.news = home.news.slice(0,12)
	return home

static func _int(v, low: int, high: int) -> bool:
	return (v is int or v is float) and v >= low and v <= high and floor(v)==v

static func _list(v, limit: int) -> bool:
	if not v is Array or v.size()>limit: return false
	for t in v:
		if not t is String or t.length()>240: return false
	return true

static func restore(v) -> Dictionary:
	if not v is Dictionary or not _int(v.get("serial"),9,100000000) or not _int(v.get("renown"),0,1000000000) or not _int(v.get("bottles"),0,MAX_STOCK):
		return {}
	if not v.get("orders") is Array or v.orders.size()<3 or v.orders.size()>PARTIES.size() or not v.get("members") is Array or v.members.size()!=SIZE*v.orders.size():
		return {}
	if not _list(v.get("fallen"),32) or not _list(v.get("news"),12): return {}
	var clean := {"serial":int(v.serial),"members":[],"orders":[],"renown":int(v.renown),"bottles":int(v.bottles),"fallen":v.fallen.duplicate(),"news":v.news.duplicate()}
	for k in v.orders:
		if not _int(k,0,ORDERS.size()-1): return {}
		clean.orders.append(int(k))
	var ids := {}
	for m in v.members:
		if not m is Dictionary or not _int(m.get("id"),0,clean.serial-1) or ids.has(int(m.id)) or not _int(m.get("visits"),0,100000000):
			return {}
		if m.get("kind") not in ["knight","rogue","ranger","mage","paladin","berserker"] or not _int(m.get("friend"),-1,clean.serial-1) or not _int(m.get("trust"),0,100):
			return {}
		if not _list(m.get("stories"),6) or not _list(m.get("memories"),12): return {}
		ids[int(m.id)] = true
		clean.members.append({"kind":m.kind,"visits":int(m.visits),"id":int(m.id),"friend":int(m.friend),"trust":int(m.trust),"memories":m.memories.duplicate(),"stories":m.stories.duplicate()})
	return clean
