extends GdUnitTestSuite

const CombatGeometry = preload("res://sim/combat_geometry.gd")
const MapGrid = preload("res://sim/map_grid.gd")
const SimulationScript = preload("res://sim/simulation.gd")
const COMBAT_RULES_PATH := "res://sim/m2_2_combat_rules.gd"
const DUEL_LEVEL_PATH := "res://data/levels/squad_duel.json"


func test_combat_rules_load_rifle_casualty_and_suppression_values() -> void:
	var rules: Variant = _load_combat_rules()
	assert_object(rules).is_not_null()
	if rules == null:
		return
	assert_int(rules.rifle_range_tiles).is_equal(30)
	assert_int(rules.fire_interval_ticks).is_equal(30)
	assert_int(rules.first_shot_tick).is_equal(30)
	assert_int(rules.base_hit_chance_percent).is_equal(25)
	assert_int(rules.soldier_health).is_equal(100)
	assert_int(rules.rifle_damage).is_equal(50)
	assert_int(rules.downed_chance_percent).is_equal(60)
	assert_int(rules.downed_duration_ticks).is_equal(900)
	assert_int(rules.near_miss_suppression).is_equal(8)
	assert_int(rules.hit_suppression).is_equal(25)
	assert_int(rules.test_match_tick_limit).is_equal(6000)


func test_integer_hit_chance_applies_cover_and_suppression_multipliers() -> void:
	var rules: Variant = _load_combat_rules()
	assert_object(rules).is_not_null()
	if rules == null:
		return
	assert_int(rules.hit_chance_percent(MapGrid.COVER_NONE, 0)).is_equal(25)
	assert_int(rules.hit_chance_percent(MapGrid.COVER_LOW, 0)).is_equal(17)
	assert_int(rules.hit_chance_percent(MapGrid.COVER_HIGH, 0)).is_equal(10)
	assert_int(rules.hit_chance_percent(MapGrid.COVER_NONE, 100)).is_equal(12)
	assert_int(rules.hit_chance_percent(MapGrid.COVER_LOW, 100)).is_equal(8)
	assert_int(rules.hit_chance_percent(MapGrid.COVER_HIGH, 100)).is_equal(5)


func test_duel_level_is_open_and_every_soldier_can_see_an_enemy_at_start() -> void:
	var state: Variant = _build_duel_state(2201, "")
	assert_object(state).is_not_null()
	if state == null:
		return
	assert_int(state.squad.size()).is_equal(6)
	assert_int(state.red_squad.size()).is_equal(6)
	assert_array(state.map.blocked_tiles).is_empty()
	for shooter: Dictionary in state.squad:
		assert_bool(_has_visible_enemy(state, shooter, state.red_squad)).is_true()
	for shooter: Dictionary in state.red_squad:
		assert_bool(_has_visible_enemy(state, shooter, state.squad)).is_true()


func test_stationary_squads_first_fire_on_tick_thirty() -> void:
	var state: Variant = _build_duel_state(2203, "")
	assert_object(state).is_not_null()
	if state == null:
		return
	for _tick in range(29):
		var empty_commands: Array[Dictionary] = []
		SimulationScript.step(state, empty_commands)
	assert_int(_total_suppression(state)).is_equal(0)
	assert_int(_total_damage_taken(state)).is_equal(0)
	var final_tick_commands: Array[Dictionary] = []
	SimulationScript.step(state, final_tick_commands)
	assert_int(_total_suppression(state)).is_greater(0)


func test_nearest_enemy_tie_uses_stable_roster_order() -> void:
	var state: Variant = _build_duel_state(2207, "")
	assert_object(state).is_not_null()
	if state == null:
		return
	var map: MapGrid = state.map
	var blue := _roster(state, "blue")
	var red := _roster(state, "red")
	_set_soldier(blue, 0, map, Vector2i(5, 4), 1)
	_set_all_cooldowns(blue, 100, 0)
	_set_soldier(red, 0, map, Vector2i(8, 4), 100)
	_set_soldier(red, 1, map, Vector2i(5, 7), 100)
	for index in range(2, red.size()):
		_set_soldier(red, index, map, Vector2i(20 + index, 12), 100)
	_set_all_cooldowns(red, 100, 0)
	_set_cooldown(red, 0, 100)
	_set_cooldown(red, 1, 100)
	var command_list: Array[Dictionary] = []
	state.tick_count = 29
	SimulationScript.step(state, command_list)

	assert_int(_suppression(red[0])).is_greater(0)
	assert_int(_suppression(red[1])).is_equal(0)


