class_name RunMode
extends Resource

@export var course_id: String
@export var course_name: StringName
@export var course_hint: StringName
@export var wall_color := Color("e5bba9")
@export var floor_color := Color("ac7caa")
@export var title_key: StringName
@export var caption_key: StringName
@export var installation: PackedScene
@export var stages: Array[CourseStage]
@export var bombs: BombPattern
@export var star_phase_modifiers: Array[StarPhaseModifier] = []
@export var use_timed_layout := false
@export var timed_layout: PackedScene
## Optional continuous arcade rules for generated waves.
@export var arcade: ArcadeRules

func is_timed() -> bool:
	return stages.is_empty()

func preview() -> PackedScene:
	return installation if is_timed() else stages[0].installation
