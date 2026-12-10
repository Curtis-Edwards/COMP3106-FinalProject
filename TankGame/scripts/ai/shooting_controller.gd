extends RefCounted
class_name ShootingController
"""
movement_controller.gd

For how the AI decides to aim and shoot.
"""

# --------------------------------------------------
# Shooting Parameters
# --------------------------------------------------
#region Shooting Parameters

const ZONING_RECALC_INTERVAL: float = 0.25
const ZONING_ANGLE_STEP: float = 10.0
const ZONING_MAX_PATH_DISTANCE: float = 110.0
const ZONING_PREFERRED_CROSSING_ANGLE: float = 65.0
const ZONING_PREFERRED_PATH_PROGRESS: float = 0.7

const STRATEGY_COMMITMENT_TIME: float = 2.0

const AVAILABLE_STRATEGIES: Array[String] = [
	"DIRECT",
	"RICOCHET",
	"ZONING"
]

const DEFAULT_STRATEGY: String = "DIRECT"

const MISSILE_SPEED: float = 600.0
const MISSILE_SIZE: float = 44.0
const MAX_BOUNCES: int = 6

const MAX_SIMULATION_DISTANCE: float = 1800.0
const ANGLE_STEP: float = 2.0

const TANK_COLLISION_SIZE: float = 74.0


const TACTICAL_RECALC_INTERVAL: float = 0.25

const DIRECT_PREFERRED_RANGE: float = 700.0
const DIRECT_MAX_RANGE: float = 1700.0

const RICOCHET_BASE_TACTICAL_SCORE: float = 0.90
const ZONING_BASE_TACTICAL_SCORE: float = 0.80

const MIN_TACTICAL_SCORE: float = 0.05
const TACTICAL_SWITCH_RATIO: float = 0.35
#endregion

# --------------------------------------------------
# Internal State
# --------------------------------------------------
#region Internal State

const RICOCHET_RECALC_INTERVAL: float = 0.25

var ricochet_recalculation_timer: float = 0.0
var cached_ricochet_aim: Variant = null
var ricochet_cache_valid: bool = false

var zoning_recalculation_timer: float = 0.0
var cached_zoning_aim: Variant = null
var zoning_cache_valid: bool = false

var current_strategy: String = ""
var strategy_commitment_timer: float = 0.0


var tactical_recalculation_timer: float = 0.0
var tactical_evaluations: Dictionary = {}
var tactical_cache_valid: bool = false
#endregion

# --------------------------------------------------
# Initialization / Updating
# --------------------------------------------------
#region Initialization / Updating

func reset() -> void:
	tactical_recalculation_timer = 0.0
	tactical_evaluations.clear()
	tactical_cache_valid = false
	
	ricochet_recalculation_timer = 0.0
	cached_ricochet_aim = null
	ricochet_cache_valid = false

	zoning_recalculation_timer = 0.0
	cached_zoning_aim = null
	zoning_cache_valid = false

	current_strategy = ""
	strategy_commitment_timer = 0.0


func update(delta: float) -> void:
	tactical_recalculation_timer -= delta

	if tactical_recalculation_timer <= 0.0:
		tactical_cache_valid = false
	
	ricochet_recalculation_timer -= delta

	if ricochet_recalculation_timer <= 0.0:
		ricochet_cache_valid = false
	
	zoning_recalculation_timer -= delta

	if zoning_recalculation_timer <= 0.0:
		zoning_cache_valid = false
	
	strategy_commitment_timer = maxf(
		strategy_commitment_timer - delta,
		0.0
	)

#endregion

# --------------------------------------------------
# Shooting Decision
# --------------------------------------------------
#region Shooting Decision

