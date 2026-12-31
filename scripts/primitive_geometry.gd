class_name PrimitiveGeometry
extends RefCounted

const ARC_SEGMENTS := 32

static func profile(piece: Dictionary) -> PackedVector2Array:
	if piece.primitive == "prism":
		return piece.outline
	var points := PackedVector2Array()
	if piece.primitive in ["half_cylinder", "cylinder"]:
		var full: bool = piece.primitive == "cylinder"
		var segments := ARC_SEGMENTS if full else ARC_SEGMENTS + 1
		for i in segments:
			var angle := (TAU if full else PI) * float(i) / ARC_SEGMENTS
			points.append(Vector2(cos(angle),sin(angle)) * float(piece.radius))
	else:
		var half: Vector2 = Vector2(piece.size.x,piece.size.y) * 0.5
		match piece.primitive:
			"ramp":
				points = PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, -half.y * 0.42)])
			"hexagon":
				for i in 6:
					points.append(Vector2.from_angle(i * TAU / 6.0) * Vector2(half.x, half.y / sin(PI / 3.0)))
			_:
				points = PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),half,Vector2(-half.x,half.y)])
	return points

static func local_vertices(piece: Dictionary) -> PackedVector3Array:
	var points := PackedVector3Array()
	var depth: float = piece.depth if piece.primitive in ["half_cylinder", "cylinder"] else piece.size.z
	for z in [-0.5,0.5]:
		for point in profile(piece):
			points.append(Vector3(point.x,point.y,z * depth))
	return points

static func transform_for(piece: Dictionary) -> Transform3D:
	if piece.has("transform"):
		return piece.transform
	var basis := Basis.from_euler(piece.get("rotation",Vector3.ZERO)).scaled(piece.get("scale",Vector3.ONE))
	return Transform3D(basis,piece.center)

static func vertices(piece: Dictionary) -> PackedVector3Array:
	var points := local_vertices(piece)
	var pose := transform_for(piece)
	for i in points.size():
		points[i] = pose * points[i]
	return points

static func mesh(piece: Dictionary) -> ArrayMesh:
	var points := local_vertices(piece)
	var count := profile(piece).size()
	var has_curved_side: bool = piece.primitive == "half_cylinder"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Match the existing winding of the double-sided shadow casters.
	for i in range(1, count - 1):
		surface.set_normal(Vector3.BACK)
		for index in [0, i + 1, i]:
			surface.add_vertex(points[index])
		surface.set_normal(Vector3.FORWARD)
		for index in [count, count + i, count + i + 1]:
			surface.add_vertex(points[index])
	for i in count:
		var next := (i + 1) % count
		var edge := points[next] - points[i]
		var face_normal := Vector3(-edge.y, edge.x, 0.0).normalized()
		var curved: bool = piece.primitive == "cylinder" or (has_curved_side and next != 0)
		for index in [i, next, next + count, i, next + count, i + count]:
			var point := points[index]
			var normal := -Vector3(point.x, point.y, 0.0).normalized() if curved else face_normal
			surface.set_normal(normal)
			surface.add_vertex(point)
	surface.index()
	return surface.commit()