func test_soldiers_with_a_movement_path_do_not_fire() -> void:
	var state: Variant = _build_duel_state(2213, "")
	assert_object(state).is_not_null()
	if state == null:
		return
	var map: MapGrid = state.map
	_set_long_paths(state, "blue", 1)
	_set_long_paths(state, "red", -1)
	for _tick in range(30):
		var commands: Array[Dictionary] = []
		SimulationScript.step(state, commands)
	assert_int(_total_suppression(state)).is_equal(0)
	assert_int(_total_damage_taken(state)).is_equal(0)
	for soldier: Dictionary in state.squad:
		assert_array(soldier["path"]).is_not_empty()
	for soldier: Dictionary in state.red_squad:
		assert_array(soldier["path"]).is_not_empty()


func test_simultaneous_lethal_shots_can_eliminate_both_sides_together() -> void:
	var state: Variant = _build_duel_state(2221, "")
	assert_object(state).is_not_null()
	if state == null:
		return
	state.combat_rules.base_hit_chance_percent = 100
	state.tick_count = 29
	var map: MapGrid = state.map
	var blue := _roster(state, "blue")
	var red := _roster(state, "red")
	_set_soldier(blue, 0, map, Vector2i(5, 4), 1)
	_set_soldier(red, 0, map, Vector2i(6, 4), 1)
	for index in range(1, 6):
		_set_status(blue, index, "dead")
		_set_status(red, index, "dead")
		_set_cooldown(blue, index, 100)
		_set_cooldown(red, index, 100)
	_set_health(blue, 0, 50)
	_set_health(red, 0, 50)
	var commands: Array[Dictionary] = []
	SimulationScript.step(state, commands)

	assert_str(state.winner).is_equal("draw")
	assert_bool(_status(blue[0]) != "active").is_true()
	assert_bool(_status(red[0]) != "active").is_true()


func test_downed_soldiers_cannot_fire_or_be_targeted_and_expire_after_timer() -> void:
	var state: Variant = _build_duel_state(2237, "")
	assert_object(state).is_not_null()
	if state == null:
		return
	var map: MapGrid = state.map
	var blue := _roster(state, "blue")
	var red := _roster(state, "red")
	_set_soldier(blue, 0, map, Vector2i(5, 4), 1)
	_set_all_cooldowns(blue, 100, 0)
	_set_cooldown(blue, 0, 1)
	_set_soldier(red, 0, map, Vector2i(6, 4), 1)
	_set_status(red, 0, "downed")
	_set_health(red, 0, 0)
	_set_downed_timer(red, 0, 900)
	_set_soldier(red, 1, map, Vector2i(9, 4), 100)
	_set_all_cooldowns(red, 100, 0)
	_set_cooldown(red, 0, 1)
	_set_cooldown(red, 1, 100)
	state.tick_count = 29
	var commands: Array[Dictionary] = []
	SimulationScript.step(state, commands)
	assert_int(_suppression(red[0])).is_equal(0)
	assert_int(_suppression(red[1])).is_greater(0)
	assert_int(_suppression(blue[0])).is_equal(0)

	_set_downed_timer(red, 0, 1)
	SimulationScript.step(state, commands)
	assert_str(_status(red[0])).is_equal("dead")


func test_side_without_active_soldiers_loses_even_when_all_are_downed() -> void:
	var state: Variant = _build_duel_state(2243, "")
	assert_object(state).is_not_null()
	if state == null:
		return
	var blue := _roster(state, "blue")
	for index in range(blue.size()):
		_set_status(blue, index, "downed")
		_set_health(blue, index, 0)
		_set_downed_timer(blue, index, 900)
	var commands: Array[Dictionary] = []
	SimulationScript.step(state, commands)
	assert_str(state.winner).is_equal("red")


