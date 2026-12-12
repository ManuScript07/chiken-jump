class_name ArcadeFormation
extends ArcadePose

@export var wall_color: Color
@export var floor_color: Color
## Signed speeds for the approach, sprint and release, in radians per second.
@export var speeds: Vector3
## Optional second pose on the sprint (1) or release (2), without relighting.
@export var countermove: ArcadePose
@export_range(1, 2) var switch_beat := 2
