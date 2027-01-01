class_name ShadowField
extends Node2D

signal projection_changed(angle: float, offset: Vector3, reset_motion: bool)

const DESIGN = preload("res://scripts/level_design.gd")
const PLATFORM_COLOR := Color("40364f")
const HAZARD_COLOR := Color("b95650")

var angle := 0.0
var offset := Vector3.ZERO
var offset_x: float:
	get:
		return offset.x
	set(value):
		offset.x = value
var motion_time := 0.0
var course: CourseStage
var motion_layout: TimedLayoutPlayback
var run_session: RunSession
var _motion_depth_range := Vector2.ZERO
var projected_base_center := Vector2.ZERO
var angular_velocity := DESIGN.ROTATION_SPEED
var target_angular_velocity := DESIGN.ROTATION_SPEED
const ANGULAR_ACCELERATION := 0.28
var arcade_rig: ArcadeRig
var part_motion: InstallationMotion
var _previous_hulls: Dictionary[int, PackedVector2Array] = {}
var _moving_indices: Dictionary[int, int] = {}
var _piece_indices: Dictionary[int, int] = {}
var acceleration := ANGULAR_ACCELERATION
var speed_limit := WaveDirector.MAX_ROTATION_SPEED
var pieces: Array[Dictionary] = DESIGN.pieces()
var platform_bodies: Array[StaticBody2D] = []
var platform_shapes: Array[ConvexPolygonShape2D] = []
var _vertices: Array[PackedVector3Array] = []
var platform_motion: Dictionary = {}
var rectangles: Array[Rect2] = []
var polygons: Array[PackedVector2Array] = []
var running := true
var base_body: StaticBody2D
var base_shape: ConvexPolygonShape2D
var base_polygon := PackedVector2Array()
var _base_offset := Vector3.ZERO
## Where the shadows of the star seats are, by the number of the star.
var seats: Dictionary[int, Vector2] = {}

func _ready() -> void:
	_build_static_boundaries()
	_build_platforms()
	update_projection(true)

# Hulls are convex by construction. Reuse one physics shape per solid instead
# of asking CollisionPolygon2D to decompose and recreate it on every tick.
func _attach_hull(body: StaticBody2D) -> ConvexPolygonShape2D:
	var shape := ConvexPolygonShape2D.new()
	var node := CollisionShape2D.new()
	node.shape = shape
	body.add_child(node)
	return shape

## A trimming casts a shadow and nothing else.
static func _has_body(piece: Dictionary) -> bool:
	return piece.get("solid", true)

func _build_platforms() -> void:
	_vertices.clear()
	for index in pieces.size():
		var piece := pieces[index]
		if piece.hazard or not _has_body(piece):
			continue
		_vertices.append(DESIGN.vertices(piece))
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := _attach_hull(body)
		add_child(body)
		platform_bodies.append(body)
		_piece_indices[body.get_instance_id()] = index
		platform_shapes.append(shape)

func use_installation(definitions: Array[Dictionary]) -> void:
	for body in platform_bodies:
		remove_child(body)
		body.queue_free()
	platform_bodies.clear()
	platform_shapes.clear()
	platform_motion.clear()
	_previous_hulls.clear()
	_moving_indices.clear()
	_piece_indices.clear()
	part_motion = null
	seats.clear()
	pieces = definitions
	_build_platforms()

func _build_static_boundaries() -> void:
	base_body = StaticBody2D.new()
	base_body.collision_layer = 1
	base_body.collision_mask = 0
	base_shape = _attach_hull(base_body)
	add_child(base_body)

func _physics_process(delta: float) -> void:
	if running:
		if motion_layout != null:
			_apply_timed_motion(run_session.elapsed + delta)
		else:
			if course!=null:
				motion_time += delta
				offset = course_offset_at(motion_time)
				target_angular_velocity = course.rotation_at(motion_time)
			if arcade_rig != null:
				arcade_rig.advance(delta, self)
			# A sway is smooth by itself. A limit would push it out of its middle.
			var sways := course != null and course.sway_degrees > 0.0
			angular_velocity = target_angular_velocity if sways else move_toward(angular_velocity,target_angular_velocity,acceleration*delta)
		angle = fposmod(angle + angular_velocity * delta, TAU)
		update_projection(false)

