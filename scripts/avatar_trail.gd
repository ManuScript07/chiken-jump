class_name AvatarTrail
extends RefCounted
## Pictures of the trail. Every style reads the same few recorded points and
## takes its variety from their numbers, so nothing is stored per particle.

const LIFETIMES := {
	WardrobeItem.Trail.SQUARES: 0.31, WardrobeItem.Trail.RIBBON: 0.62, WardrobeItem.Trail.BUBBLES: 0.95,
	WardrobeItem.Trail.SPARKS: 0.75, WardrobeItem.Trail.FEATHERS: 1.15, WardrobeItem.Trail.RAINBOW: 0.68,
	WardrobeItem.Trail.FIRE: 0.52,
}
const RAINBOW: Array[Color] = [Color("ff5a6e"), Color("ffa52e"), Color("ffe05c"), Color("58d68a"), Color("45b4ff"), Color("a77bff")]
const FLAME: Array[Color] = [Color("fff6c9"), Color("ffd23f"), Color("ff8a1e"), Color("f0402f"), Color("7a3a78")]
const RIBBON_WIDTH := 17.0
const RAINBOW_WIDTH := 27.0
const SOFT_EDGE := 0.9
## The golden angle spreads the numbers of points evenly.
const SPREAD := 2.399963

## Shared unit silhouettes. Particle size, position and tilt are transforms.
static var _glint := _star(1.0)
static var _core := _star(0.5)
static var _tongue := _drop()
static var _plume := _feather_shape()

static func lifetime(item: WardrobeItem) -> float:
	return LIFETIMES[style(item)]

static func style(item: WardrobeItem) -> WardrobeItem.Trail:
	return item.style as WardrobeItem.Trail if item != null else WardrobeItem.Trail.SQUARES

## The free trail marks jumps. The others also follow the hero on the ground.
static func follows_steps(item: WardrobeItem) -> bool:
	return style(item) != WardrobeItem.Trail.SQUARES

static func is_strip(item: WardrobeItem) -> bool:
	return style(item) in [WardrobeItem.Trail.RIBBON, WardrobeItem.Trail.RAINBOW]

static func draw(avatar: SquareAvatar) -> void:
	if avatar.trail.is_empty():
		return
	var item := avatar.trail_item
	var kind := style(item)
	match kind:
		WardrobeItem.Trail.RIBBON:
			_ribbon(avatar, item.tint)
			return
		WardrobeItem.Trail.RAINBOW:
			_strip(avatar, func(_id: int) -> Array[Color]: return RAINBOW, func(_id: int) -> float: return RAINBOW_WIDTH)
			_glitter(avatar)
			return
	for ghost in avatar.trail:
		var left: float = ghost.life / LIFETIMES[kind]
		var point := avatar.to_local(ghost.point)
		match kind:
			WardrobeItem.Trail.SQUARES:
				var half := lerpf(4.0, 11.0, left)
				avatar.draw_set_transform(point, ghost.angle)
				var square := Rect2(-half, -half, half * 2.0, half * 2.0)
				var ink := avatar.face.lerp(GameArt.PALETTE.text, 0.36)
				avatar.draw_rect(square, Color(ink, 0.66 * left))
				avatar.draw_rect(square, Color(GameArt.PALETTE.text, 0.82 * left), false, 1.1, true)
			WardrobeItem.Trail.BUBBLES:
				_bubble(avatar, point, ghost.id, left, item.tint)
			WardrobeItem.Trail.SPARKS:
				_spark(avatar, point, ghost.id, left, item.tint)
			WardrobeItem.Trail.FEATHERS:
				_feather(avatar, point, ghost.id, left, item.tint)
			WardrobeItem.Trail.FIRE:
				_flame(avatar, point, ghost.id, left)
	avatar.draw_set_transform(Vector2.ZERO)

## An even number between 0 and 1 for a point and a purpose.
static func _chance(id: int, purpose: int) -> float:
	return fposmod(sin(id * 12.9898 + purpose * 78.233) * 43758.5453, 1.0)

