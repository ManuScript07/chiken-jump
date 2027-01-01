class_name LevelDesign
extends RefCounted

const WALL_ORIGIN := Vector2(270, 600)
const SCALE := 64.0
const WALL_Z := ProjectionPlane.WALL_Z
const LIGHT_POSITION := ProjectionPlane.LIGHT_POSITION
const MODEL_SCALE := 0.4
const SHADOW_MAGNIFICATION := 1.42
## The shadow of one unit in the middle of the disk, on the wall.
const UNIT := SCALE * SHADOW_MAGNIFICATION
const DISK_RADIUS := 2.8
const DISK_HEIGHT := 0.24
const FLOOR_Y := -DISK_HEIGHT * MODEL_SCALE
# Place the compact rig on the ray to the middle of the wall baseline.
# This balances the smaller objects with a larger optical magnification.
const RIG_RAY_FRACTION := MODEL_SCALE / SHADOW_MAGNIFICATION
const RIG_CENTER := LIGHT_POSITION + (Vector3(0.0, 0.0, WALL_Z) - LIGHT_POSITION) * RIG_RAY_FRACTION
## One unit of depth on the way from the rig to the lamp.
const TO_LAMP := (LIGHT_POSITION - RIG_CENTER) / (LIGHT_POSITION.z - RIG_CENTER.z)
const WALL_CROP_Y := -70.0
const WALL_CROP_X := -30.0
const WALL_TEXTURE_SIZE := Vector2i(600, 620 - WALL_CROP_Y)
const ROTATION_SPEED := 0.16
const PLAYER_START := Vector2(44, 585)
const STAR_POSITIONS := [Vector2(150, 500), Vector2(280, 465), Vector2(410, 420)]
const PROJECTION_STEP := 0.25 # Subpixel precision on the projected wall.

const INSTALLATION_SCENE = preload("res://scenes/levels/reference_installation.tscn")
static var _pieces: Array[Dictionary] = []
static var _disk_points := PackedVector3Array()

static func create_installation() -> Node3D:
	return INSTALLATION_SCENE.instantiate()

# The saved scene is the only source of figure placement and dimensions.
static func pieces() -> Array[Dictionary]:
	if _pieces.is_empty():
		var installation := create_installation()
		_pieces = describe_installation(installation)
		installation.free()
	return _pieces.duplicate(true)

