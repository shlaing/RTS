extends GdUnitTestSuite

const MapGrid = preload("res://sim/map_grid.gd")
const Simulation = preload("res://sim/simulation.gd")
const RULES_PATH := "res://sim/m2_3_behavior_rules.gd"
const BEHAVIOR_YARD_PATH := "res://data/levels/behavior_yard.json"


func test_cover_behavior_rules_load_priorities_and_thresholds() -> void:
	var script: Variant = load(RULES_PATH)
	var rules: Variant = null if script == null else script.load_default()
	assert_object(rules).is_not_null()
	if rules == null:
		return
	assert_int(rules.behavior_interval_ticks).is_equal(5)
	assert_int(rules.prone_suppression_threshold).is_equal(80)
	assert_int(rules.cover_search_radius_tiles).is_equal(8)
	assert_int(rules.cover_resume_suppression).is_equal(40)
	assert_int(rules.cover_slot_minimum_hold_ticks).is_equal(40)
	assert_int(rules.rescue_treatment_ticks).is_equal(120)
	assert_int(rules.rescue_health_percent).is_equal(40)
	assert_int(rules.grenade_fuse_ticks).is_equal(60)
	assert_int(rules.grenade_damage).is_equal(100)
	assert_int(rules.grenade_blast_radius_tiles).is_equal(2)
	assert_int(rules.grenade_dodge_radius_tiles).is_equal(5)
	assert_int(rules.shot_line_duration_milliseconds).is_equal(200)


func test_behavior_yard_loads_cover_and_wall_scenarios() -> void:
	var map: MapGrid = MapGrid.load_file(BEHAVIOR_YARD_PATH)
	assert_object(map).is_not_null()
	if map == null:
		return
	assert_int(map.width).is_equal(24)
	assert_int(map.height).is_equal(16)
	assert_bool(map.blocked_tiles.size() > 0).is_true()
	assert_bool(map.edge_cover_entries.size() >= 6).is_true()


func test_under_fire_soldier_seeks_best_protective_cover() -> void:
	var state: Variant = _cover_state()
	_set_soldier(state, 0, Vector2i(2, 4), 10, Vector2i(10, 4))
	_step_to_next_behavior(state)

	assert_str(String(state.squad[0]["action"])).is_equal("seeking_cover")
	assert_int(int(state.squad[0]["cover_slot"]["level"])).is_equal(MapGrid.COVER_HIGH)
	assert_vector(state.squad[0]["cover_slot"]["tile"]).is_equal(Vector2i(4, 4))


func test_cover_seeking_skips_occupied_cover_slot() -> void:
	var state: Variant = _cover_state()
	_set_soldier(state, 0, Vector2i(2, 4), 10, Vector2i(10, 4))
	_set_soldier(state, 1, Vector2i(4, 4), 0, Vector2i(4, 4))
	_step_to_next_behavior(state)

	assert_vector(state.squad[0]["cover_slot"]["tile"]).is_equal(Vector2i(4, 3))
	assert_bool(state.squad[0]["cover_slot"]["tile"] != state.squad[1]["position"]).is_true()


func test_suppression_eighty_makes_soldier_prone_and_stops_advance() -> void:
	var state: Variant = _cover_state()
	_set_soldier(state, 0, Vector2i(2, 4), 82, Vector2i(10, 4))
	var seeking: Dictionary = state.squad[0]
	seeking["action"] = "seeking_cover"
	seeking["cover_slot"] = {
		"tile": Vector2i(4, 4), "direction": "east", "level": MapGrid.COVER_HIGH
	}
	seeking["path"] = [Vector2i(3, 4), Vector2i(4, 4)]
	state.squad[0] = seeking
	_set_soldier(state, 1, Vector2i(3, 5), 84, Vector2i(10, 5))
	var commands: Array[Dictionary] = []
	for _tick in range(5):
		Simulation.step(state, commands)

	assert_str(String(state.squad[0]["action"])).is_equal("prone")
	assert_array(state.squad[0]["path"]).is_empty()
	assert_str(String(state.squad[1]["action"])).is_equal("prone")
	assert_array(state.squad[1]["path"]).is_empty()


func test_soldier_resumes_saved_move_below_forty_suppression() -> void:
	var state: Variant = _cover_state()
	var cover_slot := {"tile": Vector2i(4, 4), "direction": "east", "level": MapGrid.COVER_HIGH}
	_set_soldier(state, 0, Vector2i(4, 4), 39, Vector2i(10, 4))
	var soldier: Dictionary = state.squad[0]
	soldier["action"] = "in_cover"
	soldier["cover_slot"] = cover_slot
	soldier["cover_ticks"] = 40
	state.squad[0] = soldier
	_step_to_next_behavior(state)

	print("resume debug: ", state.squad[0])
	assert_str(String(state.squad[0]["action"])).is_equal("order")
	assert_vector(state.squad[0]["destination_tile"]).is_equal(Vector2i(10, 4))
	assert_array(state.squad[0]["path"]).is_not_empty()


func test_new_player_order_clears_automatic_cover_destination() -> void:
	var state: Variant = _cover_state()
	_set_soldier(state, 0, Vector2i(4, 4), 10, Vector2i(10, 4))
	var soldier: Dictionary = state.squad[0]
	soldier["action"] = "in_cover"
	soldier["cover_slot"] = {"tile": Vector2i(4, 4), "direction": "east", "level": MapGrid.COVER_HIGH}
	state.squad[0] = soldier
	var commands: Array[Dictionary] = [{"type": "move", "tile_x": 7, "tile_y": 4}]
	Simulation.step(state, commands)

	assert_str(String(state.squad[0]["action"])).is_equal("order")
	assert_vector(state.squad[0]["destination_tile"]).is_not_equal(Vector2i(4, 4))
	assert_bool(Dictionary(state.squad[0]["cover_slot"]).is_empty()).is_true()


