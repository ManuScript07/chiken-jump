class_name BombPattern
extends Resource

## Candidate horizontal positions on the wall for a bomb that appears with the stars.
@export var opening_lanes := PackedFloat32Array()
## Candidate positions for a later bomb. An empty list disables this spawn.
@export var surprise_lanes := PackedFloat32Array()
@export var surprise_delay := Vector2(3.2, 5.4)
