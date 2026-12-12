class_name ChapterLock
extends Node2D

## Draw once in local coordinates. Only the transform changes on input.
const ART := GameArt.PALETTE
var motion: Tween

func _ready() -> void:
	hide()

func set_locked(active: bool) -> void:
	if active == visible:
		return
	_stop_motion()
	visible = active
	if not active:
		return
	modulate.a = 0.0
	rotation = -0.15
	motion = create_tween().set_parallel()
	motion.tween_property(self, "modulate:a", 1.0, 0.12)
	motion.tween_property(self, "rotation", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func rattle() -> void:
	_stop_motion()
	motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for angle: float in [-0.16, 0.13, -0.07, 0.035, 0.0]:
		motion.tween_property(self, "rotation", angle, 0.056)

func _stop_motion() -> void:
	if motion:
		motion.kill()
	modulate.a = 1.0
	rotation = 0.0

func _draw() -> void:
	var bow := PackedVector2Array([Vector2(-24, -4)])
	for i in 33:
		bow.append(Vector2(0, -23) + Vector2.from_angle(PI + PI * i / 32.0) * 24)
	bow.append(Vector2(24, -4))
	draw_polyline(bow, ART.trail_rim, 22, true)
	draw_polyline(bow, ART.key_side, 16, true)
	draw_set_transform(Vector2.UP * 2)
	draw_polyline(bow, ART.key_face, 11, true)
	draw_set_transform(Vector2.ZERO)

	_shell(Vector2(0, 5), Vector2(49, 36), ART.trail_rim)
	_shell(Vector2(0, 5), Vector2(46, 33), ART.accent_side)
	_shell(Vector2(0, 1), Vector2(46, 33), ART.medal_edge)
	_shell(Vector2(0, -3), Vector2(46, 31), ART.medal_glint)
	_shell(Vector2(0, -1), Vector2(46, 30), ART.medal_gold)
	_keyhole(2.5, ART.medal_glint)
	_keyhole(0.0, ART.medal_base)

func _keyhole(offset: float, color: Color) -> void:
	draw_set_transform(Vector2(0, offset))
	draw_circle(Vector2(0, 3), 9, color, true, -1, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-4, 8), Vector2(4, 8), Vector2(7, 23), Vector2(-7, 23)]), color)
	draw_set_transform(Vector2.ZERO)

func _shell(offset: Vector2, half: Vector2, color: Color) -> void:
	var outline := PackedVector2Array()
	for i in 4:
		var corner := Vector2.from_angle((i + 0.5) * PI / 2.0).sign() * (half - Vector2.ONE * 12)
		for j in 9:
			outline.append(offset + Vector2(0, 11) + corner + Vector2.from_angle((i + j / 8.0) * PI / 2.0) * 12)
	draw_colored_polygon(outline, color)
	outline.append(outline[0])
	draw_polyline(outline, color, 1, true)
