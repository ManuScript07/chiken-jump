class_name MenuPalette
extends Resource
## A checkered wall with the glow of the lamp behind the list.

@export var wall_color: Color
@export var wall_alt_color: Color
@export var glow_color: Color
## The wall of each inner page. The checker and the glow keep their distance
## from the wall, so every page has the same contrast.
@export var page_walls: Dictionary[StringName, Color]
@export_range(1, 40) var checker_columns: int
## Cells per second on each axis. Zero keeps the grid stationary.
@export_range(-2.0, 2.0, 0.025) var checker_speed: float

## Wall, second checker color and glow.
func paints(page: StringName) -> PackedColorArray:
	if not page_walls.has(page):
		return [wall_color, wall_alt_color, glow_color]
	var wall := page_walls[page]
	return [wall, wall + (wall_alt_color - wall_color), wall + (glow_color - wall_color)]
