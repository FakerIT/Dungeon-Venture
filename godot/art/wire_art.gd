extends RefCounted
## Shared by the room editor and the live board. All coordinates refer to
## the ground, with the bow and its arrows lifted to the same firing height.

const INK := Color("#11132b")
const STEEL := Color("#8798b9")
const SILVER := Color("#d2e7fc")
const BRONZE := Color("#a1552b")
const GOLD := Color("#ffbd51")
const SPARK := Color("#fff6bf")
const HEIGHT := Vector2(0, 14)
const GROUND := Vector2(1, 2)
const GATE_PAD := 6
const GATE_TOP := 37
static var _gates := {}


# A rising portcullis slides into the lintel, leaving only the teeth visible.
# Span and travel are in whole pixels, shared across rooms and gate instances.
static func _portcullis(span: int, closed: float, remaining := 1.0) -> Texture2D:
	var length := absi(span)
	var travel := roundi(clampf(closed, 0, 1) * 21)
	var gaps := maxi(2, roundi(length / 6.0))
	var lit := ceili(clampf(remaining, 0, 1) * (gaps - 1)) if travel > 0 else 0
	var key := Vector3i(span, travel, lit)
	if _gates.has(key):
		return _gates[key]
	var image := Image.create_empty(length + GATE_PAD * 2 + 1, GATE_TOP + ceili(length * 0.5) + 6,
			false, Image.FORMAT_RGBA8)
	for x in range(-5, length + 6):
		var col := GATE_PAD + (x if span > 0 else length - x)
		var foot := GATE_TOP + (clampi(x, 0, length) >> 1)
		image.fill_rect(Rect2i(col, foot, 1, 3), Color("#090c2385"))
		if x >= 0 and x <= length:
			var bar := roundi(x - roundf(float(x * gaps) / length) * length / gaps)
			var end := foot - 21 + travel
			if absi(bar) <= 2:
				for y in range(foot - 26, end + 1):
					var color := INK
					if absi(bar) <= 1 and y < end - absi(bar):
						color = [STEEL, SILVER, Color("#495475")][bar + 1]
					image.set_pixel(col, y, color)
			if travel >= 6:
				image.fill_rect(Rect2i(col, end - 9, 1, 5), INK)
				image.set_pixel(col, end - 8, STEEL)
				image.set_pixel(col, end - 7, GOLD if not bar else Color("#39405f"))
		# Fluted iron uprights with brass collars, mirrored on the near side.
		var dx := x if x < length * 0.5 else x - length
		if absi(dx) <= 3:
			var base := GATE_TOP if x < length * 0.5 else GATE_TOP + (length >> 1)
			image.fill_rect(Rect2i(col, base - 31, 1, 34), INK)
			if absi(dx) <= 2:
				var shade: Color = [STEEL, SILVER, Color("#66799a"), Color("#324568"), STEEL][dx + 2]
				image.fill_rect(Rect2i(col, base - 23, 1, 24), shade)
			for z in [-23, -6]:
				image.fill_rect(Rect2i(col, base + z, 1, 5), INK)
				if absi(dx) < 3:
					image.fill_rect(Rect2i(col, base + z + 1, 1, 3), GOLD if dx < 0 else BRONZE)
		# Cast lintel with a red telltale once the gate is down.
		if x >= -4 and x <= length + 4:
			image.fill_rect(Rect2i(col, foot - 32, 1, 9), INK)
			if x > -4 and x < length + 4:
				image.set_pixel(col, foot - 31, SILVER)
				image.set_pixel(col, foot - 30, STEEL)
				image.fill_rect(Rect2i(col, foot - 29, 1, 5), Color("#343b59"))
				image.set_pixel(col, foot - 25, STEEL)
				if absi(dx) <= 1:
					image.fill_rect(Rect2i(col, foot - 29, 1, 3), Color("#ff6044") if travel else GOLD)
					image.set_pixel(col, foot - 29, SPARK)
				elif absi(dx) > 3 and travel:
					# One lamp per bar. Each goes dark as reopening approaches.
					var lamp := roundi(float(x * gaps) / length)
					if absi(x - roundi(float(lamp * length) / gaps)) <= 1:
						image.set_pixel(col, foot - 28, SPARK if lamp <= lit else INK)
						image.set_pixel(col, foot - 27, GOLD if lamp <= lit else INK)
	var tile := ImageTexture.create_from_image(image)
	_gates[key] = tile
	return tile


