extends RefCounted
## Shared ground coordinates for room art, doorways and usable objects.
## The origin is the tile centre. Actor positions always refer to their feet.

const FIXTURES := {
	"entry": Vector3(-8, -10, 0.81),
	"chest": Vector3(2, -6, 0.86),
	"trap": Vector3(0, 1, 0.80),
	"shop": Vector3(12, -5, 0.74),
	"exit": Vector3(5, -5, 0.85),
	"spring": Vector3(3, -5, 0.80),
	"forge": Vector3(4, -6, 0.80),
	"shrine": Vector3(4, -6, 0.82),
}


static func fixture(kind: String, guarded: bool) -> Vector3:
	var v: Vector3 = FIXTURES[kind]
	if guarded:
		v.y -= 8
		v.z *= 0.92
	return v


static func default_position(data: Dictionary) -> bool:
	# Selecting an effect or turning a launcher is not a placement edit.
	return not (data.has("fixture") or data.has("posts") or data.has("items") or data.has("walls"))


static func anchor(c: Dictionary) -> Vector3:
	var v := fixture(c.room, c.foe != "" and default_position(c.get("layout", {})))
	if c.get("layout", {}).has("fixture"):
		v.x = c.layout.fixture[0]
		v.y = c.layout.fixture[1]
	return v


static func contact(kind: String, scale: float) -> Vector2:
	match kind:
		"chest": return Vector2(-10, -8) * scale + Vector2(-15, 12)
		"shop": return Vector2(-33, -15) * scale + Vector2(-15, 12)
		"forge": return Vector2(-1, -22) * scale + Vector2(-28, 16)
	return Vector2.ZERO


static func entry(count: int, index: int) -> Vector2:
	match count:
		4: return [Vector2(44, 9), Vector2(14, 25), Vector2(-17, 25), Vector2(-46, 9)][index]
		3: return [Vector2(34, 10), Vector2(0, 24), Vector2(-34, 11)][index]
	return Vector2(22, 14) if index == 0 else Vector2(-15, 23)


static func spread(c: Dictionary) -> float:
	# Occupy the new floor around the original arena. The centre furniture
	# and the handoff points stay at their original coordinates.
	var extra: float = (c.half.x + c.half.y) * 0.5 * (1.0 - 1.0 / c.growth)
	return 1.0 + extra / 46.0


static func clamp_floor(extent: Vector2, point: Vector2) -> Vector2:
	var u := clampf(point.y + point.x * 0.5, -extent.x, extent.x)
	var v := clampf(point.y - point.x * 0.5, -extent.y, extent.y)
	return Vector2(u - v, (u + v) * 0.5)


static func inside(c: Dictionary, point: Vector2) -> Vector2:
	# Project onto the walkable diamond with room for a pair of feet.
	return clamp_floor(c.half - Vector2(8, 8), point)


static func arrival(c: Dictionary, step: int, slot: int, count: int) -> Vector2:
	var side := -1 if step in [1, -5] else 1
	var point: Vector2
	if count > 1:
		point = [Vector2(40, 18), Vector2(61, -6), Vector2(23, -24), Vector2(11, 33)][slot]
	elif c.foe and not c.cleared:
		point = Vector2(42, 18 if c.room else 9)
	elif not c.room:
		return Vector2(0, 2)
	elif c.room in ["trap", "exit"]:
		point = Vector2(26, 9)
	else:
		point = Vector2(39, 15)
	point.x *= side
	return inside(c, point * spread(c))


static func station(c: Dictionary, slot := 0) -> Vector2:
	if c.has("pads") and slot<2: return c.pads[slot]
	var v := anchor(c)
	var pos := Vector2(v.x, v.y)
	if slot >= 4:
		return inside(c,pos+Vector2.from_angle(2.4*slot)*Vector2(47,24))
	if slot > 0:
		match c.room:
			"shrine", "spring": return pos + [Vector2.ZERO, Vector2(28, 13), Vector2(4, 32), Vector2(-41, 7)][slot]
			"exit": return pos + [Vector2.ZERO, Vector2(22, 12), Vector2(-22, 12), Vector2(0, 26)][slot]
	# Match the lock and the merchant's outstretched hand in the atlas.
	match c.room:
		"chest", "shop", "forge": return pos + contact(c.room, v.z)
		"shrine": return pos + Vector2(-20, 18) * v.z
		"spring": return pos + Vector2(-26, 19) * v.z
		"exit": return pos + Vector2(0, 8)
	return pos + Vector2(0, 3)


static func explore(c: Dictionary, slot: int, t: float) -> Vector2:
	var spot: Vector2 = [Vector2(53, 3), Vector2(8, 36), Vector2(-61, 12), Vector2(25, -31)][slot%4]
	var angle := t * 1.7 + slot * 2.2
	return inside(c, (spot + Vector2(11 * cos(angle), 6 * sin(angle))) * spread(c))


static func approach(start: Vector2, target: Vector2, p: float) -> Vector2:
	# Cross the front aisle when entering from the right.
	var pos := start.lerp(target, p)
	if start.x > 0 and target.x < 0:
		pos.y += sin(PI * p) * 14
	return pos