func get_shooting_decision(
	enemy_position: Vector2,
	current_player_position: Vector2,
	predicted_player_position: Vector2,
	player_velocity: Vector2,
	shooting_weights: Dictionary,
	stage_grid: StageGrid
) -> Dictionary:

	# Recalculate the tactical evaluations periodically.
	if not tactical_cache_valid:

		tactical_evaluations = _evaluate_all_strategies(
			enemy_position,
			current_player_position,
			predicted_player_position,
			player_velocity,
			stage_grid
		)

		tactical_cache_valid = true
		tactical_recalculation_timer = TACTICAL_RECALC_INTERVAL

	var tactical_scores: Dictionary = (
		tactical_evaluations.get("scores", {})
	)

	# Determine whether the current strategy remains suitable.
	var current_score: float = float(
		tactical_scores.get(current_strategy.to_lower(), 0.0)
	)

	var best_score: float = 0.0

	for score in tactical_scores.values():
		best_score = maxf(best_score, float(score))

	var should_reselect: bool = (
		current_strategy.is_empty()
		or strategy_commitment_timer <= 0.0
		or current_score < MIN_TACTICAL_SCORE
		or (
			best_score > 0.0
			and current_score < best_score * TACTICAL_SWITCH_RATIO
		)
	)

	if should_reselect:
		_select_strategy(
			shooting_weights,
			tactical_scores
		)

	# No viable strategy was found.
	if current_strategy.is_empty():
		return {
			"aim_position": predicted_player_position,
			"should_fire": false,
			"strategy": "NONE"
		}

	# Retrieve the precomputed aiming position.
	var strategy_data: Dictionary = (
		tactical_evaluations.get(
			current_strategy.to_lower(),
			{}
		)
	)

	var aim_position: Vector2 = strategy_data.get(
		"aim_position",
		predicted_player_position
	)

	return {
		"aim_position": aim_position,
		"should_fire": true,
		"strategy": current_strategy
	}

#endregion

# --------------------------------------------------
# Strategy Selection
# --------------------------------------------------
#region Strategy Selection

func _select_strategy(
	weights: Dictionary,
	tactical_scores: Dictionary
) -> void:

	current_strategy = _choose_weighted_strategy(
		weights,
		tactical_scores
	)

	if not current_strategy.is_empty():
		strategy_commitment_timer = STRATEGY_COMMITMENT_TIME


func _choose_weighted_strategy(
	weights: Dictionary,
	tactical_scores: Dictionary
) -> String:

	var combined_weights: Dictionary = {}
	var total_weight: float = 0.0

	for strategy in AVAILABLE_STRATEGIES:

		var key: String = strategy.to_lower()

		var adaptive_weight: float = maxf(
			float(weights.get(key, 0.0)),
			0.0
		)

		var tactical_score: float = maxf(
			float(tactical_scores.get(key, 0.0)),
			0.0
		)

		var final_weight: float = (
			adaptive_weight * tactical_score
		)

		combined_weights[key] = final_weight
		total_weight += final_weight

	# No strategy is currently viable.
	if total_weight <= 0.0:
		return ""

	# Weighted random selection.
	var random_value: float = randf() * total_weight

	for strategy in AVAILABLE_STRATEGIES:

		var key: String = strategy.to_lower()

		random_value -= float(
			combined_weights.get(key, 0.0)
		)

		if random_value <= 0.0:
			return strategy

	return ""
#endregion

# --------------------------------------------------
# Direct Shooting
# --------------------------------------------------

func _calculate_direct_aim(
	predicted_player_position: Vector2
) -> Vector2:

	return predicted_player_position


# --------------------------------------------------
# Ricochet Shooting
# --------------------------------------------------

