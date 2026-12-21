extends RefCounted
## One clock and one stockroom for all the companies in the dungeon.
const Town = preload("res://town.gd")
const Nav = preload("res://room_nav.gd")
const Wires = preload("res://wires.gd")
var events := []
var shots := []
var bottles := 0
var rescues := 0
var kits := {}
var seals := {}

func _init(day):
	bottles = day.initial.town.bottles
	for index in day.map.size():
		var c: Dictionary = day.map[index]
		if c.room=="shrine" and not c.has("layout") and not c.foe:
			var w := minf(c.half.x,c.half.y)
			c.pads = [Vector2(-w*0.83, w*0.21),Vector2(w*0.83,w*0.21)]
		for p in c.spikes:
			p.mark_id = "%d/%s/%s/%d/%d"%[index,p.key,p.effect,p.pos.x,p.pos.y]

static func location(day,index: int) -> String:
	var c: Dictionary = day.map[index]
	return day.G.label(c.room if c.room else c.foe)+"（%d）"%(index+1)

func record(day,h: Dictionary,text: String):
	if events.size()<300:
		events.append({"time":day.time,"hero":h.i,"text":Town.PARTIES[h.group]+"队 · "+text})
	day._say(text)

func note(day,h: Dictionary,what: String):
	if what not in h.notes: h.notes.append(what)
	day._log(h,what)

func _bond(a: Dictionary,b: Dictionary):
	a.trust = mini(100,a.trust+1) if a.friend==b.id else 1
	a.friend = b.id

func sell(day,h: Dictionary):
	bottles -= 1
	record(day,h,h.name+"买走最后一瓶药" if not bottles else "%s买药，库存还剩 %d 瓶"%[h.name,bottles])

func sold_out(day,h: Dictionary):
	note(day,h,"没买到药")
	record(day,h,h.name+"抵达时药已售罄")
	day._effect(h,"","hero","售罄",Color("#ffac87"))

func arrive(day,h: Dictionary,c: Dictionary):
	if c.room=="chest" and c.open:
		record(day,h,h.name+"发现宝箱已被先行者打开")
	if c.spikes.any(func(p): return p.disarmed):
		record(day,h,h.name+"沿着前人清出的通道前进")
	if c.foe and c.cleared:
		record(day,h,h.name+"经过已清剿的"+day.G.label(c.foe)+"巢穴")

func on_work(day,h: Dictionary,index: int,plate: Dictionary,protected_link: int):
	var known: bool = plate.mark_id in day.initial.town.members[h.i].memories
	h.can_cover = protected_link>=0 or known
	if plate.mark_id not in h.learned:
		h.learned.append(plate.mark_id)
		if known:
			note(day,h,"认出了上次的压力板")
			record(day,h,h.name+"记得这块板，提前通知队友举盾")
		else:
			record(day,h,h.name+"尝试拆除"+location(day,index)+"的压力板")
	if protected_link>=0:
		record(day,h,"%s转向第 %d 架弩"%[h.name,protected_link+1])

func _available(h: Dictionary,index: int) -> bool:
	return h.hp>0 and not h.done and h.push_time<=0 and not h.has("evade") and Wires.present(h,index)

func intercept(day,worker: Dictionary,index: int) -> bool:
	if not worker.disarming or not worker.get("can_cover",false) or worker.shield: return false
	var guard := {}
	var mage := {}
	for friend in _crew(day,worker):
		if not _available(friend,index) or friend.get("cover_for",-1)!=worker.i: continue
		if not Nav.clear(day.map[index],friend.local_pos,worker.local_pos): continue
		if friend.kind in ["knight","paladin"]: guard = friend
		if friend.kind=="mage": mage = friend
	if not guard: return false
	var last: float = guard.get("last_block",-10.0)
	if day.time-last < (0.35 if mage else 1.6): return false
	guard.last_block = day.time
	worker.guard_flash = day.time
	_bond(worker,guard)
	_bond(guard,worker)
	note(day,worker,"拆机关时被"+guard.name+"保护")
	note(day,guard,"替"+worker.name+"挡下弩箭")
	if mage: note(day,mage,"为"+guard.name+"加固了护盾")
	record(day,guard,guard.name+"掩护"+worker.name+"拆除"+("，"+mage.name+"协助施法" if mage else ""))
	day._effect(worker,"block","hero","掩护",Color("#85ecff"))
	day.sound.emit("block")
	return true

