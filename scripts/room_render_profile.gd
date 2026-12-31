class_name RoomRenderProfile
extends Resource

@export var reference_size: Vector2i
## Maximum 3D framebuffer area at each tier, in descending order.
@export var pixel_budgets: PackedInt32Array
## The last step, for a lack of memory or a long overload.
@export var fallback_pixel_budget: int
## Only the first N tiers allocate multisample buffers for the room.
@export var msaa_tiers: int
## Reserve the full-detail room and four samples for higher-memory devices.
@export var high_memory_mib: int
## Limit supersampling of the transparent gameplay layer independently of 3D.
@export_range(1.0, 2.0, 0.05) var wall_scale_limit := 1.0
@export var low_memory_mib: int
@export var target_fps: int
@export var slow_frame_factor: float
@export var sample_seconds: float
@export var settle_seconds: float
@export var slow_frame_fraction: float

func initial_tier(physical_bytes: int) -> int:
	if physical_bytes > 0 and physical_bytes <= low_memory_mib * 1024 * 1024:
		return mini(msaa_tiers, pixel_budgets.size())
	if physical_bytes < high_memory_mib * 1024 * 1024:
		return 1
	return 0

func room_msaa(requested: Viewport.MSAA, tier: int, version: int) -> Viewport.MSAA:
	# Pre-4.8 tiled OpenGL drivers can leak MSAA framebuffers (Godot #124643).
	if version < 0x040800 or tier >= msaa_tiers:
		return Viewport.MSAA_DISABLED
	if requested > Viewport.MSAA_2X:
		return Viewport.MSAA_4X if tier == 0 else Viewport.MSAA_2X
	return requested

func reference_aspect() -> float:
	return float(reference_size.x) / reference_size.y

func wall_scale(room: Vector2i) -> float:
	var density := minf(float(room.x) / reference_size.x, float(room.y) / reference_size.y)
	return clampf(density, 1.0, wall_scale_limit)

func render_size(layout: Vector2, surface: Vector2i, tier: int) -> Vector2i:
	var aspect := maxf(layout.x, 1.0) / maxf(layout.y, 1.0)
	var native_height := minf(surface.y, surface.x / aspect)
	var native := Vector2(aspect, 1.0) * native_height
	if tier >= pixel_budgets.size():
		# The last step restores the original room size, capped at the display size.
		var reference := Vector2(aspect, 1.0) * maxf(reference_size.y, reference_size.x / aspect)
		return Vector2i(_fit_budget(reference.min(native), fallback_pixel_budget).floor()).max(Vector2i.ONE)
	return Vector2i(_fit_budget(native, pixel_budgets[tier]).floor()).max(Vector2i.ONE)

func _fit_budget(target: Vector2, pixels: int) -> Vector2:
	return target * minf(1.0, sqrt(float(pixels) / maxf(1.0, target.x * target.y)))
