class_name ProjectionCanvas
extends Node2D

const STAR_RADIUS := 17.0
const APPEAR_TIME := 0.30
const APPEAR_STAGGER := 0.033
const ROTATION_TIME := 2.45
const PICKUP_TIME := 0.40

var session: RunSession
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
	var ring := Color(1.0, 0.78, 0.37, fade * 0.8)
	draw_arc(point, lerpf(11.0, 30.0, spread), 0.0, TAU, 24, ring, 1.6, true)
	for i in 7:
		var ray := Vector2.from_angle(float(i) * TAU / 7.0 + 0.25)
		var spark := point + ray * lerpf(9.0, 35.0 - float(i % 2) * 9.0, spread)
		var length := 5.0 * fade
		var color := Color(1.0, 0.90, 0.58, fade) if i % 2 == 0 else ring
		draw_line(spark - ray * length, spark + ray * length, color, 2.3 * fade + 0.7, true)
	if progress < 0.78:
		var star_alpha := 1.0 - smoothstep(0.14, 0.78, progress)
		var center := point + Vector2(0.0, -24.0 * spread)
		GameArt.draw_star(self, center, STAR_RADIUS * lerpf(1.26, 0.55, progress), sin(progress * TAU), star_alpha)

func _draw() -> void:
	if session == null:
		return
	for i in session.targets.size():
		if session.collected[i]:
			continue
		var progress := clampf((wave_age - float(i) * APPEAR_STAGGER) / APPEAR_TIME, 0.0, 1.0)
		var size := lerpf(0.66, 1.0, ease(progress, 0.32)) + 0.12 * sin(PI * progress)
		var phase := star_clock * TAU / ROTATION_TIME + float(i) * 0.76
		var position_on_wall := session.targets[i] + Vector2(0.0, cos(phase) * 1.6 - 3.0 * (1.0 - progress))
		GameArt.draw_star(self, position_on_wall, STAR_RADIUS * size, sin(phase), lerpf(0.72, 1.0, progress))
	for pickup in pickups:
		_draw_pickup(pickup.point, pickup.age)
