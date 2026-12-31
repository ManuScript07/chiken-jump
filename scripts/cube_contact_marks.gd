class_name CubeContactMarks
extends Node2D

enum Kind { TAKEOFF, AIR_JUMP, LANDING }
const DURATION := 0.22
## Seconds of each landing style. All of them end before the next jump lands.
const LANDING_TIMES := {
	WardrobeItem.Landing.SPECKS: DURATION, WardrobeItem.Landing.WAVE: 0.30,
	WardrobeItem.Landing.CONFETTI: 0.46, WardrobeItem.Landing.FEET: 0.42,
}
const CONFETTI := [Color("ff5a6e"), Color("ffc93c"), Color("45b4ff"), Color("58d68a"), Color("c48aff"), Color("fff4e2")]

var kind := Kind.TAKEOFF
var strength := 1.0
var age := 0.0
var landing_item: WardrobeItem

func _ready() -> void:
	top_level = true
	clear()

func clear() -> void:
	hide()
	set_process(false)

func play(origin: Vector2, angle: float, event: Kind, intensity: float, size := Vector2.ONE) -> void:
	global_transform = Transform2D(angle, size, 0.0, origin)
	kind = event
	strength = intensity
	age = 0.0
	show()
	set_process(true)
	queue_redraw()

func duration() -> float:
	return LANDING_TIMES[_style()] if kind == Kind.LANDING else DURATION

func _style() -> WardrobeItem.Landing:
	return landing_item.style as WardrobeItem.Landing if landing_item != null else WardrobeItem.Landing.SPECKS

func _process(delta: float) -> void:
	age += delta
	if age >= duration():
		clear()
	else:
		queue_redraw()

func _draw() -> void:
	var t := age / duration()
	if kind == Kind.LANDING:
		match _style():
			WardrobeItem.Landing.WAVE: _draw_wave(t)
			WardrobeItem.Landing.CONFETTI: _draw_confetti(t)
			WardrobeItem.Landing.FEET: _draw_feet(t)
			_: _draw_specks(t)
		return
	var tint := Color("5dbda3")
	tint.a = 1.0 - t * t
	for side: int in [-1, 1]:
		var ray := Vector2(side, 0.9 if kind == Kind.AIR_JUMP else -0.15).normalized()
		var start := ray * (6.0 + 13.0 * t)
		draw_line(start, start + ray * 7.0 * (1.0 - t), tint, 2.5, true)

func _draw_specks(t: float) -> void:
	var tint := Color("cda47c")
	tint.a = 1.0 - t * t
	for side: int in [-1, 1]:
		var offset := 12.0 + strength * 24.0 * t
		var speck := Vector2(side, 0) * offset + Vector2.UP * sin(t * PI) * (5.0 + side * 2.0) * strength
		draw_circle(speck, (1.7 + strength) * (1.0 - t * 0.55), tint, true, -1.0, true)

## Two flat arcs run along the support and never cover its edge.
func _draw_wave(t: float) -> void:
	for ring in 2:
		var phase := clampf(t * 1.35 - ring * 0.3, 0.0, 1.0)
		if phase <= 0.0:
			continue
		var tint := Color(landing_item.tint, (1.0 - phase) * (0.95 - ring * 0.25))
		var radius := 12.0 + 26.0 * strength * (1.0 - (1.0 - phase) * (1.0 - phase))
		var arc := PackedVector2Array()
		for i in 17:
			var angle := PI + PI * i / 16.0
			arc.append(Vector2(cos(angle), sin(angle) * 0.30) * radius)
		draw_polyline(arc, tint, 2.8 * (1.0 - phase * 0.6), true)

func _draw_confetti(t: float) -> void:
	for i in 12:
		var side := -1.0 if i % 2 == 0 else 1.0
		var speed := Vector2(side * (20.0 + 5.5 * (i % 5)), -34.0 - 9.0 * (i % 4)) * lerpf(0.65, 1.0, strength)
		var place := Vector2(side * 8.0, -1.0) + speed * t + Vector2.DOWN * 62.0 * t * t
		var flutter := cos(t * 15.0 + i * 1.9)
		draw_set_transform(place, i + t * 6.0, Vector2(1.0, maxf(0.25, absf(flutter))))
		draw_rect(Rect2(-2.4, -1.6, 4.8, 3.2), Color(CONFETTI[i % CONFETTI.size()], 1.0 - t * t * t))
	draw_set_transform(Vector2.ZERO)

## Two prints of bird feet spread to the sides and fade.
func _draw_feet(t: float) -> void:
	var tint := Color(landing_item.tint, 1.0 - t * t)
	for side: int in [-1, 1]:
		var grow := smoothstep(0.0, 0.18, t)
		draw_set_transform(Vector2(side * (17.0 + 9.0 * strength * t), -5.0 - 5.0 * t), side * 0.22, Vector2.ONE * grow)
		for toe: float in [-0.62, 0.0, 0.62]:
			var tip := Vector2.UP.rotated(toe) * (7.0 if toe == 0.0 else 6.2)
			draw_line(Vector2(0, 4), Vector2(0, 4) + tip, tint, 2.4, true)
			draw_circle(Vector2(0, 4) + tip, 1.5, tint, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
