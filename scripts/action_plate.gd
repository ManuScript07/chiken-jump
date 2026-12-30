class_name ActionPlate
extends Node2D
## The selected item is a key with the color of the round button. Both go down
## together. The player's cube marks the item and jumps to the next one.

enum Perch { STEP, TOP }

const TYPE_SIZE := 44.0
const HEIGHT := 55.0
const PADDING := 21.0
const DEPTH := 8.0
const PRESSED_DEPTH := 3.0
const STEP := Vector2(43.0, 20.0)
const OUTLINE := 1.8
const CUBE_HALF := 15.0
const MOVE_TIME := 0.24
const IDLE_PAUSE := 2.7
const IDLE_TIME := 0.34

var perch := Perch.STEP
var hero := SquareAvatar.new()
## The plate copies the travel of this key.
var confirm_key: SculptedKey
var locked := false:
	set(value):
		locked = value
		queue_redraw()
var area := Rect2()
var pressure := 0.0
var _word: MenuText
var _word_y := 0.0
var _unit := 1.0
var _from := Rect2()
var _target := Rect2()
var _travel := 1.0
var _turn := 1.0
var _idle := 0.0
var _box := StyleBoxFlat.new()

func _ready() -> void:
	add_child(hero)

## Place the plate behind a label that has just been laid out. A row with a
## value on the right passes its left and right edges instead.
func mark(label: MenuText, row := Vector2.ZERO) -> void:
	var unit := label.point_size / TYPE_SIZE
	var middle := label.position + Vector2(label.size.x * 0.5, label.optical_center_y())
	var extent := Vector2(label.size.x + 2.0 * PADDING * unit, HEIGHT * unit)
	if row != Vector2.ZERO:
		middle.x = (row.x + row.y) * 0.5
		extent.x = row.y - row.x
	var next := Rect2(middle - extent * 0.5, extent)
	var glide := _word != null and is_visible_in_tree() and can_process()
	_word = label
	_word_y = label.position.y
	_unit = unit
	hero.scale = Vector2.ONE * unit
	if glide and next.is_equal_approx(_target):
		_apply_pressure()
		return
	_from = area if glide else next
	_target = next
	_travel = 0.0 if glide else 1.0
	_idle = 0.0
	var way := next.get_center() - _from.get_center()
	_turn = signf(way.y) if absf(way.y) > 1.0 else 1.0
	queue_redraw()
	_advance(0.0)

## Where the plate comes to rest, without the current motion.
func target() -> Rect2:
	return _target

## Forget the previous item, for example when another page opens.
func reset() -> void:
	_word = null
	queue_redraw()

func _process(delta: float) -> void:
	if _word == null or not is_visible_in_tree():
		return
	var pressed := confirm_key.pressure if confirm_key != null and not locked else 0.0
	if not is_equal_approx(pressed, pressure):
		pressure = pressed
		queue_redraw()
	_advance(delta)

func _advance(delta: float) -> void:
	var moving := _travel < 1.0
	_travel = minf(1.0, _travel + delta / MOVE_TIME)
	var glide := 1.0 - pow(1.0 - minf(1.0, _travel * 1.35), 3.0)
	area = Rect2(_from.position.lerp(_target.position, glide), _from.size.lerp(_target.size, glide))
	if moving:
		queue_redraw()
	_apply_pressure()
	_idle = 0.0 if moving else _idle + delta
	if _idle > IDLE_PAUSE + IDLE_TIME:
		_idle = 0.0
	var lift := 0.0
	var spin := 0.0
	var point := _rest(_target)
	if moving:
		var start := _rest(_from)
		point = start.lerp(point, smoothstep(0.0, 1.0, _travel))
		lift = sin(PI * _travel) * (20.0 * _unit + 0.12 * start.distance_to(_rest(_target)))
		spin = _turn * smoothstep(0.0, 1.0, _travel) * PI * 0.5
		if _travel >= 1.0:
			hero.landing_pulse = 1.0
			if delta > 0.0:
				hero.marks.play(to_global(point) + Vector2.DOWN * CUBE_HALF * _unit, 0.0, CubeContactMarks.Kind.LANDING, 0.7)
	elif _idle > IDLE_PAUSE:
		lift = sin(PI * (_idle - IDLE_PAUSE) / IDLE_TIME) * 9.0 * _unit
	hero.spin = 0.0 if _travel >= 1.0 else spin
	hero.position = point + Vector2(0.0, _sink() - lift)
	hero.landing_pulse = move_toward(hero.landing_pulse, 0.0, delta * 5.0)
	hero.queue_redraw()

func _sink() -> float:
	return (DEPTH - PRESSED_DEPTH) * pressure * _unit

func _apply_pressure() -> void:
	if is_instance_valid(_word):
		_word.position.y = _word_y + _sink()

func _rest(face: Rect2) -> Vector2:
	if perch == Perch.TOP:
		return Vector2(face.position.x + 31.0 * _unit, face.position.y - CUBE_HALF * _unit)
	return Vector2(face.position.x - (STEP.x * 0.5 + 1.0) * _unit, face.end.y - (STEP.y + CUBE_HALF) * _unit)

func _draw_box(rect: Rect2, color: Color, radius: float) -> void:
	_box.bg_color = color
	_box.set_corner_radius_all(roundi(radius))
	draw_style_box(_box, rect)

func _draw() -> void:
	if _word == null or not area.has_area():
		return
	var colors := GameArt.PALETTE
	var face_color := colors.locked if locked else colors.accent
	var side_color := colors.locked_side if locked else colors.accent_side
	var rim_color := colors.locked_light if locked else colors.accent_light
	var parts: Array[Rect2] = [area]
	if perch == Perch.STEP:
		# The step continues under the plate, so both read as one silhouette.
		var step := STEP * _unit
		parts.push_front(Rect2(area.position.x - step.x, area.end.y - step.y, step.x + 18.0 * _unit, step.y))
	var depth := DEPTH * _unit
	var sink := Vector2(0.0, _sink())
	for part in parts:
		var whole := Rect2(part.position + sink, part.size + Vector2(0.0, depth) - sink)
		_draw_box(whole.grow(OUTLINE * _unit), colors.key_outline, _radius(part) + OUTLINE * _unit)
	for part in parts:
		_draw_box(Rect2(part.position + sink, part.size + Vector2(0.0, depth) - sink), side_color, _radius(part))
	for part in parts:
		_draw_box(Rect2(part.position + sink, part.size), rim_color, _radius(part))
	var rim := Vector2(0.0, 2.6 * _unit)
	for part in parts:
		_draw_box(Rect2(part.position + sink + rim, part.size - rim), face_color, _radius(part))

func _radius(part: Rect2) -> float:
	return minf(14.0 * _unit, part.size.y * 0.42)
