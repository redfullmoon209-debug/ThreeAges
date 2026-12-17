extends CharacterBody3D
const CorpseAvatar = preload("res://scripts/corpse_avatar.gd")
var corpse_avatar: CorpseAvatar

var yaw := 0.0
var pitch := -0.25
var camera_pivot: Node3D
var arm: SpringArm3D
var visual: Node3D
var rig: Node3D
var animator: AnimationPlayer
var clips: Dictionary = {}
var avatar_gender := ""
var phase := 0.0
var enabled := false
var touch_move := Vector2.ZERO

func touch_jump() -> void:
	jump_buffer = 0.25

func orbit(relative: Vector2) -> void:
	yaw -= relative.x * 0.003
	pitch = clampf(pitch - relative.y * 0.003, -1.1, 0.45)
	# Smooth orbit applied in _process.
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
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera_pivot.position.y = 1.45
	camera_pivot.rotation.x = pitch
	arm = SpringArm3D.new()
	camera_pivot.add_child(arm)
	arm.spring_length = 0.08
	arm.collision_mask = 3
	arm.add_excluded_object(get_rid())
	var camera := Camera3D.new()
	arm.add_child(camera)
	camera.current = true
	camera.far = 180.0
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _model_path(gender: String) -> String:
	for ext in ["tscn","glb","gltf","fbx"]:
		var path: String = "res://assets/characters/"+gender+"."+String(ext)
		if ResourceLoader.exists(path):
			return path
	return ""

func _valid_rig(model: Node3D) -> bool:
	var skeleton_ok := false
	for node in model.find_children("*","Skeleton3D",true,false):
		if (node as Skeleton3D).get_bone_count() >= 15:
			skeleton_ok = true
	var skin_ok := false
	for node in model.find_children("*","MeshInstance3D",true,false):
		if (node as MeshInstance3D).skin != null:
			skin_ok = true
	return skeleton_ok and skin_ok

func available(gender: String) -> bool:
	if CorpseAvatar.files_available(gender):
		return true
	var path := _model_path(gender)
	if path.is_empty():
		return false
	var scene := ResourceLoader.load(path) as PackedScene
	if scene == null:
		return false
	var sample := scene.instantiate() as Node3D
	if sample == null:
		return false
	var valid := _valid_rig(sample)
	sample.free()
	return valid

func set_character(gender: String) -> bool:
	if CorpseAvatar.files_available(gender):
		var candidate := CorpseAvatar.new()
		visual.add_child(candidate)
		if not candidate.build(gender):
			candidate.free()
			return false
		if is_instance_valid(rig):
			rig.free()
		rig = candidate
		corpse_avatar = candidate
		avatar_gender = gender
		animator = null
		arm.spring_length = 4.5
		return true
	var path := _model_path(gender)
	if path.is_empty():
		return false
	var scene := ResourceLoader.load(path) as PackedScene
	if scene == null:
		return false
	var sample := scene.instantiate() as Node3D
	if sample == null:
		return false
	if not _valid_rig(sample):
		sample.free()
		return false
	if is_instance_valid(rig):
		rig.queue_free()
	rig = sample
	visual.add_child(rig)
	avatar_gender = gender
	var players := rig.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty():
		animator = players[0] as AnimationPlayer
	else:
		animator = AnimationPlayer.new()
		rig.add_child(animator)
		animator.root_node = NodePath("..")
	var lib_path := "res://assets/characters/"+gender+"_motion.tres"
	if ResourceLoader.exists(lib_path):
		var lib := ResourceLoader.load(lib_path) as AnimationLibrary
		if lib != null and not animator.has_animation_library(&"motion"):
			animator.add_animation_library(&"motion",lib)
	clips.clear()
	for clip in animator.get_animation_list():
		var low := String(clip).to_lower()
		for state in ["idle","walk","run","jump"]:
			if state in low and not clips.has(state):
				clips[state] = clip
				if state != "jump":
					animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	arm.spring_length = 4.5
	_animate("idle")
	return true

func _animate(state: String, delta: float = 0.016) -> void:
	if is_instance_valid(corpse_avatar):
		corpse_avatar.animate(state,delta)
		return
	if animator == null:
		return
	var clip := StringName(clips.get(state,clips.get("idle","")))
	if clip != &"" and animator.current_animation != clip:
		animator.play(clip,0.15)

func _process(delta: float) -> void:
	var weight := 1.0-exp(-delta*18.0)
	camera_pivot.rotation.x = lerp_angle(camera_pivot.rotation.x,pitch,weight)
	camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y,yaw,weight)

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		set_character("female" if avatar_gender=="male" else "male")
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and avatar_gender != "":
			arm.spring_length = maxf(2.0, arm.spring_length - 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and avatar_gender != "":
			arm.spring_length = minf(12.0, arm.spring_length + 0.5)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch - event.relative.y * 0.003, -1.1, 0.45)
		# Smooth orbit applied in _process.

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
	if not is_on_floor():
		_animate("jump",delta)
	elif direction.length_squared()>0.01:
		_animate("run" if running else "walk",delta)
	else:
		_animate("idle",delta)
