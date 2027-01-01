class_name StagePlanner
extends RefCounted
## Finds a way through the next seconds of a stage. The program of every toy,
## the tide and the wind are known, so each jump is played in advance against
## the shadows where they will be then. The search goes from support to support
## until a jump touches the goal and ends on a dry place.

const STEP := 1.0 / 30.0
## Moments to look ahead.
const HORIZON := 170
## Places and jumps to think about in one plan.
const BUDGET := 110
const JUMPS := 900
## Landings to try from one place, the most promising first.
const CHOICE := 9
## Moments of one walk or one wait between two decisions.
const STRIDE := 4
const WAIT := 8
const HALF := 15.0
const SPEED := SquarePlayer.SPEED
const PULL := SquarePlayer.GRAVITY * STEP
const PUSH := SquarePlayer.ACCELERATION * STEP
const JUMP := SquarePlayer.JUMP_SPEED
## The top of a jump, an early second jump and a late one, in moments.
const SECONDS: Array[int] = [11, 5, 18]
## A place has to stay dry for so long to be an end of the way.
const DRY_MOMENTS := 40
const ESCAPE_MOMENTS := 24
## A thumb can be late by so many moments.
const HESITATION := 3
## Seconds that a jump without a margin is worth. Over water a miss is the end
## of the run, so there it is better to wait for the next chance.
const RISK := 0.7
const RISK_OVER_WATER := 3.0
## A toy that comes down on the hero by more pixels in a moment is a hammer.
const BLOW := 6.0
## Nobody walks up to the very end of the floor.
const FLOOR := Vector2(24.0, 516.0)
## Pixels between the feet and the water that a jump should keep.
const SPRAY := 3.0
## The steepest place to land on, as a gradient.
const STEEP := 0.8
## The centre of the hero may stand so many pixels lower than its highest corner.
const SLIP := 6.0
const EAGER := 1.35
## The chart of the ways around the shadows.
const CELL := 18.0
const COLUMNS := 30
const ROWS := 36
## The chart sees the toys at these moments of the plan.
const VIEWS: Array[int] = [0, 24, 48, 72, 96, 120, 144]
## A wall is thick, but it may open. Nobody jumps up through an open sky.
const WALL_COST := 8
const SKY_COST := 4

class Shape:
	var hull: PackedVector2Array
	var left := 0.0
	var right := 0.0
	var top := 0.0
	var bottom := 0.0

	func _init(value: PackedVector2Array) -> void:
		hull = value
		var box := LevelDesign.polygon_bounds(hull)
		left = box.position.x
		right = box.end.x
		top = box.position.y
		bottom = box.end.y

class Moment:
	var angle := 0.0
	var poses: Dictionary[InstallationMotion.Track, Transform3D] = {}
	## The last one is the ground. A part without a body has none.
	var shapes: Array[Shape] = []
	## Of the parts that turn under the feet, by the number of the piece.
	var frames: Dictionary[int, Transform2D] = {}
	var water := INF
	var wind := 0.0
	## Of the goals that are left.
	var goals := PackedVector2Array()
	var step := -1

## One wait, walk or jump, and where it ends.
class Leg:
	var before: Leg
	var start := 0
	var at := 0
	var piece := -1
	var place := Vector2.ZERO
	var pace := 0.0
	var lift := 0.0
	var way := 0
	var flight := false
	## The hero does not press anything: it walks off an edge or gets thrown.
	var thrown := 0.0
	var falls := false
	var aim := -1
	var part := 0.5
	## Touch the goal first, land after that.
	var through := false
	var second := -1
	var reached := false
	var checked := false
	var cost := 0.0
	var shares := PackedFloat32Array()

var level: ChickenLevel
var motion: InstallationMotion
var _stage: CourseStage
var _from := 0.0
var _moments: Array[Moment] = []
## The next plan needs most of them again.
var _known: Dictionary[int, Moment] = {}
var _known_stage: CourseStage
var _known_step := 0
var _angles := PackedFloat32Array()
var _turning := false
var _reach := 0.0
var _last_goal := false
var _air := false
var _balances: Array[InstallationMotion.Track] = []
## The number of the balance that a piece belongs to, or -1.
var _balance_of := PackedInt32Array()
var _poses: Dictionary[Vector3i, Shape] = {}
var _open: Array[Array] = []
var _chart := PackedInt32Array()
## The balances as they stand now.
var _still := PackedFloat32Array()
var _seen: Dictionary[Vector3i, bool] = {}
var _answer: Leg
## Plans in a row without a way. Think less until something has changed.
var _failures := 0
## Of this plan: places that were looked at and jumps that were played.
var looks := 0
var arcs := 0

