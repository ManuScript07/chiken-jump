class_name CubeContactMarks
extends Node2D

enum Kind { TAKEOFF, AIR_JUMP, LANDING }
const DURATION := 0.22

var kind := Kind.TAKEOFF
var strength := 1.0
var age := 0.0

func _ready() -> void:
	top_level = true
	clear()

func clear() -> void:
	hide()
	set_process(false)

func play(origin: Vector2, angle: float, event: Kind, intensity: float) -> void:
	global_transform = Transform2D(angle, origin)
	kind = event
	strength = intensity
	age = 0.0
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if age >= DURATION:
		clear()
	else:
		queue_redraw()

func _draw() -> void:
	var t := age / DURATION
	var tint := Color("5dbda3") if kind != Kind.LANDING else Color("cda47c")
	tint.a = 1.0 - t * t
	for side: int in [-1, 1]:
		var outward := Vector2(side, 0)
		if kind == Kind.LANDING:
			var offset := 12.0 + strength * 24.0 * t
			var speck := outward * offset + Vector2.UP * sin(t * PI) * (5.0 + side * 2.0) * strength
			draw_circle(speck, (1.7 + strength) * (1.0 - t * 0.55), tint, true, -1.0, true)
		else:
			var ray := Vector2(side, 0.9 if kind == Kind.AIR_JUMP else -0.15).normalized()
			var start := ray * (6.0 + 13.0 * t)
			draw_line(start, start + ray * 7.0 * (1.0 - t), tint, 2.5, true)
