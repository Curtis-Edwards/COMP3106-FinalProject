extends RefCounted
class_name MovementController



# --------------------------------------------------
# Movement Parameters
# --------------------------------------------------
#region New Code Region

const TANK_SPEED: float = 400.0
const TANK_SIZE: float = 74.0

const MISSILE_DEFAULT_SPEED: float = 600.0
const MISSILE_SIZE: float = 44.0
const MISSILE_MAX_BOUNCES: int = 6

const TILE_SIZE: float = 120.0

const PREDICTION_HORIZON: float = 1.0
const SIMULATION_STEP: float = 0.1

const CANDIDATE_COUNT: int = 16

# Conservative collision distances. The missile radius uses
# the square's half-diagonal to account for every rotation.
const TANK_COLLISION_RADIUS: float = 52.4
const MISSILE_COLLISION_RADIUS: float = 31.2

const MISSILE_COLLISION_DISTANCE: float = (
	TANK_COLLISION_RADIUS + MISSILE_COLLISION_RADIUS
)

const MISSILE_DANGER_DISTANCE: float = 220.0

const PREFERRED_DEFENSIVE_DISTANCE: float = 480.0

# Scoring priorities.
const NAVIGATION_SCORE_WEIGHT: float = 1.5
const POSITIONING_SCORE_WEIGHT: float = 0.8
const UNPREDICTABILITY_SCORE_WEIGHT: float = 0.25

const BASE_MISSILE_SAFETY_WEIGHT: float = 4.0
const EVASION_SAFETY_WEIGHT: float = 5.0
#endregion

# --------------------------------------------------
# Internal State
# --------------------------------------------------
#region New Code Region

var diagnostic_timer: float = 0.0

var random_direction: Vector2 = Vector2.ZERO
var random_direction_timer: float = 0.0

var frame_delta: float = 0.016

#endregion

# --------------------------------------------------
# Initialization / Updating
# --------------------------------------------------
#region New Code Region

func reset() -> void:
	random_direction = Vector2.ZERO
	random_direction_timer = 0.0
	frame_delta = 0.016


func update(delta: float) -> void:
	frame_delta = delta

	random_direction_timer -= delta

	if random_direction_timer <= 0.0:
		var random_angle := randf_range(0.0, TAU)

		random_direction = Vector2.RIGHT.rotated(
			random_angle
		)

		random_direction_timer = randf_range(1.5, 3.0)

#endregion

# --------------------------------------------------
# Main Movement Calculation
# --------------------------------------------------
#region New Code Region

func get_movement_direction(
	enemy_position: Vector2,
	player_position: Vector2,
	predicted_player_position: Vector2,
	navigation_direction: Vector2,
	player_missiles: Array,
	stage_grid: StageGrid,
	weights: Dictionary
) -> Vector2:

	var missile_radius := MISSILE_COLLISION_RADIUS

	var wall_rects: Array[Rect2] = (
		_get_wall_rects(stage_grid, missile_radius)
	)

	# Predict all incoming missile trajectories once.
	var missile_predictions: Array = (
		_predict_missile_trajectories(
			player_missiles,
			wall_rects
		)
	)

	var candidates: Array[Vector2] = (
		_generate_candidates(navigation_direction)
	)

	var best_direction := Vector2.ZERO
	var best_score := -INF

	var evasion_weight: float = weights.get(
		"evasion",
		0.0
	)

	var missile_safety_weight: float = (
		BASE_MISSILE_SAFETY_WEIGHT
		+ evasion_weight * EVASION_SAFETY_WEIGHT
	)
	
	@warning_ignore("unused_variable")
	var valid_candidates: int = 0
	@warning_ignore("unused_variable")
	var rejected_candidates: int = 0

	for direction in candidates:

		var evaluation: Dictionary = (
			_evaluate_candidate(
				direction,
				enemy_position,
				player_position,
				predicted_player_position,
				navigation_direction,
				missile_predictions,
				stage_grid,
				weights,
				missile_safety_weight
			)
		)

		if not evaluation["valid"]:
			rejected_candidates += 1
			continue

		valid_candidates += 1

		var score: float = evaluation["score"]

		if score > best_score:
			best_score = score
			best_direction = direction

	return best_direction

#endregion

# --------------------------------------------------
# Candidate Generation
# --------------------------------------------------
#region New Code Region

