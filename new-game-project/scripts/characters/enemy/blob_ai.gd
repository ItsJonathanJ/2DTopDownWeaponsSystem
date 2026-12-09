extends CharacterBody2D
# 1. State Machine Definitions
enum State { IDLE, PATROL, CHASE, ATTACK }
var current_state: State = State.PATROL
signal health_changed(current_health, max_health)
var is_dead: bool = false
var attack_tween: Tween
var lunge_tween: Tween

var last_direction = "s"

@export_group("Movement")
@export var walk_speed: float = 60.0
@export var chase_speed: float = 110.0

@export_group("Idle and Patrol Timing")
@export var patrol_radius: float = 150.0
@export var attack_range:float = 70.0
@export var attack_timer_length:float = 0.5

@export_group("Misc")
@export var blob_size: float = 2.0

@export_group("Health")
@export var max_health:int = 100
@export var current_health:int = 100
# 2. State Pacing Variables
@onready var target_player: CharacterBody2D = null;

var patrol_target: Vector2 = Vector2.ZERO
var spawn_position: Vector2 = Vector2.ZERO
var attack_timer: Timer;

@onready var nav_agent: NavigationAgent2D = $NavigationAgent2D
@onready var detector: Area2D = $PlayerDetector
@onready var hitbox: Hitbox = $BlobHitbox
@onready var patrol_timer: Timer = $PatrolTimer
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Area2D = $BlobHurtbox
func _ready() -> void:
	spawn_position = global_position
	patrol_target = spawn_position
	
	attack_timer = Timer.new()
	attack_timer.wait_time = attack_timer_length;
	attack_timer.autostart = true;
	attack_timer.one_shot = true;
	add_child(attack_timer)
	
	# Connect detection signals
	detector.body_entered.connect(_on_player_entered)
	detector.body_exited.connect(_on_player_exited)
	patrol_timer.timeout.connect(_on_patrol_timer_timeout)
	hurtbox.damage_recieved.connect(_on_damage_recieved)
	# Turn off attack hitbox by default until in the attack state
	hitbox.get_node("CollisionShape2D").disabled = true
	enter_state(State.IDLE)
	
func _physics_process(delta: float) -> void:
	match current_state:
		State.IDLE:
			process_idle_state(delta)
		State.PATROL:
			process_patrol_state(delta)
		State.CHASE:
			process_chase_state(delta)
		State.ATTACK:
			execute_blob_attack()
	move_and_slide()
	
	
# 3. State Management Transition Logic
func enter_state(new_state: State) -> void:
	current_state = new_state
	print("Blob State: ", State.find_key(new_state))
	# Reset states safely
	if current_state != State.ATTACK:
		hitbox.get_node("CollisionShape2D").set_deferred("disabled", true)
	match current_state:
		State.IDLE:
			velocity = Vector2.ZERO
			patrol_timer.start(randf_range(1.5, 3.0)) # Wait a bit
		State.PATROL:
			generate_new_patrol_point()
		State.CHASE:
			patrol_timer.stop()
		State.ATTACK:
			velocity = Vector2.ZERO
			execute_blob_attack()

# --- BEHAVIOR 1: IDLE ---
func process_idle_state(delta) -> void:
	var squish = 1.0 + (sin(Time.get_ticks_msec() * 0.005) * 0.05)
	sprite.scale = Vector2(1.0 + (1.0 - squish), squish) * blob_size
	
# --- BEHAVIOR 2: PATROL ---
func process_patrol_state(delta) -> void:
	# Procedural bounce movement animation for the blob
	var bounce = 1.0 + (abs(sin(Time.get_ticks_msec() * 0.01)) * 0.15)
	sprite.scale = Vector2(bounce, 2.0 - bounce) * blob_size
	
	if global_position.distance_to(patrol_target) < 15.0:
		enter_state(State.IDLE)
		return
		
	nav_agent.target_position = patrol_target
	if nav_agent.is_navigation_finished():
		enter_state(State.IDLE)
		return
		
	var next_path_pos = nav_agent.target_position
	var dir = global_position.direction_to(next_path_pos)
	update_direction(dir)

	velocity = dir * walk_speed
	# Flip sprite asset based on traveling direction
	if velocity.x != 0:
		sprite.flip_h = velocity.x < 0
func generate_new_patrol_point() -> void:
	# Pick a random point within a localized circle around its home spawn point
	var random_offset = Vector2(randf_range(-1, 1),
	randf_range(-1, 1)).normalized() * randf_range(50.0, patrol_radius)
	patrol_target = spawn_position + random_offset
	
