class_name Pathfinding
extends RefCounted

const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
	Vector2i(1, -1),
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(-1, -1),
]


static func find_path(
	map: MapGrid,
	start: Vector2i,
	goal: Vector2i,
	straight_cost: int,
	diagonal_cost: int
) -> Array[Vector2i]:
	var empty_path: Array[Vector2i] = []
	if map.is_blocked(start) or map.is_blocked(goal):
		return empty_path
	if start == goal:
		return [start]
	var open_heap: Array[Dictionary] = []
	var came_from: Dictionary = {}
	var g_scores: Dictionary = {start: 0}
	var insertion_order := 0
	var initial_h := _heuristic(start, goal, straight_cost, diagonal_cost)
	_push(open_heap, _entry(start, initial_h, 0, insertion_order))
	while not open_heap.is_empty():
		var current_entry := _pop_min(open_heap)
		var current: Vector2i = current_entry["tile"]
		if int(current_entry["g"]) != int(g_scores.get(current, -1)):
			continue
		if current == goal:
			return _reconstruct_path(came_from, current)
		for offset in NEIGHBOR_OFFSETS:
			var neighbor := current + offset
			if map.is_blocked(neighbor) or _cuts_corner(map, current, offset):
				continue
			var step_cost := (
				diagonal_cost if offset.x != 0 and offset.y != 0 else straight_cost
			)
			var candidate_g := int(g_scores[current]) + step_cost
			if candidate_g >= int(g_scores.get(neighbor, 2147483647)):
				continue
			came_from[neighbor] = current
			g_scores[neighbor] = candidate_g
			insertion_order += 1
			var candidate_f := candidate_g + _heuristic(
				neighbor, goal, straight_cost, diagonal_cost
			)
			_push(open_heap, _entry(neighbor, candidate_f, candidate_g, insertion_order))
	return empty_path


static func path_cost(path: Array[Vector2i], straight_cost: int, diagonal_cost: int) -> int:
	var total_cost := 0
	for index in range(1, path.size()):
		var delta: Vector2i = path[index] - path[index - 1]
		total_cost += diagonal_cost if delta.x != 0 and delta.y != 0 else straight_cost
	return total_cost


static func _cuts_corner(map: MapGrid, tile: Vector2i, offset: Vector2i) -> bool:
	if offset.x == 0 or offset.y == 0:
		return false
	return map.is_blocked(tile + Vector2i(offset.x, 0)) or map.is_blocked(
		tile + Vector2i(0, offset.y)
	)


static func _heuristic(
	from_tile: Vector2i, to_tile: Vector2i, straight_cost: int, diagonal_cost: int
) -> int:
	var delta := (to_tile - from_tile).abs()
	var diagonal_steps: int = mini(delta.x, delta.y)
	var straight_steps: int = maxi(delta.x, delta.y) - diagonal_steps
	return diagonal_steps * diagonal_cost + straight_steps * straight_cost


static func _reconstruct_path(came_from: Dictionary, goal: Vector2i) -> Array[Vector2i]:
	var reversed_path: Array[Vector2i] = [goal]
	var current := goal
	while came_from.has(current):
		current = came_from[current]
		reversed_path.append(current)
	reversed_path.reverse()
	return reversed_path


static func _entry(tile: Vector2i, f_score: int, g_score: int, order: int) -> Dictionary:
	return {"tile": tile, "f": f_score, "g": g_score, "order": order}


static func _push(heap: Array[Dictionary], entry: Dictionary) -> void:
	heap.append(entry)
	var child_index := heap.size() - 1
	while child_index > 0:
		var parent_index := (child_index - 1) >> 1
		if not _comes_before(heap[child_index], heap[parent_index]):
			break
		var parent := heap[parent_index]
		heap[parent_index] = heap[child_index]
		heap[child_index] = parent
		child_index = parent_index


static func _pop_min(heap: Array[Dictionary]) -> Dictionary:
	var minimum := heap[0]
	var last: Dictionary = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var parent_index := 0
		while true:
			var left_index := parent_index * 2 + 1
			var right_index := left_index + 1
			var smallest_index := parent_index
			if left_index < heap.size() and _comes_before(heap[left_index], heap[smallest_index]):
				smallest_index = left_index
			if right_index < heap.size() and _comes_before(heap[right_index], heap[smallest_index]):
				smallest_index = right_index
			if smallest_index == parent_index:
				break
			var parent := heap[parent_index]
			heap[parent_index] = heap[smallest_index]
			heap[smallest_index] = parent
			parent_index = smallest_index
	return minimum


static func _comes_before(left: Dictionary, right: Dictionary) -> bool:
	if int(left["f"]) != int(right["f"]):
		return int(left["f"]) < int(right["f"])
	if int(left["g"]) != int(right["g"]):
		return int(left["g"]) > int(right["g"])
	return int(left["order"]) < int(right["order"])
