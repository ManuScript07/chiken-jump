class_name CubeContactMarks
extends Node2D
## Marks that the hero leaves when it jumps and lands. Several can play at once.

enum Kind { TAKEOFF, AIR_JUMP, LANDING }
const DURATION := 0.22
const LANDING_TIMES := {
	WardrobeItem.Landing.SPECKS: 0.34, WardrobeItem.Landing.WAVE: 0.5, WardrobeItem.Landing.CONFETTI: 1.0,
	WardrobeItem.Landing.FEET: 0.85, WardrobeItem.Landing.SPLASH: 0.7, WardrobeItem.Landing.FLOWERS: 1.05,
}
const LIMIT := 5
const CONFETTI := [Color("ff5a6e"), Color("ffc93c"), Color("45b4ff"), Color("58d68a"), Color("c48aff"), Color("fff4e2")]
const PETALS := [Color("ff6f91"), Color("ffd23f"), Color("a77bff"), Color("ff9f45"), Color("5ac8fa")]

class Mark:
	var place: Transform2D
	var kind: Kind
	var strength: float
	var age := 0.0
	var time: float
	var item: WardrobeItem
	var id: int

var landing_item: WardrobeItem
var marks: Array[Mark] = []
var _count := 0

func _ready() -> void:
	top_level = true
	clear()

func clear() -> void:
	marks.clear()
	hide()
	set_process(false)

## Another item can replace the worn one, for example to greet a purchase.
func play(origin: Vector2, angle: float, event: Kind, intensity: float, size := Vector2.ONE, item := landing_item) -> void:
	var mark := Mark.new()
	mark.place = Transform2D(angle, size, 0.0, origin)
	mark.kind = event
	mark.strength = intensity
	mark.item = item
	mark.time = LANDING_TIMES[_style(item)] if event == Kind.LANDING else DURATION
	_count += 1
	mark.id = _count
	marks.append(mark)
	if marks.size() > LIMIT:
		marks.pop_front()
	show()
	set_process(true)
	queue_redraw()

static func _style(item: WardrobeItem) -> WardrobeItem.Landing:
	return item.style as WardrobeItem.Landing if item != null else WardrobeItem.Landing.SPECKS

func _process(delta: float) -> void:
	for mark in marks:
		mark.age += delta
	marks.assign(marks.filter(func(mark: Mark) -> bool: return mark.age < mark.time))
	if marks.is_empty():
		clear()
	else:
		queue_redraw()

func _draw() -> void:
	for mark in marks:
		var t := mark.age / mark.time
		if mark.kind != Kind.LANDING:
			_draw_push(mark, t)
			continue
		match _style(mark.item):
			WardrobeItem.Landing.WAVE: _draw_wave(mark, t)
			WardrobeItem.Landing.CONFETTI: _draw_confetti(mark, t)
			WardrobeItem.Landing.FEET: _draw_feet(mark, t)
			WardrobeItem.Landing.SPLASH: _draw_splash(mark, t)
			WardrobeItem.Landing.FLOWERS: _draw_flowers(mark, t)
			_: _draw_dust(mark, t)
	draw_set_transform(Vector2.ZERO)

func _at(mark: Mark, place := Vector2.ZERO, turn := 0.0, growth := Vector2.ONE) -> void:
	draw_set_transform_matrix(mark.place * Transform2D(turn, growth, 0.0, place))

static func _chance(mark: Mark, i: int, purpose: int) -> float:
	return fposmod(sin((mark.id * 31 + i) * 12.9898 + purpose * 78.233) * 43758.5453, 1.0)

func _draw_push(mark: Mark, t: float) -> void:
	_at(mark)
	var tint := Color("5dbda3")
	tint.a = 1.0 - t * t
	for side: int in [-1, 1]:
		var ray := Vector2(side, 0.9 if mark.kind == Kind.AIR_JUMP else -0.15).normalized()
		var start := ray * (6.0 + 13.0 * t)
		draw_line(start, start + ray * 7.0 * (1.0 - t), tint, 2.5, true)