static func gate(canvas: Control, a: Vector2, b: Vector2, closed: float = 0.0) -> void:
	if b.y < a.y:
		gate(canvas, b, a, closed)
		return
	var span := roundi(b.x - a.x)
	if span:
		var anchor := Vector2(minf(a.x, b.x) - GATE_PAD, a.y - GATE_TOP)
		canvas.draw_texture(_portcullis(span, closed), anchor.round())


# Long gates cross several actors' depths. Slice one texture into short
# sections for the board's depth queue, preserving both endpoint posts.
static func queue_gate(order: Array, a: Vector2, b: Vector2, closed: float, remaining: float) -> void:
	if b.y < a.y:
		queue_gate(order, b, a, closed, remaining)
		return
	var span := roundi(b.x - a.x)
	if not span:
		return
	var tile := _portcullis(span, closed, remaining)
	var anchor := Vector2(minf(a.x, b.x) - GATE_PAD, a.y - GATE_TOP).round()
	for x in range(0, absi(span), 12):
		var left := x + GATE_PAD if x else 0
		var right := x + 12 + GATE_PAD if x + 12 < absi(span) else tile.get_width()
		var source := Rect2(left, 0, right - left, tile.get_height())
		var dest := Rect2(source.position + anchor, source.size)
		var ratio := clampf((dest.get_center().x - a.x) / span, 0, 1)
		order.append([lerpf(a.y, b.y, ratio), "gate", tile, dest, source])


static func _head(canvas: Control, tip: Vector2, axis: Vector2) -> void:
	var joint := tip - axis * 7
	var side := axis.orthogonal() * 3.5
	var points := PackedVector2Array([tip, joint - side, joint, joint + side])
	canvas.draw_colored_polygon(points, STEEL)
	canvas.draw_colored_polygon(PackedVector2Array([tip, joint - side, joint]), SPARK)
	points.append(tip)
	canvas.draw_polyline(points, INK, 1)


# Leave the empty wall bracket and the same green check as a disabled trap.
static func disabled_bow(canvas: Control, pos: Vector2) -> void:
	var center := (pos - HEIGHT).round()
	var mount := Rect2(center - Vector2(9, 8), Vector2(18, 16))
	canvas.draw_rect(mount, INK)
	canvas.draw_rect(mount.grow(-1), STEEL)
	canvas.draw_rect(mount.grow(-3), Color("#26314c"))
	for side in [-1, 1]:
		canvas.draw_rect(Rect2(center + Vector2(side * 6 - 1, -6), Vector2(2, 2)), SILVER)
	var check := PackedVector2Array([center + Vector2(-6, 0), center + Vector2(-2, 4), center + Vector2(7, -6)])
	canvas.draw_polyline(check, INK, 5)
	canvas.draw_polyline(check, Color("#87f5c3"), 2.5)


static func bow(canvas: Control, pos: Vector2, aim: Vector2, pulse: float = 0.0) -> void:
	var forward := ((aim - pos) * GROUND).normalized()
	if forward.is_zero_approx():
		forward = Vector2.RIGHT
	var side := forward.orthogonal() / GROUND
	var axis := forward / GROUND
	var center := (pos - HEIGHT - axis * pulse * 4).round()
	# An iron wall bracket holds the pivot. The twin brass arms flex on release.
	var mount := Rect2(pos.round() - Vector2(8, 22), Vector2(16, 16))
	canvas.draw_rect(mount, INK)
	canvas.draw_rect(mount.grow(-1), STEEL)
	canvas.draw_rect(mount.grow(-3), Color("#343956"))
	for sign_x in [-1, 1]:
		var rivet := mount.get_center() + Vector2(5 * sign_x, -6)
		canvas.draw_rect(Rect2(rivet, Vector2(2, 2)), SPARK)
	var tail := center - axis * 14
	var nose := center + axis * 14
	canvas.draw_line(tail, nose, INK, 10)
	canvas.draw_line(tail, nose, BRONZE, 7)
	canvas.draw_line(tail - Vector2.DOWN, nose - Vector2.DOWN, GOLD, 4)
	var draw := center - axis * (12 - pulse * 16)
	for limb in [-1, 1]:
		var tip: Vector2 = center + side * limb * 17 - axis * (3 - pulse * 5)
		var arc := PackedVector2Array([center + axis * 8, center + axis * 6 + side * limb * 10, tip])
		canvas.draw_line(draw, tip, SPARK, 1.5)
		canvas.draw_polyline(arc, INK, 7)
		canvas.draw_polyline(arc, BRONZE, 4)
		canvas.draw_polyline(arc, GOLD, 2)
		canvas.draw_rect(Rect2(tip.round() - Vector2(2, 2), Vector2(4, 4)), SILVER)
	if pulse < 0.2:
		canvas.draw_line(draw, nose, INK, 4)
		canvas.draw_line(draw, nose, SILVER, 2)
		_head(canvas, nose + axis * 6, axis.normalized())
	else:
		for j in range(-1, 2):
			var end := nose + axis * (22.0 - pulse * 9) + side * j * 10
			canvas.draw_line(nose, end, Color(GOLD, pulse), 3)
			canvas.draw_line(nose, nose.lerp(end, 0.6), Color(SPARK, pulse), 2)