func _generate_candidates(
	navigation_direction: Vector2
) -> Array[Vector2]:

	var candidates: Array[Vector2] = []

	# Include stationary movement as a valid option.
	candidates.append(Vector2.ZERO)

	# Generate evenly distributed movement directions.
	for i in range(CANDIDATE_COUNT):

		var angle: float = (
			TAU * float(i) / float(CANDIDATE_COUNT)
		)

		candidates.append(
			Vector2.RIGHT.rotated(angle)
		)

	# Include the exact navigation direction.
	# This prevents the AI from unnecessarily losing
	# progress when its path direction falls between candidates.
	if not navigation_direction.is_zero_approx():
		candidates.append(navigation_direction.normalized())

	return candidates


# --------------------------------------------------
# Candidate Evaluation
# --------------------------------------------------

func _evaluate_candidate(
	direction: Vector2,
	enemy_position: Vector2,
	player_position: Vector2,
	predicted_player_position: Vector2,
	navigation_direction: Vector2,
	missile_predictions: Array,
	stage_grid: StageGrid,
	weights: Dictionary,
	missile_safety_weight: float
) -> Dictionary:

	var predicted_positions: Array[Vector2] = []

	var current_position := enemy_position

	var movement_blocked: bool = false

	var step_count: int = int(
		ceil(PREDICTION_HORIZON / SIMULATION_STEP)
	)

	# Predict the tank's movement over the complete horizon.
	for i in range(step_count + 1):

		predicted_positions.append(current_position)

		if i == step_count:
			break

		# Once a future collision is predicted, assume the tank
		# remains at that position for the rest of the simulation.
		if movement_blocked:
			continue

		var next_position := (
			current_position
			+ direction * TANK_SPEED * SIMULATION_STEP
		)

		if not _is_tank_position_passable(
			next_position,
			stage_grid
		):

			# Reject only if the tank cannot safely begin moving.
			if i == 0:
								
				return {
					"valid": false,
					"score": -INF
				}

			movement_blocked = true
			continue

		current_position = next_position

	# ----------------------------------------------
	# Missile Safety
	# ----------------------------------------------

	var missile_safety: float = (
		_calculate_missile_safety(
			predicted_positions,
			missile_predictions
		)
	)

	# ----------------------------------------------
	# Navigation
	# ----------------------------------------------

	var navigation_score: float = 0.0

	if not navigation_direction.is_zero_approx():
		navigation_score = direction.dot(
			navigation_direction.normalized()
		)

	# ----------------------------------------------
	# Aggression
	# ----------------------------------------------

	var aggression_score: float = 0.0

	if not direction.is_zero_approx():

		var initial_distance: float = (
			enemy_position.distance_to(player_position)
		)

		var final_distance: float = (
			current_position.distance_to(player_position)
		)

		aggression_score = clampf(
			(initial_distance - final_distance)
			/ (TANK_SPEED * PREDICTION_HORIZON),
			-1.0,
			1.0
		)

	# ----------------------------------------------
	# Defensiveness
	# ----------------------------------------------

	var defensive_score: float = 0.0

	if not direction.is_zero_approx():

		var initial_distance: float = (
			enemy_position.distance_to(player_position)
		)

		var final_distance: float = (
			current_position.distance_to(player_position)
		)

		var initial_error: float = absf(
			initial_distance - PREFERRED_DEFENSIVE_DISTANCE
		)

		var final_error: float = absf(
			final_distance - PREFERRED_DEFENSIVE_DISTANCE
		)

		defensive_score = clampf(
			(initial_error - final_error)
			/ (TANK_SPEED * PREDICTION_HORIZON),
			-1.0,
			1.0
		)

	# ----------------------------------------------
	# Interception
	# ----------------------------------------------

	var interception_score: float = 0.0

	if not direction.is_zero_approx():

		var initial_distance: float = (
			enemy_position.distance_to(predicted_player_position)
		)

		var final_distance: float = (
			current_position.distance_to(predicted_player_position)
		)

		interception_score = clampf(
			(initial_distance - final_distance)
			/ (TANK_SPEED * PREDICTION_HORIZON),
			-1.0,
			1.0
		)

	# ----------------------------------------------
	# Unpredictability
	# ----------------------------------------------

	var unpredictability_score: float = 0.0

	if not direction.is_zero_approx():
		unpredictability_score = direction.dot(
			random_direction
		)

	# ----------------------------------------------
	# Final Score
	# ----------------------------------------------

	var score: float = 0.0

	score += (
		missile_safety
		* missile_safety_weight
	)

	score += (
		navigation_score
		* weights.get("navigation", 1.0)
		* NAVIGATION_SCORE_WEIGHT
	)

	score += (
		aggression_score
		* weights.get("aggression", 0.0)
		* 0.45
	)

	score += (
		defensive_score
		* weights.get("defensiveness", 0.0)
		* 0.55
	)

	score += (
		interception_score
		* weights.get("interception", 0.0)
		* 0.5
	)

	score += (
		unpredictability_score
		* weights.get("unpredictability", 0.0)
		* UNPREDICTABILITY_SCORE_WEIGHT
	)

	# A small preference for moving when otherwise equally safe.
	if direction.is_zero_approx():
		score -= 0.5
	else:
		score += 0.15

		# Slightly favour different directions over time.
		# This is a tie-breaker, not a primary movement strategy.
		if random_direction.is_zero_approx():
			random_direction = Vector2.RIGHT.rotated(
				randf_range(0.0, TAU)
			)

	score += direction.dot(random_direction) * 0.1

	return {
		"valid": true,
		"score": score
	}