func _init(value: ChickenLevel) -> void:
	level = value

## Seconds since the plan was made.
func age() -> float:
	return level.field.motion_time - _from

## The first leg of the way. Null when the hero had better wait.
func plan() -> Leg:
	_look_around()
	var player := level.player
	var root := Leg.new()
	root.place = player.position
	root.pace = player.surface_speed
	root.piece = _support_index()
	root.shares = _still.duplicate()
	_draw_chart()
	if level.session.goal == CourseStage.Goal.BEAM and _touches(root.place, 0) and _touches(root.place, 6) and _stays_dry(root):
		return null
	_seen.clear()
	_answer = null
	var best: Leg = null
	var best_value := INF
	_open.clear()
	_push(root)
	looks = 0
	arcs = 0
	var jumps := JUMPS if _failures < 2 else JUMPS / 3
	while looks < BUDGET and arcs < jumps:
		var leg := _pop()
		if leg == null:
			break
		if leg.flight and not leg.checked:
			leg.checked = true
			if not _forgives(leg):
				leg.cost += _risk()
				_push(leg)
				continue
		if _arrives(leg):
			_answer = leg
		else:
			if not _is_new(leg):
				continue
			looks += 1
			var value := _distance(leg) + leg.cost * 0.25
			if value < best_value and leg != root and _stays_dry(leg) and _has_a_way_out(leg):
				best_value = value
				best = leg
			_expand(leg)
		if _answer != null:
			_failures = 0
			return _first(_answer)
	_failures += 1
	return null if best == null else _first(best)

## One look is enough for places that differ by a few pixels and ticks.
func _is_new(leg: Leg) -> bool:
	var key := Vector3i(leg.piece * 2 + int(leg.reached), roundi((leg.place.x - _shape(leg.piece, leg.at, leg.shares).left) / 22.0), leg.at / WAIT)
	if _seen.has(key):
		return false
	_seen[key] = true
	return true

func _arrives(leg: Leg) -> bool:
	return leg.reached and (_last_goal or _stays_dry(leg) and _has_a_way_out(leg))

## Nothing comes down on the hero there before it can step aside, even when it
## hesitates for a moment.
func _has_a_way_out(leg: Leg) -> bool:
	var late := _walk(leg, 0, HESITATION)
	if late == null:
		return false
	for way: int in [0, 1, -1]:
		var walk := _walk(late, way, ESCAPE_MOMENTS)
		if walk != null and (not walk.falls or _drops(walk)):
			return true
	return false

## Is there a floor beside the edge that the hero has walked off?
func _drops(leg: Leg) -> bool:
	var spot := leg.place + Vector2(40.0 * leg.way, 0.0)
	var moment := _moment(leg.at)
	var aim := _below(moment, leg, spot)
	var shape := _shape(aim, leg.at, leg.shares)
	return _fly(_jump_to(leg, aim, clampf(inverse_lerp(shape.left, shape.right, spot.x), 0.0, 1.0), false), -1) != null

func _first(leg: Leg) -> Leg:
	# The legs on the floor and the first flight after them, from the start on.
	var way: Array[Leg] = []
	while leg.before != null:
		way.push_front(leg)
		leg = leg.before
	for i in way.size() - 1:
		way[i].set_meta(&"next", way[i + 1])
	return way[0] if not way.is_empty() else null

static func following(leg: Leg) -> Leg:
	return leg.get_meta(&"next") if leg.has_meta(&"next") else null

## Brake in time instead of swinging around the aim.
static func steer(way: float, pace: float) -> int:
	var slack := 6.0 + (pace * pace / (2.0 * SquarePlayer.ACCELERATION) if pace * way > 0.0 else 0.0)
	return 0 if absf(way) < slack else signi(roundi(signf(way)))

## Where the leg steers to at this moment of the plan.
func aim_of(leg: Leg, moment: int, touched: bool) -> float:
	var at := clampi(moment, 0, HORIZON - 1)
	if leg.through and not touched:
		var now := _moment(at)
		if not now.goals.is_empty():
			return _nearest(now.goals, leg.before.place).x
	return _spot(_shape(leg.aim, at, leg.before.shares), leg.part)

func _spot(shape: Shape, part: float) -> float:
	var margin := minf(HALF + 4.0, (shape.right - shape.left) * 0.5)
	return lerpf(shape.left + margin, shape.right - margin, part)

func _nearest(points: PackedVector2Array, place: Vector2) -> Vector2:
	var best := points[0]
	for point in points:
		if place.distance_squared_to(point) < place.distance_squared_to(best):
			best = point
	return best

# --- what will be

