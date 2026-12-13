class_name MovingPart
extends Node3D

## Group of solid or hazardous pieces directly under the installation root.
## Translation is in installation coordinates. The hinge is local to the group.
@export var travel := Vector3.ZERO
@export_range(0.5, 60.0, 0.05) var period := 4.0
@export_range(0.0, 1.0, 0.01) var phase := 0.0
@export var axis := Vector3.UP
@export var pivot := Vector3.ZERO
@export_range(-180.0, 180.0, 0.1) var swing_degrees := 0.0
@export var easing: Curve

func pose_at(rest: Transform3D, seconds: float) -> Transform3D:
	var wave := sin(TAU * (seconds / period + phase))
	if easing != null:
		wave = easing.sample_baked(wave * 0.5 + 0.5) * 2.0 - 1.0
	var pose := rest.translated(travel * wave)
	if not is_zero_approx(swing_degrees) and not axis.is_zero_approx():
		var turn := Basis(axis.normalized(), deg_to_rad(swing_degrees) * wave)
		pose *= Transform3D(turn, pivot - turn * pivot)
	return pose