#endregion

# --------------------------------------------------
# Missile Safety Evaluation
# --------------------------------------------------
#region New Code Region

func _calculate_missile_safety(
	tank_positions: Array[Vector2],
	missile_predictions: Array
) -> float:

	if missile_predictions.is_empty():
		return 0.0

	var minimum_separation: float = INF

	for missile_prediction in missile_predictions:

		var missile_points: Array = (
			missile_prediction["points"]
		)

		var comparison_count: int = mini(
			tank_positions.size(),
			missile_points.size()
		)

		for i in range(comparison_count):

			var missile_point: Dictionary = missile_points[i]

			if not missile_point["active"]:
				continue

			var separation: float = (
				tank_positions[i].distance_to(
					missile_point["position"]
				)
			)

			minimum_separation = minf(
				minimum_separation,
				separation
			)

	if minimum_separation == INF:
		return 1.0

	# Zero means a predicted collision.
	# One means the missile remains outside the danger range.
	return clampf(
		(
			minimum_separation
			- MISSILE_COLLISION_DISTANCE
		)
		/ (
			MISSILE_DANGER_DISTANCE
			- MISSILE_COLLISION_DISTANCE
		),
		0.0,
		1.0
	)


# --------------------------------------------------
# Missile Prediction
# --------------------------------------------------

func _predict_missile_trajectories(
	player_missiles: Array,
	wall_rects: Array[Rect2]
) -> Array:

	var predictions: Array = []

	for missile_entry in player_missiles:

		var missile_data: Dictionary = {}

		if missile_entry is Missile:
			missile_data = missile_entry.get_missile_data()

		elif missile_entry is Dictionary:
			missile_data = missile_entry

		else:
			continue

		if (
			not missile_data.has("position")
			or not missile_data.has("velocity")
		):
			continue

		var position: Vector2 = missile_data["position"]
		var velocity: Vector2 = missile_data["velocity"]

		if velocity.length_squared() <= 0.001:
			continue

		var bounces_left: int = missile_data.get(
			"bounces_left",
			MISSILE_MAX_BOUNCES
		)

		var points: Array = []

		var alive: bool = true

		var step_count: int = int(
			ceil(PREDICTION_HORIZON / SIMULATION_STEP)
		)

		for i in range(step_count + 1):

			points.append({
				"position": position,
				"active": alive
			})

			if i == step_count:
				break

			if not alive:
				continue

			var result: Dictionary = (
				_advance_missile(
					position,
					velocity,
					bounces_left,
					SIMULATION_STEP,
					wall_rects
				)
			)

			position = result["position"]
			velocity = result["velocity"]
			bounces_left = result["bounces_left"]
			alive = result["alive"]

		predictions.append({
			"points": points
		})

	return predictions


# Advances a missile through one simulation step.
# Multiple wall collisions within a step are supported.

