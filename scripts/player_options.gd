class_name PlayerOptions
extends RefCounted

const PATH := "user://options.cfg"
const WARDROBE: WardrobeCatalog = preload("res://assets/wardrobe.tres")
const SWITCHES := [&"MUSIC", &"SOUNDS", &"HAPTICS"]
## Up to version 0.3 the file held the index of one of six colors.
const FIRST_COLORS := ["mint", "berry", "honey", "sky", "lilac", "pearl"]
const SLOTS := {WardrobeItem.Kind.LOOK: "look", WardrobeItem.Kind.TRAIL: "trail", WardrobeItem.Kind.LANDING: "landing"}
var enabled := {&"MUSIC": true, &"SOUNDS": true, &"HAPTICS": true}
var _worn: Dictionary[int, String] = {}
var _path: String

func _init(path: String = PATH) -> void:
	_path = path
	var file := SaveFile.read(path)
	for key in SWITCHES:
		var value: Variant = file.get_value("enabled", key, true)
		if value is bool:
			enabled[key] = value
	var color: Variant = file.get_value("avatar", "skin", 0)
	var known: bool = color is int and color >= 0 and color < FIRST_COLORS.size()
	for kind: int in SLOTS:
		var first: String = FIRST_COLORS[color] if kind == WardrobeItem.Kind.LOOK and known else ""
		var id: Variant = file.get_value("avatar", SLOTS[kind], first)
		_worn[kind] = WARDROBE.pick(kind, id if id is String else "").id

func worn(kind: WardrobeItem.Kind) -> WardrobeItem:
	return WARDROBE.pick(kind, _worn[kind])

func wear(item: WardrobeItem) -> void:
	_worn[item.kind] = item.id

func dress(avatar: SquareAvatar) -> void:
	avatar.wear(worn(WardrobeItem.Kind.LOOK), worn(WardrobeItem.Kind.TRAIL), worn(WardrobeItem.Kind.LANDING))

func save() -> void:
	var file := ConfigFile.new()
	for key in SWITCHES:
		file.set_value("enabled", key, enabled[key])
	for kind: int in SLOTS:
		file.set_value("avatar", SLOTS[kind], _worn[kind])
	var error := SaveFile.write(_path, file)
	if error != OK:
		push_warning("Cannot save preferences: " + error_string(error))
