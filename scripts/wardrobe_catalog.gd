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

## What a random item can turn into.
func owned(kind: WardrobeItem.Kind, progress: CourseProgress) -> Array[WardrobeItem]:
	var result: Array[WardrobeItem] = []
	for item in of_kind(kind):
		if not item.random and progress.owns(item):
			result.append(item)
	return result

## The color that a player gets for this many finished levels.
func gift_for(levels: int) -> WardrobeItem:
	for item in items:
		if item.levels > 0 and item.levels == levels:
			return item
	return null

## Never the same thing twice in a row while there is a choice.
static func another(choice: Array, previous: WardrobeItem) -> WardrobeItem:
	var rest := choice.filter(func(item: WardrobeItem) -> bool: return item != previous)
	return rest.pick_random() if not rest.is_empty() else choice[0]
