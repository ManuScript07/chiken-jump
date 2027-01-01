class_name WardrobePage
extends Control
## Items of one kind in a ring. The side keys turn it, the round key does what
## the orange word says: wear, buy or go back.

signal closed
signal worn(item: WardrobeItem)
signal bought(item: WardrobeItem)

enum Step { BACK, WEAR, BUY, CONFIRM }
const HEADINGS := {
	WardrobeItem.Kind.LOOK: &"WARDROBE_LOOK", WardrobeItem.Kind.TRAIL: &"WARDROBE_TRAIL",
	WardrobeItem.Kind.LANDING: &"WARDROBE_LANDING",
}
const SPACING := 172.0
const SIDE_SCALE := 0.56
const TURN_TIME := 0.26
const LOOK_REST := 1.5
const NEIGHBOURS := [-2, -1, 1, 2]
## Looks on each side that are ready, one more than the ring shows.
const AHEAD := 3
## Heroes that the player does not have yet wait in the shade.
const SHADED := Color(0.62, 0.62, 0.76)
## Half the way of a hero that shows a trail.
const TRAIL_TRAVEL := 42.0
## Heights at 960 units, like the pickers of modes and levels.
const HEADING_Y := 93.0
const STAGE_Y := 388.0
const NAME_Y := 520.0
const STATUS_Y := 577.0
const ACTION_Y := 652.0

var kind := WardrobeItem.Kind.LOOK
var items: Array[WardrobeItem] = []
var index := 0
var options: PlayerOptions
var progress: CourseProgress
var stage := HeroStage.new()
var neighbours: Array[SquareAvatar] = []
var heading := PickerLabel.new()
var item_name := PickerLabel.new(PickerLabel.Style.TITLE)
var status := PickerLabel.new()
var action := PickerLabel.new(PickerLabel.Style.TITLE)
var marker := SelectionMarker.new()
var confirm_key: SculptedKey
var _sheets := SheetKeeper.new()
var _asked := false
var _save_failed := false
var _scroll := 0.0
var _turn: Tween
var _center := Vector2.ZERO
var _factor := 1.0
var _coin_radius := 0.0
var _clock := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in NEIGHBOURS.size():
		var avatar := SquareAvatar.new()
		neighbours.append(avatar)
		add_child(avatar)
	stage.jump_speed = 380.0
	add_child(stage)
	var ink := MenuLettering.material()
	heading.material = ink
	status.material = ink
	item_name.material = MenuLettering.relief_material()
	action.material = MenuLettering.relief_material(MenuLettering.Role.SELECTED)
	for label: PickerLabel in [heading, item_name, status, action]:
		add_child(label)
	add_child(marker)
	hide()

func open(group: WardrobeItem.Kind, settings: PlayerOptions, results: CourseProgress) -> void:
	kind = group
	options = settings
	progress = results
	items = PlayerOptions.WARDROBE.of_kind(kind)
	index = items.find(options.worn(kind))
	_asked = false
	_scroll = 0.0
	_save_failed = false
	stage.rest_time = LOOK_REST if kind == WardrobeItem.Kind.LOOK else HeroStage.REST
	stage.travel = TRAIL_TRAVEL if kind == WardrobeItem.Kind.TRAIL else 0.0
	marker.reset()
	show()
	_dress()
	stage.restart(stage.rest_time)
	relayout()

func close() -> void:
	if _turn:
		_turn.kill()
	hide()
	marker.reset()
	for avatar in neighbours:
		avatar.character = null
	closed.emit()

## Prepares the ring of looks while the player is still on the way to it.
func stand_by(settings: PlayerOptions) -> void:
	var looks := PlayerOptions.WARDROBE.of_kind(WardrobeItem.Kind.LOOK)
	_expect_around(looks, looks.find(settings.worn(WardrobeItem.Kind.LOOK)))

func stand_down() -> void:
	_sheets.expect([])

func _expect_around(looks: Array[WardrobeItem], middle: int) -> void:
	var near: Array[WardrobeItem] = []
	for step in range(-AHEAD, AHEAD + 1):
		near.append(looks[posmod(middle + step, looks.size())])
	_sheets.expect(near)

func item() -> WardrobeItem:
	return items[index]

## The round key leads back from everything that it cannot give right now.
func step() -> Step:
	var current := item()
	if current == options.worn(kind):
		return Step.BACK
	if progress.owns(current):
		return Step.WEAR
	if current.levels > 0 or progress.coins < current.price:
		return Step.BACK
	return Step.CONFIRM if _asked else Step.BUY

func navigate(direction: int) -> void:
	_save_failed = false
	if direction != 0:
		index = posmod(index + direction, items.size())
		_asked = false
		marker.kick(direction)
		_dress()
		if kind == WardrobeItem.Kind.LOOK:
			_turn_ring(direction)
		else:
			# The hero is the same, only the effect around it changes.
			stage.hurry()
		relayout()
		return
	var current := item()
	match step():
		Step.BACK:
			close()
			return
		Step.BUY:
			_asked = true
		Step.CONFIRM:
			_asked = false
			if progress.buy(current):
				options.wear(current)
				stage.hurry()
				stage.cheer()
				bought.emit(current)
			else:
				_save_failed = true
		Step.WEAR:
			options.wear(current)
			stage.hurry()
			worn.emit(current)
	relayout()

