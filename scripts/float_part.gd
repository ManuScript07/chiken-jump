class_name FloatPart
extends MovingPart
## Swims: rises with the tide of the stage and rocks as every moving part.

## The water has to be so deep before the part leaves the ground.
@export_range(0.0, 1.0, 0.01) var draught := 0.1

func pose_at(rest: Transform3D, seconds: float, stage: CourseStage = null) -> Transform3D:
	var pose := super.pose_at(rest, seconds, stage)
	if stage != null and stage.tide != null:
		var depth := stage.tide.level_at(seconds) * stage.tide.height / LevelDesign.UNIT
		pose.origin.y += maxf(0.0, depth - draught)
	return pose