## Small puffs that roll away along the support.
func _draw_dust(mark: Mark, t: float) -> void:
	_at(mark)
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var reach := (12.0 + (7.0 + 5.0 * (i / 2)) * ease(t, 0.4) * 1.5) * lerpf(0.7, 1.0, mark.strength)
		var puff := Vector2(side * reach, -2.0 - (3.0 + 2.5 * (i / 2)) * t)
		var radius := lerpf(2.6, 4.4, _chance(mark, i, 1)) * mark.strength * (1.0 - t * t)
		if radius > 0.2:
			draw_circle(puff, radius, Color("d9b48b"), true, -1.0, true)

## A dome of light opens from the hero, and the support answers with a flash.
func _draw_wave(mark: Mark, t: float) -> void:
	_at(mark)
	for ring in 3:
		var phase := clampf(t * 1.55 - ring * 0.27, 0.0, 1.0)
		if phase <= 0.0 or phase >= 1.0:
			continue
		var out := 1.0 - (1.0 - phase) * (1.0 - phase)
		var radius := 14.0 + (54.0 - ring * 8.0) * lerpf(0.6, 1.0, mark.strength) * out
		var tint: Color = (mark.item.tint.lightened(0.5) if ring == 0 else mark.item.tint)
		var arc := PackedVector2Array()
		for i in 25:
			var angle := PI + PI * i / 24.0
			arc.append(Vector2(cos(angle), sin(angle) * 0.52) * radius)
		draw_polyline(arc, Color(tint, (1.0 - phase) * (1.0 - ring * 0.2)), 6.0 * (1.0 - phase) + 0.8, true)
	var flash := maxf(0.0, 1.0 - t * 2.6)
	if flash > 0.0:
		var width := 20.0 + 46.0 * ease(1.0 - flash, 0.35)
		draw_line(Vector2(-width, -1.5), Vector2(width, -1.5), Color(1, 1, 1, flash), 3.4, true)

func _draw_confetti(mark: Mark, t: float) -> void:
	var force := lerpf(0.62, 1.0, mark.strength)
	for i in 26:
		var side := -1.0 if i % 2 == 0 else 1.0
		var speed := Vector2(side * lerpf(14.0, 82.0, _chance(mark, i, 1)), -lerpf(56.0, 142.0, _chance(mark, i, 2))) * force
		# Paper flies up fast and floats down.
		var place := Vector2(side * 9.0, -2.0) + speed * (1.0 - exp(-3.2 * t)) * 0.62 + Vector2.DOWN * 78.0 * t * t
		var flutter := cos(t * (13.0 + 9.0 * _chance(mark, i, 3)) + i * 1.9)
		_at(mark, place, i + t * 5.0, Vector2(1.0, maxf(0.2, absf(flutter))))
		var tint: Color = CONFETTI[i % CONFETTI.size()]
		tint = Color(tint.darkened(0.18) if flutter < 0.0 else tint, 1.0 - smoothstep(0.72, 1.0, t))
		if i % 5 == 0:
			draw_circle(Vector2.ZERO, 2.9, tint, true, -1.0, true)
		else:
			var paper := Vector2(3.4, 2.4) if i % 3 != 0 else Vector2(4.8, 1.4)
			draw_rect(Rect2(-paper, paper * 2.0), tint)

## Two prints of bird feet are stamped on the wall and stay for a moment.
func _draw_feet(mark: Mark, t: float) -> void:
	var pop := 1.0 + 0.45 * sin(PI * clampf(t / 0.24, 0.0, 1.0)) * (1.0 - t)
	var size := smoothstep(0.0, 0.1, t) * pop * lerpf(0.8, 1.15, mark.strength)
	var alpha := 1.0 - smoothstep(0.62, 1.0, t)
	for side: int in [-1, 1]:
		_at(mark, Vector2(side * 29.0, -13.0), side * 0.26, Vector2.ONE * maxf(size, 0.01))
		for layer in 2:
			var tint := Color(GameArt.PALETTE.letter_outline if layer == 0 else mark.item.tint, alpha)
			var width := 7.6 if layer == 0 else 4.6
			for toe: float in [-0.72, 0.0, 0.72]:
				var tip := Vector2(0, 8) + Vector2.UP.rotated(toe) * (18.0 if toe == 0.0 else 16.0)
				draw_line(Vector2(0, 8), tip, tint, width, true)
				draw_circle(tip, width * 0.5, tint, true, -1.0, true)
			draw_circle(Vector2(0, 8), width * 0.62, tint, true, -1.0, true)

