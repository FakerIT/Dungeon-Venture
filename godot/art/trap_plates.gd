extends RefCounted
## Cache one native-size pixel plate per mechanism and orientation.
## The board and the layout editor use the very same projections.
const Art = preload("res://art/sprites.gd")
const Types = preload("res://trap_types.gd")
const INK := Color("#0c1024")
const SIZE := Vector2i(80, 48)
const CENTER := Vector2i(40, 21)
const ICE := Color("#62edff")
const VENOM := Color("#b2fa58")
const BRASS := Color("#ffaf40")
const GOLD := Color("#ffe469")
const HUES := {"spike":Color("#ff613f"), "ice":ICE, "poison":VENOM, "push":BRASS, "plate":GOLD}
# Socket, bevel shadow, rim, bevel light, central motif, polished edge.
const PALETTES := {
	"ice": [Color("#182951"),Color("#22406c"),Color("#2779aa"),Color("#52c8f1"),ICE,Color("#ecffff")],
	"poison": [Color("#291843"),Color("#472962"),Color("#9159ab"),Color("#d196f0"),VENOM,Color("#edff96")],
	"push": [Color("#3d1b2b"),Color("#712f29"),Color("#a75427"),Color("#e28227"),BRASS,Color("#fff79f")],
	"plate": [Color("#151728"),Color("#312541"),Color("#78502d"),Color("#cd8d32"),GOLD,Color("#fffbbb")],
}
const FLAKE := [
	".........oo.........",
	"......oo.oo.oo......",
	".......oooooo.......",
	"..oo.....oo.....oo..",
	"..oooo...oo...oooo..",
	"....ooo..oo..ooo....",
	"...oo.oooooooo.oo...",
	"oooooooowwwwoooooooo",
	"oooooooowwwwoooooooo",
	"...oo.oooooooo.oo...",
	"....ooo..oo..ooo....",
	"..oooo...oo...oooo..",
	"..oo.....oo.....oo..",
	".......oooooo.......",
	"......oo.oo.oo......",
	".........oo.........",
]
const SKULL := [
	"......oooooooo......",
	"....owwwwwwwwooo....",
	"..oowwwwoooooooooo..",
	".oowwwooooooooooooo.",
	".owwooooooooooooooo.",
	"oowoo###oooo###ooooo",
	"ooo######oo######ooo",
	"ooo######oo######ooo",
	"ooo#####oooo#####ooo",
	".ooo###oo##oo###ooo.",
	"..oooooo####oooooo..",
	"....oooooooooooo....",
	".....oo.oooo.oo.....",
	".....oo.oooo.oo.....",
]
static var _tiles := {}


static func _stamp(image: Image, colors: Array, mask: Array) -> void:
	var origin := CENTER - Vector2i(mask[0].length() >> 1, mask.size() >> 1)
	for row in mask.size():
		for col in mask[row].length():
			var mark: String = mask[row][col]
			if mark == ".":
				continue
			var pixel := origin + Vector2i(col, row)
			image.set_pixelv(pixel, INK if mark == "#" else colors[5 if mark == "w" else 4])
			image.set_pixelv(pixel + Vector2i.DOWN, INK)


static func _arrows(image: Image, colors: Array, dir: int) -> void:
	# Rasterise the two chevrons in ground space. Vertical arrows are
	# foreshortened like the tiles, with a lighter leading edge.
	var axis := (Types.direction(dir) * Vector2(1, 2)).normalized()
	for y in range(-12, 13):
		for x in range(-24, 25):
			var offset := Vector2(x, y * 2)
			var cross := absf(offset.cross(axis))
			if cross > 12:
				continue
			var strip := offset.dot(axis) + cross * 0.81
			for tip in [1, 15]:
				var d: float = tip - strip
				if d >= -1 and d <= 9:
					var color: Color = INK if d < 0 or d > 7 else colors[5 if d < 3 else 4]
					image.set_pixelv(CENTER + Vector2i(x, y), color)


# The cap slides vertically in a fixed socket. Bake four travel positions
# so the rim, studs and the lower face stay pixel-aligned as it sinks.
static func _cap(image: Image, colors: Array, frame: int) -> void:
	var rise := 6 - frame * 2
	for x in range(-22, 23):
		var height := (22 - absi(x)) >> 1
		for y in range(-height, height + rise + 1):
			var r := absi(x) + absi(y) * 2
			var shade := INK
			if y > height:
				if y < height + rise and x != 0:
					shade = colors[3 if x < 0 else 2]
			elif r >= 20:
				shade = colors[5 if y < 0 or (y == 0 and x < 0) else 3]
			elif r < 17:
				shade = colors[4 if r > 6 else 5]
			# Recessed chevron points down to the contact.
			if absi(x) < 9 and y >= 1 - (absi(x) >> 1) and y <= 4 - (absi(x) >> 1):
				shade = colors[0]
			image.set_pixelv(CENTER + Vector2i(x, y - rise), shade)


