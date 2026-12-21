extends RefCounted
## All positions are in board space. The plate stays on the floor and the pick
## is drawn with its owner, so maze walls can occlude both in the usual order.

const Art = preload("res://art/sprites.gd")
const Plates = preload("res://art/trap_plates.gd")
const HUES := Plates.HUES
const Nav = preload("res://room_nav.gd")
const TrapNav = preload("res://trap_nav.gd")
const Types = preload("res://trap_types.gd")
const INK := Color("#101328")
const AMBER := Color("#ffcf60")
const MINT := Color("#83ffcf")


static func _diamond(pos: Vector2, r: float, aspect := 0.5) -> PackedVector2Array:
	return PackedVector2Array([pos + Vector2(-r, 0), pos + Vector2(0, -r * aspect),
		pos + Vector2(r, 0), pos + Vector2(0, r * aspect)])


static func _border(pos: Vector2, r: float) -> PackedVector2Array:
	var points := _diamond(pos, r)
	points.append(points[0])
	return points


static func _safe(c: Control, pos: Vector2, k: float, pressure: bool) -> void:
	# Match the 4 × 4 sockets of the original fixture with its pins retracted.
	c.draw_colored_polygon(_diamond(pos, 36 * k), INK)
	var top := pos - Vector2(0, 2 * k)
	c.draw_colored_polygon(_diamond(top, 36 * k), Color("#465064"))
	c.draw_polyline(_border(top, 35 * k), Color("#8898aa"), 1)
	if pressure:
		c.draw_colored_polygon(_diamond(top, 25 * k), INK)
		c.draw_colored_polygon(_diamond(top, 21 * k), Color("#303950"))
	else:
		for u in [-12, -4, 4, 12]:
			for v in [-12, -4, 4, 12]:
				var socket := top + Vector2(u - v, (u + v) * 0.5) * k
				c.draw_colored_polygon(_diamond(socket, 6 * k), Color("#21283b"))
	var tick := PackedVector2Array([top + Vector2(-5, 0), top + Vector2(-2, 3), top + Vector2(5, -4)])
	c.draw_polyline(tick, INK, 4)
	c.draw_polyline(tick, MINT, 2)


static func icon(effect: String, dir: int = 0) -> Texture2D:
	return Plates.icon(effect, dir)


static func preview(stage: Control, pos: Vector2, effect: String, dir: int, scale_factor: float, time: float, alpha := 1.0) -> void:
	Plates.draw(stage, pos, effect, dir, scale_factor, time, 0, alpha)


# A plate can produce warning, status and income labels on the same tick.
# Retain a single short caption per room and visitor while the shove lasts.
# Separate timestamps count adjacent identical launchers as distinct hits.
static func collect_chains(memory: Dictionary, effects: Array) -> void:
	for f in effects:
		if not f.has("trap"):
			continue
		var key := Vector2i(f.at, f.h.i)
		if key not in memory or f.t - memory[key].last > 0.48:
			memory[key] = {"start":f.t, "last":-1.0, "names":[], "paid":-1.0, "gold":0}
		var group: Dictionary = memory[key]
		group.shown = false
		if f.t > group.last:
			group.last = f.t
			group.names.append(Types.NAMES[f.trap])
			group.anchor = f.h.local_pos
		if f.t == group.last and not f.get("warning", false):
			group.anchor = f.anchor
			# The gate and bow are not separate floor contacts. Keep the
			# device count when the vent adds its own status on the next tick.
			if f.trap == "plate" and not f.kind:
				group.link = f.text
		if f.has("trap_gold") and f.t > group.paid and f.t >= group.start:
			group.gold += f.trap_gold
			group.paid = f.t


static func plate(c: Control, pos: Vector2, spike: Dictionary, k: float, t: float) -> void:
	if spike.disarmed:
		_safe(c, pos, k, spike.get("effect") == "plate")
		return
	Plates.draw(c, pos, spike.get("effect", "spike"), spike.get("dir", 0), k, t, spike.p, 1)
	if not spike.known:
		return
	var working: bool = spike.worker >= 0 and spike.work > 0
	var edge := _border(pos, 40 * k)
	c.draw_polyline(edge, INK, 2.5)
	c.draw_polyline(edge, MINT if working else AMBER, 1.25)
	if not working:
		var flag := (edge[3] + Vector2(0, 3 + sin(t * 5))).round()
		c.draw_colored_polygon(_diamond(flag, 8, 1.25), INK)
		c.draw_colored_polygon(_diamond(flag, 7, 1.25), Color("#cb7f31"))
		c.draw_colored_polygon(_diamond(flag, 6, 1.25), INK)
		c.draw_rect(Rect2(flag - Vector2(1, 5), Vector2(2, 6)), AMBER)
		c.draw_rect(Rect2(flag + Vector2(-1, 3), Vector2(2, 2)), AMBER)


