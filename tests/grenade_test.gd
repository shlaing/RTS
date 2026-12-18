extends GdUnitTestSuite

const MapGrid = preload("res://sim/map_grid.gd")
const Simulation = preload("res://sim/simulation.gd")
const Replay = preload("res://sim/replay.gd")
const REPLAY_MAP := "res://data/maps/m1_1_test.json"


func test_test_grenade_command_tracks_fuse_then_explodes_after_sixty_ticks() -> void:
	var state: Variant = _state()
	state.combat_enabled = false
	var command: Array[Dictionary] = [{"type": "test_grenade", "tile_x": 5, "tile_y": 5}]
	assert_bool(Simulation.step(state, command)).is_true()
	assert_int(state.grenades.size()).is_equal(1)
	assert_int(int(state.grenades[0]["ticks_remaining"])).is_equal(59)
	for _tick in range(59):
		var empty: Array[Dictionary] = []
		Simulation.step(state, empty)
	assert_array(state.grenades).is_empty()


func test_grenade_uses_squared_radius_and_deals_one_hundred_damage() -> void:
	var state: Variant = _state()
	state.combat_enabled = false
	_set_position(state, 0, Vector2i(7, 5))
	_set_position(state, 1, Vector2i(8, 7))
	state.grenades.append({"tile": Vector2i(5, 5), "ticks_remaining": 1})
	var empty: Array[Dictionary] = []
	Simulation.step(state, empty)
	assert_int(int(state.squad[0]["health"])).is_equal(0)
	assert_str(String(state.squad[0]["status"])).is_not_equal("active")
	assert_int(int(state.squad[1]["health"])).is_equal(100)


func test_soldier_dodges_to_a_safe_tile_reachable_before_detonation() -> void:
	var state: Variant = _state()
	state.combat_enabled = false
	_set_position(state, 0, Vector2i(5, 5))
	state.grenades.append({"tile": Vector2i(5, 5), "ticks_remaining": 60})
	state.tick_count = 4
	var empty: Array[Dictionary] = []
	Simulation.step(state, empty)
	assert_str(String(state.squad[0]["action"])).is_equal("dodging_grenade")
	assert_array(state.squad[0]["path"]).is_not_empty()
	var destination: Vector2i = state.squad[0]["path"][-1]
	assert_int(destination.distance_squared_to(Vector2i(5, 5))).is_greater(4)


func test_when_no_safe_tile_is_reachable_soldier_uses_available_movement_to_escape() -> void:
	var state: Variant = _state()
	state.combat_enabled = false
	_set_position(state, 0, Vector2i(5, 5))
	state.grenades.append({"tile": Vector2i(5, 5), "ticks_remaining": 1})
	state.tick_count = 4
	var start: Vector2i = state.squad[0]["position"]
	var empty: Array[Dictionary] = []
	Simulation.step(state, empty)
	var moved: Vector2i = state.squad[0]["position"]
	var delta := moved - start
	assert_str(String(state.squad[0]["action"])).is_equal("dodging_grenade_fallback")
	assert_int(delta.x * delta.x + delta.y * delta.y).is_greater(0)
	assert_int(delta.x * delta.x + delta.y * delta.y).is_less_equal(150 * 150)


func test_grenade_command_rejects_out_of_map_target_without_changing_state() -> void:
	var state: Variant = _state()
	var before := Simulation.state_hash(state)
	var command: Array[Dictionary] = [{"type": "test_grenade", "tile_x": 16, "tile_y": 5}]
	assert_bool(Simulation.step(state, command)).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(before)


func test_test_grenade_command_replays_from_json_with_matching_hash() -> void:
	var map: Variant = MapGrid.load_file(REPLAY_MAP)
	var state: Variant = Simulation.create_state(7751, map)
	var commands: Array[Dictionary] = [{"type": "test_grenade", "tile_x": 5, "tile_y": 5}]
	Simulation.step(state, commands)
	var replay := {
		"format_version": 2,
		"seed": "7751",
		"map": REPLAY_MAP,
		"commands": [commands],
		"expected_final_hash": Simulation.state_hash(state)
	}
	var path := ProjectSettings.globalize_path("res://.godot/grenade_command_replay.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(replay))
	file.close()
	var result: Dictionary = Replay.run_file(path)
	assert_bool(result["matches"]).is_true()


func _state() -> Variant:
	var map := MapGrid.new(16, 12, [])
	var blue_spawns: Array[Vector2i] = [
		Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2),
		Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3)
	]
	var red_spawns: Array[Vector2i] = [
		Vector2i(10, 8), Vector2i(11, 8), Vector2i(12, 8),
		Vector2i(10, 9), Vector2i(11, 9), Vector2i(12, 9)
	]
	return Simulation.create_state(9917, map, blue_spawns, red_spawns)


func _set_position(state: Variant, index: int, tile: Vector2i) -> void:
	var soldier: Dictionary = state.squad[index]
	soldier["position"] = state.map.tile_center(tile)
	soldier["destination_tile"] = tile
	soldier["path"] = []
	state.squad[index] = soldier
