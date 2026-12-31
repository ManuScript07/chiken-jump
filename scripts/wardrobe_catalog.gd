class_name WardrobeCatalog
extends Resource

@export var items: Array[WardrobeItem]

func of_kind(kind: WardrobeItem.Kind) -> Array[WardrobeItem]:
	var result: Array[WardrobeItem] = []
	for item in items:
		if item.kind == kind:
			result.append(item)
	return result

## The first item of a kind is free, so an unknown name falls back to it.
func pick(kind: WardrobeItem.Kind, id: String) -> WardrobeItem:
	var choice := of_kind(kind)
	for item in choice:
		if item.id == id:
			return item
	return choice[0]

## The color that a player gets for this many finished levels.
func gift_for(levels: int) -> WardrobeItem:
	for item in items:
		if item.levels > 0 and item.levels == levels:
			return item
	return null
