extends Tank
class_name EnemyTank
"""
enemy_tank.gd

Responsable for the ai controlled tanks.
"""

# --------------------------------------------------
# Navigation Parameters
# --------------------------------------------------

const TANK_SPEED: float = 400.0

const MIN_DESTINATION_DISTANCE: float = 240.0
const WAYPOINT_REACH_DISTANCE: float = 10.0
const RETRY_DELAY: float = 0.5

var stage_grid: StageGrid
var pathfinder: Pathfinder

var current_path: Array[Vector2] = []

var navigation_initialized: bool = false
var destination_retry_timer: float = 0.0


# --------------------------------------------------
# Player Prediction
# --------------------------------------------------

const PREDICTION_INTERVAL: float = 0.2
const MAX_PREDICTION_TIME: float = 2.0

var movement_model: MarkovMovementModel = MarkovMovementModel.new()

const PREFERRED_DEFENSIVE_DISTANCE: float = 480.0
const EVASION_DANGER_DISTANCE: float = 220.0
const EVASION_PREDICTION_HORIZON: float = 1.0

# --------------------------------------------------
# Adaptive AI
# --------------------------------------------------

var adaptive_decision_maker: AdaptiveDecisionMaker = AdaptiveDecisionMaker.new()
var movement_controller: MovementController = MovementController.new()
var shooting_controller: ShootingController = ShootingController.new()

var current_player_context: String = "BALANCED_PLAYER"

var movement_weights: Dictionary = {}
var shooting_weights: Dictionary = {}


# --------------------------------------------------
# Updating
# --------------------------------------------------

func _process(delta: float) -> void:

	destination_retry_timer = maxf(
		destination_retry_timer - delta,
		0.0
	)

	movement_controller.update(delta)
	shooting_controller.update(delta)


# --------------------------------------------------
# Initialization
# --------------------------------------------------

func start_tank() -> void:

	super.start_tank()

	var stage: Stage = GameManager.game_world.get_cur_stage()

	stage_grid = stage.stage_grid
	pathfinder = Pathfinder.new(stage_grid)

	current_path.clear()
	navigation_initialized = true

	movement_controller.reset()
	shooting_controller.reset()

	initialize_adaptive_decisions()

	choose_new_destination()


func initialize_adaptive_decisions() -> void:

	var game_world: GameWorld = GameManager.game_world

	var profile: Dictionary = (
		game_world.player_behaviour_analyzer.get_behaviour_profile()
	)

	current_player_context = (
		adaptive_decision_maker.get_player_context(profile)
	)

	movement_weights = (
		adaptive_decision_maker.get_movement_weights(profile)
	)

	shooting_weights = (
		adaptive_decision_maker.get_shooting_weights(profile)
	)

# --------------------------------------------------
# Tank Inputs
# --------------------------------------------------

func get_tank_inputs() -> Array:

	if (
		cur_tank_state != Tank.TankState.ACTIVE
		or not navigation_initialized
	):
		return [Vector2.ZERO, Vector2.ZERO, false]

	var player: PlayerTank = GameManager.game_world.player_tank

	# Get the existing A* navigation direction.
	var navigation_direction: Vector2 = get_navigation_input()

	# Predict the player's future position.
	var predicted_position: Vector2 = (
		predict_player_position(player)
	)

	# Retrieve the player's missile data.
	var player_data: Dictionary = player.get_tank_data()

	var player_missiles: Array = player_data.get(
		"missiles",
		[]
	)

	# Combine navigation and adaptive movement influences.
	var movement_input: Vector2 = (
		movement_controller.get_movement_direction(
			global_position,
			player.global_position,
			predicted_position,
			navigation_direction,
			player_missiles,
			stage_grid,
			movement_weights
		)
	)

	var shooting_decision: Dictionary = (
		shooting_controller.get_shooting_decision(
			global_position,
			player.global_position,
			predicted_position,
			player.velocity,
			shooting_weights,
			stage_grid
		)
	)
	
	return [
		movement_input,
		shooting_decision["aim_position"],
		shooting_decision["should_fire"],
		shooting_decision["strategy"]
	]


# --------------------------------------------------
# Navigation
# --------------------------------------------------

func get_navigation_input() -> Vector2:

	# Choose another destination if the current path is finished.
	if current_path.is_empty():
		if destination_retry_timer <= 0.0:
			choose_new_destination()

	if current_path.is_empty():
		return Vector2.ZERO

	# Remove waypoints that have already been reached.
	while (
		not current_path.is_empty()
		and global_position.distance_to(current_path[0])
			<= WAYPOINT_REACH_DISTANCE
	):
		current_path.pop_front()

	if current_path.is_empty():
		return Vector2.ZERO

	# Move toward the next waypoint.
	return global_position.direction_to(current_path[0])


# --------------------------------------------------
# Destination Selection
# --------------------------------------------------