func _look_around() -> void:
	var field := level.field
	_stage = level.active_stage
	motion = field.part_motion
	if _known_step != level.session.step:
		_known_step = level.session.step
		_failures = 0
	if _known_stage != _stage or field.motion_time < _from:
		_known.clear()
		_known_stage = _stage
	_from = field.motion_time
	_moments.clear()
	_poses.clear()
	_angles = PackedFloat32Array([field.angle])
	_turning = _stage.rotation_degrees_per_second != 0.0 or _stage.sway_degrees > 0.0 or _stage.disk_travel > 0.0 or _stage.disk_depth > 0.0
	_air = level.player.allow_air_jump
	var session := level.session
	_reach = CourseStage.reach(session.goal)
	if session.goal == CourseStage.Goal.BEAM:
		_reach = CourseStage.BEAM_RADIUS * 0.85
	_last_goal = session.collected.count(false) == 1 and session.goal != CourseStage.Goal.BEAM
	_balances.clear()
	_balance_of.resize(field.pieces.size() + 1)
	_balance_of.fill(-1)
	_still.clear()
	if motion == null:
		return
	for track in motion._tracks:
		if track.part is BalancePart:
			for index in track.local_vertices:
				_balance_of[index] = _balances.size()
			_balances.append(track)
			_still.append(track.share)
			_still.append(track.speed)

func _moment(at: int) -> Moment:
	while _moments.size() <= at:
		_moments.append(_foretell(_moments.size()))
	return _moments[at]

func _angle(at: int) -> float:
	while _angles.size() <= at:
		var seconds := _from + (_angles.size() - 0.5) * STEP
		_angles.append(_angles[-1] + _stage.rotation_at(seconds) * STEP)
	return _angles[at]

func _foretell(at: int) -> Moment:
	var seconds := _from + at * STEP
	var angle := _angle(at)
	var tick := roundi(seconds * Engine.physics_ticks_per_second)
	var moment: Moment = _known.get(tick)
	if moment == null or absf(angle_difference(moment.angle, angle)) > 0.002:
		moment = _build(seconds, angle, _moments[at - 1] if at > 0 else null)
		_known[tick] = moment
	if moment.step != level.session.step:
		moment.step = level.session.step
		moment.goals = _goals_at(seconds, moment)
	return moment

func _build(seconds: float, angle: float, before: Moment) -> Moment:
	var field := level.field
	var moment := Moment.new()
	moment.angle = angle
	var turn := Basis(Vector3.UP, angle)
	var offset := _offset(seconds)
	if motion != null:
		for track in motion._tracks:
			if track.part is not BalancePart:
				moment.poses[track] = motion._root_pose * track.part.pose_at(track.rest, seconds, _stage)
	var solid := 0
	for i in field.pieces.size():
		if not ShadowField._has_body(field.pieces[i]):
			moment.shapes.append(null)
			continue
		var track: InstallationMotion.Track = motion._owners.get(i) if motion != null else null
		if _balance_of[i] >= 0:
			moment.shapes.append(null)
		elif before != null and track == null and not _turning:
			moment.shapes.append(before.shapes[i])
		else:
			var points := field._vertices[solid] if track == null else moment.poses[track] * track.local_vertices[i]
			moment.shapes.append(Shape.new(LevelDesign.project_vertices(points, turn, offset)))
			if track != null and track.part.turns():
				moment.frames[i] = LevelDesign.project_frame(moment.poses[track], turn, offset)
		solid += 1
	if _stage.disk_travel != 0.0 or _stage.disk_depth != 0.0:
		moment.shapes.append(Shape.new(LevelDesign.project_vertices(LevelDesign.disk_vertices(), turn, offset)))
	else:
		moment.shapes.append(Shape.new(field.base_polygon) if before == null else before.shapes[-1])
	if _stage.tide != null and _stage.tide.depth_at(seconds) > 0.0:
		moment.water = _stage.tide.surface_at(seconds)
	if _stage.wind != null:
		moment.wind = _stage.wind.drift(seconds)
	return moment

func _offset(seconds: float) -> Vector3:
	return level.field.course_offset_at(seconds)