func test_high_cover_wins_at_least_eighty_matches_with_each_side_covered() -> void:
	var rules: Variant = _load_combat_rules()
	assert_object(rules).is_not_null()
	if rules == null:
		return
	var blue_covered_results := _run_balance_batch("blue", rules)
	var red_covered_results := _run_balance_batch("red", rules)
	var summary := (
		"Blue-covered run: %s; Red-covered run: %s"
		% [_format_results(blue_covered_results), _format_results(red_covered_results)]
	)
	print(summary)
	assert_bool(int(blue_covered_results["blue_wins"]) >= 80).override_failure_message(
		"High cover must win at least 80 of 100 Blue-covered matches. " + summary
	).is_true()
	assert_bool(int(red_covered_results["red_wins"]) >= 80).override_failure_message(
		"High cover must win at least 80 of 100 Red-covered matches. " + summary
	).is_true()


func test_uncovered_duel_is_close_to_even_across_one_hundred_seeds() -> void:
	var rules: Variant = _load_combat_rules()
	assert_object(rules).is_not_null()
	if rules == null:
		return
	var results := _run_balance_batch("", rules)
	var summary := _format_results(results)
	print("Uncovered run: " + summary)
	assert_int(
		absi(int(results["blue_wins"]) - int(results["red_wins"]))
	).override_failure_message("Uncovered duel should be close to even. " + summary).is_less_equal(20)


func _run_balance_batch(covered_side: String, rules: Variant) -> Dictionary:
	var results := {"blue_wins": 0, "red_wins": 0, "draws": 0, "timeouts": 0}
	var level_data := _load_duel_level()
	if level_data.is_empty():
		return results
	for seed_offset in range(rules.balance_seed_count):
		var seed: int = rules.balance_seed_start + seed_offset
		var state: Variant = _build_duel_state(seed, covered_side)
		if state == null:
			return results
		for _tick in range(rules.test_match_tick_limit):
			if not String(state.winner).is_empty():
				break
			var commands: Array[Dictionary] = []
			SimulationScript.step(state, commands)
		match String(state.winner):
			"blue":
				results["blue_wins"] = int(results["blue_wins"]) + 1
			"red":
				results["red_wins"] = int(results["red_wins"]) + 1
			"draw":
				results["draws"] = int(results["draws"]) + 1
			_:
				results["timeouts"] = int(results["timeouts"]) + 1
	return results


func _format_results(results: Dictionary) -> String:
	return (
		"Blue %d wins, Red %d wins, %d draws, %d timeouts"
		% [results["blue_wins"], results["red_wins"], results["draws"], results["timeouts"]]
	)


func _has_visible_enemy(state: Variant, shooter: Dictionary, enemies: Array) -> bool:
	var shooter_tile: Vector2i = _position_tile(shooter["position"])
	for enemy: Dictionary in enemies:
		if _status(enemy) != "active":
			continue
		var enemy_tile: Vector2i = _position_tile(enemy["position"])
		if CombatGeometry.is_in_range(shooter_tile, enemy_tile, state.combat_rules.rifle_range_tiles):
			if CombatGeometry.has_line_of_sight(state.map, shooter_tile, enemy_tile):
				return true
	return false


func _build_duel_state(seed: int, covered_side: String) -> Variant:
	var level_data := _load_duel_level()
	if level_data.is_empty():
		return null
	var width := int(level_data["width"])
	var height := int(level_data["height"])
	var blocked: Array[Vector2i] = []
	var cover: Array[Dictionary] = []
	if covered_side == "blue":
		cover = _parse_cover_edges(level_data["blue_high_cover_edges"])
	elif covered_side == "red":
		cover = _parse_cover_edges(level_data["red_high_cover_edges"])
	var map := MapGrid.new(width, height, blocked, cover)
	var blue_spawns := _parse_tiles(level_data["blue_spawn_tiles"])
	var red_spawns := _parse_tiles(level_data["red_spawn_tiles"])
	var simulation: Variant = SimulationScript
	return simulation.create_state(seed, map, blue_spawns, red_spawns)


