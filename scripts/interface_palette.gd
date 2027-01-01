class_name InterfacePalette
extends Resource

## Each colour has one meaning. See docs/DEVELOPMENT.md, "Цвета интерфейса".
@export_group("Lettering")
@export var title: Color
@export var title_side_dark: Color
@export var title_side_light: Color
@export var text: Color
## Names beside a number that matters more.
@export var caption: Color
## Records, finished levels and stars.
@export var reward: Color
@export var reward_side: Color
## Enamel under the word of a finished task. Light lettering stands on it.
@export var success: Color
## Bombs and hard mode.
@export var danger: Color
@export var letter_outline: Color
@export var letter_highlight: Color
@export var letter_side_dark: Color
@export var letter_side_light: Color

@export_group("Home relief")
@export var relief_top: Color
@export var relief_bottom: Color
@export var relief_side: Color

## Whatever the round key confirms has the color of that key.
@export_group("Action")
@export var accent: Color
@export var accent_side: Color
@export var accent_light: Color
@export var accent_deep: Color
@export var accent_text: Color
@export var locked: Color
@export var locked_side: Color
@export var locked_light: Color

@export_group("Controls")
@export var key_outline: Color
@export var key_face: Color
@export var key_side: Color
@export var pause_pressed: Color

@export_group("Meter")
@export var meter_shadow: Color
@export var meter_base: Color
@export var meter_side: Color
@export var meter_rim: Color
@export var meter_slot: Color
@export var meter_highlight: Color
@export var meter_fill: Color
@export var meter_warning: Color
@export var meter_pickup: Color

@export_group("Overlays")
@export var menu_shade: Color

@export_group("Picker")
@export var picker_heading_y := 93.0
@export var picker_title_y := 177.0
@export var picker_hint_y := 238.0
@export var picker_score_y := 274.0
@export var picker_lock_scale := 0.60
@export var picker_lock_y := 250.0
@export var picker_goal_y := 309.0

@export_group("Course trail")
@export var trail_top := 90.0
@export var trail_step := 58.0
@export var trail_socket := 17.0
@export var trail_drop := 21.0
@export var trail_star := 11.0
@export var trail_rim: Color
@export var trail_line: Color
@export var medal_base: Color
@export var medal_gold: Color
@export var medal_edge: Color
@export var medal_glint: Color
