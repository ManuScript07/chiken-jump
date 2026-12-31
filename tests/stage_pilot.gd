class_name StagePilot
extends RefCounted
## Plays a stage with the ordinary controls. On a course the planner looks a few
## seconds ahead. Bombs cannot be foreseen, so there the pilot picks one jump at
## a time: where to leave the ground and where to land. Without a seed it reacts
## at once. With a seed it plays like a person: it looks again only a few times
## a second and presses the jump late.

## Height of a jump and of two jumps, with a margin.
const SINGLE := 105.0
const DOUBLE := 190.0
const SPEED := 205.0
const GRAVITY := 1890.0
const JUMP := 685.0
const HALF := 15.0
const STEP := 9.0
const COLUMNS := 55
## Extra room around a bomb.
const CARE := 9.0
## A press is seen so many seconds ahead.
const FORESIGHT := 1.0
const TIGHT := 38.0
## Ticks to try before another star gets a chance.
const PERSISTENCE := 360
## Looks before the pilot walks away to find another way.
const CURIOSITY := 60
## Looks that a lost way up stays in mind.
const MEMORY := 600
## The cost of a place that has the goal under its floor.
const ROOF := 260.0
## The cost of a step down to a floor that does not lead to the goal.
const DETOUR := 180.0
## Seconds. Such a tide drives the hero up instead of cutting the way at once.
const SLOW_RISE := 5.0
## Over the water nobody aims at the very edge.
const EDGE_CARE := 14.0
## Pixels. A thumb does not land the hero where the eye wants it.
const CLUMSY := 8.0

var level: ChickenLevel
var frame := -1
var landing := Vector2.ZERO
var takeoff := 0.0
var _dice: RandomNumberGenerator
var _axis := 0
var _next_look := 0
var _jump_at := -1
var _stage: CourseStage
var _elapsed := 0.0
var _columns: Array[PackedVector2Array] = []
var _threats: Array[Rect2] = []
var _drops: Array[Rect2] = []
var _left_edge := 24.0
var _right_edge := 516.0
var _perch := -1
var _part := 0.0
var _hop := false
var _flying := false
var _waiting := false
var _over := 0.0
var _height := 0.0
var _patience := 0
var _step := -1
var _progress := 0
## Where a way up was open a moment ago. It pays to wait there.
var _hope := 0.0
var _hope_until := -1
var _edges: Array[Vector3] = []
var _edges_time := -1.0
var _last: Array[PackedVector2Array] = []
var _last_time := -1.0
var _open_end: Array[bool] = [false, false]
## Columns where a moving part is about to come down: the top of that part.
var _shut := PackedFloat32Array()
var _lifts: Dictionary[int, float] = {}
var _planner: StagePlanner
## What the hero does now by the plan.
var _leg: StagePlanner.Leg
var _left_at := -1
var _touched := false
var _step_before := 0
var _slip := 0.0

func _init(value: ChickenLevel, dice_seed := 0) -> void:
	level = value
	_planner = StagePlanner.new(level)
	if dice_seed != 0:
		_dice = RandomNumberGenerator.new()
		_dice.seed = dice_seed

