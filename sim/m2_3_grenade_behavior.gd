class_name M23GrenadeBehavior
extends RefCounted

static func advance(
	state: SimulationState, team_index: int, soldier_index: int, soldier: Dictionary
) -> bool:
	if soldier["status"] != "active":
		return false
	var current_tile := _position_tile(soldier["position"])
	var threat: Dictionary = {}
	for grenade in state.grenades:
		var grenade_tile: Vector2i = grenade["tile"]
		if _distance_squared(current_tile, grenade_tile) <= (
			state.behavior_rules.grenade_dodge_radius_tiles
			* state.behavior_rules.grenade_dodge_radius_tiles
		):
			threat = grenade
			break
	if threat.is_empty():
		if soldier["action"] != "dodging_grenade":
			return false
		_restore_action(state, soldier)
		return true
	if soldier["action"] != "dodging_grenade":
		soldier["resume_action"] = soldier["action"]
		soldier["resume_path"] = soldier["path"].duplicate()
		if soldier["action"] == "treating":
			soldier["resume_action"] = "rescue_assigned"
			soldier["treatment_ticks_remaining"] = state.behavior_rules.rescue_treatment_ticks
			soldier["action"] = "rescue_assigned"
	var grenade_tile: Vector2i = threat["tile"]
	var fuse_ticks: int = int(threat["ticks_remaining"])
	var budget := fuse_ticks * state.rules.test_unit_speed_per_tick
	var candidates: Array[Dictionary] = []
	var travel_tiles := int(ceil(float(budget) / 1000.0)) + 1
	var min_y := maxi(0, current_tile.y - travel_tiles)
	var max_y := mini(state.map.height - 1, current_tile.y + travel_tiles)
	var min_x := maxi(0, current_tile.x - travel_tiles)
	var max_x := mini(state.map.width - 1, current_tile.x + travel_tiles)
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var tile := Vector2i(x, y)
			if state.map.is_blocked(tile) or _occupied(state, team_index, soldier_index, tile):
				continue
			var path := Pathfinding.find_path(
				state.map, current_tile, tile,
				state.rules.straight_step_cost, state.rules.diagonal_step_cost
			)
			if path.is_empty():
				continue
			var distance := _route_distance(state, soldier["position"], path)
			var blast_distance := _distance_squared(tile, grenade_tile)
			candidates.append({
				"tile": tile, "path": path, "distance": distance,
				"blast_distance": blast_distance,
				"safe": blast_distance > state.behavior_rules.grenade_blast_radius_tiles
					* state.behavior_rules.grenade_blast_radius_tiles,
				"reachable": distance <= budget,
				"projected_position": _project_position(
					state, soldier["position"], path, budget
				),
				"path_cost": Pathfinding.path_cost(
					path, state.rules.straight_step_cost, state.rules.diagonal_step_cost
				)
			})
	var safe_candidates: Array[Dictionary] = []
	for candidate in candidates:
		if candidate["safe"] and candidate["reachable"]:
			safe_candidates.append(candidate)
	if safe_candidates.is_empty():
		candidates.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
			var left_position: Vector2i = left["projected_position"]
			var right_position: Vector2i = right["projected_position"]
			var grenade_position := state.map.tile_center(grenade_tile)
			var left_delta := left_position - grenade_position
			var right_delta := right_position - grenade_position
			var left_distance := left_delta.x * left_delta.x + left_delta.y * left_delta.y
			var right_distance := right_delta.x * right_delta.x + right_delta.y * right_delta.y
			if left_distance != right_distance:
				return left_distance > right_distance
			return _row_major_before(left["tile"], right["tile"])
		)
	else:
		safe_candidates.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
			if int(left["path_cost"]) != int(right["path_cost"]):
				return int(left["path_cost"]) < int(right["path_cost"])
			if int(left["blast_distance"]) != int(right["blast_distance"]):
				return int(left["blast_distance"]) > int(right["blast_distance"])
			return _row_major_before(left["tile"], right["tile"])
		)
	var chosen: Dictionary = (
		safe_candidates[0] if not safe_candidates.is_empty()
		else candidates[0] if not candidates.is_empty() else {}
	)
	if chosen.is_empty():
		soldier["path"] = []
	else:
		var route: Array[Vector2i] = chosen["path"]
		soldier["path"] = route.slice(1)
		if route.size() == 1:
			soldier["path"] = []
			soldier["position"] = state.map.tile_center(chosen["tile"])
	if safe_candidates.is_empty():
		soldier["action"] = "dodging_grenade_fallback"
	else:
		soldier["action"] = "dodging_grenade"
	return true


