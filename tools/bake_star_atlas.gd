extends SceneTree

const MAX_YAW := 54.0
const OUTPUT := "res://assets/star_atlas.png"

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var star := StarMedallion.new()
	root.add_child(star)
	var cell := StarMedallion.CAPTURE_SIZE
	var columns := StarMedallion.ATLAS_COLUMNS
	var frames := StarMedallion.ATLAS_FRAMES
	var rows := ceili(float(frames) / columns)
	var atlas := Image.create_empty(cell.x * columns, cell.y * rows, false, Image.FORMAT_RGBA8)
	for frame in frames:
		star.model.rotation_degrees.y = lerpf(-MAX_YAW, MAX_YAW, float(frame) / (frames - 1))
		star.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image := star.texture.get_image()
		var position := Vector2i(frame % columns, floori(float(frame) / columns)) * cell
		atlas.blit_rect(image, Rect2i(Vector2i.ZERO, cell), position)
	var result := atlas.save_png(OUTPUT)
	print("Star atlas: ", OUTPUT, " (", result, ")")
	quit(result)
