extends GdUnitTestSuite

const BUBBLE_TEXT_PATH := "res://view/soldier_bubble_text.gd"

const ACTION_LABELS := {
	"order": "Order",
	"prone": "Prone",
	"seeking_cover": "Seeking cover",
	"in_cover": "In cover",
	"rescue_approach": "Rescuing",
	"rescue_drag": "Rescuing",
	"rescue_assigned": "Rescuing",
	"treating": "Treating",
	"dodging_grenade": "Dodging",
	"dodging_grenade_fallback": "Dodging"
}
const STATUSES: Array[String] = ["active", "downed", "dead"]


func test_state_text_covers_every_action_status_and_team_combination() -> void:
	var formatter_script: Variant = load(BUBBLE_TEXT_PATH)
	assert_object(formatter_script).is_not_null()
	if formatter_script == null:
		return
	assert_bool(formatter_script.is_config_valid()).is_true()
	for team: String in ["blue", "red"]:
		var prefix := "B" if team == "blue" else "R"
		for status: String in STATUSES:
			for action: String in ACTION_LABELS.keys():
				var expected_action: String = ACTION_LABELS[action]
				var expected: String = (
					expected_action if status == "active" else status.capitalize()
				)
				var soldier_state := {"team": team, "status": status, "action": action}
				assert_str(formatter_script.text_for_state(soldier_state, team)).is_equal(
					"%s %s" % [prefix, expected]
				)
