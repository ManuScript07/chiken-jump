class_name GameArt
extends RefCounted

const PALETTE := preload("res://assets/interface_palette.tres")
const STAR_ATLAS := preload("res://assets/star_atlas.png")
## Sheets of tools/art/tokens.py. A cell is 40 units wide and holds a token with
## a radius of 16. The lower third of a sheet repeats it at half the size.
const COIN := preload("res://assets/tokens/coin.png")
const TOKEN_CELL := 128
const TOKEN_BOX := 40.0 / 16.0
## Both sides of a coin are the same, so its sheet holds half a turn.
const COIN_FRAMES := 24

static func draw_star(canvas: CanvasItem, center: Vector2, radius: float, yaw: float, opacity: float = 1.0) -> void:
	var frame := roundi((clampf(yaw, -1.0, 1.0) + 1.0) * (StarMedallion.ATLAS_FRAMES - 1) * 0.5)
	var box := Vector2.ONE * radius * 2.54
	var pixels := box.x * canvas.get_screen_transform().x.length()
	var src := StarMedallion.atlas_region(frame, pixels <= StarMedallion.SMALL_CELL)
	canvas.draw_texture_rect_region(STAR_ATLAS, Rect2(center - box * 0.5, box), src, Color(1, 1, 1, opacity))

## One whole turn is 1.0, and 0.0 faces the player.
static func draw_coin(canvas: CanvasItem, center: Vector2, radius: float, turn := 0.0, opacity := 1.0) -> void:
	draw_token(canvas, COIN, posmod(roundi(turn * 2.0 * COIN_FRAMES), COIN_FRAMES), center, radius, opacity)

static func draw_token(canvas: CanvasItem, sheet: Texture2D, frame: int, center: Vector2, radius: float, opacity := 1.0) -> void:
	var box := Vector2.ONE * radius * TOKEN_BOX
	# Two filtered sizes keep small tokens sharp, like the sheet of stars.
	var small := box.x * canvas.get_screen_transform().x.length() <= TOKEN_CELL * 0.6
	var cell := TOKEN_CELL / 2 if small else TOKEN_CELL
	var top := sheet.get_height() * 2 / 3 if small else 0
	var columns := sheet.get_width() / TOKEN_CELL
	var source := Rect2(frame % columns * cell, top + frame / columns * cell, cell, cell)
	canvas.draw_texture_rect_region(sheet, Rect2(center - box * 0.5, box), source, Color(1, 1, 1, opacity))
