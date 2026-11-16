class_name CourseStage
extends Resource

@export var installation: PackedScene
@export var start := Vector2(75,581)
@export_range(0.0,360.0,0.1) var start_angle_degrees := 0.0
@export var stars := PackedVector2Array()
