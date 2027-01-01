class_name GoalView
extends Node2D
## Eggs and the nest, light bulbs, the moving light. Stars stay in ProjectionCanvas.

const NEST := preload("res://assets/tokens/nest.png")
const SPOT := preload("res://assets/soft_spot.tres")
## The back of the nest and its front are two cells of 88 units.
const NEST_CELL := 256.0
const NEST_SIZE := 88.0
const NEST_DEPTH := 6.0
const EGG_RADIUS := 17.0
const BULB_RADIUS := 18.0
const RING := CourseStage.STAR_REACH
const EXIT_TIME := 0.16
const APPEAR_TIME := 0.32
const WAIT_SCALE := 0.66
const WAIT_OPACITY := 0.55
const LIGHT := Color("fff0a8")
const LAMP_RADIUS := 7.0
const RING_STEPS := 64

var stage: CourseStage
var session: RunSession
## Where the moving light comes from. Without a lamp there is no ray.
var lamp := Vector2.INF
var _light := ColorRect.new()
var _ink := ShaderMaterial.new()
var _age := 0.0
var _clock := 0.0
## Grows for a moment when something arrives.
var _cheer := 0.0
var _seen_step := 0
var _leaving := false

func _ready() -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ink.shader = preload("res://shaders/lamp_light.gdshader")
	_ink.set_shader_parameter("tint", LIGHT)
	_ink.set_shader_parameter("lamp_radius", LAMP_RADIUS)
	_ink.set_shader_parameter("spot_radius", CourseStage.BEAM_RADIUS)
	_light.material = _ink
	_light.show_behind_parent = true
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_light)
	set_process(stage != null and visible)

func open(value: CourseStage, run: RunSession) -> void:
	_leaving = false
	modulate.a = 1.0
	stage = value
	session = run
	lamp = Vector2.INF
	_age = 0.0
	_cheer = 0.0
	_seen_step = 0
	visible = stage != null and stage.goal != CourseStage.Goal.STARS
	set_process(visible)
	refresh()

func leave() -> void:
	_leaving = visible

func refresh() -> void:
	_light.visible = stage != null and stage.goal == CourseStage.Goal.BEAM and session.state == RunSession.State.RUNNING
	if _light.visible:
		_shine(session.shown_target(0))
	queue_redraw()

func _process(delta: float) -> void:
	if _leaving:
		modulate.a = move_toward(modulate.a, 0.0, delta / EXIT_TIME)
		if modulate.a <= 0.0:
			open(null, null)
			return
	_age += delta
	_clock = fposmod(_clock + delta, 60.0)
	_cheer = move_toward(_cheer, 0.0, delta * 3.2)
	if _seen_step != session.step:
		_seen_step = session.step
		_cheer = 1.0
		if stage.goal == CourseStage.Goal.LANTERNS:
			_age = 0.0
	refresh()

func _draw() -> void:
	if stage == null or session.state != RunSession.State.RUNNING:
		return
	match stage.goal:
		CourseStage.Goal.EGGS: _draw_eggs()
		CourseStage.Goal.LANTERNS: _draw_bulbs()
		CourseStage.Goal.BEAM: _draw_beam()

func _appear(order: int) -> float:
	return ease(clampf((_age - order * 0.05) / APPEAR_TIME, 0.0, 1.0), 0.32)

func _draw_eggs() -> void:
	var delivered := session.step / 2
	var spot := session.shown_target(1)
	if session.carrying:
		_draw_pointer(spot + Vector2(0, -40.0 - 5.0 * absf(sin(_clock * 5.0))))
	var growth := _appear(0) * (1.0 + 0.09 * sin(PI * _cheer))
	_draw_nest(spot, 0, growth)
	for i in delivered:
		var lift := 8.0 * sin(PI * _cheer) if i == delivered - 1 else 0.0
		var slot := Vector2((i - (delivered - 1) * 0.5) * minf(17.0, 46.0 / maxi(1, delivered - 1)), -8.0 - 2.0 * (i % 2) - lift)
		GameArt.draw_prize(self, CourseStage.Goal.EGGS, spot + slot, EGG_RADIUS * 0.78, i * 1.3)
	_draw_nest(spot, 1, growth)
	for i in range(delivered, stage.stars.size()):
		if i == delivered and session.carrying:
			continue
		var next := i == delivered
		var bob := Vector2(0, 2.0 * cos(_clock * 3.0 + i))
		var radius := EGG_RADIUS * (1.0 if next else 0.62) * _appear(i + 1)
		GameArt.draw_prize(self, CourseStage.Goal.EGGS, session.shown_target(i * 2) + bob, radius, _clock * 2.5 + i, session.star_opacity(i * 2) * (1.0 if next else 0.6))

func _draw_nest(spot: Vector2, layer: int, growth: float) -> void:
	var size := Vector2.ONE * NEST_SIZE * growth
	draw_texture_rect_region(NEST, Rect2(spot + Vector2(0, NEST_DEPTH) - size * 0.5, size), Rect2(0, layer * NEST_CELL, NEST_CELL, NEST_CELL))

