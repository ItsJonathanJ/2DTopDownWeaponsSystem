extends AnimatedSprite2D
class_name Weapons
signal attacking(status: bool)
signal change_weapon_direction(direction: String)
var last_direction = "n";
enum Weapons  {	SWORD, LONGSWORD, BOW }
@export var damage:int = 5
@export var weapon_distance: float = 16.0
@onready var sword_shape: CollisionShape2D = $WeaponHitbox/Sword
@onready var longsword_shape: CollisionShape2D = $WeaponHitbox/Longsword

var weapon_angle = 180;

func _ready() -> void: 
	attacking.connect(_attacking_update)
	change_weapon_direction.connect(_change_direction)
	

func _attacking_update(status: bool) -> void:
	var sword_active := status and animation == &"sword"
	var longsword_active := status and animation == &"longsword"

	sword_shape.set_deferred("disabled", not sword_active)
	longsword_shape.set_deferred("disabled", not longsword_active)
	
func _change_direction(direction: String) -> void:
	var facing_angle: float

	match direction:
		"s":
			facing_angle = 0.0
		"w":
			facing_angle = 90.0
		"n":
			facing_angle = 180.0
		"e":
			facing_angle = 270.0
		_:
			return

	var rotation_offset := 0.0

	match animation:
		&"sword":
			rotation_offset = 90.0
		&"longsword":
			rotation_offset = 130.0
		&"bow":
			rotation_offset = 90.0

	position = Vector2(0.0, weapon_distance).rotated(deg_to_rad(facing_angle))
	rotation_degrees = facing_angle + rotation_offset
	