static func _bubble(avatar: SquareAvatar, point: Vector2, id: int, left: float, tint: Color) -> void:
	if id % 2 == 0:
		return
	var age := 1.0 - left
	var side := Vector2.from_angle(id * SPREAD) * Vector2(11, 9)
	var place := point + side + Vector2(3.0 * sin(age * 9.0 + id), -30.0 * age * age - 4.0 * age)
	var radius := lerpf(2.6, 7.6, _chance(id, 1)) * smoothstep(0.0, 0.16, age)
	avatar.draw_set_transform(place)
	# A bubble ends with a pop: a thin ring that opens.
	if left < 0.14:
		var pop := 1.0 - left / 0.14
		avatar.draw_arc(Vector2.ZERO, radius * (1.0 + 0.7 * pop), 0.0, TAU, 20, Color(tint, 1.0 - pop), 1.4, true)
		return
	avatar.draw_circle(Vector2.ZERO, radius, Color(tint, 0.26), true, -1.0, true)
	avatar.draw_circle(Vector2.ZERO, radius, tint, false, 1.5, true)
	avatar.draw_circle(Vector2(-0.36, -0.38) * radius, radius * 0.24, Color.WHITE, true, -1.0, true)

static func _spark(avatar: SquareAvatar, point: Vector2, id: int, left: float, tint: Color) -> void:
	var age := 1.0 - left
	var throw := Vector2.from_angle(id * SPREAD) * lerpf(8.0, 24.0, _chance(id, 2))
	var place := point + throw * (1.0 - left * left) + Vector2.DOWN * 26.0 * age * age
	var twinkle := 0.72 + 0.28 * sin(age * 26.0 + id)
	var reach := lerpf(4.5, 10.5, _chance(id, 3)) * twinkle * smoothstep(0.0, 0.55, left)
	if reach < 0.35:
		return
	var fade := smoothstep(0.0, 0.26, left)
	avatar.draw_set_transform(place, id * 0.7 + age * 0.7, Vector2.ONE * reach)
	avatar.draw_circle(Vector2.ZERO, 0.62, Color(tint, 0.22 * left), true, -1.0, true)
	avatar.draw_colored_polygon(_glint, Color(tint, fade))
	avatar.draw_colored_polygon(_core, Color(GameArt.PALETTE.text, fade))

static func _star(reach: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 8:
		points.append(Vector2.from_angle(i * PI / 4.0) * reach * (1.0 if i % 2 == 0 else 0.27))
	return points

static func _flame(avatar: SquareAvatar, point: Vector2, id: int, left: float) -> void:
	var age := 1.0 - left
	var place := point + Vector2.from_angle(id * SPREAD) * 6.0 + Vector2(2.4 * sin(age * 12.0 + id), -20.0 * age)
	var tone := age * (FLAME.size() - 1)
	var color := FLAME[int(tone)].lerp(FLAME[mini(int(tone) + 1, FLAME.size() - 1)], fposmod(tone, 1.0))
	var radius := lerpf(8.0, 13.0, _chance(id, 4)) * smoothstep(0.0, 0.9, left)
	if radius < 0.6:
		return
	# A drop with its tip up. The tip leans from side to side.
	var tilt := 0.35 * sin(age * 15.0 + id * 1.7)
	avatar.draw_set_transform(place, tilt, Vector2(0.88, 1.0 + 0.32 * age) * radius)
	avatar.draw_colored_polygon(_tongue, Color(color, smoothstep(0.0, 0.35, left)))
	if left > 0.5:
		avatar.draw_set_transform(place + Vector2.DOWN * radius * 0.25, tilt, Vector2(0.44, 0.56) * radius)
		avatar.draw_colored_polygon(_tongue, Color(FLAME[0], smoothstep(0.5, 0.88, left)))

static func _drop() -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(0, -2.0), Vector2(0.38, -1.28)])
	for i in 13:
		points.append(Vector2.from_angle(lerpf(-0.75, PI + 0.75, i / 12.0)))
	points.append(Vector2(-0.38, -1.28))
	return points

static func _feather(avatar: SquareAvatar, point: Vector2, id: int, left: float, tint: Color) -> void:
	if id % 4 != 0:
		return
	var age := 1.0 - left
	# It swings like a leaf: the lowest point of a swing is the fastest.
	var swing := sin(age * 8.0 + id)
	var place := point + Vector2(swing * 9.0 + 14.0 * (_chance(id, 5) - 0.5), 34.0 * age - 2.0 * absf(swing))
	var turn := -0.55 * cos(age * 8.0 + id) + (0.4 if id % 8 == 0 else -0.4) + (PI if id % 8 == 0 else 0.0)
	var alpha := smoothstep(0.0, 0.25, left)
	avatar.draw_set_transform(place, turn, Vector2.ONE * lerpf(9.0, 12.0, _chance(id, 6)))
	avatar.draw_colored_polygon(_plume[0], Color(tint, alpha))
	var line := Color(GameArt.PALETTE.letter_outline, 0.85 * alpha)
	avatar.draw_polyline(_plume[1], line, 0.1, true)
	avatar.draw_polyline(_plume[2], Color(tint.darkened(0.35), alpha), 0.09, true)

