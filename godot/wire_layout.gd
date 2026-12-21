extends RefCounted
## A plate owns its links. The same wall socket, shutter or poison vent can
## be addressed by several plates. No extra IDs or runtime state are saved.
const Maze = preload("res://maze.gd")
const GateZone = preload("res://gate_zone.gd")
const LIMIT := 6
const MAX_GATE := 4
const MAX_VISITORS := 4
const PAIR_REQUIRED := "请选择两扇能围出计数区域的铁门"
const PAIR_LOCKED := "两扇铁门会同时关闭，请先取消人数条件再调整它们"
# Delays are measured from the previous link's start (from the press for
# the first link). Both delay and bolt interval are integer tenths of a second.
const MAX_DELAY := 100
const MAX_TIMEOUT := 600 # Tenths from the first press. Zero means no deadline.
const MAX_SHOTS := 6
const MAX_INTERVAL := 20
const DEFAULT_INTERVAL := 4
const DEFAULTS := {"delay":0, "shots":1, "interval":DEFAULT_INTERVAL}
const PRIORITIES := {"nearest":"最近", "low_hp":"最低血量", "disarm":"拆除中", "spread":"分散"}
const INVALID := "无效的机关连线"


# The editor, the area preview and the expedition use the same clock.
static func start_times(links: Array, condition = null) -> PackedInt32Array:
	var times := PackedInt32Array()
	var elapsed := 0
	for i in links.size():
		# Keep the gate delays in the plan for switching back to timed mode.
		if condition == null or i >= 2:
			elapsed += int(links[i].get("delay", 0))
		times.append(elapsed)
	return times


static func _trap(c: Dictionary, data: Dictionary, key: String) -> Dictionary:
	if key == "fixture" and c.room == "trap":
		return data
	for i in data.get("items", []).size():
		if key == "item:%d" % i and data.items[i].kind == "trap":
			return data.items[i]
	return {}


static func _rim(edge: Array, n: Vector2i) -> int:
	var axis := 0 if edge[0] == edge[2] else 1
	return axis if absi(edge[axis]) == n[axis] else -1


static func _edge_id(e: Array) -> Vector4i:
	return Vector4i(e[0], e[1], e[2], e[3])


# JSON produces floats while Maze.stroke produces integers. Array membership
# would miss an overlap between those two representations of the same wall.
static func _on_wall(edge: Array, walls: Array, n: Vector2i) -> bool:
	if edge in walls:
		return true
	var id := _edge_id(edge)
	for wall in walls:
		if Maze.valid_span(wall, n) and _edge_id(wall) == id:
			return true
	return false


static func can_mount(edge: Array, walls: Array, half: Vector2) -> bool:
	var n := Maze.bounds(half)
	if not Maze.valid_span(edge, n):
		return false
	var axis := _rim(edge, n)
	if axis < 0:
		return _on_wall(edge, walls, n)
	# Keep both segments bordering the centre of each doorway clear.
	return edge[1 - axis] != 0 and edge[3 - axis] != 0


# A socket can be shared by plates with different timings.
static func same_target(a: Dictionary, b: Dictionary) -> bool:
	if not a or not b or a.kind != b.kind:
		return false
	return a.target == b.target if a.kind == "gas" else _edge_id(a.edge) == _edge_id(b.edge)


static func find_target(links: Array, target: Dictionary) -> int:
	for i in links.size():
		if same_target(links[i], target):
			return i
	return -1


# Timed circuits can use different pairs for different bows. Occupancy
# circuits always share the pair that defines the counting area.
static func aim_pair(links: Array, condition, bow: Dictionary, half: Vector2) -> Array:
	if condition != null or bow.has("pair"):
		var pair = bow.get("pair", [0, 1])
		if not pair is Array or pair.size() != 2:
			return []
		for index in pair:
			if not (index is int or index is float) or not is_finite(index) or index != floor(index) \
					or index < 0 or index >= links.size() or links[int(index)].kind != "gate":
				return []
		var a := mini(pair[0], pair[1])
		var b := maxi(pair[0], pair[1])
		if a == b or (condition != null and [a, b] != [0, 1]):
			return []
		return [] if GateZone.polygon(links[a].edge, links[b].edge, half).is_empty() else [a, b]
	for i in links.size():
		if links[i].kind != "gate":
			continue
		for j in range(i + 1, links.size()):
			if links[j].kind == "gate" and not GateZone.polygon(links[i].edge, links[j].edge, half).is_empty():
				return [i, j]
	return []


