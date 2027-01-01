class_name WindPattern
extends Resource
## Gusts that carry the hero in the air. Between them the vane turns to the
## next one, so the calm is the warning.

## The drift that a gust gives to a flying hero, in wall units per second.
@export_range(20.0, 200.0, 1.0) var strength := 110.0
@export_range(0.5, 20.0, 0.1) var gust := 3.2
@export_range(0.3, 10.0, 0.1) var calm := 1.6
## The first gust blows to the right (1) or to the left (-1).
@export_enum("Right:1", "Left:-1") var first := 1
## Every next gust blows the other way.
@export var alternates := true

const EDGE := 0.35
## How far a vane without wind turns away, as a share of the way to its middle.
const SLACK := 0.85

func drift(seconds: float) -> float:
	var span := gust + calm
	var time := fposmod(seconds, span) - calm
	if time <= 0.0:
		return 0.0
	return strength * _side(floori(seconds / span)) * minf(smoothstep(0.0, EDGE, time), smoothstep(0.0, EDGE, gust - time))

## Seconds of full wind since the start. Wind to the left counts back.
func blown(seconds: float) -> float:
	var span := gust + calm
	var index := floori(seconds / span)
	var full := gust - EDGE
	var total := _blown_in_gust(fposmod(seconds, span) - calm) * _side(index)
	if alternates:
		return total + (full * first if index % 2 == 1 else 0.0)
	return total + full * first * index

## The area under the soft edges of one gust.
func _blown_in_gust(time: float) -> float:
	if time <= 0.0:
		return 0.0
	if time > gust * 0.5:
		return gust - EDGE - _blown_in_gust(gust - time) if time < gust else gust - EDGE
	var edge := minf(time / EDGE, 1.0)
	return EDGE * (edge * edge * edge - edge * edge * edge * edge * 0.5) + maxf(0.0, time - EDGE)

## Where the vane points, from -1 to 1. It turns in the first half of the calm.
## A wind that keeps its side lets the vane go, and takes it back before a gust.
func heading(seconds: float) -> float:
	var span := gust + calm
	var index := floori(seconds / span)
	var time := fposmod(seconds, span) / calm
	if not alternates:
		return first * (1.0 - SLACK * smoothstep(0.0, 0.4, time) * (1.0 - smoothstep(0.5, 0.95, time)))
	if index == 0:
		return _side(0)
	return lerpf(_side(index - 1), _side(index), smoothstep(0.0, 0.5, time))

func _side(index: int) -> float:
	return first * (-1.0 if alternates and index % 2 == 1 else 1.0)
