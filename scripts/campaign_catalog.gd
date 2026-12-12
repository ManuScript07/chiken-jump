class_name CampaignCatalog
extends Resource

@export var chapters: Array[CampaignChapter]

func all_courses() -> Array[CourseCard]:
	var cards: Array[CourseCard] = []
	for chapter in chapters:
		cards.append_array(chapter.courses)
	return cards
