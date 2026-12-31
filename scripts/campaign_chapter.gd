class_name CampaignChapter
extends Resource

@export var id: String
@export var title_key: StringName
@export_range(0, 1000000) var required_stars := 0
@export_file("*.tscn") var teaser_path: String
@export var courses: Array[CourseCard]
@export var theme: MusicTheme

func unlocked(stars: int) -> bool:
	return stars >= required_stars