static func tick_grenades(state: SimulationState) -> void:
	var remaining: Array[Dictionary] = []
	for grenade in state.grenades:
		grenade["ticks_remaining"] = int(grenade["ticks_remaining"]) - 1
		if int(grenade["ticks_remaining"]) > 0:
			remaining.append(grenade)
		else:
			_explode(state, grenade["tile"])
	state.grenades = remaining


static func _explode(state: SimulationState, center: Vector2i) -> void:
	var radius_squared: int = (
		state.behavior_rules.grenade_blast_radius_tiles
		* state.behavior_rules.grenade_blast_radius_tiles
	)
	for team_index in range(2):
		var roster: Array = state.squad if team_index == 0 else state.red_squad
		for index in range(roster.size()):
			var soldier: Dictionary = roster[index]
			if soldier["status"] != "active":
				continue
			if _distance_squared(_position_tile(soldier["position"]), center) > radius_squared:
				continue
			soldier["health"] = maxi(0, int(soldier["health"]) - state.behavior_rules.grenade_damage)
			if soldier["health"] == 0:
				M23RescueBehavior.cancel_for_order(state, team_index, index, soldier)
				if state.rng.randi_range(0, 99) < state.combat_rules.downed_chance_percent:
					soldier["status"] = "downed"
					soldier["downed_ticks_remaining"] = state.combat_rules.downed_duration_ticks
				else:
					soldier["status"] = "dead"
			roster[index] = soldier
		if team_index == 0:
			state.squad = roster
		else:
			state.red_squad = roster
	Simulation._update_winner(state)


static func _restore_action(state: SimulationState, soldier: Dictionary) -> void:
	var old_action := String(soldier["resume_action"])
	var old_path: Array = soldier["resume_path"]
	soldier["resume_action"] = ""
	soldier["resume_path"] = []
	if old_action == "treating" or old_action == "rescue_assigned":
		soldier["action"] = "rescue_assigned"
		soldier["treatment_ticks_remaining"] = state.behavior_rules.rescue_treatment_ticks
		soldier["path"] = old_path
	else:
		soldier["action"] = old_action if not old_action.is_empty() else "order"
		soldier["path"] = old_path


static func _occupied(
	state: SimulationState, own_team: int, own_index: int, tile: Vector2i
) -> bool:
	var rosters: Array[Array] = [state.squad, state.red_squad]
	for team_index in range(rosters.size()):
		for index in range(rosters[team_index].size()):
			if team_index == own_team and index == own_index:
				continue
			var soldier: Dictionary = rosters[team_index][index]
			if soldier["status"] != "dead" and _position_tile(soldier["position"]) == tile:
				return true
	return false


static func _route_distance(
	state: SimulationState, position: Vector2i, path: Array[Vector2i]
) -> int:
	var total := 0
	var previous := position
	for index in range(1, path.size()):
		var next_position := state.map.tile_center(path[index])
		var delta := next_position - previous
		total += _integer_sqrt(delta.x * delta.x + delta.y * delta.y)
		previous = next_position
	return total


static func _project_position(
	state: SimulationState,
	origin: Vector2i,
	path: Array[Vector2i],
	budget: int
) -> Vector2i:
	var position := origin
	var remaining := budget
	for index in range(1, path.size()):
		var target := state.map.tile_center(path[index])
		var delta := target - position
		var distance := _integer_sqrt(delta.x * delta.x + delta.y * delta.y)
		if distance <= remaining:
			position = target
			remaining -= distance
			continue
		if distance > 0:
			position += Vector2i(delta.x * remaining / distance, delta.y * remaining / distance)
		break
	return position


static func _integer_sqrt(value: int) -> int:
	var result := int(sqrt(float(value)))
	while (result + 1) * (result + 1) <= value:
		result += 1
	while result * result > value:
		result -= 1
	return result


static func _distance_squared(left: Vector2i, right: Vector2i) -> int:
	var delta := left - right
	return delta.x * delta.x + delta.y * delta.y


static func _position_tile(position: Vector2i) -> Vector2i:
	return Vector2i(int(position.x / 1000), int(position.y / 1000))


static func _row_major_before(left: Vector2i, right: Vector2i) -> bool:
	return left.y < right.y or (left.y == right.y and left.x < right.x)