## Call after every physics tick. Delay holds the first input back.
func play(delay := 0) -> void:
	if _stage != level.active_stage or level.session.elapsed < _elapsed:
		_stage = level.active_stage
		frame = -1
		_next_look = 0
		_jump_at = -1
		_hope_until = -1
		_step = -1
		_leg = null
		_left_at = -1
	frame += 1
	_elapsed = level.session.elapsed
	var session := level.session
	if frame < delay or session.state != RunSession.State.RUNNING:
		return
	if _stage != null and _stage.bombs == null and not session.awaiting_wave:
		_follow()
		return
	_measure()
	var player := level.player
	if session.awaiting_wave:
		if level.arcade != null:
			_rest()
			_press()
		return
	if player.is_on_floor() and _flying:
		# The plan has ended with the landing. Look again before the next jump.
		_hop = false
		if _dice == null:
			_next_look = frame
	_flying = not player.is_on_floor()
	if frame >= _next_look:
		_next_look = frame + (_dice.randi_range(5, 11) if _dice != null else 3)
		_look(_next_target())
	_press()
	var wanted := false
	if player.is_on_floor():
		wanted = _hop and absf(player.position.x - takeoff) < 12.0
		wanted = wanted or (player.is_on_wall() and _axis != 0 and not _waiting and not _covered(player.position.x, player.bounds().end.y, player.bounds().end.y - 90.0))
	elif player.air_jump_available:
		var goal_height := landing.y
		if absf(landing.x - player.position.x) > 14.0 and not _free_way(player.position.x, landing.x, player.bounds().end.y):
			goal_height = minf(goal_height, _over)
		var speed := player.velocity.y
		var left := (sqrt(speed * speed + 2.0 * GRAVITY * maxf(0.0, landing.y - player.position.y)) - speed) / GRAVITY
		wanted = speed >= -70.0 and (goal_height < player.position.y - 14.0 or absf(landing.x - player.position.x) - 14.0 > 230.0 * left)
	if _dice == null:
		if wanted:
			player.request_jump()
		return
	if wanted and _jump_at < frame - 18:
		_jump_at = frame + _dice.randi_range(1, 9)
	if frame == _jump_at:
		player.request_jump()

## Do what the plan says and look again after every landing.
func _follow() -> void:
	var player := level.player
	var grounded := player.is_on_floor()
	if level.session.step != _step_before:
		_step_before = level.session.step
		_touched = true
	if _leg != null and _leg.flight and grounded and _left_at >= 0 and frame > _left_at + 3:
		_leg = null
	var now := _planner.age() / StagePlanner.STEP + 0.01
	while _leg != null and not _leg.flight and now >= _leg.at:
		_take(StagePlanner.following(_leg))
	if _leg != null and not _leg.flight and _off_course(now):
		_leg = null
	if _leg == null and grounded and frame >= _next_look:
		_next_look = frame + (_dice.randi_range(5, 11) if _dice != null else 4)
		_take(_planner.plan())
		now = 0.01
	_axis = 0
	if _leg != null and not _leg.flight:
		_axis = _leg.way
	elif _leg != null:
		_fly(now, grounded)
	_hold()

func _take(leg: StagePlanner.Leg) -> void:
	_leg = leg
	_left_at = -1
	_touched = false
	if leg != null and leg.flight:
		_jump_at = -1
		_slip = _dice.randfn(0.0, CLUMSY) if _dice != null else 0.0

func _off_course(now: float) -> bool:
	var share := clampf((now - _leg.start) / maxf(1.0, _leg.at - _leg.start), 0.0, 1.0)
	var place := _leg.before.place.lerp(_leg.place, share)
	return absf(place.x - level.player.position.x) > 18.0 or absf(place.y - level.player.position.y) > 26.0

func _fly(now: float, grounded: bool) -> void:
	var player := level.player
	var from := _leg.before
	if _left_at < 0:
		if from.falls or from.thrown > 0.0:
			_axis = from.way
			if not grounded:
				_left_at = frame
			elif now > _leg.start + 8:
				_leg = null
			return
		_axis = from.way
		if _jump_at < 0 and now >= _leg.start:
			_jump_at = frame + (_dice.randi_range(1, 9) if _dice != null else 0)
		if _jump_at < 0 or frame < _jump_at:
			return
		player.request_jump()
		_left_at = frame
		_jump_at = frame + _leg.second * 2 + (_dice.randi_range(0, 7) if _dice != null else 0) if _leg.second > 0 else -1
	if from.falls or from.thrown > 0.0:
		_jump_at = _left_at + _leg.second * 2 if _leg.second > 0 else -1
	if _jump_at > _left_at and frame >= _jump_at and not grounded:
		_jump_at = -1
		player.request_jump()
	_axis = StagePlanner.steer(_planner.aim_of(_leg, int(now) + 3, _touched) + _slip - player.position.x, player.velocity.x - player.wind)

