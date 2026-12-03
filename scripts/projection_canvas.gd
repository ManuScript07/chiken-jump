class_name ProjectionCanvas
extends Node2D

const STAR_RADIUS := 17.0
const APPEAR_TIME := 0.30
const APPEAR_STAGGER := 0.033
const ROTATION_TIME := 2.45
const PICKUP_TIME := 0.40

var session: RunSession
var timeline: TimedLayoutPlayback
var pickups: Array[Dictionary] = []
var wave_age := 0.0
var star_clock := 0.0
var visual_wave := -1

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func add_pickup(_index: int, point: Vector2) -> void:
	pickups.append({"point": point, "age": 0.0})
	queue_redraw()

func clear_effects() -> void:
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
	else:
		for i in session.targets.size():
			if session.collected[i]:
				continue
			var progress := clampf((wave_age - float(i) * APPEAR_STAGGER) / APPEAR_TIME, 0.0, 1.0)
			var phase := star_clock * TAU / ROTATION_TIME + float(i) * 0.76
			var position_on_wall := session.targets[i] + Vector2(0.0, cos(phase) * 1.6 - 3.0 * (1.0 - progress))
			_draw_star(position_on_wall, progress, phase, session.star_opacity(i))
	for pickup in pickups:
		_draw_pickup(pickup.point, pickup.age)

func _draw_star(point: Vector2, progress: float, phase: float, opacity: float) -> void:
	var size := lerpf(0.66, 1.0, ease(progress, 0.32)) + 0.12 * sin(PI * progress)
	GameArt.draw_star(self, point, STAR_RADIUS * size, sin(phase), lerpf(0.72, 1.0, progress) * opacity)
