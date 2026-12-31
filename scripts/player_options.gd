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
## The last items that random ones turned into.
var _drawn: Dictionary[int, WardrobeItem] = {}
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

func has_random() -> bool:
	return SLOTS.keys().any(func(kind: int) -> bool: return worn(kind).random)

## The hero of one run. A random item turns into one that the player owns.
func dress(avatar: SquareAvatar, progress: CourseProgress) -> void:
	var outfit: Array[WardrobeItem] = []
	for kind: int in SLOTS:
		var item := worn(kind)
		if item.random:
			item = WardrobeCatalog.another(WARDROBE.owned(kind, progress), _drawn.get(kind))
			_drawn[kind] = item
		outfit.append(item)
	avatar.wear(outfit[0], outfit[1], outfit[2])

## The hero of the wardrobe changes random items with every hop.
func show_on(stage: HeroStage, progress: CourseProgress, tried: WardrobeItem = null) -> void:
	var outfit: Array[WardrobeItem] = []
	var choices: Dictionary[int, Array] = {}
	for kind: int in SLOTS:
		var item := tried if tried != null and tried.kind == kind else worn(kind)
		outfit.append(item)
		if item.random:
			var owned := WARDROBE.owned(kind, progress)
			if owned.size() > 1:
				choices[kind] = owned
	stage.dress(outfit, choices)

func save() -> void:
	var file := ConfigFile.new()
	for key in SWITCHES:
		file.set_value("enabled", key, enabled[key])
	for kind: int in SLOTS:
		file.set_value("avatar", SLOTS[kind], _worn[kind])
	var error := SaveFile.write(_path, file)
	if error != OK:
		push_warning("Cannot save preferences: " + error_string(error))
