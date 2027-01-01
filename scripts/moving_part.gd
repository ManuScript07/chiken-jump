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

@export_group("Machine")
## The share of the way over one period, from 0 at rest to 1. It replaces the
## sine wave: a stop is a flat piece of the curve, a blow is a steep one.
@export var program: Curve
## Grip of the moving tread after the player releases the controls.
## One keeps the same friction as a plain block.
@export_range(1.0, 1.8, 0.05) var grip := 1.0
## Every period the part turns on by this angle.
@export_range(-360.0, 360.0, 0.1) var turn_degrees := 0.0
## With an arm the part circles around its place and stays upright.
@export var arm := Vector3.ZERO
## Places to visit one after another, relative to the rest place.
@export var route := PackedVector3Array()
## The share of every leg that is spent at rest. Zero keeps the speed constant.
@export_range(0.0, 0.9, 0.01) var route_stop := 0.0
## An open route vanishes at its end and starts over.
@export var route_closed := true

## The stage knows the wind and the water. The picker has no stage.
func pose_at(rest: Transform3D, seconds: float, _stage: CourseStage = null) -> Transform3D:
	var cycle := seconds / period + phase
	var wave := _wave(cycle)
	var turn := deg_to_rad(swing_degrees) * wave
	if turn_degrees != 0.0:
		var share := program.sample(fposmod(cycle, 1.0)) if program != null else fposmod(cycle, 1.0)
		turn = fposmod(deg_to_rad(turn_degrees) * (floorf(cycle) + share), TAU)
	var pose := rest.translated(travel * wave + _place(cycle))
	if axis.is_zero_approx() or is_zero_approx(turn) and arm.is_zero_approx():
		return pose
	var hinge := Basis(axis.normalized(), turn)
	if not arm.is_zero_approx():
		return pose.translated(hinge * arm)
	return pose * Transform3D(hinge, pivot - hinge * pivot)

func _wave(cycle: float) -> float:
	if program != null:
		return program.sample(fposmod(cycle, 1.0))
	var wave := sin(TAU * cycle)
	return wave if easing == null else easing.sample_baked(wave * 0.5 + 0.5) * 2.0 - 1.0

func _place(cycle: float) -> Vector3:
	if route.size() < 2:
		return Vector3.ZERO
	var legs := route.size() if route_closed else route.size() - 1
	var way := fposmod(cycle, 1.0) * legs
	var leg := mini(int(way), legs - 1)
	var share := way - leg
	if route_stop > 0.0:
		share = smoothstep(route_stop, 1.0, share)
	return route[leg].lerp(route[(leg + 1) % route.size()], share)

## An open route has started over between two moments.
func starts_over(before: float, after: float) -> bool:
	return not route_closed and route.size() > 1 and floorf(before / period + phase) != floorf(after / period + phase)

## A wheel that faces the wall takes the feet along with its surface. A
## carousel turns away from the wall and moves its shadow as a whole.
func turns() -> bool:
	return arm.is_zero_approx() and absf(axis.normalized().z) > 0.7 and (turn_degrees != 0.0 or program != null and swing_degrees != 0.0)
