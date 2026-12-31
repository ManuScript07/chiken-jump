class_name GhostVeil
extends RefCounted
## Hides the hero for a moment again and again. Only the picture changes: the
## body, the jump and the stars work as before.

signal fading

enum Phase { SEEN, WARNING, GONE, BACK }
const BLINKS := 3
## A hero who stands on a part that cannot move must not stay visible forever.
const PATIENCE := 2.5

var phase := Phase.SEEN
var _rhythm: GhostRhythm
var _left: float
var _span := 1.0
var _glimpse := 0.0

func _init(rhythm: GhostRhythm) -> void:
	_rhythm = rhythm
	_enter(Phase.SEEN, rhythm.first_seen)

## Steady means that the toys are not being rebuilt right now.
func advance(delta: float, steady: bool, hard: bool) -> void:
	_glimpse = maxf(0.0, _glimpse - delta)
	_left -= delta
	if _left > 0.0:
		return
	match phase:
		Phase.SEEN:
			if steady or _left < -PATIENCE:
				_enter(Phase.WARNING, _rhythm.warning)
				fading.emit()
		Phase.WARNING:
			_glimpse = 0.0
			_enter(Phase.GONE, _rhythm.gone)
		Phase.GONE:
			_enter(Phase.BACK, _rhythm.back)
		Phase.BACK:
			_enter(Phase.SEEN, _rhythm.seen_in_hard if hard else _rhythm.seen)

func _enter(value: Phase, seconds: float) -> void:
	phase = value
	_span = seconds
	_left = seconds

## Show where the hero touched something.
func glimpse() -> void:
	if phase == Phase.GONE:
		_glimpse = _rhythm.glimpse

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
			return _rhythm.silhouette * _trace()
		Phase.BACK:
			return maxf(smoothstep(0.0, 1.0, part), _rhythm.silhouette * _trace())
	return 1.0

func _trace() -> float:
	return smoothstep(0.0, 1.0, _glimpse / _rhythm.glimpse)