static func _valid_setting(kind: String, key, value) -> bool:
	if not (key is String or key is StringName):
		return false
	if key == "aim":
		return kind == "bow" and value is String and value in ["contact", "plate", "zone"]
	if key == "priority":
		return kind == "bow" and value is String and value in PRIORITIES
	if key == "counter":
		return kind == "bow" and value is bool
	if key == "pair":
		return kind == "bow" and value is Array and value.size() == 2
	if not (value is int or value is float) or not is_finite(value) or value != floor(value):
		return false
	match key:
		"delay": return value >= 0 and value <= MAX_DELAY
		"partner": return kind == "bow" and value >= 0 and value < LIMIT
		"shots": return kind == "bow" and value >= 1 and value <= MAX_SHOTS
		"interval": return kind == "bow" and value >= 1 and value <= MAX_INTERVAL
	return false


static func _check(c: Dictionary, data: Dictionary, link, half: Vector2) -> String:
	if not link is Dictionary or link.size() > 7 + DEFAULTS.size():
		return INVALID
	match link.get("kind"):
		"gas":
			var target = link.get("target")
			if not target is String or _trap(c, data, target).get("effect") != "poison":
				return "请选择本房间的毒雾陷阱"
		"bow":
			if not link.get("edge") is Array or not can_mount(link.edge, data.get("walls", []), half):
				return "请把弩机装在墙上，并避开门口"
		"gate":
			if not Maze.valid_span(link.get("edge"), Maze.bounds(half), MAX_GATE):
				return "请沿网格直线拉出 1 至 %d 格铁门" % MAX_GATE
		_:
			return INVALID
	var address := "target" if link.kind == "gas" else "edge"
	for key in link:
		if key not in ["kind", address] and not _valid_setting(link.kind, key, link[key]):
			return INVALID
	if (link.has("pair") or link.has("priority")) and link.get("aim") != "zone":
		return INVALID
	return ""


static func _valid_condition(value) -> bool:
	if value is String:
		return value == "all"
	return (value is int or value is float) and value >= 1 and value <= MAX_VISITORS and value == floor(value)


static func _valid_timeout(value) -> bool:
	return (value is int or value is float) and value >= 0 and value <= MAX_TIMEOUT and value == floor(value)


static func validate(c: Dictionary, data: Dictionary, half: Vector2, placed: Array) -> String:
	var rails := {}
	var gates := {}
	for wall in data.get("walls", []):
		rails[_edge_id(wall)] = true
	for plate in [data] + data.get("items", []):
		if plate.has("condition") and (not plate.has("links") or not _valid_condition(plate.condition)):
			return "无效的压力板人数条件"
		if plate.has("timeout") and (not plate.has("condition") or not _valid_timeout(plate.timeout)):
			return "无效的压力板最长等待时间"
		if not plate.has("links"):
			continue
		if plate.get("effect") != "plate" or not plate.links is Array or plate.links.size() > LIMIT:
			return INVALID
		var seen := {}
		for link in plate.links:
			var error := _check(c, data, link, half)
			if error:
				return error
			var key = link.target if link.kind == "gas" else _edge_id(link.edge)
			if seen.has(key):
				return "这块压力板已经连接了该机关"
			seen[key] = true
			if link.kind != "gate" or gates.has(key):
				continue
			var parts := Maze.stroke(Vector2i(key.x, key.y), Vector2i(key.z, key.w))
			if Maze.check_edges(parts, half):
				return "铁门应设在房内，请避开外墙和门口"
			for part in parts:
				var rail := _edge_id(part)
				if rails.has(rail):
					return "铁门不能与墙或其他铁门重叠"
				rails[rail] = true
			gates[key] = Maze.segment(link.edge, half)
		# Only inspect the pair after validating the link kinds and coordinates.
		if plate.has("condition") and aim_pair(plate.links, plate.condition, {}, half).is_empty():
			return PAIR_REQUIRED
		for i in plate.links.size():
			var link: Dictionary = plate.links[i]
			if link.has("partner"):
				var other := int(link.partner)
				if other == i or other >= plate.links.size() or plate.links[other].get("partner", -1) != i:
					return "互保需要两架不同的墙弩"
			if link.get("aim") == "zone" and aim_pair(plate.links, plate.get("condition"), link, half).is_empty():
				return PAIR_REQUIRED
	if gates and Maze.validate_clearance(gates.values(), placed):
		return "请让铁门与物件、哨位和互动位置错开"
	return ""