func choose_new_destination() -> void:

	current_path.clear()

	var start_cell := stage_grid.world_to_cell(global_position)

	var candidates: Array[Vector2i] = []

	# Find all suitable destination tiles.
	for cell in stage_grid.get_all_cells():

		if not stage_grid.is_tank_cell_passable(cell):
			continue

		var destination := stage_grid.cell_to_world(cell)

		if global_position.distance_to(destination) < MIN_DESTINATION_DISTANCE:
			continue

		candidates.append(cell)

	# Try destinations in random order.
	candidates.shuffle()

	for candidate in candidates:

		var destination := stage_grid.cell_to_world(candidate)

		var new_path := pathfinder.find_path(
			global_position,
			destination
		)

		if new_path.is_empty():
			continue

		# First move to the center of the starting tile.
		var start_center := stage_grid.cell_to_world(start_cell)

		if global_position.distance_to(start_center) > WAYPOINT_REACH_DISTANCE:
			new_path.insert(0, start_center)

		current_path = new_path
		return

	# No reachable destination was found.
	destination_retry_timer = RETRY_DELAY


# --------------------------------------------------
# Player Position Prediction
# --------------------------------------------------

func predict_player_position(player: PlayerTank) -> Vector2:

	var current_position: Vector2 = player.global_position

	var distance: float = global_position.distance_to(
		current_position
	)

	var missile_speed: float = 600.0

	var travel_time: float = minf(
		distance / missile_speed,
		MAX_PREDICTION_TIME
	)

	var prediction_steps: int = int(ceil(
		travel_time / PREDICTION_INTERVAL
	))

	if prediction_steps <= 0:
		return current_position

	var current_state: String = (
		GameManager.game_world.gameplay_statistics
		.get_movement_state(player.velocity)
	)

	# Check whether the Markov model has training data.
	var has_training_data: bool = false

	for count in movement_model.state_counts.values():
		if count > 0:
			has_training_data = true
			break

	# Fall back to constant-velocity prediction.
	if not has_training_data:
		return current_position + (
			player.velocity * travel_time
		)

	var markov_displacement: Vector2 = (
		movement_model.predict_expected_displacement(
			current_state,
			prediction_steps,
			player.move_speed,
			PREDICTION_INTERVAL
		)
	)

	var velocity_displacement: Vector2 = (
		player.velocity * travel_time
	)

	var confidence: float = (
		movement_model.get_prediction_confidence(
			current_state,
			prediction_steps
		)
	)

	var markov_weight: float = confidence * 0.3

	var predicted_displacement: Vector2 = (
		markov_displacement * markov_weight
		+ velocity_displacement * (1.0 - markov_weight)
	)

	return current_position + predicted_displacement



# --------------------------------------------------
# Movement Learning
# --------------------------------------------------
#region movement learning functions

func learn_movement_behaviours(round_data: RoundData) -> void:

	var samples: Array[Dictionary] = (
		round_data.enemy_movement_samples
	)

	if samples.size() < 2:
		return

	var rewards: Dictionary = {}

	# Evaluate aggression.
	var aggression_reward := calculate_aggression_reward(samples)

	if aggression_reward >= 0.0:
		rewards["AGGRESSION"] = aggression_reward

	# Evaluate defensiveness.
	var defensive_reward := calculate_defensive_reward(samples)

	if defensive_reward >= 0.0:
		rewards["DEFENSIVENESS"] = defensive_reward

	# Evaluate interception.
	var interception_reward := calculate_interception_reward(samples)

	if interception_reward >= 0.0:
		rewards["INTERCEPTION"] = interception_reward

	# Evaluate evasion.
	var evasion_reward := calculate_evasion_reward(samples)

	if evasion_reward >= 0.0:
		rewards["EVASION"] = evasion_reward

	# Evaluate unpredictability.
	var unpredictability_reward := calculate_unpredictability_reward(samples)

	if unpredictability_reward >= 0.0:
		rewards["UNPREDICTABILITY"] = unpredictability_reward

	# Record the available outcomes.
	for behaviour in rewards:

		adaptive_decision_maker.record_movement_outcome(
			current_player_context,
			behaviour,
			rewards[behaviour]
		)


# --------------------------------------------------
# Aggression
# --------------------------------------------------

func calculate_aggression_reward(
	samples: Array[Dictionary]
) -> float:

	var total_reward: float = 0.0
	var observations: int = 0

	for i in range(1, samples.size()):

		var previous: Dictionary = samples[i - 1]
		var current: Dictionary = samples[i]

		var time_difference: float = (
			current["time"] - previous["time"]
		)

		if time_difference <= 0.0:
			continue

		var previous_distance: float = (
			previous["position"].distance_to(
				previous["player_position"]
			)
		)

		var current_distance: float = (
			current["position"].distance_to(
				current["player_position"]
			)
		)

		var distance_closed: float = (
			previous_distance - current_distance
		)

		var maximum_progress: float = (
			TANK_SPEED * time_difference
		)

		var effectiveness: float = clampf(
			distance_closed / maximum_progress,
			-1.0,
			1.0
		)

		total_reward += 0.5 + effectiveness * 0.5
		observations += 1

	if observations == 0:
		return -1.0

	return total_reward / observations


# --------------------------------------------------
# Defensiveness
# --------------------------------------------------

