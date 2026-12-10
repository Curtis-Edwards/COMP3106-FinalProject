extends CharacterBody2D
class_name Missile
"""
missile.gd

Responsable for the missile projectile's physics and logic.
"""

const MAX_BOUNCE: int = 6

@export var speed: float = 600.0

@onready var missile_sprite: Sprite2D = $MissileSprite
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D

var bounces_left: int = 0
var firing_tank: Tank
var firing_strategy: String = ""

func set_init_properties(pos: Vector2, angle: float) -> void:
	global_position = pos
	global_rotation = angle
	bounces_left = MAX_BOUNCE

	# Initialize velocity after setting the rotation.
	velocity = Vector2.RIGHT.rotated(global_rotation) * speed


func _physics_process(delta: float) -> void:
	missile_sprite.rotation = -rotation
	collision_shape_2d.rotation = -rotation
	
	var collision: KinematicCollision2D = move_and_collide(velocity * delta)

	if collision:
		handle_collision(collision)


func handle_collision(collision: KinematicCollision2D) -> void:
	var collider: Object = collision.get_collider()

	# Handle tank collisions.
	if collider is Tank:
		if not GameManager.game_world.round_stop_watch.is_running:
			return # Prevent simultaneous hits from both tanks
		
		if firing_tank != null and collider != firing_tank:
			firing_tank.register_successful_hit(firing_strategy)

		collider.destroy_tank()
		return

	# Handle wall collisions.
	if bounces_left > 0:
		velocity = velocity.bounce(collision.get_normal())
		bounces_left -= 1

		# Prevent immediately colliding with the same surface.
		global_position += collision.get_normal() * 0.5
	else:
		queue_free()


func get_missile_data() -> Dictionary:
	return {
		"position": global_position,
		"velocity": velocity,
		"bounces_left": bounces_left
	}
