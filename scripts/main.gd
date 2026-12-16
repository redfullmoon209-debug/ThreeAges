extends Node3D

const Player = preload("res://scripts/player.gd")
const Streamer = preload("res://scripts/streamer.gd")
var player: Player
var streamer: Streamer
var status: Label
var spawn_pending := false
var spawn_wait := 0.0
var actual_map := false

func _ready() -> void:
	get_viewport().scaling_3d_scale = 0.8
	var env := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment = settings
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	var ui := CanvasLayer.new()
	add_child(ui)
	status = Label.new()
	ui.add_child(status)
	status.position = Vector2(16, 16)
	status.add_theme_color_override("font_shadow_color", Color.BLACK)
	status.add_theme_constant_override("shadow_offset_x", 2)
	status.add_theme_constant_override("shadow_offset_y", 2)
	player = Player.new()
	add_child(player)
	streamer = Streamer.new()
	add_child(streamer)
	actual_map = streamer.setup(player)
	if actual_map:
		player.position = Vector3(9, 30, 9)
		spawn_pending = true
	else:
		var floor_body := StaticBody3D.new()
		add_child(floor_body)
		floor_body.position.y = -0.5
		var ground := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(100, 1, 100)
		ground.mesh = mesh
		floor_body.add_child(ground)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = mesh.size
		shape.shape = box
		floor_body.add_child(shape)
		player.position = Vector3(0, 1, 0)
		player.enabled = true

func _physics_process(delta: float) -> void:
	if actual_map and spawn_pending and streamer.initial_ready():
		spawn_wait += delta
		if spawn_wait > 0.5:
			var space := get_world_3d().direct_space_state
			var query := PhysicsRayQueryParameters3D.create(Vector3(9, 500, 9), Vector3(9, -500, 9))
			query.exclude = [player.get_rid()]
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				player.position = hit.position + Vector3.UP * 0.1
				player.enabled = true
				spawn_pending = false
			else:
				status.text = "Map loaded but spawn ground not found at origin. Spawn needs calibration."
				return
	if actual_map:
		status.text = "MainCity | chunks: %d | loading: %d | FPS: %d" % [streamer.active_count(), streamer.pending_count(), Engine.get_frames_per_second()]
		if spawn_pending:
			status.text += " | loading spawn"
	else:
		status.text = "MOVEMENT TEST ONLY - real map archive not prepared"
	status.text += "\nWASD walk | Shift run | Space jump | Mouse orbit | Wheel zoom | Esc release mouse"
