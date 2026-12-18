class_name Simulation
extends RefCounted

const FORMATION_OFFSETS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)
]


static func create_state(
	initial_seed: int,
	map: MapGrid = null,
	blue_spawn_tiles: Array[Vector2i] = [],
	red_spawn_tiles: Array[Vector2i] = []
) -> SimulationState:
	return SimulationState.new(initial_seed, map, blue_spawn_tiles, red_spawn_tiles)


static func step(state: SimulationState, commands: Array[Dictionary]) -> bool:
	if not state.winner.is_empty():
		return true
	var move_assignments: Array[Dictionary] = []
	for command in commands:
		if not _is_valid_command(command, state):
			return false
		if command["type"] == "move":
			var anchor := Vector2i(int(command["tile_x"]), int(command["tile_y"]))
			var assignment := _assign_destinations(state, anchor)
			if assignment.is_empty():
				return false
			move_assignments = assignment
	for command in commands:
		if command["type"] == "test_adjust_counter":
			state.test_counter += int(command["amount"])
		elif command["type"] == "test_grenade":
			state.grenades.append({
				"tile": Vector2i(int(command["tile_x"]), int(command["tile_y"])),
				"ticks_remaining": state.behavior_rules.grenade_fuse_ticks
			})
	if not move_assignments.is_empty():
		for index in range(state.squad.size()):
			var soldier: Dictionary = state.squad[index]
			var assigned: Dictionary = move_assignments[index]
			soldier["destination_tile"] = assigned["tile"]
			var full_path: Array = assigned["path"]
			var start_tile: Vector2i = full_path[0]
			var position: Vector2i = soldier["position"]
			if position == state.map.tile_center(start_tile):
				soldier["path"] = full_path.slice(1)
			else:
				soldier["path"] = full_path
			_interrupt_automatic_behaviour(state, "blue", index, soldier)
			state.squad[index] = soldier
	state.tick_count += 1
	state.rng.randi()
	M23RescueBehavior.tick_treatments(state)
	if state.tick_count % state.behavior_rules.behavior_interval_ticks == 0:
		_advance_behaviour(state)
	var moving_at_tick_start: Dictionary = {"blue": [], "red": []}
	for soldier in state.squad:
		moving_at_tick_start["blue"].append(not soldier["path"].is_empty())
	for soldier in state.red_squad:
		moving_at_tick_start["red"].append(not soldier["path"].is_empty())
	_advance_squad(state)
	M23RescueBehavior.sync_dragged(state)
	state.last_tick_shots.clear()
	_resolve_combat(state, moving_at_tick_start)
	M23GrenadeBehavior.tick_grenades(state)
	return true


static func _assign_destinations(state: SimulationState, anchor: Vector2i) -> Array[Dictionary]:
	var empty: Array[Dictionary] = []
	if state.map.is_blocked(anchor):
		return empty
	var anchor_reachable := false
	for soldier: Dictionary in state.squad:
		var start_tile := _position_tile(soldier["position"])
		var path := Pathfinding.find_path(
			state.map, start_tile, anchor,
			state.rules.straight_step_cost, state.rules.diagonal_step_cost
		)
		if not path.is_empty():
			anchor_reachable = true
			break
	if not anchor_reachable:
		return empty
	var taken: Dictionary = {}
	var assignments: Array[Dictionary] = []
	for index in range(state.squad.size()):
		var desired: Vector2i = anchor + FORMATION_OFFSETS[index]
		var candidates: Array[Vector2i] = []
		for y in range(state.map.height):
			for x in range(state.map.width):
				var tile := Vector2i(x, y)
				if state.map.is_blocked(tile) or taken.has(tile):
					continue
				candidates.append(tile)
		candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da := _octile_distance(a, desired)
			var db := _octile_distance(b, desired)
			if da != db:
				return da < db
			if a.y != b.y:
				return a.y < b.y
			return a.x < b.x
		)
		var chosen := Vector2i(-1, -1)
		var chosen_path: Array[Vector2i] = []
		var soldier: Dictionary = state.squad[index]
		for candidate in candidates:
			var path := Pathfinding.find_path(
				state.map,
				_position_tile(soldier["position"]),
				candidate,
				state.rules.straight_step_cost,
				state.rules.diagonal_step_cost
			)
			if not path.is_empty():
				chosen = candidate
				chosen_path = path
				break
		if chosen.x < 0:
			return empty
		taken[chosen] = true
		assignments.append({"tile": chosen, "path": chosen_path})
	return assignments