# Keep guard partners and aim zones attached to the same physical devices.
static func _remap_pairs(before: Array, links: Array) -> void:
	for link in links:
		if link.has("partner"):
			var other := links.find(before[link.partner])
			if other < 0:
				link.erase("partner")
			else:
				link.partner = other
		if link.get("aim") != "zone":
			continue
		var pair: Array = link.get("pair", [0, 1])
		var a := links.find(before[pair[0]])
		var b := links.find(before[pair[1]])
		if a < 0 or b < 0:
			link.erase("aim")
			link.erase("pair")
			link.erase("priority")
		elif link.has("pair"):
			link.pair = [mini(a, b), maxi(a, b)]


static func _remove_link(plate: Dictionary, index: int) -> void:
	var before: Array = plate.links.duplicate()
	plate.links.remove_at(index)
	_remap_pairs(before, plate.links)
	if index < 2:
		plate.erase("condition")
		plate.erase("timeout")
	if not plate.links:
		plate.erase("links")


# Edit a proposed layout. The caller validates the whole room before commit.
static func toggle(c: Dictionary, data: Dictionary, source: String, link: Dictionary, half: Vector2) -> String:
	var plate := _trap(c, data, source)
	if plate.get("effect") != "plate":
		return "请先选择压力板"
	var error := _check(c, data, link, half)
	if error:
		return error
	var links: Array = plate.get("links", [])
	var index := find_target(links, link)
	if index >= 0:
		_remove_link(plate, index)
	elif links.size() >= LIMIT:
		return "每块压力板最多连接 %d 个机关" % LIMIT
	else:
		links.append(link.duplicate(true))
		plate.links = links
	return ""


# The gate pair is stored as the first two links, never as separate IDs that
# could get out of sync with the wiring. The caller validates the proposed plan.
static func set_condition(c: Dictionary, data: Dictionary, source: String, condition, pair: Array) -> String:
	var plate := _trap(c, data, source)
	if plate.get("effect") != "plate":
		return "请先选择压力板"
	if condition == null:
		if plate.has("condition"):
			for bow in plate.links:
				if bow.get("aim") == "zone":
					bow.pair = [0, 1]
		plate.erase("condition")
		plate.erase("timeout")
		return ""
	if not _valid_condition(condition):
		return "请选择 1 至 %d 名勇者或全队" % MAX_VISITORS
	var links: Array = plate.get("links", [])
	if pair.is_empty():
		pair = [0, 1]
	if pair.size() != 2:
		return PAIR_REQUIRED
	for index in pair:
		if not index is int or index < 0 or index >= links.size() or links[index].kind != "gate":
			return PAIR_REQUIRED
	if pair[0] == pair[1]:
		return PAIR_REQUIRED
	var ordered := [links[pair[0]], links[pair[1]]]
	for i in links.size():
		if i not in pair:
			ordered.append(links[i])
	_remap_pairs(links, ordered)
	plate.links = ordered
	for link in ordered:
		link.erase("pair")
	plate.condition = condition if condition is String else int(condition)
	return ""