func _load_combat_rules() -> Variant:
	var rules_script: Variant = load(COMBAT_RULES_PATH)
	return null if rules_script == null else rules_script.load_default()


func _load_duel_level() -> Dictionary:
	var file := FileAccess.open(DUEL_LEVEL_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}


func _parse_tiles(values: Array) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for value: Variant in values:
		tiles.append(Vector2i(int(value[0]), int(value[1])))
	return tiles


func _parse_cover_edges(values: Array) -> Array[Dictionary]:
	var edges: Array[Dictionary] = []
	for value: Dictionary in values:
		edges.append(
			{
				"tile": Vector2i(int(value["tile"][0]), int(value["tile"][1])),
				"direction": String(value["direction"]),
				"level": MapGrid.COVER_HIGH,
			}
		)
	return edges


func _roster(state: Variant, team: String) -> Array:
	var roster: Variant = state.get("squad") if team == "blue" else state.get("red_squad")
	if roster is Array:
		return roster
	return []


func _set_soldier(
	roster: Array, index: int, map: MapGrid, tile: Vector2i, cooldown: int
) -> void:
	var soldier: Dictionary = roster[index]
	soldier["position"] = map.tile_center(tile)
	soldier["destination_tile"] = tile
	soldier["path"] = []
	soldier["fire_cooldown"] = cooldown
	roster[index] = soldier


func _set_all_cooldowns(roster: Array, cooldown: int, first_index: int) -> void:
	for index in range(roster.size()):
		_set_cooldown(roster, index, cooldown)
	if first_index >= 0 and first_index < roster.size():
		_set_cooldown(roster, first_index, 1)


func _set_cooldown(roster: Array, index: int, cooldown: int) -> void:
	var soldier: Dictionary = roster[index]
	soldier["fire_cooldown"] = cooldown
	roster[index] = soldier


func _set_status(roster: Array, index: int, status: String) -> void:
	var soldier: Dictionary = roster[index]
	soldier["status"] = status
	roster[index] = soldier


func _set_health(roster: Array, index: int, health: int) -> void:
	var soldier: Dictionary = roster[index]
	soldier["health"] = health
	roster[index] = soldier


func _set_downed_timer(roster: Array, index: int, timer: int) -> void:
	var soldier: Dictionary = roster[index]
	soldier["downed_ticks_remaining"] = timer
	roster[index] = soldier


func _set_long_paths(state: Variant, team: String, horizontal_step: int) -> void:
	var roster := _roster(state, team)
	for index in range(roster.size()):
		var soldier: Dictionary = roster[index]
		var position: Vector2i = soldier["position"]
		var tile := _position_tile(position)
		var path: Array[Vector2i] = []
		for step in range(1, 11):
			path.append(Vector2i(tile.x + horizontal_step * step, tile.y))
		soldier["path"] = path
		roster[index] = soldier
	state.set("squad" if team == "blue" else "red_squad", roster)


func _suppression(roster_soldier: Dictionary) -> int:
	return int(roster_soldier.get("suppression", 0))


func _status(roster_soldier: Dictionary) -> String:
	return String(roster_soldier.get("status", ""))


func _position_tile(position: Vector2i) -> Vector2i:
	return Vector2i(int(position.x / 1000), int(position.y / 1000))


func _total_suppression(state: Variant) -> int:
	var total := 0
	for soldier: Dictionary in state.squad:
		total += _suppression(soldier)
	for soldier: Dictionary in state.red_squad:
		total += _suppression(soldier)
	return total


func _total_damage_taken(state: Variant) -> int:
	var total := 0
	for soldier: Dictionary in state.squad:
		total += int(state.combat_rules.soldier_health) - int(soldier["health"])
	for soldier: Dictionary in state.red_squad:
		total += int(state.combat_rules.soldier_health) - int(soldier["health"])
	return total
