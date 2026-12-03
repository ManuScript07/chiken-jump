class_name TimedLayout
extends Node2D

## Zero plays the spawn schedule once. A live object keeps its slot until it goes away.
@export_range(0.0, 600.0, 0.1, "or_greater", "suffix:s") var repeat_spawns_every := 0.0
@export var platform_keys: Array[TimedPlatformKey] = []
## Seconds to blend from the final platform key back to the first. Zero holds the last key.
@export_range(0.0, 120.0, 0.05, "or_greater", "suffix:s") var platform_return_time := 0.0
