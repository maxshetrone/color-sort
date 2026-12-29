class_name GamePalette
extends RefCounted
## Central palette for the puzzle liquids and small color helpers.

const COLOR_HEX: Array[String] = [
	"#ff5d6a", # Red
	"#ff9d3f", # Orange
	"#ffe14d", # Yellow
	"#a8d94b", # Lime
	"#3fd97a", # Green
	"#4fd9d2", # Teal
	"#4fb0ff", # Sky
	"#6384ff", # Blue
	"#a56ef0", # Purple
	"#ef6fd6", # Magenta
	"#b07a54", # Brown
	"#96a2c4", # Slate
]

const COLOR_NAMES: Array[String] = [
	"Red", "Orange", "Yellow", "Lime", "Green", "Teal",
	"Sky", "Blue", "Purple", "Magenta", "Brown", "Slate",
]

static var _cache: Array[Color] = []


static func color_count() -> int:
	return COLOR_HEX.size()


static func color_for(id: int) -> Color:
	if _cache.is_empty():
		for h in COLOR_HEX:
			_cache.append(Color(h))
	return _cache[posmod(id, _cache.size())]


static func color_name(id: int) -> String:
	return COLOR_NAMES[posmod(id, COLOR_NAMES.size())]
