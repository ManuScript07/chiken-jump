class_name GameArt
extends RefCounted

const PALETTE := preload("res://assets/interface_palette.tres")
const STAR_ATLAS := preload("res://assets/star_atlas.png")
const STAR_CELL := Vector2(StarMedallion.CAPTURE_SIZE)

static func draw_star(canvas: CanvasItem, center: Vector2, radius: float, yaw: float, opacity: float = 1.0) -> void:
	var frame := roundi((clampf(yaw, -1.0, 1.0) + 1.0) * (StarMedallion.ATLAS_FRAMES - 1) * 0.5)
	var src := Vector2(frame % StarMedallion.ATLAS_COLUMNS, floori(float(frame) / StarMedallion.ATLAS_COLUMNS)) * STAR_CELL
	var box := Vector2.ONE * radius * 2.54
	canvas.draw_texture_rect_region(STAR_ATLAS, Rect2(center - box * 0.5, box), Rect2(src, STAR_CELL), Color(1, 1, 1, opacity))
