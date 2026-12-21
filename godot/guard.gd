extends RefCounted
## A guard's feet use projected coordinates relative to its room centre.
## Lift only moves the sprite. The shadow and melee range stay on the floor.

const Motion = preload("res://room_motion.gd")
const Nav = preload("res://room_nav.gd")
const SPEED := {"slime": 34.0, "bat": 48.0, "wolf": 44.0, "imp": 27.0}
const STRIDE := {"slime": 17.0, "bat": 32.0, "wolf": 12.0, "imp": 10.0}
const SPOTS := [
	Vector2(0.08, 0.43), Vector2(0.45, 0.08), Vector2(0.92, 0.35),
	Vector2(0.74, 0.89), Vector2(0.27, 0.82),
]
# Start larger patrols around the perimeter. Each guard owns a short arc,
# leaving the centre clear for the room fixture.
const PATROL_ARCS := [
	Vector2(-55, 4), Vector2(-22, 26), Vector2(22, 26),
	Vector2(55, 4), Vector2(-27, -24), Vector2(27, -24),
]
const FORMATION := [
	Vector2(61, -2), Vector2(11, 32), Vector2(12, -32),
	Vector2(38, 17), Vector2(37, -20), Vector2(14, 3),
]

var pos: Vector2
var dir := -1
var lift := 0.0
var phase := "patrol"

var _kind: String
var _inner: Vector2
var _width: float
var _back: float
var _front: float
var _rng := RandomNumberGenerator.new()
var _spot := 0
var _goal: Vector2
var _elapsed := 0.0
var _duration := 0.0
var _strides := 1
var _initial_lift := 0.0
var _index: int
var _count: int
var _spread: float
var _floor: Dictionary
var _post := Vector2.INF
var _home := Vector2.INF
var _route := PackedVector2Array()


func _init(cell: Dictionary, room: int, kind: String, slot: int, count: int) -> void:
	_kind = kind
	_index = slot
	_count = count
	bind_floor(cell)
	var posts: Array = cell.get("posts", [])
	if slot < posts.size() and posts[slot] is Vector2:
		_post = Nav.free_point(_floor, posts[slot])
	_spread = Motion.spread(cell)
	var half: Vector2 = cell.half
	_inner = half - Vector2(11, 11)
	_width = minf(56.0 * _spread, half.x + half.y - 55.0)
	_back = 10.0 if cell.room else -12.0
	_front = minf(32.0 * _spread, (half.x + half.y) * 0.5 - 24.0)
	_rng.seed = hash([_kind, cell.room, room, slot])
	pos = _post if _post.is_finite() else Nav.free_point(_floor, _waypoint())
	if cell.get("walls", []):
		_home = pos
		if _post.is_finite():
			phase = "watch"
			return
	_patrol()


func _waypoint() -> Vector2:
	_spot = (_spot + _rng.randi_range(1, SPOTS.size() - 1)) % SPOTS.size()
	var sample: Vector2 = SPOTS[_spot]
	sample += Vector2(_rng.randf_range(-0.07, 0.07), _rng.randf_range(-0.07, 0.07))
	if _post.is_finite() or _home.is_finite():
		# Pick a patrol beat on this side of the wall. A short offset
		# through masonry could otherwise imply a tour of the entire maze.
		var base := _post if _post.is_finite() else _home
		var span := Vector2(25, 15) if _post.is_finite() else Vector2(56, 34)
		var arc := (sample - Vector2(0.5, 0.5)) * span
		return Nav.slide(_floor, base, Motion.inside(_floor, base + arc))
	if _count > 3:
		var offset := (sample - Vector2(0.5, 0.5)) * Vector2(24, 18)
		return Motion.clamp_floor(_inner, (PATROL_ARCS[_index] + offset) * _spread)
	var y := lerpf(_back, _front, sample.y)
	if _count > 1:
		# Give each guard a beat. Stagger the middle one in depth.
		var lane := _index * 2.0 / (_count - 1) - 1.0
		if lane == 0:
			return Vector2(lerpf(-12, 12, sample.x) * _spread, y)
		y = lerpf(_back, minf(_front, 16 * _spread), sample.y)
		var edge := _inner.x if lane > 0 else _inner.y
		return Vector2(lane * lerpf(32 * _spread, minf(59 * _spread, (edge - y) * 2), sample.x), y)
	var left := maxf(-_width, 2.0 * maxf(-_inner.x - y, y - _inner.y))
	var right := minf(_width, 2.0 * minf(_inner.x - y, y + _inner.y))
	return Vector2(lerpf(left, right, sample.x), y)


