class_name ArcadeWave
extends Resource

## Preferred positions on the wall. WaveDirector adjusts for the player and previous goals.
@export var lanes: PackedFloat32Array
## Start with a clear route and keep only the delayed surprise.
@export var delayed_threat := false
## A single moving goal keeps the rest of the route readable. Zero disables motion.
@export_range(0, 4) var moving_star := 0
@export var travel: Vector2
@export_range(1.0, 6.0, 0.1, "suffix:s") var period := 3.0
