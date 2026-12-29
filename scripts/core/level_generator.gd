class_name LevelGenerator
extends RefCounted
## Generates guaranteed-solvable puzzles by starting from the solved state and
## applying randomized "reverse pours". Every reverse pour is the exact inverse
## of a legal forward pour, so the scrambled result is always solvable.


static func generate_random(seed_value: int, capacity: int, num_colors: int, empty_bottles: int, target_moves: int) -> LevelData:
	var cap: int = clampi(capacity, 2, 8)
	var colors: int = clampi(num_colors, 2, GamePalette.color_count())
	var empties: int = clampi(empty_bottles, 1, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	# Solved starting point: each color fills one bottle, plus spare empties.
	var bottles: Array = []
	for c in colors:
		var b: Array = []
		for _i in cap:
			b.append(c)
		bottles.append(b)
	for _e in empties:
		bottles.append([])

	# Scramble via reverse pours. Extra moves are allowed if the result still
	# looks too tidy (e.g. too few mixed bottles).
	var moves: int = maxi(1, target_moves)
	var needed_mixed: int = mini(3, maxi(1, colors - 1))
	var performed: int = 0
	var extra_budget: int = moves * 2
	while performed < moves or (_mixed_count(bottles) < needed_mixed and extra_budget > 0):
		if not _reverse_move(bottles, cap, rng):
			break
		performed += 1
		if performed >= moves:
			extra_budget -= 1

	var data := LevelData.new()
	data.capacity = cap
	data.bottles = bottles
	return data


static func _mixed_count(bottles: Array) -> int:
	var n: int = 0
	for b in bottles:
		var units: Array = b
		if units.size() < 2:
			continue
		var first: int = int(units[0])
		for u in units:
			if int(u) != first:
				n += 1
				break
	return n


## Performs one randomized reverse pour. Returns false if no move is possible.
static func _reverse_move(bottles: Array, cap: int, rng: RandomNumberGenerator) -> bool:
	var sources: Array[int] = []
	for i in bottles.size():
		if not (bottles[i] as Array).is_empty():
			sources.append(i)
	if sources.is_empty():
		return false
	var x: int = sources[rng.randi_range(0, sources.size() - 1)]
	var src: Array = bottles[x]
	var c: int = int(src[src.size() - 1])
	var run: int = LevelRules.top_run(src)

	# Destinations must have space and must not already show color c on top
	# (that keeps the reverse move the exact inverse of one legal forward pour).
	var candidates: Array[int] = []
	for y in bottles.size():
		if y == x:
			continue
		var dst: Array = bottles[y]
		if dst.size() >= cap:
			continue
		if not dst.is_empty() and int(dst[dst.size() - 1]) == c:
			continue
		candidates.append(y)
	if candidates.is_empty():
		return false

	var y2: int = candidates[rng.randi_range(0, candidates.size() - 1)]
	var dst2: Array = bottles[y2]
	var space: int = cap - dst2.size()
	var k: int = rng.randi_range(1, mini(run, space))
	for _i in k:
		src.pop_back()
		dst2.append(c)
	return true
