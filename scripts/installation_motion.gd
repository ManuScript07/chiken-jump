class_name InstallationMotion
extends RefCounted

# Physics and rendering share one simulation sample. Never derive the next
# pose from an interpolated scene transform, including on restart.
class Track:
	var part: MovingPart
	var rest: Transform3D
	var previous: Transform3D
	var current: Transform3D
	var local_vertices: Dictionary[int, PackedVector3Array] = {}

	func _init(group: MovingPart) -> void:
		part = group
		rest = group.transform
		current = rest
		previous = rest

var vertices: Dictionary[int, PackedVector3Array] = {}
var _tracks: Array[Track] = []
var _root_pose: Transform3D
var _preview_time := 0.0

static func bind_scene(root: Node3D, pieces: Array[MeshInstance3D]) -> InstallationMotion:
	var motion: InstallationMotion
	for child in root.get_children():
		if not child is MovingPart:
			continue
		if motion == null:
			motion = InstallationMotion.new()
			motion._root_pose = root.transform
		var track := Track.new(child)
		for index in pieces.size():
			var piece := pieces[index] as PrimitivePiece
			if child.is_ancestor_of(piece):
				track.local_vertices[index] = PrimitiveGeometry.vertices(piece.definition(child))
		motion._tracks.append(track)
	return motion

func sample(seconds: float, reset: bool) -> void:
	for track in _tracks:
		var pose := track.part.pose_at(track.rest, seconds)
		track.previous = pose if reset else track.current
		track.current = pose
		var to_rig := _root_pose * pose
		for index in track.local_vertices:
			vertices[index] = to_rig * track.local_vertices[index]

func display(weight: float) -> void:
	for track in _tracks:
		track.part.transform = track.current if weight >= 1.0 else track.previous.interpolate_with(track.current, weight)

func preview(delta: float) -> void:
	_preview_time += delta
	for track in _tracks:
		track.part.transform = track.part.pose_at(track.rest, _preview_time)
