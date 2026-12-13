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
