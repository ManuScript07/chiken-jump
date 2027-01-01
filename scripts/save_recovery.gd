class_name SaveRecovery
extends Node
## Retry storage only. Replaying a game event would award the same prize twice.

const FIRST_RETRY := 2.0
const MAX_RETRY := 30.0
var notice := PickerLabel.new()
var playing := false
var _writers: Dictionary[SaveStatus, Callable] = {}
var _delay := FIRST_RETRY
var _remaining := 0.0

func _ready() -> void:
	set_process(false)
	notice.material = MenuLettering.material()
	notice.z_index = 2
	notice.hide()
	add_child(notice)

func watch(status: SaveStatus, write: Callable) -> void:
	_writers[status] = write
	status.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var pending := false
	for status in _writers:
		pending = pending or status.failed
	if pending == notice.visible:
		return
	notice.visible = pending
	set_process(pending)
	_delay = FIRST_RETRY
	_remaining = _delay
	relayout()

func relayout() -> void:
	if not notice.visible:
		return
	var safe := MobileLayout.safe_rect(get_viewport())
	var unit: float = MobileLayout.calculate(get_viewport().get_visible_rect().size, safe).factor
	var center := Vector2(safe.get_center().x, safe.end.y - 16.0 * unit)
	notice.place(tr(&"SAVE_FAILED"), center, 20.0 * unit, safe.size.x * 0.86)

func retry() -> void:
	for status in _writers:
		if status.failed:
			_writers[status].call()

func _process(delta: float) -> void:
	# Don't perform synchronous retries while the player is steering.
	if playing:
		return
	_remaining -= delta
	if _remaining <= 0.0:
		_delay = minf(MAX_RETRY, _delay * 2.0)
		_remaining = _delay
		retry()
