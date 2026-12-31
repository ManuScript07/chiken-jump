class_name GameArt
extends RefCounted

const PALETTE := preload("res://assets/interface_palette.tres")
const STAR_ATLAS := preload("res://assets/star_atlas.png")

static func draw_star(canvas: CanvasItem, center: Vector2, radius: float, yaw: float, opacity: float = 1.0) -> void:
	var frame := roundi((clampf(yaw, -1.0, 1.0) + 1.0) * (StarMedallion.ATLAS_FRAMES - 1) * 0.5)
	var box := Vector2.ONE * radius * 2.54
	var pixels := box.x * canvas.get_screen_transform().x.length()
	var src := StarMedallion.atlas_region(frame, pixels <= StarMedallion.SMALL_CELL)
	canvas.draw_texture_rect_region(STAR_ATLAS, Rect2(center - box * 0.5, box), src, Color(1, 1, 1, opacity))

## A thick token with the cube on it. Coins are round and stars are not.
static func draw_coin(canvas: CanvasItem, center: Vector2, radius: float, opacity: float = 1.0) -> void:
	var drop := Vector2.DOWN * radius * 0.16
	var layers := [
		[drop * 0.5, 1.13, PALETTE.letter_outline], [drop, 0.98, PALETTE.accent_side], [-drop * 0.4, 0.98, PALETTE.medal_edge],
		[-drop * 0.4, 0.86, PALETTE.medal_glint], [-drop * 0.4, 0.74, PALETTE.medal_gold],
	]
	for layer in layers:
		canvas.draw_circle(center + layer[0], radius * layer[1], Color(layer[2], opacity), true, -1.0, true)
	var half := radius * 0.33
	var face := center - drop * 0.4
	canvas.draw_rect(Rect2(face - Vector2.ONE * half, Vector2.ONE * half * 2.0), Color(PALETTE.accent_side, opacity))
	canvas.draw_rect(Rect2(face - Vector2.ONE * half, Vector2(half * 2.0, half * 1.45)), Color(PALETTE.accent, opacity))
