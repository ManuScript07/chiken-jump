class_name CourseTrail
extends Node2D

const DURATION := 0.39
const STYLE := GameArt.PALETTE
var star := _star_points()
var index := -1
var source := -1
var phase := 1.0
var badges: Array[bool] = []
var motion: Tween
var window := 1
var _offset := 0.0
var _step := STYLE.trail_step
var _overscan := 1

func open(courses: Array[CourseCard], results: CourseProgress) -> void:
	clear()
	badges.clear()
	for course in courses:
		badges.append(results.best_ms(course) > 0)

func select(selected: int) -> void:
	reset_motion()
	source = index if index >= 0 and abs(index - selected) == 1 else selected
	index = selected
	show()
	_set_phase(0.0)
	motion = create_tween()
	motion.tween_method(_set_phase, 0.0, 1.0, DURATION)

func reset_motion() -> void:
	if motion:
		motion.kill()
	_set_phase(1.0)

func clear() -> void:
	reset_motion()
	index = -1
	hide()

func layout(clip: Control, center: Vector2, width: float, unit: float) -> void:
	var available := width / unit
	var padding := STYLE.trail_drop + 7.0
	var half := maxi(0, floori((available * 0.5 - padding) / STYLE.trail_step))
	window = 2 * half + 1
	# Keep complete sockets inside the safe area. Let the connecting line
	# and the next incoming socket travel all the way to the display edges.
	_step = available / window if badges.size() > window and window > 1 else STYLE.trail_step
	var screen_width := get_viewport_rect().size.x
	var extra := maxf(center.x, screen_width - center.x) - width * 0.5
	_overscan = 1 + ceili(maxf(0.0, extra) / (unit * _step))
	clip.size = Vector2(screen_width, padding * 2.0 * unit)
	clip.position = Vector2(0, center.y - clip.size.y * 0.5)
	position = center - clip.position
	scale = Vector2.ONE * unit
	_set_phase(phase)

func _center(i: int) -> float:
	var last := badges.size() - 1
	if badges.size() <= window:
		return last * 0.5
	var half := (window - 1) / 2
	return clampi(i, half, last - half)

func _set_phase(value: float) -> void:
	phase = value
	_offset = lerpf(_center(source), _center(index), smoothstep(0.0, 0.9, phase))
	queue_redraw()

func _point(i: int) -> Vector2:
	return Vector2((i - _offset) * _step, 0.0)

# This is a fixed, upright inset, independent of the rotating pickup atlas.
# Centre the silhouette by its optical bounds and leave a band of clear space.
static func _star_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var ray := Vector2.from_angle(-PI * 0.5 + PI * i / 5.0)
		var radius := STYLE.trail_star if i % 2 == 0 else STYLE.trail_star * 0.54
		points.append(ray * radius + Vector2.DOWN * STYLE.trail_star * 0.0955)
	return points

func _draw() -> void:
	if index < 0:
		return
	var first := maxi(0, floori(_offset) - window / 2 - _overscan)
	var end := mini(badges.size(), ceili(_offset) + window / 2 + _overscan + 1)
	if badges.size() > 1:
		draw_line(_point(first), _point(end - 1), STYLE.trail_line, 4.0, true)
	for i in range(first, end):
		var p := _point(i)
		draw_circle(p + Vector2.DOWN * 2.4, STYLE.trail_socket + 1.4, STYLE.trail_rim, true, -1, true)
		draw_circle(p, STYLE.trail_socket, GameArt.PALETTE.text, true, -1, true)
	_draw_drop(_point(source), _point(index))
	for i in range(first, end):
		if badges[i]:
			_draw_medal(_point(i))

func _draw_medal(center: Vector2) -> void:
	# The inset stays dark when the selector crosses the socket.
	draw_circle(center, STYLE.trail_star + 2.0, STYLE.medal_base, true, -1, true)
	draw_set_transform(center + Vector2.DOWN * 1.0)
	draw_colored_polygon(star, STYLE.medal_edge)
	draw_set_transform(center)
	draw_colored_polygon(star, STYLE.medal_gold)
	draw_polyline(star.slice(9) + star.slice(0, 2), STYLE.medal_glint, 1.3, true)
	draw_set_transform(Vector2.ZERO)

func _draw_drop(start: Vector2, end: Vector2) -> void:
	# The leading edge leaves first. The tail catches up just before landing.
	var lead := smoothstep(0.0, 0.53, phase)
	var tail := smoothstep(0.34, 0.89, phase)
	var a := start.lerp(end, tail)
	var b := start.lerp(end, lead)
	var stretch := absf(b.x - a.x)
	var bounce := sin(PI * smoothstep(0.7, 1.0, phase))
	var radius := STYLE.trail_drop - 0.18 * stretch + 1.5 * bounce
	if source == index:
		radius = lerpf(8.0, STYLE.trail_drop, smoothstep(0.0, 0.65, phase)) + 1.3 * sin(PI * phase)
	var face := GameArt.PALETTE.accent
	if stretch < 0.6:
		draw_circle(b + Vector2.DOWN * 3, radius + 1.5, STYLE.trail_rim, true, -1, true)
		draw_circle(b, radius, face, true, -1, true)
		return
	# Two round ends joined by a soft waist. Only tessellate while in flight.
	var shape := PackedVector2Array()
	var left := minf(a.x, b.x)
	var right := maxf(a.x, b.x)
	for side: int in [-1, 1]:
		var origin := left if side < 0 else right
		var destination := right if side < 0 else left
		for j in 17:
			var angle := PI * j / 16.0
			shape.append(Vector2(origin + side * radius * sin(angle), -side * radius * cos(angle)))
		for j in range(1, 12):
			var t := j / 12.0
			var waist := 0.12 * stretch * pow(sin(PI * t), 2)
			shape.append(Vector2(lerpf(origin, destination, t), side * (radius - waist)))
	shape.append(shape[0])
	draw_set_transform(Vector2.DOWN * 3)
	draw_colored_polygon(shape, STYLE.trail_rim)
	draw_polyline(shape, STYLE.trail_rim, 3.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(shape, face)
	draw_polyline(shape, face, 1.0, true)
