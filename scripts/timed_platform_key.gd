class_name TimedPlatformKey
extends Resource

@export_range(0.0, 600.0, 0.05, "or_greater", "suffix:s") var time := 0.0
## Signed rotation speed. Neighboring keys define the acceleration or deceleration.
@export var rotation_speed_degrees := 14.0
## World offset from the installation's usual position. Positive Z moves toward the lamp.
@export var offset := Vector3.ZERO