func _advance_missile(
	start_position: Vector2,
	start_velocity: Vector2,
	start_bounces: int,
	delta: float,
	wall_rects: Array[Rect2]
) -> Dictionary:

	var position := start_position
	var velocity := start_velocity
	var bounces_left := start_bounces

	var remaining_time := delta
	var alive := true

	for collision_iteration in range(8):

		if remaining_time <= 0.0001:
			break

		var destination := (
			position + velocity * remaining_time
		)

		var nearest_collision: Dictionary = {}

		var nearest_fraction: float = INF

		# Find the nearest wall collision.
		for wall_rect in wall_rects:

			var collision: Dictionary = (
				_segment_rect_intersection(
					position,
					destination,
					wall_rect
				)
			)

			if collision.is_empty():
				continue

			var fraction: float = collision["fraction"]

			if fraction < nearest_fraction:
				nearest_fraction = fraction
				nearest_collision = collision

		# No collision: move for the rest of the timestep.
		if nearest_collision.is_empty():
			position = destination
			remaining_time = 0.0
			break

		# The missile has hit a wall.
		if bounces_left <= 0:
			alive = false
			break

		position = position.lerp(
			destination,
			nearest_fraction
		)

		var normal: Vector2 = nearest_collision["normal"]

		velocity = velocity.bounce(normal)
		bounces_left -= 1

		# Match the actual missile's collision separation.
		position += normal * 0.5

		remaining_time *= (
			1.0 - nearest_fraction
		)

	return {
		"position": position,
		"velocity": velocity,
		"bounces_left": bounces_left,
		"alive": alive
	}


# --------------------------------------------------
# Wall Collision Geometry
# --------------------------------------------------

func _get_wall_rects(
	stage_grid: StageGrid,
	expansion: float
) -> Array[Rect2]:

	var wall_rects: Array[Rect2] = []

	for cell in stage_grid.get_all_cells():

		if (
			stage_grid.get_tile_type(cell)
			!= StageGrid.TileType.WALL
		):
			continue

		var center: Vector2 = stage_grid.cell_to_world(cell)

		var half_size: float = TILE_SIZE * 0.5

		var rect := Rect2(
			center - Vector2.ONE * half_size,
			Vector2.ONE * TILE_SIZE
		)

		# Expand the wall to account for the missile's
		# collision footprint.
		rect = rect.grow(expansion)

		wall_rects.append(rect)

	return wall_rects


# Returns the first intersection between a line segment
# and an axis-aligned rectangle.

func _segment_rect_intersection(
	start: Vector2,
	end: Vector2,
	rect: Rect2
) -> Dictionary:

	var direction := end - start

	var t_min: float = 0.0
	var t_max: float = 1.0

	var collision_normal := Vector2.ZERO

	# X-axis slab.
	if absf(direction.x) < 0.00001:

		if (
			start.x < rect.position.x
			or start.x > rect.end.x
		):
			return {}

	else:

		var tx1: float = (
			rect.position.x - start.x
		) / direction.x

		var tx2: float = (
			rect.end.x - start.x
		) / direction.x

		var x_normal := Vector2.LEFT

		if tx1 > tx2:
			var temporary := tx1
			tx1 = tx2
			tx2 = temporary
			x_normal = Vector2.RIGHT

		if tx1 > t_min:
			t_min = tx1
			collision_normal = x_normal

		t_max = minf(t_max, tx2)

	# Y-axis slab.
	if absf(direction.y) < 0.00001:

		if (
			start.y < rect.position.y
			or start.y > rect.end.y
		):
			return {}

	else:

		var ty1: float = (
			rect.position.y - start.y
		) / direction.y

		var ty2: float = (
			rect.end.y - start.y
		) / direction.y

		var y_normal := Vector2.UP

		if ty1 > ty2:
			var temporary := ty1
			ty1 = ty2
			ty2 = temporary
			y_normal = Vector2.DOWN

		if ty1 > t_min:
			t_min = ty1
			collision_normal = y_normal

		t_max = minf(t_max, ty2)

	if t_min > t_max:
		return {}

	if t_min < 0.0 or t_min > 1.0:
		return {}

	if collision_normal.is_zero_approx():
		return {}

	return {
		"fraction": t_min,
		"normal": collision_normal
	}

#endregion

# --------------------------------------------------
# Tank Collision / Passability
# --------------------------------------------------
#region New Code Region

func _is_tank_position_passable(
	position: Vector2,
	stage_grid: StageGrid
) -> bool:

	var half_size: float = TANK_SIZE * 0.5

	var offsets: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(-half_size, -half_size),
		Vector2(half_size, -half_size),
		Vector2(-half_size, half_size),
		Vector2(half_size, half_size)
	]

	for offset in offsets:

		var cell: Vector2i = stage_grid.world_to_cell(
			position + offset
		)

		if not stage_grid.is_tank_cell_passable(cell):
			return false

	return true
#endregion
