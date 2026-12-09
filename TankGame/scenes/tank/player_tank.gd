extends Tank
class_name PlayerTank


func get_tank_inputs() -> Array:
	return [
		Input.get_vector("move_left", "move_right", "move_up", "move_down"),
		get_global_mouse_position(),
		Input.is_action_pressed("fire_missile")
	]
