class_name LevelRules
extends RefCounted
## Pure rule functions for the color-sort puzzle.
## "bottles" is an Array of Arrays of color ids, bottom unit first.
## "caps" is either a single capacity (uniform bottles) or an Array of
## per-bottle capacities (variable bottle sizes).


static func clone_bottles(bottles: Array) -> Array:
	var out: Array = []
	for b in bottles:
		out.append((b as Array).duplicate())
	return out


## Returns the capacity of bottle `idx` from either an int or an Array of caps.
static func cap_at(caps: Variant, idx: int) -> int:
	if caps is Array:
		var arr: Array = caps
		if idx >= 0 and idx < arr.size():
			return int(arr[idx])
		return 2
	return int(caps)


static func top_color(bottle: Array) -> int:
	if bottle.is_empty():
		return -1
	return int(bottle[bottle.size() - 1])


static func top_run(bottle: Array) -> int:
	if bottle.is_empty():
		return 0
	var c: int = int(bottle[bottle.size() - 1])
	var n: int = 0
	var i: int = bottle.size() - 1
	while i >= 0 and int(bottle[i]) == c:
		n += 1
		i -= 1
	return n


static func can_pour(bottles: Array, caps: Variant, from_idx: int, to_idx: int) -> bool:
	if from_idx == to_idx:
		return false
	if from_idx < 0 or to_idx < 0 or from_idx >= bottles.size() or to_idx >= bottles.size():
		return false
	var src: Array = bottles[from_idx]
	var dst: Array = bottles[to_idx]
	if src.is_empty() or dst.size() >= cap_at(caps, to_idx):
		return false
	if dst.is_empty():
		return true
	return top_color(dst) == top_color(src)


static func pour_amount(bottles: Array, caps: Variant, from_idx: int, to_idx: int) -> int:
	var src: Array = bottles[from_idx]
	var dst: Array = bottles[to_idx]
	return mini(top_run(src), cap_at(caps, to_idx) - dst.size())


static func apply_pour(bottles: Array, caps: Variant, from_idx: int, to_idx: int) -> Dictionary:
	var amount: int = pour_amount(bottles, caps, from_idx, to_idx)
	if amount <= 0:
		return {}
	var src: Array = bottles[from_idx]
	var dst: Array = bottles[to_idx]
	var color: int = top_color(src)
	for _i in amount:
		src.pop_back()
		dst.append(color)
	return {"from": from_idx, "to": to_idx, "color": color, "amount": amount}


static func undo_pour(bottles: Array, move: Dictionary) -> void:
	var src: Array = bottles[int(move["from"])]
	var dst: Array = bottles[int(move["to"])]
	var color: int = int(move["color"])
	var amount: int = int(move["amount"])
	for _i in amount:
		dst.pop_back()
		src.append(color)


static func is_uniform(bottle: Array) -> bool:
	if bottle.is_empty():
		return true
	var c: int = int(bottle[0])
	for u in bottle:
		if int(u) != c:
			return false
	return true


static func is_won(bottles: Array) -> bool:
	var seen: Dictionary = {}
	for b in bottles:
		if (b as Array).is_empty():
			continue
		var c: int = int(b[0])
		for u in b:
			if int(u) != c:
				return false
		if seen.has(c):
			return false
		seen[c] = true
	return true


## Canonical key of a state. Bottles are interchangeable only when their
## capacities are: pass per-bottle `caps` so that unequal bottle sizes are
## encoded in the key (bottles with different sizes are not interchangeable).
static func state_key(bottles: Array, caps: Variant = null) -> String:
	var use_caps: bool = false
	if caps is Array:
		var arr: Array = caps
		if arr.size() == bottles.size() and arr.size() > 0:
			var first: int = int(arr[0])
			use_caps = false
			for c in arr:
				if int(c) != first:
					use_caps = true
					break
	var parts := PackedStringArray()
	for i in bottles.size():
		var b: Array = bottles[i]
		var s: String = ""
		for u in b:
			s += String.chr(65 + int(u))
		if use_caps:
			s = "%02d#%s" % [int((caps as Array)[i]), s]
		parts.append(s)
	parts.sort()
	return "|".join(parts)