static func set_timeout(c: Dictionary, data: Dictionary, source: String, tenths) -> String:
	var plate := _trap(c, data, source)
	if not plate.has("condition"):
		return "请先为压力板设置人数条件"
	if not _valid_timeout(tenths):
		return "最长等待可设为不限或 0.1 至 %d 秒" % (MAX_TIMEOUT / 10)
	if tenths == 0:
		plate.erase("timeout")
	else:
		plate.timeout = int(tenths)
	return ""


static func _unpair(links: Array, index: int) -> void:
	if links[index].has("partner"):
		links[links[index].partner].erase("partner")
		links[index].erase("partner")


# The caller validates and normalizes any new aiming pair before commit.
static func edit(c: Dictionary, data: Dictionary, source: String, index: int, changes: Dictionary) -> String:
	var plate := _trap(c, data, source)
	if plate.get("effect") != "plate":
		return "请先选择压力板"
	var links: Array = plate.get("links", [])
	if index < 0 or index >= links.size() or not changes:
		return INVALID
	if plate.has("condition") and index < 2:
		return PAIR_LOCKED
	if changes.has("partner"):
		if changes.size() != 1 or links[index].kind != "bow" or not changes.partner is int:
			return INVALID
		var other: int = changes.partner
		if other != -1 and (other < 0 or other >= links.size() or other == index or links[other].kind != "bow"):
			return "请选择另一架墙弩互保"
		_unpair(links, index)
		if other != -1:
			_unpair(links, other)
			links[index].partner = other
			links[other].partner = index
		return ""
	if changes.has("move"):
		if changes.size() != 1 or not changes.move is int or changes.move not in [-1, 1]:
			return INVALID
		var dest: int = index + changes.move
		if plate.has("condition") and dest < 2:
			return PAIR_LOCKED
		if dest < 0 or dest >= links.size():
			return "无法继续移动这条连线"
		var before := links.duplicate()
		links[dest] = links[index]
		links[index] = before[dest]
		_remap_pairs(before, links)
		return ""
	var link: Dictionary = links[index]
	for key in changes:
		if not _valid_setting(link.kind, key, changes[key]):
			return "无效的机关时序"
	if changes.has("aim") and changes.aim != "zone":
		link.erase("pair")
		link.erase("priority")
	for key in changes:
		if key == "counter" and not changes[key]:
			link.erase(key)
		elif key in ["aim", "pair", "priority", "counter"]:
			link[key] = changes[key]
		elif changes[key] == DEFAULTS[key]:
			link.erase(key)
		else:
			link[key] = int(changes[key])
	return ""


# The editor only prunes known-good links after replacing a trap or wall.
# The save reader instead rejects invalid links, without repairing them.
static func prune(c: Dictionary, data: Dictionary, half: Vector2) -> void:
	for plate in [data] + data.get("items", []):
		var links: Array = plate.get("links", [])
		for j in range(links.size() - 1, -1, -1):
			if _check(c, data, links[j], half):
				_remove_link(plate, j)


static func removed_item(data: Dictionary, index: int) -> void:
	for plate in [data] + data.get("items", []):
		var links: Array = plate.get("links", [])
		for j in range(links.size() - 1, -1, -1):
			var link: Dictionary = links[j]
			if link.kind != "gas" or link.target == "fixture":
				continue
			var id := int(link.target.trim_prefix("item:"))
			if id == index:
				_remove_link(plate, j)
			elif id > index:
				link.target = "item:%d" % (id - 1)


static func expand(data: Dictionary, before: Vector2, after: Vector2) -> void:
	var prev := Maze.bounds(before)
	var next := Maze.bounds(after)
	for plate in [data] + data.get("items", []):
		for link in plate.get("links", []):
			if link.kind != "bow":
				continue
			var axis := _rim(link.edge, prev)
			if axis >= 0:
				link.edge[axis] = signi(link.edge[axis]) * next[axis]
				link.edge[axis + 2] = link.edge[axis]
