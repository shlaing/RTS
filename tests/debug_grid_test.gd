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


func test_t_sends_test_grenade_at_mouse_tile() -> void:
	var main_node: Node = MainScene.instantiate()
	add_child(main_node)
	var state: Variant = main_node.get("state")
	var viewport_size: Vector2 = main_node.get_viewport().get_visible_rect().size
	main_node.call("_throw_test_grenade", viewport_size / 2.0)
	assert_int(state.grenades.size()).is_equal(1)
	main_node.queue_free()


func test_shot_line_rendering_reads_sim_trace_without_changing_hash() -> void:
	var main_node: Node = MainScene.instantiate()
	add_child(main_node)
	var state: Variant = main_node.get("state")
	var empty_trace_hash: String = Simulation.state_hash(state)
	state.last_tick_shots.append({
		"team": "blue", "from": Vector2i(2500, 2500), "to": Vector2i(9500, 9500)
	})
	var trace_hash: String = Simulation.state_hash(state)
	assert_str(trace_hash).is_not_equal(empty_trace_hash)
	main_node.call("_show_shot_lines")
	var lines: Variant = main_node.get("shot_line_nodes")
	assert_int(lines.size()).is_equal(1)
	assert_str(Simulation.state_hash(state)).is_equal(trace_hash)
	main_node.call("_update_shot_line_lifetimes", 0.21)
	assert_array(lines).is_empty()
	main_node.queue_free()


func test_behavior_overlay_shows_downed_and_dead_status() -> void:
	var main_node: Node = MainScene.instantiate()
	add_child(main_node)
	var state: Variant = main_node.get("state")
	var downed: Dictionary = state.squad[2]
	downed["status"] = "downed"
	downed["action"] = "prone"
	state.squad[2] = downed
	var dead: Dictionary = state.squad[5]
	dead["status"] = "dead"
	state.squad[5] = dead
	main_node.call("_update_soldier_positions")
	var overlay: Label = main_node.get("behavior_overlay")
	assert_bool(overlay.text.contains("Blue 3: prone | status downed | cover -")).is_true()
	assert_bool(overlay.text.contains("Blue 6: order | status dead | cover -")).is_true()
	main_node.queue_free()


func test_b_toggles_all_bubbles_and_state_changes_refresh_their_text() -> void:
	var main_node: Node = MainScene.instantiate()
	add_child(main_node)
	var state: Variant = main_node.get("state")
	var bubbles: Array = main_node.get("soldier_bubbles")
	assert_int(bubbles.size()).is_equal(12)
	var bubble: Label3D = bubbles[0]
	var red_bubble: Label3D = bubbles[6]
	assert_str(bubble.text).is_equal("B Order")
	assert_str(red_bubble.text).is_equal("R Order")
	assert_bool(bubble.visible).is_true()
	assert_bool(bubble.fixed_size).is_true()
	assert_bool(bubble.no_depth_test).is_true()
	assert_int(bubble.font_size).is_equal(10)
	assert_float(bubble.modulate.r).is_equal(1.0)
	assert_float(bubble.modulate.g).is_equal(1.0)
	assert_float(bubble.modulate.b).is_equal(1.0)
	assert_float(red_bubble.modulate.r).is_equal(1.0)
	assert_float(red_bubble.modulate.g).is_equal(1.0)
	assert_float(red_bubble.modulate.b).is_equal(1.0)
	var backgrounds := main_node.find_children("SoldierBubbleBackground*", "Sprite3D", true, false)
	assert_array(backgrounds).is_empty()
	var first_soldier: Dictionary = state.squad[0]
	first_soldier["action"] = "seeking_cover"
	state.squad[0] = first_soldier
	var current_hash: String = Simulation.state_hash(state)
	main_node.call("_update_soldier_positions")
	assert_str(bubble.text).is_equal("B Seeking cover")
	assert_str(Simulation.state_hash(state)).is_equal(current_hash)
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_B
	toggle.pressed = true
	main_node.call("_unhandled_input", toggle)
	assert_bool(bubble.visible).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(current_hash)
	first_soldier = state.squad[0]
	first_soldier["status"] = "downed"
	state.squad[0] = first_soldier
	current_hash = Simulation.state_hash(state)
	main_node.call("_update_soldier_positions")
	assert_str(bubble.text).is_equal("B Downed")
	assert_bool(bubble.visible).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(current_hash)
	main_node.call("_unhandled_input", toggle)
	assert_bool(bubble.visible).is_true()
	assert_str(Simulation.state_hash(state)).is_equal(current_hash)
	main_node.queue_free()
