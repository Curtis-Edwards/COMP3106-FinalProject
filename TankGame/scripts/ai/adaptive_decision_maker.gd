extends RefCounted
class_name AdaptiveDecisionMaker
"""
adaptive_decision_maker.gd

For deciding which movement and shooting strategy the AI tank should use.
"""

# --------------------------------------------------
# Behaviour Definitions
# --------------------------------------------------

const MOVEMENT_BEHAVIOURS: Array[String] = [
	"AGGRESSION",
	"DEFENSIVENESS",
	"INTERCEPTION",
	"EVASION",
	"UNPREDICTABILITY"
]

const SHOOTING_BEHAVIOURS: Array[String] = [
	"DIRECT",
	"RICOCHET",
	"ZONING"
]


# --------------------------------------------------
# Learning Parameters
# --------------------------------------------------

const LEARNING_RATE: float = 0.2
const INITIAL_ESTIMATE: float = 0.5

# Controls how strongly the learned effectiveness
# modifies each behaviour's base weight.
var LEARNING_INFLUENCE: float = 1.0

const LEARNING_CONFIDENCE_TRIALS: float = 5.0

# --------------------------------------------------
# Learned Behaviour Data
# --------------------------------------------------

var behaviour_estimates: Dictionary = {
	"movement": {},
	"shooting": {}
}


# --------------------------------------------------
# Player Context
# --------------------------------------------------

func get_player_context(profile: Dictionary) -> String:

	var aggressiveness := _profile_value(
		profile, "aggressiveness"
	)

	var defensiveness := _profile_value(
		profile, "defensiveness"
	)

	var predictability := _profile_value(
		profile, "movement_predictability"
	)

	var shooting_frequency := _profile_value(
		profile, "shooting_frequency"
	)

	if aggressiveness >= 0.6:
		return "AGGRESSIVE_PLAYER"

	if defensiveness >= 0.6:
		return "DEFENSIVE_PLAYER"

	if predictability >= 0.65:
		return "PREDICTABLE_PLAYER"

	if predictability <= 0.35:
		return "UNPREDICTABLE_PLAYER"

	if shooting_frequency >= 0.8:
		return "FREQUENT_SHOOTER"

	return "BALANCED_PLAYER"


# --------------------------------------------------
# Adaptive Weight Generation
# --------------------------------------------------

func get_movement_weights(profile: Dictionary) -> Dictionary:

	var aggression := _profile_value(
		profile, "aggressiveness"
	)

	var defense := _profile_value(
		profile, "defensiveness"
	)

	var predictability := _profile_value(
		profile, "movement_predictability"
	)

	var shooting_frequency := _profile_value(
		profile, "shooting_frequency"
	)

	var shooting_accuracy := _profile_value(
		profile, "shooting_accuracy"
	)

	var base_weights: Dictionary = {
		# Navigation is the foundation of movement.
		"navigation": 1.0,

		# Approach players who tend to retreat.
		"aggression": 0.2 + 0.8 * defense,

		# Prioritize survival against aggressive shooters.
		"defensiveness": (
			0.2
			+ 0.4 * aggression
			+ 0.4 * shooting_frequency
		),

		# Intercept predictable or defensive players.
		"interception": (
			0.2
			+ 0.6 * predictability
			+ 0.2 * defense
		),

		# Avoid frequent and accurate shooters.
		"evasion": (
			0.2
			+ 0.5 * shooting_frequency
			+ 0.3 * shooting_accuracy
		),

		# Become harder to predict against effective shooters.
		"unpredictability": (
			0.2
			+ 0.4 * shooting_accuracy
			+ 0.4 * predictability
		)
	}

	return _apply_learned_weights(
		"movement",
		base_weights,
		MOVEMENT_BEHAVIOURS,
		profile
	)


func get_shooting_weights(profile: Dictionary) -> Dictionary:

	var defense := _profile_value(
		profile, "defensiveness"
	)

	var predictability := _profile_value(
		profile, "movement_predictability"
	)

	var base_weights: Dictionary = {
		# Prefer direct attacks against predictable players.
		"direct": (
			0.2
			+ 0.6 * predictability
			+ 0.2 * (1.0 - defense)
		),

		# Neutral until shooting opportunities and
		# stage geometry are evaluated.
		"ricochet": 0.5,

		# Restrict movement against defensive players.
		"zoning": (
			0.2
			+ 0.5 * defense
			+ 0.3 * (1.0 - predictability)
		)
	}

	return _apply_learned_weights(
		"shooting",
		base_weights,
		SHOOTING_BEHAVIOURS,
		profile
	)


# --------------------------------------------------
# Learned Weight Adjustment
# --------------------------------------------------

