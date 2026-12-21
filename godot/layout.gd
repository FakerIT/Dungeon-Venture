extends RefCounted
## Persistent coordinates are pairs of integers in the local, projected floor.
## Validation is shared by the drag preview, actual drops and the save reader.
const Motion = preload("res://room_motion.gd")
const Atlas = preload("res://art/atlas.gd")
const Maze = preload("res://maze.gd")
const Wires = preload("res://wire_layout.gd")
const Types = preload("res://trap_types.gd")
const PROPS := ["crate", "pillar", "barrel"]
const CARDS := ["chest", "trap"]
const NAMES := {"crate":"木箱", "pillar":"符文柱", "barrel":"酒桶", "chest":"宝箱", "trap":"陷阱"}
const LIMIT := 6
const DEPTH := Vector2(1, 2)
const RADII := {"crate":24, "pillar":23, "barrel":23, "chest":21, "trap":18,
	"shop":29, "shrine":20, "spring":21, "forge":27, "guard":13}


static func xy(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


static func restored(data: Dictionary, half: Vector2) -> Dictionary:
	var result := data.duplicate(true)
	var coords: Array = result.get("posts", {}).values()
	if result.has("fixture"):
		coords.append(result.fixture)
	for item in result.get("items", []):
		coords.append(item.at)
	for item in [result] + result.get("items", []):
		if item.has("dir"):
			item.dir = int(item.dir)
		if item.get("condition") is float:
			item.condition = int(item.condition)
		if item.has("timeout"):
			if item.timeout == 0:
				item.erase("timeout")
			else:
				item.timeout = int(item.timeout)
		for link in item.get("links", []):
			if link.has("edge"):
				coords.append(link.edge)
			if not link.get("counter", false):
				link.erase("counter")
			if link.get("aim") == "contact":
				link.erase("aim")
			elif link.get("aim") == "zone":
				if link.get("priority") == "nearest":
					link.erase("priority")
				if item.has("condition"):
					link.erase("pair")
				else:
					link.pair = Wires.aim_pair(item.links, null, link, half)
			if link.has("partner"):
				link.partner = int(link.partner)
			for field in Wires.DEFAULTS:
				if link.has(field):
					link[field] = int(link[field])
	coords.append_array(result.get("walls", []))
	for pair in coords:
		for j in pair.size():
			pair[j] = int(pair[j])
	return result


static func _position(a) -> bool:
	if not a is Array or a.size() != 2:
		return false
	for number in a:
		if not (number is int or number is float) or not is_finite(number) or absf(number) > 300 or number != floor(number):
			return false
	return true


static func extent(c: Dictionary, growth: float) -> Vector2:
	var kind: String = c.room if c.room else c.foe
	return (Atlas.EXTENTS[kind] * growth).round()


static func center(c: Dictionary, layout: Dictionary) -> Vector2:
	if layout.has("fixture"):
		return xy(layout.fixture)
	var v := Motion.fixture(c.room, c.foe != "" and Motion.default_position(layout))
	return Vector2(v.x, v.y)


static func _test(placed: Array, half: Vector2, kind: String, point: Vector2, primary := false) -> String:
	var uv := Vector2(point.y + point.x * 0.5, point.y - point.x * 0.5).abs()
	var radius: float = RADII[kind]
	var margin := 12.0 if kind == "guard" else ceilf(radius / sqrt(2)) + 11
	if uv.x + margin > half.x or uv.y + margin > half.y:
		return "靠墙太近，请往房间里挪一点"
	var touch := point
	if kind == "chest" or primary and kind in ["forge", "shop"]:
		touch += Motion.contact(kind, 0.8)
		var access := Vector2(touch.y + touch.x * 0.5, touch.y - touch.x * 0.5).abs()
		if access.x > half.x - 9 or access.y > half.y - 9:
			return "请在设施左侧留出互动位置"
	for other in placed:
		var distance: float = ((point - other.pos) * DEPTH).length()
		if distance < radius + other.radius + 6:
			return "这里太挤了，请与其他物件或哨位留出间距"
		if ((touch - other.pos) * DEPTH).length() < other.radius + 5 or ((point - other.touch) * DEPTH).length() < radius + 5:
			return "请给勇者留出互动位置"
	placed.append({"pos":point, "radius":radius, "touch":touch, "kind":kind})
	return ""


static func validate(c: Dictionary, data, half: Vector2) -> String:
	if not data is Dictionary or data.size() > 9 or not Types.valid(data, c.room == "trap"):
		return "无效的房内布局"
	for key in data:
		if key not in ["fixture", "posts", "items", "walls", "effect", "dir", "links", "condition", "timeout"]:
			return "未知的布置项"
	var placed := []
	if data.has("fixture") and (not c.room or not _position(data.fixture)):
		return "这里没有可移动的设施"
	if c.room:
		var error := _test(placed, half, c.room, center(c, data), true)
		if error:
			return error
	var items = data.get("items", [])
	if not items is Array or items.size() > LIMIT:
		return "每间房最多加放 %d 件物品" % LIMIT
	for item in items:
		if not item is Dictionary or item.get("kind") not in NAMES or not _position(item.get("at")):
			return "无效的物品"
		if not Types.valid(item, item.kind == "trap"):
			return "无效的陷阱设置"
		for key in item:
			if key not in ["kind", "at", "effect", "dir", "links", "condition", "timeout"]:
				return "未知的物品设置"
		var error := _test(placed, half, item.kind, xy(item.at))
		if error:
			return error
	var count: int = 1 + c.get("extras", []).size() if c.foe else 0
	var posts = data.get("posts", {})
	if not posts is Dictionary or posts.size() > count:
		return "守卫数量不足"
	for key in posts:
		if not key is String or key.length() != 1 or not key.is_valid_int() or key.to_int() >= count or not _position(posts[key]):
			return "无效的哨位"
		var error := _test(placed, half, "guard", xy(posts[key]))
		if error:
			return error
	if data.has("walls"):
		var error := Maze.check_edges(data.walls, half)
		if error:
			return error
	var wiring := Wires.validate(c, data, half, placed)
	if wiring:
		return wiring
	if data.get("walls", []):
		var cell := {"layout":data, "half":half, "room":c.room, "foe":c.foe}
		prepare(cell, count)
		return Maze.validate_floor(cell, placed)
	return ""


static func candidate(c: Dictionary, key: String, pos: Vector2) -> Dictionary:
	var data: Dictionary = c.get("layout", {}).duplicate(true)
	var pair := [roundi(pos.x), roundi(pos.y)]
	if key == "fixture":
		data.fixture = pair
	elif key.begins_with("guard:"):
		if not data.has("posts"):
			data.posts = {}
		data.posts[key.trim_prefix("guard:")] = pair
	elif key.begins_with("item:"):
		var index := key.trim_prefix("item:")
		if not index.is_valid_int() or index.to_int() < 0 or index.to_int() >= data.get("items", []).size():
			return {}
		data.items[index.to_int()].at = pair
	elif key in NAMES:
		if not data.has("items"):
			data.items = []
		data.items.append({"kind":key, "at":pair})
	else:
		return {}
	return data


static func refund(s: Dictionary, c: Dictionary):
	for item in c.get("layout", {}).get("items", []):
		if item.kind in CARDS:
			s.stock[item.kind] += 1
	c.erase("layout")


static func remove(s: Dictionary, c: Dictionary, key: String) -> bool:
	var data: Dictionary = c.get("layout", {})
	if key.begins_with("guard:") and data.has("posts"):
		if not data.posts.erase(key.trim_prefix("guard:")):
			return false
		if not data.posts:
			data.erase("posts")
	elif key.begins_with("item:") and data.has("items"):
		var index := key.trim_prefix("item:")
		if not index.is_valid_int() or index.to_int() < 0 or index.to_int() >= data.items.size():
			return false
		var item: Dictionary = data.items.pop_at(index.to_int())
		Wires.removed_item(data, index.to_int())
		if item.kind in CARDS:
			s.stock[item.kind] += 1
		if not data.items:
			data.erase("items")
	else:
		return false
	if not data:
		c.erase("layout")
	return true


static func prepare(c: Dictionary, count: int) -> void:
	c.blocks = []
	c.posts = []
	c.pieces = []
	var data: Dictionary = c.get("layout", {})
	c.walls = Maze.segments(data.get("walls", []), c.half)
	for i in count:
		var at = data.get("posts", {}).get(str(i))
		c.posts.append(xy(at) if at != null else null)
	if c.room in RADII and c.room != "trap":
		c.blocks.append({"pos":center(c, data), "radius":float(RADII[c.room])})
	for item in data.get("items", []):
		var p := xy(item.at)
		c.pieces.append({"kind":item.kind, "pos":p, "open":false, "hits":[], "p":0.0, "user":-1,
			"effect":item.get("effect", "spike"), "dir":item.get("dir", 0), "links":item.get("links", [])})
		if item.has("condition"):
			c.pieces.back().condition = item.condition
			c.pieces.back().timeout = item.get("timeout", 0)
		if item.kind != "trap":
			c.blocks.append({"pos":p, "radius":float(RADII[item.kind])})