func calculate_defensive_reward(
	samples: Array[Dictionary]
) -> float:

	var total_reward: float = 0.0
	var observations: int = 0

	for i in range(1, samples.size()):

		var previous: Dictionary = samples[i - 1]
		var current: Dictionary = samples[i]

		var time_difference: float = (
			current["time"] - previous["time"]
		)

		if time_difference <= 0.0:
			continue

		var previous_distance: float = (
			previous["position"].distance_to(
				previous["player_position"]
			)
		)

		var current_distance: float = (
			current["position"].distance_to(
				current["player_position"]
			)
		)

		# Measure whether the enemy moved closer to its
		# preferred defensive distance.
		var previous_error: float = absf(
			previous_distance - PREFERRED_DEFENSIVE_DISTANCE
		)

		var current_error: float = absf(
			current_distance - PREFERRED_DEFENSIVE_DISTANCE
		)

		var improvement: float = (
			previous_error - current_error
		)

		var maximum_progress: float = (
			TANK_SPEED * time_difference
		)

		var effectiveness: float = clampf(
			improvement / maximum_progress,
			-1.0,
			1.0
		)

		total_reward += 0.5 + effectiveness * 0.5
		observations += 1

	if observations == 0:
		return -1.0

	return total_reward / observations


# --------------------------------------------------
# Interception
# --------------------------------------------------

func calculate_interception_reward(
	samples: Array[Dictionary]
) -> float:

	var total_reward: float = 0.0
	var observations: int = 0

	for i in range(1, samples.size()):

		var previous: Dictionary = samples[i - 1]
		var current: Dictionary = samples[i]

		var time_difference: float = (
			current["time"] - previous["time"]
		)

		if time_difference <= 0.0:
			continue

		var previous_distance: float = (
			previous["position"].distance_to(
				previous["predicted_player_position"]
			)
		)

		var current_distance: float = (
			current["position"].distance_to(
				current["predicted_player_position"]
			)
		)

		var distance_closed: float = (
			previous_distance - current_distance
		)

		var maximum_progress: float = (
			TANK_SPEED * time_difference
		)

		var effectiveness: float = clampf(
			distance_closed / maximum_progress,
			-1.0,
			1.0
		)

		total_reward += 0.5 + effectiveness * 0.5
		observations += 1

	if observations == 0:
		return -1.0

	return total_reward / observations


# --------------------------------------------------
# Evasion
# --------------------------------------------------

func calculate_evasion_reward(
	samples: Array[Dictionary]
) -> float:

	var total_reward: float = 0.0
	var threat_observations: int = 0

	for sample in samples:

		var enemy_position: Vector2 = sample["position"]
		var enemy_velocity: Vector2 = sample["velocity"]

		var missiles: Array = sample["missiles"]

		for missile in missiles:

			var missile_position: Vector2 = missile["position"]
			var missile_velocity: Vector2 = missile["velocity"]

			var speed_squared: float = (
				missile_velocity.length_squared()
			)

			if speed_squared <= 0.001:
				continue

			# Estimate the missile's closest approach to the
			# enemy over the prediction horizon.
			var relative_position: Vector2 = (
				enemy_position - missile_position
			)

			var closest_time: float = clampf(
				relative_position.dot(missile_velocity)
				/ speed_squared,
				0.0,
				EVASION_PREDICTION_HORIZON
			)

			var closest_position: Vector2 = (
				missile_position
				+ missile_velocity * closest_time
			)

			var closest_distance: float = (
				enemy_position.distance_to(closest_position)
			)

			# Ignore missiles that do not pose a meaningful threat.
			if closest_distance > EVASION_DANGER_DISTANCE:
				continue

			# Reward movement away from the predicted missile path.
			var away_direction: Vector2 = (
				enemy_position - closest_position
			).normalized()

			var effectiveness: float = 0.5

			if enemy_velocity.length_squared() > 1.0:

				var alignment: float = (
					enemy_velocity.normalized().dot(away_direction)
				)

				effectiveness = 0.5 + alignment * 0.5

			total_reward += clampf(effectiveness, 0.0, 1.0)
			threat_observations += 1

	if threat_observations == 0:
		return -1.0

	return total_reward / threat_observations


# --------------------------------------------------
# Unpredictability
# --------------------------------------------------

func calculate_unpredictability_reward(
	samples: Array[Dictionary]
) -> float:

	var direction_counts: Dictionary = {}
	var total_moving_samples: int = 0

	for sample in samples:

		var state: String = sample["state"]

		if state == "STATIONARY":
			continue

		direction_counts[state] = (
			direction_counts.get(state, 0) + 1
		)

		total_moving_samples += 1

	# Require enough movement observations for a meaningful estimate.
	if total_moving_samples < 5:
		return -1.0

	# Calculate normalized movement entropy.
	var entropy: float = 0.0

	for state in direction_counts:

		var probability: float = (
			float(direction_counts[state])
			/ float(total_moving_samples)
		)

		entropy -= probability * log(probability)

	# Maximum entropy occurs when all eight directions are equally likely.
	var maximum_entropy: float = log(8.0)

	return clampf(
		entropy / maximum_entropy,
		0.0,
		1.0
	)
#endregion