func _goals_at(seconds: float, moment: Moment) -> PackedVector2Array:
	var session := level.session
	var turn := Basis(Vector3.UP, moment.angle)
	if session.goal == CourseStage.Goal.BEAM:
		return PackedVector2Array([_stage.beam_position(seconds)])
	var points := session.targets.duplicate()
	var stride := 2 if session.goal == CourseStage.Goal.EGGS else 1
	for i in mini(_stage.star_travel.size(), _stage.stars.size()):
		points[i * stride] = _stage.star_position(i, seconds)
	if motion != null:
		for seat in motion.seats:
			var track := seat.track
			var place := motion.seat_point(seat) if track == null or not moment.poses.has(track) else moment.poses[track] * seat.place
			var shadow := LevelDesign.project_world_point(LevelDesign.RIG_CENTER + _offset(seconds) + turn * place * LevelDesign.MODEL_SCALE)
			if seat.number != 0:
				if seat.number > 0 and (seat.number - 1) * stride < points.size():
					points[(seat.number - 1) * stride] = shadow
				continue
			if session.goal == CourseStage.Goal.EGGS:
				for i in range(1, points.size(), 2):
					points[i] = shadow
	if session.ordered:
		return PackedVector2Array([points[session.step]])
	var left := PackedVector2Array()
	for i in points.size():
		if not session.collected[i]:
			left.append(points[i])
	return left

func _ground() -> int:
	return level.field.pieces.size()

func _support_index() -> int:
	var body := level.player.support
	return level.field._piece_indices.get(body.get_instance_id(), _ground()) if is_instance_valid(body) else _ground()

## A balance stands where the weight has moved it.
func _shape(index: int, at: int, shares: PackedFloat32Array) -> Shape:
	var number := _balance_of[index]
	if number < 0:
		return _moment(at).shapes[index]
	var track := _balances[number]
	var share := roundi(shares[number * 2] * 25.0)
	var moves := _turning or track.part.swing_degrees != 0.0
	var key := Vector3i(index, at if moves else 0, share)
	if not _poses.has(key):
		var pose := motion._root_pose * (track.part as BalancePart).pose_for(track.rest, share / 25.0, _from + at * STEP)
		_poses[key] = Shape.new(LevelDesign.project_vertices(pose * track.local_vertices[index], Basis(Vector3.UP, _angle(at)), _offset(_from + at * STEP)))
	return _poses[key]

func _settle(shares: PackedFloat32Array, piece: int, feet: Vector2, at: int) -> void:
	var loaded := _balance_of[piece]
	for number in _balances.size():
		var track := _balances[number]
		var balance := track.part as BalancePart
		var wanted := balance.rest_share
		if number == loaded:
			var pose := motion._root_pose * balance.pose_for(track.rest, shares[number * 2], _from + at * STEP)
			wanted = balance.pressed_share(LevelDesign.project_frame(pose, Basis(Vector3.UP, _angle(at)), _offset(_from + at * STEP)).affine_inverse() * feet)
		elif loaded >= 0 and motion._partners.get(track) == _balances[loaded]:
			wanted = -1.0
		var rate := 4.0 / balance.softness
		shares[number * 2 + 1] += ((wanted - shares[number * 2]) * rate * rate - 2.0 * rate * shares[number * 2 + 1]) * STEP
		shares[number * 2] = clampf(shares[number * 2] + shares[number * 2 + 1] * STEP, -1.0, 1.0)

## Top and bottom of a shadow between two verticals.
static func _span(hull: PackedVector2Array, left: float, right: float) -> Vector2:
	var top := INF
	var bottom := -INF
	var a := hull[-1]
	for b in hull:
		if b.x >= left and b.x <= right:
			top = minf(top, b.y)
			bottom = maxf(bottom, b.y)
		if a.x < left and b.x > left or b.x < left and a.x > left:
			var y := a.y + (b.y - a.y) * (left - a.x) / (b.x - a.x)
			top = minf(top, y)
			bottom = maxf(bottom, y)
		if a.x < right and b.x > right or b.x < right and a.x > right:
			var y := a.y + (b.y - a.y) * (right - a.x) / (b.x - a.x)
			top = minf(top, y)
			bottom = maxf(bottom, y)
		a = b
	return Vector2(top, bottom)

# --- the search

func _distance(leg: Leg) -> float:
	return 0.0 if leg.reached else _way_left(_moment(leg.at), leg.place)

## Seconds to the closest goal around the shadows. The hero rises and flies
## aside at once, so a step to a corner counts as one.
func _way_left(moment: Moment, place: Vector2) -> float:
	if moment.goals.is_empty():
		return 0.0
	var high := 170.0 if _air else 95.0
	var up := place.y - _nearest(moment.goals, place).y
	return _chart[_cell(place)] * CELL / 250.0 + maxf(0.0, up - high) / high * 0.5

func _cell(place: Vector2) -> int:
	return clampi(int(place.x / CELL), 0, COLUMNS - 1) + clampi(int(place.y / CELL), 0, ROWS - 1) * COLUMNS

