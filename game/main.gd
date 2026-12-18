extends Node3D

const MapGridScript = preload("res://sim/map_grid.gd")
const SimulationScript = preload("res://sim/simulation.gd")
const MouseTileMapper = preload("res://view/mouse_tile_mapper.gd")
const IsometricCamera = preload("res://view/isometric_camera.gd")
const SoldierBubbleTextScript = preload("res://view/soldier_bubble_text.gd")
const TICK_SECONDS := 0.05

var map: MapGrid
var state: SimulationState
var camera: Camera3D
var debug_grid: MeshInstance3D
var behavior_overlay: Label
var soldier_meshes: Array[MeshInstance3D] = []
var soldier_bubbles: Array[Label3D] = []
var selection_markers: Array[MeshInstance3D] = []
var accumulator := 0.0
var selected := false
var bubbles_visible := true
var camera_target := Vector3(6.0, 0.0, 6.0)
var camera_yaw := 45.0
var camera_size := 18.0
var previous_positions: Array[Vector2i] = []
var blue_soldier_material: StandardMaterial3D
var red_soldier_material: StandardMaterial3D
var downed_material: StandardMaterial3D
var dead_material: StandardMaterial3D
var rendered_status: Array[String] = []
var shot_line_nodes: Array[Dictionary] = []


func _ready() -> void:
	_define_pan_actions()
	map = MapGridScript.load_file("res://data/levels/firing_range.json")
	assert(
		SoldierBubbleTextScript.is_config_valid(),
		"Soldier bubble text data is missing or invalid."
	)
	var red_spawns: Array[Vector2i] = [
		Vector2i(9, 9), Vector2i(10, 9), Vector2i(11, 9),
		Vector2i(9, 10), Vector2i(10, 10), Vector2i(11, 10)
	]
	state = SimulationScript.create_state(1, map, [], red_spawns)
	camera_target = Vector3(map.width / 2.0, 0.0, map.height / 2.0)
	_build_world()
	_sync_positions()


func _define_pan_actions() -> void:
	var actions: Array[String] = ["move_left", "move_right", "move_forward", "move_back"]
	for action: String in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var key_map := {"move_left": KEY_A, "move_right": KEY_D, "move_forward": KEY_W, "move_back": KEY_S}
	for action: String in key_map:
		var key_event := InputEventKey.new()
		key_event.physical_keycode = key_map[action]
		InputMap.action_add_event(action, key_event)


func _process(delta: float) -> void:
	_update_shot_line_lifetimes(delta)
	var direction := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if direction != Vector2.ZERO:
		var pan_direction := IsometricCamera.pan_direction(direction, camera_yaw)
		camera_target += pan_direction * delta * 12.0
	_update_camera()
	accumulator += delta
	while accumulator >= TICK_SECONDS:
		previous_positions.clear()
		for soldier: Dictionary in _all_soldiers():
			previous_positions.append(soldier["position"])
		var empty_commands: Array[Dictionary] = []
		SimulationScript.step(state, empty_commands)
		accumulator -= TICK_SECONDS
		_update_soldier_positions()
		_show_shot_lines()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_G:
			debug_grid.visible = not debug_grid.visible
		elif event.keycode == KEY_O:
			behavior_overlay.visible = not behavior_overlay.visible
		elif event.keycode == KEY_B:
			bubbles_visible = not bubbles_visible
			for bubble in soldier_bubbles:
				bubble.visible = bubbles_visible
		elif event.keycode == KEY_T:
			_throw_test_grenade(get_viewport().get_mouse_position())
		elif event.keycode == KEY_Q:
			camera_yaw -= 90.0
			_update_camera()
		elif event.keycode == KEY_E:
			camera_yaw += 90.0
			_update_camera()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_size = maxf(6.0, camera_size * 0.88)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_size = minf(40.0, camera_size / 0.88)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var tile := MouseTileMapper.screen_to_tile(camera, event.position, map)
			selected = false
			for soldier: Dictionary in state.squad:
				var position: Vector2i = soldier["position"]
				if Vector2i(int(position.x / 1000), int(position.y / 1000)) == tile:
					selected = true
			_set_selection_visible()
		elif event.button_index == MOUSE_BUTTON_RIGHT and selected:
			var tile := MouseTileMapper.screen_to_tile(camera, event.position, map)
			if tile.x >= 0:
				var move_commands: Array[Dictionary] = [{"type": "move", "tile_x": tile.x, "tile_y": tile.y}]
				SimulationScript.step(state, move_commands)


