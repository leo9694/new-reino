extends CharacterBody3D

const GRAVITY: float = 21.0
const WALK_SPEED: float = 6.0
const RUN_SPEED: float = 11.0
const FLY_SPEED: float = 17.0
const MOUSE_SENSITIVITY: float = 0.0024

@onready var camera: Camera3D = $Camera3D

var flying: bool = false
var spawn: Vector3
var ground_available: Callable


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.53, 1.53)


func reset_at(point: Vector3) -> void:
	spawn = point
	position = spawn
	velocity = Vector3.ZERO
	rotation.y = 0.0
	camera.rotation.x = -0.18
	reset_physics_interpolation()


func toggle_flight() -> void:
	flying = not flying
	collision_mask = 0 if flying else 1
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	var movement := Vector2.ZERO
	var running: bool = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		movement = Input.get_vector("left", "right", "forward", "back")
		running = Input.is_action_pressed("run")
	if flying:
		var direction: Vector3 = camera.global_basis * Vector3(movement.x, 0.0, movement.y)
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			direction.y += Input.get_axis("descend", "jump")
		position += direction.limit_length() * FLY_SPEED * (2.0 if running else 1.0) * delta
		return
	var direction: Vector3 = global_basis * Vector3(movement.x, 0.0, movement.y)
	var speed: float = RUN_SPEED if running else WALK_SPEED
	if ground_available.is_valid() and not ground_available.call(position + direction * (speed * delta + 0.48)):
		direction = Vector3.ZERO
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_just_pressed("jump"):
		velocity.y = 7.5
	move_and_slide()
	if position.y < -120.0:
		reset_at(spawn)


static func register_controls() -> void:
	var bindings: Dictionary[StringName, Key] = {
		"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"jump": KEY_SPACE, "run": KEY_SHIFT, "descend": KEY_CTRL,
	}
	for action: StringName in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = bindings[action]
			InputMap.action_add_event(action, key)
