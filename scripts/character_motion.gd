class_name CharacterMotion
extends RefCounted
## What a character does besides moving with the body: it turns over once in
## every jump, its ears and tail hang on a spring, it is elastic and it walks in
## small steps. Only the picture changes, the body stays the same block.

enum Mood { CALM, BLINK, THRILL }
## Columns of a sheet, from parts pressed down by a rise to parts lifted by a fall.
const COLUMNS := 5
const FRAME_BOX := Rect2(-28, -28, 56, 56)
const HALF := 15.0
## The corners of the pictures are round.
const CORNER := 6.0
const ROLL_SPEED := 11.4
const ROLL_TIME := 0.55
## A landing in the middle of a turn finishes it on the ground.
const RIGHTING_SPEED := 24.0
const LEAN := 0.13
const RUN_LEAN := 0.075
const FLOP_STIFFNESS := 210.0
const FLOP_DAMPING := 11.0
const FULL_FLOP_SPEED := 340.0
const STRETCH_STIFFNESS := 520.0
const STRETCH_DAMPING := 15.0
const STRETCH_LIMIT := 0.26
const JUMP_KICK := 4.6
const LANDING_KICK := 7.2
const STEP_RATE := 21.0
const STEP_LIFT := 1.7
const STEP_TILT := 0.075
const WING_BEATS := 5.5
const BLINK_EVERY := 2.7
const BLINK_TIME := 0.13
const THRILL_TIME := 0.45

var sheet: Texture2D
## Only the selected, resting preview needs these two larger cells.
var portrait: Texture2D
var flaps := false
## The angle that is left until the character stands upright again.
var roll := 0.0
var stretch := 0.0
var flop := 0.0
var _flop_speed := 0.0
var _stretch_speed := 0.0
var _lean := 0.0
var _life := 0.0
var _steps := 0.0
var _walking := 0.0
var _thrill := 0.0
var _airborne := false

func _init(frames: Texture2D, winged: bool) -> void:
	sheet = frames
	flaps = winged

func reset() -> void:
	roll = 0.0
	stretch = 0.0
	flop = 0.0
	_flop_speed = 0.0
	_stretch_speed = 0.0
	_lean = 0.0
	_walking = 0.0
	_thrill = 0.0
	_airborne = false

func jump(facing: int, in_air: bool, tumble := true) -> void:
	if tumble:
		roll -= TAU * facing
	_stretch_speed += JUMP_KICK
	if in_air:
		_thrill = THRILL_TIME

func land(strength: float) -> void:
	_stretch_speed -= LANDING_KICK * strength

func cheer() -> void:
	_thrill = THRILL_TIME

func update(delta: float, on_ground: bool, facing: int, velocity: Vector2) -> void:
	_life += delta
	_airborne = not on_ground
	_thrill = maxf(0.0, _thrill - delta)
	roll = move_toward(roll, 0.0, (RIGHTING_SPEED if on_ground else maxf(ROLL_SPEED, absf(roll) / ROLL_TIME)) * delta)
	var fall := clampf(velocity.y / FULL_FLOP_SPEED, -1.0, 1.0) if _airborne else 0.0
	# The sheet is a three-quarter portrait. Turning it edge-on (or mirroring
	# it) swaps the light and crushes the face. Lead with the body instead.
	var stride := clampf(velocity.x / FULL_FLOP_SPEED, -1.0, 1.0)
	var lean := RUN_LEAN * stride if on_ground else LEAN * fall * facing
	_lean = move_toward(_lean, lean, 3.0 * delta)
	var walks := on_ground and absf(velocity.x) > 40.0
	_walking = move_toward(_walking, 1.0 if walks else 0.0, 9.0 * delta)
	_steps = fposmod(_steps + STEP_RATE * delta, TAU)
	var pull := fall * 2.0 + 1.1 * _walking * sin(2.0 * _steps)
	_flop_speed += ((pull - flop) * FLOP_STIFFNESS - _flop_speed * FLOP_DAMPING) * delta
	flop += _flop_speed * delta
	var rest := 0.012 * sin(_life * 3.0)
	_stretch_speed += ((rest - stretch) * STRETCH_STIFFNESS - _stretch_speed * STRETCH_DAMPING) * delta
	stretch = clampf(stretch + _stretch_speed * delta, -STRETCH_LIMIT, STRETCH_LIMIT)

func tilt() -> float:
	return roll + _lean + STEP_TILT * _walking * sin(_steps)

## How far the body moves off the ground, so that no corner dips below it.
func lift() -> float:
	if _airborne:
		return 0.0
	var corner := (HALF - CORNER) * (absf(cos(roll)) + absf(sin(roll)) - 1.0)
	return corner + HALF * stretch + STEP_LIFT * _walking * absf(sin(_steps))

func shape() -> Vector2:
	return Vector2(1.0 - 0.6 * stretch, 1.0 + stretch)

func mood() -> Mood:
	if _thrill > 0.0 or _airborne and absf(roll) > 0.8:
		return Mood.THRILL
	return Mood.BLINK if fmod(_life, BLINK_EVERY) > BLINK_EVERY - BLINK_TIME else Mood.CALM

func frame() -> Rect2:
	var beat := 2.3 * sin(_life * TAU * WING_BEATS) if flaps and _airborne else 0.0
	var column := clampi(roundi(flop + beat), -2, 2) + 2
	var side := sheet.get_width() / float(COLUMNS)
	return Rect2(column * side, mood() * side, side, side)

## The body transform holds the place, the turn of the ground and the growth.
func draw(canvas: CanvasItem, body: Transform2D) -> void:
	canvas.draw_set_transform_matrix(body.rotated_local(tilt()))
	if portrait and not _airborne and absf(flop) < 0.5 and mood() != Mood.THRILL:
		var side := portrait.get_width()
		canvas.draw_texture_rect_region(portrait, FRAME_BOX, Rect2(0, mood() * side, side, side))
		return
	canvas.draw_texture_rect_region(sheet, FRAME_BOX, frame())
