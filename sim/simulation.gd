class_name Simulation
extends RefCounted


static func create_state(initial_seed: int) -> SimulationState:
	return SimulationState.new(initial_seed)


static func step(state: SimulationState, commands: Array[Dictionary]) -> void:
	assert(commands.is_empty(), "M0.2 only supports an empty command list.")
	state.tick_count += 1
	state.rng.randi()


static func state_hash(state: SimulationState) -> String:
	# Canonical hash field order: tick_count, seed_value, rng.state.
	# Add future state fields here in a documented canonical order.
	var canonical_state := "%d|%d|%d" % [state.tick_count, state.seed_value, state.rng.state]
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(canonical_state.to_utf8_buffer())
	return hasher.finish().hex_encode()
