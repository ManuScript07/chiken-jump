class_name FramePace
extends RefCounted
## Frames per second in every minute of play since the game was opened. A phone
## that grows hot and slow shows it here.

const MINUTE := 60_000_000
const LONGEST := 120
## A part of a minute counts from here.
const LEAST := 10_000_000
## A longer gap is no frame. The app was away.
const GAP := 1_000_000
## A frame that took more refreshes of the screen than this came late.
const LATE := 1.6

var _minutes: Array[int] = []
var _last := 0
var _time := 0
var _frames := 0
var _all := 0
var _late := 0
var _limit := 0

## Some platforms do not know it and give no usable number.
static func screen_rate() -> float:
	var rate := DisplayServer.screen_get_refresh_rate()
	return rate if is_finite(rate) and rate > 0.0 else 60.0

## The screen can change its rate, so a run begins with the current one.
func begin(rate := screen_rate()) -> void:
	_limit = roundi(LATE * 1_000_000.0 / rate)
	rest()

## Nothing to measure until the next frame.
func rest() -> void:
	_last = 0

func frame(now: int) -> void:
	var step := now - _last
	var first := _last == 0
	_last = now
	if first or step > GAP:
		return
	_time += step
	_frames += 1
	_all += 1
	_late += int(step > _limit)
	if _time >= MINUTE:
		if _minutes.size() < LONGEST:
			_minutes.append(_rate())
		_time = 0
		_frames = 0

func _rate() -> int:
	return roundi(_frames * 1_000_000.0 / _time)

func by_minute() -> Array[int]:
	var rates := _minutes.duplicate()
	if _time >= LEAST:
		rates.append(_rate())
	return rates

func late_share() -> float:
	return float(_late) / maxi(1, _all)
