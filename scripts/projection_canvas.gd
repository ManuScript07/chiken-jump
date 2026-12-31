class_name ProjectionCanvas
extends Node2D

const PREVIEW_SMALL := 7.0
const PREVIEW_NEXT := 11.5
const STAR_RADIUS := 17.0
const APPEAR_TIME := 0.30
const APPEAR_STAGGER := 0.033
const ROTATION_TIME := 2.45
const PICKUP_TIME := 0.40

var session: RunSession
var timeline: TimedLayoutPlayback
var incoming: Array[WallBomb] = []
var impacts: Array[BombBurst] = []
var preview_small := _outline(PREVIEW_SMALL)
var preview_next := _outline(PREVIEW_NEXT)
var pickups: Array[Dictionary] = []
var wave_age := 0.0
var star_clock := 0.0
var visual_wave := -1
var goals := GoalView.new()
var wind := WindView.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(wind)
	add_child(goals)

func add_pickup(_index: int, point: Vector2) -> void:
	pickups.append({"point": point, "age": 0.0})
	queue_redraw()

func show_stage(stage: CourseStage) -> void:
	goals.open(stage, session)
	wind.open(stage)

## A pause hides everything that could be read together with the menu.
func refresh() -> void:
	queue_redraw()
	goals.queue_redraw()

func play_impact(point: Vector2) -> void:
	# Misses belong to the wall. The HUD burst is reserved for a defeat
	# and would block input while the player is still dodging.
	for burst in impacts:
		if not burst.visible:
			burst.play(point, 0.65)
			return
	var burst := BombBurst.new()
	add_child(burst)
	impacts.append(burst)
	burst.play(point, 0.65)

func clear_effects() -> void:
	for burst in impacts:
		burst.clear()
	pickups.clear()
	wave_age = 0.0
	star_clock = 0.0
	visual_wave = -1
	queue_redraw()

func _process(delta: float) -> void:
	if session == null:
		return
	if visual_wave != session.wave_index:
		visual_wave = session.wave_index
		wave_age = 0.0
	wave_age = minf(wave_age + delta, APPEAR_TIME + session.targets.size() * APPEAR_STAGGER)
	star_clock = fposmod(star_clock + delta, ROTATION_TIME)
	for i in range(pickups.size() - 1, -1, -1):
		pickups[i].age += delta
		if pickups[i].age >= PICKUP_TIME:
			pickups.remove_at(i)
	queue_redraw()

func _draw_pickup(point: Vector2, age: float) -> void:
	var progress := age / PICKUP_TIME
	var fade := 1.0 - progress
	var spread := 1.0 - fade * fade
	for angle: float in [-2.65, -1.28, -0.32]:
		var ray := Vector2.from_angle(angle)
		var spark := point + ray * lerpf(7.0, 27.0, spread)
		draw_line(spark, spark + ray * 6.0 * fade, Color(1.0, 0.79, 0.30, fade), 1.0 + 2.0 * fade, true)

func _draw() -> void:
	if session == null or session.state != RunSession.State.RUNNING:
		return
	if timeline != null:
		for star in timeline.stars:
			var progress := minf(1.0, star.age / APPEAR_TIME)
			var phase := star.age * TAU / ROTATION_TIME + float(star.id) * 0.76
			_draw_star(star.position, progress, phase, star.opacity())
	elif session.goal == CourseStage.Goal.STARS:
		for i in session.targets.size():
			if session.collected[i]:
				continue
			var progress := clampf((wave_age - float(i) * APPEAR_STAGGER) / APPEAR_TIME, 0.0, 1.0)
			var phase := star_clock * TAU / ROTATION_TIME + float(i) * 0.76
			var position_on_wall := session.shown_target(i) + Vector2(0.0, cos(phase) * 1.6 - 3.0 * (1.0 - progress))
			if session.ordered and i != session.step:
				if i <= session.step + 2:
					_draw_preview(position_on_wall, i == session.step + 1)
				continue
			var cooldown := session.star_cooldown(i)
			if cooldown >= 0.0:
				_draw_ring(position_on_wall, 21.0, cooldown)
			_draw_star(position_on_wall, progress, phase, session.star_opacity(i))
	for pickup in pickups:
		_draw_pickup(pickup.point, pickup.age)
	for bomb in incoming:
		if bomb.drop_speed > 0.0:
			_draw_drop(bomb)

func _draw_drop(bomb: WallBomb) -> void:
	var colors := GameArt.PALETTE
	var landing := Vector2(bomb.impact_point.x, LevelDesign.WALL_ORIGIN.y - 3.0)
	var direction := bomb.anchor_point.direction_to(bomb.impact_point)
	var across := Vector2(direction.y, -direction.x)
	var progress := clampf(bomb.age / bomb.drop_delay, 0.0, 1.0)
	# Brackets contract around the locked landing lane. Keep the route
	# between the warning and the ground clear for the player and stars.
	var width := lerpf(30.0, WallBomb.RADIUS, progress)
	for side: float in [-1.0, 1.0]:
		var end := landing + Vector2.RIGHT * width * side
		var start := end - Vector2.RIGHT * 10.0 * side
		draw_line(start, end, colors.letter_outline, 6.0, true)
		draw_line(start, end, colors.danger, 3.5, true)
	if bomb.age >= bomb.drop_delay:
		var length := minf(48.0, bomb.wall_point.y - bomb.anchor_point.y)
		for i in 3:
			var tail := bomb.wall_point + across * ((i - 1) * 7.0) - direction * 8.0
			var reach := length if i == 1 else length * 0.68
			draw_line(tail, tail - direction * reach, Color(colors.danger, 0.85), 3.0, true)
		return
	var pulse := sin(TAU * bomb.age / bomb.drop_delay * 3.0)
	var point := bomb.anchor_point + direction * (35.0 + 3.0 * pulse)
	for i in 2:
		var chevron := PackedVector2Array([point - across * 9.0, point + direction * 6.0, point + across * 9.0])
		draw_polyline(chevron, colors.letter_outline, 7.0, true)
		draw_polyline(chevron, colors.danger, 4.0, true)
		point += direction * 12.0

func _draw_ring(point: Vector2, radius: float, progress: float) -> void:
	draw_arc(point, radius, 0, TAU, 40, Color("362d59cb"), 4.0, true)
	draw_arc(point, radius, -PI / 2, TAU * progress - PI / 2, 40, Color("f7f4ff"), 2.2, true)

static func _outline(radius: float) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i in 11:
		var ray := Vector2.from_angle(PI * (float(i) / 5.0 - 0.5))
		shape.append(ray * radius * (1.0 if i % 2 == 0 else 0.53))
	return shape

func _draw_preview(point: Vector2, next: bool) -> void:
	var shape := preview_next if next else preview_small
	draw_set_transform(point)
	draw_polyline(shape, Color("784130"), 3.6, true)
	draw_polyline(shape, Color("ffda81") if next else Color("fff3dc"), 1.8, true)
	draw_set_transform(Vector2.ZERO)

func _draw_star(point: Vector2, progress: float, phase: float, opacity: float) -> void:
	var size := lerpf(0.66, 1.0, ease(progress, 0.32)) + 0.12 * sin(PI * progress)
	GameArt.draw_star(self, point, STAR_RADIUS * size, sin(phase), lerpf(0.72, 1.0, progress) * opacity)