func _apply_learned_weights(
	domain: String,
	base_weights: Dictionary,
	behaviours: Array[String],
	profile: Dictionary
) -> Dictionary:

	var context := get_player_context(profile)

	_initialize_context(domain, context, behaviours)

	var estimates: Dictionary = behaviour_estimates[domain][context]
	var adjusted_weights: Dictionary = {}

	for behaviour in behaviours:

		var base_weight: float = base_weights[behaviour.to_lower()]

		var data: Dictionary = estimates[behaviour]

		var learned_value: float = data["value"]
		var trials: int = data["trials"]

		# Confidence increases as more observations are collected.
		var confidence: float = (
			float(trials)
			/ (float(trials) + LEARNING_CONFIDENCE_TRIALS)
		)

		# Blend the learned estimate with the neutral initial estimate.
		var effective_estimate: float = lerpf(
			INITIAL_ESTIMATE,
			learned_value,
			confidence
		)

		# Successful behaviours receive greater influence.
		# Ineffective behaviours receive less influence.
		var learning_multiplier: float = clampf(
			1.0 + LEARNING_INFLUENCE * (
				effective_estimate - INITIAL_ESTIMATE
			) * 2.0,
			0.0,
			2.0
		)

		adjusted_weights[behaviour.to_lower()] = clampf(
			base_weight * learning_multiplier,
			0.0,
			1.0
		)

	# Navigation is a baseline requirement and is not learned.
	if domain == "movement":
		adjusted_weights["navigation"] = base_weights["navigation"]

	return adjusted_weights


# --------------------------------------------------
# Player Profile Helpers
# --------------------------------------------------

func _profile_value(profile: Dictionary, metric: String) -> float:

	return clampf(
		float(profile.get(metric, 0.5)),
		0.0,
		1.0
	)


# --------------------------------------------------
# Learning From Outcomes
# --------------------------------------------------

func record_movement_outcome(
	context: String,
	behaviour: String,
	reward: float
) -> void:

	_record_outcome(
		"movement",
		context,
		behaviour,
		reward,
		MOVEMENT_BEHAVIOURS
	)


func record_shooting_outcome(
	context: String,
	behaviour: String,
	reward: float
) -> void:

	_record_outcome(
		"shooting",
		context,
		behaviour,
		reward,
		SHOOTING_BEHAVIOURS
	)


func _record_outcome(
	domain: String,
	context: String,
	behaviour: String,
	reward: float,
	behaviours: Array[String]
) -> void:

	if not behaviours.has(behaviour):
		return

	_initialize_context(domain, context, behaviours)

	var estimates: Dictionary = behaviour_estimates[domain][context]
	var data: Dictionary = estimates[behaviour]

	var normalized_reward: float = clampf(reward, 0.0, 1.0)

	var old_value: float = data["value"]

	var new_value: float = (
		old_value
		+ LEARNING_RATE * (normalized_reward - old_value)
	)

	data["value"] = new_value
	data["trials"] += 1


# --------------------------------------------------
# Initialization / Reset
# --------------------------------------------------

func _initialize_context(
	domain: String,
	context: String,
	behaviours: Array[String]
) -> void:

	if not behaviour_estimates.has(domain):
		return

	if not behaviour_estimates[domain].has(context):

		behaviour_estimates[domain][context] = {}

		for behaviour in behaviours:

			behaviour_estimates[domain][context][behaviour] = {
				"value": INITIAL_ESTIMATE,
				"trials": 0
			}


func reset() -> void:
	if GameManager.game_world.ENABLE_ADAPTIVE_LEARNING:
		LEARNING_INFLUENCE = 1.0
	else:
		LEARNING_INFLUENCE = 0.0

	behaviour_estimates = {
		"movement": {},
		"shooting": {}
	}


# --------------------------------------------------
# Information / Debugging
# --------------------------------------------------

func get_behaviour_estimates(
	domain: String,
	context: String
) -> Dictionary:

	if not behaviour_estimates.has(domain):
		return {}

	if not behaviour_estimates[domain].has(context):
		return {}

	return behaviour_estimates[domain][context].duplicate(true)


func get_behaviour_effectiveness(
	domain: String,
	context: String,
	behaviour: String
) -> float:

	var estimates := get_behaviour_estimates(domain, context)

	if not estimates.has(behaviour):
		return INITIAL_ESTIMATE

	return estimates[behaviour]["value"]


func get_behaviour_trials(
	domain: String,
	context: String,
	behaviour: String
) -> int:

	var estimates := get_behaviour_estimates(domain, context)

	if not estimates.has(behaviour):
		return 0

	return estimates[behaviour]["trials"]
