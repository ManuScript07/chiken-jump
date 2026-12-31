class_name AvatarTrail
extends RefCounted
## Pictures of the air trail. Every style reads the same few recorded points.

const LIFETIMES := {
	WardrobeItem.Trail.SQUARES: 0.18, WardrobeItem.Trail.RIBBON: 0.32, WardrobeItem.Trail.BUBBLES: 0.46,
	WardrobeItem.Trail.SPARKS: 0.36, WardrobeItem.Trail.FEATHERS: 0.56, WardrobeItem.Trail.RAINBOW: 0.36,
}
const RAINBOW := [Color("ff5a6e"), Color("ffa52e"), Color("ffe05c"), Color("58d68a"), Color("45b4ff"), Color("a77bff")]
const RIBBON_WIDTH := 13.0
const RAINBOW_WIDTH := 22.0
const SOFT_EDGE := 0.8

static func lifetime(item: WardrobeItem) -> float:
	return LIFETIMES[style(item)]

static func style(item: WardrobeItem) -> WardrobeItem.Trail:
	return item.style as WardrobeItem.Trail if item != null else WardrobeItem.Trail.SQUARES

static func draw(avatar: SquareAvatar) -> void:
	if avatar.trail.is_empty():
		return
	var item := avatar.trail_item
	var kind := style(item)
	if kind == WardrobeItem.Trail.RIBBON:
		_ribbon(avatar, [item.tint], RIBBON_WIDTH)
		return
	if kind == WardrobeItem.Trail.RAINBOW:
		_ribbon(avatar, RAINBOW, RAINBOW_WIDTH)
		return
	for ghost in avatar.trail:
		var left: float = ghost.life / LIFETIMES[kind]
		var point := avatar.to_local(ghost.point)
		# The number of a point gives it a fixed place in the pattern.
		var id: int = ghost.id
		match kind:
			WardrobeItem.Trail.SQUARES:
				avatar.draw_set_transform(point, ghost.angle)
				avatar.draw_rect(Rect2(-12, -12, 24, 24), Color(avatar.face, 0.24 * left))
			WardrobeItem.Trail.BUBBLES:
				if id % 2 == 0:
					continue
				var side := -1.0 if id % 4 == 1 else 1.0
				avatar.draw_set_transform(point + Vector2(side * 6.0, 7.0 - 12.0 * (1.0 - left)))
				var radius := (3.0 + id % 3) * (0.7 + 0.5 * (1.0 - left))
				avatar.draw_circle(Vector2.ZERO, radius, Color(item.tint, 0.32 * left), true, -1.0, true)
				avatar.draw_circle(Vector2.ZERO, radius, Color(item.tint.lightened(0.35), 0.95 * left), false, 1.4, true)
			WardrobeItem.Trail.SPARKS:
				var angle := id * 2.4
				avatar.draw_set_transform(point + Vector2.from_angle(angle) * (4.0 + 11.0 * (1.0 - left)), angle)
				var reach := 4.6 * left
				var glow := Color(item.tint, minf(1.0, left * 1.6))
				avatar.draw_line(Vector2.LEFT * reach, Vector2.RIGHT * reach, glow, 2.2, true)
				avatar.draw_line(Vector2.UP * reach, Vector2.DOWN * reach, glow, 2.2, true)
			WardrobeItem.Trail.FEATHERS:
				if id % 3 != 0:
					continue
				var sway := sin(left * 7.0 + id) * 5.0
				avatar.draw_set_transform(point + Vector2(sway, 16.0 * (1.0 - left)), id * 1.7 + sway * 0.12)
				var ink := Color(item.tint, minf(1.0, left * 2.2))
				var line := Color(GameArt.PALETTE.letter_outline, 0.75 * ink.a)
				var shape := _feather()
				avatar.draw_colored_polygon(shape, ink)
				shape.append(shape[0])
				avatar.draw_polyline(shape, line, 1.1, true)
				avatar.draw_line(Vector2(-7.5, 0), Vector2(3.5, 0), line, 0.9, true)
	avatar.draw_set_transform(Vector2.ZERO)

static func _feather() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-6, 0), Vector2(-2.5, -2.6), Vector2(2.5, -2.6), Vector2(6, 0), Vector2(2.5, 2.4), Vector2(-2.5, 2.4)])

## One strip with a soft edge on both sides. Shared vertices leave no seams.
static func _ribbon(avatar: SquareAvatar, bands: Array, width: float) -> void:
	var path := PackedVector2Array()
	var life := PackedFloat32Array()
	for ghost in avatar.trail:
		path.append(avatar.to_local(ghost.point))
		life.append(ghost.life / lifetime(avatar.trail_item))
	if not avatar.grounded:
		path.append(avatar.surface_offset)
		life.append(1.0)
	if path.size() < 2:
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var across := bands.size() * 2 + 2
	for i in path.size():
		var along := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var normal := along.normalized().orthogonal()
		var half := width * 0.5 * smoothstep(0.0, 0.7, life[i])
		var alpha := 0.9 * smoothstep(0.0, 0.5, life[i])
		points.append(path[i] - normal * (half + SOFT_EDGE))
		colors.append(Color(bands[0], 0.0))
		for j in bands.size():
			for edge in 2:
				points.append(path[i] + normal * lerpf(-half, half, float(j + edge) / bands.size()))
				colors.append(Color(bands[j], alpha))
		points.append(path[i] + normal * (half + SOFT_EDGE))
		colors.append(Color(bands[-1], 0.0))
		if i == 0:
			continue
		for j in across - 1:
			var a := (i - 1) * across + j
			indices.append_array([a, a + 1, a + across, a + 1, a + across + 1, a + across])
	RenderingServer.canvas_item_add_triangle_array(avatar.get_canvas_item(), indices, points, colors)
