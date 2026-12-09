extends Hitbox

@export var speed: float = 250.0

func _physics_process(delta: float) -> void:
	global_position += Vector2.RIGHT.rotated(global_rotation) * speed * delta

func _on_area_entered(area: Area2D) -> void:
	if area is Hurtbox:
		super(area)
		queue_free()
