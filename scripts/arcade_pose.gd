class_name ArcadePose
extends Resource

## Each pillar is (x, height above the disk, z) in installation space.
@export var step: Vector3
@export var bridge: Vector3
@export var tower: Vector3
@export_range(0.5, 2.0) var step_width := 1.0
@export_range(0.5, 1.1) var beam_length := 1.0
@export_range(0, 180, 1, "degrees") var beam_yaw := 90.0
@export_range(-18, 18, 1, "degrees") var tilt := 0.0
## Two independent pop-up pieces. Zero retracts the piece into the disk.
@export_range(0, 1.5, 0.01) var ramp_height := 0.0
@export_range(0, 1.8, 0.01) var prism_height := 0.0

func is_valid() -> bool:
	return minf(step.y, minf(bridge.y, tower.y)) > 0 and step_width > 0 and beam_length > 0

func pose(piece: Dictionary, support_height: float) -> Transform3D:
	var rest: Transform3D = piece.transform
	match piece.id:
		"MintRamp", "GrapePrism":
			var height := ramp_height if piece.id == "MintRamp" else prism_height
			if height <= 0.0:
				return rest
			return _pillar(piece, Vector3(rest.origin.x, height, rest.origin.z), 1.0)
		"BeigeCube":
			return _pillar(piece, step, step_width)
		"RedSupport":
			return _pillar(piece, bridge, 1.0)
		"BlueTower":
			return _pillar(piece, tower, 1.0)
		"RoundedRoof":
			return Transform3D(rest.basis, tower)
		"RedCrossbar", "WoodenStick":
			var basis := Basis(Vector3.UP, deg_to_rad(beam_yaw)) * Basis(Vector3.BACK, deg_to_rad(tilt))
			if piece.id == "WoodenStick":
				basis.x *= beam_length
			return Transform3D(basis, bridge + basis.y * (rest.origin.y - support_height))
	return rest

func _pillar(piece: Dictionary, top: Vector3, width: float) -> Transform3D:
	var scale := Vector3(width, top.y / piece.size.y, 1.0)
	return Transform3D(Basis.from_scale(scale), Vector3(top.x, top.y * 0.5, top.z))
