class_name GoalView
extends Node2D
## Eggs and the nest, lanterns, the moving light. Stars stay in ProjectionCanvas.

const EGG := preload("res://assets/goals/egg.svg")
const NEST := preload("res://assets/goals/nest.svg")
const LANTERN := preload("res://assets/goals/lantern.svg")
const LANTERN_LIT := preload("res://assets/goals/lantern_lit.svg")
const EGG_SIZE := Vector2(25, 30)
const NEST_SIZE := Vector2(80, 37.6)
const LANTERN_SIZE := Vector2(36, 54)
const APPEAR_TIME := 0.32
const LIGHT := Color("fff0a8")
const GLOW_REACH := Vector2(30, 66)

var stage: CourseStage
var session: RunSession
var _age := 0.0
var _clock := 0.0
## Grows for a moment when something arrives.
var _cheer := 0.0
var _seen_step := 0

func _ready() -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(stage != null and visible)

func open(value: CourseStage, run: RunSession) -> void:
	stage = value
	session = run
	_age = 0.0
	_cheer = 0.0
	_seen_step = 0
	visible = stage != null and stage.goal != CourseStage.Goal.STARS
	set_process(visible)
	queue_redraw()

func _process(delta: float) -> void:
	_age += delta
	_clock = fposmod(_clock + delta, 60.0)
	_cheer = move_toward(_cheer, 0.0, delta * 3.2)
	if _seen_step != session.step:
		_seen_step = session.step
		_cheer = 1.0
	queue_redraw()

func _draw() -> void:
	if stage == null or session.state != RunSession.State.RUNNING:
		return
	match stage.goal:
		CourseStage.Goal.EGGS: _draw_eggs()
		CourseStage.Goal.LANTERNS: _draw_lanterns()
		CourseStage.Goal.BEAM: _draw_beam()

func _appear(order: int) -> float:
	return ease(clampf((_age - order * 0.05) / APPEAR_TIME, 0.0, 1.0), 0.32)

func _place(texture: Texture2D, center: Vector2, size: Vector2, opacity := 1.0, turn := 0.0) -> void:
	draw_set_transform(center, turn)
	draw_texture_rect(texture, Rect2(-size * 0.5, size), false, Color(1, 1, 1, opacity))
	draw_set_transform(Vector2.ZERO)

func _draw_eggs() -> void:
	var delivered := session.step / 2
	var spot := stage.nest
	if session.carrying:
		_draw_pointer(spot + Vector2(0, -38.0 - 5.0 * absf(sin(_clock * 5.0))))
	for i in delivered:
		var lift := 7.0 * sin(PI * _cheer) if i == delivered - 1 else 0.0
		var slot := Vector2((i - (delivered - 1) * 0.5) * 15.0, -13.0 - lift)
		_place(EGG, spot + slot, EGG_SIZE * 0.86, 1.0, slot.x * 0.012)
	_place(NEST, spot, NEST_SIZE * _appear(0) * (1.0 + 0.09 * sin(PI * _cheer)))
	for i in range(delivered, stage.stars.size()):
		if i == delivered and session.carrying:
			continue
		var next := i == delivered
		var bob := Vector2(0, 2.0 * cos(_clock * 3.0 + i))
		var size := EGG_SIZE * (1.0 if next else 0.7) * _appear(i + 1)
		_place(EGG, session.targets[i * 2] + bob, size, 1.0 if next else 0.72, 0.09 * sin(_clock * 4.0 + i) if next else 0.0)

func _draw_pointer(tip: Vector2) -> void:
	var arrow := PackedVector2Array([tip + Vector2(-9, -10), tip + Vector2(9, -10), tip])
	var ring := arrow.duplicate()
	ring.append(arrow[0])
	draw_polyline(ring, GameArt.PALETTE.letter_outline, 5.0, true)
	draw_colored_polygon(arrow, GameArt.PALETTE.accent)

func _draw_lanterns() -> void:
	for i in stage.stars.size():
		var point := session.targets[i] if i < session.targets.size() else stage.stars[i]
		if i < session.step:
			_glow(point, 46.0 + 20.0 * (_cheer if i == session.step - 1 else 0.0), 0.95)
			_place(LANTERN_LIT, point, LANTERN_SIZE)
		elif i == session.step:
			# The light around the lantern is its clock.
			var left := session.time_ratio()
			var radius := lerpf(GLOW_REACH.x, GLOW_REACH.y, left)
			_glow(point, radius, 0.42)
			var edge := LIGHT.lerp(GameArt.PALETTE.danger, 1.0 - smoothstep(0.15, 0.4, left))
			draw_arc(point, radius, 0.0, TAU, 48, GameArt.PALETTE.letter_outline, 7.0, true)
			draw_arc(point, radius, 0.0, TAU, 48, edge, 4.0, true)
			_place(LANTERN, point, LANTERN_SIZE * _appear(0) * 1.08, 1.0, 0.10 * sin(_clock * 3.4))
		elif i == session.step + 1:
			_place(LANTERN, point, LANTERN_SIZE * 0.72 * _appear(1), 0.62)

func _glow(point: Vector2, radius: float, strength: float) -> void:
	for ring in 3:
		draw_circle(point, radius * (1.0 - ring * 0.26), Color(LIGHT, strength * 0.42), true, -1.0, true)

func _draw_beam() -> void:
	var point := session.targets[0]
	var radius := CourseStage.BEAM_RADIUS * _appear(0)
	_glow(point, radius + 4.0 * _cheer, 0.9)
	draw_arc(point, radius, 0.0, TAU, 56, GameArt.PALETTE.letter_outline, 7.6, true)
	draw_arc(point, radius, 0.0, TAU, 56, LIGHT, 4.2, true)
	if session.beam_charge > 0.01:
		draw_arc(point, radius, -PI * 0.5, TAU * session.beam_charge - PI * 0.5, 56, GameArt.PALETTE.accent, 5.4, true)
	GameArt.draw_star(self, point, 11.0 + 5.0 * session.beam_charge, sin(_clock * 2.5), 0.35 + 0.65 * session.beam_charge)
