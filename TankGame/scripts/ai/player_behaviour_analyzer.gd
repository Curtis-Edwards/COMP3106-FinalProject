extends RefCounted
class_name PlayerBehaviourAnalyzer
"""
player_behaviour_analyzer.gd

For analyzing the players movement and shooting behaviour.
"""

# --------------------------------------------------
# Configuration
# --------------------------------------------------

# Minimum radial velocity to count as approaching or retreating.
const RADIAL_VELOCITY_THRESHOLD: float = 20.0

# Shooting frequency at which the normalized score reaches 1.
const MAX_SHOTS_PER_MINUTE: float = 60.0

# How quickly the cumulative profile adapts to new rounds.
const PROFILE_LEARNING_RATE: float = 0.3

const INITIAL_PROFILE: Dictionary = {
	"aggressiveness": 0.5,
	"defensiveness": 0.5,
	"movement_predictability": 0.5,
	"shooting_frequency": 0.0,
	"shooting_accuracy": 0.0
}


# --------------------------------------------------
# Behaviour Profile
# --------------------------------------------------

var behaviour_profile: Dictionary = INITIAL_PROFILE.duplicate(true)

var rounds_analyzed: int = 0


# --------------------------------------------------
# Public Functions
# --------------------------------------------------

# Analyze a completed round and update the cumulative profile.
func analyze_round(round_data: RoundData) -> Dictionary:

	var round_profile := {
		"aggressiveness": 0.5,
		"defensiveness": 0.5,
		"movement_predictability": 0.5,
		"shooting_frequency": 0.0,
		"shooting_accuracy": round_data.get_player_accuracy()
	}

	_analyze_movement(
		round_data.player_movement_samples,
		round_profile
	)

	_analyze_shooting(
		round_data,
		round_profile
	)

	_update_profile(round_profile)

	rounds_analyzed += 1

	return get_behaviour_profile()


# Return a copy of the cumulative behavioural profile.
func get_behaviour_profile() -> Dictionary:

	return behaviour_profile.duplicate(true)


# Reset all accumulated knowledge.
func reset() -> void:
	behaviour_profile = INITIAL_PROFILE.duplicate(true)
	rounds_analyzed = 0


# --------------------------------------------------
# Movement Analysis
# --------------------------------------------------

func _analyze_movement(
	samples: Array[Dictionary],
	profile: Dictionary
) -> void:

	if samples.size() < 2:
		return

	var approaching_time: float = 0.0
	var retreating_time: float = 0.0
	var neutral_time: float = 0.0

	var transition_counts: Dictionary = {}

	var total_transitions: int = 0

	for i in range(samples.size()):

		var sample: Dictionary = samples[i]

		# Calculate time spent approaching or retreating.
		if i > 0:

			var previous_sample: Dictionary = samples[i - 1]

			var delta_time: float = (
				float(sample["time"])
				- float(previous_sample["time"])
			)

			if delta_time > 0.0:

				var player_position: Vector2 = sample["position"]
				var enemy_position: Vector2 = sample["enemy_position"]

				var player_velocity: Vector2 = sample["velocity"]

				var direction_to_enemy: Vector2 = (
					player_position.direction_to(enemy_position)
				)

				# Positive means moving toward the enemy.
				var radial_velocity: float = (
					player_velocity.dot(direction_to_enemy)
				)

				if radial_velocity > RADIAL_VELOCITY_THRESHOLD:
					approaching_time += delta_time

				elif radial_velocity < -RADIAL_VELOCITY_THRESHOLD:
					retreating_time += delta_time

				else:
					neutral_time += delta_time

			# Record movement state transitions.
			var previous_state: String = previous_sample["state"]
			var current_state: String = sample["state"]

			if not transition_counts.has(previous_state):
				transition_counts[previous_state] = {}

			if not transition_counts[previous_state].has(current_state):
				transition_counts[previous_state][current_state] = 0

			transition_counts[previous_state][current_state] += 1

			total_transitions += 1

	var total_time: float = (
		approaching_time
		+ retreating_time
		+ neutral_time
	)

	if total_time > 0.0:

		profile["aggressiveness"] = (
			approaching_time / total_time
		)

		profile["defensiveness"] = (
			retreating_time / total_time
		)

	profile["movement_predictability"] = (
		_calculate_transition_predictability(
			transition_counts,
			total_transitions
		)
	)


# Calculate predictability using normalized transition entropy.
func _calculate_transition_predictability(
	transition_counts: Dictionary,
	total_transitions: int
) -> float:
	if total_transitions < 5:
		return 0.5

	var weighted_entropy: float = 0.0
	var transition_weight: float = 0.0

	for state in transition_counts:
		var next_states: Dictionary = transition_counts[state]
		var state_total: int = 0

		for count in next_states.values():
			state_total += count

		# Ignore states without enough observations.
		if state_total < 5:
			continue

		var entropy: float = 0.0

		for count in next_states.values():
			var probability: float = float(count) / state_total
			entropy -= probability * log(probability)

		# Normalize against the maximum possible entropy.
		var normalized_entropy: float = entropy / log(
			float(MarkovMovementModel.MOVEMENT_STATES.size())
		)

		weighted_entropy += normalized_entropy * state_total
		transition_weight += state_total

	if transition_weight == 0.0:
		return 0.5

	var average_entropy: float = weighted_entropy / transition_weight

	return clampf(1.0 - average_entropy, 0.0, 1.0)


# --------------------------------------------------
# Shooting Analysis
# --------------------------------------------------

func _analyze_shooting(
	round_data: RoundData,
	profile: Dictionary
) -> void:

	var duration_minutes: float = (
		round_data.round_time_seconds / 60.0
	)

	if duration_minutes > 0.0:

		var shots_per_minute: float = (
			round_data.player_shots_fired / duration_minutes
		)

		profile["shooting_frequency"] = clampf(
			shots_per_minute / MAX_SHOTS_PER_MINUTE,
			0.0,
			1.0
		)

	else:
		profile["shooting_frequency"] = 0.0

	profile["shooting_accuracy"] = (
		round_data.get_player_accuracy()
	)


# --------------------------------------------------
# Profile Updates
# --------------------------------------------------

func _update_profile(round_profile: Dictionary) -> void:

	# First completed round initializes the profile.
	if rounds_analyzed == 0:

		behaviour_profile = round_profile.duplicate(true)
		return

	# Update each metric using an exponential moving average.
	for metric in behaviour_profile:

		var old_value: float = behaviour_profile[metric]
		var new_value: float = round_profile[metric]

		behaviour_profile[metric] = (
			old_value
			+ PROFILE_LEARNING_RATE * (new_value - old_value)
		)
