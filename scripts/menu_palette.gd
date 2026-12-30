class_name MenuPalette
extends Resource
## The menu repeats the game room: a wall, shadows of toys and a floor.

@export_group("Wall")
@export var wall_color: Color
@export var wall_alt_color: Color
@export var glow_color: Color
@export_range(1, 40) var checker_columns: int
## Cells per second on each axis. Zero keeps the grid stationary.
@export_range(-2.0, 2.0, 0.025) var checker_speed: float

@export_group("Floor")
@export var floor_color: Color
@export var floor_far_color: Color
@export var shadow_color: Color
## Share of the screen height above the floor.
@export_range(0.5, 1.0, 0.005) var horizon := 0.795
