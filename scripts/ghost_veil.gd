class_name GhostVeil
extends RefCounted
## Hides the hero and shows it for a moment again and again. Only the picture
## changes: the body, the jump and the stars work as before.

signal fading

enum Phase { SEEN, WARNING, GONE, BACK }
const BLINKS := 2

var phase := Phase.SEEN
var _rhythm: GhostRhythm
var _left: float
var _span := 1.0
var _glimpse := 0.0
var _landing := 0.0

func _init(rhythm: GhostRhythm) -> void:
	_rhythm = rhythm
	_enter(Phase.SEEN, rhythm.first_seen)

func advance(delta: float, hard: bool) -> void:
	_glimpse = maxf(0.0, _glimpse - delta)
	_landing = maxf(0.0, _landing - delta)
	_left -= delta
	if _left > 0.0:
		return
	match phase:
		Phase.SEEN:
			_enter(Phase.WARNING, _rhythm.warning)
			fading.emit()
		Phase.WARNING:
			_glimpse = 0.0
			_landing = 0.0
			_enter(Phase.GONE, _rhythm.gone_in_hard if hard else _rhythm.gone)
		Phase.GONE:
			_enter(Phase.BACK, _rhythm.back)
		Phase.BACK:
			_enter(Phase.SEEN, _rhythm.seen)

func _enter(value: Phase, seconds: float) -> void:
	phase = value
	_span = seconds
	_left = seconds

## Show where the hero took a star.
func glimpse() -> void:
	if phase == Phase.GONE:
		_glimpse = _rhythm.glimpse

func landed(impact: float) -> void:
	if phase == Phase.GONE and impact >= _rhythm.landing_speed:
		_landing = _rhythm.landing_time

## A big change of the rules deserves a visible hero.
func postpone(seconds: float) -> void:
	if phase == Phase.WARNING or phase == Phase.GONE:
		_enter(Phase.BACK, _rhythm.back)
	elif phase == Phase.SEEN:
		_left = maxf(_left, seconds)

func opacity() -> float:
	var part := clampf(1.0 - _left / _span, 0.0, 1.0)
	match phase:
		Phase.WARNING:
			var blink := 0.5 + 0.5 * cos(TAU * BLINKS * part)
			return (1.0 - smoothstep(0.35, 1.0, part)) * lerpf(0.5, 1.0, blink)
		Phase.GONE:
			return _trace()
		Phase.BACK:
			return maxf(smoothstep(0.0, 1.0, part), _trace())
	return 1.0

func _trace() -> float:
	var star := _rhythm.silhouette * smoothstep(0.0, 1.0, _glimpse / _rhythm.glimpse)
	var contact := _rhythm.landing_opacity * smoothstep(0.0, 1.0, _landing / _rhythm.landing_time)
	return maxf(star, contact)