## The steps from every cell to the goal, as a wave that starts there. A cell
## is a wall when a shadow always covers it, and a sky when no jump from any
## shadow below gets there.
func _draw_chart() -> void:
	var walls := PackedByteArray()
	walls.resize(COLUMNS * ROWS)
	var sky := PackedByteArray()
	sky.resize(COLUMNS * ROWS)
	sky.fill(1)
	var sources := PackedInt32Array()
	var climb := ceili(((200.0 if _air else 112.0) + HALF) / CELL)
	for view in VIEWS.size():
		var moment := _moment(VIEWS[view])
		if view < 3:
			for goal in moment.goals:
				sources.append(_cell(goal))
		for i in moment.shapes.size():
			var shape := _shape(i, VIEWS[view], _still) if moment.shapes[i] != null or _balance_of[i] >= 0 else null
			if shape == null:
				continue
			for column in range(maxi(0, int((shape.left - 11.0) / CELL)), mini(COLUMNS, int((shape.right + 11.0) / CELL) + 1)):
				var x := (column + 0.5) * CELL
				var span := _span(shape.hull, x - 11.0, x + 11.0)
				if not is_finite(span.x):
					continue
				var top := maxi(0, ceili((span.x - 11.0) / CELL - 0.5))
				for row in range(top, mini(ROWS, floori((span.y + 11.0) / CELL - 0.5) + 1)):
					var cell := column + row * COLUMNS
					if walls[cell] == view:
						walls[cell] = view + 1
				for row in range(maxi(0, top - climb), mini(ROWS, top)):
					sky[column + row * COLUMNS] = 0
	_chart.resize(walls.size())
	_chart.fill(1 << 20)
	var wave: Array[PackedInt32Array] = [PackedInt32Array()]
	for cell in sources:
		_chart[cell] = 0
		wave[0].append(cell)
	var steps := 0
	while steps < wave.size():
		for cell in wave[steps]:
			if _chart[cell] != steps:
				continue
			var column := cell % COLUMNS
			for down: int in [-COLUMNS, 0, COLUMNS]:
				for side: int in [-1, 0, 1]:
					var next := cell + down + side
					if column + side < 0 or column + side >= COLUMNS or next < 0 or next >= walls.size():
						continue
					var cost := steps + 1
					if walls[next] == VIEWS.size():
						cost = steps + WALL_COST
					elif sky[next] == 1 and down >= 0:
						# From there the hero would have to rise. Falling is free.
						cost = steps + SKY_COST
					if cost < _chart[next]:
						_chart[next] = cost
						while wave.size() <= cost:
							wave.append(PackedInt32Array())
						wave[cost].append(next)
		steps += 1

func _push(leg: Leg) -> void:
	var slot := int((leg.cost + _distance(leg) * EAGER) / 0.05)
	while _open.size() <= slot:
		_open.append([])
	_open[slot].append(leg)

func _pop() -> Leg:
	for slot in _open:
		if not slot.is_empty():
			return slot.pop_back()
	return null

func _expand(leg: Leg) -> void:
	for way: int in [0, 1, -1]:
		var next := _walk(leg, way, STRIDE if way != 0 else WAIT)
		if next == null:
			continue
		if next.falls or next.thrown > 0.0:
			_leave(next)
		elif level.session.goal == CourseStage.Goal.BEAM or not next.reached:
			next.reached = next.reached or leg.reached
			_push(next)
		else:
			_push(next)
	_leave(leg)

