extends Node3D
const FOLDER := "res://Assets/MainCity/SharedStone/"
const SOURCES := ["RockPath_Square_Small_1.gltf","RockPath_Square_Small_2.gltf"]

func decorate() -> void:
	var world := get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var positions: Array[Vector3] = []
	# Keep the existing tile plaza. Add small real stone accents to the transition.
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var radius := 15.3 + rng.randf_range(-0.25,0.35)
		positions.append(Vector3(cos(a)*radius,0,sin(a)*radius))
	for axis in range(4):
		var angle := float(axis)*PI*0.5
		var forward := Vector3(cos(angle),0,sin(angle))
		var side := Vector3(-sin(angle),0,cos(angle))
		for i in range(5):
			positions.append(forward*(18.0+float(i)*3.8)+side*(3.4 if i%2==0 else -3.4))
	var batches: Array = [[],[]]
	for i in range(positions.size()):
		var p := positions[i]
		var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*500,p-Vector3.UP*500,2)
		var hit := world.intersect_ray(ray)
		if hit.is_empty() or Vector3(hit.normal).y < 0.85:
			continue
		var foot: Vector3 = hit.position
		var box := BoxShape3D.new()
		box.size = Vector3(0.9,0.7,0.9)
		var check := PhysicsShapeQueryParameters3D.new()
		check.shape = box
		check.transform = Transform3D(Basis.IDENTITY,foot+Vector3.UP*0.40)
		check.collision_mask = 1
		if not world.intersect_shape(check,1).is_empty():
			continue
		var scale_factor := rng.randf_range(0.65,0.95)
		var basis := Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3(scale_factor,0.48,scale_factor))
		batches[i%2].append(Transform3D(basis,foot+Vector3.UP*0.025))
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

func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null
