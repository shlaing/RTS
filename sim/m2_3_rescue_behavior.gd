class_name M23RescueBehavior
extends RefCounted

static func advance(
	state: SimulationState,
	team_index: int,
	rescuer_index: int,
	rescuer: Dictionary,
	reserved_slots: Dictionary
) -> bool:
	if int(rescuer["suppression"]) >= state.behavior_rules.cover_resume_suppression:
		return false
	var team := "blue" if team_index == 0 else "red"
	var roster: Array = state.squad if team_index == 0 else state.red_squad
	var casualty_index := int(rescuer["rescue_target_index"])
	if String(rescuer["rescue_target_team"]) == team and casualty_index >= 0:
		if _assignment_valid(roster, casualty_index, team, rescuer_index):
			return _continue_rescue(state, team_index, rescuer_index, rescuer, casualty_index)
		clear_rescue_assignment(state, team_index, rescuer_index, rescuer)
		rescuer["action"] = "order"
		rescuer["cover_slot"] = {}
		rescuer["cover_ticks"] = 0
	if rescuer["action"] != "order" and rescuer["action"] != "in_cover":
		return false
	return _assign_nearest_casualty(
		state, team_index, rescuer_index, rescuer, roster, reserved_slots
	)


static func cancel_for_order(
	state: SimulationState, team_index: int, soldier_index: int, soldier: Dictionary
) -> void:
	clear_rescue_assignment(state, team_index, soldier_index, soldier)
	var team := "blue" if team_index == 0 else "red"
	var rescued_by_team := String(soldier["rescued_by_team"])
	var rescued_by_index := int(soldier["rescued_by_index"])
	if rescued_by_team == team and rescued_by_index >= 0:
		var roster: Array = state.squad if team_index == 0 else state.red_squad
		if rescued_by_index < roster.size():
			var rescuer: Dictionary = roster[rescued_by_index]
			rescuer["rescue_target_team"] = ""
			rescuer["rescue_target_index"] = -1
			rescuer["treatment_ticks_remaining"] = 0
			rescuer["action"] = "order"
			roster[rescued_by_index] = rescuer
			_set_team_roster(state, team_index, roster)
		soldier["rescued_by_team"] = ""
		soldier["rescued_by_index"] = -1


static func clear_rescue_assignment(
	state: SimulationState, team_index: int, rescuer_index: int, rescuer: Dictionary
) -> void:
	var target_team := String(rescuer["rescue_target_team"])
	var target_index := int(rescuer["rescue_target_index"])
	if not target_team.is_empty() and target_index >= 0:
		var target_team_index := 0 if target_team == "blue" else 1
		var roster: Array = state.squad if target_team_index == 0 else state.red_squad
		if target_index < roster.size():
			var casualty: Dictionary = roster[target_index]
			if (
				casualty["rescued_by_team"] == ("blue" if team_index == 0 else "red")
				and int(casualty["rescued_by_index"]) == rescuer_index
			):
				casualty["rescued_by_team"] = ""
				casualty["rescued_by_index"] = -1
				roster[target_index] = casualty
				_set_team_roster(state, target_team_index, roster)
	rescuer["rescue_target_team"] = ""
	rescuer["rescue_target_index"] = -1
	rescuer["treatment_ticks_remaining"] = 0


static func tick_treatments(state: SimulationState) -> void:
	for team_index in range(2):
		var roster: Array = state.squad if team_index == 0 else state.red_squad
		for rescuer_index in range(roster.size()):
			var rescuer: Dictionary = roster[rescuer_index]
			if rescuer["action"] != "treating":
				continue
			if int(rescuer["suppression"]) >= state.behavior_rules.cover_resume_suppression:
				rescuer["treatment_ticks_remaining"] = state.behavior_rules.rescue_treatment_ticks
				rescuer["action"] = "rescue_assigned"
				roster[rescuer_index] = rescuer
				continue
			rescuer["treatment_ticks_remaining"] = int(rescuer["treatment_ticks_remaining"]) - 1
			if int(rescuer["treatment_ticks_remaining"]) <= 0:
				_complete(state, team_index, rescuer_index, rescuer, roster)
			else:
				roster[rescuer_index] = rescuer
		_set_team_roster(state, team_index, roster)


static func sync_dragged(state: SimulationState) -> void:
	for team_index in range(2):
		var roster: Array = state.squad if team_index == 0 else state.red_squad
		for rescuer_index in range(roster.size()):
			var rescuer: Dictionary = roster[rescuer_index]
			if (
				rescuer["action"] != "rescue_drag"
				and not (
					String(rescuer["action"]).begins_with("dodging_grenade")
					and rescuer["resume_action"] == "rescue_drag"
				)
			):
				continue
			var casualty_index := int(rescuer["rescue_target_index"])
			if casualty_index < 0 or casualty_index >= roster.size():
				continue
			var casualty: Dictionary = roster[casualty_index]
			casualty["position"] = rescuer["position"]
			roster[casualty_index] = casualty
		_set_team_roster(state, team_index, roster)