func course_offset_at(seconds: float) -> Vector3:
	return _limit_depth(course.disk_offset_at(seconds))

func _limit_depth(value: Vector3) -> Vector3:
	value.z = clampf(value.z, _motion_depth_range.x, _motion_depth_range.y)
	return value

func _apply_timed_motion(elapsed: float) -> void:
	motion_layout.sample_platform(elapsed)
	offset = _limit_depth(motion_layout.offset)
	angular_velocity = motion_layout.rotation_speed
	target_angular_velocity = angular_velocity

func set_rotation_target(speed: float) -> void:
	target_angular_velocity = clampf(speed, -speed_limit, speed_limit)

func reset(initial_angle: float = 0.0, speed: float = DESIGN.ROTATION_SPEED) -> void:
	angle = initial_angle
	offset = Vector3.ZERO
	motion_time = 0.0
	angular_velocity = speed
	target_angular_velocity = speed
	running = true
	if motion_layout != null or (course != null and course.disk_depth > 0.0):
		_motion_depth_range = DESIGN.rig_depth_range(pieces)
	if motion_layout != null:
		_apply_timed_motion(0.0)
	update_projection(true)

func update_projection(reset_motion: bool) -> void:
	var rotation := Basis(Vector3.UP, angle)
	if offset != _base_offset or base_polygon.is_empty():
		# A turning disk keeps its outline, so only a move changes it.
		_base_offset = offset
		base_polygon = DESIGN.project_vertices(DESIGN.disk_vertices(), rotation, offset)
		base_shape.points = base_polygon
	var center := DESIGN.project_world_point(DESIGN.RIG_CENTER + offset)
	platform_motion[base_body.get_instance_id()] = Vector2.ZERO if reset_motion else center-projected_base_center
	projected_base_center = center
	if part_motion != null:
		part_motion.sample(motion_time, reset_motion, rotation, offset)
		for seat in part_motion.seats:
			seats[seat.number] = DESIGN.project_world_point(DESIGN.RIG_CENTER + offset + rotation * part_motion.seat_point(seat) * DESIGN.MODEL_SCALE)
		_previous_hulls.clear()
		if not reset_motion:
			for index in _moving_indices.values():
				if not part_motion.restarted.has(index):
					_previous_hulls[index] = polygons[index]
	rectangles.clear()
	polygons.clear()
	var platform_index := 0
	var solids := arcade_rig.vertices if arcade_rig != null else _vertices
	for i in pieces.size():
		var piece := pieces[i]
		if not _has_body(piece):
			rectangles.append(Rect2())
			polygons.append(PackedVector2Array())
			continue
		# Hazards have no body and can be added independently of the solids.
		var moving := part_motion != null and part_motion.vertices.has(i)
		var points: PackedVector3Array
		if moving:
			points = part_motion.vertices[i]
		else:
			points = DESIGN.vertices(piece) if piece.hazard else solids[platform_index]
		var polygon := DESIGN.project_vertices(points, rotation, offset)
		var rect := DESIGN.polygon_bounds(polygon)
		rectangles.append(rect)
		polygons.append(polygon)
		if piece.hazard:
			continue
		var body := platform_bodies[platform_index]
		if moving and reset_motion:
			_moving_indices[body.get_instance_id()] = i
		if arcade_rig != null:
			var active := arcade_rig.deployed(i)
			if active != (body.collision_layer != 0):
				body.collision_layer = 1 if active else 0
			if not active:
				# Keep the footprint for safe deployment. No goal or contact uses it.
				polygons[i] = PackedVector2Array()
				platform_index += 1
				continue
		var target := rect.get_center()
		var jumped := reset_motion or (moving and part_motion.restarted.has(i))
		platform_motion[body.get_instance_id()] = Vector2.ZERO if jumped else target - body.position
		body.position = target
		platform_shapes[platform_index].points = Transform2D(0.0, -target) * polygon
		if moving:
			# Publish the body origin with the hull before the player queries it.
			body.force_update_transform()
		platform_index += 1
	queue_redraw()
	projection_changed.emit(angle, offset, reset_motion)