static func _bake(effect: String, dir: int) -> Texture2D:
	var colors: Array = PALETTES[effect]
	var image := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for y in range(-19, 24):
		for x in range(-38, 39):
			var r := absi(x) + absi(y) * 2
			var point := CENTER + Vector2i(x, y)
			if r > 36:
				if y > 0 and r < 44:
					var edge: Color = INK
					if r < 42 and posmod(x, 9) > 1:
						edge = colors[1] if x < 0 else colors[0]
					image.set_pixelv(point, edge)
				continue
			var value := INK
			if r < 24:
				value = colors[0] if (absi(x) + 2 * y) % 7 else colors[1]
			elif r < 27:
				value = colors[2]
			elif r >= 29 and r < 35:
				value = colors[3 if y <= 0 else 2]
				if r == 34 or (r == 29 and y > 0):
					value = colors[5 if y < 0 else 3]
				if absi(absi(x) - 16) <= 2:
					value = INK if r > 32 else colors[1]
			image.set_pixelv(point, value)
	# Four sunk bolts on the frame.
	for off in [Vector2i(0, -15), Vector2i(30, 0), Vector2i(0, 15), Vector2i(-30, 0)]:
		var p: Vector2i = CENTER + off
		image.fill_rect(Rect2i(p - Vector2i(3, 2), Vector2i(6, 4)), INK)
		image.fill_rect(Rect2i(p - Vector2i(2, 1), Vector2i(4, 2)), colors[4])
		image.fill_rect(Rect2i(p - Vector2i(2, 1), Vector2i(2, 1)), colors[5])
	if effect == "push":
		_arrows(image, colors, dir)
	elif effect == "plate":
		_cap(image, colors, dir)
	else:
		_stamp(image, colors, FLAKE if effect == "ice" else SKULL)
	return ImageTexture.create_from_image(image)


static func _tile(effect: String, dir: int) -> Texture2D:
	var key := effect + str(dir)
	if not _tiles.has(key):
		_tiles[key] = _bake(effect, dir)
	return _tiles[key]


static func icon(effect: String, dir := 0) -> Texture2D:
	if effect == "spike":
		return Art.portrait("trap")
	return _tile(effect, dir if effect == "push" else 0)


static func draw(c: Control, pos: Vector2, effect: String, dir: int, k: float, t: float, p: float, alpha: float) -> void:
	if effect == "spike":
		Art.room(c, pos, "trap", t, p, k, alpha)
		return
	var dest := Rect2((pos - Vector2(SIZE) * k * 0.5).round(), Vector2(SIZE) * k)
	var tile := _tile(effect, roundi(3 * smoothstep(0.0, 0.42, p))) if effect == "plate" else icon(effect, dir)
	c.draw_texture_rect(tile, dest, false, Color(1, 1, 1, alpha))
	match effect:
		"plate":
			if p > 0:
				for i in 4:
					var axis := Vector2.from_angle(i * PI * 0.5) * Vector2(1, 0.5)
					var tip := (pos + axis * (38 + 24 * (1 - p)) * k).round()
					c.draw_line(tip - axis * 7, tip, Color(GOLD, alpha * p), 2)
		"push": _jet(c, pos, Types.direction(dir), k, p, alpha)
		"poison": _mist(c, pos, k, t, p, alpha)
		"ice": _freeze(c, pos, k, t, p, alpha)


static func _jet(c: Control, pos: Vector2, axis: Vector2, k: float, strength: float, opacity: float) -> void:
	if strength <= 0:
		return
	var cross := (axis * Vector2(1, 2)).orthogonal() * Vector2(1, 0.5)
	var flow := 1.0 - pow(strength, 3)
	for i in range(-2, 3):
		var base := pos + (axis * 7 + cross * i * 6) * k
		var tip := base + axis * (flow * (41 - 5 * absi(i)))
		var start := tip - axis * (strength * 14 + 3)
		c.draw_line(start, tip, Color(BRASS, opacity * strength), 2.0)
		c.draw_line(tip - axis * 6, tip, Color("#fff9cb", opacity * strength), 1.5)


static func _mist(c: Control, pos: Vector2, k: float, t: float, p: float, alpha: float) -> void:
	# Staggered puffs vent from the sockets and drift upwards. Idle vents
	# only bubble, so the burst is visible even at the overview scale.
	if p > 0:
		for j in 9:
			var rise := (1.0 - p) * (18 + j % 4 * 5)
			var phase := j * 2.4
			var center := pos + Vector2(cos(phase) * (18 * k + rise * 0.6), sin(phase) * 8 - rise)
			var radius := 5.0 + (1.0 - p) * 8
			c.draw_circle(center.round(), radius, Color("#64bb32", alpha * p * 0.48))
			c.draw_circle((center - Vector2(2, 3)).round(), radius * 0.7, Color("#ceed4f", alpha * p * 0.44))
	for j in (12 if p > 0 else 3):
		var age := fposmod(t * 0.85 + j * 0.38, 1)
		var dx := (18 if j % 2 else -18) * k + 4 * sin(j * 2 + age * 3)
		var bubble := (pos + Vector2(dx, -3 - age * (14 + j % 4 * 4))).round()
		c.draw_circle(bubble, 1.5 + k * age, Color(VENOM, sin(PI * age) * alpha), false, 1.0)


static func _freeze(c: Control, pos: Vector2, k: float, t: float, p: float, alpha: float) -> void:
	for j in 3:
		var age := fposmod(t * 0.75 + j * 0.33, 1)
		var point := (pos + Vector2((-20 + j * 20) * k, -age * 17 - 4)).round()
		var tint := Color("#d7fcff", sin(PI * age) * alpha)
		c.draw_rect(Rect2(point - Vector2(0, 2), Vector2(1, 5)), tint)
		c.draw_rect(Rect2(point - Vector2(2, 0), Vector2(5, 1)), tint)
	if p <= 0:
		return
	for i in 10:
		var axis := Vector2.from_angle(i * TAU / 10.0) * Vector2(1, 0.5)
		var base := pos + axis * ((19 + i % 3 * 3) * k + 11 * (1.0 - p))
		var high := (13 + i % 3 * 4) * sin(PI * pow(p, 2))
		var point := base + Vector2(0, -3 - high) + axis * high * 0.35
		var mid := base.lerp(point, 0.28)
		var right := mid + Vector2(3, 0)
		var left := mid - Vector2(3, 0)
		c.draw_colored_polygon(PackedVector2Array([base, left, point, right]), Color("#6feaff", alpha * p))
		c.draw_line(left, point, Color("#efffff", alpha * p), 1.5)
