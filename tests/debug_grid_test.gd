extends GdUnitTestSuite

const Simulation = preload("res://sim/simulation.gd")


func test_g_toggles_view_grid_without_changing_simulation_state() -> void:
	var main_scene: PackedScene = load("res://game/main.tscn")
	var main_node: Node = main_scene.instantiate()
	add_child(main_node)
	var grid: Variant = main_node.get("debug_grid")
	assert_object(grid).is_not_null()
	if grid == null:
		main_node.queue_free()
		return
	var state: Variant = main_node.get("state")
	var original_hash: String = Simulation.state_hash(state)
	assert_bool(grid.visible).is_false()

	var key_event := InputEventKey.new()
	key_event.keycode = KEY_G
	key_event.pressed = true
	main_node.call("_unhandled_input", key_event)
	assert_bool(grid.visible).is_true()
	assert_str(Simulation.state_hash(state)).is_equal(original_hash)
	main_node.call("_unhandled_input", key_event)
	assert_bool(grid.visible).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(original_hash)
	main_node.queue_free()