static func state_hash(state: SimulationState) -> String:
	# Canonical order: tick, seed, RNG, counter, map, rule signatures, combat flag,
	# winner, grenades, shot traces, then Blue and Red soldiers in roster order.
	# Every new state field must be appended here and documented in DECISIONS.md.
	var parts: Array[String] = [
		str(state.tick_count), str(state.seed_value), str(state.rng.state),
		str(state.test_counter), state.map.canonical_signature(),
		state.rules.canonical_signature(), state.cover_rules.canonical_signature(),
		state.combat_rules.canonical_signature(), state.behavior_rules.canonical_signature(),
		str(state.combat_enabled), state.winner
	]
	for grenade in state.grenades:
		var tile: Vector2i = grenade["tile"]
		parts.append("grenade:%d,%d,%d" % [tile.x, tile.y, grenade["ticks_remaining"]])
	for shot in state.last_tick_shots:
		var from_position: Vector2i = shot["from"]
		var to_position: Vector2i = shot["to"]
		parts.append("shot:%s:%d,%d:%d,%d" % [
			shot["team"], from_position.x, from_position.y, to_position.x, to_position.y
		])
	for roster: Array[Dictionary] in [state.squad, state.red_squad]:
		for soldier: Dictionary in roster:
			var position: Vector2i = soldier["position"]
			var destination: Vector2i = soldier["destination_tile"]
			parts.append("%d,%d" % [position.x, position.y])
			parts.append("%d,%d" % [destination.x, destination.y])
			for tile: Vector2i in soldier["path"]:
				parts.append("%d,%d" % [tile.x, tile.y])
			parts.append("%d,%d,%s,%d,%d,%d,%d" % [
				soldier["health"], soldier["suppression"], soldier["status"],
				soldier["downed_ticks_remaining"], soldier["fire_cooldown"],
				soldier["suppression_decay_remainder"], soldier["path"].size()
			])
			var cover_slot: Dictionary = soldier["cover_slot"]
			if cover_slot.is_empty():
				parts.append("no-cover-slot")
			else:
				var cover_tile: Vector2i = cover_slot["tile"]
				parts.append("%d,%d,%s,%d" % [
					cover_tile.x, cover_tile.y, cover_slot["direction"], cover_slot["level"]
				])
			parts.append("%s,%d,%d,%s" % [
				soldier["action"], soldier["cover_ticks"],
				soldier["latest_shooter_index"], soldier["latest_shooter_team"]
			])
			parts.append("%s,%d,%s,%d,%d" % [
				soldier["rescue_target_team"], soldier["rescue_target_index"],
				soldier["rescued_by_team"], soldier["rescued_by_index"],
				soldier["treatment_ticks_remaining"]
			])
			parts.append("resume:%s" % soldier["resume_action"])
			for tile: Vector2i in soldier["resume_path"]:
				parts.append("resume-tile:%d,%d" % [tile.x, tile.y])
			parts.append("resume-path-count:%d" % soldier["resume_path"].size())
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update("|".join(parts).to_utf8_buffer())
	return hasher.finish().hex_encode()


static func _is_valid_command(command: Dictionary, state: SimulationState) -> bool:
	if command.get("type") == "test_adjust_counter":
		return command.size() == 2 and _is_integer(command.get("amount"))
	if command.get("type") == "move":
		return (
			command.size() == 3
			and _is_integer(command.get("tile_x"))
			and _is_integer(command.get("tile_y"))
		)
	if command.get("type") == "test_grenade":
		var target := Vector2i(int(command.get("tile_x", -1)), int(command.get("tile_y", -1)))
		return (
			command.size() == 3
			and _is_integer(command.get("tile_x"))
			and _is_integer(command.get("tile_y"))
			and state.map.is_in_bounds(target)
		)
	return false


