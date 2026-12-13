extends SceneTree

const MAX_YAW := 25.0
const OUTPUT := "res://assets/star_atlas.png"
const SUPERSAMPLE := 4

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var star := StarMedallion.new()
	root.add_child(star)
	var frames := StarMedallion.ATLAS_FRAMES
	var height := StarMedallion.atlas_region(frames - 1, true).end.y
	var atlas := Image.create_empty(StarMedallion.ATLAS_WIDTH, height, false, Image.FORMAT_RGBA8)
	for small in [false, true]:
		star.viewport.size = StarMedallion.atlas_region(0, small).size * SUPERSAMPLE
		for frame in frames:
			star.model.rotation_degrees.y = lerpf(-MAX_YAW, MAX_YAW, float(frame) / (frames - 1))
			star.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var region := StarMedallion.atlas_region(frame, small)
			var sprite := _downsample(star.texture.get_image(), region.size)
			atlas.blit_rect(sprite, Rect2i(Vector2i.ZERO, region.size), region.position)
	var result := atlas.save_png(OUTPUT)
	print("Star atlas: ", OUTPUT, " (", result, ")")
	quit(result)

func _downsample(image: Image, size: Vector2i) -> Image:
	# Average covered samples before converting the transparent viewport
	# to straight alpha for CanvasItem. This keeps the rim gold at seams.
	image.resize(size.x, size.y, Image.INTERPOLATE_TRILINEAR)
	for y in size.y:
		for x in size.x:
			var c := image.get_pixel(x, y)
			if c.a > 0.0 and c.a < 1.0:
				image.set_pixel(x, y, Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a))
	return image