func _move(next: Vector2) -> void:
	_goal = Nav.free_point(_floor, next)
	_route = Nav.path(_floor, pos, _goal)
	if _route.is_empty():
		_goal = pos
		_route = PackedVector2Array([pos, pos])
	_initial_lift = lift
	var delta := _goal - pos
	var distance := Nav.length(_route)
	phase = "patrol"
	_duration = maxf(0.45, distance / SPEED[_kind])
	_strides = clampi(roundi(distance / STRIDE[_kind]), 1, 8)
	if absf(delta.x) > 1.0:
		dir = -1 if delta.x < 0 else 1


func _patrol() -> void:
	_move(_waypoint())


func bind_floor(cell: Dictionary) -> void:
	# A patrol handed from planning to play must see the expedition's gates.
	_floor = Nav.floor_data(cell)


func replan() -> void:
	if phase == "watch" or phase == "pause":
		return
	var old := phase
	_elapsed = 0.0
	_move(_goal)
	phase = old


func reserve(cell: Dictionary, hero_pos: Vector2, seconds: float) -> void:
	if phase == "watch":
		return
	if phase == "reserve":
		# Different paths to the bridge can reverse the order of arrival.
		# Settle before the earliest visitor, starting from our current feet.
		if not _home.is_finite() or _post.is_finite() or _duration - _elapsed <= seconds - 0.08:
			return
	if _home.is_finite():
		# Do not rush a guard through the maze to form up by the entrance.
		_elapsed = 0.0
		_move(_home)
		phase = "reserve"
		_duration = maxf(0.01, seconds - 0.08)
		return
	# Settle on the far side as the party crosses. The same entrance always
	# gives the same combat start regardless of how long planning lasted.
	var side := -1 if hero_pos.x > 0 else 1
	var dest: Vector2
	if _count == 1:
		dest = Vector2(48, 13 if cell.room else 2)
	elif _count <= 3:
		dest = [Vector2(57, 4), Vector2(23, 28), Vector2(22, -23)][_index]
	else:
		dest = FORMATION[_index]
	dest.x *= side
	_elapsed = 0.0
	_move(_post if _post.is_finite() else Motion.inside(cell, dest * _spread))
	phase = "reserve"
	_duration = maxf(0.01, seconds - 0.08)
	_strides = mini(_strides, 4)


func release() -> void:
	_elapsed = 0.0
	lift = 0.0
	if _home.is_finite() and _post.is_finite():
		_move(_post)
		phase = "reserve"
	else:
		if _home.is_finite():
			_home = pos
		_patrol()


func tick(dt: float) -> void:
	if phase == "watch":
		return
	_elapsed += dt
	while _elapsed >= _duration - 0.000001:
		_elapsed = maxf(0.0, _elapsed - _duration)
		pos = _goal
		lift = 0.0
		match phase:
			"patrol":
				phase = "pause"
				_duration = _rng.randf_range(0.32, 0.88)
			"pause":
				_patrol()
			"reserve":
				phase = "watch"
				return
	if phase != "pause":
		_stride(_elapsed / _duration)
		if _initial_lift != 0.0:
			lift = lerpf(_initial_lift, lift, smoothstep(0.0, 0.12, _elapsed))


func _stride(t: float) -> void:
	var steps := t * _strides
	var beat := steps - floorf(steps)
	var progress := t
	match _kind:
		"slime":
			var hop := smoothstep(0.12, 0.94, beat)
			progress = (floorf(steps) + hop) / _strides
			lift = -7.0 * sin(PI * hop)
		"bat":
			progress = smoothstep(0.0, 1.0, t)
			lift = -sin(PI * t) * (5.0 + 1.8 * sin(TAU * beat))
		"wolf":
			lift = -2.5 * sin(PI * beat)
		"imp":
			var step := smoothstep(0.05, 0.83, beat)
			progress = (floorf(steps) + step) / _strides
			lift = -2.0 * sin(PI * step)
	var before := pos
	pos = Nav.sample(_route, progress)
	if _route.size() > 2 and absf(pos.x - before.x) > 0.01:
		dir = -1 if pos.x < before.x else 1
