class_name RunMode
extends Resource

@export var title_key: StringName
@export var caption_key: StringName
@export var installation: PackedScene
@export var stages: Array[CourseStage]
@export var bombs: BombPattern
@export var star_phase_modifiers: Array[StarPhaseModifier] = []
@export var use_timed_layout := false
@export var timed_layout: PackedScene

func is_timed() -> bool:
	return stages.is_empty()

func preview() -> PackedScene:
	return installation if is_timed() else stages[0].installation
