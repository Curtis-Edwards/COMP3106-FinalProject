extends Node
class_name MainScene
"""
main_scene.gd

Responsable for some small utility stuff.
"""

@export var points_to_win: int = 10

func _ready() -> void:
	GameManager.main_scene = self
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()