# A short row of moving pips traces an actual bypass, without revealing
# the rest of the path or any plates the party has not seen yet.
static func bypass(c: Control, origin: Vector2, spike: Dictionary, party: Array, room: int, t: float) -> void:
	for h in party:
		if not h.avoiding or h.wait_trap:
			continue
		var leaving: bool = h.phase == "walk" and h.p <= h.out_end
		if room != (h.from if leaving else h.at) or ((h.local_pos - spike.pos) * Nav.GROUND).length() > 85:
			continue
		var route: PackedVector2Array
		if h.phase == "walk":
			route = h.leg
		elif h.phase == "approach":
			route = h.route_in_room
		elif h.has("_detour"):
			route = h._detour.route
		var length := Nav.length(route)
		var d := fposmod(t * 24, 9)
		var drawn := false
		while d < length:
			var point := Nav.sample(route, d / length)
			var r: float = ((point - spike.pos) * Nav.GROUND).length()
			if r > TrapNav.RADIUS and r < 51:
				var p := (origin + point).round()
				c.draw_colored_polygon(_diamond(p, 3, 0.8), INK)
				c.draw_colored_polygon(_diamond(p, 1.8, 0.8), Color("#8ae8ff"))
				drawn = true
			d += 9
		if drawn:
			return


# Keep the effects with their owner so a passing wall or another fighter
# occludes them. Their clocks stop with the simulation.
static func status(c: Control, h: Dictionary, feet: Vector2, t: float) -> void:
	if h.has("evade") and h.pose == "run":
		# Trace the actual stride, including diagonal movement and ice slows.
		var trail: Vector2 = (h.local_pos - h.evade.start) * Nav.GROUND
		var axis := trail.normalized()
		for j in 3:
			var distance := 9.0 + j * 6.0
			if distance < trail.length():
				var p := (feet - axis * distance / Nav.GROUND).round()
				c.draw_colored_polygon(_diamond(p, 3.4 - j * 0.55, 0.65), INK)
				c.draw_colored_polygon(_diamond(p, 2.5 - j * 0.55, 0.65), Color("#8ae8ff"))
	if h.get("push_time", 0.0) > 0:
		var axis: Vector2 = h.push_dir
		var side := axis.normalized().orthogonal()
		for j in 5:
			var streak := feet + side * (j - 2) * 6.0 - Vector2(0, 14)
			var start := streak - axis * (18 + 4 * (j % 3))
			var end := streak - axis * 7
			c.draw_line(start, end, Color(Plates.BRASS, 0.76), 2)
			c.draw_line(start.lerp(end, 0.5), end, Color("#fff3ae"), 1)
	if h.get("frost", 0.0) > 0:
		var alpha: float = minf(h.frost * 4, 1.0) * h.alpha
		for j in 5:
			var u := j - 2
			var base := feet + Vector2(5 * u, 4 - absi(u))
			var tip := base + Vector2(u, -4 - absi(u) * 2 - sin(6 * t + j))
			var left := base + Vector2(-3, -2)
			var right := base + Vector2(3, -2)
			var shard := PackedVector2Array([base, left, tip, right])
			c.draw_colored_polygon(shard, Color("#2897e6", alpha * 0.88))
			c.draw_line(left, tip, Color("#bceeff", alpha), 1.6)
			c.draw_line(base, right, Color(Plates.ICE, alpha), 1)
	if h.get("poison", 0.0) > 0:
		for j in 5:
			var age := fposmod(t * 1.35 + j * 0.2, 1)
			var a: float = minf(h.poison * 3, 1.0) * h.alpha * sin(age * PI)
			var dx := (13 if j % 2 else -13) + sin(t * 5 + j) * 3
			var p := (feet + Vector2(dx, -age * 31)).round()
			c.draw_circle(p, 3, Color("#234122", a))
			c.draw_circle(p, 2, Color(Plates.VENOM, a))
			c.draw_rect(Rect2(p - Vector2(1, 1), Vector2.ONE), Color("#f5ffd5", a))


static func pick(c: Control, h: Dictionary, feet: Vector2, pos: Vector2, scale: float) -> void:
	# The loot animation reaches down, holds, then stands. Anchor to its glove
	# and use work as the clock so that a paused or slowed game stays in sync.
	var progress: float = h.pose_p
	var frame := roundf(progress * (Art.N - 1)) / (Art.N - 1)
	var crouch := smoothstep(0, 0.25, minf(frame, 1 - frame))
	var grip := Vector2(8, -17).lerp(Vector2(20, 0), crouch)
	grip.x *= h.facing
	var hand := (feet + grip * scale).round()
	var cycle := fposmod(progress * 4, 1)
	# Reach for a side socket when facing upstage so the pick stays outside
	# the hood even if the thief is standing directly in front of the plate.
	var contact := pos
	if feet.y > pos.y:
		contact.x = feet.x + h.facing * maxf(absf(pos.x - feet.x), 13)
	var tip := (hand.move_toward(contact, 11) - Vector2(0, 2 * sin(PI * cycle))).round()
	var shaft := hand.lerp(tip, 0.4)
	c.draw_line(hand, tip, INK, 3)
	c.draw_line(hand, shaft, AMBER, 2)
	c.draw_line(shaft, tip, Color("#d1eeff"), 1)
	if crouch > 0.9 and cycle < 0.6:
		var heat := 1.0 - cycle / 0.6
		c.draw_rect(Rect2(tip, Vector2.ONE).grow(1), Color("#fffbc1", heat))
		for j in [-1, 0, 1]:
			var spark := tip + Vector2(j * 20, -30 + absi(j) * 15) * cycle
			c.draw_rect(Rect2(spark.round(), Vector2(2, 2)), Color(AMBER, sqrt(heat)))
	var bar := Rect2((pos + Vector2(-14, maxf(19, feet.y - pos.y + 11))).round(), Vector2(28, 3))
	c.draw_rect(bar.grow(1), INK)
	c.draw_rect(bar, Color("#364561"))
	bar.size.x = roundf(bar.size.x * progress)
	c.draw_rect(bar, MINT)
