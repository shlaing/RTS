extends Node3D

const MapGridScript = preload("res://sim/map_grid.gd")
const SimulationScript = preload("res://sim/simulation.gd")
const MouseTileMapper = preload("res://view/mouse_tile_mapper.gd")
const TICK_SECONDS := 0.05

var map: MapGrid
var state: SimulationState
var camera: Camera3D
var soldier_meshes: Array[MeshInstance3D] = []
var accumulator := 0.0
var selected := false
var camera_target := Vector3(6.0, 0.0, 6.0)
var camera_yaw := 0.0
var camera_size := 18.0
var previous_positions: Array[Vector2i] = []


func _ready() -> void:
	_define_pan_actions()
	map = MapGridScript.load_file("res://data/maps/m1_1_test.json")
	state = SimulationScript.create_state(1, map)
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
	var direction := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if direction != Vector2.ZERO:
		var planar := Vector3(direction.x, 0.0, direction.y).rotated(Vector3.UP, camera_yaw)
		camera_target += planar * delta * 12.0
	_update_camera()
	accumulator += delta
	while accumulator >= TICK_SECONDS:
		previous_positions.clear()
		for soldier: Dictionary in state.squad:
			previous_positions.append(soldier["position"])
		var empty_commands: Array[Dictionary] = []
		SimulationScript.step(state, empty_commands)
		accumulator -= TICK_SECONDS
		_update_soldier_positions()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			camera_yaw -= PI / 2.0
			_update_camera()
		elif event.keycode == KEY_E:
			camera_yaw += PI / 2.0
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
		elif event.button_index == MOUSE_BUTTON_RIGHT and selected:
			var tile := MouseTileMapper.screen_to_tile(camera, event.position, map)
			if tile.x >= 0:
				var move_commands: Array[Dictionary] = [{"type": "move", "tile_x": tile.x, "tile_y": tile.y}]
				SimulationScript.step(state, move_commands)


func _build_world() -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(map.width, map.height)
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(map.width / 2.0, -0.05, map.height / 2.0)
	add_child(floor_mesh)
	for blocked_tile in map.blocked_tiles:
		var obstacle := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.9, 0.8, 0.9)
		obstacle.mesh = box
		obstacle.position = Vector3(blocked_tile.x + 0.5, 0.4, blocked_tile.y + 0.5)
		add_child(obstacle)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = camera_size
	camera.current = true
	add_child(camera)
	_update_camera()
	for index in range(6):
		var soldier := MeshInstance3D.new()
		var shape := CapsuleMesh.new()
		shape.radius = 0.22
		shape.height = 0.9
		soldier.mesh = shape
		soldier.position.y = 0.45
		add_child(soldier)
		soldier_meshes.append(soldier)


func _update_camera() -> void:
	if camera == null:
		return
	camera.size = camera_size
	var offset := Vector3(0.0, 12.0, 12.0).rotated(Vector3.UP, camera_yaw)
	camera.position = camera_target + offset
	camera.look_at(camera_target, Vector3.UP)


func _sync_positions() -> void:
	previous_positions.clear()
	for soldier: Dictionary in state.squad:
		previous_positions.append(soldier["position"])
	_update_soldier_positions()


func _update_soldier_positions() -> void:
	for index in range(state.squad.size()):
		var soldier: Dictionary = state.squad[index]
		var position: Vector2i = soldier["position"]
		var previous: Vector2i = (
			previous_positions[index]
			if previous_positions.size() == state.squad.size()
			else position
		)
		var weight := clampf(accumulator / TICK_SECONDS, 0.0, 1.0)
		var smooth_x := lerpf(previous.x, position.x, weight) / 1000.0
		var smooth_z := lerpf(previous.y, position.y, weight) / 1000.0
		soldier_meshes[index].position = Vector3(smooth_x, 0.45, smooth_z)
