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
	for i in range(marks.size() - 1, -1, -1):
		marks[i].age += delta
		if marks[i].age >= marks[i].time:
			marks.remove_at(i)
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

## Two ripples follow the contact plane, the smaller one trailing the first.
func _draw_wave(mark: Mark, t: float) -> void:
	_at(mark)
	for ring in 2:
		var phase := (t - 0.2 * ring) / 0.8
		if phase <= 0.0 or phase >= 1.0:
			continue
		var spread := 1.0 - pow(1.0 - phase, 2.4)
		var radius := 8.0 + spread * (52.0 - 12.0 * ring) * lerpf(0.65, 1.0, mark.strength)
		var tint := mark.item.tint.lightened(0.32 if ring == 0 else 0.64)
		var alpha := (1.0 - smoothstep(0.2, 1.0, phase)) * (0.95 - 0.28 * ring)
		var arc := PackedVector2Array()
		for i in 41:
			var angle := TAU * i / 40.0
			arc.append(Vector2(cos(angle) * radius, sin(angle) * radius * 0.16 - 1.0))
		draw_polyline(arc, Color(tint, alpha), lerpf(3.2, 0.8, phase), true)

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
	var alpha := 1.0 - smoothstep(0.62, 1.0, t)
	for side: int in [-1, 1]:
		var age := t - (0.09 if (side > 0) == (mark.id % 2 == 0) else 0.0)
		if age <= 0.0:
			continue
		var pop := 1.0 + 0.32 * sin(PI * minf(age / 0.24, 1.0))
		var size := smoothstep(0.0, 0.1, age) * pop * lerpf(0.8, 1.15, mark.strength)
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
		var stretch := lerpf(1.0, 1.65, smoothstep(20.0, 130.0, flight.length()))
		_at(mark, place, flight.angle(), Vector2(stretch, 1.0 / sqrt(stretch)))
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
		var bloom := smoothstep(0.06, 0.25, t - delay)
		if bloom <= 0.0:
			continue
		_at(mark, root + Vector2(0, -height).rotated(sway), bloom * 0.65 + sway + i, Vector2.ONE * bounce * bloom)
		var petal: Color = PETALS[(i + mark.id) % PETALS.size()]
		for leaf in 5:
			draw_circle(Vector2.from_angle(leaf * TAU / 5.0) * 4.3, 3.5, petal, true, -1.0, true)
		draw_circle(Vector2.ZERO, 2.7, Color("fff3c4") if i % 2 == 0 else Color("ffb22b"), true, -1.0, true)
