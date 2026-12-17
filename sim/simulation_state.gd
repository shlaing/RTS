class_name SimulationState
extends RefCounted

var tick_count: int = 0
var seed_value: int
var rng: RandomNumberGenerator
var test_counter: int = 0


func _init(initial_seed: int) -> void:
	seed_value = initial_seed
	rng = RandomNumberGenerator.new()
	rng.seed = initial_seed
