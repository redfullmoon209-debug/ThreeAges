extends CharacterBody3D

var yaw := 0.0
var pitch := -0.25
var camera_pivot: Node3D
var arm: SpringArm3D
var visual: Node3D
var limbs: Array[Node3D] = []
var phase := 0.0
var enabled := false
var touch_move := Vector2.ZERO

func touch_jump() -> void:
	jump_buffer = 0.25

func orbit(relative: Vector2) -> void:
	yaw -= relative.x * 0.003
	pitch = clampf(pitch - relative.y * 0.003, -1.1, 0.45)
	camera_pivot.rotation = Vector3(pitch, yaw, 0)
var jump_buffer := 0.0
var coyote := 0.0
var jump_down := false
var checkpoint := Vector3.ZERO
var has_checkpoint := false

func respawn(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	jump_buffer = 0.0
	coyote = 0.0
	checkpoint = at
	has_checkpoint = true
	reset_physics_interpolation()


func _ready() -> void:
	collision_mask = 3
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(55.0)
	safe_margin = 0.015
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.25
	col.shape = capsule
	col.position.y = 0.625
	add_child(col)
	visual = Node3D.new()
	add_child(visual)
	_part(visual, Vector3(0, 0.84, 0), Vector3(0.43, 0.49, 0.26), Color(0.16, 0.48, 0.68), false)
	_part(visual, Vector3(0, 1.21, 0), Vector3(0.34, 0.36, 0.34), Color(0.88, 0.65, 0.46), true)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		visual.add_child(leg)
		leg.position = Vector3(side * 0.13, 0.60, 0)
		_part(leg, Vector3(0, -0.25, 0), Vector3(0.19, 0.50, 0.21), Color(0.23, 0.24, 0.31), false)
		limbs.append(leg)
		var hand := Node3D.new()
		visual.add_child(hand)
		hand.position = Vector3(side * 0.30, 1.0, 0)
		_part(hand, Vector3(0, -0.19, 0), Vector3(0.14, 0.38, 0.15), Color(0.88, 0.65, 0.46), false)
		limbs.append(hand)
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera_pivot.position.y = 1.1
	camera_pivot.rotation.x = pitch
	arm = SpringArm3D.new()
	camera_pivot.add_child(arm)
	arm.spring_length = 4.5
	arm.collision_mask = 3
	arm.add_excluded_object(get_rid())
	var camera := Camera3D.new()
	arm.add_child(camera)
	camera.current = true
	camera.far = 180.0
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _part(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, round_shape: bool) -> void:
	var obj := MeshInstance3D.new()
	if round_shape:
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		obj.mesh = sphere
	else:
		var cube := BoxMesh.new()
		obj.mesh = cube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	obj.material_override = mat
	parent.add_child(obj)
	obj.position = pos
	obj.scale = dimensions

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			arm.spring_length = maxf(2.0, arm.spring_length - 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			arm.spring_length = minf(12.0, arm.spring_length + 0.5)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch - event.relative.y * 0.003, -1.1, 0.45)
		camera_pivot.rotation = Vector3(pitch, yaw, 0)

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if has_checkpoint and (Input.is_physical_key_pressed(KEY_R) or position.y < checkpoint.y - 35.0):
		respawn(checkpoint)
		return
	var pressed := Input.is_physical_key_pressed(KEY_SPACE)
	if pressed and not jump_down:
		jump_buffer = 0.20
	jump_down = pressed
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if is_on_floor():
		coyote = 0.14
	else:
		coyote = maxf(0.0, coyote - delta)
	var direction := Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0, float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	direction += Vector3(touch_move.x,0,touch_move.y)
	direction = direction.limit_length().rotated(Vector3.UP, yaw)
	var running := Input.is_physical_key_pressed(KEY_SHIFT) or touch_move.length() > 0.85
	var speed := 5.6 if running else 2.8
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= 16.0 * delta
	else:
		velocity.y = -0.1
	if jump_buffer > 0.0 and coyote > 0.0:
		velocity.y = 8.0
		jump_buffer = 0.0
		coyote = 0.0
	move_and_slide()
	if direction.length_squared() > 0.01:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, direction.z), delta * 10.0)
		phase += delta * (12.0 if running else 7.0)
		for i in range(limbs.size()):
			limbs[i].rotation.x = sin(phase) * (0.7 if running else 0.4) * (1.0 if i == 0 or i == 3 else -1.0)
	else:
		for limb in limbs:
			limb.rotation.x = lerpf(limb.rotation.x, 0.0, delta * 10.0)
