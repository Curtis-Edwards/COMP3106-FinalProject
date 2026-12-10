extends CharacterBody2D
class_name Tank
"""
tank.gd

Responsable for the tanks physics and logic.
"""


signal shot_fired(tank: Tank, strategy: String)
signal successful_hit(tank: Tank, strategy: String)
signal movement_recorded(tank: Tank, distance: float)

@export var move_speed: float = 400.0
@export var missile_scene: PackedScene
@export var missile_spawn_offset: float = 30.0

@onready var tank_body: Sprite2D = $TankSprite/TankBody
@onready var tank_head: Sprite2D = $TankSprite/TankHead
@onready var tank_wreckage: Sprite2D = $TankSprite/TankWreckage

@onready var tank_collision: CollisionShape2D = $TankCollision

@onready var tank_missiles: Node2D = $TankMissiles
@onready var missile_timer: Timer = $MissileTimer
@onready var missile_reload_bar: ProgressBar = $MissileReloadBar


enum TankState {
	ACTIVE,
	INACTIVE,
	DESTROYED
}

var cur_tank_state: TankState = TankState.INACTIVE

func _ready() -> void:
	missile_reload_bar.min_value = 0
	missile_reload_bar.max_value = 100
	missile_reload_bar.value = 0

#region Basic Tank Functions

func _physics_process(_delta: float) -> void:
	var inputs: Array = get_tank_inputs()

	var movement_input: Vector2 = inputs[0]
	var angle_input: Vector2 = inputs[1]
	var fire_missile_input: bool = inputs[2]
	var shot_strategy: String = ""

	if inputs.size() > 3:
		shot_strategy = inputs[3]

	if cur_tank_state != TankState.ACTIVE:
		movement_input = Vector2.ZERO
		fire_missile_input = false

	# Only update aim when a valid target is provided.
	if cur_tank_state != TankState.DESTROYED:
		if angle_input != Vector2.ZERO:
			angle_tank(angle_input)

	move_tank(movement_input)

	if fire_missile_input and missile_timer.is_stopped():
		spawn_missile(shot_strategy)

	# Update reload bar.
	if cur_tank_state == TankState.ACTIVE:
		if missile_timer.is_stopped():
			missile_reload_bar.value = 100
		else:
			missile_reload_bar.value = (
				1.0 - missile_timer.time_left / missile_timer.wait_time
			) * 100.0

	var previous_position := global_position

	move_and_slide()

	if cur_tank_state == TankState.ACTIVE:
		var distance := previous_position.distance_to(global_position)

		if distance > 0.0:
			movement_recorded.emit(self, distance)


# Override in PlayerTank and EnemyTank.
# Returns [movement_input, aim_target, fire_missile_input].
func get_tank_inputs() -> Array:
	return [
		Vector2.ZERO,
		Vector2.ZERO,
		false
	]


func move_tank(input_vector: Vector2) -> void:
	if input_vector.length_squared() > 1.0:
		input_vector = input_vector.normalized()

	velocity = move_speed * input_vector


func angle_tank(target_position: Vector2) -> void:
	tank_head.look_at(target_position)


func spawn_missile(strategy: String = "") -> void:
	if missile_scene == null:
		push_warning("Tank has no missile scene assigned.")
		return

	var missile: Missile = missile_scene.instantiate()
	missile.firing_tank = self
	missile.firing_strategy = strategy

	tank_missiles.add_child(missile)

	var missile_direction: Vector2 = Vector2.RIGHT.rotated(
		tank_head.global_rotation
	)

	var spawn_position: Vector2 = (
		tank_head.global_position
		+ missile_direction * missile_spawn_offset
	)

	missile.set_init_properties(
		spawn_position,
		tank_head.global_rotation
	)

	missile_timer.start()
	shot_fired.emit(self, strategy)

#endregion

#region Utility

func destroy_tank() -> void:
	if cur_tank_state == TankState.DESTROYED:
		return

	cur_tank_state = TankState.DESTROYED

	velocity = Vector2.ZERO
	missile_timer.stop()

	tank_wreckage.show()
	tank_body.hide()
	tank_head.hide()
	missile_reload_bar.hide()

	tank_collision.set_deferred("disabled", true)

	GameManager.game_world.end_round(self)

func setup_tank(pos: Vector2) -> void:
	cur_tank_state = TankState.INACTIVE
	position = pos
	missile_reload_bar.value = 0
	
	tank_wreckage.hide()
	tank_body.show()
	tank_head.show()
	missile_reload_bar.show()

	tank_collision.set_deferred("disabled", false)

func start_tank() -> void:
	cur_tank_state = TankState.ACTIVE
	missile_timer.start()

func destroy_all_missiles() -> void:
	for i in range(tank_missiles.get_child_count() - 1, -1, -1):
		tank_missiles.get_child(i).queue_free()


func register_successful_hit(strategy: String = "") -> void:
	successful_hit.emit(self, strategy)

#endregion



func get_tank_data() -> Dictionary:
	return {
		"position": global_position,
		"velocity": velocity,
		"missiles": get_missiles_data()
	}


func get_missiles_data() -> Array:
	var data: Array = []

	for missile: Missile in tank_missiles.get_children():
		data.append(missile.get_missile_data())

	return data
