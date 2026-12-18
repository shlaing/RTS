extends GdUnitTestSuite

const Simulation = preload("res://sim/simulation.gd")
const MainScene = preload("res://game/main.tscn")


func test_g_toggles_view_grid_without_changing_simulation_state() -> void:
	var main_node: Node = MainScene.instantiate()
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


func test_o_toggles_behaviour_overlay_without_changing_simulation_state() -> void:
	var main_node: Node = MainScene.instantiate()
	add_child(main_node)
	var overlay: Variant = main_node.get("behavior_overlay")
	assert_object(overlay).is_not_null()
	if overlay == null:
		main_node.queue_free()
		return
	var state: Variant = main_node.get("state")
	var original_hash: String = Simulation.state_hash(state)
	assert_bool(overlay.visible).is_false()

	var key_event := InputEventKey.new()
	key_event.keycode = KEY_O
	key_event.pressed = true
	main_node.call("_unhandled_input", key_event)
	assert_bool(overlay.visible).is_true()
	assert_str(Simulation.state_hash(state)).is_equal(original_hash)
	main_node.call("_unhandled_input", key_event)
	assert_bool(overlay.visible).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(original_hash)
	main_node.queue_free()
