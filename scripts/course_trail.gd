class_name CourseTrail
extends Node2D

# Travel in index coordinates, so a resize during the tween preserves progress.
enum Badge { NONE, CLEAR, CLEAN }

const DURATION := 0.39
const RIM := Color("602e46")
const FINISHED := Color("13af96")
var index := -1
var source := -1
var phase := 1.0
var spacing := 0.0
var badges: Array[int] = []
var motion: Tween

func select(courses: Array[RunMode], selected: int, results: CourseProgress) -> void:
	reset_motion()
	badges.clear()
	for course in courses:
		badges.append(Badge.CLEAN if results.clean(course) else (Badge.CLEAR if results.best_ms(course) > 0 else Badge.NONE))
	source = index if index >= 0 and abs(index - selected) == 1 else selected
	index = selected
	show()
	_set_phase(0.0)
	motion = create_tween()
	motion.tween_method(_set_phase, 0.0, 1.0, DURATION)

func reset_motion() -> void:
	if motion:
		motion.kill()
	phase = 1.0
	queue_redraw()

func clear() -> void:
	reset_motion()
	index = -1
	hide()

func layout(center: Vector2, width: float, unit: float) -> void:
	position = center
	scale = Vector2.ONE * unit
	spacing = minf(49.0, width * 0.82 / (unit * maxi(1, badges.size())))
	queue_redraw()

func _set_phase(value: float) -> void:
	phase = value
	queue_redraw()

func _point(i: int) -> Vector2:
	return Vector2((i - (badges.size() - 1) * 0.5) * spacing, 0.0)

func _draw() -> void:
	if index < 0:
		return
	if badges.size() > 1:
		draw_line(_point(0), _point(badges.size() - 1), Color("99546c"), 4.0, true)
	for i in badges.size():
		var p := _point(i)
		draw_circle(p + Vector2.DOWN * 3, 11.5, RIM, true, -1, true)
		draw_circle(p, 10.0, GameArt.PALETTE.text, true, -1, true)
	_draw_drop(_point(source), _point(index))
	# Completion marks stay attached to their own level, even mid-flight.
	for i in badges.size():
		if badges[i] == Badge.CLEAN:
			GameArt.draw_star(self, _point(i), 11.0, 0)
		elif badges[i] == Badge.CLEAR:
			draw_circle(_point(i), 6.0, FINISHED, true, -1, true)

func _draw_drop(start: Vector2, end: Vector2) -> void:
	# The leading edge leaves first. The tail catches up just before landing.
	var lead := smoothstep(0.0, 0.53, phase)
	var tail := smoothstep(0.34, 0.89, phase)
	var a := start.lerp(end, tail)
	var b := start.lerp(end, lead)
	var stretch := absf(b.x - a.x)
	var bounce := sin(PI * smoothstep(0.7, 1.0, phase))
	var radius := 14.0 - 0.125 * stretch + 1.5 * bounce
	if source == index:
		radius = lerpf(8.0, 14.0, smoothstep(0.0, 0.65, phase)) + 1.3 * sin(PI * phase)
	var face := GameArt.PALETTE.accent
	if stretch < 0.6:
		draw_circle(b + Vector2.DOWN * 3, radius + 1.5, RIM, true, -1, true)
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
	draw_colored_polygon(shape, RIM)
	draw_polyline(shape, RIM, 3.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(shape, face)
	draw_polyline(shape, face, 1.0, true)