func _press() -> void:
	# Everybody sees the end of the floor.
	var x := level.player.position.x
	if level.player.is_on_floor() and (x < _left_edge and _axis < 0 or x > _right_edge - 6.0 and _axis > 0):
		_axis = 0
	_hold()

func _hold() -> void:
	level.hud.touch_actions.erase(21)
	if _axis != 0:
		level.hud.touch_actions[21] = "right" if _axis > 0 else "left"

## The arcade goes on between two waves. Stay on the floor and look around.
func _rest() -> void:
	var here := level.player.position
	_scan()
	_hop = false
	_jump_at = -1
	if not _dodge(here):
		_steer(clampf(here.x, _left_edge + 60.0, _right_edge - 60.0))
		_brake(here, level.player.velocity)

## The next one in order, or the closest one when any will do. After a while
## without success it insists on one star after another.
func _next_target() -> Vector2:
	var session := level.session
	var left: Array[Vector2] = []
	for i in session.targets.size():
		if not session.collected[i]:
			left.append(session.targets[i])
	if session.step != _step:
		_step = session.step
		_progress = frame
	if session.ordered:
		return left[0]
	var tries := (frame - _progress) / PERSISTENCE
	if tries > 0:
		return left[(tries - 1) % left.size()]
	var best := left[0]
	for point in left:
		if _effort(point) < _effort(best):
			best = point
	return best

func _effort(point: Vector2) -> float:
	var way := point - level.player.position
	return absf(way.x) + absf(way.y) * 1.5

func _look(target: Vector2) -> void:
	var player := level.player
	var here := player.position
	_scan()
	if _dodge(here):
		return
	if player.is_on_floor() and _shut_at(here.x, here.y):
		_escape(here)
		return
	var dry := _dry_line(target)
	if level.session.goal == CourseStage.Goal.BEAM and here.distance_to(target) < CourseStage.BEAM_RADIUS * 0.55:
		landing = here
		_axis = 0
		return
	if player.is_on_floor():
		_plan(target, dry)
		if _hop and _shut_at(landing.x, landing.y):
			# Let the press go up first.
			_hop = false
			_axis = 0
			return
		_steer(takeoff if absf(here.x - takeoff) > 9.0 else (here.x if _hop else landing.x))
		if _axis != 0 and (_shut_at(here.x + 30.0 * _axis, here.y) or _shut_at(here.x + 55.0 * _axis, here.y)):
			_axis = 0
		return
	if (not is_finite(dry) or (target.y < dry - 20.0 and _dry_near(target.x, dry))) and here.y - target.y < 60.0 and absf(target.x - here.x) < 70.0 and not _covered(target.x, target.y - HALF, here.y):
		landing = target
		_perch = -1
	elif _perch >= 0:
		var spot := _spot(_perch, _part, 0.2)
		landing = spot if spot.is_finite() else landing
	if _shut_at(landing.x, landing.y) and here.y > landing.y - 60.0:
		_escape(here)
		return
	# Rise beside the shadow and move over it once the feet are above.
	var side := signf(landing.x - here.x)
	_steer(here.x if _solid(here.x + side * 14.0, here.y) else landing.x)
	_brake(here, player.velocity)

## Do not fly into a bomb or past the end of the floor.
func _brake(here: Vector2, speed: Vector2) -> void:
	for ahead: float in [0.08, 0.16, 0.24]:
		var point := here + speed * ahead + Vector2(0.0, 0.5 * GRAVITY * ahead * ahead)
		var side := signf(speed.x) if absf(speed.x) > 20.0 else float(_axis)
		if (point.x < _left_edge and side < 0.0) or (point.x > _right_edge and side > 0.0) or _hit(_threats, point):
			_axis = -signi(roundi(side))
			return