func support_hull(body: Object) -> PackedVector2Array:
	if body == base_body:
		return base_polygon
	var index: int = _piece_indices.get(body.get_instance_id(), -1)
	return polygons[index] if index >= 0 else PackedVector2Array()

func curved_support(body: Object) -> bool:
	var index: int = _piece_indices.get(body.get_instance_id(), -1)
	return index >= 0 and pieces[index].primitive in ["half_cylinder", "cylinder"]

func grip_for(body: Object) -> float:
	if part_motion == null or not is_instance_valid(body):
		return 1.0
	return part_motion.grip_at(_moving_indices.get(body.get_instance_id(), -1))

func motion_for(body: Object, feet := Rect2()) -> Vector2:
	if body == null:
		return Vector2.ZERO
	var id := body.get_instance_id()
	var shift: Vector2 = platform_motion.get(id, Vector2.ZERO)
	if part_motion != null and feet.size.x > 0.0:
		var solid: int = _piece_indices.get(id, -1)
		if solid >= 0 and pieces[solid].belt != 0.0:
			shift.x += _belt_shift(pieces[solid])
		var index: int = _moving_indices.get(id, -1)
		if _previous_hulls.has(index):
			if part_motion.turning(index):
				shift.x = part_motion.carry(index, Vector2(feet.get_center().x, feet.end.y)).x
			var before := support_height(_previous_hulls[index], feet.position.x, feet.end.x)
			var after := support_height(polygons[index], feet.position.x + shift.x, feet.end.x + shift.x)
			if is_finite(before) and is_finite(after):
				shift.y = after - before
	return shift

## The way of a conveyor on the wall during one tick.
func _belt_shift(piece: Dictionary) -> float:
	var step := Transform3D(Basis.IDENTITY, Vector3(piece.belt * get_physics_process_delta_time(), 0.0, 0.0))
	var pose: Transform3D = piece.transform
	var turn := Basis(Vector3.UP, angle)
	return DESIGN.project_frame(pose * step, turn, offset).origin.x - DESIGN.project_frame(pose, turn, offset).origin.x

## Balances answer to the hero who stands on them.
func press(body: Object, feet: Vector2) -> void:
	if part_motion != null:
		part_motion.press(_piece_indices.get(body.get_instance_id(), -1) if is_instance_valid(body) else -1, feet)

# The highest point below a flat foot lies on a hull vertex or a clipped
# edge. At the end of a rocking beam its height can change without any
# displacement of the bounding box center.
static func support_height(hull: PackedVector2Array, left: float, right: float) -> float:
	var top := INF
	var a := hull[-1]
	for b in hull:
		if b.x >= left and b.x <= right:
			top = minf(top, b.y)
		if minf(a.x, b.x) < left and maxf(a.x, b.x) > left:
			top = minf(top, lerpf(a.y, b.y, (left - a.x) / (b.x - a.x)))
		if minf(a.x, b.x) < right and maxf(a.x, b.x) > right:
			top = minf(top, lerpf(a.y, b.y, (right - a.x) / (b.x - a.x)))
		a = b
	return top

## Does a shadow lie on this point and on everything this close to it?
func covers(point: Vector2, margin: float) -> bool:
	for way: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		if not _is_dark(point + way * margin):
			return false
	return true

func _is_dark(point: Vector2) -> bool:
	for i in polygons.size():
		if rectangles[i].has_point(point) and not polygons[i].is_empty() and Geometry2D.is_point_in_polygon(point, polygons[i]):
			return true
	return false

func touches_hazard(player_rect: Rect2) -> bool:
	for i in pieces.size():
		if pieces[i].hazard and rectangles[i].intersects(player_rect):
			var box := PackedVector2Array([player_rect.position, Vector2(player_rect.end.x, player_rect.position.y), player_rect.end, Vector2(player_rect.position.x, player_rect.end.y)])
			if not Geometry2D.intersect_polygons(polygons[i], box).is_empty():
				return true
	return false

func _draw() -> void:
	for i in polygons.size():
		if polygons[i].is_empty():
			continue
		var color := HAZARD_COLOR if pieces[i].hazard else PLATFORM_COLOR
		draw_colored_polygon(polygons[i], color)
		var outline := polygons[i].duplicate()
		outline.append(outline[0])
		draw_polyline(outline, color.lightened(0.22), 2.0, false)
