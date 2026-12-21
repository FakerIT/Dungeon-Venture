extends RefCounted
## A course extends half a brick past each grid node so turns meet cleanly.
## Bake once per signed span. Wider or shorter end tiles keep the same stones.
const PAD := 13
const BASE := 29
const MORTAR := Color("#1b1c34")
const STONE := [
	[Color("#545572"), Color("#5b5b77"), Color("#51526d"), Color("#62607b")],
	[Color("#3c405b"), Color("#434762"), Color("#383a54"), Color("#454763")],
]
const CAP := [Color("#9292a9"), Color("#8788a1"), Color("#9f9eb1")]
const BRASS := [Color("#d89250"), Color("#9e5b40")]
static var _tiles := {}


static func _bake(span: int) -> ImageTexture:
	var length := absi(span)
	var image := Image.create_empty(length + 2 * PAD, BASE + ceili(length * 0.5) + 9,
			false, Image.FORMAT_RGBA8)
	for x in range(-12, length + 12):
		var col := PAD + (x if span > 0 else length - x - 1)
		var dx := x + 0.5
		# At fixed screen x, the two ends of the footprint project onto
		# the far and near edges of the same vertical column of pixels.
		var far := BASE + floori(maxf(-6.0, dx - 6) - dx * 0.5)
		var near := BASE + floori(minf(length + 6.0, dx + 6) - dx * 0.5)
		for y in range(far, near + 3):
			image.set_pixel(col, y, Color("#080c2350") if y > near else Color("#080c23a0"))
		if x < -10 or x >= length + 10:
			continue
		var face := 0 if (x < length) == (span > 0) else 1
		var foot := BASE + floori(minf(length + 5.0, dx + 5) - dx * 0.5)
		var seam := x == length or x == -10 or x == length + 9
		var base_color: Color = MORTAR if seam else STONE[face][0]
		image.set_pixel(col, foot, MORTAR)
		image.set_pixel(col, foot - 1, base_color.darkened(0.24))
		image.set_pixel(col, foot - 2, base_color)
		image.set_pixel(col, foot - 3, base_color.lightened(0.2))
		if x >= -8 and x < length + 8:
			for row in 3:
				var y := foot - 4 - row * 5
				var offset := x + 8 + (row % 2) * 6
				var stone: Color = STONE[face][(floori(offset / 12.0) + row * 3) % 4]
				if x == length or (x < length and offset % 12 == 0):
					stone = MORTAR
				image.set_pixel(col, y, MORTAR)
				image.set_pixel(col, y - 1, stone.darkened(0.17))
				image.set_pixel(col, y - 2, stone)
				image.set_pixel(col, y - 3, stone)
				image.set_pixel(col, y - 4, stone.lightened(0.1))
		var top := BASE + floori(maxf(-5.0, dx - 5) - dx * 0.5) - 22
		var lip := foot - 22
		image.set_pixel(col, lip + 4, MORTAR)
		image.set_pixel(col, lip + 3, MORTAR if seam else BRASS[face])
		image.set_pixel(col, lip + 2, base_color.darkened(0.2))
		image.set_pixel(col, lip + 1, base_color)
		for y in range(top, lip + 1):
			var along := floori(y + 22 - BASE + dx * 0.5)
			var cap: Color = CAP[floori((along + 5) / 12.0) % 3]
			if y == top:
				cap = MORTAR
			elif y == lip:
				cap = Color("#cbc5c6") if face == 0 else Color("#aaa6bc")
			elif (along + 5) % 12 == 0:
				cap = Color("#53546f")
			elif (along + 5) % 12 == 1:
				cap = cap.lightened(0.18)
			image.set_pixel(col, y, cap)
	return ImageTexture.create_from_image(image)


static func _tile(span: int) -> Texture2D:
	if not _tiles.has(span):
		_tiles[span] = _bake(span)
	return _tiles[span]


static func icon() -> Texture2D:
	return _tile(24)


static func covers_plate(a: Vector2, b: Vector2, pos: Vector2) -> bool:
	var dx := b.x - a.x
	if is_zero_approx(dx):
		return false
	var foot := a.lerp(b, clampf((pos.x - a.x) / dx, 0.0, 1.0))
	return absf(foot.x - pos.x) < 12 and foot.y >= pos.y and foot.y - pos.y < 29


static func draw(canvas: Control, a: Vector2, b: Vector2, alpha := 1.0) -> void:
	if b.y < a.y:
		draw(canvas, b, a, alpha)
		return
	var span := roundi(b.x - a.x)
	if span:
		var anchor := Vector2(minf(a.x, b.x) - PAD, a.y - BASE)
		canvas.draw_texture(_tile(span), anchor.round(), Color(1, 1, 1, alpha))