func _on_patrol_timer_timeout() -> void:
	if current_state == State.IDLE:
		enter_state(State.PATROL)
		
# --- BEHAVIOR 3: CHASE ---
func process_chase_state(delta) -> void:
	if not target_player:
		enter_state(State.IDLE)
		return
		
	# Quick, intense bounce scale logic for visual aggression
	var angry_bounce = 1.0 + (abs(sin(Time.get_ticks_msec() * 0.02)) * 0.2)
	sprite.scale = Vector2(angry_bounce, 2.0 - angry_bounce) * blob_size
	
	# Check if we are close enough to bite the player
	var distance_to_player = global_position.distance_to(target_player.global_position)
	if distance_to_player <= attack_range: # Melee threshold
		enter_state(State.ATTACK)
		return
	
	# Standard navigation path tracking toward live player vector coordinates
	nav_agent.target_position = target_player.global_position
	var next_path_pos = nav_agent.target_position
	var dir = global_position.direction_to(next_path_pos).normalized()
	update_direction(dir)
	velocity = dir * chase_speed
	sprite.flip_h = velocity.x < 0
	
# --- BEHAVIOR 4: ATTACK ---
func process_attack_state(delta: float) -> void:
	# Stay locked in place during attack script animations
	velocity = Vector2.ZERO
func execute_blob_attack() -> void:
	if is_dead or (attack_tween != null and attack_tween.is_running()):
		return
	if not target_player:
		enter_state(State.IDLE)
		return
	
	if not attack_timer.is_stopped(): 
		return
	
	# Direction vector towards the player
	var attack_dir = global_position.direction_to(target_player.global_position).normalized()
	update_direction(attack_dir)
	# Juice up the attack visual using a clean, sequence code-tween
	attack_tween = create_tween()
	
	# Wind-up squash (compression backwards)
	attack_tween.tween_property(sprite, "scale", Vector2(1.4,0.6) * blob_size, 0.15)
	
	# Sudden lunge stretch forward towards player and switch Hitbox collision ON
	attack_tween.tween_callback(func():
		hitbox.get_node("CollisionShape2D").set_deferred("disabled", false)
	
		# Briefly slide toward player manually during lunge
		lunge_tween = create_tween()
		lunge_tween.tween_property(self, "global_position",
		global_position + (attack_dir * 60.0), 0.1))
	attack_tween.tween_property(sprite, "scale", Vector2(0.6, 1.4) * blob_size, 0.1)
	
	# Recovery: Turn hitbox OFF and settle scale frame back to normal size
	attack_tween.tween_interval(0.15)
	attack_tween.tween_callback(func():
		hitbox.get_node("CollisionShape2D").set_deferred("disabled", true))
	attack_tween.tween_property(sprite, "scale", Vector2(1.0, 1.0) * blob_size, 0.2)
		
	# Complete attack sequence wrap-up and re-evaluate situational state criteria
	attack_tween.tween_callback(func():	
		if target_player:
			enter_state(State.CHASE)
		else:
			enter_state(State.IDLE))
			
	attack_timer.start()
	


# 4. Sensor Collision Callback Routines
func _on_player_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		target_player = body as CharacterBody2D
		if current_state != State.ATTACK:
			enter_state(State.CHASE)
		
func _on_player_exited(body: Node2D) -> void:
	if body == target_player:
		target_player = null
		if current_state != State.ATTACK:
			enter_state(State.IDLE)
			
func _on_damage_recieved(hitboxx: Hitbox) -> void:
	# Take damage from the enemy
	if is_dead:
		return
	take_damage(hitboxx.damage)

func take_damage(amount: int) -> void:
	if is_dead:
		return

	current_health = clampi(current_health - amount, 0, max_health)
	health_changed.emit(current_health, max_health)

	if current_health == 0:
		die()
		return

	sprite.play("hurt_" + last_direction)
	await sprite.animation_finished

	if not is_dead:
		sprite.play("idle_" + last_direction)
		
func die() -> void:
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO
	patrol_timer.stop()
	attack_timer.stop()

	if attack_tween != null:
		attack_tween.kill()
	if lunge_tween != null:
		lunge_tween.kill()

	hitbox.get_node("CollisionShape2D").set_deferred("disabled", true)

	sprite.play("death_" + last_direction)
	await sprite.animation_finished
	queue_free()
	
func update_direction(dir):
	velocity = Vector2.ZERO
	if dir.y < 0:
		last_direction = "n"
	elif dir.y > 0:
		last_direction = "s"
	elif dir.x < 0:
		last_direction = "w"
	elif dir.x > 0:
		last_direction = "e"