## Leave the way of a falling bomb by the shorter free side.
func _dodge(here: Vector2) -> bool:
	if not _hit(_drops, here):
		return false
	for n in range(1, 24):
		for side: float in [1.0, -1.0]:
			var x := here.x + n * STEP * side
			if x < _left_edge or x > _right_edge or _hit(_drops, Vector2(x, here.y)):
				continue
			if not _shadowed(here.x + side * 14.0, here.y):
				landing = Vector2(x, here.y)
				_hop = false
				_axis = signi(roundi(side))
				return true
	return false

func _steer(x: float) -> void:
	var way := x - level.player.position.x
	_axis = signi(roundi(way)) if absf(way) > 7.0 else 0

## With a finite dry line the water is coming: stay above it.
func _plan(goal: Vector2, dry: float) -> void:
	var player := level.player
	var here := player.position.x
	var feet := player.bounds().end.y
	var power := DOUBLE if player.allow_air_jump else SINGLE
	var danger := is_finite(dry)
	var paths: Array[PackedVector2Array] = [_walk(here, feet, 1.0), _walk(here, feet, -1.0)]
	landing = goal
	takeoff = goal.x
	_perch = -1
	_hop = false
	_waiting = false
	if danger and feet - _lift_below() < dry and (goal.y > dry - 20.0 or not _dry_near(goal.x, dry)):
		_wait(paths, here)
		return
	var close := not danger or (goal.y < dry - 20.0 and _dry_near(goal.x, dry))
	for path in paths:
		for step in path:
			if close and absf(step.x - goal.x) < 12.0 and absf(step.y - HALF - goal.y) < 24.0:
				return
	var buried := _buried(goal)
	var spot := _takeoff(paths, goal, power) if close and not buried else INF
	if is_finite(spot):
		takeoff = spot
		_hop = true
		_patience = 0
		return
	# The raft under the feet will carry the hero up to the goal.
	var lift := _lift_below()
	if lift > 10.0 and goal.y < feet - HALF - power and goal.y > feet - HALF - lift - power and absf(goal.x - here) < 150.0:
		_wait(paths, goal.x)
		return
	var best := INF
	var over := 0.0
	for i in level.field.polygons.size():
		if level.field.polygons[i].is_empty():
			continue
		for part: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			if danger and part != 0.5 and absf(part - 0.5) * _width(i) > _width(i) * 0.5 - EDGE_CARE:
				continue
			var point := _spot(i, part, 0.5)
			var top := point.y + HALF
			if not is_finite(top) or _shut_at(point.x, point.y) or _solid(point.x, point.y) or _covered(point.x, top, top - 34.0) or _walkable(paths, point.x, top):
				continue
			var from := _takeoff(paths, point, power)
			if not is_finite(from):
				continue
			var left := maxf(0.0, top - _lifts.get(i, 0.0) - goal.y - power)
			var cost := absf(from - here) + absf(point.x - from) + absf(point.x - goal.x) * 0.9 + left * 3.0 + maxf(0.0, goal.y - top) * 0.3
			cost -= 30.0 if signf(from - here) == _axis and _axis != 0 else 0.0
			# The roof of a goal leads to it only from above.
			if goal.y > top + 10.0 and (buried or _covered(goal.x, goal.y - HALF, top)):
				if feet > top + 10.0:
					continue
				cost += ROOF
			if danger:
				cost = absf(from - here) + absf(point.x - from) + (0.0 if top - _lifts.get(i, 0.0) < dry else 500.0)
			if cost < best:
				best = cost
				landing = point
				takeoff = from
				_perch = i
				_part = part
				_hop = true
				over = _over
	# A hollow between two walls has no edge to step off. Jump over the wall.
	var ground := LevelDesign.WALL_ORIGIN.y
	if goal.y > feet + 20.0 and not danger and not (_open_end[0] or _open_end[1]):
		for n in range(0, COLUMNS, 4):
			var point := Vector2(24.0 + n * STEP, ground - HALF)
			if _solid(point.x, point.y) or _shut_at(point.x, point.y) or _covered(point.x, ground, feet):
				continue
			var from := _takeoff(paths, point, power)
			if not is_finite(from):
				continue
			var cost := absf(from - here) + absf(point.x - from) + absf(point.x - goal.x) * 0.9
			if cost < best:
				best = cost
				landing = point
				takeoff = from
				_perch = -1
				_hop = true
				over = _over
	# Stepping off the shadow is a way too: to a goal below, or from a dead end.
	for i in 2:
		var side := 1.0 - i * 2.0
		if not _open_end[i]:
			continue
		var edge: float = paths[i][-1].x + 20.0 * side
		var below := _floor_below(edge + 12.0 * side, feet)
		if danger and below > minf(dry, feet + 90.0):
			continue
		var closer := absf(edge - goal.x) < absf(here - goal.x) or absf(edge - goal.x) < 90.0
		if not (closer and goal.y > feet - 20.0) and _patience < 60:
			continue
		var cost := absf(edge - here) + absf(edge - goal.x) * 0.9 + 25.0
		if goal.y > ground - 40.0 and not buried and not _free_way(edge, goal.x, ground):
			cost += DETOUR
		cost -= 30.0 if side == _axis else 0.0
		if cost < best:
			best = cost
			landing = Vector2(edge + 12.0 * side if danger else edge, below - HALF)
			takeoff = landing.x
			_perch = -1
			_hop = false
	_over = over
	if best < INF:
		_patience = 0
		if _hop:
			_hope = takeoff
			_hope_until = frame + MEMORY
		return
	_patience += 1
	# After a long wait look for a way at one end of the floor and at the other.
	var tour := _patience / CURIOSITY
	if tour > 0:
		_wait(paths, _left_edge if tour % 2 == 0 else _right_edge)
	else:
		_wait(paths, _hope if frame < _hope_until and _patience > 8 else goal.x)