func _build_world() -> void:
	var ground_material := _material(Color("496b58"))
	var wall_material := _material(Color("b06d3b"))
	var low_cover_material := _material(Color("c1a05b"))
	var high_cover_material := _material(Color("6f91a8"))
	var soldier_material := _material(Color("e6dfaa"))
	blue_soldier_material = soldier_material
	red_soldier_material = _material(Color("c94b4b"))
	var selection_material := _material(Color("37e6df"))
	downed_material = _material(Color("e2a83f"))
	dead_material = _material(Color("44484d"))
	_add_lighting()
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(map.width, map.height)
	floor_mesh.mesh = plane
	floor_mesh.material_override = ground_material
	floor_mesh.position = Vector3(map.width / 2.0, -0.05, map.height / 2.0)
	add_child(floor_mesh)
	_build_debug_grid()
	_build_behavior_overlay()
	for blocked_tile in map.blocked_tiles:
		var obstacle := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.9, 0.8, 0.9)
		obstacle.mesh = box
		obstacle.material_override = wall_material
		obstacle.position = Vector3(blocked_tile.x + 0.5, 0.4, blocked_tile.y + 0.5)
		add_child(obstacle)
	for cover_entry in map.edge_cover_entries:
		var cover_tile: Vector2i = cover_entry["tile"]
		var cover_direction: String = cover_entry["direction"]
		var cover_level: int = cover_entry["level"]
		var cover_mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		var cover_height := 0.4 if cover_level == MapGridScript.COVER_LOW else 0.85
		if cover_direction == "north" or cover_direction == "south":
			box.size = Vector3(0.9, cover_height, 0.16)
		else:
			box.size = Vector3(0.16, cover_height, 0.9)
		cover_mesh.mesh = box
		cover_mesh.material_override = (
			low_cover_material
			if cover_level == MapGridScript.COVER_LOW
			else high_cover_material
		)
		var cover_position := Vector3(cover_tile.x + 0.5, cover_height / 2.0, cover_tile.y + 0.5)
		match cover_direction:
			"north":
				cover_position.z = cover_tile.y + 0.08
			"east":
				cover_position.x = cover_tile.x + 0.92
			"south":
				cover_position.z = cover_tile.y + 0.92
			"west":
				cover_position.x = cover_tile.x + 0.08
		cover_mesh.position = cover_position
		add_child(cover_mesh)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect_ratio := viewport_size.x / maxf(viewport_size.y, 1.0)
	camera_size = IsometricCamera.frame_size(map.width, map.height, aspect_ratio)
	camera.size = camera_size
	camera.current = true
	add_child(camera)
	_update_camera()
	for index in range(12):
		var soldier := MeshInstance3D.new()
		var shape := CapsuleMesh.new()
		shape.radius = 0.22
		shape.height = 0.9
		soldier.mesh = shape
		soldier.material_override = blue_soldier_material if index < 6 else red_soldier_material
		soldier.position.y = 0.45
		add_child(soldier)
		soldier_meshes.append(soldier)
		rendered_status.append("active")
		var bubble := Label3D.new()
		bubble.name = "SoldierBubble%d" % index
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.no_depth_test = true
		bubble.fixed_size = true
		bubble.font_size = int(SoldierBubbleTextScript.appearance()["font_size"])
		bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bubble.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bubble.outline_size = 0
		bubble.modulate = Color.WHITE
		bubble.visible = bubbles_visible
		add_child(bubble)
		soldier_bubbles.append(bubble)
		if index >= 6:
			continue
		var marker := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.28
		ring.outer_radius = 0.38
		marker.mesh = ring
		marker.material_override = selection_material
		marker.position.y = 0.025
		marker.visible = false
		add_child(marker)
		selection_markers.append(marker)


func _build_debug_grid() -> void:
	var line_material := StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_material.albedo_color = Color(0.82, 0.91, 1.0, 0.55)
	var line_mesh := ImmediateMesh.new()
	line_mesh.surface_begin(Mesh.PRIMITIVE_LINES, line_material)
	for x in range(map.width + 1):
		line_mesh.surface_add_vertex(Vector3(x, 0.015, 0.0))
		line_mesh.surface_add_vertex(Vector3(x, 0.015, map.height))
	for y in range(map.height + 1):
		line_mesh.surface_add_vertex(Vector3(0.0, 0.015, y))
		line_mesh.surface_add_vertex(Vector3(map.width, 0.015, y))
	line_mesh.surface_end()
	debug_grid = MeshInstance3D.new()
	debug_grid.name = "DebugGrid"
	debug_grid.mesh = line_mesh
	debug_grid.visible = false
	add_child(debug_grid)


func _build_behavior_overlay() -> void:
	var layer := CanvasLayer.new()
	behavior_overlay = Label.new()
	behavior_overlay.name = "BehaviorOverlay"
	behavior_overlay.position = Vector2(12.0, 12.0)
	behavior_overlay.add_theme_color_override("font_color", Color("f4f1df"))
	behavior_overlay.add_theme_color_override("font_shadow_color", Color("101418"))
	behavior_overlay.add_theme_constant_override("shadow_offset_x", 1)
	behavior_overlay.add_theme_constant_override("shadow_offset_y", 1)
	behavior_overlay.visible = false
	layer.add_child(behavior_overlay)
	add_child(layer)


func _add_lighting() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("202832")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d3dded")
	environment.ambient_light_energy = 0.65
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.light_color = Color("fff1d8")
	sun.light_energy = 1.1
	add_child(sun)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material


func _set_selection_visible() -> void:
	for marker in selection_markers:
		marker.visible = selected


