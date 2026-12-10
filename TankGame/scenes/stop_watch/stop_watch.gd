extends Node
class_name StopWatch
"""
stop_watch.gd

Responsable for counting round duration.
"""

var elapsed_time := 0.0
var is_running := false

func _process(delta: float) -> void:
	if is_running:
		elapsed_time += delta

func start() -> void:
	is_running = true

func stop() -> void:
	is_running = false

func reset() -> void:
	is_running = false
	elapsed_time = 0.0

func get_seconds() -> int:
	return int(fmod(elapsed_time, 60.0))
#
#func get_formatted_time() -> String:
	#var minutes := int(elapsed_time / 60.0)
	#var seconds := int(fmod(elapsed_time, 60.0))
	#var milliseconds := int(fmod(elapsed_time * 100.0, 100.0))
	#return "%02d:%02d.%02d" % [minutes, seconds, milliseconds]
