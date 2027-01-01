class_name PlayerOptions
extends RefCounted

const PATH := "user://options.cfg"
const WARDROBE: WardrobeCatalog = preload("res://assets/wardrobe.tres")
const SWITCHES := [&"MUSIC", &"SOUNDS", &"HAPTICS"]
## Up to version 0.3 the file held the index of one of six colors.
const FIRST_COLORS := ["mint", "berry", "honey", "sky", "lilac", "pearl"]
const SLOTS := {WardrobeItem.Kind.LOOK: "look", WardrobeItem.Kind.TRAIL: "trail", WardrobeItem.Kind.LANDING: "landing"}
var enabled := {&"MUSIC": true, &"SOUNDS": true, &"HAPTICS": true}
## Empty until the player picks one. The game follows the system until then.
var language := ""
var _worn: Dictionary[int, String] = {}
var _random := RandomOutfit.new()
var _path: String
var storage := SaveStatus.new()

func _init(path: String = PATH) -> void:
	_path = path
	var file := SaveFile.read(path)
	for key in SWITCHES:
		var value: Variant = file.get_value("enabled", key, true)
		if value is bool:
			enabled[key] = value
	var spoken: Variant = file.get_value("interface", "language", "")
	if spoken is String and spoken in TranslationServer.get_loaded_locales():
		language = spoken
	var color: Variant = file.get_value("avatar", "skin", 0)
	var known: bool = color is int and color >= 0 and color < FIRST_COLORS.size()
	for kind: int in SLOTS:
		var first: String = FIRST_COLORS[color] if kind == WardrobeItem.Kind.LOOK and known else ""
		var id: Variant = file.get_value("avatar", SLOTS[kind], first)
		_worn[kind] = WARDROBE.pick(kind, id if id is String else "").id

## Every table of strings names its own locale, so a system language without a
## table counts as the one that stands in for it.
func next_language() -> void:
	var known := TranslationServer.get_loaded_locales()
	known.sort()
	language = known[posmod(known.find(tr(&"LOCALE")) + 1, known.size())]

func worn(kind: WardrobeItem.Kind) -> WardrobeItem:
	return WARDROBE.pick(kind, _worn[kind])

## Preferences and progress can have been restored from different backups.
func reconcile(progress: CourseProgress) -> void:
	for kind: int in SLOTS:
		if not progress.owns(worn(kind)):
			wear(WARDROBE.pick(kind, ""))

func wear(item: WardrobeItem) -> void:
	_worn[item.kind] = item.id

func has_random() -> bool:
	return SLOTS.keys().any(func(kind: int) -> bool: return worn(kind).random)

## The hero of one run. A random item turns into one that the player owns.
func dress(avatar: SquareAvatar, progress: CourseProgress) -> void:
	var outfit := _outfit()
	var drawn := _random.take(_choices(outfit, progress))
	for kind: int in SLOTS:
		if outfit[kind].random:
			outfit[kind] = drawn[kind]
	avatar.wear(outfit[0], outfit[1], outfit[2])

## The hero of the wardrobe changes random items with every hop.
func show_on(stage: HeroStage, progress: CourseProgress, tried: WardrobeItem = null) -> void:
	var outfit := _outfit()
	if tried != null:
		outfit[tried.kind] = tried
	var choices := _choices(outfit, progress)
	for kind: int in choices.keys():
		# A single item would leave the hero nothing to change into.
		if choices[kind].size() < 2:
			choices.erase(kind)
	stage.dress(outfit, choices)

func _outfit() -> Array[WardrobeItem]:
	var outfit: Array[WardrobeItem] = []
	for kind: int in SLOTS:
		outfit.append(worn(kind))
	return outfit

func _choices(outfit: Array[WardrobeItem], progress: CourseProgress) -> Dictionary[int, Array]:
	var choices: Dictionary[int, Array] = {}
	for item in outfit:
		if item.random:
			choices[item.kind] = WARDROBE.owned(item.kind, progress)
	return choices

func save() -> void:
	var file := ConfigFile.new()
	for key in SWITCHES:
		file.set_value("enabled", key, enabled[key])
	if not language.is_empty():
		file.set_value("interface", "language", language)
	for kind: int in SLOTS:
		file.set_value("avatar", SLOTS[kind], _worn[kind])
	storage.write(_path, file)
