extends SceneTree

# Run in a graphical Godot session. Capture the same TextMesh, light and camera
# as the surrounding labels once, instead of reading back the GPU on each score.
func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var glyph := SculptedLabel.new()
	glyph.stable_baseline = true
	glyph.letter_depth = 0.32
	root.add_child(glyph)
	var characters := "0123456789/"
	var cell := Vector2i(96, 160)
	var atlas := Image.create_empty(cell.x * characters.length(), cell.y, false, Image.FORMAT_RGBA8)
	for i in characters.length():
		glyph.configure(characters[i], 48.0, GameArt.PALETTE.text)
		await RenderingServer.frame_post_draw
		var image := glyph.viewport.get_texture().get_image()
		if image == null or not image.get_used_rect().has_area() or image.get_width() > cell.x or image.get_height() > cell.y:
			push_error("Cannot bake digit " + characters[i])
			quit(1)
			return
		image.convert(Image.FORMAT_RGBA8)
		var offset := Vector2i(cell.x * i, 0) + (cell - image.get_size()) / 2
		atlas.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), offset)
	var error := atlas.save_png("res://assets/score_atlas.png")
	print("Score atlas: ", error_string(error))
	quit(error)
