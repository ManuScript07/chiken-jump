class_name AuthoringTests
extends SceneTree

const DESIGN = preload("res://scripts/level_design.gd")
## The line on the wall below the name of a card.
const NAME_LINE := 280.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ",message)
	else:
		failures += 1
		printerr("FAIL: ",message)

func matches(piece: PrimitivePiece, root_node: Node3D) -> bool:
	var data := piece.definition(root_node)
	var expected := PrimitiveGeometry.vertices(data)
	var actual: PackedVector3Array = piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in actual:
		var transformed := root_node.to_local(piece.to_global(vertex))
		var found := false
		for point in expected:
			found = found or point.distance_to(transformed)<0.001
		if not found:
			return false
	return true

func _check_glyphs(value: String) -> void:
	for glyph in value:
		if glyph != " " and not PickerGlyphs.ALPHABET.contains(glyph):
			check(false, "missing picker glyph %s in %s" % [glyph, value])

## The highest point of the shadow while a card turns once in the picker.
func _reach(path: String) -> float:
	var toys: Node3D = load(path).instantiate()
	root.add_child(toys)
	var pieces: Array[MeshInstance3D] = []
	pieces.assign(PrimitivePiece.collect(toys))
	var motion := InstallationMotion.bind_scene(toys, pieces)
	var top := INF
	for turn in range(0, 360, 10):
		if motion != null:
			motion.preview(0.6)
		for piece: PrimitivePiece in pieces:
			for point in DESIGN.project_vertices(PrimitiveGeometry.vertices(piece.definition(toys)), Basis(Vector3.UP, deg_to_rad(turn)), Vector3.ZERO):
				top = minf(top, point.y)
	toys.free()
	return top

func _check_catalog() -> void:
	var ids := {}
	var groups := {}
	var threshold := 0
	var available := 0
	var locale := TranslationServer.get_locale()
	var timed := preload("res://assets/catalog/timed.tres")
	for lang in ["ru", "en"]:
		TranslationServer.set_locale(lang)
		for key in [timed.title_key, timed.hint_key, &"MODE", &"BACK", &"COURSE_COUNT", &"LOAD_FAILED"]:
			_check_glyphs(tr(key))
		_check_glyphs(tr("COURSE_SCORE").format({"count": 49, "total": 50}))
		for duration in [54321, 75432]:
			_check_glyphs(tr("RECORD") + "  " + CourseProgress.format_time(duration))
	for theme: MusicTheme in [MusicPlayer.MAIN, MusicPlayer.HARD]:
		var name := theme.stream.resource_path.get_file()
		check(absf(theme.stream.get_length() - theme.beats * 60.0 / theme.tempo) < 0.03 and theme.stream.loop, "the loop holds whole beats in " + name)
		check(theme.beats % theme.beats_per_round == 0 and theme.beats_per_round == MusicPlayer.MAIN.beats_per_round, "the chords go round in " + name)
	for chapter in GameEntry.CATALOG.chapters:
		check(not chapter.courses.is_empty() and not chapter.id.is_empty() and not groups.has(chapter.id), "unique, populated chapter " + chapter.id)
		groups[chapter.id] = true
		check(chapter.required_stars >= threshold and chapter.required_stars <= available, "star threshold reachable in one pass " + chapter.id)
		threshold = chapter.required_stars
		if threshold > 0:
			check(ResourceLoader.exists(chapter.teaser_path, "PackedScene"), "locked chapter has a teaser " + chapter.id)
		for card in chapter.courses:
			var id := card.course_id
			check(not id.is_empty() and not id.begins_with("_") and not ids.has(id), "unique persistent id " + id)
			ids[id] = true
			for lang in ["ru", "en"]:
				TranslationServer.set_locale(lang)
				for key in [card.title_key, card.hint_key, chapter.title_key]:
					check(not key.is_empty() and tr(key) != key, "localized %s %s" % [lang, key])
					_check_glyphs(tr(key))
			var mode := load(card.run_path) as RunMode
			check(mode != null and mode.card == card and not mode.is_timed() and mode.preview().resource_path == card.preview_path, "preview matches first stage " + id)
			check(_reach(card.preview_path) > NAME_LINE, "the shadow stays below the name of the card " + id)
			if mode:
				for stage in mode.stages:
					available += stage.reward()
	TranslationServer.set_locale(locale)

func _run() -> void:
	_check_catalog()
	var installation := DESIGN.create_installation()
	root.add_child(installation)
	await process_frame
	var pieces := PrimitivePiece.collect(installation)
	check(pieces.size()==DESIGN.pieces().size(),"saved scene supplies the complete runtime figure list")
	var cap: PrimitivePiece = installation.get_node("RedCrossbar")
	var stick: PrimitivePiece = installation.get_node("WoodenStick")
	var tower: PrimitivePiece = installation.get_node("BlueTower")
	var roof: PrimitivePiece = installation.get_node("RoundedRoof")
	check(is_equal_approx(cap.rotation.y,PI/2.0) and is_equal_approx(stick.rotation.y,PI/2.0),"crossbar and stick have the requested 90 degree rotation")
	check(roof.radius*2.0>tower.dimensions.x and roof.depth>tower.dimensions.z,"roof slightly overhangs both sides of the tower")
	var piece := pieces[0]
	piece.dimensions = Vector3(0.8,0.7,0.9)
	piece.position += Vector3(0.2,0.4,-0.3)
	piece.rotation = Vector3(0.2,0.6,-0.1)
	piece.scale = Vector3(0.8,1.2,0.9)
	check(matches(piece,installation),"editor size, rotation, scale and position match projected geometry")
	var group := Node3D.new()
	installation.add_child(group)
	group.transform = Transform3D(Basis.from_euler(Vector3(0.1,0.3,0)),Vector3(0.2,0.1,0.4))
	piece.reparent(group,false)
	check(matches(piece,installation),"grouped figure transforms also match the geometry source")
	var duplicate := piece.duplicate() as PrimitivePiece
	group.add_child(duplicate)
	duplicate.position += Vector3(1,0,0)
	check(PrimitivePiece.collect(installation).size()==pieces.size()+1 and matches(duplicate,installation),"duplicated figures can be assembled without changing gameplay code")
	installation.transform = Transform3D(Basis.from_euler(Vector3(0,0.2,0)).scaled(Vector3(1.1,0.9,1.0)),Vector3(0.1,0.2,0.3))
	var descriptions := DESIGN.describe_installation(installation)
	var root_pose_ok := true
	var nodes := PrimitivePiece.collect(installation)
	for i in nodes.size():
		var expected := PrimitiveGeometry.vertices(descriptions[i])
		var actual: PackedVector3Array = nodes[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in actual:
			var found := false
			for point in expected:
				found = found or point.distance_to(nodes[i].to_global(vertex))<0.001
			root_pose_ok = root_pose_ok and found
	check(root_pose_ok,"whole-layout transforms remain consistent with physical geometry")
	for path in ["res://scenes/primitives/box.tscn","res://scenes/primitives/half_cylinder.tscn","res://scenes/primitives/cylinder.tscn"]:
		var prefab: PrimitivePiece = load(path).instantiate()
		root.add_child(prefab)
		check(prefab.mesh != null,"reusable primitive scene loads: "+path)
		prefab.queue_free()
	installation.queue_free()
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