func _calculate_ricochet_aim(
	enemy_position: Vector2,
	predicted_player_position: Vector2,
	stage_grid: StageGrid
) -> Variant:

	var best_direction: Vector2 = Vector2.ZERO
	var best_score: float = INF

	# The missile and tank collision shapes are both square.
	# Expand the target area to account for both shapes.
	var target_half_size: float = (
		TANK_COLLISION_SIZE + MISSILE_SIZE
	) * 0.5

	var target_rect := Rect2(
		predicted_player_position - Vector2.ONE * target_half_size,
		Vector2.ONE * target_half_size * 2.0
	)

	# Test candidate directions around the full circle.
	#var angle_step_radians: float = deg_to_rad(ANGLE_STEP)

	for angle_degrees in range(0, 360, int(ANGLE_STEP)):

		var angle: float = deg_to_rad(float(angle_degrees))

		var direction := Vector2.RIGHT.rotated(angle)

		# Account for the missile spawn offset.
		var missile_position: Vector2 = (
			enemy_position + direction * 30.0
		)

		var result: Dictionary = _simulate_trajectory(
			missile_position,
			direction,
			target_rect,
			stage_grid
		)

		if not result.get("hit_target", false):
			continue

		var bounce_count: int = result["bounces"]
		var travel_distance: float = result["distance"]

		# Ricochet must involve at least one wall bounce.
		if bounce_count < 1:
			continue

		# Prefer fewer bounces and shorter trajectories.
		var score: float = (
			bounce_count * 100.0
			+ travel_distance * 0.01
		)

		if score < best_score:
			best_score = score
			best_direction = direction

	if best_direction == Vector2.ZERO:
		return null

	# Convert the selected firing direction into an aim position.
	return enemy_position + best_direction * 1000.0


# --------------------------------------------------
# Zoning Shooting
# --------------------------------------------------

