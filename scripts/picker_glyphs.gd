class_name PickerGlyphs
extends RefCounted

## Shared by the offline baker and the picker. Each cell is centered on
## the visible body of a lowercase letter, including the depth of the face.
const ALPHABET := "абвгдеёжзийклмнопрстуфхцчшщъыьэюяabcdefghijklmnopqrstuvwxyz0123456789/.,:?!'-"
const RECORD := "рекодсrecords0123456789.,:"
const COLUMNS := 10
const CELL_EM := 1.18
const TITLE_EM := 120
const SMALL_EM := 88

static func cell(em: int) -> int:
	return ceili(CELL_EM * em)

static func origin(index: int, side: int) -> Vector2i:
	return Vector2i(index % COLUMNS, index / COLUMNS) * side