## Every jump from this place that lands somewhere.
func _leave(leg: Leg) -> void:
	var ahead := mini(leg.at + 14, HORIZON - 1)
	if leg.at >= HORIZON - 12:
		return
	var power := 195.0 if _air else 108.0
	if leg.thrown > 0.0:
		power += maxf(0.0, leg.thrown * leg.thrown - JUMP * JUMP) / 3800.0
	var width := 330.0 if _air else 185.0
	var moment := _moment(ahead)
	var feet := leg.place.y + HALF
	var aims: Array[Leg] = []
	for i in moment.shapes.size():
		var shape := _shape(i, ahead, leg.shares) if moment.shapes[i] != null or _balance_of[i] >= 0 else null
		if shape == null or shape.right - shape.left < 14.0 or shape.top > moment.water - 1.0:
			continue
		var gap := maxf(0.0, maxf(shape.left - leg.place.x, leg.place.x - shape.right))
		if feet - shape.bottom > power or gap > width:
			continue
		var wide := shape.right - shape.left
		var parts: Array[float] = [0.5]
		if wide > 260.0:
			parts = [0.05, 0.3, 0.5, 0.7, 0.95]
		elif wide > 80.0:
			parts = [0.1, 0.5, 0.9]
		for part in parts:
			var x := _spot(shape, part)
			if absf(x - leg.place.x) < 24.0 and i == leg.piece or absf(x - leg.place.x) > width:
				continue
			var top := _span(shape.hull, x - 4.0, x + 4.0).x
			if feet - top <= power:
				aims.append(_jump_to(leg, i, part, false))
				aims[-1].cost = _way_left(moment, Vector2(x, top - HALF)) + absf(x - leg.place.x) / SPEED
	aims.sort_custom(func(a: Leg, b: Leg) -> bool: return a.cost < b.cost)
	aims = aims.slice(0, CHOICE)
	if not leg.reached and not moment.goals.is_empty():
		var goal := _nearest(moment.goals, leg.place)
		if absf(goal.x - leg.place.x) < width and leg.place.y - goal.y < power + _reach:
			aims.append(_jump_to(leg, _below(moment, leg, goal), 0.5, true))
			if aims[-1].aim != leg.piece:
				aims.append(_jump_to(leg, leg.piece, 0.5, true))
	for aim in aims:
		for second in _seconds_for(aim, moment):
			var there := _fly(aim, second)
			if there == null:
				continue
			# Nobody steps off an edge over water and trusts the jump in the air.
			var sure := _stage.tide == null or second < 0 or not leg.falls and _fly(aim, second + HESITATION) != null
			if not sure:
				there.checked = true
				there.cost += _risk()
			if sure and not leg.reached and _arrives(there) and _forgives(there):
				# A safe jump that touches the goal is good enough.
				if _answer == null or there.cost < _answer.cost:
					_answer = there
			else:
				_push(there)
			if sure and not leg.falls:
				break

func _risk() -> float:
	return RISK if _stage.tide == null else RISK_OVER_WATER

func _jump_to(leg: Leg, aim: int, part: float, through: bool) -> Leg:
	var flight := Leg.new()
	flight.before = leg
	flight.start = leg.at
	flight.flight = true
	flight.aim = aim
	flight.part = part
	flight.through = through
	return flight

func _seconds_for(flight: Leg, moment: Moment) -> Array[int]:
	if not _air:
		return [-1]
	if flight.before.falls:
		return [-1, 1, 6]
	var from := flight.before.place
	var to := _nearest(moment.goals, from) if flight.through else Vector2(aim_of(flight, flight.start + 14, false), _shape(flight.aim, flight.start, flight.before.shares).top - HALF)
	if from.y - to.y < 100.0 and absf(to.x - from.x) < 150.0:
		return [-1, 11]
	return SECONDS

func _below(moment: Moment, leg: Leg, goal: Vector2) -> int:
	var best := leg.piece
	var best_top := INF
	for i in moment.shapes.size():
		var shape := _shape(i, mini(leg.at + 14, HORIZON - 1), leg.shares) if moment.shapes[i] != null or _balance_of[i] >= 0 else null
		if shape == null or goal.x < shape.left - 20.0 or goal.x > shape.right + 20.0 or shape.top > moment.water - 1.0:
			continue
		var top := _span(shape.hull, goal.x - HALF, goal.x + HALF).x
		if top > goal.y and top < best_top:
			best_top = top
			best = i
	return best

## The same jump with a late thumb.
func _forgives(leg: Leg) -> bool:
	if leg.before.falls or leg.before.thrown > 0.0:
		return true
	var late := _walk(leg.before, leg.before.way if leg.before.before != null else 0, HESITATION)
	if late == null or late.falls or late.thrown > 0.0:
		return false
	return _fly(_jump_to(late, leg.aim, leg.part, leg.through), leg.second) != null

func _stays_dry(leg: Leg) -> bool:
	if _stage.tide == null:
		return true
	var at := mini(leg.at + DRY_MOMENTS, HORIZON - 1)
	return _shape(leg.piece, at, leg.shares).top < _moment(at).water and leg.place.y + HALF < _moment(leg.at).water + 5.0

func _touches(place: Vector2, at: int) -> bool:
	for goal in _moment(at).goals:
		if place.distance_to(goal) < _reach * 0.88:
			return true
	return false

# --- the hero

