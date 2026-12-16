extends Node3D

const ROOT = "res://Assets/MainCity/"
const CELL := 50.0
const LOAD_RADIUS := 2
const UNLOAD_RADIUS := 3
var player: Node3D
var index: Dictionary = {}
var active: Dictionary = {}
var queue: Array = []
var queued: Dictionary = {}
var shapes: Dictionary = {}
var pending_resource := ""
var current: Dictionary = {}
var elapsed := 0.0
var failures := 0

func setup(target: Node3D) -> bool:
	player = target
	var path := ROOT + "Placement/index.json"
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Array:
		return false
	for filename in parsed:
		var parts = String(filename).get_basename().trim_prefix("cell_").split("_")
		if parts.size() == 2:
			index[Vector2i(int(parts[0]), int(parts[1]))] = String(filename)
	_refresh()
	return not index.is_empty()

func _center() -> Vector2i:
	return Vector2i(floori(player.position.x / CELL), floori(player.position.z / CELL))

func _refresh() -> void:
	var center := _center()
	for x in range(center.x - LOAD_RADIUS, center.x + LOAD_RADIUS + 1):
		for z in range(center.y - LOAD_RADIUS, center.y + LOAD_RADIUS + 1):
			var key := Vector2i(x, z)
			if not index.has(key) or active.has(key):
				continue
			var data = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "Placement/" + index[key]))
			if not data is Array:
				continue
			var root := Node3D.new()
			add_child(root)
			active[key] = root
			for item in data:
				queue.append({"key": key, "item": item})
	for key in active.keys():
		if maxi(absi(key.x - center.x), absi(key.y - center.y)) > UNLOAD_RADIUS:
			active[key].queue_free()
			active.erase(key)

func _process(delta: float) -> void:
	if index.is_empty():
		return
	elapsed += delta
	if elapsed >= 0.35:
		elapsed = 0.0
		_refresh()
	for i in range(8):
		if pending_resource != "":
			var state := ResourceLoader.load_threaded_get_status(pending_resource)
			if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				break
			if state == ResourceLoader.THREAD_LOAD_LOADED:
				var scene := ResourceLoader.load_threaded_get(pending_resource) as PackedScene
				if scene != null:
					_place(current, scene)
				else:
					failures += 1
			else:
				failures += 1
			pending_resource = ""
			current = {}
		if queue.is_empty():
			break
		var next: Dictionary = queue.pop_front()
		if not active.has(next.key):
			continue
		var path := ROOT + String(next.item.asset)
		if not ResourceLoader.exists(path):
			failures += 1
			continue
		var error := ResourceLoader.load_threaded_request(path, "PackedScene")
		if error != OK:
			failures += 1
			continue
		current = next
		pending_resource = path

func _place(entry: Dictionary, scene: PackedScene) -> void:
	if not active.has(entry.key):
		return
	var m: Array = entry.item.matrix_column_major
	if m.size() != 16:
		failures += 1
		return
	var obj := scene.instantiate() as Node3D
	if obj == null:
		failures += 1
		return
	active[entry.key].add_child(obj)
	obj.transform = Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10])), Vector3(m[12], m[13], m[14]))
	_collision(obj)

func _collision(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var mesh := node.mesh as Mesh
		var key := mesh.resource_path
		if key.is_empty():
			key = str(mesh.get_instance_id())
		if not shapes.has(key):
			shapes[key] = mesh.create_trimesh_shape()
		if shapes[key] != null:
			var body := StaticBody3D.new()
			node.add_child(body)
			var col := CollisionShape3D.new()
			col.shape = shapes[key]
			body.add_child(col)
	for child in node.get_children():
		if not child is StaticBody3D:
			_collision(child)

func initial_ready() -> bool:
	return not active.is_empty() and queue.is_empty() and pending_resource.is_empty()

func active_count() -> int:
	return active.size()

func pending_count() -> int:
	return queue.size() + (0 if pending_resource.is_empty() else 1)
