class_name LevelValidator
extends RefCounted
## Cheap structural validation for editor-made levels (no search involved).
## Supports bottles with individual capacities.


static func validate(level: LevelData) -> Dictionary:
	var errors: Array[String] = []
	if level.capacity < 2:
		errors.append("Bottle size must be at least 2.")
	if level.bottles.size() < 2:
		errors.append("A level needs at least 2 bottles.")
	var caps: Array = level.caps()
	var max_cap: int = 2
	for c in caps:
		max_cap = maxi(max_cap, int(c))
	var counts: Dictionary = {}
	var total: int = 0
	for i in level.bottles.size():
		var units: Array = level.bottles[i]
		var cap_i: int = int(caps[i]) if i < caps.size() else level.capacity
		if units.size() > cap_i:
			errors.append("Bottle %d holds %d layers, but its size is only %d." % [i + 1, units.size(), cap_i])
		for u in units:
			var c: int = int(u)
			counts[c] = int(counts.get(c, 0)) + 1
			total += 1
	if total == 0:
		errors.append("The level is empty. Add some colors first.")
	var keys: Array = counts.keys()
	keys.sort()
	for c in keys:
		var n: int = int(counts[c])
		if n > max_cap:
			errors.append("%s has %d layers, but the biggest bottle only holds %d." % [GamePalette.color_name(int(c)), n, max_cap])
	return {"ok": errors.is_empty(), "errors": errors, "color_counts": counts, "total": total}
