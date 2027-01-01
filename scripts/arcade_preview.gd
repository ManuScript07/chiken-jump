extends GameEntry

# F6 on arcade_preview.tscn exercises the same game with separate saves.
func _init() -> void:
	record = ArcadeRecord.new("user://preview_record.cfg")
	ghost_record = ArcadeRecord.new("user://preview_ghost_record.cfg")
	progress = CourseProgress.new("user://preview_progress.cfg")
	options = PlayerOptions.new("user://preview_options.cfg")
	journal = PlayJournal.new("user://preview_journal.cfg")
