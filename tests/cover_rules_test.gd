extends GdUnitTestSuite

const MapGrid = preload("res://sim/map_grid.gd")
const M2CoverRules = preload("res://sim/m2_1_cover_rules.gd")
const COVER_RULES_PATH := "res://sim/combat_geometry.gd"


func test_front_flank_and_rear_cover_table() -> void:
	var geometry: Variant = load(COVER_RULES_PATH)
	assert_object(geometry).is_not_null()
	if geometry == null:
		return
	var rules := M2CoverRules.load_default()
	assert_object(rules).is_not_null()
	if rules == null:
		return
	var cases: Array[Dictionary] = [
		{"name": "front", "shooter": Vector2i(5, 2), "expected": -60},
		{"name": "flank", "shooter": Vector2i(8, 5), "expected": 0},
		{"name": "rear", "shooter": Vector2i(5, 8), "expected": 0},
	]
	var cover: Array[Dictionary] = [
		{"tile": [5, 5], "direction": "north", "level": "high"}
	]
	var map: MapGrid = _load_map(cover)
	assert_object(map).is_not_null()
	if map == null:
		return
	for test_case in cases:
		var modifier: int = geometry.cover_modifier(
			map, test_case["shooter"], Vector2i(5, 5), rules
		)
		assert_int(modifier).override_failure_message(
			"Unexpected cover modifier for %s fire." % test_case["name"]
		).is_equal(test_case["expected"])


func test_diagonal_shot_uses_better_of_two_edges_without_adding() -> void:
	var geometry: Variant = load(COVER_RULES_PATH)
	assert_object(geometry).is_not_null()
	if geometry == null:
		return
	var rules := M2CoverRules.load_default()
	assert_object(rules).is_not_null()
	if rules == null:
		return
	var cover: Array[Dictionary] = [
		{"tile": [5, 5], "direction": "north", "level": "low"},
		{"tile": [5, 5], "direction": "west", "level": "high"},
	]
	var map: MapGrid = _load_map(cover)
	assert_object(map).is_not_null()
	if map == null:
		return

	assert_int(
		geometry.cover_modifier(map, Vector2i(2, 2), Vector2i(5, 5), rules)
	).is_equal(-60)


func test_edge_cover_does_not_block_line_of_sight() -> void:
	var geometry: Variant = load(COVER_RULES_PATH)
	assert_object(geometry).is_not_null()
	if geometry == null:
		return
	var cover: Array[Dictionary] = [
		{"tile": [5, 5], "direction": "north", "level": "high"}
	]
	var map: MapGrid = _load_map(cover)
	assert_object(map).is_not_null()
	if map == null:
		return

	assert_bool(geometry.has_line_of_sight(map, Vector2i(1, 5), Vector2i(9, 5))).is_true()


func test_full_wall_blocks_line_of_sight() -> void:
	var geometry: Variant = load(COVER_RULES_PATH)
	assert_object(geometry).is_not_null()
	if geometry == null:
		return
	var map := MapGrid.new(10, 10, [Vector2i(5, 5)])

	assert_bool(geometry.has_line_of_sight(map, Vector2i(1, 5), Vector2i(9, 5))).is_false()


func test_corner_blocks_line_only_when_both_adjacent_tiles_are_walls() -> void:
	var geometry: Variant = load(COVER_RULES_PATH)
	assert_object(geometry).is_not_null()
	if geometry == null:
		return
	var one_wall := MapGrid.new(5, 5, [Vector2i(2, 1)])
	var both_walls := MapGrid.new(5, 5, [Vector2i(2, 1), Vector2i(1, 2)])

	assert_bool(
		geometry.has_line_of_sight(one_wall, Vector2i(1, 1), Vector2i(3, 3))
	).is_true()
	assert_bool(
		geometry.has_line_of_sight(both_walls, Vector2i(1, 1), Vector2i(3, 3))
	).is_false()


func test_squared_distance_range_includes_exact_limit() -> void:
	var geometry: Variant = load(COVER_RULES_PATH)
	assert_object(geometry).is_not_null()
	if geometry == null:
		return

	assert_bool(geometry.is_in_range(Vector2i(1, 1), Vector2i(4, 5), 5)).is_true()
	assert_bool(geometry.is_in_range(Vector2i(1, 1), Vector2i(4, 6), 5)).is_false()


func test_map_rejects_duplicate_edge_cover_pair() -> void:
	var cover: Array[Dictionary] = [
		{"tile": [5, 5], "direction": "north", "level": "low"},
		{"tile": [5, 5], "direction": "north", "level": "high"},
	]
	assert_object(_load_map(cover)).is_null()


func test_map_rejects_invalid_cover_direction_level_and_out_of_bounds_tile() -> void:
	var invalid_entries: Array[Dictionary] = [
		{"tile": [5, 5], "direction": "northeast", "level": "low"},
		{"tile": [5, 5], "direction": "north", "level": "medium"},
		{"tile": [12, 5], "direction": "north", "level": "high"},
	]
	for entry in invalid_entries:
		var cover: Array[Dictionary] = [entry]
		assert_object(_load_map(cover)).is_null()


func test_firing_range_level_loads_with_low_and_high_cover() -> void:
	var map: MapGrid = MapGrid.load_file("res://data/levels/firing_range.json")
	assert_object(map).is_not_null()
	if map == null:
		return
	var low_count := 0
	var high_count := 0
	for entry in map.edge_cover_entries:
		if int(entry["level"]) == MapGrid.COVER_LOW:
			low_count += 1
		elif int(entry["level"]) == MapGrid.COVER_HIGH:
			high_count += 1
	assert_int(low_count).is_greater(0)
	assert_int(high_count).is_greater(0)


func _load_map(cover: Array[Dictionary]) -> MapGrid:
	var map_data := {
		"width": 12,
		"height": 12,
		"blocked_tiles": [],
		"edge_cover": cover,
	}
	var map_path := ProjectSettings.globalize_path("res://.godot/cover_rules_test_map.json")
	var map_file := FileAccess.open(map_path, FileAccess.WRITE)
	map_file.store_string(JSON.stringify(map_data))
	map_file.close()
	return MapGrid.load_file(map_path)
