class_name RoomRenderProfile
extends Resource

@export var reference_size: Vector2i
@export var desktop_pixel_budget: int
## Maximum 3D framebuffer area at each mobile tier, in descending order.
@export var mobile_pixel_budgets: PackedInt32Array
## Only the first N tiers allocate multisample buffers for the room.
@export var mobile_msaa_tiers: int
## Reserve the full-detail room and four samples for higher-memory devices.
@export var high_memory_mib: int
## Both full and standard tiers share the same shadow atlas and filtering.
@export var shadow_filter := RenderingServer.SHADOW_QUALITY_SOFT_HIGH
@export var reduced_shadow_filter := RenderingServer.SHADOW_QUALITY_SOFT_LOW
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
		return mini(mobile_msaa_tiers, mobile_pixel_budgets.size())
	if physical_bytes < high_memory_mib * 1024 * 1024:
		return 1
	return 0

func room_msaa(requested: Viewport.MSAA, mobile_tier: int, version: int) -> Viewport.MSAA:
	# Pre-4.8 tiled OpenGL drivers can leak MSAA framebuffers (Godot #124643).
	if mobile_tier >= 0 and (version < 0x040800 or mobile_tier >= mobile_msaa_tiers):
		return Viewport.MSAA_DISABLED
	if mobile_tier >= 0 and requested > Viewport.MSAA_2X:
		return Viewport.MSAA_4X if mobile_tier == 0 else Viewport.MSAA_2X
	return requested

func shadow_quality(tier: int) -> RenderingServer.ShadowQuality:
	return shadow_filter if tier <= 1 else reduced_shadow_filter

func reference_aspect() -> float:
	return float(reference_size.x) / reference_size.y

func wall_scale(room: Vector2i) -> float:
	var density := minf(float(room.x) / reference_size.x, float(room.y) / reference_size.y)
	return clampf(density, 1.0, wall_scale_limit)

func render_size(layout: Vector2, surface: Vector2i, mobile_tier: int = -1) -> Vector2i:
	var aspect := maxf(layout.x, 1.0) / maxf(layout.y, 1.0)
	var reference_height := maxf(reference_size.y, reference_size.x / aspect)
	var reference := Vector2(aspect, 1.0) * reference_height
	if mobile_tier < 0:
		return Vector2i(_fit_budget(reference, desktop_pixel_budget).round())
	var native_height := minf(surface.y, surface.x / aspect)
	var native := Vector2(aspect, 1.0) * native_height
	if mobile_tier >= mobile_pixel_budgets.size():
		# The last step restores the original room budget, capped at the display size.
		return Vector2i(_fit_budget(reference.min(native), desktop_pixel_budget).floor()).max(Vector2i.ONE)
	return Vector2i(_fit_budget(native, mobile_pixel_budgets[mobile_tier]).floor()).max(Vector2i.ONE)

func _fit_budget(target: Vector2, pixels: int) -> Vector2:
	return target * minf(1.0, sqrt(float(pixels) / maxf(1.0, target.x * target.y)))