## Nothing leads on from here yet. Wait in the open, close to the goal.
func _wait(paths: Array[PackedVector2Array], x: float) -> void:
	var here := level.player.position.x
	var best := INF
	takeoff = here
	_waiting = true
	for i in 2:
		for n in paths[i].size():
			var step := paths[i][n]
			var cost := absf(step.x - x) + absf(step.x - here) * 0.2 + (300.0 if _covered(step.x, step.y, step.y - 110.0) or _shut_at(step.x, step.y) else 0.0)
			# Shadows move: keep away from the edge.
			for side in 2:
				if _open_end[side] and absf(paths[side][-1].x - step.x) < 27.0:
					cost += 60.0
			if cost < best:
				best = cost
				takeoff = step.x
	landing = Vector2(takeoff, level.player.position.y)

func _width(index: int) -> float:
	return maxf(0.0, LevelDesign.polygon_bounds(level.field.polygons[index]).size.x - 2.0 * HALF)

func _walkable(paths: Array[PackedVector2Array], x: float, top: float) -> bool:
	for path in paths:
		for step in path:
			if absf(step.x - x) <= STEP * 0.5 + 0.1 and absf(step.y - top) < 9.0:
				return true
	return false

## A place on top of a shadow, moved the way the shadow moves.
func _spot(index: int, part: float, ahead: float) -> Vector2:
	var hull := level.field.polygons[index]
	if hull.is_empty():
		return landing
	var box := LevelDesign.polygon_bounds(hull)
	var speed := Vector3.ZERO
	if index < _edges.size() and _edges[index] != Vector3.ZERO:
		speed = (Vector3(box.position.x, box.end.x, box.position.y) - _edges[index]) / maxf(level.field.motion_time - _edges_time, 0.02)
	var left := box.position.x + speed.x * ahead
	var right := box.end.x + speed.y * ahead
	if right - left < 34.0:
		return Vector2(INF, INF)
	var now := lerpf(box.position.x + HALF, maxf(box.position.x + HALF, box.end.x - HALF), part)
	return Vector2(lerpf(left + HALF, right - HALF, part), _span(hull, now - 5.0, now + 5.0).x + speed.z * ahead - HALF)

