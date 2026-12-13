extends SceneTree

# Use the same camera, font, lights and palette as SculptedLabel.
const Glyphs := preload("res://scripts/picker_glyphs.gd")

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var palette := GameArt.PALETTE
	for spec in [
		["title", Glyphs.ALPHABET, Glyphs.TITLE_EM, 0.22, palette.accent],
		["hint", Glyphs.ALPHABET, Glyphs.SMALL_EM, 0.15, palette.text],
		["record", Glyphs.RECORD, Glyphs.SMALL_EM, 0.15, palette.title],
	]:
		if not await _sheet(spec[0], spec[1], spec[2], spec[3], spec[4]):
			quit(1)
			return
	quit()

func _sheet(id: String, alphabet: String, em: int, depth: float, color: Color) -> bool:
	var label := SculptedLabel.new()
	label.stable_baseline = true
	label.letter_depth = depth
	root.add_child(label)
	var side := Glyphs.cell(em)
	var rows := ceili(float(alphabet.length()) / Glyphs.COLUMNS)
	var atlas := Image.create_empty(side * Glyphs.COLUMNS, side * rows, false, Image.FORMAT_RGBA8)
	for i in alphabet.length():
		label.configure(alphabet[i], em / 2.0, color)
		await RenderingServer.frame_post_draw
		var image := label.viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		var bounds := image.get_used_rect()
		var center := Vector2(image.get_width() * 0.5, label.optical_center_y() * image.get_height() / label.size.y)
		var offset := Vector2i((Vector2.ONE * side * 0.5 - center).round()) + bounds.position
		if not bounds.has_area() or not Rect2i(0,0,side,side).encloses(Rect2i(offset,bounds.size).grow(3)):
			push_error("Glyph outside cell: %s %s %s" % [alphabet[i], offset, bounds.size])
			return false
		atlas.blit_rect(image, bounds, Glyphs.origin(i,side) + offset)
	label.queue_free()
	print(id, " ", atlas.get_size())
	return atlas.save_png("res://assets/picker_%s.png" % id) == OK
