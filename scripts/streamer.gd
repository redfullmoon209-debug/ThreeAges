extends Node3D

const INDEX := "res://Assets/MainCity/Chunks/index.json"
const LOAD_DISTANCE := 48.0
const UNLOAD_DISTANCE := 78.0
const START_DISTANCE := 18.0
var player: Node3D
var records: Array = []
var active: Dictionary = {}
var loading: Dictionary = {}
var mounted: Dictionary = {}
var failed: Dictionary = {}
var elapsed := 0.0
var failures := 0
var checked := false
var request: HTTPRequest
var downloading := ""
var cache_file := ""
var pending_record: Dictionary = {}
var received_bytes := 0
var remote_mode := false

func setup(target: Node3D) -> bool:
	player = target
	if not FileAccess.file_exists(INDEX):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	if not data is Array or data.is_empty():
		return false
	records = data
	remote_mode = OS.has_feature("web") and records[0].has("pack")
	request = HTTPRequest.new()
	request.timeout = 90.0
	add_child(request)
	request.request_completed.connect(_pack_completed)
	_refresh()
	return true

func _distance(r: Dictionary) -> float:
	var p := Vector2(player.position.x,player.position.z)
	var lo := Vector2(r.min[0],r.min[1])
	var hi := Vector2(r.max[0],r.max[1])
	return p.distance_to(Vector2(clampf(p.x,lo.x,hi.x),clampf(p.y,lo.y,hi.y)))

func _refresh() -> void:
	if player == null:
		return
	for path in active.keys():
		if _distance(active[path].record) > UNLOAD_DISTANCE:
			active[path].node.queue_free()
			active.erase(path)
	var candidates: Array = []
	for r in records:
		var path := String(r.path)
		if not active.has(path) and not loading.has(path) and not failed.has(path) and _distance(r) <= LOAD_DISTANCE:
			candidates.append(r)
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return _distance(a) < _distance(b))
	for r in candidates:
		if loading.size() >= 2:
			break
		var path := String(r.path)
		var pack := String(r.get("pack",""))
		if remote_mode and not mounted.has(pack):
			if downloading.is_empty():
				_download(r)
			# Load closest packs first, but allow already mounted chunks below.
			continue
		if OS.has_feature("web") or ResourceLoader.load_threaded_request(path,"PackedScene",false) == OK:
			loading[path] = r
		else:
			_failed(r,"Chunk request failed")
	checked = true

func _download(r: Dictionary) -> void:
	var pack := String(r.pack)
	if pack.is_empty() or not pack.begins_with("packs/"):
		_failed(r,"Invalid map pack")
		return
	cache_file = "user://map_" + pack.get_file()
	if FileAccess.file_exists(cache_file):
		if ProjectSettings.load_resource_pack(cache_file,false):
			mounted[pack] = true
			return
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cache_file))
	var url := String(JavaScriptBridge.eval("new URL(" + JSON.stringify(pack) + ", document.baseURI).href"))
	downloading = pack
	pending_record = r
	request.download_file = cache_file
	var err := request.request(url)
	if err != OK:
		downloading = ""
		_failed(r,"Map request could not start")

func _pack_completed(result: int,code: int,_headers: PackedStringArray,_body: PackedByteArray) -> void:
	var pack := downloading
	downloading = ""
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and ProjectSettings.load_resource_pack(cache_file,false):
		mounted[pack] = true
		print("MOBILE_PACK_MOUNTED ",pack)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cache_file))
		for r in records:
			if String(r.get("pack","")) == pack:
				_failed(r,"Map pack download/mount failed: " + str(code))
	pending_record = {}

func _failed(r: Dictionary,message: String) -> void:
	failed[String(r.path)] = true
	failures += 1
	push_error(message + ": " + String(r.path))

func _process(delta: float) -> void:
	if records.is_empty():
		return
	if not downloading.is_empty():
		received_bytes = request.get_downloaded_bytes()
	for path in loading.keys():
		var web := OS.has_feature("web")
		var state := ResourceLoader.THREAD_LOAD_LOADED if web else ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var r: Dictionary = loading[path]
		loading.erase(path)
		if state != ResourceLoader.THREAD_LOAD_LOADED:
			_failed(r,"Chunk load failed")
			continue
		var scene := (ResourceLoader.load(path,"PackedScene") if web else ResourceLoader.load_threaded_get(path)) as PackedScene
		if scene == null:
			_failed(r,"Missing scene in pack")
			continue
		if _distance(r) > UNLOAD_DISTANCE:
			continue
		var node := scene.instantiate() as Node3D
		if node == null:
			_failed(r,"Invalid chunk scene")
			continue
		node.position = Vector3(r.origin[0],r.origin[1],r.origin[2])
		add_child(node)
		active[path] = {"node":node,"record":r}
		break
	elapsed += delta
	if elapsed >= 0.15:
		elapsed = 0.0
		_refresh()

func initial_ready() -> bool:
	if not checked or active.is_empty():
		return false
	for r in records:
		if _distance(r) <= START_DISTANCE and not active.has(String(r.path)):
			return false
	return true

func active_count() -> int:
	return active.size()

func pending_count() -> int:
	return loading.size() + (0 if downloading.is_empty() else 1)
