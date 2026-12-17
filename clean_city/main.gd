extends Node3D
const City = preload("res://clean_city/city.gd")
const Player = preload("res://scripts/player.gd")
const Controls = preload("res://scripts/mobile_controls.gd")
var city: City
var player: Player
var status: Label
var started := false
var tick := 0.0

func _ready() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#5088bc")
	sky_mat.sky_horizon_color = Color("#c9dce6")
	sky_mat.ground_horizon_color = Color("#a8baa6")
	sky_mat.ground_bottom_color = Color("#617b59")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d8e6f1")
	env.ambient_light_energy = 0.58
	env.fog_enabled = true
	env.fog_light_color = Color("#c7d9df")
	env.fog_density = 0.002
	env_node.environment = env
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-36,0)
	sun.light_color = Color("#fff1d8")
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)
	city = City.new()
	city.name = "CleanCity"
	add_child(city)
	player = Player.new()
	add_child(player)
	player.respawn(City.SPAWN)
	player.enabled = true
	var ui := CanvasLayer.new()
	add_child(ui)
	status = Label.new()
	ui.add_child(status)
	status.position = Vector2(16,12)
	status.add_theme_color_override("font_shadow_color",Color.BLACK)
	status.add_theme_constant_override("shadow_offset_x",2)
	status.add_theme_constant_override("shadow_offset_y",2)
	var touch := Controls.new()
	touch.player = player
	ui.add_child(touch)
	_web("window.threeAgesState='map_loading';window.dispatchEvent(new Event('threeages-state'));")

func _physics_process(delta: float) -> void:
	if Vector2(player.position.x,player.position.z).length()<3.85:
		player.respawn(City.SPAWN)
	if not started and player.is_on_floor() and city.building_count>=8:
		started = true
		_web("window.threeAgesCleanCity=true;window.threeAgesBuildingCount="+str(city.building_count)+";window.threeAgesState='playable';window.dispatchEvent(new Event('threeages-state'));")
	tick += delta
	if tick >= 0.20:
		tick = 0
		status.text = "THREEAGES | CLEAN CITY 01 | FPS %d\nWASD / touch | JUMP | R / RESET | drag / orbit" % Engine.get_frames_per_second()
		_web("window.threeAgesPosition="+JSON.stringify([player.position.x,player.position.y,player.position.z])+";")

func _web(code: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(code)