## Remember where the shadows were a moment ago.
func _measure() -> void:
	var now := level.field.motion_time
	if now < _last_time:
		_last.clear()
	elif now - _last_time < 0.1:
		return
	_edges.clear()
	for hull in _last:
		var box := LevelDesign.polygon_bounds(hull) if not hull.is_empty() else Rect2()
		_edges.append(Vector3(box.position.x, box.end.x, box.position.y))
	_edges_time = _last_time
	_last = level.field.polygons.duplicate()
	_last_time = now

## The ground the hero can walk on in one direction, as points under the feet.
func _walk(from: float, feet: float, side: float) -> PackedVector2Array:
	var path := PackedVector2Array([Vector2(from, feet)])
	var index := 0 if side > 0.0 else 1
	_open_end[index] = false
	for n in range(1, 60):
		var x := from + n * STEP * side
		if (x < _left_edge and side < 0.0) or (x > _right_edge and side > 0.0):
			break
		var ground := LevelDesign.WALL_ORIGIN.y
		for span in _column(x):
			if span.x > feet - 10.0:
				ground = minf(ground, span.x)
		if _solid(x, minf(feet, ground) - HALF - 3.0):
			break
		if ground > feet + 14.0:
			_open_end[index] = true
			break
		feet = ground
		path.append(Vector2(x, feet))
	return path

## The closest place on the ground with a clear way up, across and down.
func _takeoff(paths: Array[PackedVector2Array], point: Vector2, power: float) -> float:
	for n in maxi(paths[0].size(), paths[1].size()):
		for path in paths:
			if n < path.size() and _arc(path[n], point, power):
				_over = _height
				return path[n].x
	return INF

func _arc(from: Vector2, point: Vector2, power: float) -> bool:
	var ground := from.y - HALF
	var way := absf(from.x - point.x) * SPEED / (SPEED + level.player.wind * 0.8 * signf(point.x - from.x))
	if ground - point.y > power or way > SPEED * _air_time(power, power + point.y - ground):
		return false
	var height := minf(point.y - 4.0, ground - 20.0)
	while height >= ground - power - 4.0:
		if _covered(from.x, from.y, height - HALF):
			return false
		if way <= SPEED * _air_time(ground - height, point.y - height) and way <= _reach_below(from, point) and _free_way(from.x, point.x, height + HALF) and not _covered(point.x, point.y - HALF, height - HALF):
			_height = height
			return true
		height -= 22.0
	return false

## A low roof cuts the jump short: the hero bumps its head and falls at once.
func _reach_below(from: Vector2, point: Vector2) -> float:
	var room := INF
	for x: float in [from.x, lerpf(from.x, point.x, 0.35)]:
		for span in _column(x):
			if span.y < from.y - 30.0:
				room = minf(room, from.y - 30.0 - span.y)
	if room > 115.0:
		return INF
	var up := (JUMP - sqrt(maxf(0.0, JUMP * JUMP - 2.0 * GRAVITY * room))) / GRAVITY
	return SPEED * (up + sqrt(2.0 * maxf(0.0, room + point.y + HALF - from.y) / GRAVITY))

## The first floor under this height.
func _floor_below(x: float, feet: float) -> float:
	var ground := LevelDesign.WALL_ORIGIN.y
	for span in _column(x):
		if span.x > feet - 4.0:
			ground = minf(ground, span.x)
	return ground

func _air_time(rise: float, fall: float) -> float:
	var first := minf(rise, 115.0)
	return sqrt(2.0 * first / GRAVITY) + sqrt(2.0 * maxf(0.0, rise - first) / GRAVITY) + sqrt(2.0 * maxf(0.0, fall) / GRAVITY)

## Top and bottom of a shadow between two verticals.
func _span(hull: PackedVector2Array, left: float, right: float) -> Vector2:
	var span := Vector2(INF, -INF)
	var a := hull[-1]
	for b in hull:
		for point: Vector2 in [b, _cross(a, b, left), _cross(a, b, right)]:
			if point.x >= left - 0.01 and point.x <= right + 0.01:
				span = Vector2(minf(span.x, point.y), maxf(span.y, point.y))
		a = b
	return span

