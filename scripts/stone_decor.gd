extends Node3D
const FOLDER := "res://Assets/MainCity/SharedStone/"
const SOURCES := ["RockPath_Square_Wide.gltf","RockPath_Round_Wide.gltf"]

func decorate() -> int:
	var world := get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var positions: Array[Dictionary] = []
	# Round stone trim outside the original fountain plaza.
	for i in range(32):
		var a := TAU * float(i) / 32.0
		var radius := 15.2
		positions.append({"p":Vector3(cos(a)*radius,0,sin(a)*radius),"angle":-a,"kind":1,"scale":1.25})
	# Parallel stone borders: retain original tile road center.
	for axis in range(4):
		var angle := float(axis)*PI*0.5
		var forward := Vector3(cos(angle),0,sin(angle))
		var side := Vector3(-sin(angle),0,cos(angle))
		for i in range(7):
			for lane in [-1.0,1.0]:
				positions.append({"p":forward*(18.0+float(i)*2.25)+side*lane*3.35,"angle":angle,"kind":0,"scale":1.02})
	var batches: Array = [[],[]]
	for item in positions:
		var p: Vector3 = item.p
		var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*500,p-Vector3.UP*500,2)
		var hit := world.intersect_ray(ray)
		if hit.is_empty() or Vector3(hit.normal).y < 0.85:
			continue
		var foot: Vector3 = hit.position
		var box := BoxShape3D.new()
		box.size = Vector3(1.7,0.7,1.7)
		var check := PhysicsShapeQueryParameters3D.new()
		check.shape = box
		check.transform = Transform3D(Basis.IDENTITY,foot+Vector3.UP*0.40)
		check.collision_mask = 1
		if not world.intersect_shape(check,1).is_empty():
			continue
		var scale_factor: float = item.scale
		var normal: Vector3 = hit.normal
		var angle: float = item.angle
		var forward := Vector3(sin(angle),0,cos(angle))
		var right := normal.cross(forward).normalized()
		forward = right.cross(normal).normalized()
		var basis := Basis(right*scale_factor,normal*0.28,forward*scale_factor)
		batches[int(item.kind)].append(Transform3D(basis,foot+Vector3.UP*0.018))
	var count := 0
	for j in range(SOURCES.size()):
		if batches[j].is_empty():
			continue
		var packed := ResourceLoader.load(FOLDER+SOURCES[j]) as PackedScene
		if packed == null:
			push_error("CorpseWar stone asset missing")
			continue
		var inst := packed.instantiate()
		var mesh_node := _find_mesh(inst)
		if mesh_node != null and mesh_node.mesh != null:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh_node.mesh
			mm.instance_count = batches[j].size()
			for i in range(batches[j].size()):
				mm.set_instance_transform(i,batches[j][i])
			var visual := MultiMeshInstance3D.new()
			visual.multimesh = mm
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(visual)
			count += mm.instance_count
		inst.free()
	print("CORPSEWAR_STONE_PLACED ",count)
	return count

func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null
