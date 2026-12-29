class_name Campaign
extends RefCounted
## Endless campaign: level N is deterministically generated from its number,
## ramping up colors, bottle size and shuffle intensity.

const MAX_COLORS := 12


static func get_level(level_number: int) -> LevelData:
	var n: int = maxi(1, level_number)
	var num_colors: int = mini(MAX_COLORS, 3 + int(float(n - 1) / 2.0))
	var capacity: int = 4
	if n >= 6:
		var rem: int = n % 3
		if rem == 0:
			capacity = 5
		elif rem == 2:
			capacity = 3
	var empties: int = 3 if n <= 3 else 2
	var multiplier: float = 1.4 + minf(float(n), 24.0) * 0.14
	var target_moves: int = int(round(multiplier * float(num_colors * capacity)))
	var seed_value: int = n * 7919 + 104729
	var ld: LevelData = LevelGenerator.generate_random(seed_value, capacity, num_colors, empties, target_moves)
	ld.level_name = "Level %d" % n
	ld.source = "campaign"
	ld.meta = {"level": n}
	# Every 4th level from level 8 on hides every layer except the top one.
	ld.hidden = n >= 8 and (n % 4 == 0)
	return ld