static func _assign_nearest_casualty(
	state: SimulationState,
	team_index: int,
	rescuer_index: int,
	rescuer: Dictionary,
	roster: Array,
	reserved_slots: Dictionary
) -> bool:
	var team := "blue" if team_index == 0 else "red"
	var candidates: Array[Dictionary] = []
	for index in range(roster.size()):
		var casualty: Dictionary = roster[index]
		if index == rescuer_index or casualty["status"] != "downed":
			continue
		if not String(casualty["rescued_by_team"]).is_empty():
			continue
		var cover_slot := _best_rescue_cover(
			state, team_index, index, rescuer_index, reserved_slots
		)
		if cover_slot.is_empty():
			continue
		var approach := _approach_path(state, team_index, rescuer_index, index)
		if approach.is_empty():
			continue
		candidates.append({
			"index": index,
			"slot": cover_slot,
			"approach": approach,
			"distance": _distance_squared(rescuer["position"], casualty["position"])
		})
	candidates.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		if int(left["distance"]) != int(right["distance"]):
			return int(left["distance"]) < int(right["distance"])
		return int(left["index"]) < int(right["index"])
	)
	if candidates.is_empty():
		return false
	var chosen: Dictionary = candidates[0]
	var casualty_index := int(chosen["index"])
	var casualty: Dictionary = roster[casualty_index]
	casualty["rescued_by_team"] = team
	casualty["rescued_by_index"] = rescuer_index
	roster[casualty_index] = casualty
	_set_team_roster(state, team_index, roster)
	var slot: Dictionary = chosen["slot"]
	var old_slot: Dictionary = rescuer["cover_slot"]
	if not old_slot.is_empty():
		reserved_slots.erase(_slot_key(old_slot))
	rescuer["cover_slot"] = slot
	rescuer["cover_ticks"] = 0
	rescuer["rescue_target_team"] = team
	rescuer["rescue_target_index"] = casualty_index
	rescuer["treatment_ticks_remaining"] = state.behavior_rules.rescue_treatment_ticks
	var approach: Array[Vector2i] = chosen["approach"]
	reserved_slots[_slot_key(slot)] = "%d:%d" % [team_index, rescuer_index]
	if approach.size() <= 1:
		return _start_drag(state, team_index, rescuer_index, rescuer, casualty, slot)
	rescuer["path"] = approach.slice(1)
	rescuer["action"] = "rescue_approach"
	return true


static func _continue_rescue(
	state: SimulationState,
	team_index: int,
	rescuer_index: int,
	rescuer: Dictionary,
	casualty_index: int
) -> bool:
	var roster: Array = state.squad if team_index == 0 else state.red_squad
	var casualty: Dictionary = roster[casualty_index]
	var action := String(rescuer["action"])
	if action == "treating":
		return true
	if action == "rescue_approach":
		return _continue_approach(state, team_index, rescuer_index, rescuer, casualty)
	if action == "rescue_drag":
		return _continue_drag(state, team_index, rescuer, casualty, casualty_index)
	if action == "rescue_assigned":
		return _start_treatment_if_at_slot(state, rescuer)
	return false


static func _continue_approach(
	state: SimulationState,
	team_index: int,
	rescuer_index: int,
	rescuer: Dictionary,
	casualty: Dictionary
) -> bool:
	if not rescuer["path"].is_empty():
		return true
	if not _adjacent(rescuer["position"], casualty["position"]):
		return false
	return _start_drag(
		state, team_index, rescuer_index, rescuer, casualty, rescuer["cover_slot"]
	)


static func _continue_drag(
	state: SimulationState,
	team_index: int,
	rescuer: Dictionary,
	casualty: Dictionary,
	casualty_index: int
) -> bool:
	casualty["position"] = rescuer["position"]
	var roster: Array = state.squad if team_index == 0 else state.red_squad
	roster[casualty_index] = casualty
	_set_team_roster(state, team_index, roster)
	var slot: Dictionary = rescuer["cover_slot"]
	if rescuer["path"].is_empty() and _tile(rescuer["position"]) == slot["tile"]:
		rescuer["path"] = []
		rescuer["action"] = "treating"
		rescuer["treatment_ticks_remaining"] = state.behavior_rules.rescue_treatment_ticks
	return true