static func describe_installation(installation: Node3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in PrimitivePiece.collect(installation):
		var data := piece.definition(installation)
		data.transform = installation.transform * data.transform
		data.center = data.transform.origin
		result.append(data)
	return result

static func disk_mesh() -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = DISK_RADIUS
	cylinder.bottom_radius = DISK_RADIUS
	cylinder.height = DISK_HEIGHT
	cylinder.radial_segments = 96
	return cylinder

static func disk_vertices() -> PackedVector3Array:
	if _disk_points.is_empty():
		var points: PackedVector3Array = disk_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		# Only the two rims can lie on the projected convex hull. The mesh
		# repeats them for its normals and has more rings between them.
		var seen := {}
		for point in points:
			var on_rim := absf(point.y) > DISK_HEIGHT * 0.49 and Vector2(point.x, point.z).length() > DISK_RADIUS * 0.99
			if on_rim and not seen.has(point):
				seen[point] = true
				_disk_points.append(point - Vector3.UP * DISK_HEIGHT / 2.0)
	return _disk_points

static func projected_disk_polygon(angle: float, offset_x: float = 0.0) -> PackedVector2Array:
	return projected_disk_at(angle, Vector3.RIGHT * offset_x)

static func projected_disk_at(angle: float, offset: Vector3) -> PackedVector2Array:
	return project_vertices(disk_vertices(), Basis(Vector3.UP, angle), offset)

static func vertices(piece: Dictionary) -> PackedVector3Array:
	return PrimitiveGeometry.vertices(piece)

static func model_to_world(point: Vector3, angle: float, offset_x: float = 0.0) -> Vector3:
	return _model_to_world_at(point, angle, Vector3.RIGHT * offset_x)

static func _model_to_world_at(point: Vector3, angle: float, offset: Vector3) -> Vector3:
	return RIG_CENTER + offset + point.rotated(Vector3.UP, angle) * MODEL_SCALE

static func project_world_point(point: Vector3) -> Vector2:
	var distance := (WALL_Z - LIGHT_POSITION.z) / (point.z - LIGHT_POSITION.z)
	return wall_to_canvas(LIGHT_POSITION + (point - LIGHT_POSITION) * distance)

static func project_point(point: Vector3, angle: float, offset_x: float = 0.0) -> Vector2:
	return project_world_point(model_to_world(point, angle, offset_x))

static func projected_polygon(piece: Dictionary, angle: float, offset_x: float = 0.0) -> PackedVector2Array:
	return projected_polygon_at(piece, angle, Vector3.RIGHT * offset_x)

static func projected_polygon_at(piece: Dictionary, angle: float, offset: Vector3) -> PackedVector2Array:
	return project_vertices(vertices(piece), Basis(Vector3.UP, angle), offset)

static func project_vertices(vertices_3d: PackedVector3Array, rotation: Basis, offset: Vector3) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.resize(vertices_3d.size())
	var center := RIG_CENTER + offset
	const STEP := Vector2.ONE * PROJECTION_STEP
	for i in vertices_3d.size():
		var world := center + (rotation * vertices_3d[i]) * MODEL_SCALE
		points[i] = project_world_point(world).snapped(STEP)
	var hull := Geometry2D.convex_hull(points)
	if hull.size() > 1 and hull[0] == hull[-1]:
		hull.remove_at(hull.size() - 1)
	return hull

## The local X and Y axes of a part on the wall. It maps points of the part to
## their shadows as long as the part is thin compared to the way to the lamp.
static func project_frame(pose: Transform3D, rotation: Basis, offset: Vector3) -> Transform2D:
	var center := RIG_CENTER + offset
	var origin := project_world_point(center + rotation * pose.origin * MODEL_SCALE)
	var across := project_world_point(center + rotation * (pose * Vector3.RIGHT) * MODEL_SCALE)
	var up := project_world_point(center + rotation * (pose * Vector3.UP) * MODEL_SCALE)
	return Transform2D(across - origin, up - origin, origin)

static func projected_rect(piece: Dictionary, angle: float) -> Rect2:
	return polygon_bounds(projected_polygon(piece, angle))

static func rig_depth_range(pieces: Array[Dictionary]) -> Vector2:
	var radius_squared := DISK_RADIUS * DISK_RADIUS
	for piece in pieces:
		for vertex in vertices(piece):
			radius_squared = maxf(radius_squared, Vector2(vertex.x, vertex.z).length_squared())
	var clearance := sqrt(radius_squared) * MODEL_SCALE + 1.0 / SCALE
	return Vector2(WALL_Z + clearance - RIG_CENTER.z, LIGHT_POSITION.z - clearance - RIG_CENTER.z)

static func top_at(x: float, polygons: Array[PackedVector2Array]) -> float:
	var top := WALL_ORIGIN.y
	for polygon in polygons:
		for i in polygon.size():
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			if absf(a.x - b.x) > 0.001 and x >= minf(a.x, b.x) and x <= maxf(a.x, b.x):
				top = minf(top, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return top

static func polygon_bounds(polygon: PackedVector2Array) -> Rect2:
	var rect := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		rect = rect.expand(point)
	return rect

static func primitive_mesh(piece: Dictionary) -> ArrayMesh:
	return PrimitiveGeometry.mesh(piece)

static func wall_to_canvas(point: Vector3) -> Vector2:
	return WALL_ORIGIN + Vector2(point.x, -point.y) * SCALE

static func canvas_to_wall(point: Vector2) -> Vector3:
	return Vector3((point.x - WALL_ORIGIN.x) / SCALE, (WALL_ORIGIN.y - point.y) / SCALE, WALL_Z)
