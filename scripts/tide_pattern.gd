class_name TidePattern
extends Resource
## Water that covers the bottom of the wall from time to time. All times are
## seconds of the stage, so a restart repeats the same tide.

## Of the highest water above the disk, on the wall.
@export_range(20.0, 300.0, 1.0) var height := 62.0
## Water that never leaves, like the sea around a quay. Zero is a dry disk.
## With the same height there is no tide at all.
@export_range(0.0, 200.0, 1.0) var low := 0.0
@export_range(1.5, 20.0, 0.1) var calm := 5.0
## The last part of the calm. Harmless ripples announce the water.
@export_range(0.5, 3.0, 0.1) var warning := 1.7
@export_range(0.3, 40.0, 0.1) var rise := 0.9
@export_range(0.0, 60.0, 0.1) var high := 2.2
@export_range(0.3, 5.0, 0.1) var fall := 0.9

func period() -> float:
	return calm + rise + high + fall

## From the low water, zero, to the high one.
func level_at(seconds: float) -> float:
	var t := fposmod(seconds, period()) - calm
	if t <= 0.0:
		return 0.0
	if t < rise:
		return smoothstep(0.0, rise, t)
	return 1.0 - smoothstep(0.0, fall, t - rise - high)

func warning_at(seconds: float) -> float:
	if height <= low:
		return 0.0
	var t := fposmod(seconds, period())
	return clampf((t - calm + warning) / warning, 0.0, 1.0) if t < calm else 0.0

## Keep the visual crest until actual water covers it. Physics uses depth_at.
func ripple_at(seconds: float) -> float:
	if height <= low:
		return 0.0
	var t := fposmod(seconds, period())
	if t < calm:
		return smoothstep(0.0, 1.0, warning_at(seconds))
	if t < calm + rise:
		return 1.0 - smoothstep(0.2, 0.4, level_at(seconds))
	return 0.0

## Of the water above the disk, on the wall. It kills only above zero.
func depth_at(seconds: float) -> float:
	return lerpf(low, height, level_at(seconds))

## The line of the water in wall coordinates.
func surface_at(seconds: float) -> float:
	return LevelDesign.WALL_ORIGIN.y - depth_at(seconds)