## So many moments on the floor. The leg falls when the floor ends.
func _walk(from: Leg, way: int, moments: int) -> Leg:
	var leg := Leg.new()
	leg.before = from
	leg.start = from.at
	leg.way = way
	leg.piece = from.piece
	leg.place = from.place
	leg.pace = from.pace
	leg.lift = from.lift
	leg.shares = from.shares.duplicate()
	leg.at = from.at
	for n in moments:
		var at := leg.at + 1
		if at >= HORIZON:
			return null
		var feet := leg.place.y + HALF
		var carried := leg.place.x + _carried(leg.piece, at, leg.place, leg.shares)
		if not _balances.is_empty():
			_settle(leg.shares, leg.piece, Vector2(leg.place.x, feet), at)
		var last := leg.pace
		leg.pace = move_toward(leg.pace, way * SPEED if way != 0 else _drift(leg, carried, at), PUSH)
		var x := carried + (last + leg.pace) * 0.5 * STEP
		if leg.piece == _ground() and (way < 0 and x < FLOOR.x or way > 0 and x > FLOOR.y):
			return null
		var support := _span(_shape(leg.piece, at, leg.shares).hull, x - HALF, x + HALF)
		if is_finite(support.x) and way != 0 and _blocked(leg, x, support.x, at):
			x = carried
			leg.pace = 0.0
			support = _span(_shape(leg.piece, at, leg.shares).hull, x - HALF, x + HALF)
		leg.at = at
		if not is_finite(support.x) or support.x > feet + 40.0:
			var other := _floor_at(leg, x, feet, at)
			if other < 0:
				if way == 0 and absf(leg.pace) < 20.0:
					return null
				leg.place = Vector2(x, leg.place.y)
				leg.falls = true
				return leg
			leg.piece = other
			support = _span(_shape(other, at, leg.shares).hull, x - HALF, x + HALF)
		else:
			var other := _floor_at(leg, x, support.x, at)
			if other >= 0:
				leg.piece = other
				support = _span(_shape(other, at, leg.shares).hull, x - HALF, x + HALF)
		var lift := (feet - support.x) / STEP if way == 0 else 0.0
		leg.place = Vector2(x, support.x - HALF)
		if support.x > _moment(at).water + 4.0 or _blocked(leg, x, support.x, at):
			return null
		if leg.lift > SquarePlayer.THROW_SPEED and lift < leg.lift * 0.4:
			leg.thrown = minf(leg.lift, SquarePlayer.THROW_LIMIT)
			return leg
		leg.lift = lift
		leg.reached = leg.reached or _touches(leg.place, at)
	leg.cost = from.cost + (leg.at - from.at) * STEP + (0.01 if way != 0 else 0.0)
	return leg

## Without a key the hero slips off a steep place, and off an edge that is not
## under its centre.
func _drift(leg: Leg, x: float, at: int) -> float:
	if leg.piece == _ground():
		return 0.0
	var hull := _shape(leg.piece, at, leg.shares).hull
	var left := _span(hull, x - HALF, x).x
	var right := _span(hull, x, x + HALF).x
	var under := _span(hull, x - 1.0, x + 1.0).x
	if is_finite(under) and under - minf(left, right) < SLIP:
		return 0.0
	return SquarePlayer.TIP_SPEED if left < right else -SquarePlayer.TIP_SPEED

## The way that the support takes the feet along in one moment.
func _carried(piece: int, at: int, place: Vector2, shares: PackedFloat32Array) -> float:
	if piece == _ground():
		return 0.0
	var shift := 0.0
	var belt: float = level.field.pieces[piece].belt
	if belt != 0.0:
		shift = level.field._belt_shift(level.field.pieces[piece]) * STEP * Engine.physics_ticks_per_second
	var now := _moment(at)
	if now.frames.has(piece):
		var feet := place + Vector2(0.0, HALF)
		return shift + (now.frames[piece] * (_moment(at - 1).frames[piece].affine_inverse() * feet)).x - feet.x
	var before := _shape(piece, at - 1, shares)
	var after := _shape(piece, at, shares)
	return shift + (after.left + after.right - before.left - before.right) * 0.5

## Another shadow of the same height goes on where this one ends.
func _floor_at(leg: Leg, x: float, feet: float, at: int) -> int:
	var shapes := _moment(at).shapes
	for i in shapes.size():
		if i == leg.piece or shapes[i] == null and _balance_of[i] < 0:
			continue
		var shape := _shape(i, at, leg.shares)
		if x + HALF <= shape.left or x - HALF >= shape.right or shape.top > feet + 9.0 or shape.bottom < feet - 4.0:
			continue
		var top := _span(shape.hull, x - HALF, x + HALF).x
		if top >= feet - 4.0 and top <= feet + (9.0 if feet == leg.place.y + HALF else -0.5):
			return i
	return -1

func _blocked(leg: Leg, x: float, feet: float, at: int) -> bool:
	var shapes := _moment(at).shapes
	for i in shapes.size():
		if i == leg.piece or shapes[i] == null and _balance_of[i] < 0:
			continue
		var shape := _shape(i, at, leg.shares)
		if x + 13.0 <= shape.left or x - 13.0 >= shape.right or shape.top >= feet - 5.0 or shape.bottom <= feet - 27.0:
			continue
		var span := _span(shape.hull, x - 13.0, x + 13.0)
		if span.x < feet - 5.0 and span.y > feet - 27.0:
			return true
	return false