## Paint: a flat blot on the support and drops that fly in arcs.
func _draw_splash(mark: Mark, t: float) -> void:
	var tint := mark.item.tint
	var alpha := 1.0 - smoothstep(0.7, 1.0, t)
	var spread := ease(minf(t * 4.0, 1.0), 0.35) * lerpf(0.7, 1.0, mark.strength)
	for i in 5:
		var x := (i - 2) * 11.5 * spread
		_at(mark, Vector2(x, -1.0), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, (11.0 - absf(i - 2.0) * 2.2) * spread + 0.1, Color(tint, alpha), true, -1.0, true)
	for i in 13:
		var side := -1.0 if i % 2 == 0 else 1.0
		var speed := Vector2(side * lerpf(12.0, 84.0, _chance(mark, i, 1)), -lerpf(48.0, 128.0, _chance(mark, i, 2))) * lerpf(0.6, 1.0, mark.strength)
		var place := Vector2(side * 7.0, -3.0) + speed * t + Vector2.DOWN * 150.0 * t * t
		if place.y > 0.0:
			continue
		var flight := speed + Vector2.DOWN * 300.0 * t
		_at(mark, place, flight.angle(), Vector2(1.35, 0.85))
		var radius := lerpf(2.2, 5.2, _chance(mark, i, 3)) * (1.0 - 0.35 * t)
		draw_circle(Vector2.ZERO, radius, Color(tint, alpha), true, -1.0, true)
		draw_circle(Vector2(-0.2, -0.35) * radius, radius * 0.34, Color(1, 1, 1, 0.75 * alpha), true, -1.0, true)

## Flowers shoot up where the hero lands and hide again.
func _draw_flowers(mark: Mark, t: float) -> void:
	for i in 5:
		var delay := absf(i - 2.0) * 0.07
		var grow := smoothstep(0.0, 0.2, t - delay) * (1.0 - smoothstep(0.78, 0.98, t))
		if grow <= 0.0:
			continue
		var bounce := grow * (1.0 + 0.22 * sin(minf((t - delay) * 14.0, PI)) * (1.0 - t))
		var height := lerpf(15.0, 29.0, _chance(mark, i, 1)) * bounce * lerpf(0.75, 1.0, mark.strength)
		var root := Vector2((i - 2) * 14.5 + 5.0 * (_chance(mark, i, 2) - 0.5), 0.0)
		var sway := (i - 2) * 0.13 + 0.06 * sin(t * 12.0 + i)
		_at(mark, root, sway)
		var green := Color("3faf5c")
		draw_line(Vector2.ZERO, Vector2(0, -height), green, 2.4, true)
		_at(mark, root + Vector2(0, -height * 0.45).rotated(sway), sway + (0.9 if i % 2 == 0 else -0.9), Vector2(0.5, 1.0) * bounce)
		draw_circle(Vector2(0, -4.0), 4.4, green, true, -1.0, true)
		_at(mark, root + Vector2(0, -height).rotated(sway), t * 1.4 + i, Vector2.ONE * bounce)
		var petal: Color = PETALS[(i + mark.id) % PETALS.size()]
		for leaf in 5:
			draw_circle(Vector2.from_angle(leaf * TAU / 5.0) * 4.3, 3.5, petal, true, -1.0, true)
		draw_circle(Vector2.ZERO, 2.7, Color("fff3c4") if i % 2 == 0 else Color("ffb22b"), true, -1.0, true)
