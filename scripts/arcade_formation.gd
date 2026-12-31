class_name ArcadeFormation
extends ArcadePose

@export var wall_color: Color
@export var floor_color: Color
## Signed speeds for the approach, sprint and release, in radians per second.
@export var speeds: Vector3
## Optional second pose on the sprint (1) or release (2), without relighting.
@export var countermove: ArcadePose
@export_range(1, 2) var switch_beat := 2
## How long the formation stays, in beats of the rules.
@export_range(3, 6) var beats := 3
## One tide. Its clock starts when the toys stand still.
@export var tide: TidePattern
