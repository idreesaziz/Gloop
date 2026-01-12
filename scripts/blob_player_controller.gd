extends Node3D
class_name BlobPlayerController

## 2D platformer controller for a soft-body blob character.
## Constrains movement to the X/Y plane while using 3D physics for visuals.

## Movement configuration
@export_group("Movement")
@export var move_speed: float = 5.0
@export var jump_force: float = 12.0
@export var gravity: float = 25.0

## Friction values
@export_group("Friction")
@export var ground_friction: float = 20.0
@export var air_friction: float = 5.0

## Node references
@onready var _blob: Node3D = $PhysicsBlob3D
@onready var _ground: StaticBody3D = get_node("../Ground")
@onready var _ground_mesh: CSGBox3D = get_node("../Ground/GroundMesh")
@onready var _ground_collision: CollisionShape3D = get_node("../Ground/GroundCollision")

## Physics state
var _velocity: Vector2 = Vector2.ZERO
var _is_grounded: bool = false


func _ready() -> void:
	_blob.auto_jump = false
	_setup_ground_collision()


func _physics_process(delta: float) -> void:
	_process_input(delta)
	_apply_physics(delta)
	_update_blob_state()


## Setup ground collision and visuals
func _setup_ground_collision() -> void:
	# Create collision shape
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(20, 1, 0.1)
	_ground_collision.shape = box_shape
	_ground_collision.position.z = -0.5

	# Setup visual mesh (behind blob to avoid occlusion)
	_ground_mesh.size = Vector3(20, 1, 0.1)
	_ground_mesh.position.z = -0.5

	# Apply ground material
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.25, 0.25, 0.25)
	material.roughness = 1.0
	_ground_mesh.material = material

	# Sync blob's internal ground plane with actual ground
	_blob.ground_y = _get_ground_surface_y()


## Get the world Y position of the ground surface
func _get_ground_surface_y() -> float:
	return _ground.global_position.y + (_ground_mesh.size.y * 0.5)


## Process player input and update blob state
func _process_input(delta: float) -> void:
	var input_direction: float = _get_horizontal_input()
	var is_rolling: bool = abs(input_direction) > 0.1
	
	# Update blob visuals based on movement
	_blob.set_eyes_closed(is_rolling)
	_blob.set_roll_input(input_direction if (is_rolling and _is_grounded) else 0.0)
	
	# Handle jump input
	if _is_grounded and Input.is_action_just_pressed("ui_accept"):
		_velocity.y = jump_force
		_blob._do_jump()
	
	# Apply horizontal movement with friction
	var friction := ground_friction if _is_grounded else air_friction
	if is_rolling:
		_velocity.x = move_toward(_velocity.x, input_direction * move_speed, friction * delta)
	else:
		_velocity.x = move_toward(_velocity.x, 0.0, friction * delta)


## Get horizontal input from keyboard/gamepad
func _get_horizontal_input() -> float:
	var input: float = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		input += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		input -= 1.0
	return input


## Apply gravity and update position
func _apply_physics(delta: float) -> void:
	var ground_surface_y := _get_ground_surface_y()
	var ground_center_y: float = ground_surface_y + _blob.radius
	
	# Check if on ground
	_is_grounded = global_position.y <= ground_center_y + 0.05
	
	# Apply gravity when airborne
	if not _is_grounded:
		_velocity.y -= gravity * delta
	else:
		if _velocity.y < 0:
			_velocity.y = 0
			global_position.y = ground_center_y
	
	# Update position based on velocity
	global_position.x += _velocity.x * delta
	global_position.y += _velocity.y * delta
	
	# Enforce ground constraint
	if global_position.y < ground_center_y:
		global_position.y = ground_center_y
		_velocity.y = 0


## Update blob's internal state to match world
func _update_blob_state() -> void:
	_blob.ground_y = _get_ground_surface_y()
