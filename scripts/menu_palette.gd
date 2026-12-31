class_name MenuPalette
extends Resource
## A checkered wall with the glow of the lamp behind the list.

@export var wall_color: Color
@export var wall_alt_color: Color
@export var glow_color: Color
@export_range(1, 40) var checker_columns: int
## Cells per second on each axis. Zero keeps the grid stationary.
@export_range(-2.0, 2.0, 0.025) var checker_speed: float
## Cubes that the player has not unlocked yet.
@export var shadow_color: Color