static func _feather_shape() -> Array[PackedVector2Array]:
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in 9:
		var along := i / 8.0
		var bend := 0.16 * sin(PI * along)
		var half := 0.36 * pow(maxf(0.0, sin(PI * pow(along, 0.72))), 0.8)
		upper.append(Vector2(lerpf(-1.0, 1.0, along), -bend - half))
		lower.append(Vector2(lerpf(-1.0, 1.0, along), -bend + half * 0.82))
	var spine := PackedVector2Array()
	for i in 9:
		spine.append(Vector2(lerpf(-1.32, 0.72, i / 8.0), -0.16 * sin(PI * clampf(i / 7.0, 0.0, 1.0)) + 0.05))
	var outline := upper.duplicate()
	lower.reverse()
	outline.append_array(lower.slice(1, 8))
	var fill := outline.duplicate()
	outline.append(outline[0])
	return [fill, outline, spine]

## A satin ribbon that turns over: its width swings and its sides differ.
static func _ribbon(avatar: SquareAvatar, tint: Color) -> void:
	var front: Array[Color] = [tint.lightened(0.64), tint.lightened(0.18), tint, tint]
	var back: Array[Color] = [tint, tint.lightened(0.32), tint.lightened(0.32), tint.lightened(0.65)]
	_strip(avatar, func(id: int) -> Array[Color]: return front if cos(id * 0.42) > 0.0 else back,
		func(id: int) -> float: return RIBBON_WIDTH * (0.16 + 0.84 * absf(cos(id * 0.42))))

static func _glitter(avatar: SquareAvatar) -> void:
	for ghost in avatar.trail:
		if ghost.id % 3 != 0:
			continue
		var left: float = ghost.life / LIFETIMES[WardrobeItem.Trail.RAINBOW]
		var reach := 6.5 * sin(PI * left)
		if reach > 0.35:
			var place := avatar.to_local(ghost.point) + Vector2.from_angle(ghost.id * SPREAD) * 13.0
			avatar.draw_set_transform(place, 0.0, Vector2.ONE * reach)
			avatar.draw_colored_polygon(_glint, Color.WHITE)
	avatar.draw_set_transform(Vector2.ZERO)

## The direction across the strip at each point. The upper band stays on top when
## the hero turns around. In a hop on the spot there is no upper one: the strip
## keeps its sides, so that it does not twist at the top.
static func strip_normals(path: PackedVector2Array) -> PackedVector2Array:
	var normals := PackedVector2Array()
	var normal := Vector2.DOWN
	for i in path.size():
		var along := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		if along.length_squared() > 0.01:
			var next := along.normalized().orthogonal()
			var flipped := next.dot(normal) < 0.0 if absf(next.y) < 0.05 else next.y < 0.0
			normal = -next if flipped else next
		normals.append(normal)
	return normals

## One strip with a soft edge on both sides. Shared vertices leave no seams.
static func _strip(avatar: SquareAvatar, paint: Callable, width: Callable) -> void:
	var path := PackedVector2Array()
	var life := PackedFloat32Array()
	var ids := PackedInt32Array()
	for ghost in avatar.trail:
		path.append(avatar.to_local(ghost.point))
		life.append(ghost.life / lifetime(avatar.trail_item))
		ids.append(ghost.id)
	if avatar.leaves_trail() and path[-1].distance_squared_to(avatar.surface_offset) > 0.01:
		path.append(avatar.surface_offset)
		life.append(1.0)
		ids.append(ids[-1] + 1)
	if path.size() < 2:
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var bands: int = paint.call(0).size()
	var across := bands * 2 + 2
	var normals := strip_normals(path)
	for i in path.size():
		var tones: Array[Color] = paint.call(ids[i])
		var normal := normals[i]
		var half: float = width.call(ids[i]) * 0.5 * smoothstep(0.0, 0.6, life[i])
		var alpha := 0.94 * smoothstep(0.0, 0.42, life[i])
		points.append(path[i] - normal * (half + SOFT_EDGE))
		colors.append(Color(tones[0], 0.0))
		for j in bands:
			for edge in 2:
				points.append(path[i] + normal * lerpf(-half, half, float(j + edge) / bands))
				colors.append(Color(tones[j], alpha))
		points.append(path[i] + normal * (half + SOFT_EDGE))
		colors.append(Color(tones[-1], 0.0))
		if i == 0:
			continue
		for j in across - 1:
			var a := (i - 1) * across + j
			indices.append_array([a, a + 1, a + across, a + 1, a + across + 1, a + across])
	RenderingServer.canvas_item_add_triangle_array(avatar.get_canvas_item(), indices, points, colors)
