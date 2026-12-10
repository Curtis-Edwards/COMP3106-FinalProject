extends RefCounted
class_name MarkovMovementModel
"""
markov_movement_model.gd

Records player movement patterns for future predictions.
"""

const MOVEMENT_STATES: Array[String] = [
	"RIGHT",
	"DOWN_RIGHT",
	"DOWN",
	"DOWN_LEFT",
	"LEFT",
	"UP_LEFT",
	"UP",
	"UP_RIGHT",
	"STATIONARY"
]

const SMOOTHING: float = 1.0


# Counts of observed transitions between movement states.
var transition_counts: Dictionary = {}

# Total transitions observed from each state.
var state_counts: Dictionary = {}


func _init() -> void:
	initialize_model()


# Initialize all possible transitions to zero.
func initialize_model() -> void:
	for state in MOVEMENT_STATES:
		transition_counts[state] = {}
		state_counts[state] = 0

		for next_state in MOVEMENT_STATES:
			transition_counts[state][next_state] = 0


# Learn from a completed round's movement samples.
func train_from_samples(samples: Array[Dictionary]) -> void:

	if samples.size() < 2:
		return

	for i in range(samples.size() - 1):

		var current_state: String = samples[i]["state"]
		var next_state: String = samples[i + 1]["state"]

		if (
			not transition_counts.has(current_state)
			or not transition_counts.has(next_state)
		):
			continue

		transition_counts[current_state][next_state] += 1
		state_counts[current_state] += 1


# Calculate the probability of each possible next state.
func get_transition_probabilities(current_state: String) -> Dictionary:

	var probabilities: Dictionary = {}

	if not transition_counts.has(current_state):
		return probabilities

	var total_transitions: int = state_counts[current_state]

	var denominator: float = (
		total_transitions
		+ SMOOTHING * MOVEMENT_STATES.size()
	)

	for next_state in MOVEMENT_STATES:

		var count: int = transition_counts[current_state][next_state]

		probabilities[next_state] = (
			count + SMOOTHING
		) / denominator

	return probabilities


# Predict the most likely next movement state.
func predict_next_state(current_state: String) -> String:

	var probabilities := get_transition_probabilities(current_state)

	if probabilities.is_empty():
		return "STATIONARY"

	var best_state: String = "STATIONARY"
	var best_probability: float = -1.0

	for state in MOVEMENT_STATES:

		var probability: float = probabilities[state]

		if probability > best_probability:
			best_probability = probability
			best_state = state

	return best_state


# Return the direction vector associated with a movement state.
func get_direction_vector(state: String) -> Vector2:

	match state:
		"RIGHT":
			return Vector2.RIGHT
		"DOWN_RIGHT":
			return Vector2(1, 1).normalized()
		"DOWN":
			return Vector2.DOWN
		"DOWN_LEFT":
			return Vector2(-1, 1).normalized()
		"LEFT":
			return Vector2.LEFT
		"UP_LEFT":
			return Vector2(-1, -1).normalized()
		"UP":
			return Vector2.UP
		"UP_RIGHT":
			return Vector2(1, -1).normalized()
		_:
			return Vector2.ZERO


# Predict the direction of the player's next movement.
func predict_next_direction(current_state: String) -> Vector2:

	var next_state := predict_next_state(current_state)

	return get_direction_vector(next_state)



# Predict the probability distribution after multiple transitions.
func predict_future_distribution(current_state: String, steps: int) -> Dictionary:

	if not transition_counts.has(current_state):
		return {}

	# Initially, the player is certainly in their current state.
	var distribution: Dictionary = {}

	for state in MOVEMENT_STATES:
		distribution[state] = 0.0

	distribution[current_state] = 1.0

	# Propagate the probability distribution through the model.
	for step in range(steps):

		var next_distribution: Dictionary = {}

		for state in MOVEMENT_STATES:
			next_distribution[state] = 0.0

		for state in MOVEMENT_STATES:

			var current_probability: float = distribution[state]

			if current_probability == 0.0:
				continue

			var transitions := get_transition_probabilities(state)

			for next_state in MOVEMENT_STATES:

				var transition_probability: float = transitions[next_state]

				next_distribution[next_state] += (
					current_probability * transition_probability
				)

		distribution = next_distribution

	return distribution


# Predict the most likely state after multiple transitions.
func predict_future_state(current_state: String, steps: int) -> String:

	var probabilities := predict_future_distribution(
		current_state,
		steps
	)

	if probabilities.is_empty():
		return "STATIONARY"

	var best_state: String = "STATIONARY"
	var best_probability: float = -1.0

	for state in MOVEMENT_STATES:

		var probability: float = probabilities[state]

		if probability > best_probability:
			best_probability = probability
			best_state = state

	return best_state


# Calculate the expected movement direction after multiple transitions.
func predict_future_direction(current_state: String, steps: int) -> Vector2:

	var probabilities := predict_future_distribution(
		current_state,
		steps
	)

	if probabilities.is_empty():
		return Vector2.ZERO

	var expected_direction: Vector2 = Vector2.ZERO

	for state in MOVEMENT_STATES:

		var probability: float = probabilities[state]

		expected_direction += (
			get_direction_vector(state) * probability
		)

	return expected_direction


# Predict the player's expected displacement over multiple steps.
func predict_expected_displacement(
	current_state: String,
	steps: int,
	movement_speed: float,
	sample_interval: float
) -> Vector2:

	if not transition_counts.has(current_state):
		return Vector2.ZERO

	var distribution: Dictionary = {}

	for state in MOVEMENT_STATES:
		distribution[state] = 0.0

	distribution[current_state] = 1.0

	var expected_displacement: Vector2 = Vector2.ZERO

	for step in range(steps):

		var next_distribution: Dictionary = {}

		for state in MOVEMENT_STATES:
			next_distribution[state] = 0.0

		for state in MOVEMENT_STATES:

			var current_probability: float = distribution[state]

			if current_probability == 0.0:
				continue

			var transitions := get_transition_probabilities(state)

			for next_state in MOVEMENT_STATES:

				next_distribution[next_state] += (
					current_probability
					* transitions[next_state]
				)

		distribution = next_distribution

		# Calculate the expected direction for this step.
		var expected_direction: Vector2 = Vector2.ZERO

		for state in MOVEMENT_STATES:

			expected_direction += (
				get_direction_vector(state)
				* distribution[state]
			)

		# Accumulate expected movement.
		expected_displacement += (
			expected_direction
			* movement_speed
			* sample_interval
		)

	return expected_displacement

# Calculate how concentrated the predicted movement distribution is.
func get_prediction_confidence(current_state: String, steps: int) -> float:

	var probabilities := predict_future_distribution(
		current_state,
		steps
	)

	if probabilities.is_empty():
		return 0.0

	var entropy: float = 0.0

	for probability in probabilities.values():

		if probability > 0.0:
			entropy -= probability * log(probability)

	var max_entropy: float = log(float(MOVEMENT_STATES.size()))

	return 1.0 - (entropy / max_entropy)

# Reset all learned transition counts.
func reset_model() -> void:
	initialize_model()