func _calculate_zoning_aim(
	enemy_position: Vector2,
	current_player_position: Vector2,
	predicted_player_position: Vector2,
	player_velocity: Vector2,
	stage_grid: StageGrid
) -> Variant:

	# Estimate the player's likely movement direction.
	var movement_displacement: Vector2 = (
		predicted_player_position - current_player_position
	)

	var movement_direction: Vector2

	if movement_displacement.length() > 20.0:
		movement_direction = movement_displacement.normalized()

	elif player_velocity.length() > 20.0:
		movement_direction = player_velocity.normalized()

	else:
		# No meaningful movement to predict.
		return null

	# Define the likely movement corridor.
	var path_start: Vector2 = current_player_position
	var path_end: Vector2 = predicted_player_position

	# If the predicted displacement is very small, extend the
	# corridor in the direction of the player's current velocity.
	if path_start.distance_to(path_end) < 30.0:
		path_end = (
			current_player_position
			+ movement_direction * 240.0
		)

	# Account for the missile's spawn offset.
	var missile_origin: Vector2 = (
		enemy_position + Vector2.RIGHT * 30.0
	)

	var best_direction: Vector2 = Vector2.ZERO
	var best_score: float = INF

	# Test possible firing directions around the full circle.
	for angle_degrees in range(
		0,
		360,
		int(ZONING_ANGLE_STEP)
	):

		var angle: float = deg_to_rad(float(angle_degrees))

		var direction: Vector2 = Vector2.RIGHT.rotated(angle)

		var best_crossing_score: float = INF
		@warning_ignore("unused_variable")
		var best_crossing_distance: float = INF

		# Find where this firing direction comes closest to
		# the player's likely movement corridor.
		for sample_index in range(0, 9):
		
			var progress: float = float(sample_index) / 8.0
			
			var path_point: Vector2 = path_start.lerp(
				path_end,
				progress
			)
			
			var to_path_point: Vector2 = (
				path_point - missile_origin
			)
			
			var along_distance: float = to_path_point.dot(
				direction
			)

			# Ignore points behind the missile or beyond its
			# simulation range.
			if (
				along_distance <= 0.0
				or along_distance > MAX_SIMULATION_DISTANCE
			):
				continue

			@warning_ignore("confusable_local_declaration")
			var closest_point: Vector2 = (
				missile_origin + direction * along_distance
			)

			@warning_ignore("confusable_local_declaration")
			var miss_distance: float = closest_point.distance_to(
				path_point
			)

			# Prefer firing lanes that cross the movement path
			# around 70% of the way toward the predicted position.
			var progress_penalty: float = absf(
				progress - ZONING_PREFERRED_PATH_PROGRESS
			) * 100.0

			var crossing_score: float = (
				miss_distance * 2.0
				+ progress_penalty
			)

			if crossing_score < best_crossing_score:
				best_crossing_score = crossing_score
				best_crossing_distance = along_distance

		# Reject directions that do not come sufficiently close
		# to the player's predicted movement corridor.
		if (
			best_crossing_score == INF
			or best_crossing_score > (
				ZONING_MAX_PATH_DISTANCE * 2.0
				+ 100.0
			)
		):
			continue

		# Find the actual closest approach for this direction.
		var closest_path_distance: float = INF
		var closest_path_progress: float = 0.0
		var closest_along_distance: float = INF

		for sample_index in range(0, 9):

			var progress: float = float(sample_index) / 8.0

			var path_point: Vector2 = path_start.lerp(
				path_end,
				progress
			)

			var to_path_point: Vector2 = (
				path_point - missile_origin
			)

			var along_distance: float = to_path_point.dot(
				direction
			)

			if (
				along_distance <= 0.0
				or along_distance > MAX_SIMULATION_DISTANCE
			):
				continue

			@warning_ignore("confusable_local_declaration")
			var closest_point: Vector2 = (
				missile_origin + direction * along_distance
			)

			@warning_ignore("confusable_local_declaration")
			var miss_distance: float = closest_point.distance_to(
				path_point
			)

			var progress_penalty: float = absf(
				progress - ZONING_PREFERRED_PATH_PROGRESS
			) * 100.0

			var crossing_score: float = (
				miss_distance * 2.0
				+ progress_penalty
			)

			if crossing_score < closest_path_distance:
				closest_path_distance = crossing_score
				closest_path_progress = progress
				closest_along_distance = along_distance

		# Recover the actual geometric miss distance.
		var crossing_point: Vector2 = path_start.lerp(
			path_end,
			closest_path_progress
		)

		var closest_point: Vector2 = (
			missile_origin
			+ direction * closest_along_distance
		)

		var miss_distance: float = closest_point.distance_to(
			crossing_point
		)

		if miss_distance > ZONING_MAX_PATH_DISTANCE:
			continue

		# Prefer lanes that cross the player's movement direction
		# rather than travelling parallel to it.
		var crossing_angle: float = rad_to_deg(
			acos(
				clampf(
					absf(direction.dot(movement_direction)),
					0.0,
					1.0
				)
			)
		)

		var angle_penalty: float = absf(
			crossing_angle - ZONING_PREFERRED_CROSSING_ANGLE
		) * 0.8

		# Do not select a lane if a wall blocks it before it
		# reaches the player's likely movement corridor.
		var wall_collision: Dictionary = _find_nearest_wall(
			missile_origin,
			direction,
			closest_along_distance,
			stage_grid
		)

		if not wall_collision.is_empty():
			if (
				wall_collision["distance"]
				< closest_along_distance
			):
				continue

		# Lower scores represent more useful firing lanes.
		var score: float = (
			miss_distance * 2.0
			+ angle_penalty
			+ closest_along_distance * 0.015
			+ absf(
				closest_path_progress
				- ZONING_PREFERRED_PATH_PROGRESS
			) * 100.0
		)

		if score < best_score:
			best_score = score
			best_direction = direction

	if best_direction == Vector2.ZERO:
		return null

	# Aim far along the selected firing direction.
	return enemy_position + best_direction * 1000.0


# --------------------------------------------------
# Trajectory Simulation
# --------------------------------------------------
#region New Code Region