static func _is_integer(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and float(value) == floor(float(value))


static func _position_tile(position: Vector2i) -> Vector2i:
	return Vector2i(int(position.x / 1000), int(position.y / 1000))


static func _octile_distance(a: Vector2i, b: Vector2i) -> int:
	var delta := (a - b).abs()
	return mini(delta.x, delta.y) * 14 + (maxi(delta.x, delta.y) - mini(delta.x, delta.y)) * 10


static func _advance_squad(state: SimulationState) -> void:
	state.squad = _advance_roster(state, state.squad)
	state.red_squad = _advance_roster(state, state.red_squad)


static func _advance_roster(
	state: SimulationState, roster: Array[Dictionary]
) -> Array[Dictionary]:
	for index in range(roster.size()):
		var soldier: Dictionary = roster[index]
		if soldier["status"] != "active" or soldier["action"] == "prone":
			continue
		var position: Vector2i = soldier["position"]
		var path: Array = soldier["path"]
		var remaining := state.rules.test_unit_speed_per_tick
		while remaining > 0 and not path.is_empty():
			var next_tile: Vector2i = path[0]
			var target := state.map.tile_center(next_tile)
			var delta := target - position
			var distance := _integer_sqrt(delta.x * delta.x + delta.y * delta.y)
			if distance <= remaining:
				position = target
				path.remove_at(0)
				remaining -= distance
			else:
				var move_x: int = (delta.x * remaining) / distance
				var move_y: int = (delta.y * remaining) / distance
				position += Vector2i(move_x, move_y)
				remaining = 0
		soldier["position"] = position
		soldier["path"] = path
		roster[index] = soldier
	return roster


static func _advance_behaviour(state: SimulationState) -> void:
	var rosters: Array[Array] = [state.squad, state.red_squad]
	var reserved_slots: Dictionary = {}
	for team_index in range(rosters.size()):
		var roster: Array = rosters[team_index]
		for index in range(roster.size()):
			var soldier: Dictionary = roster[index]
			var slot: Dictionary = soldier["cover_slot"]
			if not slot.is_empty():
				reserved_slots[_cover_slot_key(slot)] = "%d:%d" % [team_index, index]
	for team_index in range(rosters.size()):
		var roster: Array = rosters[team_index]
		for index in range(roster.size()):
			var soldier: Dictionary = roster[index]
			if soldier["status"] != "active":
				continue
			if M23GrenadeBehavior.advance(state, team_index, index, soldier):
				roster[index] = soldier
				continue
			var action := String(soldier["action"])
			var slot: Dictionary = soldier["cover_slot"]
			var own_key := "%d:%d" % [team_index, index]
			var resumed_order := false
			if int(soldier["suppression"]) >= state.behavior_rules.prone_suppression_threshold:
				soldier["action"] = "prone"
				soldier["path"] = []
				roster[index] = soldier
				continue
			if action == "prone":
				soldier["action"] = "order"
			if not slot.is_empty() and not _slot_protects_latest_shooter(state, soldier):
				reserved_slots.erase(_cover_slot_key(slot))
				soldier["cover_slot"] = {}
				soldier["cover_ticks"] = 0
				soldier["path"] = []
				soldier["action"] = "order"
				slot = {}
				action = "order"
			if action == "in_cover" and not slot.is_empty():
				soldier["cover_ticks"] = (
					int(soldier["cover_ticks"])
					+ state.behavior_rules.behavior_interval_ticks
				)
				if (
					int(soldier["cover_ticks"]) < state.behavior_rules.cover_slot_minimum_hold_ticks
					or int(soldier["suppression"]) >= state.behavior_rules.cover_resume_suppression
				):
					roster[index] = soldier
					continue
				if int(soldier["suppression"]) < state.behavior_rules.cover_resume_suppression:
					if M23RescueBehavior.advance(
						state, team_index, index, soldier, reserved_slots
					):
						roster[index] = soldier
						continue
				reserved_slots.erase(_cover_slot_key(slot))
				soldier["cover_slot"] = {}
				soldier["cover_ticks"] = 0
				soldier["action"] = "order"
				slot = {}
				action = "order"
				var resume_tile: Vector2i = soldier["destination_tile"]
				var resume_path := Pathfinding.find_path(
					state.map, _position_tile(soldier["position"]), resume_tile,
					state.rules.straight_step_cost, state.rules.diagonal_step_cost
				)
				if not resume_path.is_empty():
					soldier["path"] = resume_path.slice(1)
				resumed_order = true
			if action == "seeking_cover" and not slot.is_empty():
				var slot_tile: Vector2i = slot["tile"]
				if _position_tile(soldier["position"]) == slot_tile:
					soldier["path"] = []
					soldier["action"] = "in_cover"
					soldier["cover_ticks"] = 0
					roster[index] = soldier
					continue
				roster[index] = soldier
				continue
			if int(soldier["suppression"]) < state.behavior_rules.cover_resume_suppression:
				if M23RescueBehavior.advance(
					state, team_index, index, soldier, reserved_slots
				):
					roster[index] = soldier
					continue
			if resumed_order:
				roster[index] = soldier
				continue
			var protected := not slot.is_empty() and _slot_protects_latest_shooter(state, soldier)
			if int(soldier["suppression"]) > 0 and not protected:
				var choice := _best_cover_slot(state, team_index, index, reserved_slots)
				if not choice.is_empty():
					var chosen_slot: Dictionary = choice["slot"]
					reserved_slots[_cover_slot_key(chosen_slot)] = own_key
					soldier["cover_slot"] = chosen_slot
					var route: Array[Vector2i] = choice["path"]
					var start_tile := _position_tile(soldier["position"])
					if start_tile == chosen_slot["tile"]:
						soldier["path"] = []
						soldier["action"] = "in_cover"
						soldier["cover_ticks"] = 0
					else:
						soldier["path"] = route.slice(1)
						soldier["action"] = "seeking_cover"
						soldier["cover_ticks"] = 0
					roster[index] = soldier
					continue
			roster[index] = soldier
		if team_index == 0:
			state.squad = roster
		else:
			state.red_squad = roster


static func _best_cover_slot(
	state: SimulationState,
	team_index: int,
	index: int,
	reserved_slots: Dictionary
) -> Dictionary:
	var rosters: Array[Array] = [state.squad, state.red_squad]
	var soldier: Dictionary = rosters[team_index][index]
	var source_team := String(soldier["latest_shooter_team"])
	var shooter_index := int(soldier["latest_shooter_index"])
	if source_team.is_empty() or shooter_index < 0:
		return {}
	var shooters: Array = state.squad if source_team == "blue" else state.red_squad
	if shooter_index >= shooters.size():
		return {}
	var shooter: Dictionary = shooters[shooter_index]
	var shooter_tile := _position_tile(shooter["position"])
	var current_tile := _position_tile(soldier["position"])
	var candidates: Array[Dictionary] = []
	for entry in state.map.edge_cover_entries:
		var tile: Vector2i = entry["tile"]
		var level: int = entry["level"]
		if level == MapGrid.COVER_NONE:
			continue
		var delta := tile - current_tile
		if delta.x * delta.x + delta.y * delta.y > (
			state.behavior_rules.cover_search_radius_tiles
			* state.behavior_rules.cover_search_radius_tiles
		):
			continue
		if not _edge_faces_shooter(String(entry["direction"]), tile, shooter_tile):
			continue
		var slot := {"tile": tile, "direction": entry["direction"], "level": level}
		var key := _cover_slot_key(slot)
		if reserved_slots.has(key) and String(reserved_slots[key]) != "%d:%d" % [team_index, index]:
			continue
		if _tile_occupied(state, tile, team_index, index):
			continue
		var path := Pathfinding.find_path(
			state.map, current_tile, tile,
			state.rules.straight_step_cost, state.rules.diagonal_step_cost
		)
		if path.is_empty():
			continue
		candidates.append({
			"slot": slot, "path": path,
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
	return candidates[0] if not candidates.is_empty() else {}


static func _slot_protects_latest_shooter(state: SimulationState, soldier: Dictionary) -> bool:
	var slot: Dictionary = soldier["cover_slot"]
	if slot.is_empty():
		return false
	var team := String(soldier["latest_shooter_team"])
	var shooter_index := int(soldier["latest_shooter_index"])
	var shooters: Array = state.squad if team == "blue" else state.red_squad
	if team.is_empty() or shooter_index < 0 or shooter_index >= shooters.size():
		return false
	var shooter: Dictionary = shooters[shooter_index]
	return _edge_faces_shooter(
		String(slot["direction"]), slot["tile"], _position_tile(shooter["position"])
	)


static func _edge_faces_shooter(direction: String, target: Vector2i, shooter: Vector2i) -> bool:
	var delta := shooter - target
	match direction:
		"north":
			return delta.y < 0
		"east":
			return delta.x > 0
		"south":
			return delta.y > 0
		"west":
			return delta.x < 0
	return false


static func _tile_occupied(
	state: SimulationState, tile: Vector2i, team_index: int, soldier_index: int
) -> bool:
	var rosters: Array[Array] = [state.squad, state.red_squad]
	for current_team in range(rosters.size()):
		var roster: Array = rosters[current_team]
		for index in range(roster.size()):
			if current_team == team_index and index == soldier_index:
				continue
			var other: Dictionary = roster[index]
			if _position_tile(other["position"]) == tile:
				return true
			var reserved_slot: Dictionary = other["cover_slot"]
			if not reserved_slot.is_empty() and reserved_slot["tile"] == tile:
				return true
	return false


static func _cover_slot_key(slot: Dictionary) -> String:
	var tile: Vector2i = slot["tile"]
	return "%d,%d,%s" % [tile.x, tile.y, slot["direction"]]


static func _interrupt_automatic_behaviour(
	state: SimulationState, team: String, index: int, soldier: Dictionary
) -> void:
	var team_index := 0 if team == "blue" else 1
	M23RescueBehavior.cancel_for_order(state, team_index, index, soldier)
	soldier["action"] = "order"
	soldier["cover_slot"] = {}
	soldier["cover_ticks"] = 0
	soldier["resume_action"] = ""
	soldier["resume_path"] = []


static func _resolve_combat(state: SimulationState, moving_at_tick_start: Dictionary) -> void:
	if not state.combat_enabled:
		return
	var all_shots: Array[Dictionary] = []
	var rosters: Array[Array] = [state.squad, state.red_squad]
	for team_index in range(rosters.size()):
		var shooters: Array = rosters[team_index]
		var enemies: Array = rosters[1 - team_index]
		for shooter_index in range(shooters.size()):
			var shooter: Dictionary = shooters[shooter_index]
			_advance_soldier_timers(shooter, state.combat_rules)
			var team_name := "blue" if team_index == 0 else "red"
			if (
				shooter["status"] != "active"
				or not shooter["path"].is_empty()
				or moving_at_tick_start[team_name][shooter_index]
			):
				shooters[shooter_index] = shooter
				continue
			shooter["fire_cooldown"] = int(shooter["fire_cooldown"]) - 1
			if shooter["fire_cooldown"] <= 0:
				var target_index := _nearest_target(state, shooter, enemies)
				if target_index >= 0:
					var target: Dictionary = enemies[target_index]
					var shooter_tile := _position_tile(shooter["position"])
					var target_tile := _position_tile(target["position"])
					var cover_level := _cover_level_for_shot(state, shooter_tile, target_tile)
					var chance: int = state.combat_rules.hit_chance_percent(cover_level, shooter["suppression"])
					all_shots.append({
						"team": team_index, "shooter": shooter_index,
						"target": target_index, "chance": chance,
						"from": shooter["position"], "to": target["position"]
					})
					shooter["fire_cooldown"] = state.combat_rules.fire_interval_ticks
			shooters[shooter_index] = shooter
		# Save nested array updates back to their typed state arrays.
		if team_index == 0:
			state.squad = shooters
		else:
			state.red_squad = shooters
	var outcomes: Array[Dictionary] = []
	for shot in all_shots:
		var hit := state.rng.randi_range(0, 99) < int(shot["chance"])
		outcomes.append({
			"team": shot["team"], "shooter": shot["shooter"],
			"target": shot["target"], "hit": hit,
			"from": shot["from"], "to": shot["to"]
		})
	var damage: Dictionary = {}
	var suppression: Dictionary = {}
	var latest_shooters: Dictionary = {}
	for outcome in outcomes:
		state.last_tick_shots.append({
			"team": "blue" if int(outcome["team"]) == 0 else "red",
			"from": outcome["from"], "to": outcome["to"]
		})
		var key := "%d:%d" % [1 - int(outcome["team"]), int(outcome["target"])]
		latest_shooters[key] = {"team": outcome["team"], "index": outcome["shooter"]}
		if outcome["hit"]:
			damage[key] = int(damage.get(key, 0)) + state.combat_rules.rifle_damage
			suppression[key] = int(suppression.get(key, 0)) + state.combat_rules.hit_suppression
		else:
			suppression[key] = int(suppression.get(key, 0)) + state.combat_rules.near_miss_suppression
	for key: Variant in suppression:
		var values := String(key).split(":")
		var team := int(values[0])
		var index := int(values[1])
		var roster: Array = state.squad if team == 0 else state.red_squad
		var soldier: Dictionary = roster[index]
		soldier["suppression"] = mini(
			state.combat_rules.maximum_suppression,
			int(soldier["suppression"]) + int(suppression[key])
		)
		var latest_shooter: Dictionary = latest_shooters[key]
		soldier["latest_shooter_team"] = "blue" if int(latest_shooter["team"]) == 0 else "red"
		soldier["latest_shooter_index"] = int(latest_shooter["index"])
		soldier["health"] = maxi(0, int(soldier["health"]) - int(damage.get(key, 0)))
		if soldier["health"] == 0 and soldier["status"] == "active":
			if state.rng.randi_range(0, 99) < state.combat_rules.downed_chance_percent:
				soldier["status"] = "downed"
				soldier["downed_ticks_remaining"] = state.combat_rules.downed_duration_ticks
			else:
				soldier["status"] = "dead"
		roster[index] = soldier
		if team == 0:
			state.squad = roster
		else:
			state.red_squad = roster
	_update_winner(state)


static func _advance_soldier_timers(soldier: Dictionary, combat_rules: M2CombatRules) -> void:
	if soldier["status"] == "downed":
		soldier["downed_ticks_remaining"] = int(soldier["downed_ticks_remaining"]) - 1
		if soldier["downed_ticks_remaining"] <= 0:
			soldier["downed_ticks_remaining"] = 0
			soldier["status"] = "dead"
		return
	if soldier["status"] != "active":
		return
	var remainder := (
		int(soldier["suppression_decay_remainder"])
		+ combat_rules.suppression_decay_per_second
	)
	if remainder >= combat_rules.ticks_per_second:
		var decay := int(remainder / combat_rules.ticks_per_second)
		soldier["suppression"] = maxi(0, int(soldier["suppression"]) - decay)
		remainder %= combat_rules.ticks_per_second
	soldier["suppression_decay_remainder"] = remainder


static func _nearest_target(state: SimulationState, shooter: Dictionary, enemies: Array) -> int:
	var shooter_tile := _position_tile(shooter["position"])
	var best_index := -1
	var best_distance := 2147483647
	for index in range(enemies.size()):
		var target: Dictionary = enemies[index]
		if target["status"] != "active":
			continue
		var target_tile := _position_tile(target["position"])
		if not CombatGeometry.is_in_range(
			shooter_tile, target_tile, state.combat_rules.rifle_range_tiles
		):
			continue
		if not CombatGeometry.has_line_of_sight(state.map, shooter_tile, target_tile):
			continue
		var delta: Vector2i = target_tile - shooter_tile
		var distance := delta.x * delta.x + delta.y * delta.y
		if distance < best_distance:
			best_distance = distance
			best_index = index
	return best_index


static func _cover_level_for_shot(
	state: SimulationState, shooter: Vector2i, target: Vector2i
) -> int:
	var modifier := CombatGeometry.cover_modifier(state.map, shooter, target, state.cover_rules)
	if modifier <= -state.cover_rules.high_cover_hit_chance_penalty:
		return MapGrid.COVER_HIGH
	if modifier <= -state.cover_rules.low_cover_hit_chance_penalty:
		return MapGrid.COVER_LOW
	return MapGrid.COVER_NONE


static func _update_winner(state: SimulationState) -> void:
	var blue_active := _has_active(state.squad)
	var red_active := _has_active(state.red_squad)
	if not blue_active and not red_active:
		state.winner = "draw"
	elif not blue_active:
		state.winner = "red"
	elif not red_active:
		state.winner = "blue"


static func _has_active(roster: Array[Dictionary]) -> bool:
	for soldier in roster:
		if soldier["status"] == "active":
			return true
	return false


static func _integer_sqrt(value: int) -> int:
	if value <= 0:
		return 0
	var estimate := value
	var improved := (estimate + 1) >> 1
	while improved < estimate:
		estimate = improved
		improved = (estimate + int(value / estimate)) >> 1
	return estimate