func save_ally(day,h: Dictionary) -> bool:
	# A party brings one emergency bandage. It can't be delivered across walls.
	if kits.has(h.group): return false
	var room := floor_of(h)
	if room<0: return false
	for ally in _crew(day,h):
		if ally.i==h.i or not _available(ally,room) or ally.disarming: continue
		if not Nav.clear(day.map[room],ally.local_pos,h.local_pos): continue
		if ((ally.local_pos-h.local_pos)*Nav.GROUND).length()>112: continue
		kits[h.group] = true
		if ally.trait=="逐利" and ally.friend!=h.id and ally.hp*2<ally.max:
			ally.hp = mini(ally.max,ally.hp+4)
			note(day,ally,"私用了最后一份绷带")
			record(day,ally,ally.name+"把最后一份绷带留给了自己，"+h.name+"未获救")
			return false
		h.hp = 4 if ally.trait in ["重义","热心","仁慈"] or ally.friend==h.id else 2
		h.rescued = true
		rescues += 1
		_bond(h,ally)
		_bond(ally,h)
		note(day,h,"被"+ally.name+"救回")
		note(day,ally,"用绷带救下"+h.name)
		record(day,ally,ally.name+"用小队最后的绷带救下"+h.name)
		day._effect(h,"heal","hero","获救",Color("#7ff4c2"))
		day.sound.emit("heal")
		return true
	return false

static func floor_of(h: Dictionary) -> int:
	if h.phase=="walk":
		if not h.detour: return -1
		if h.p<=h.out_end: return h.from
		if h.p<h.in_start: return -1
	return h.at

static func _crew(day,h: Dictionary) -> Array:
	return day.team.slice(h.group*3,h.group*3+3)

func tick(day):
	for i in range(shots.size()-1,-1,-1):
		var shot: Dictionary = shots[i]
		var h: Dictionary = day.team[shot.id]
		var p: Dictionary = shot.target
		var c: Dictionary = day.map[shot.room]
		var age: float = day.time-shot.start
		if age<0.72 and _available(h,shot.room) and Nav.clear(c,shot.origin,p.pos): continue
		if age>=0.72 and _available(h,shot.room) and Nav.clear(c,shot.origin,p.pos):
			p.disarmed = true
			c.danger_rev += 1
			note(day,h,"射停地刺")
			record(day,h,h.name+"射中地刺开关，队友可以通过")
			day.sound.emit("latch")
			day._effect(h,"","room","地刺停用",Color("#9ffece"))
			day.fx[-1].anchor = p.pos
			day.fx[-1].at = shot.room
		p.worker = -1
		h.erase("shoot_since")
		shots.remove_at(i)

func assist(day,h: Dictionary) -> bool:
	h.erase("cover_for")
	if h.phase not in ["walk","approach","explore"] or h.has("job"): return false
	var index := floor_of(h)
	if index<0: return false
	var c: Dictionary = day.map[index]
	if not c.spikes: return false
	if h.kind=="ranger":
		if h.has("shoot_since"):
			var age: float = day.time-h.shoot_since
			h.pose = "attack"
			h.pose_p = minf(1,age/0.68)
			return true
		for p in c.spikes:
			if p.effect!="spike" or p.disarmed or p.worker>=0: continue
			var gap: Vector2 = (p.pos-h.local_pos)*Nav.GROUND
			if gap.length()>125 or not Nav.clear(c,h.local_pos,p.pos): continue
			h.shoot_since = day.time
			h.facing = 1 if gap.x>=0 else -1
			p.worker = h.i
			shots.append({"id":h.i,"room":index,"origin":h.local_pos,"target":p,"start":day.time})
			day.sound.emit("bow")
			return true
	if h.kind not in ["knight","paladin","mage"]: return false
	for mate in _crew(day,h):
		if mate.kind!="rogue" or not _available(mate,index): continue
		if not mate.has("job") and not mate.has("evade"): continue
		if not Nav.clear(c,h.local_pos,mate.local_pos): continue
		if ((mate.local_pos-h.local_pos)*Nav.GROUND).length()>225: continue
		h.cover_for = mate.i
		h.pose = "block" if h.kind!="mage" else "attack"
		h.pose_p = 0.5
		h.facing = 1 if h.local_pos.x<mate.local_pos.x else -1
		return true
	return false

func pray(day,h: Dictionary,c: Dictionary) -> bool:
	if not c.has("pads") or seals.has(h.at): return false
	if h.station_id>1: return false
	for other in _crew(day,h):
		if other.i==h.i or other.phase!="shrine" or other.at!=h.at or other.station_id>1: continue
		seals[h.at] = true
		day._pay(h,14,"双板圣坛")
		record(day,h,h.name+"与"+other.name+"同时压下两块板，开启圣坛秘藏")
		for hero in [h,other]:
			hero.ward = maxi(2,hero.ward)
			hero.shield = true
			note(day,hero,"与同伴合开圣坛")
		return false
	if h.a < 2.0:
		h.pose = "block"
		return true
	return false
