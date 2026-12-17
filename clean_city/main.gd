extends Node3D
const City = preload("res://clean_city/city.gd")
const Player = preload("res://scripts/player.gd")
const Controls = preload("res://scripts/mobile_controls.gd")
var city: City
var player: Player
var status: Label
var started := false
var tick := 0.0
var menu: Control
var touch: Controls
var switch_button: Button
var enter: Button
var message: Label
var choice := ""

func _ready() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#428dbd")
	sky_mat.sky_horizon_color = Color("#92bacb")
	sky_mat.ground_horizon_color = Color("#8da879")
	sky_mat.ground_bottom_color = Color("#68864e")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c5d5df")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color("#a5bfca")
	env.fog_density = 0.0015
	env_node.environment = env
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-36,0)
	sun.light_color = Color("#fff4e7")
	sun.light_energy = 0.58
	sun.light_specular = 0.22
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	city = City.new()
	city.name = "CleanCity"
	add_child(city)
	player = Player.new()
	add_child(player)
	player.respawn(City.SPAWN)
	player.enabled = false
	var ui := CanvasLayer.new()
	add_child(ui)
	status = Label.new()
	ui.add_child(status)
	status.position = Vector2(16,12)
	status.add_theme_color_override("font_shadow_color",Color.BLACK)
	status.add_theme_constant_override("shadow_offset_x",2)
	status.add_theme_constant_override("shadow_offset_y",2)
	touch = Controls.new()
	touch.player = player
	ui.add_child(touch)
	touch.hide()
	status.hide()
	switch_button = Button.new()
	switch_button.text = "Switch M/F"
	switch_button.position = Vector2(16,65)
	switch_button.focus_mode = Control.FOCUS_NONE
	switch_button.pressed.connect(_switch_avatar)
	ui.add_child(switch_button)
	switch_button.hide()
	_make_menu(ui)
	_web("window.threeAgesState='menu';window.dispatchEvent(new Event('threeages-state'));")

func _physics_process(delta: float) -> void:
	if player.enabled and not started and player.is_on_floor() and city.building_count>=8 and player.avatar_gender != "":
		started = true
		_web("window.threeAgesCleanCity=true;window.threeAgesBuildingCount="+str(city.building_count)+";window.threeAgesState='playable';window.dispatchEvent(new Event('threeages-state'));")
	tick += delta
	if tick >= 0.20:
		tick = 0
		status.text = "THREEAGES | VILLAGE 02 | FPS %d\nWASD / touch | JUMP | R / RESET | drag / orbit" % Engine.get_frames_per_second()
		_web("window.threeAgesPosition="+JSON.stringify([player.position.x,player.position.y,player.position.z])+";window.threeAgesGrounded="+JSON.stringify(player.is_on_floor())+";window.threeAgesAvatar="+JSON.stringify(player.avatar_gender)+";window.threeAgesMotionTracks="+str(player.corpse_avatar.matched_tracks if is_instance_valid(player.corpse_avatar) else 0)+";")

func _web(code: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(code)

func _make_menu(ui: CanvasLayer) -> void:
	menu = Control.new()
	ui.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	menu.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.035,0.065,0.075,0.74)
	var center := CenterContainer.new()
	menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#182c31")
	style.border_color = Color("#bba16b")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 25
	style.content_margin_bottom = 25
	panel.add_theme_stylebox_override("panel",style)
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = 360
	stack.add_theme_constant_override("separation",12)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "THREE AGES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",32)
	title.add_theme_color_override("font_color",Color("#e5c993"))
	stack.add_child(title)
	var sub := Label.new()
	sub.text = "VILLAGE / MOBILE PREVIEW"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(sub)
	var choices := HBoxContainer.new()
	stack.add_child(choices)
	var male_ok := player.available("male")
	var female_ok := player.available("female")
	for gender in ["male","female"]:
		var button := Button.new()
		button.text = gender.capitalize()
		button.custom_minimum_size.y = 46
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = not (male_ok if gender=="male" else female_ok)
		button.pressed.connect(_choose.bind(gender))
		choices.add_child(button)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.custom_minimum_size.x = 360
	stack.add_child(message)
	enter = Button.new()
	enter.custom_minimum_size.y = 46
	enter.pressed.connect(_enter)
	stack.add_child(enter)
	if male_ok or female_ok:
		_choose("male" if male_ok else "female")
	else:
		message.text = "Rigged models not available. Explore the city without an avatar."
		enter.text = "Character files unavailable"
		enter.disabled = true
	enter.grab_focus()

func _choose(gender: String) -> void:
	choice = gender
	message.text = "Selected: "+gender.capitalize()
	enter.text = "Enter Main City"

func _enter() -> void:
	if not menu.visible:
		return
	if choice != "" and not player.set_character(choice):
		message.text = "Character model failed validation."
		return
	menu.hide()
	touch.show()
	status.show()
	switch_button.show()
	player.enabled = true
	_web("window.threeAgesState='map_loading';window.dispatchEvent(new Event('threeages-state'));")

func _switch_avatar() -> void:
	if player.enabled:
		player.set_character("female" if player.avatar_gender=="male" else "male")
