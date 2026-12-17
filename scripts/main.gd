extends Node3D

const Player = preload("res://scripts/player.gd")
const Streamer = preload("res://scripts/streamer.gd")
const MobileControls = preload("res://scripts/mobile_controls.gd")
const StoneDecor = preload("res://scripts/stone_decor.gd")
var stone_decor: Node3D
var stone_done := false
var player: Player
var streamer: Streamer
var status: Label
var spawn_pending := false
var spawn_wait := 0.0
var actual_map := false
const SPAWN_CENTER := Vector3(0, 0, 12)
const FOUNTAIN_SAFE_RADIUS := 5.0

func _ready() -> void:
	if not OS.has_feature("web"):
		get_viewport().scaling_3d_scale = 0.8
	var env := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#5d90bd")
	sky_mat.sky_horizon_color = Color("#ccdbe2")
	sky_mat.ground_horizon_color = Color("#adbcb2")
	sky_mat.ground_bottom_color = Color("#516657")
	sky.sky_material = sky_mat
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("#d5e1ed")
	settings.ambient_light_energy = 0.65
	settings.fog_enabled = true
	settings.fog_light_color = Color("#c0d0db")
	settings.fog_density = 0.0018
	env.environment = settings
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color("#fff0d3")
	sun.light_energy = 1.05
	sun.shadow_enabled = not OS.has_feature("web")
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
	var touch_ui := MobileControls.new()
	touch_ui.player = player
	ui.add_child(touch_ui)
	player.position = SPAWN_CENTER + Vector3.UP * 30.0
	streamer = Streamer.new()
	add_child(streamer)
	actual_map = streamer.setup(player)
	_web_status("map_loading" if actual_map else "map_missing")
	if actual_map:
		player.position = SPAWN_CENTER + Vector3.UP * 30.0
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
		player.respawn(Vector3(0, 1, 0))
		player.enabled = true

func _physics_process(delta: float) -> void:
	if actual_map and spawn_pending and streamer.initial_ready():
		spawn_wait += delta
		if spawn_wait > 0.5:
			var spawn: Variant = _find_safe_spawn()
			if spawn != null:
				player.respawn(spawn)
				if OS.has_feature("web"):
					JavaScriptBridge.eval("window.threeAgesSpawnRadius = " + str(Vector2(player.position.x,player.position.z).length()))
				player.enabled = true
				spawn_pending = false

			else:
				status.text = "No clear terrain spawn found. Retrying."
				spawn_wait = 0.0
				return
	if actual_map and player.enabled and Vector2(player.position.x,player.position.z).length() < FOUNTAIN_SAFE_RADIUS:
		player.respawn(player.checkpoint)
	if actual_map and player.enabled and not stone_done and streamer.pending_count() == 0 and streamer.active_count() > 0:
		stone_done = true
		var decor := StoneDecor.new()
		add_child(decor)
		var placed: int = decor.decorate()
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.threeAgesStoneCount = " + str(placed))
		_web_status("playable")
	if actual_map:
		status.text = "MainCity | chunks: %d | loading: %d | FPS: %d" % [streamer.active_count(), streamer.pending_count(), Engine.get_frames_per_second()]
		if spawn_pending:
			status.text += " | loading spawn"
			if streamer.failures > 0:
				_web_status("map_failed")
		if OS.has_feature("web"):
			status.text += "\nMOBILE FIRST | stable city preview"
			if player.enabled and Vector2(player.position.x,player.position.z).length() > 65.0:
				player.respawn(player.checkpoint)
	else:
		status.text = "MOVEMENT TEST ONLY - real map archive not prepared"
	status.text += "\nWASD / touch stick | Space / JUMP | R / RESET | drag / orbit"

func _find_safe_spawn() -> Variant:
	var space := get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.30
	var candidates: Array[Vector3] = [SPAWN_CENTER]
	for distance in [12.0, 18.0, 25.0, 35.0]:
		for i in range(12):
			var angle := TAU * float(i) / 12.0
			candidates.append(Vector3(cos(angle)*distance,0,sin(angle)*distance))
	for p in candidates:
		if Vector2(p.x,p.z).length() < FOUNTAIN_SAFE_RADIUS + 2.0:
			continue
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 500.0,p - Vector3.UP * 500.0,2,[player.get_rid()])
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or Vector3(hit.normal).y < 0.7:
			continue
		var foot: Vector3 = hit.position + Vector3.UP * 0.12
		var check := PhysicsShapeQueryParameters3D.new()
		check.shape = capsule
		check.transform = Transform3D(Basis.IDENTITY,foot + Vector3.UP * 0.70)
		check.collision_mask = 1
		check.exclude = [player.get_rid()]
		if not space.intersect_shape(check,8).is_empty():
			continue
		return foot
	return null

func _web_status(state: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.threeAgesState = " + JSON.stringify(state) + "; window.dispatchEvent(new Event('threeages-state'));")
