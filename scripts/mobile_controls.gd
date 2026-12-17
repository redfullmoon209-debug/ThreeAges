extends Control
const Player = preload("res://scripts/player.gd")
var player: Player
var stick_id := -1
var camera_id := -1
var pinch_id := -1
var points: Dictionary = {}
var stick := Vector2.ZERO
var pinch_distance := 0.0
var touch_visible := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_visible = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if OS.has_feature("web"):
		touch_visible = touch_visible or bool(JavaScriptBridge.eval("navigator.maxTouchPoints > 0"))
	queue_redraw()

func _center() -> Vector2:
	return Vector2(100.0,size.y-100.0)

func _jump() -> Vector2:
	return Vector2(size.x-82.0,size.y-95.0)

func _reset() -> Vector2:
	return Vector2(size.x-62.0,size.y-190.0)

func _draw() -> void:
	if not touch_visible:
		return
	var c := _center()
	draw_circle(c,58,Color(0.04,0.08,0.12,0.48))
	draw_arc(c,58,0,TAU,48,Color(0.9,0.92,1,0.6),2,true)
	draw_circle(c+stick*42.0,24,Color(0.82,0.86,0.95,0.76))
	draw_circle(_jump(),40,Color(0.08,0.17,0.23,0.76))
	draw_arc(_jump(),40,0,TAU,48,Color(0.9,0.92,1,0.8),2,true)
	draw_string(ThemeDB.fallback_font,_jump()+Vector2(-22,6),"JUMP",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
	draw_circle(_reset(),23,Color(0.08,0.17,0.23,0.65))
	draw_string(ThemeDB.fallback_font,_reset()+Vector2(-17,5),"RESET",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)

func _input(event: InputEvent) -> void:
	if player == null or not player.enabled:
		return
	if event is InputEventScreenTouch:
		touch_visible = true
		if event.pressed:
			points[event.index] = event.position
			if event.position.distance_to(_jump()) <= 48:
				player.touch_jump()
			elif event.position.distance_to(_reset()) <= 29:
				player.respawn(player.checkpoint)
			elif stick_id == -1 and event.position.x < size.x*0.48 and event.position.y > size.y*0.48:
				stick_id = event.index
				_move_stick(event.position)
			elif camera_id == -1:
				camera_id = event.index
			elif pinch_id == -1:
				pinch_id = event.index
				pinch_distance = Vector2(points[camera_id]).distance_to(event.position)
		else:
			points.erase(event.index)
			if event.index == stick_id:
				stick_id = -1
				stick = Vector2.ZERO
				player.touch_move = Vector2.ZERO
			if event.index == camera_id:
				camera_id = pinch_id
				pinch_id = -1
				pinch_distance = 0
			elif event.index == pinch_id:
				pinch_id = -1
				pinch_distance = 0
		queue_redraw()
	elif event is InputEventScreenDrag:
		points[event.index] = event.position
		if event.index == stick_id:
			_move_stick(event.position)
		elif pinch_id != -1 and points.has(camera_id) and points.has(pinch_id):
			var distance := Vector2(points[camera_id]).distance_to(Vector2(points[pinch_id]))
			if pinch_distance > 0:
				player.arm.spring_length = clampf(player.arm.spring_length - (distance-pinch_distance)*0.018,2.0,12.0)
			pinch_distance = distance
		elif event.index == camera_id:
			player.orbit(event.relative)
		queue_redraw()

func _move_stick(p: Vector2) -> void:
	stick = ((p-_center())/48.0).limit_length()
	player.touch_move = stick