func _simulate_trajectory(
	start_position: Vector2,
	start_direction: Vector2,
	target_rect: Rect2,
	stage_grid: StageGrid
) -> Dictionary:

	var position: Vector2 = start_position
	var direction: Vector2 = start_direction.normalized()

	var remaining_distance: float = MAX_SIMULATION_DISTANCE
	var travelled_distance: float = 0.0
	var bounces: int = 0

	while remaining_distance > 0.0:

		# Find the nearest wall along the current trajectory.
		var wall_collision: Dictionary = _find_nearest_wall(
			position,
			direction,
			remaining_distance,
			stage_grid
		)

		# Check whether the target is reached before the wall.
		var target_collision: Dictionary = _ray_rect_intersection(
			position,
			direction,
			remaining_distance,
			target_rect
		)

		var wall_distance: float = INF

		if not wall_collision.is_empty():
			wall_distance = wall_collision["distance"]

		if not target_collision.is_empty():

			var target_distance: float = (
				target_collision["distance"]
			)

			if target_distance <= wall_distance:

				return {
					"hit_target": true,
					"bounces": bounces,
					"distance": travelled_distance + target_distance
				}

		# No wall was encountered.
		if wall_collision.is_empty():
			break

		var collision_distance: float = (
			wall_collision["distance"]
		)

		travelled_distance += collision_distance
		remaining_distance -= collision_distance

		# Apply the same reflection behaviour as Missile.
		var collision_normal: Vector2 = (
			wall_collision["normal"]
		)

		position += direction * collision_distance

		direction = direction.bounce(
			collision_normal
		).normalized()

		# Match the small separation offset in Missile.gd.
		position += collision_normal * 0.5

		bounces += 1

		if bounces > MAX_BOUNCES:
			break

	return {
		"hit_target": false,
		"bounces": bounces,
		"distance": travelled_distance
	}

#endregion

# --------------------------------------------------
# Wall Detection
# --------------------------------------------------
#region New Code Region

func _find_nearest_wall(
	origin: Vector2,
	direction: Vector2,
	max_distance: float,
	stage_grid: StageGrid
) -> Dictionary:

	var nearest_collision: Dictionary = {}
	var nearest_distance: float = INF

	var tile_size: Vector2 = Vector2(
		stage_grid.stage_layout.tile_set.tile_size
	)

	# Expand walls by half the missile's collision dimensions.
	var expanded_size: Vector2 = (
		tile_size + Vector2.ONE * MISSILE_SIZE
	)

	for cell in stage_grid.get_all_cells():

		if stage_grid.get_tile_type(cell) != StageGrid.TileType.WALL:
			continue

		var wall_center: Vector2 = stage_grid.cell_to_world(cell)

		var wall_rect := Rect2(
			wall_center - expanded_size * 0.5,
			expanded_size
		)

		var collision: Dictionary = _ray_rect_intersection(
			origin,
			direction,
			max_distance,
			wall_rect
		)

		if collision.is_empty():
			continue

		var distance: float = collision["distance"]

		if distance < nearest_distance:
			nearest_distance = distance
			nearest_collision = collision

	return nearest_collision


# --------------------------------------------------
# Ray / Rectangle Intersection
# --------------------------------------------------

func _ray_rect_intersection(
	origin: Vector2,
	direction: Vector2,
	max_distance: float,
	rect: Rect2
) -> Dictionary:

	var near_x: float = -INF
	var far_x: float = INF

	var near_y: float = -INF
	var far_y: float = INF

	# X-axis intersection.
	if absf(direction.x) < 0.00001:

		if (
			origin.x < rect.position.x
			or origin.x > rect.end.x
		):
			return {}

	else:

		var tx1: float = (
			rect.position.x - origin.x
		) / direction.x

		var tx2: float = (
			rect.end.x - origin.x
		) / direction.x

		near_x = minf(tx1, tx2)
		far_x = maxf(tx1, tx2)

	# Y-axis intersection.
	if absf(direction.y) < 0.00001:

		if (
			origin.y < rect.position.y
			or origin.y > rect.end.y
		):
			return {}

	else:

		var ty1: float = (
			rect.position.y - origin.y
		) / direction.y

		var ty2: float = (
			rect.end.y - origin.y
		) / direction.y

		near_y = minf(ty1, ty2)
		far_y = maxf(ty1, ty2)

	var near_distance: float = maxf(near_x, near_y)
	var far_distance: float = minf(far_x, far_y)

	if near_distance > far_distance:
		return {}

	if far_distance < 0.0:
		return {}

	if near_distance < 0.0:
		return {}

	if near_distance > max_distance:
		return {}

	# Determine the collision normal.
	var normal: Vector2

	if near_x > near_y:
		normal = Vector2(-signf(direction.x), 0.0)
	else:
		normal = Vector2(0.0, -signf(direction.y))

	return {
		"distance": near_distance,
		"normal": normal
	}

#endregion

