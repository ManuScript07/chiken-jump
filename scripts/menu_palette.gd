class_name MenuPalette
extends Resource

@export_group("Main menu")
@export var home_base_color: Color
@export var home_alt_color: Color
@export_range(1, 40) var checker_columns: int
## Cells per second on each axis. Zero keeps the grid stationary.
@export_range(-2.0, 2.0, 0.025) var checker_speed: float

@export_group("Inner pages")
@export var lit_color: Color
@export var base_color: Color
@export var heading_color: Color = Color("ffaf89")