func _throw_test_grenade(screen_position: Vector2) -> void:
	var tile := MouseTileMapper.screen_to_tile(camera, screen_position, map)
	if tile.x < 0:
		return
	previous_positions.clear()
	for soldier: Dictionary in _all_soldiers():
		previous_positions.append(soldier["position"])
	var grenade_command: Array[Dictionary] = [{
		"type": "test_grenade", "tile_x": tile.x, "tile_y": tile.y
	}]
	SimulationScript.step(state, grenade_command)
	_update_soldier_positions()
	_show_shot_lines()


func _show_shot_lines() -> void:
	for shot in state.last_tick_shots:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color("5db8ff") if shot["team"] == "blue" else Color("ff665c")
		var mesh := ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
		var from_position: Vector2i = shot["from"]
		var to_position: Vector2i = shot["to"]
		mesh.surface_add_vertex(Vector3(from_position.x / 1000.0, 0.78, from_position.y / 1000.0))
		mesh.surface_add_vertex(Vector3(to_position.x / 1000.0, 0.78, to_position.y / 1000.0))
		mesh.surface_end()
		var line := MeshInstance3D.new()
		line.mesh = mesh
		add_child(line)
		shot_line_nodes.append({
			"node": line,
			"remaining": float(state.behavior_rules.shot_line_duration_milliseconds) / 1000.0
		})


func _update_shot_line_lifetimes(delta: float) -> void:
	for index in range(shot_line_nodes.size() - 1, -1, -1):
		var entry: Dictionary = shot_line_nodes[index]
		entry["remaining"] = float(entry["remaining"]) - delta
		if float(entry["remaining"]) <= 0.0:
			var line: MeshInstance3D = entry["node"]
			line.queue_free()
			shot_line_nodes.remove_at(index)
		else:
			shot_line_nodes[index] = entry

func _update_camera() -> void:
	if camera == null:
		return
	camera.size = camera_size
	IsometricCamera.place_camera(camera, camera_target, 12.0, camera_yaw)


func _sync_positions() -> void:
	previous_positions.clear()
	for soldier: Dictionary in _all_soldiers():
		previous_positions.append(soldier["position"])
	_update_soldier_positions()


func _update_soldier_positions() -> void:
	var soldiers := _all_soldiers()
	var overlay_lines: Array[String] = []
	for index in range(soldiers.size()):
		var soldier: Dictionary = soldiers[index]
		var position: Vector2i = soldier["position"]
		var previous: Vector2i = (
			previous_positions[index]
			if previous_positions.size() == soldiers.size()
			else position
		)
		var weight := clampf(accumulator / TICK_SECONDS, 0.0, 1.0)
		var smooth_x := lerpf(previous.x, position.x, weight) / 1000.0
		var smooth_z := lerpf(previous.y, position.y, weight) / 1000.0
		var mesh := soldier_meshes[index]
		var status := String(soldier["status"])
		var bubble := soldier_bubbles[index]
		var display_text := SoldierBubbleTextScript.text_for_state(
			soldier, "blue" if index < 6 else "red"
		)
		if bubble.text != display_text:
			bubble.text = display_text
		bubble.render_priority = 1
		bubble.position = Vector3(smooth_x, 1.2, smooth_z)
		var cover_text := "-"
		var cover_slot: Dictionary = soldier["cover_slot"]
		if not cover_slot.is_empty():
			var cover_tile: Vector2i = cover_slot["tile"]
			cover_text = "%d,%d %s" % [cover_tile.x, cover_tile.y, cover_slot["direction"]]
		overlay_lines.append(
			"%s %d: %s | status %s | cover %s | suppression %d"
			% [
				"Blue" if index < 6 else "Red", index % 6 + 1,
				soldier["action"], status, cover_text, soldier["suppression"]
			]
		)
		if rendered_status[index] != status:
			_set_soldier_appearance(mesh, index, status)
			rendered_status[index] = status
		var height := 0.45
		if status == "downed":
			height = 0.09
		elif status == "dead":
			height = 0.18
		mesh.position = Vector3(smooth_x, height, smooth_z)
		if index < selection_markers.size():
			selection_markers[index].position = Vector3(smooth_x, 0.025, smooth_z)
			selection_markers[index].visible = selected and String(soldier["status"]) == "active"
	if behavior_overlay != null:
		behavior_overlay.text = "\n".join(overlay_lines)


func _all_soldiers() -> Array[Dictionary]:
	var soldiers: Array[Dictionary] = []
	soldiers.append_array(state.squad)
	soldiers.append_array(state.red_squad)
	return soldiers


func _set_soldier_appearance(mesh: MeshInstance3D, index: int, status: String) -> void:
	match status:
		"downed":
			var downed_shape := BoxMesh.new()
			downed_shape.size = Vector3(0.65, 0.18, 0.4)
			mesh.mesh = downed_shape
			mesh.material_override = downed_material
		"dead":
			var dead_shape := SphereMesh.new()
			dead_shape.radius = 0.18
			dead_shape.height = 0.36
			mesh.mesh = dead_shape
			mesh.material_override = dead_material
		_:
			var active_shape := CapsuleMesh.new()
			active_shape.radius = 0.22
			active_shape.height = 0.9
			mesh.mesh = active_shape
			mesh.material_override = blue_soldier_material if index < 6 else red_soldier_material
