extends RefCounted
## Draw the reaching glove and the item it holds between the existing room
## and hero animations, in board coordinates.

const Art = preload("res://art/sprites.gd")
const INK := Color("#101122")
const WHITE := Color("#fffdda")
const GOLD := Color("#ffcf58")
const GLOVES := {
	"knight": Color("#6384ad"), "rogue": Color("#7e4a50"),
	"ranger": Color("#508864"), "mage": Color("#9352b1"),
	"paladin": Color("#e7ae4e"), "berserker": Color("#974040"),
}
const PALETTE := {
	"#": INK, "w": WHITE, "g": GOLD, "o": Color("#be6b2b"),
	"c": Color("#9fe7fc"), "b": Color("#478cce"), "r": Color("#ea214f"),
	"p": Color("#ff9292"), "d": Color("#ae1f4c"),
	"s": Color("#8ba0bb"), "m": Color("#465777"), "h": Color("#753827"),
}
const ICONS := {
	"hammer": [
		"...............#########.",
		"...............#wwwwwwc#.",
		"...............#ssssssm#.",
		"................#mmmmm#..",
		".################sgggm#..",
		"#ggooogoooogggg##sgogm##.",
		"#goohogohhooggg#csgwgms#.",
		"#ohhohohhhhoooo##mgogm##.",
		".################mooos#..",
		"................#sssss#..",
		"...............#cccccsm#.",
		"...............#sssssmm#.",
		"...............#########.",
	],
	"blade": [
		".....#.....",
		"....#w#....",
		"...#wwc#...",
		"...#wcb#...",
		"...#wcb#...",
		"...#wcb#...",
		"...#wcb#...",
		"...#wcb#...",
		".#.#wcb#.#.",
		"#g##ccb##g#",
		"#owggwgggo#",
		".##ogrgo##.",
		"...##o##...",
		"....#o#....",
		"....#g#....",
		"...#gwg#...",
		"....###....",
	],
	"flask": [
		"...###...",
		"...#g#...",
		"..#wcc#..",
		"...#c#...",
		"..#wwp#..",
		".#wpppp#.",
		"#pwrrrrp#",
		"#pwrrrrd#",
		"#prrrrrd#",
		".#prrdd#.",
		"..#ppd#..",
		"...###...",
	],
}
static var _textures := {}


static func _texture(name: String) -> Texture2D:
	if name not in _textures:
		var rows: Array = ICONS[name]
		var image := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				image.set_pixel(x, y, PALETTE.get(rows[y][x], Color.TRANSPARENT))
		_textures[name] = ImageTexture.create_from_image(image)
	return _textures[name]


static func _icon(canvas: Control, name: String, pos: Vector2, size: float) -> void:
	if size < 0.08:
		return
	var texture := _texture(name)
	var extent := (texture.get_size() * size).round()
	canvas.draw_texture_rect(texture, Rect2((pos - extent * 0.5).round(), extent), false)


static func _spark(canvas: Control, pos: Vector2, pulse: float) -> void:
	var r := roundi(4 * pulse)
	if r <= 0:
		return
	var p := pos.round()
	canvas.draw_rect(Rect2(p - Vector2(r, 0), Vector2(2 * r + 1, 1)), GOLD)
	canvas.draw_rect(Rect2(p - Vector2(0, r), Vector2(1, 2 * r + 1)), WHITE)


static func _reach(canvas: Control, h: Dictionary, hero: Vector2, target: Vector2, amount: float) -> Vector2:
	# Track the baked loot pose, including the shorter stance of hooded heroes.
	var frame := roundf(h.pose_p * (Art.N - 1)) / (Art.N - 1)
	var crouch := smoothstep(0.0, 0.25, minf(frame, 1 - frame))
	var grip := Vector2(8, -19).lerp(Vector2(20, -2), crouch)
	if h.kind in ["rogue", "ranger", "mage"]:
		grip.y += 2
	var wrist := (hero + grip * 0.64).round()
	var hand := wrist.lerp(target, amount).round()
	if hand == wrist:
		return hand
	var metal: Color = GLOVES[h.kind]
	var steps := ceili(wrist.distance_to(hand))
	for width in [5, 3]:
		for i in steps + 1:
			var point := wrist.lerp(hand, float(i) / steps).round()
			var box := Rect2(point, Vector2.ONE).grow((width - 1) * 0.5)
			canvas.draw_rect(box, INK if width == 5 else metal)
	canvas.draw_rect(Rect2(hand - Vector2(1, 1), Vector2(3, 1)), metal.lightened(0.58))
	return hand


