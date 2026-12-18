class_name SimulationState
extends RefCounted

var tick_count: int = 0
var seed_value: int
var rng: RandomNumberGenerator
var test_counter: int = 0
var map: MapGrid
var squad: Array[Dictionary] = []
var rules: M1MovementRules
var cover_rules: M2CoverRules
var combat_rules: M2CombatRules
var behavior_rules: M23BehaviorRules
var red_squad: Array[Dictionary] = []
var winner: String = ""
var combat_enabled: bool = false
var grenades: Array[Dictionary] = []
var last_tick_shots: Array[Dictionary] = []


func _init(
	initial_seed: int,
	initial_map: MapGrid = null,
	blue_spawn_tiles: Array[Vector2i] = [],
	red_spawn_tiles: Array[Vector2i] = []
) -> void:
	seed_value = initial_seed
	rng = RandomNumberGenerator.new()
	rng.seed = initial_seed
	map = initial_map if initial_map != null else MapGrid.new(192, 192, [])
	rules = M1MovementRules.load_default()
	assert(rules != null, "M1.1 movement rules are missing or invalid.")
	cover_rules = M2CoverRules.load_default()
	assert(cover_rules != null, "M2.1 cover rules are missing or invalid.")
	combat_rules = M2CombatRules.load_default()
	assert(combat_rules != null, "M2.2 combat rules are missing or invalid.")
	behavior_rules = M23BehaviorRules.load_default()
	assert(behavior_rules != null, "M2.3 behavior rules are missing or invalid.")
	combat_enabled = red_spawn_tiles.size() == 6
	var default_blue_tiles: Array[Vector2i] = [
		Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)
	]
	var default_red_tiles: Array[Vector2i] = [
		Vector2i(9, 9), Vector2i(10, 9), Vector2i(11, 9),
		Vector2i(9, 10), Vector2i(10, 10), Vector2i(11, 10)
	]
	var blue_tiles := (
		blue_spawn_tiles if blue_spawn_tiles.size() == 6 else _fallback_tiles(default_blue_tiles)
	)
	var red_tiles := (
		red_spawn_tiles if red_spawn_tiles.size() == 6 else _fallback_tiles(default_red_tiles)
	)
	for tile in blue_tiles:
		squad.append(_new_soldier(tile))
	for tile in red_tiles:
		red_squad.append(_new_soldier(tile))


func _fallback_tiles(desired_tiles: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var occupied: Dictionary = {}
	for desired in desired_tiles:
		var chosen := desired
		if not map.is_in_bounds(chosen) or map.is_blocked(chosen) or occupied.has(chosen):
			for y in range(map.height):
				var found := false
				for x in range(map.width):
					var candidate := Vector2i(x, y)
					if not map.is_blocked(candidate) and not occupied.has(candidate):
						chosen = candidate
						found = true
						break
				if found:
					break
		assert(
			not occupied.has(chosen) and not map.is_blocked(chosen),
			"Map needs six open tiles per squad."
		)
		occupied[chosen] = true
		result.append(chosen)
	return result


func _new_soldier(tile: Vector2i) -> Dictionary:
	return {
		"position": map.tile_center(tile), "destination_tile": tile, "path": [],
		"health": combat_rules.soldier_health, "suppression": 0, "status": "active",
		"downed_ticks_remaining": 0, "fire_cooldown": combat_rules.first_shot_tick,
		"suppression_decay_remainder": 0, "action": "order", "cover_slot": {},
		"cover_ticks": 0, "latest_shooter_team": "", "latest_shooter_index": -1,
		"rescue_target_team": "", "rescue_target_index": -1,
		"rescued_by_team": "", "rescued_by_index": -1,
		"treatment_ticks_remaining": 0, "resume_action": "",
		"resume_path": []
	}
