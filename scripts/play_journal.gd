class_name PlayJournal
extends RefCounted
## Where and why runs end. The file stays on the device, the game sends it nowhere.
## On the page "about us" the player can copy it as text and pass it on.

const PATH := "user://journal.cfg"
const DEVICE := "_device"
const WON := &"won"
## The player went away or started again before the end.
const LEFT := &"left"
const LOSSES: Dictionary[RunSession.EndReason, StringName] = {
	RunSession.EndReason.TIME: &"time", RunSession.EndReason.FALL: &"fall", RunSession.EndReason.CRUSH: &"crush",
	RunSession.EndReason.HAZARD: &"hazard", RunSession.EndReason.BOMB: &"bomb", RunSession.EndReason.FLOOD: &"flood",
}

var empty: bool:
	get: return _file.get_sections().is_empty()

var _path: String
var _file: ConfigFile
var _session: RunSession
var _card: CourseCard
var _stage := 0
## The time of the run when its stage began, and when it last stood still.
var _began := 0.0
var _reached := 0.0
var _open := false
var _dirty := false

func _init(path := PATH) -> void:
	_path = path
	_file = SaveFile.read(path)

## Watches every attempt of this session.
func follow(session: RunSession, card: CourseCard) -> void:
	_session = session
	_card = card
	_open = false
	session.wave_completed.connect(_on_wave_completed.unbind(1))
	session.state_changed.connect(_on_state_changed)

func _on_state_changed(state: int) -> void:
	if state == RunSession.State.RUNNING:
		if _session.elapsed == 0.0:
			close()
			_open = true
			_stage = 0
			_began = 0.0
			_reached = 0.0
		return
	_reached = _session.elapsed
	if state == RunSession.State.FINISHED and _open:
		_open = false
		if LOSSES.has(_session.end_reason):
			_note(LOSSES[_session.end_reason])
		save()

func _on_wave_completed() -> void:
	if _session.timed or not _open:
		return
	_reached = _session.elapsed
	_note(WON)
	_stage += 1

## The run is over for the player, even if nothing has ended it.
func close() -> void:
	if _open and _reached > _began:
		_note(LEFT)
	_open = false
	save()

## Once for each attempt. The victory writes the profile, so the journal waits for the result.
func save() -> void:
	if _dirty:
		_dirty = false
		SaveFile.write_later(_path, _file)

## The app goes into the background and may not come back. The file already counts
## the attempt as left. If the player returns, the next save takes that back.
func suspend() -> void:
	if not _open or _session.elapsed <= _began:
		save()
		return
	var live := _file
	var began := _began
	_file = ConfigFile.new()
	_file.parse(live.encode_to_text())
	_reached = _session.elapsed
	_note(LEFT)
	save()
	_file = live
	_began = began
	_dirty = true

func _note(outcome: StringName) -> void:
	var place := _card.course_id if _session.timed else "%s/%d" % [_card.course_id, _stage + 1]
	# Attempts on an older route say nothing about this one.
	if _read(place, &"revision") != _card.revision:
		if _file.has_section(place):
			_file.erase_section(place)
		_file.set_value(place, "revision", _card.revision)
	var time := roundi((_reached - _began) * 1000.0)
	_began = _reached
	_add(place, outcome, 1)
	_add(place, &"ms", time)
	if outcome == WON:
		_add(place, &"won_ms", time)
	elif _session.timed and outcome != LEFT:
		_add(place, &"stars", _session.total_stars)
	_dirty = true

## How the device kept up with this version: frames in every minute of the longest
## session, and the clock against the music.
func note_device(frames: FramePace, clock: float) -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	if str(_file.get_value(DEVICE, "version", "")) != version:
		if _file.has_section(DEVICE):
			_file.erase_section(DEVICE)
		_file.set_value(DEVICE, "version", version)
	var minutes := frames.by_minute()
	var longest: Variant = _file.get_value(DEVICE, "frames", [])
	if longest is not Array or minutes.size() >= longest.size():
		_file.set_value(DEVICE, "frames", minutes)
		_file.set_value(DEVICE, "late", frames.late_share())
	_file.set_value(DEVICE, "clock_low", minf(clock, _share(&"clock_low", clock)))
	_file.set_value(DEVICE, "clock_high", maxf(clock, _share(&"clock_high", clock)))

func _share(key: StringName, fallback: float) -> float:
	var value: Variant = _file.get_value(DEVICE, key, fallback)
	return value if value is float else fallback

func _read(place: String, key: StringName) -> int:
	var value: Variant = _file.get_value(place, key, 0)
	return value if value is int else 0

func _add(place: String, key: StringName, amount: int) -> void:
	_file.set_value(place, key, _read(place, key) + amount)

## Plain text with the identifiers and revisions of the levels, the same in every language.
func report() -> String:
	var lines := PackedStringArray([
		"Chiken Jump %s, %s %s, %d Hz" % [ProjectSettings.get_setting("application/config/version"), OS.get_name(), OS.get_model_name(), roundi(FramePace.screen_rate())],
	])
	if _file.has_section(DEVICE):
		lines.append("frames per second by minute: %s, late %.1f %%" % [_file.get_value(DEVICE, "frames", []), 100.0 * _share(&"late", 0.0)])
		lines.append("clock against music: %.2f-%.2f" % [_share(&"clock_low", 1.0), _share(&"clock_high", 1.0)])
	for place in _file.get_sections():
		if place != DEVICE:
			lines.append(_describe(place))
	return "\n".join(lines)

func _describe(place: String) -> String:
	var parts := PackedStringArray()
	var won := _read(place, WON)
	if won > 0:
		parts.append("won %d in %.1f s" % [won, _read(place, &"won_ms") / 1000.0 / won])
	for outcome: StringName in LOSSES.values() + [LEFT]:
		if _read(place, outcome) > 0:
			parts.append("%s %d" % [outcome, _read(place, outcome)])
	if _read(place, &"stars") > 0:
		parts.append("stars %d" % _read(place, &"stars"))
	parts.append("%.0f s in all" % (_read(place, &"ms") / 1000.0))
	return "%s r%d: %s" % [place, _read(place, &"revision"), ", ".join(parts)]