func _cross(a: Vector2, b: Vector2, x: float) -> Vector2:
	return a.lerp(b, (x - a.x) / (b.x - a.x)) if (a.x - x) * (b.x - x) < 0.0 else b

## Every shadow above every place where the hero can stand. Looking it up here
## keeps the search cheap.
func _scan() -> void:
	var ground := LevelDesign.polygon_bounds(level.field.base_polygon)
	_left_edge = maxf(24.0, ground.position.x + HALF * 0.5)
	_right_edge = minf(516.0, ground.end.x - HALF * 0.5)
	_find_threats()
	_columns.clear()
	for n in COLUMNS:
		var x := 24.0 + n * STEP
		var column := PackedVector2Array()
		for i in level.field.polygons.size():
			var hull := level.field.polygons[i]
			if hull.is_empty():
				continue
			var span := _span(hull, x - HALF, x + HALF)
			if is_finite(span.x):
				column.append(span)
		_columns.append(column)
	_foresee()
	_find_floats()

## Follow the program of every part and mark where it comes down on the ground.
func _foresee() -> void:
	_shut.resize(COLUMNS)
	_shut.fill(INF)
	var motion := level.field.part_motion
	if motion == null:
		return
	var turn := Basis(Vector3.UP, level.field.angle)
	for track in motion._tracks:
		var part := track.part
		if part is BalancePart or part is FloatPart or part.travel.y == 0.0 and part.route.is_empty() and part.arm.is_zero_approx():
			continue
		var now := track.current.origin.y
		for n in range(1, 9):
			var pose := part.pose_at(track.rest, level.field.motion_time + FORESIGHT * n / 8.0, level.active_stage)
			if pose.origin.y > now - 0.05:
				continue
			for index in track.local_vertices:
				_shut_under(LevelDesign.project_vertices(motion._root_pose * pose * track.local_vertices[index], turn, level.field.offset), level.field.polygons[index])

func _shut_under(hull: PackedVector2Array, now: PackedVector2Array) -> void:
	var top := LevelDesign.polygon_bounds(now).position.y
	for i in COLUMNS:
		var x := 24.0 + i * STEP
		var span := _span(hull, x - HALF, x + HALF)
		if not is_finite(span.x):
			continue
		var own := _span(now, x - HALF, x + HALF)
		if not is_finite(own.x):
			# The part comes down from the side.
			own.x = top
		var ground := LevelDesign.WALL_ORIGIN.y
		for other in _columns[i]:
			if other.x > own.y - 4.0:
				ground = minf(ground, other.x)
		if ground - span.y < TIGHT and ground - own.y > 4.0:
			_shut[i] = minf(_shut[i], own.x)

## Under a press. On top of it is a fine place.
func _shut_at(x: float, y: float) -> bool:
	return y > _shut[clampi(roundi((x - 24.0) / STEP), 0, COLUMNS - 1)]

## Out from under a press by the shorter side.
func _escape(here: Vector2) -> void:
	_hop = false
	_waiting = false
	for n in range(1, 30):
		for side: float in [1.0, -1.0]:
			var x := here.x + n * STEP * side
			if x > _left_edge and x < _right_edge and not _shut_at(x, here.y) and _free_way(here.x, x, here.y + HALF):
				landing = Vector2(x, here.y)
				_axis = signi(roundi(side))
				return

func _find_threats() -> void:
	_threats.clear()
	_drops.clear()
	for bomb in level.bombs.active:
		var size := Vector2.ONE * (WallBomb.RADIUS + CARE) * 2.0
		if bomb.drop_speed <= 0.0:
			_threats.append(Rect2(bomb.wall_point - size * 0.5, size))
			continue
		var steps := maxi(1, ceili(bomb.wall_point.distance_to(bomb.impact_point) / 26.0))
		for n in steps + 1:
			_drops.append(Rect2(bomb.wall_point.lerp(bomb.impact_point, float(n) / steps) - size * 0.5, size))
	_threats.append_array(_drops)

