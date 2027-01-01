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
	## The axes of the part on the wall, now and one tick ago.
	var frame := Transform2D.IDENTITY
	var last_frame := Transform2D.IDENTITY
	## A balance answers to the hero: where it is, how fast, where it wants to be.
	var share := 0.0
	var speed := 0.0
	var wanted := 0.0

	func _init(group: MovingPart) -> void:
		part = group
		rest = group.transform
		current = rest
		previous = rest

	func pose(seconds: float, stage: CourseStage) -> Transform3D:
		var balance := part as BalancePart
		return part.pose_at(rest, seconds, stage) if balance == null else balance.pose_for(rest, share, seconds)

	## A critically damped spring: the part gives way softly and never swings over.
	func settle(delta: float) -> void:
		var rate := 4.0 / (part as BalancePart).softness
		speed += ((wanted - share) * rate * rate - 2.0 * rate * speed) * delta
		share = clampf(share + speed * delta, -1.0, 1.0)

class Seat:
	var number: int
	var track: Track
	var place: Vector3

var vertices: Dictionary[int, PackedVector3Array] = {}
var seats: Array[Seat] = []
## Parts that have jumped to the start of their route in this tick.
var restarted: Dictionary[int, bool] = {}
## Wind and water for the parts that answer to them.
var stage: CourseStage
var _tracks: Array[Track] = []
var _owners: Dictionary[int, Track] = {}
## The other ends of the ropes.
var _partners: Dictionary[Track, Track] = {}
var _belts: Array[PrimitivePiece] = []
var _root_pose: Transform3D
var _seconds := 0.0
var _preview_time := 0.0

static func bind_scene(root: Node3D, pieces: Array[MeshInstance3D]) -> InstallationMotion:
	var motion := InstallationMotion.new()
	motion._root_pose = root.transform
	for child in root.get_children():
		if child is MovingPart:
			motion._follow(child, pieces)
		elif child is StarSeat:
			motion._seat(child, null)
	for piece: PrimitivePiece in pieces:
		if piece.belt_speed != 0.0:
			motion._belts.append(piece)
	if motion._tracks.is_empty() and motion.seats.is_empty() and motion._belts.is_empty():
		return null
	for track in motion._tracks:
		motion._find_partner(track)
	return motion

func _follow(part: MovingPart, pieces: Array[MeshInstance3D]) -> void:
	var track := Track.new(part)
	for index in pieces.size():
		var piece := pieces[index] as PrimitivePiece
		if part.is_ancestor_of(piece):
			_owners[index] = track
			if piece.solid:
				track.local_vertices[index] = PrimitiveGeometry.vertices(piece.definition(part))
	for child in part.get_children():
		if child is StarSeat:
			_seat(child, track)
	_tracks.append(track)

func _seat(node: StarSeat, track: Track) -> void:
	var seat := Seat.new()
	seat.number = node.number
	seat.track = track
	seat.place = node.position
	seats.append(seat)

func _find_partner(track: Track) -> void:
	var balance := track.part as BalancePart
	if balance == null or balance.partner.is_empty():
		return
	var other := balance.get_node(balance.partner)
	for candidate in _tracks:
		if candidate.part == other:
			_partners[track] = candidate

## The hero stands on this piece, or on nothing that moves.
func press(index: int, wall_point: Vector2) -> void:
	var loaded: Track = _owners.get(index)
	for track in _tracks:
		var balance := track.part as BalancePart
		if balance == null:
			continue
		track.wanted = balance.rest_share
		if loaded == track:
			track.wanted = balance.pressed_share(track.frame.affine_inverse() * wall_point)
		elif loaded != null and _partners.get(track) == loaded:
			track.wanted = -1.0

func sample(seconds: float, reset: bool, rotation := Basis.IDENTITY, offset := Vector3.ZERO) -> void:
	restarted.clear()
	for track in _tracks:
		if track.part is BalancePart:
			if reset:
				track.share = (track.part as BalancePart).rest_share
				track.speed = 0.0
				track.wanted = track.share
			else:
				track.settle(seconds - _seconds)
		var pose := track.pose(seconds, stage)
		var jumped := reset or track.part.starts_over(_seconds, seconds)
		track.previous = pose if jumped else track.current
		track.current = pose
		var to_rig := _root_pose * pose
		for index in track.local_vertices:
			vertices[index] = to_rig * track.local_vertices[index]
			if jumped:
				restarted[index] = true
		if track.part.turns() or track.part is BalancePart:
			track.last_frame = track.frame
			track.frame = LevelDesign.project_frame(to_rig, rotation, offset)
			if jumped:
				track.last_frame = track.frame
	_seconds = seconds

func grip_at(index: int) -> float:
	return _owners[index].part.grip if _owners.has(index) else 1.0

## A turning surface takes the feet along with the point that they stand on.
func turning(index: int) -> bool:
	return _owners.has(index) and _owners[index].part.turns()

func carry(index: int, wall_point: Vector2) -> Vector2:
	var track := _owners[index]
	return track.frame * (track.last_frame.affine_inverse() * wall_point) - wall_point

## The place of a star in the space of the disk.
func seat_point(seat: Seat) -> Vector3:
	return _root_pose * (seat.place if seat.track == null else seat.track.current * seat.place)

func display(weight: float) -> void:
	for track in _tracks:
		track.part.transform = track.current if weight >= 1.0 else track.previous.interpolate_with(track.current, weight)
	_run_belts(_seconds)

## The first moment of a stage. It is on the screen before the clock starts.
func open(value: CourseStage) -> void:
	stage = value
	sample(0.0, true)
	display(1.0)

func preview(delta: float) -> void:
	_preview_time += delta
	for track in _tracks:
		track.part.transform = track.part.pose_at(track.rest, _preview_time)
	_run_belts(_preview_time)

func _run_belts(seconds: float) -> void:
	for belt in _belts:
		belt.run_belt(seconds)
