class_name WindPart
extends MovingPart
## The wind of the stage drives this part: the wings of a mill, a bale that
## rolls over the yard. It rests in a calm. The picker has no wind, there the
## part goes to and fro by itself.

## The turn during one second of a full gust to the right.
@export_range(-180.0, 180.0, 0.5) var degrees_per_second := -30.0
## The way during one second of a full gust to the right.
@export var drive := Vector3.ZERO

func pose_at(rest: Transform3D, seconds: float, stage: CourseStage = null) -> Transform3D:
	var blown := 0.6 * seconds
	if stage != null and stage.wind != null:
		blown = stage.wind.blown(seconds)
	elif not drive.is_zero_approx():
		blown = 1.4 - 1.4 * cos(0.6 * seconds)
	var pose := rest.translated(drive * blown)
	var hinge := Basis(axis.normalized(), fposmod(deg_to_rad(degrees_per_second) * blown, TAU))
	if not arm.is_zero_approx():
		return pose.translated(hinge * arm)
	return pose * Transform3D(hinge, pivot - hinge * pivot)

func turns() -> bool:
	return arm.is_zero_approx()
