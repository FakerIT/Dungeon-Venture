extends RefCounted
## One card family. The editor and the expedition share this geometry.
const Nav = preload("res://room_nav.gd")
const NAMES := {"spike":"地刺", "ice":"冰冻", "poison":"毒雾", "push":"推板", "plate":"压力板"}
const PUSH_DISTANCE := 85.0
const PUSH_SPEED := 260.0
const FROST_SPEED := 0.45
const POISON_SECONDS := 4
const CLOUD_RADIUS := 72.0


static func frost_seconds(level: int) -> float:
	return 3.0 + 0.5 * (level - 1)


static func poison_damage(level: int) -> int:
	return POISON_SECONDS + level - 1


static func speed(h: Dictionary) -> float:
	return FROST_SPEED if h.frost > 0.0 else 1.0


static func direction(dir: int) -> Vector2:
	return Vector2.from_angle(dir * PI / 4.0) / Nav.GROUND


static func endpoint(room: Dictionary, start: Vector2, dir: int) -> Vector2:
	# Clip the whole segment at its first obstruction. Testing just the end
	# would let a fast shove jump over a thin wall or a narrow pillar.
	var ray := direction(dir)
	var limit: Vector2 = room.half - Vector2(8, 8)
	var lo := 0.0
	var hi := PUSH_DISTANCE
	for step in 14:
		var distance := hi if step == 0 else (lo + hi) * 0.5
		var target := start + ray * distance
		var uv := Nav.Maze.uv(target).abs()
		if uv.x <= limit.x and uv.y <= limit.y and Nav.clear(room, start, target):
			lo = distance
			if step == 0:
				break
		else:
			hi = distance
	return start + ray * lo


static func valid(data: Dictionary, trap: bool) -> bool:
	if (data.has("links") or data.has("condition") or data.has("timeout")) and (not trap or data.get("effect") != "plate"):
		return false
	if not trap:
		return not data.has("effect") and not data.has("dir")
	var kind = data.get("effect", "spike")
	if not kind is String or kind not in NAMES:
		return false
	if not data.has("dir"):
		return true
	var d = data.dir
	return kind == "push" and (d is int or d is float) and d >= 0 and d < 8 and d == floor(d)


static func configure(data: Dictionary, effect: String, dir: int) -> void:
	if effect != "plate":
		data.erase("links")
		data.erase("condition")
		data.erase("timeout")
	# A plain plate keeps the same representation as an older save.
	if effect == "spike":
		data.erase("effect")
	else:
		data.effect = effect
	if effect == "push":
		data.dir = dir
	else:
		data.erase("dir")