func test_one_rescuer_takes_each_casualty_and_drags_to_cover_before_treatment() -> void:
	var state: Variant = _cover_state()
	state.combat_enabled = false
	_set_soldier(state, 0, Vector2i(2, 4), 0, Vector2i(2, 4))
	_set_downed(state, 0)
	_set_soldier(state, 1, Vector2i(2, 5), 0, Vector2i(2, 5))
	_set_soldier(state, 2, Vector2i(1, 6), 0, Vector2i(1, 6))
	_set_downed(state, 2)
	_set_soldier(state, 3, Vector2i(3, 5), 0, Vector2i(3, 5))
	_step_to_next_behavior(state)

	assert_int(_rescuers_assigned_to(state, 0)).is_equal(1)
	assert_int(_rescuers_assigned_to(state, 2)).is_equal(1)
	assert_int(int(state.squad[1]["rescue_target_index"])).is_equal(0)
	assert_int(int(state.squad[3]["rescue_target_index"])).is_equal(2)
	assert_bool(String(state.squad[1]["action"]).begins_with("rescue_")).is_true()

	for _tick in range(40):
		var commands: Array[Dictionary] = []
		Simulation.step(state, commands)
	assert_str(String(state.squad[1]["action"])).is_equal("treating")
	assert_vector(state.squad[0]["position"]).is_equal(state.map.tile_center(Vector2i(4, 4)))

	for _tick in range(120):
		var commands: Array[Dictionary] = []
		Simulation.step(state, commands)
	assert_str(String(state.squad[0]["status"])).is_equal("active")
	assert_int(int(state.squad[0]["health"])).is_equal(40)


func test_interrupted_treatment_restarts_for_full_six_seconds() -> void:
	var state: Variant = _cover_state()
	state.combat_enabled = false
	_set_soldier(state, 0, Vector2i(4, 4), 0, Vector2i(4, 4))
	_set_downed(state, 0)
	_set_soldier(state, 1, Vector2i(4, 4), 0, Vector2i(4, 4))
	var rescuer: Dictionary = state.squad[1]
	rescuer["action"] = "treating"
	rescuer["rescue_target_team"] = "blue"
	rescuer["rescue_target_index"] = 0
	rescuer["treatment_ticks_remaining"] = 70
	rescuer["cover_slot"] = {"tile": Vector2i(4, 4), "direction": "east", "level": MapGrid.COVER_HIGH}
	rescuer["cover_ticks"] = 40
	state.squad[1] = rescuer
	var casualty: Dictionary = state.squad[0]
	casualty["rescued_by_team"] = "blue"
	casualty["rescued_by_index"] = 1
	state.squad[0] = casualty
	_set_suppression(state, 1, 40)
	_step_to_next_behavior(state)
	assert_int(int(state.squad[1]["treatment_ticks_remaining"])).is_equal(120)
	assert_bool(String(state.squad[1]["action"]) != "treating").is_true()

	_set_suppression(state, 1, 0)
	_step_to_next_behavior(state)
	assert_str(String(state.squad[1]["action"])).is_equal("treating")
	assert_int(int(state.squad[1]["treatment_ticks_remaining"])).is_equal(120)


func _cover_state() -> Variant:
	var cover: Array[Dictionary] = [
		{"tile": Vector2i(4, 4), "direction": "east", "level": MapGrid.COVER_HIGH},
		{"tile": Vector2i(4, 3), "direction": "east", "level": MapGrid.COVER_LOW}
	]
	var map := MapGrid.new(16, 9, [], cover)
	var blue_spawns: Array[Vector2i] = [
		Vector2i(2, 4), Vector2i(1, 7), Vector2i(2, 7),
		Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7)
	]
	var red_spawns: Array[Vector2i] = [
		Vector2i(12, 4), Vector2i(13, 4), Vector2i(14, 4),
		Vector2i(12, 5), Vector2i(13, 5), Vector2i(14, 5)
	]
	var state: Variant = Simulation.create_state(3301, map, blue_spawns, red_spawns)
	return state


func _set_soldier(
	state: Variant, index: int, tile: Vector2i, suppression: int, destination: Vector2i
) -> void:
	var soldier: Dictionary = state.squad[index]
	soldier["position"] = state.map.tile_center(tile)
	soldier["destination_tile"] = destination
	soldier["path"] = []
	soldier["suppression"] = suppression
	soldier["latest_shooter_team"] = "red"
	soldier["latest_shooter_index"] = 0
	state.squad[index] = soldier


func _set_downed(state: Variant, index: int) -> void:
	var soldier: Dictionary = state.squad[index]
	soldier["status"] = "downed"
	soldier["health"] = 0
	soldier["downed_ticks_remaining"] = 900
	state.squad[index] = soldier


func _set_suppression(state: Variant, index: int, suppression: int) -> void:
	var soldier: Dictionary = state.squad[index]
	soldier["suppression"] = suppression
	state.squad[index] = soldier


func _rescuers_assigned_to(state: Variant, casualty_index: int) -> int:
	var count := 0
	for soldier: Dictionary in state.squad:
		if String(soldier.get("rescue_target_team", "")) == "blue":
			if int(soldier.get("rescue_target_index", -1)) == casualty_index:
				count += 1
	return count


func _step_to_next_behavior(state: Variant) -> void:
	var empty_commands: Array[Dictionary] = []
	while state.tick_count % 5 != 4:
		Simulation.step(state, empty_commands)
	Simulation.step(state, empty_commands)
