class_name CubeSupport
extends RefCounted

# Resolve one contact in wall coordinates. A slide can report several bodies,
# and floor snap can keep is_on_floor() true with only a wall in the slide list.
const TIE_DISTANCE := LevelDesign.PROJECTION_STEP * 2.0
const EDGE_MARGIN := 1.0

var body: Object
var floor_axis := Vector2.UP
var normal := Vector2.UP
var offset := Vector2.ZERO
var overhanging := false
var flat_edge := false
var _error := INF

func clear() -> void:
	body = null
	floor_axis = Vector2.UP
	normal = Vector2.UP
	offset = Vector2.ZERO
	overhanging = false
	flat_edge = false
	_error = INF

func resolve(player: CharacterBody2D, field: ShadowField, bounds: Rect2) -> void:
	var previous := body
	var last_normal := normal
	var last_axis := floor_axis
	var last_offset := offset
	var last_overhang := overhanging
	var last_flat_edge := flat_edge
	clear()
	if not player.is_on_floor():
		return
	var min_up := cos(player.floor_max_angle) - 0.001
	if field == null:
		var floor_normal := player.get_floor_normal()
		if floor_normal.dot(Vector2.UP) >= min_up:
			floor_axis = floor_normal
		normal = floor_axis
		offset = normal * bounds.size.x * 0.5 * (1.0 - absf(normal.x) - absf(normal.y))
		return
	if is_instance_valid(previous):
		_consider(previous, field, bounds, player.floor_snap_length, min_up)
	for i in player.get_slide_collision_count():
		var hit := player.get_slide_collision(i)
		if hit.get_normal().dot(Vector2.UP) < min_up or hit.get_collider() == previous:
			continue
		_consider(hit.get_collider(), field, bounds, player.floor_snap_length, min_up)
	if body == null or overhanging:
		# Snap sometimes switches supports without reporting a slide. A
		# neighboring platform at the same height can also bridge a seam.
		_consider(field.base_body, field, bounds, player.floor_snap_length, min_up)
		for candidate in field.platform_bodies:
			_consider(candidate, field, bounds, player.floor_snap_length, min_up)
	if body != null and not normal.is_equal_approx(Vector2.UP):
		floor_axis = _floor_axis(player, min_up)
		flat_edge = floor_axis.is_equal_approx(Vector2.UP) and not field.curved_support(body)
		if flat_edge:
			# Keep the tilted face on the corner by lowering the center
			# vertically. A lateral offset would spring back on release.
			offset = Vector2(0.0, offset.dot(normal) / normal.y)
	if body == null and is_instance_valid(previous):
		# A slide can finish past the edge while still reporting the floor.
		# Keep the release pose for that tick without carrying the old body.
		normal = last_normal
		floor_axis = last_axis
		offset = last_offset
		overhanging = last_overhang
		flat_edge = last_flat_edge

func _floor_axis(player: CharacterBody2D, min_up: float) -> Vector2:
	# In a valley the last reported floor may be the opposite slope.
	for i in range(player.get_slide_collision_count() - 1, -1, -1):
		var hit := player.get_slide_collision(i)
		if hit.get_collider() == body and hit.get_normal().dot(Vector2.UP) >= min_up:
			return hit.get_normal()
	# A snap can have no slide collision. At the end of an arc its last
	# facet can even be too steep for a floor. Keep the resolved tangent
	# there instead of redirecting downhill speed horizontally.
	if player.get_slide_collision_count() == 0:
		var snapped_axis := player.get_floor_normal()
		if snapped_axis.dot(Vector2.UP) >= min_up and snapped_axis.dot(normal) >= cos(PI / 4.0):
			return snapped_axis
	return normal

func _consider(candidate: Object, field: ShadowField, bounds: Rect2, snap: float, min_up: float) -> void:
	if candidate == body or not is_instance_valid(candidate):
		return
	var hull := field.support_hull(candidate)
	if hull.is_empty():
		return
	var height := ShadowField.support_height(hull, bounds.position.x, bounds.end.x)
	var error := absf(height - bounds.end.y)
	if error > snap + LevelDesign.PROJECTION_STEP or error > _error + TIE_DISTANCE:
		return
	# The nearest point of a convex hull gives a continuous normal around
	# vertices and a plane normal on straight facets, including the last
	# few pixels of a curve where a centered two-sided sample cannot fit.
	var center := bounds.get_center()
	var nearest := Vector2.INF
	var best := INF
	var a := hull[-1]
	for b in hull:
		var point := Geometry2D.get_closest_point_to_segment(center, a, b)
		var distance := point.distance_squared_to(center)
		if distance < best:
			best = distance
			nearest = point
		a = b
	var axis := (center - nearest).normalized()
	if axis.dot(Vector2.UP) < min_up:
		return
	var center_height := ShadowField.support_height(hull, center.x, center.x)
	var past_tip := center_height > height + LevelDesign.PROJECTION_STEP and (
		field.curved_support(candidate) or absf(nearest.y - height) < LevelDesign.PROJECTION_STEP
	)
	var unstable := absf(center.x - nearest.x) > EDGE_MARGIN and (not is_finite(center_height) or past_tip)
	if body != null and error >= _error - TIE_DISTANCE:
		if not overhanging:
			return
		if unstable:
			# Equal-height contacts on opposite sides support both feet.
			if axis.x * normal.x < 0.0:
				overhanging = false
				normal = Vector2.UP
				offset = Vector2(0.0, height - bounds.end.y)
			return
	var half := bounds.size.x * 0.5
	# A tilted square's support radius differs from its fixed collider by
	# at most half the difference between its diagonal and side length.
	var max_correction := half * (sqrt(2.0) - 1.0) + LevelDesign.PROJECTION_STEP
	offset = axis * clampf(half - sqrt(best), -max_correction, max_correction)
	body = candidate
	normal = axis
	overhanging = unstable
	_error = error