func _hit(places: Array[Rect2], at: Vector2) -> bool:
	return _meets(places, Rect2(at - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0))

func _meets(places: Array[Rect2], box: Rect2) -> bool:
	for place in places:
		if place.intersects(box):
			return true
	return false

func _column(x: float) -> PackedVector2Array:
	return _columns[clampi(roundi((x - 24.0) / STEP), 0, COLUMNS - 1)]

func _covered(x: float, below: float, above: float) -> bool:
	for span in _column(x):
		if span.y < below - 4.0 and span.y > above:
			return true
	return not _threats.is_empty() and _meets(_threats, Rect2(x - HALF, above, HALF * 2.0, maxf(1.0, below - above)))

func _solid(x: float, y: float) -> bool:
	return _shadowed(x, y) or (not _threats.is_empty() and _hit(_threats, Vector2(x, y)))

## The middle of the point is inside a shadow, under a sitting hen for example.
func _buried(point: Vector2) -> bool:
	for span in _column(point.x):
		if span.x < point.y - 4.0 and span.y > point.y + 4.0:
			return true
	return false

func _shadowed(x: float, y: float) -> bool:
	for span in _column(x):
		if span.x < y + HALF - 5.0 and span.y > y - HALF + 2.0:
			return true
	return false

func _free_way(from: float, to: float, feet: float) -> bool:
	for i in range(1, ceili(absf(to - from) / STEP) + 1):
		if _solid(move_toward(from, to, i * STEP), feet - HALF):
			return false
	return true

## Rafts and crates go up with the water. Remember how far each of them still
## has to rise, in wall units.
func _find_floats() -> void:
	_lifts.clear()
	var motion := level.field.part_motion
	var tide := level.current_tide()
	if motion == null or tide == null:
		return
	for track in motion._tracks:
		if track.part is FloatPart:
			var top := track.part.pose_at(track.rest, tide.calm + tide.rise + tide.high * 0.5, level.active_stage)
			for index in track.local_vertices:
				_lifts[index] = (top.origin.y - track.current.origin.y) * LevelDesign.UNIT

func _lift_below() -> float:
	var body := level.player.support
	return _lifts.get(level.field._piece_indices.get(body.get_instance_id(), -1), 0.0) if is_instance_valid(body) else 0.0

func _dry_near(x: float, dry: float) -> bool:
	for i in level.field.polygons.size():
		var hull := level.field.polygons[i]
		if hull.is_empty():
			continue
		var box := LevelDesign.polygon_bounds(hull)
		var spot := clampf(x, box.position.x + HALF, maxf(box.position.x + HALF, box.end.x - HALF))
		if absf(spot - x) < 75.0 and _span(hull, spot - 5.0, spot + 5.0).x - _lifts.get(i, 0.0) < dry:
			return true
	return false

## The height that stays dry, when the water is up or comes before the hero can
## fetch the goal and climb back.
func _dry_line(goal: Vector2) -> float:
	var tide := level.current_tide()
	if tide == null:
		return INF
	var dry := LevelDesign.WALL_ORIGIN.y - tide.height - 6.0
	var now := level.tide_clock()
	var trip := 0.3 + absf(goal.x - level.player.position.x) / SPEED
	if goal.y > dry - 20.0:
		trip += 0.7 + (0.6 if level.session.carrying else 0.0)
	# With a raft at hand the hero has time until the water really comes.
	var margin := tide.warning if _lifts.is_empty() else 0.9
	if tide.rise > SLOW_RISE:
		# The water climbs behind the hero: fetch what is still dry on the way back.
		var depth := tide.depth_at(now + trip + 0.8)
		return LevelDesign.WALL_ORIGIN.y - depth - 6.0 if depth > 0.0 else INF
	if tide.level_at(now) <= 0.0 and fposmod(now, tide.period()) < tide.calm - margin - trip:
		return LevelDesign.WALL_ORIGIN.y - tide.low - 6.0 if tide.low > 0.0 else INF
	return dry
