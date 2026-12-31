class_name RandomOutfit
extends RefCounted
## What random items turn into. The outfit after the current one is chosen in
## advance, so its pictures are ready before anybody puts it on.

var _next: Dictionary[int, WardrobeItem] = {}
var _sheets := SheetKeeper.new()

## Takes the kinds that are random, each with the items it can turn into.
func prepare(choices: Dictionary[int, Array]) -> void:
	for kind: int in choices:
		if _next.get(kind) not in choices[kind]:
			_next[kind] = choices[kind].pick_random()
	_expect(choices, _next)

func take(choices: Dictionary[int, Array]) -> Dictionary[int, WardrobeItem]:
	prepare(choices)
	var taken := _next.duplicate()
	for kind: int in choices:
		_next[kind] = WardrobeCatalog.another(choices[kind], taken[kind])
	_expect(choices, taken)
	return taken

## The sheet that is put on now has to stay until the hero holds it.
func _expect(choices: Dictionary[int, Array], current: Dictionary[int, WardrobeItem]) -> void:
	var looks: Array[WardrobeItem] = []
	if choices.has(WardrobeItem.Kind.LOOK):
		looks = [current[WardrobeItem.Kind.LOOK], _next[WardrobeItem.Kind.LOOK]]
	_sheets.expect(looks)