func _turn_ring(direction: int) -> void:
	stage.restart(0.0)
	if _turn:
		_turn.kill()
	_turn = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_set_scroll(clampf(_scroll + direction, -1.5, 1.5))
	_turn.tween_method(_set_scroll, _scroll, 0.0, TURN_TIME)

func _set_scroll(value: float) -> void:
	_scroll = value
	_place_heroes()

func _dress() -> void:
	if kind == WardrobeItem.Kind.LOOK:
		_expect_around(items, index)
	options.show_on(stage, progress, item())
	for i in neighbours.size():
		neighbours[i].visible = kind == WardrobeItem.Kind.LOOK
		var look := items[posmod(index + NEIGHBOURS[i], items.size())]
		if neighbours[i].visible:
			neighbours[i].wear(look)
			neighbours[i].modulate = Color.WHITE if progress.owns(look) else SHADED

func _place_heroes() -> void:
	var zoom := HeroStage.ZOOM * _factor
	stage.position = _center + Vector2.RIGHT * _scroll * SPACING * _factor
	stage.scale = Vector2.ONE * zoom * lerpf(1.0, SIDE_SCALE, minf(1.0, absf(_scroll)))
	for i in neighbours.size():
		var away: float = NEIGHBOURS[i] + _scroll
		var size_factor := lerpf(1.0, SIDE_SCALE, minf(1.0, absf(away)))
		# Everyone stands on the same line, whatever their size is.
		neighbours[i].position = _center + Vector2(away * SPACING * _factor, HeroStage.HALF * zoom * (1.0 - size_factor))
		neighbours[i].scale = Vector2.ONE * zoom * size_factor
	queue_redraw()

func relayout() -> void:
	if not visible or options == null:
		return
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	_factor = minf(layout.menu_factor, safe.size.y / 960.0)
	# Tall screens put the group in the middle of the space above the keys.
	var spare: float = maxf(0.0, layout.controls_top - safe.position.y - 800.0 * _factor)
	var origin := Vector2(safe.get_center().x, safe.position.y + spare * 0.4)
	var width := safe.size.x - 60.0 * _factor
	var colors := GameArt.PALETTE
	_center = origin + Vector2.DOWN * STAGE_Y * _factor
	_place_heroes()
	heading.place(tr(HEADINGS[kind]), Vector2(origin.x, safe.position.y + HEADING_Y * _factor), 26.0 * _factor, width)
	var current := item()
	MenuLettering.place_row(item_name, tr(current.title_key), origin + Vector2.DOWN * NAME_Y * _factor, 48.0 * _factor, colors.text, safe.size.x - (2.0 * SelectionMarker.REACH + 24.0) * _factor)
	marker.mark(item_name)

	var now := step()
	var priced := not _save_failed and not progress.owns(current) and current.price > 0
	_coin_radius = 13.0 * _factor if priced else 0.0
	var line := origin + Vector2(-_coin_radius, STATUS_Y * _factor)
	if priced:
		MenuLettering.place_number(status, _price(current), line, 28.0 * _factor, colors.text, width)
	else:
		MenuLettering.place_row(status, _state(current), line, 28.0 * _factor, colors.text, width)
	var word: StringName = [&"BACK", &"WEAR", &"BUY", &"BUY_SURE"][now]
	MenuLettering.place_row(action, tr(word), origin + Vector2.DOWN * ACTION_Y * _factor, 40.0 * _factor, colors.accent, width)
	queue_redraw()

func _state(current: WardrobeItem) -> String:
	if _save_failed:
		return tr(&"SAVE_FAILED")
	if current == options.worn(kind):
		return tr(&"WORN")
	if progress.owns(current):
		return tr(&"OWNED")
	return tr(&"NEED_LEVELS").format({"count": progress.finished_levels(), "total": current.levels})

## A price that is still too high shows how much of it is there.
func _price(current: WardrobeItem) -> String:
	if progress.coins < current.price:
		return tr(&"COURSE_SCORE").format({"count": progress.coins, "total": current.price})
	return tr(&"PRICE").format({"count": current.price})

func _draw() -> void:
	for avatar in neighbours:
		if avatar.visible:
			HeroStage.draw_shadow(self, avatar.position + Vector2.DOWN * HeroStage.HALF * avatar.scale.y, avatar.scale.x)
	if _coin_radius > 0.0:
		var middle := status.position.y + status.digit_center_y()
		GameArt.draw_coin(self, Vector2(status.get_rect().end.x + _coin_radius, middle), _coin_radius, _clock)

func _process(delta: float) -> void:
	if not visible:
		return
	if _coin_radius > 0.0:
		_clock = fposmod(_clock + delta * CoinCount.SWAY_SPEED, TAU)
		queue_redraw()
	# The orange word goes down together with the orange key.
	if confirm_key != null:
		action.scale = Vector2.ONE * (1.0 - 0.06 * confirm_key.pressure)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()
