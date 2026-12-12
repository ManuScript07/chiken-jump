extends GameEntry

# F6 on arcade_preview.tscn keeps the experiment and its records out of the main game.
func _init() -> void:
	var preview := mode_catalog[0].duplicate() as RunMode
	preview.arcade = preload("res://assets/modes/arcade_preview.tres")
	mode_catalog[0] = preview
	record = ArcadeRecord.new("user://preview_record.cfg")
	progress = CourseProgress.new("user://preview_progress.cfg")
	options = PlayerOptions.new("user://preview_options.cfg")
