class_name LevelData
extends RefCounted
## Plain data description of one color-sort level.
## `capacity` is the uniform bottle size (or the biggest size when
## `bottle_caps` gives individual sizes per bottle).

var level_name: String = "Untitled"
var capacity: int = 4
var bottles: Array = []
var bottle_caps: Array = [] # optional per-bottle capacities; empty = uniform `capacity`
var hidden: bool = false # hidden colors: only the top layer of each bottle is visible
var source: String = "campaign" # "campaign" | "random" | "custom" | "editor" | "daily"
var meta: Dictionary = {}


func duplicate_data() -> LevelData:
	var copy := LevelData.new()
	copy.level_name = level_name
	copy.capacity = capacity
	copy.bottles = LevelRules.clone_bottles(bottles)
	copy.bottle_caps = bottle_caps.duplicate()
	copy.hidden = hidden
	copy.source = source
	copy.meta = meta.duplicate(true)
	return copy


## Per-bottle capacities (always an Array with one entry per bottle).
func caps() -> Array:
	var out: Array = []
	if bottle_caps.size() == bottles.size():
		for c in bottle_caps:
			out.append(int(c))
	else:
		for _b in bottles:
			out.append(capacity)
	return out


func cap_of(idx: int) -> int:
	if bottle_caps.size() == bottles.size() and idx >= 0 and idx < bottle_caps.size():
		return int(bottle_caps[idx])
	return capacity


func max_cap() -> int:
	var m: int = 2
	for c in caps():
		m = maxi(m, int(c))
	return m


func is_uniform_sizes() -> bool:
	if bottle_caps.size() != bottles.size() or bottle_caps.is_empty():
		return true
	var first: int = int(bottle_caps[0])
	for c in bottle_caps:
		if int(c) != first:
			return false
	return true


func used_colors() -> Array:
	var seen: Dictionary = {}
	for b in bottles:
		for u in b:
			seen[int(u)] = true
	var keys: Array = seen.keys()
	keys.sort()
	return keys


func total_units() -> int:
	var n: int = 0
	for b in bottles:
		n += (b as Array).size()
	return n


func to_dict() -> Dictionary:
	var bs: Array = []
	for b in bottles:
		var units: Array = []
		for u in b:
			units.append(int(u))
		bs.append(units)
	var d: Dictionary = {"name": level_name, "capacity": capacity, "bottles": bs}
	if not is_uniform_sizes():
		d["bottle_caps"] = caps()
	if hidden:
		d["hidden"] = true
	return d


static func from_dict(data: Dictionary) -> LevelData:
	var ld := LevelData.new()
	ld.level_name = str(data.get("name", "Untitled"))
	ld.capacity = maxi(2, int(data.get("capacity", 4)))
	ld.hidden = bool(data.get("hidden", false))
	var raw_bottles: Variant = data.get("bottles", [])
	if raw_bottles is Array:
		for raw_b in raw_bottles:
			var units: Array = []
			if raw_b is Array:
				for u in raw_b:
					units.append(posmod(int(u), GamePalette.color_count()))
			if units.size() > ld.capacity:
				units.resize(ld.capacity)
			ld.bottles.append(units)
	# Optional per-bottle sizes.
	var raw_caps: Variant = data.get("bottle_caps", [])
	if raw_caps is Array and not ld.bottles.is_empty() and (raw_caps as Array).size() == ld.bottles.size():
		var caps_out: Array = []
		var mx: int = 2
		for c in raw_caps:
			var ci: int = maxi(2, int(c))
			caps_out.append(ci)
			mx = maxi(mx, ci)
		ld.bottle_caps = caps_out
		ld.capacity = mx
		for i in ld.bottles.size():
			while (ld.bottles[i] as Array).size() > int(caps_out[i]):
				(ld.bottles[i] as Array).pop_back()
	return ld
