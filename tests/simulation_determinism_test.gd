extends GdUnitTestSuite

const Simulation = preload("res://sim/simulation.gd")
const SimulationState = preload("res://sim/simulation_state.gd")


func test_same_seed_produces_same_hash_after_ten_thousand_ticks() -> void:
	var first_state: SimulationState = Simulation.create_state(12345)
	var second_state: SimulationState = Simulation.create_state(12345)
	var empty_commands: Array[Dictionary] = []

	for _tick in range(10000):
		Simulation.step(first_state, empty_commands)
		Simulation.step(second_state, empty_commands)

	assert_int(first_state.tick_count).is_equal(10000)
	assert_int(second_state.tick_count).is_equal(10000)
	assert_str(Simulation.state_hash(first_state)).is_equal(Simulation.state_hash(second_state))


func test_different_seeds_produce_different_hashes_after_ten_thousand_ticks() -> void:
	var first_state: SimulationState = Simulation.create_state(12345)
	var second_state: SimulationState = Simulation.create_state(54321)
	var empty_commands: Array[Dictionary] = []

	for _tick in range(10000):
		Simulation.step(first_state, empty_commands)
		Simulation.step(second_state, empty_commands)

	assert_int(first_state.tick_count).is_equal(10000)
	assert_int(second_state.tick_count).is_equal(10000)
	assert_str(Simulation.state_hash(first_state)).is_not_equal(Simulation.state_hash(second_state))
