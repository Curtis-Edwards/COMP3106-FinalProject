extends RefCounted
class_name Pathfinder
"""
path_finder.gd

Uses an A* algorithm to navigate the enviroment.
"""


const STRAIGHT_COST: int = 10
const DIAGONAL_COST: int = 14

# All eight possible movement directions.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.RIGHT,
	Vector2i(-1, -1),
	Vector2i(1, -1),
	Vector2i(-1, 1),
	Vector2i(1, 1)
]

var stage_grid: StageGrid


func _init(grid: StageGrid) -> void:
	stage_grid = grid


# Calculates a path between two world positions.
# Returns an array of world-space waypoint positions.
# Returns an empty array if no path exists.
func find_path(
	start_position: Vector2,
	target_position: Vector2
) -> Array[Vector2]:

	var start_cell := stage_grid.world_to_cell(start_position)
	var target_cell := stage_grid.world_to_cell(target_position)

	var result: Array[Vector2] = []

	# Both endpoints must be valid tank positions.
	if not stage_grid.is_tank_cell_passable(start_cell):
		return result

	if not stage_grid.is_tank_cell_passable(target_cell):
		return result

	# No movement is necessary.
	if start_cell == target_cell:
		return result

	var open_set: Array[Vector2i] = [start_cell]
	var closed_set: Dictionary = {}

	var came_from: Dictionary = {}

	var g_score: Dictionary = {
		start_cell: 0
	}

	var f_score: Dictionary = {
		start_cell: _heuristic(start_cell, target_cell)
	}

	# Main A* loop.
	while not open_set.is_empty():

		var current := _get_lowest_f_score(open_set, f_score)

		if current == target_cell:
			return _reconstruct_path(
				came_from,
				current,
				start_cell
			)

		open_set.erase(current)
		closed_set[current] = true

		for direction in DIRECTIONS:

			var neighbor := current + direction

			# Skip blocked or previously visited cells.
			if not stage_grid.is_tank_cell_passable(neighbor):
				continue

			if closed_set.has(neighbor):
				continue

			# Prevent diagonal corner cutting.
			if _is_diagonal(direction):
				if not _can_move_diagonally(current, direction):
					continue

			# Calculate movement cost.
			var movement_cost := (
				DIAGONAL_COST if _is_diagonal(direction)
				else STRAIGHT_COST
			)

			var tentative_g_score: int = (
				g_score[current] + movement_cost
			)

			# Ignore this route if a better one already exists.
			if (
				g_score.has(neighbor)
				and tentative_g_score >= g_score[neighbor]
			):
				continue

			# Record the improved route.
			came_from[neighbor] = current
			g_score[neighbor] = tentative_g_score

			f_score[neighbor] = (
				tentative_g_score
				+ _heuristic(neighbor, target_cell)
			)

			if not open_set.has(neighbor):
				open_set.append(neighbor)

	# No route was found.
	return result


# Returns the cell with the lowest estimated total cost.
func _get_lowest_f_score(
	open_set: Array[Vector2i],
	f_score: Dictionary
) -> Vector2i:

	var best_cell := open_set[0]

	for cell in open_set:
		if f_score[cell] < f_score[best_cell]:
			best_cell = cell

	return best_cell


# Calculates the octile distance between two cells.
func _heuristic(a: Vector2i, b: Vector2i) -> int:

	var dx: int = absi(a.x - b.x)
	var dy: int = absi(a.y - b.y)

	var diagonal_steps: int = mini(dx, dy)
	var straight_steps: int = maxi(dx, dy) - diagonal_steps

	return (
		diagonal_steps * DIAGONAL_COST
		+ straight_steps * STRAIGHT_COST
	)


# Checks whether a direction is diagonal.
func _is_diagonal(direction: Vector2i) -> bool:
	return direction.x != 0 and direction.y != 0


# Ensures both adjacent cardinal cells are passable.
func _can_move_diagonally(
	current: Vector2i,
	direction: Vector2i
) -> bool:

	var horizontal := current + Vector2i(direction.x, 0)
	var vertical := current + Vector2i(0, direction.y)

	return (
		stage_grid.is_tank_cell_passable(horizontal)
		and stage_grid.is_tank_cell_passable(vertical)
	)


# Reconstructs the path by following parent cells backwards.
func _reconstruct_path(
	came_from: Dictionary,
	current: Vector2i,
	start: Vector2i
) -> Array[Vector2]:

	var reversed_cells: Array[Vector2i] = []
	var path: Array[Vector2] = []

	reversed_cells.append(current)

	while current != start:
		current = came_from[current]
		reversed_cells.append(current)

	reversed_cells.reverse()

	# Skip the starting cell; the tank is already there.
	for i in range(1, reversed_cells.size()):
		path.append(
			stage_grid.cell_to_world(reversed_cells[i])
		)

	return path
