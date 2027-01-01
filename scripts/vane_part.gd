class_name VanePart
extends MovingPart
## Turns to the wind. It already shows the next wind during the calm before it,
## and it trembles while a gust blows.

const TREMBLE := 0.07
const TREMBLE_SPEED := 17.0

func pose_at(rest: Transform3D, seconds: float, stage: CourseStage = null) -> Transform3D:
	var heading := sin(TAU * (seconds / period + phase))
	var tremble := 0.0
	if stage != null and stage.wind != null:
		heading = stage.wind.heading(seconds)
		tremble = TREMBLE * stage.wind.drift(seconds) / stage.wind.strength * sin(TREMBLE_SPEED * seconds)
	var hinge := Basis(axis.normalized(), PI * (0.5 - 0.5 * heading) + tremble)
	return rest * Transform3D(hinge, pivot - hinge * pivot)