## Play the jump. Null when it ends in the water or nowhere.
func _fly(flight: Leg, second: int) -> Leg:
	var from := flight.before
	var leg := _jump_to(from, flight.aim, flight.part, flight.through)
	leg.second = second
	leg.shares = from.shares
	leg.reached = from.reached
	arcs += 1
	var place := from.place
	var speed := Vector2(from.pace, 0.0 if from.falls else -(from.thrown if from.thrown > 0.0 else JUMP))
	var near := _near(leg)
	var reach := _reach * 0.88
	var target := 0.0
	var at := from.at
	for n in 80:
		at += 1
		if at >= HORIZON:
			return null
		var now := _moment(at)
		if n == second:
			speed.y = -JUMP
		if n % 3 == 0:
			target = aim_of(leg, at + 3, leg.reached)
		var axis := steer(target - place.x, speed.x - now.wind)
		var pace := move_toward(speed.x, axis * SPEED + now.wind, PUSH)
		var to := place + Vector2((speed.x + pace) * 0.5, speed.y + PULL * 0.25) * STEP
		speed = Vector2(pace, speed.y + PULL)
		for i in near:
			var shape := now.shapes[i]
			if shape == null:
				shape = _shape(i, at, leg.shares)
			if to.x + HALF <= shape.left or to.x - HALF >= shape.right or to.y + HALF <= shape.top or to.y - HALF >= shape.bottom:
				continue
			var span := _span(shape.hull, to.x - HALF, to.x + HALF)
			if to.y + HALF <= span.x or to.y - HALF >= span.y:
				continue
			var before := _shape(i, at - 1, leg.shares)
			var fall := shape.bottom - before.bottom
			if fall > BLOW and place.y - HALF >= span.y - fall - 4.0:
				return null
			if speed.y > 0.0 and place.y + HALF <= span.x + 6.0 + maxf(0.0, before.top - shape.top):
				leg.pace = speed.x - now.wind
				return _landed(leg, at, i, shape, Vector2(to.x, span.x - HALF))
			if speed.y < PULL and place.y - HALF >= span.y - 8.0 - maxf(0.0, shape.bottom - before.bottom):
				to.y = span.y + HALF
				speed.y = 0.0
				continue
			to.x = place.x + (shape.left + shape.right - before.left - before.right) * 0.5
			speed.x = 0.0
		place = to
		if place.y + HALF > now.water - SPRAY or place.y > 640.0 or place.x < 8.0 or place.x > 532.0:
			return null
		if leg.reached:
			continue
		for goal in now.goals:
			if absf(goal.x - place.x) < reach and place.distance_to(goal) < reach:
				leg.reached = true
				if _last_goal:
					leg.at = at
					leg.piece = from.piece
					leg.place = place
					leg.cost = from.cost + (at - from.at) * STEP
					return leg
	return null

## Null when the hero cannot stay there.
func _landed(leg: Leg, at: int, piece: int, shape: Shape, place: Vector2) -> Leg:
	if place.x < shape.left - 1.0 or place.x > shape.right + 1.0 or place.y + HALF > _moment(at).water + 3.0 or _slope(shape.hull, place.x) > STEEP:
		return null
	leg.at = at
	leg.piece = piece
	leg.place = place
	leg.reached = leg.reached or _touches(place, at)
	leg.cost = leg.before.cost + (at - leg.start) * STEP + 0.1 + (0.25 if minf(place.x - shape.left, shape.right - place.x) < 9.0 else 0.0)
	return leg

func _slope(hull: PackedVector2Array, x: float) -> float:
	var left := _span(hull, x - 9.0, x - 5.0).x
	var right := _span(hull, x + 5.0, x + 9.0).x
	return absf(left - right) / 14.0 if is_finite(left) and is_finite(right) else 0.0

## The shadows that can meet the hero on this way.
func _near(leg: Leg) -> PackedInt32Array:
	var from := leg.before.place.x
	var to := aim_of(leg, leg.start + 14, true)
	var goal := aim_of(leg, leg.start + 14, false)
	var left := minf(from, minf(to, goal)) - 45.0
	var right := maxf(from, maxf(to, goal)) + 45.0
	var near := PackedInt32Array()
	var shapes := _moment(leg.start).shapes
	for i in shapes.size():
		if shapes[i] == null and _balance_of[i] < 0:
			continue
		for ahead: int in [0, 12, 24]:
			var shape := _shape(i, mini(leg.start + ahead, HORIZON - 1), leg.shares)
			if shape.right > left and shape.left < right:
				near.append(i)
				break
	return near
