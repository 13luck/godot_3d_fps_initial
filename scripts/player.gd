extends CharacterBody3D

# first person controller

@onready var nek = $nek
@onready var head = $nek/head
@onready var standing_collision_shape = $standing_collision_shape
@onready var crouching_collision_shape = $crouching_collision_shape
@onready var bumper = $bumper
@onready var eyes = $nek/head/eyes
@onready var camera = $nek/head/eyes/Camera3D
@onready var anim = $nek/head/eyes/AnimationPlayer


var current_speed := 5.0

const crouching_speed := 3.0
const walking_speed := 5.0
const sprinting_speed := 8.0
const jump_velocity := 6.5

var last_velocity := Vector3.ZERO

const mouse_sens := 0.13
const air_lerp_speed := 3.0
const lerp_speed := 10.0

var direction := Vector3.ZERO
var crouching_depth := -0.5
var free_look_tilt_amount := 8

# states
var walking := false
var sprinting := false
var crouching := false
var free_looking := false
var sliding := false

# slide
var slide_timer := 0.0
var slide_timer_max := 1.0
var slide_vector := Vector2.ZERO
var slide_speed := 10.0

# покачивание головы во время передвижения
const head_bobbing_sprinting_speed := 22.0
const head_bobbing_walking_speed := 14.0
const head_bobbing_crouching_speed := 10.0

const head_bobbing_sprinting_intensity := 0.2
const head_bobbing_walking_intensity := 0.1
const head_bobbing_crouching_intensity := 0.05

var head_bobbing_vector := Vector2.ZERO
var head_bobbing_index := 0.0
var head_bobbing_current_intensity := 0.0



func _ready():
	#Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	pass


func _input(event: InputEvent):

	# Mouse looking logic

	if event is InputEventMouseMotion:
		if free_looking:
			nek.rotate_y(deg_to_rad(-event.relative.x * mouse_sens))
			nek.rotation.y = clamp(nek.rotation.y, deg_to_rad(-120), deg_to_rad(120))
		else:
			rotate_y(deg_to_rad(-event.relative.x * mouse_sens))
		head.rotate_x(deg_to_rad(-event.relative.y * mouse_sens))
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))


func _physics_process(delta: float) -> void:

	var input_dir := Input.get_vector("left", "right", "forward", "backward")


	# Crouching

	if Input.is_action_pressed('crouch') || sliding:

		current_speed = lerp(current_speed, crouching_speed, delta * lerp_speed)
		head.position.y = lerp(head.position.y, crouching_depth, delta * lerp_speed)

		standing_collision_shape.disabled = true
		crouching_collision_shape.disabled = false

		# Slide begin logic

		if sprinting && input_dir != Vector2.ZERO:
			sliding = true
			slide_timer = slide_timer_max
			slide_vector = input_dir
			free_looking = true
			print('Slide begin')

		walking = false
		sprinting = false
		crouching = true


	elif !bumper.is_colliding():

	# Standing

		standing_collision_shape.disabled = false
		crouching_collision_shape.disabled = true

		head.position.y = lerp(head.position.y, 0.0, delta * lerp_speed)

		if Input.is_action_pressed('sprint') and is_on_floor():
			# Sprinting
			current_speed = lerp(current_speed, sprinting_speed, delta * lerp_speed)

			walking = false
			sprinting = true
			crouching = false

		else:
			# Walking
			current_speed = lerp(current_speed, walking_speed, delta * lerp_speed)

			walking = true
			sprinting = false
			crouching = false

	# Handle free looking

	if Input.is_action_pressed('free_look') || sliding:
		free_looking = true

		if sliding:
			# плавный агрессивный поворот камеры под углом для лучше ощущения скольжения
			eyes.rotation.z = lerp(eyes.rotation.z, -deg_to_rad(7.0), delta * lerp_speed)
		else:
			eyes.rotation.z = -deg_to_rad(nek.rotation.y * free_look_tilt_amount)
	else:
		free_looking = false
		nek.rotation.y = lerp(nek.rotation.y, 0.0, delta * lerp_speed)
		eyes.rotation.z = lerp(eyes.rotation.z, 0.0, delta * lerp_speed)

	# Handle sliding

	if sliding:
		slide_timer -= delta
		if slide_timer <= 0:
			sliding = false
			free_looking = false
			print('Slide end')

	# Handle headbob

	if sprinting:
		head_bobbing_current_intensity = head_bobbing_sprinting_intensity
		head_bobbing_index += head_bobbing_sprinting_speed * delta
	elif walking:
		head_bobbing_current_intensity = head_bobbing_walking_intensity
		head_bobbing_index += head_bobbing_walking_speed * delta
	elif crouching:
		head_bobbing_current_intensity = head_bobbing_crouching_intensity
		head_bobbing_index += head_bobbing_crouching_speed * delta

	if is_on_floor() && !sliding && input_dir != Vector2.ZERO:
		head_bobbing_vector.y = sin(head_bobbing_index)
		head_bobbing_vector.x = sin(head_bobbing_index / 2.0) + 0.5

		eyes.position.y = lerp(eyes.position.y, head_bobbing_vector.y * (head_bobbing_current_intensity / 2.0), delta * lerp_speed)
		eyes.position.x = lerp(eyes.position.x, head_bobbing_vector.x * (head_bobbing_current_intensity), delta * lerp_speed)
	else:
		eyes.position.y = lerp(eyes.position.y, head_bobbing_vector.y * 0.0, delta * lerp_speed)
		eyes.position.x = lerp(eyes.position.x, head_bobbing_vector.x * 0.0, delta * lerp_speed)

	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
		sliding = false # выходим из скольжения прыжком
		anim.play('jump')

	# Handle landing
	if is_on_floor():
		if last_velocity.y < -10.0:
			anim.play('roll')
		elif last_velocity.y < -4.0:
			anim.play('landing')
			print(last_velocity.y)

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.

	if is_on_floor():
		direction = lerp(
			direction,
			(transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized(),
			delta * lerp_speed
		)
	else:
		if input_dir != Vector2.ZERO:
			direction = lerp(
				direction,
				(transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized(),
				delta * air_lerp_speed
			)


	if sliding:
		direction = (transform.basis * Vector3(slide_vector.x, 0.0, slide_vector.y)).normalized()
		current_speed = (slide_timer + 0.1) * slide_speed

	if direction:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed

	else:
		velocity.x = move_toward(velocity.x, 0, current_speed)
		velocity.z = move_toward(velocity.z, 0, current_speed)

	last_velocity = velocity

	# Right stick camera control (gamepad)
	var look_x := Input.get_action_strength("look_right") - Input.get_action_strength("look_left")
	var look_y := Input.get_action_strength("look_down") - Input.get_action_strength("look_up")

	if abs(look_x) > 0.1 or abs(look_y) > 0.1:
		var look_sens := mouse_sens * 25.0 # чувствительность для геймпада

		if free_looking:
			nek.rotate_y(-look_x * look_sens * delta)
			nek.rotation.y = clamp(nek.rotation.y, deg_to_rad(-120), deg_to_rad(120))
		else:
			rotate_y(-look_x * look_sens * delta)

		head.rotate_x(-look_y * look_sens * delta)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))

	move_and_slide()