func _draw_pointer(tip: Vector2) -> void:
	var arrow := PackedVector2Array([tip + Vector2(-9, -10), tip + Vector2(9, -10), tip])
	var ring := arrow.duplicate()
	ring.append(arrow[0])
	draw_polyline(ring, GameArt.PALETTE.letter_outline, 5.0, true)
	draw_colored_polygon(arrow, GameArt.PALETTE.accent)

func _draw_bulbs() -> void:
	var active := smoothstep(0.0, APPEAR_TIME, _age)
	var waiting := smoothstep(0.05, APPEAR_TIME, _age)
	for i in mini(session.step + 2, stage.stars.size()):
		var point := session.shown_target(i) if i < session.targets.size() else stage.stars[i]
		# A small drift inside the fixed target. The ring always marks the real hit area.
		var phase := _clock * TAU * 0.5 + i
		var bob := Vector2.UP * (2.2 * sin(phase))
		if i < session.step:
			var flare := _cheer if i == session.step - 1 else 0.0
			point += bob * flare
			_glow(point, 54.0 + 26.0 * flare, 0.85)
			GameArt.draw_token(self, GameArt.BULB, 1, point, BULB_RADIUS * (1.0 + 0.14 * sin(PI * flare)))
		elif i == session.step:
			var growth := lerpf(WAIT_SCALE if i > 0 else 0.0, 1.0, active)
			var opacity := lerpf(WAIT_OPACITY if i > 0 else 0.0, 1.0, active)
			var breath := 1.0 + active * 0.04 * cos(phase)
			_draw_fuse(point, session.time_ratio(), active)
			GameArt.draw_token(self, GameArt.BULB, 0, point + bob, BULB_RADIUS * growth * breath, session.star_opacity(i) * opacity)
		elif i == session.step + 1:
			GameArt.draw_token(self, GameArt.BULB, 0, point + bob, BULB_RADIUS * WAIT_SCALE * waiting, WAIT_OPACITY * waiting)

## The time that is left to reach the bulb closes a thin ring around it.
func _draw_fuse(point: Vector2, left: float, opacity: float) -> void:
	var tint: Color = GameArt.PALETTE.meter_fill.lerp(GameArt.PALETTE.danger, 1.0 - smoothstep(0.15, 0.4, left))
	draw_arc(point, RING, 0.0, TAU, 56, Color(GameArt.PALETTE.letter_outline, 0.55 * opacity), 6.0, true)
	if left > 0.005:
		draw_arc(point, RING, -PI * 0.5, TAU * left - PI * 0.5, 56, Color(tint, opacity), 4.0, true)

func _glow(point: Vector2, radius: float, strength: float) -> void:
	draw_texture_rect(SPOT, Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(LIGHT, strength))

## The lamp and the spot share one picture, so the ray flows into the light
## around the star without a seam.
func _shine(point: Vector2) -> void:
	var from := lamp if lamp.is_finite() else point
	var area := Rect2(from, Vector2.ZERO).grow(LAMP_RADIUS * 4.4).merge(Rect2(point, Vector2.ZERO).grow(CourseStage.BEAM_RADIUS * 1.3))
	# The picture stands on whole pixels while its light moves by parts of one.
	_light.position = area.position.floor()
	_light.size = (area.end - _light.position).ceil()
	_ink.set_shader_parameter("extent", _light.size)
	_ink.set_shader_parameter("lamp", from - _light.position)
	_ink.set_shader_parameter("spot", point - _light.position)
	_ink.set_shader_parameter("flash", _cheer)

## The border of the place that counts. It gives way where the ray comes in.
func _draw_border(point: Vector2, radius: float) -> void:
	var ring := PackedVector2Array()
	var dark := PackedColorArray()
	var bright := PackedColorArray()
	var entry := (lamp - point).angle() if lamp.is_finite() else 0.0
	var outside := lamp.is_finite() and lamp.distance_to(point) > radius
	for i in RING_STEPS + 1:
		var angle := TAU * i / RING_STEPS - PI * 0.5
		ring.append(point + Vector2.from_angle(angle) * radius)
		var weight := smoothstep(0.45, 1.3, absf(angle_difference(angle, entry))) if outside else 1.0
		dark.append(Color(GameArt.PALETTE.letter_outline, 0.5 * weight))
		bright.append(Color(1.0, 0.98, 0.86, 0.9 * weight))
	draw_polyline_colors(ring, dark, 6.0, true)
	draw_polyline_colors(ring, bright, 2.6, true)

## A soft spot of a lamp. The arc on its edge is the second that is being counted.
func _draw_beam() -> void:
	var point := session.shown_target(0)
	var radius := CourseStage.BEAM_RADIUS
	_draw_border(point, radius)
	if session.beam_charge > 0.01:
		draw_arc(point, radius, -PI * 0.5, TAU * session.beam_charge - PI * 0.5, RING_STEPS, GameArt.PALETTE.accent, 5.0, true)
	GameArt.draw_star(self, point, 11.0 + 5.0 * session.beam_charge, sin(_clock * 2.5), 0.35 + 0.65 * session.beam_charge)
