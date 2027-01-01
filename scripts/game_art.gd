class_name GameArt
extends RefCounted

const PALETTE := preload("res://assets/interface_palette.tres")
const STAR_ATLAS := preload("res://assets/star_atlas.png")
## Sheets of tools/art/tokens.py. A cell is 40 units wide and holds a token with
## a radius of 16. The lower third of a sheet repeats it at half the size.
const COIN := preload("res://assets/tokens/coin.png")
const EGG := preload("res://assets/tokens/egg.png")
const BULB := preload("res://assets/tokens/bulb.png")
const TOKEN_CELL := 128
const TOKEN_BOX := 40.0 / 16.0
## Both sides of a coin are the same, so its sheet holds half a turn.
const COIN_FRAMES := 24

## Screen pixels for one unit of an item. The window stretches the canvas, and
## only the final transform of the viewport knows by how much.
static func density(canvas: CanvasItem) -> float:
	return (canvas.get_viewport().get_final_transform() * canvas.get_global_transform_with_canvas()).x.length()

static func draw_star(canvas: CanvasItem, center: Vector2, radius: float, yaw: float, opacity: float = 1.0) -> void:
	var frame := roundi((clampf(yaw, -1.0, 1.0) + 1.0) * (StarMedallion.ATLAS_FRAMES - 1) * 0.5)
	var box := Vector2.ONE * radius * 2.54
	var src := StarMedallion.atlas_region(frame, box.x * density(canvas) <= StarMedallion.SMALL_CELL)
	canvas.draw_texture_rect_region(STAR_ATLAS, Rect2(center - box * 0.5, box), src, Color(1, 1, 1, opacity))

## Only reward spins change atlas frames. A continuous tilt keeps small
## coins from snapping between two neighbouring views while idle.
static func draw_coin(canvas: CanvasItem, center: Vector2, radius: float, phase: float, turn := 0.0) -> void:
	canvas.draw_set_transform(center, 0.11 * sin(phase))
	draw_token(canvas, COIN, posmod(roundi(turn * 2.0 * COIN_FRAMES), COIN_FRAMES), Vector2.ZERO, radius)
	canvas.draw_set_transform(Vector2.ZERO)

## The thing that a stage asks for: a star, an egg or a light.
static func draw_prize(canvas: CanvasItem, goal: CourseStage.Goal, center: Vector2, radius: float, phase: float, opacity := 1.0) -> void:
	match goal:
		CourseStage.Goal.EGGS:
			canvas.draw_set_transform(center, 0.095 * sin(phase))
			draw_token(canvas, EGG, 0, Vector2.ZERO, radius, opacity)
			canvas.draw_set_transform(Vector2.ZERO)
		CourseStage.Goal.LANTERNS:
			draw_token(canvas, BULB, 1, center, radius * 1.12, opacity)
		_:
			draw_star(canvas, center, radius, sin(phase), opacity)

static func draw_token(canvas: CanvasItem, sheet: Texture2D, frame: int, center: Vector2, radius: float, opacity := 1.0) -> void:
	var box := Vector2.ONE * radius * TOKEN_BOX
	# Two filtered sizes keep small tokens sharp, like the sheet of stars.
	var small := box.x * density(canvas) <= TOKEN_CELL * 0.6
	var cell := TOKEN_CELL / 2 if small else TOKEN_CELL
	var top := sheet.get_height() * 2 / 3 if small else 0
	var columns := sheet.get_width() / TOKEN_CELL
	var source := Rect2(frame % columns * cell, top + frame / columns * cell, cell, cell)
	canvas.draw_texture_rect_region(sheet, Rect2(center - box * 0.5, box), source, Color(1, 1, 1, opacity))
