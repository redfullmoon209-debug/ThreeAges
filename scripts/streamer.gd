extends Node3D

const INDEX := "res://Assets/MainCity/Chunks/index.json"
const LOAD_DISTANCE := 85.0
const UNLOAD_DISTANCE := 125.0
var player: Node3D
var records: Array = []
var active: Dictionary = {}
var loading: Dictionary = {}
var elapsed := 0.0
var failures := 0
var checked := false

func setup(target: Node3D) -> bool:
	player = target
	if not FileAccess.file_exists(INDEX):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	if not data is Array or data.is_empty():
		return false
	records = data
	_refresh()
	return true

func _distance(r: Dictionary) -> float:
	var p := Vector2(player.position.x,player.position.z)
	var lo := Vector2(r.min[0],r.min[1])
	var hi := Vector2(r.max[0],r.max[1])
	var nearest := Vector2(clampf(p.x,lo.x,hi.x),clampf(p.y,lo.y,hi.y))
	return p.distance_to(nearest)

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
		if not active.has(path) and not loading.has(path) and _distance(r) <= LOAD_DISTANCE:
			candidates.append(r)
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return _distance(a) < _distance(b))
	for r in candidates:
		if loading.size() >= 3:
			break
		var path := String(r.path)
		if OS.has_feature("web") or ResourceLoader.load_threaded_request(path,"PackedScene",false) == OK:
			loading[path] = r
		else:
			failures += 1
			push_error("Chunk request failed: "+path)
	checked = true

func _process(delta: float) -> void:
	if records.is_empty():
		return
	for path in loading.keys():
		var web := OS.has_feature("web")
		var state := ResourceLoader.THREAD_LOAD_LOADED if web else ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var r: Dictionary = loading[path]
		loading.erase(path)
		if state != ResourceLoader.THREAD_LOAD_LOADED:
			failures += 1
			push_error("Chunk load failed: "+path)
			continue
		var scene := (ResourceLoader.load(path, "PackedScene") if web else ResourceLoader.load_threaded_get(path)) as PackedScene
		if scene == null:
			failures += 1
			continue
		if _distance(r) > UNLOAD_DISTANCE:
			continue
		var node := scene.instantiate() as Node3D
		if node == null:
			failures += 1
			continue
		node.position = Vector3(r.origin[0],r.origin[1],r.origin[2])
		add_child(node)
		active[path] = {"node":node,"record":r}
		# Limit expensive node/physics insertion to one chunk per frame.
		break
	elapsed += delta
	if elapsed >= 0.2:
		elapsed = 0.0
		_refresh()

func initial_ready() -> bool:
	if not checked or active.is_empty() or not loading.is_empty():
		return false
	for r in records:
		if _distance(r) <= LOAD_DISTANCE and not active.has(String(r.path)):
			return false
	return true

func active_count() -> int:
	return active.size()

func pending_count() -> int:
	return loading.size()