# --------------------------------------------------
# Tactical Evaluation
# --------------------------------------------------
#region New Code Region

func _evaluate_all_strategies(
	enemy_position: Vector2,
	current_player_position: Vector2,
	predicted_player_position: Vector2,
	player_velocity: Vector2,
	stage_grid: StageGrid
) -> Dictionary:

	var evaluations: Dictionary = {}
	var scores: Dictionary = {}

	# ----------------------------------------------
	# DIRECT
	# ----------------------------------------------

	var direct_result: Dictionary = _evaluate_direct_strategy(
		enemy_position,
		predicted_player_position,
		stage_grid
	)

	evaluations["direct"] = direct_result
	scores["direct"] = direct_result["score"]

	# ----------------------------------------------
	# RICOCHET
	# ----------------------------------------------

	var ricochet_aim: Variant = _calculate_ricochet_aim(
		enemy_position,
		predicted_player_position,
		stage_grid
	)

	var ricochet_score: float = 0.0

	if ricochet_aim != null:
		ricochet_score = RICOCHET_BASE_TACTICAL_SCORE

	evaluations["ricochet"] = {
		"aim_position": (
			ricochet_aim
			if ricochet_aim != null
			else predicted_player_position
		),
		"score": ricochet_score
	}

	scores["ricochet"] = ricochet_score

	# ----------------------------------------------
	# ZONING
	# ----------------------------------------------

	var zoning_aim: Variant = _calculate_zoning_aim(
		enemy_position,
		current_player_position,
		predicted_player_position,
		player_velocity,
		stage_grid
	)

	var zoning_score: float = 0.0

	if zoning_aim != null:
		zoning_score = ZONING_BASE_TACTICAL_SCORE

	evaluations["zoning"] = {
		"aim_position": (
			zoning_aim
			if zoning_aim != null
			else predicted_player_position
		),
		"score": zoning_score
	}

	scores["zoning"] = zoning_score

	return {
		"direct": evaluations["direct"],
		"ricochet": evaluations["ricochet"],
		"zoning": evaluations["zoning"],
		"scores": scores
	}


func _evaluate_direct_strategy(
	enemy_position: Vector2,
	predicted_player_position: Vector2,
	stage_grid: StageGrid
) -> Dictionary:

	var distance: float = enemy_position.distance_to(
		predicted_player_position
	)

	var direction: Vector2 = enemy_position.direction_to(
		predicted_player_position
	)

	# Account for the missile's spawn offset.
	var missile_origin: Vector2 = (
		enemy_position + direction * 30.0
	)

	# Expand the target rectangle to account for the
	# missile and tank collision shapes.
	var target_half_size: float = (
		TANK_COLLISION_SIZE + MISSILE_SIZE
	) * 0.5

	var target_rect := Rect2(
		predicted_player_position - Vector2.ONE * target_half_size,
		Vector2.ONE * target_half_size * 2.0
	)

	# Check whether the predicted player position can
	# actually be reached along a direct firing line.
	var target_collision: Dictionary = _ray_rect_intersection(
		missile_origin,
		direction,
		MAX_SIMULATION_DISTANCE,
		target_rect
	)

	if target_collision.is_empty():
		return {
			"aim_position": predicted_player_position,
			"score": 0.0
		}

	var target_distance: float = target_collision["distance"]

	var wall_collision: Dictionary = _find_nearest_wall(
		missile_origin,
		direction,
		target_distance,
		stage_grid
	)

	# A wall blocks the direct shot.
	if not wall_collision.is_empty():
		return {
			"aim_position": predicted_player_position,
			"score": 0.0
		}

	# Calculate how suitable the current distance is.
	var distance_score: float = 1.0

	if distance > DIRECT_PREFERRED_RANGE:

		distance_score = clampf(
			1.0 - (
				distance - DIRECT_PREFERRED_RANGE
			) / (
				DIRECT_MAX_RANGE - DIRECT_PREFERRED_RANGE
			),
			0.0,
			1.0
		)

	return {
		"aim_position": predicted_player_position,
		"score": distance_score
	}
#endregion
