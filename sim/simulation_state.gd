class_name SimulationState
extends RefCounted

var tick_count: int = 0
var seed_value: int
var rng: RandomNumberGenerator
var test_counter: int = 0
var map: MapGrid
var unit_position: Vector2i
var unit_path: Array[Vector2i] = []
var last_move_target: Vector2i = Vector2i(-1, -1)
var rules: M1MovementRules


func _init(initial_seed: int, initial_map: MapGrid = null) -> void:
	seed_value = initial_seed
	rng = RandomNumberGenerator.new()
	rng.seed = initial_seed
	map = initial_map if initial_map != null else MapGrid.new(192, 192, [])
	assert(not map.is_blocked(Vector2i.ZERO), "Test unit start tile must be open.")
	unit_position = map.tile_center(Vector2i.ZERO)
	rules = M1MovementRules.load_default()
	assert(rules != null, "M1.1 movement rules are missing or invalid.")
