class_name BalancePart
extends MovingPart
## Gives way under the hero: a seesaw, a crate on a rope, a paper boat. A swing
## rocks it all the time. In the picker, where nobody stands on it, the period
## also moves it as if somebody did.

## The greatest tilt about the axis at the pivot. The heavy side goes down.
@export_range(0.0, 45.0, 0.1) var tilt_degrees := 0.0
## The way under the full weight, in installation coordinates.
@export var sink := Vector3.ZERO
## The weight tilts a seesaw fully at this distance from the pivot.
@export_range(0.1, 4.0, 0.05) var reach := 1.0
## Where the part waits without the hero, from -1 to 1.
@export_range(-1.0, 1.0, 0.05) var rest_share := 0.0
## The other end of the rope. Weight there moves this part back.
@export var partner: NodePath
## Seconds to give way.
@export_range(0.1, 3.0, 0.05) var softness := 0.5

func pose_at(rest: Transform3D, seconds: float, _stage: CourseStage = null) -> Transform3D:
	return pose_for(rest, clampf(rest_share + 0.6 * sin(TAU * (seconds / period + phase)), -1.0, 1.0), seconds)

func pose_for(rest: Transform3D, share: float, seconds := 0.0) -> Transform3D:
	var pose := rest.translated(sink * share)
	var degrees := swing_degrees * _wave(seconds / period + phase) - tilt_degrees * share
	if degrees != 0.0:
		var hinge := Basis(axis.normalized(), deg_to_rad(degrees))
		pose *= Transform3D(hinge, pivot - hinge * pivot)
	return pose

## The share that the weight asks for. The place is local to the part.
func pressed_share(place: Vector2) -> float:
	return clampf((place.x - pivot.x) / reach, -1.0, 1.0) if tilt_degrees > 0.0 else 1.0
