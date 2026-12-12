class_name MobileLayout
extends RefCounted

const REFERENCE_ASPECT := 16.0 / 9.0
const MAX_MENU_BOOST := 1.12

static func safe_rect(viewport: Viewport) -> Rect2:
	var whole := viewport.get_visible_rect()
	if not OS.has_feature("mobile"):
		return whole
	var physical := Rect2(DisplayServer.get_display_safe_area())
	if not physical.has_area():
		return whole
	var local := viewport.get_screen_transform().affine_inverse()*physical
	var safe := whole.intersection(local)
	return safe if safe.has_area() else whole

static func calculate(view_size: Vector2, usable: Rect2) -> Dictionary:
	var safe := usable.intersection(Rect2(Vector2.ZERO,view_size))
	var factor := clampf(safe.size.x/540.0,0.65,1.35)
	var margin := 26.0*factor
	var width := 108.0*factor
	var height := 118.0*factor
	var portrait_ratio := safe.size.y / maxf(safe.size.x, 1.0)
	# Tall phones have more vertical space at the same logical width.
	# Apply a bounded increase to menu type independently of the controls.
	var aspect := view_size.y / maxf(view_size.x, 1.0)
	var menu_factor := factor * clampf(sqrt(aspect / REFERENCE_ASPECT), 1.0, MAX_MENU_BOOST)
	var bottom_margin := lerpf(34.0, 41.0, smoothstep(4.0 / 3.0, 16.0 / 9.0, portrait_ratio))
	var bottom := safe.end.y - bottom_margin * factor
	var left := Rect2(Vector2(safe.position.x+margin,bottom-height),Vector2(width,height))
	var right := Rect2(Vector2(left.end.x+16.0*factor,bottom-height),Vector2(width,height))
	var jump := Rect2(Vector2(safe.end.x-margin-width,bottom-height),Vector2(width,height))
	var pause := Rect2(Vector2(safe.end.x-margin-64.0*factor,safe.position.y+36.0*factor),Vector2(64.0,68.0)*factor)
	var meter_top := pause.get_center().y + SculptedKey.PAUSE_FACE_TOP * factor
	var meter := Rect2(Vector2(safe.position.x+margin,meter_top),Vector2(maxf(90.0,pause.position.x-safe.position.x-margin-26.0*factor),24.0*factor))
	var pause_hit := pause.grow(8.0*factor).intersection(safe)
	var touch_top := clampf(safe.end.y-safe.size.y*0.34,pause_hit.end.y,left.position.y)
	var left_edge := (left.end.x+right.position.x)*0.5
	var jump_edge := clampf(safe.position.x+safe.size.x*0.53,right.end.x,jump.position.x)
	var touch_height := safe.end.y-touch_top
	var hits := {
		"left": Rect2(safe.position.x,touch_top,left_edge-safe.position.x,touch_height),
		"right": Rect2(left_edge,touch_top,jump_edge-left_edge,touch_height),
		"jump": Rect2(jump_edge,touch_top,safe.end.x-jump_edge,touch_height),
		"pause": pause_hit,
	}
	return {
		"safe": safe, "factor": factor, "menu_factor": menu_factor,
		"left": left, "right": right, "jump": jump, "pause": pause, "hits": hits,
		"meter": meter, "controls_top": bottom - height,
		"menu_center": Vector2(safe.get_center().x, minf(safe.position.y + safe.size.y * 0.42, bottom - height - 160.0 * menu_factor)),
	}