static func practice_target(canvas: Control, feet: Vector2) -> void:
	var p := feet.round()
	canvas.draw_line(p - Vector2(9, 0), p + Vector2(9, 0), INK, 4)
	canvas.draw_line(p, p - HEIGHT, INK, 6)
	canvas.draw_line(p, p - HEIGHT, BRONZE, 3)
	var center := p - HEIGHT
	var paint := [INK, GOLD, Color("#ae3d37"), SPARK, Color("#ae3d37")]
	for i in paint.size():
		canvas.draw_circle(center, [13, 11, 9, 6, 3][i], paint[i], true, -1, true)


# The four corners fade at the point sampled at release. They do not
# move with the visitor, even if the bolt is still in flight.
static func reticle(canvas: Control, point: Vector2, pulse: float) -> void:
	var center := (point - HEIGHT).round()
	var alpha := minf(1.0, pulse * 1.8)
	for side in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = center + side * (12 + roundf(4 * pulse))
		var edge := PackedVector2Array([corner - side * Vector2(6, 0), corner, corner - side * Vector2(0, 6)])
		canvas.draw_polyline(edge, Color(INK, alpha), 4.0)
		canvas.draw_polyline(edge, Color(GOLD, alpha), 2.0)
	canvas.draw_circle(center, 2.0, Color(SPARK, alpha))


static func arrow(canvas: Control, pos: Vector2, direction: Vector2) -> void:
	var axis := direction.normalized()
	var tip := pos - HEIGHT
	var tail := tip - axis * 20
	canvas.draw_line(pos, pos - axis * 16, Color("#080b2050"), 2)
	canvas.draw_line(tail - axis * 17, tail, Color("#ffdb773d"), 3)
	canvas.draw_line(tail, tip, INK, 4)
	canvas.draw_line(tail, tip, SPARK, 2)
	for side in [-1, 1]:
		var feather: Vector2 = tail + axis.orthogonal() * side * 3
		canvas.draw_line(feather, tail + axis * 5, GOLD, 2)
	_head(canvas, tip, axis)


# The cloud footprint is clipped to the same walls as the actors. Grow a
# loose bank of puffs inside that outline, leaving faces and health readable.
static func cloud(canvas: Control, region: PackedVector2Array, pos: Vector2, timer: float, time: float) -> void:
	if region.size() < 3:
		return
	var fade := smoothstep(0, 0.5, timer)
	canvas.draw_colored_polygon(region, Color("#97e633", 0.23 * fade))
	canvas.draw_polyline(region, Color("#c3fb64", 0.62 * fade), 1.0)
	for j in 21:
		var age := fposmod(time * 0.71 + j * 0.456, 1)
		var end := region[(j * 37) % region.size()]
		var reach := end.distance_to(pos)
		if reach < 6:
			continue
		var center := pos.lerp(end, 0.21 + 0.15 * (j % 3) + 0.3 * age)
		center.y -= 3 + 11 * age
		var r := minf(5 + age * 8, reach * 0.27)
		var alpha := sin(PI * age) * fade
		canvas.draw_circle(center.round(), r, Color("#69b23a", 0.47 * alpha))
		canvas.draw_circle((center - Vector2(1, 3)).round(), r * 0.76, Color("#c9f75d", 0.38 * alpha))
		if not j % 2:
			var bubble := (center - Vector2(0, r + age * 9)).round()
			canvas.draw_circle(bubble, 2.5, Color("#e8ff85", alpha), false, 1.0)
			canvas.draw_rect(Rect2(bubble - Vector2(1, 2), Vector2(2, 1)), Color(SPARK, alpha))