static func _start_treatment_if_at_slot(
	state: SimulationState, rescuer: Dictionary
) -> bool:
	var slot: Dictionary = rescuer["cover_slot"]
	if slot.is_empty() or _tile(rescuer["position"]) != slot["tile"]:
		return false
	rescuer["action"] = "treating"
	rescuer["treatment_ticks_remaining"] = state.behavior_rules.rescue_treatment_ticks
	return true


static func _start_drag(
	state: SimulationState,
	team_index: int,
	rescuer_index: int,
	rescuer: Dictionary,
	casualty: Dictionary,
	slot: Dictionary
) -> bool:
	var start := _tile(rescuer["position"])
	var goal: Vector2i = slot["tile"]
	var path := Pathfinding.find_path(
		state.map, start, goal,
		state.rules.straight_step_cost, state.rules.diagonal_step_cost
	)
	if path.is_empty():
		return false
	rescuer["path"] = path.slice(1)
	casualty["position"] = rescuer["position"]
	if start == goal:
		rescuer["action"] = "treating"
		rescuer["treatment_ticks_remaining"] = state.behavior_rules.rescue_treatment_ticks
	else:
		rescuer["action"] = "rescue_drag"
	var roster: Array = state.squad if team_index == 0 else state.red_squad
	roster[rescuer_index] = rescuer
	var casualty_index := int(rescuer["rescue_target_index"])
	roster[casualty_index] = casualty
	_set_team_roster(state, team_index, roster)
	return true


static func _best_rescue_cover(
	state: SimulationState,
	team_index: int,
	casualty_index: int,
	rescuer_index: int,
	reserved_slots: Dictionary
) -> Dictionary:
	var roster: Array = state.squad if team_index == 0 else state.red_squad
	var casualty: Dictionary = roster[casualty_index]
	var casualty_tile := _tile(casualty["position"])
	var source_team := String(casualty["latest_shooter_team"])
	var shooter_tile := Vector2i(-1000, -1000)
	if not source_team.is_empty():
		var shooters: Array = state.squad if source_team == "blue" else state.red_squad
		var source_index := int(casualty["latest_shooter_index"])
		if source_index >= 0 and source_index < shooters.size():
			shooter_tile = _tile(shooters[source_index]["position"])
	var candidates: Array[Dictionary] = []
	for entry in state.map.edge_cover_entries:
		var slot := {
			"tile": entry["tile"], "direction": entry["direction"], "level": entry["level"]
		}
		var key := _slot_key(slot)
		var owner := "%d:%d" % [team_index, rescuer_index]
		if reserved_slots.has(key) and String(reserved_slots[key]) != owner:
			continue
		if _occupied_except_pair(
			state, slot["tile"], team_index, rescuer_index, team_index, casualty_index
		):
			continue
		if not source_team.is_empty() and not _edge_faces(
			String(slot["direction"]), slot["tile"], shooter_tile
		):
			continue
		var path := Pathfinding.find_path(
			state.map, casualty_tile, slot["tile"],
			state.rules.straight_step_cost, state.rules.diagonal_step_cost
		)
		if path.is_empty():
			continue
		candidates.append({
			"slot": slot,
			"path_cost": Pathfinding.path_cost(
				path, state.rules.straight_step_cost, state.rules.diagonal_step_cost
			)
		})
	candidates.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		var left_slot: Dictionary = left["slot"]
		var right_slot: Dictionary = right["slot"]
		if int(left_slot["level"]) != int(right_slot["level"]):
			return int(left_slot["level"]) > int(right_slot["level"])
		if int(left["path_cost"]) != int(right["path_cost"]):
			return int(left["path_cost"]) < int(right["path_cost"])
		var left_tile: Vector2i = left_slot["tile"]
		var right_tile: Vector2i = right_slot["tile"]
		if left_tile.y != right_tile.y:
			return left_tile.y < right_tile.y
		if left_tile.x != right_tile.x:
			return left_tile.x < right_tile.x
		return MapGrid.EDGE_DIRECTIONS.find(String(left_slot["direction"])) < (
			MapGrid.EDGE_DIRECTIONS.find(String(right_slot["direction"]))
		)
	)
	return candidates[0]["slot"] if not candidates.is_empty() else {}


