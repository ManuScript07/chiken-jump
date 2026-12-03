class_name BombBurst
extends Node2D

signal finished

const DURATION := 0.44
const RAY_COUNT := 8
const SMOKE_COLOR := Color("655268")

var age := 0.0

func _ready() -> void:
	clear()

func play(at: Vector2, factor: float) -> void:
	position = at
	scale = Vector2.ONE * factor
	age = 0.0
	show()
	set_process(true)
	queue_redraw()

func clear() -> void:
	hide()
	set_process(false)

func _process(delta: float) -> void:
	age += delta
	if age >= DURATION:
		clear()
		finished.emit()
		return
	queue_redraw()

func _draw() -> void:
	var progress := age / DURATION
	var expansion := ease(progress, 0.4)
	var fade := (1.0 - progress) ** 2
	var accent := GameArt.PALETTE.accent
	var hot := GameArt.PALETTE.meter_highlight
	for i in 5:
		var direction := Vector2.from_angle(float(i) * TAU / 5.0 + 0.24)
		var smoke := direction * lerpf(8.0, 29.0, expansion) + Vector2.UP * (12.0 * progress)
		draw_circle(smoke, lerpf(9.0, 22.0, expansion), Color(SMOKE_COLOR, 0.7 * fade), true, -1.0, true)
	draw_arc(Vector2.ZERO, lerpf(15.0, 61.0, expansion), 0.0, TAU, 44, Color(accent, fade), 1.0 + 3.0 * fade, true)
	for i in RAY_COUNT:
		var ray := Vector2.from_angle(float(i) * TAU / RAY_COUNT + 0.23)
		var reach := 31.0 + 13.0 * float(i % 3)
		var spark := ray * lerpf(13.0, reach, expansion)
		draw_line(spark, spark + ray * (12.0 * fade), Color(hot.lerp(accent, progress), fade), 2.0 + 2.5 * fade, true)
	var flash := 1.0 - smoothstep(0.0, 0.28, progress)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, 15.0 + 14.0 * expansion, Color(accent, flash * 0.85), true, -1.0, true)
		draw_circle(Vector2.ZERO, 9.0 + 9.0 * expansion, Color(hot, flash), true, -1.0, true)
