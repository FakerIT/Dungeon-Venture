extends RefCounted
## Godot-native region drawing. Every frame is positioned by its feet or tile centre.

const Atlas = preload("res://art/atlas.gd")
const N := Atlas.FRAMES
static var _portraits := {}


static func portrait(kind: String) -> Texture2D:
	if kind not in _portraits:
		var index := Atlas.PORTRAITS.find(kind)
		if index == -1:
			return null
		var sheet: Array = Atlas.SHEETS.portraits
		var texture := AtlasTexture.new()
		texture.atlas = sheet[0]
		texture.region = _region(sheet, index)
		texture.filter_clip = true
		_portraits[kind] = texture
	return _portraits[kind]


static func _region(sheet: Array, index: int) -> Rect2:
	var grid_width: int = sheet[3]
	var size: Vector2 = sheet[1]
	@warning_ignore("integer_division")
	return Rect2(Vector2(index % grid_width, index / grid_width) * size, size)


static func _stamp(c: CanvasItem, sheet: Array, pos: Vector2, index: int,
		scale := 1.0, alpha := 1.0, flip := false) -> void:
	var origin: Vector2 = sheet[2]
	var dest := Rect2((pos - origin * scale).round(), sheet[1] * scale)
	if flip:
		dest.size.x *= -1
	c.draw_texture_rect_region(sheet[0], dest, _region(sheet, index), Color(1, 1, 1, alpha))


static func abyss(c: CanvasItem) -> void:
	c.draw_texture(Atlas.SHEETS.lake[0], Vector2.ZERO)


static func terrain(c: CanvasItem, pos: Vector2, layer: String, kind: String, row: int) -> void:
	var tile := Atlas.TILES.find(kind)
	_stamp(c, Atlas.SHEETS[layer], pos, row * Atlas.TILES.size() + tile)


static func bridge(c: CanvasItem, pos: Vector2, gap: int, src: String, dest: String) -> void:
	var anchor := pos + Vector2(Atlas.PITCH * (0.5 if gap == 0 else -0.5), Atlas.PITCH * 0.25)
	var orientation := 0 if gap == 0 else (1 if gap == 8 else 2)
	var row := orientation * Atlas.TILES.size() + Atlas.TILES.find(src)
	terrain(c, anchor, "bridges", dest, row)


static func _cycle(t: float, seconds: float) -> int:
	return posmod(floori(t * N / seconds), N)


static func _step(p: float) -> int:
	return roundi(clampf(p, 0, 1) * (N - 1))


static func room(c: CanvasItem, pos: Vector2, kind: String, t: float, p: float,
		scale := 1.0, alpha := 1.0) -> void:
	var row := Atlas.ROOMS.find(kind)
	if row >= 0:
		var frame := N + _step(p) if p > 0 else _cycle(t, 1.6)
		_stamp(c, Atlas.SHEETS.fixtures, pos, row * 2 * N + frame, scale, alpha)


static func hero(c: CanvasItem, pos: Vector2, kind: String, t: float, pose: String,
		p: float, dir: Variant, scale := 1.16, alpha := 1.0) -> void:
	if dir is String and dir == "up" and pose == "run":
		pose = "back"
	var role := maxi(0, Atlas.HEROES.find(kind))
	var row := role * Atlas.POSES.size() + maxi(0, Atlas.POSES.find(pose))
	var frame := _step(p)
	match pose:
		"run", "back": frame = _cycle(t, TAU / 19.0)
		"idle", "block": frame = _cycle(t, 1.56)
	var flip: bool = (dir is int or dir is float) and dir < 0
	_stamp(c, Atlas.SHEETS.heroes, pos, row * N + frame, scale, alpha, flip)


static func foe(c: CanvasItem, pos: Vector2, kind: String, t: float, pose: String,
		p: float, scale := 1.16, alpha := 1.0, flip := false) -> void:
	var role := maxi(0, Atlas.FOES.find(kind))
	var row := role * Atlas.FOE_POSES.size() + maxi(0, Atlas.FOE_POSES.find(pose))
	var frame := _cycle(t, 0.985 if kind == "bat" else 1.4) if pose == "idle" else _step(p)
	_stamp(c, Atlas.SHEETS.monsters, pos, row * N + frame, scale, alpha, flip)


static func effect(c: CanvasItem, pos: Vector2, kind: String, p: float, dir := 1, scale := 1.0) -> void:
	var row := Atlas.FX.find(kind)
	if row >= 0 and p >= 0 and p < 1:
		_stamp(c, Atlas.SHEETS.skills, pos, row * N + floori(p * N), scale, 1.0, dir < 0)