static func _approach_path(
	state: SimulationState, team_index: int, rescuer_index: int, casualty_index: int
) -> Array[Vector2i]:
	var roster: Array = state.squad if team_index == 0 else state.red_squad
	var rescuer: Dictionary = roster[rescuer_index]
	var casualty: Dictionary = roster[casualty_index]
	var start := _tile(rescuer["position"])
	var casualty_tile := _tile(casualty["position"])
	if _adjacent(rescuer["position"], casualty["position"]):
		return [start]
	var candidates: Array[Dictionary] = []
	for y_offset in range(-1, 2):
		for x_offset in range(-1, 2):
			if x_offset == 0 and y_offset == 0:
				continue
			var goal := casualty_tile + Vector2i(x_offset, y_offset)
			if state.map.is_blocked(goal):
				continue
			if _occupied_except_pair(state, goal, team_index, rescuer_index, team_index, casualty_index):
				continue
			var path := Pathfinding.find_path(
				state.map, start, goal,
				state.rules.straight_step_cost, state.rules.diagonal_step_cost
			)
			if path.is_empty():
				continue
			candidates.append({
				"tile": goal,
				"path": path,
				"cost": Pathfinding.path_cost(
					path, state.rules.straight_step_cost, state.rules.diagonal_step_cost
				)
			})
	candidates.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		if int(left["cost"]) != int(right["cost"]):
			return int(left["cost"]) < int(right["cost"])
		var left_tile: Vector2i = left["tile"]
		var right_tile: Vector2i = right["tile"]
		if left_tile.y != right_tile.y:
			return left_tile.y < right_tile.y
		return left_tile.x < right_tile.x
	)
	return candidates[0]["path"] if not candidates.is_empty() else []


static func _complete(
	state: SimulationState,
	team_index: int,
	rescuer_index: int,
	rescuer: Dictionary,
	roster: Array
) -> void:
	var casualty_index := int(rescuer["rescue_target_index"])
	if casualty_index < 0 or casualty_index >= roster.size():
		return
	var casualty: Dictionary = roster[casualty_index]
	if casualty["status"] == "downed":
		casualty["status"] = "active"
		casualty["health"] = int(
			state.combat_rules.soldier_health * state.behavior_rules.rescue_health_percent / 100
		)
		casualty["downed_ticks_remaining"] = 0
	casualty["rescued_by_team"] = ""
	casualty["rescued_by_index"] = -1
	casualty["position"] = rescuer["position"]
	roster[casualty_index] = casualty
	rescuer["rescue_target_team"] = ""
	rescuer["rescue_target_index"] = -1
	rescuer["treatment_ticks_remaining"] = 0
	rescuer["action"] = "order"
	var route := Pathfinding.find_path(
		state.map, _tile(rescuer["position"]), rescuer["destination_tile"],
		state.rules.straight_step_cost, state.rules.diagonal_step_cost
	)
	rescuer["path"] = route.slice(1) if not route.is_empty() else []
	roster[rescuer_index] = rescuer
	_set_team_roster(state, team_index, roster)


static func _assignment_valid(roster: Array, index: int, team: String, rescuer_index: int) -> bool:
	if index < 0 or index >= roster.size():
		return false
	var casualty: Dictionary = roster[index]
	return (
		casualty["status"] == "downed"
		and casualty["rescued_by_team"] == team
		and int(casualty["rescued_by_index"]) == rescuer_index
	)


static func _occupied_except_pair(
	state: SimulationState, tile: Vector2i, team_a: int, index_a: int, team_b: int, index_b: int
) -> bool:
	var rosters: Array[Array] = [state.squad, state.red_squad]
	for team in range(rosters.size()):
		for index in range(rosters[team].size()):
			if (team == team_a and index == index_a) or (team == team_b and index == index_b):
				continue
			var other: Dictionary = rosters[team][index]
			if _tile(other["position"]) == tile:
				return true
			var other_slot: Dictionary = other["cover_slot"]
			if not other_slot.is_empty() and other_slot["tile"] == tile:
				return true
	return false


static func _adjacent(left_position: Vector2i, right_position: Vector2i) -> bool:
	var left := _tile(left_position)
	var right := _tile(right_position)
	return maxi(absi(left.x - right.x), absi(left.y - right.y)) <= 1


static func _edge_faces(direction: String, target: Vector2i, shooter: Vector2i) -> bool:
	var delta := shooter - target
	match direction:
		"north": return delta.y < 0
		"east": return delta.x > 0
		"south": return delta.y > 0
		"west": return delta.x < 0
	return false


static func _distance_squared(left: Vector2i, right: Vector2i) -> int:
	var delta := _tile(left) - _tile(right)
	return delta.x * delta.x + delta.y * delta.y


static func _tile(position: Vector2i) -> Vector2i:
	return Vector2i(int(position.x / 1000), int(position.y / 1000))


static func _slot_key(slot: Dictionary) -> String:
	var tile: Vector2i = slot["tile"]
	return "%d,%d,%s" % [tile.x, tile.y, slot["direction"]]


static func _set_team_roster(state: SimulationState, team_index: int, roster: Array) -> void:
	if team_index == 0:
		state.squad = roster
	else:
		state.red_squad = roster
