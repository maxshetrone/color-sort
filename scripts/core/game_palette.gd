class_name GamePalette
extends RefCounted
## Central palette for the puzzle liquids and small color helpers.

const COLOR_HEX: Array[String] = [
	"#ff4d4d", # Red
	"#ff8a1e", # Orange
	"#ffd93b", # Yellow
	"#8fd64f", # Lime
	"#22c55e", # Green
	"#14c4b8", # Teal
	"#2fa8ff", # Sky
	"#3b6bff", # Blue
	"#8b5cf6", # Purple
	"#f050c8", # Magenta
	"#a9714b", # Brown
	"#8c97ad", # Slate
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