static func _chest(canvas: Control, h: Dictionary, hero: Vector2, fixture: Vector2, scale: float) -> void:
	var p: float = h.p
	var lock := fixture + Vector2(-10, -8) * scale
	var touch := smoothstep(0.05, 0.21, p) * (1 - smoothstep(0.27, 0.41, p))
	var take := smoothstep(0.45, 0.60, p) * (1 - smoothstep(0.70, 0.83, p))
	var target := lock + Vector2(0, 3) * take
	var hand := _reach(canvas, h, hero, target, touch + take)
	_spark(canvas, lock, 1 - absf(p - 0.23) / 0.08)
	if p < 0.39 or p >= 0.72:
		return
	# Catch the hilt just before the attack buff replaces the blade at 68%.
	var rise := smoothstep(0.39, 0.54, p)
	var catch_up := smoothstep(0.55, 0.65, p)
	var size := (0.25 + 0.75 * rise) * (1 - smoothstep(0.67, 0.72, p))
	var source := fixture + Vector2(-3, -16) * scale
	var pos := (source + Vector2(0, -13 * rise)).lerp(hand - Vector2(0, 5 * size), catch_up)
	for radius in [5, 8, 11, 14]:
		canvas.draw_circle(pos, radius * size, Color("#ffef8714"))
	_icon(canvas, "blade", pos, size)
	_spark(canvas, pos + Vector2(3, -6), 1 - absf(p - 0.55) / 0.08)
	_spark(canvas, hand, 1 - absf(p - 0.67) / 0.05)


static func _shop(canvas: Control, h: Dictionary, c: Dictionary, hero: Vector2, fixture: Vector2, scale: float) -> void:
	var p: float = h.p
	if p >= 0.58:
		return  # The drink pose owns the bottle from here on.
	var bottle := fixture + Vector2(-33, -15) * scale
	var palm := bottle + Vector2(0, 3)
	var offer := smoothstep(0.05, 0.14, p) * (1 - smoothstep(0.15, 0.30, p))
	var take := smoothstep(0.31, 0.45, p)
	var retract := smoothstep(0.45, 0.58, p)
	var hand := _reach(canvas, h, hero, palm.lerp(hero + Vector2(7, -13), retract), offer * 0.5 + take)
	if p > 0.07 and p < 0.36:
		var t := clampf((p - 0.13) / 0.18, 0, 1)
		var till := fixture + Vector2(-21, -14) * scale
		var coin := (hand - Vector2(0, 5)).lerp(till, t) - Vector2(0, 11 * sin(PI * t))
		var size := smoothstep(0.07, 0.11, p) * (1 - smoothstep(0.31, 0.36, p))
		var extent := (Vector2(13 - 8 * sin(TAU * t) ** 2, 13) * size).round()
		if extent.x > 0:
			# Separate the spinning coin from the shop's amber lantern.
			var box := Rect2((coin - extent * 0.5).round(), extent)
			var icon := Art.portrait("coin")
			canvas.draw_texture_rect(icon, box.grow(1), false, Color("#362042"))
			canvas.draw_texture_rect(icon, box, false)
		_spark(canvas, coin - Vector2(3, 4), 1 - absf(p - 0.21) / 0.06)
	# The vendor's flask disappears on fixture frame 11. Never show two copies.
	if roundi(c.p * (Art.N - 1)) >= 11:
		_icon(canvas, "flask", hand - Vector2(0, 3), 0.73 + 0.22 * sin(PI * retract))
		_spark(canvas, hand + Vector2(4, -7), 1 - absf(p - 0.49) / 0.045)


static func _forge(canvas: Control, h: Dictionary, hero: Vector2, fixture: Vector2, scale: float) -> void:
	if h.pose != "loot":
		return
	# The heated blade is already on the anvil. S(3, 0) in arcana.js includes
	# a seven-pixel shift in the fixture. The room atlas supplies the sparks.
	var contact := fixture + Vector2(-1, -22) * scale
	var p: float = h.p
	var hit := 0.27 if p < 0.27 else 0.62
	var raise_start := 0.02 if p < 0.27 else 0.32
	var fall := clampf((p - hit + 0.11) / 0.11, 0, 1)
	var lift := smoothstep(raise_start, hit - 0.11, p) * (1 - fall * fall)
	var ready := smoothstep(0, 0.14, p) * (1 - smoothstep(0.68, 0.79, p))

	# Pivot at the palm. The centre of the striking face lies 14 pixels along
	# the handle and 6.5 below it, independent of the hero's class or height.
	const STRIKE_ANGLE := -0.46
	var target := contact - Vector2(14, 6.5).rotated(STRIKE_ANGLE)
	var palm := (hero + Vector2(10, -11)).lerp(target, ready) + Vector2(2, -2) * lift
	var angle := lerpf(-0.8, STRIKE_ANGLE, ready) - lift * 0.82
	var hammer := _texture("hammer")
	var corners := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var points := PackedVector2Array()
	for uv in corners:
		points.append(palm + (uv * hammer.get_size() - Vector2(5.5, 6.5)).rotated(angle))
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), corners, hammer)
	_reach(canvas, h, hero, palm, 1.0)


static func draw(canvas: Control, h: Dictionary, c: Dictionary, hero: Vector2, fixture: Vector2, scale: float) -> void:
	match h.phase:
		"chest", "extra_chest":
			_chest(canvas, h, hero, fixture, scale)
		"shop":
			_shop(canvas, h, c, hero, fixture, scale)
		"forge":
			_forge(canvas, h, hero, fixture, scale)
