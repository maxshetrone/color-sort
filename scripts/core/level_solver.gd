class_name LevelSolver
extends RefCounted
## Depth-first graph search with canonical state hashing and move-ordering
## heuristics. Finds *a* solution (not necessarily the shortest), which is
## enough for hints and for validating levels made in the editor.

enum Status { SOLVABLE, UNSOLVABLE, UNKNOWN }


## `caps` is a single capacity (int) or an Array of per-bottle capacities.
static func solve(bottles: Array, caps: Variant, max_nodes: int = 40000) -> Dictionary:
	var start: Array = LevelRules.clone_bottles(bottles)
	if LevelRules.is_won(start):
		return {"status": Status.SOLVABLE, "moves": [], "nodes": 1}
	var nodes: Array = [{"bottles": start, "parent": -1, "move": {}}]
	var visited: Dictionary = {LevelRules.state_key(start, caps): true}
	var stack: Array[int] = [0]
	while not stack.is_empty():
		var node_index: int = stack.pop_back()
		var state: Array = nodes[node_index]["bottles"]
		var parent_move: Dictionary = nodes[node_index]["move"]
		var children: Array = []
		var count: int = state.size()
		for from_idx in count:
			if (state[from_idx] as Array).is_empty():
				continue
			for to_idx in count:
				if not LevelRules.can_pour(state, caps, from_idx, to_idx):
					continue
				if _is_pointless(state, caps, from_idx, to_idx):
					continue
				if not parent_move.is_empty() and int(parent_move["from"]) == to_idx and int(parent_move["to"]) == from_idx:
					continue
				var next: Array = LevelRules.clone_bottles(state)
				var move: Dictionary = LevelRules.apply_pour(next, caps, from_idx, to_idx)
				var key: String = LevelRules.state_key(next, caps)
				if visited.has(key):
					continue
				children.append({
					"bottles": next,
					"key": key,
					"move": move,
					"score": _move_score(state, caps, from_idx, to_idx, int(move["amount"])),
				})
		if children.size() > 1:
			children.sort_custom(_sort_children)
		# Push in reverse so the lowest-scoring child is explored first.
		for ci in range(children.size() - 1, -1, -1):
			var child: Dictionary = children[ci]
			var child_key: String = child["key"]
			if visited.has(child_key):
				continue
			visited[child_key] = true
			var new_index: int = nodes.size()
			nodes.append({"bottles": child["bottles"], "parent": node_index, "move": child["move"]})
			if LevelRules.is_won(child["bottles"]):
				return {"status": Status.SOLVABLE, "moves": _reconstruct(nodes, new_index), "nodes": nodes.size()}
			if nodes.size() >= max_nodes:
				return {"status": Status.UNKNOWN, "moves": [], "nodes": nodes.size()}
			stack.append(new_index)
	return {"status": Status.UNSOLVABLE, "moves": [], "nodes": nodes.size()}


static func _sort_children(a: Dictionary, b: Dictionary) -> bool:
	return float(a["score"]) < float(b["score"])


static func _is_pointless(state: Array, caps: Variant, from_idx: int, to_idx: int) -> bool:
	# Relocating a single-color bottle into an empty bottle is pointless with
	# equal-sized bottles, but it can be useful when the empty bottle is bigger
	# (the color can then be consolidated there).
	var src: Array = state[from_idx]
	var dst: Array = state[to_idx]
	if dst.is_empty() and LevelRules.top_run(src) == src.size():
		return LevelRules.cap_at(caps, to_idx) <= LevelRules.cap_at(caps, from_idx)
	return false


static func _move_score(state: Array, caps: Variant, from_idx: int, to_idx: int, amount: int) -> float:
	var src: Array = state[from_idx]
	var dst: Array = state[to_idx]
	var top: int = LevelRules.top_color(src)
	var src_run: int = LevelRules.top_run(src)
	var score: float = 0.0
	if dst.is_empty():
		score += 8.0
	else:
		score -= 3.0 # merging equal colors
	if amount < src_run:
		score += 4.0 # blocked by space: only a partial run moves
	var dst_all_top: bool = true
	for u in dst:
		if int(u) != top:
			dst_all_top = false
			break
	if dst_all_top and dst.size() + amount == LevelRules.cap_at(caps, to_idx):
		score -= 6.0 # completes a sorted bottle
	if amount == src_run:
		score -= 1.5
		if src.size() == src_run:
			score -= 1.5 # empties the source bottle
	return score


static func _reconstruct(nodes: Array, idx: int) -> Array:
	var moves: Array = []
	var i: int = idx
	while i > 0:
		moves.append(nodes[i]["move"])
		i = int(nodes[i]["parent"])
	moves.reverse()
	return moves
