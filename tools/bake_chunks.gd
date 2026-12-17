extends SceneTree

const ROOT := "res://Assets/MainCity/"
const OUT := ROOT + "Chunks/"
const CELL := 50.0
var assets: Dictionary = {}
var cells: Dictionary = {}
var invalid := 0
var total := 0
var merged_surfaces := 0
var multimesh_count := 0
var source_meshes := 0
var terrain_fallback: Dictionary = {}
var quarantined: Dictionary = {}
var skipped_placements := 0
var ground_material: ShaderMaterial
var fountain_stone: ShaderMaterial
var fountain_stone_surfaces := 0
var pool_material: ShaderMaterial
var cascade_material: ShaderMaterial
var water_instances := 0
var overflow_instances := 0

func _initialize() -> void:
	call_deferred("_bake")

func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _asset(path: String) -> Array:
	if assets.has(path):
		return assets[path]
	var result: Array = []
	var scene := ResourceLoader.load(ROOT + path) as PackedScene
	if scene == null:
		invalid += 1
		printerr("Cannot import: ", path)
	else:
		var obj := scene.instantiate()
		_collect(obj, Transform3D.IDENTITY, result)
		obj.free()
		if terrain_fallback.has(path):
			for item in result:
				var ground: Mesh = item.mesh.duplicate() as Mesh
				for surface in range(ground.get_surface_count()):
					ground.surface_set_material(surface, ground_material)
				item.mesh = ground
		# Replace only the fountain's stone structure; the pool and overflow remain separate.
		if "starterisland_fountain" in path.to_lower() and _water_kind(path) == 0:
			for item in result:
				var stone: Mesh = item.mesh.duplicate() as Mesh
				for surface in range(stone.get_surface_count()):
					stone.surface_set_material(surface, fountain_stone)
					fountain_stone_surfaces += 1
				item.mesh = stone
			print("FOUNTAIN_STONE_REPLACED ",path," surfaces=",fountain_stone_surfaces)
		if _water_kind(path) > 0:
			for item in result:
				var water_mesh: Mesh = item.mesh.duplicate() as Mesh
				for surface in range(water_mesh.get_surface_count()):
					water_mesh.surface_set_material(surface, cascade_material if _water_kind(path) == 2 else pool_material)
				item.mesh = water_mesh
		if result.is_empty():
			invalid += 1
			printerr("No static meshes: ", path)
	assets[path] = result
	return result

func _collect(node: Node, parent: Transform3D, result: Array) -> void:
	var t := parent
	if node is Node3D:
		t = parent * node.transform
	if node is MeshInstance3D and node.mesh != null and node.visible:
		var mesh: Mesh = node.mesh
		var override_material: Material = node.material_override
		var has_override := override_material != null
		for i in range(mesh.get_surface_count()):
			if node.get_surface_override_material(i) != null:
				has_override = true
		if has_override:
			mesh = mesh.duplicate() as Mesh
			for i in range(mesh.get_surface_count()):
				var mat: Material = override_material
				if mat == null:
					mat = node.get_surface_override_material(i)
				if mat != null:
					mesh.surface_set_material(i, mat)
		result.append({"mesh": mesh, "transform": t})
	for child in node.get_children():
		_collect(child, t, result)

func _matrix(m: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(m[0],m[1],m[2]),Vector3(m[4],m[5],m[6]),Vector3(m[8],m[9],m[10])),Vector3(m[12],m[13],m[14]))

func _bake() -> void:
	var repair: Variant = _read(ROOT + "Placement/material_repair.json")
	if repair is Dictionary:
		quarantined = repair.get("quarantined", {})
		for path in repair.get("terrain_fallback", []):
			terrain_fallback[String(path)] = true
	ground_material = ShaderMaterial.new()
	ground_material.shader = preload("res://shaders/ground_recovery.gdshader")
	fountain_stone = ShaderMaterial.new()
	fountain_stone.shader = preload("res://shaders/fountain_stone.gdshader")
	pool_material = ShaderMaterial.new()
	pool_material.shader = preload("res://shaders/fountain_water.gdshader")
	cascade_material = ShaderMaterial.new()
	cascade_material.shader = pool_material.shader
	cascade_material.set_shader_parameter("cascade",true)
	print("Terrain fallback meshes: ", terrain_fallback.size())
	var index: Variant = _read(ROOT + "Placement/index.json")
	if not index is Array or index.is_empty():
		printerr("Missing source placement index")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for filename in index:
		var rows: Variant = _read(ROOT + "Placement/" + String(filename))
		if not rows is Array:
			invalid += 1
			continue
		for item in rows:
			if not item is Dictionary or not item.has("asset") or not item.has("matrix_column_major"):
				invalid += 1
				continue
			if quarantined.has(String(item.asset)):
				skipped_placements += 1
				continue
			var m: Array = item.matrix_column_major
			if m.size() != 16:
				invalid += 1
				continue
			var placement := _matrix(m)
			var label := (String(item.get("name", "")) + " " + String(item.asset)).to_lower()
			for model in _asset(String(item.asset)):
				var mesh: Mesh = model.mesh
				var t: Transform3D = placement * model.transform
				var bounds: AABB = t * mesh.get_aabb()
				var water_kind := _water_kind(String(item.asset))
				if water_kind > 0:
					water_instances += 1
					if water_kind == 2:
						overflow_instances += 1
					print("FOUNTAIN_WATER ",item.asset," bounds=",bounds," cascade=",water_kind == 2)
				# Large terrain pieces must stream according to their full extent,
				# not just their origin; keep them in individual bound-aware cells.
				var key := "%d_%d" % [floori(bounds.get_center().x/CELL), floori(bounds.get_center().z/CELL)]
				if maxf(bounds.size.x,bounds.size.z) > CELL * 2.0:
					key = "large_%06d" % total
				if not cells.has(key):
					cells[key] = []
				cells[key].append({"mesh":mesh,"transform":t,"bounds":bounds,"label":label})
				total += 1
	if invalid > 0 or total == 0:
		printerr("Bake rejected: invalid inputs=",invalid," meshes=",total)
		quit(1)
		return
	var manifest: Array = []
	var keys := cells.keys()
	keys.sort()
	for key in keys:
		var entries: Array = cells[key]
		var bounds: AABB = entries[0].bounds
		for e in entries:
			bounds = bounds.merge(e.bounds)
		var offset := Vector3(floorf(bounds.get_center().x/CELL)*CELL,0,floorf(bounds.get_center().z/CELL)*CELL)
		var root := Node3D.new()
		root.name = "Chunk_" + String(key)
		var grouped: Dictionary = {}
		var unique: Array = []
		var collision_faces := PackedVector3Array()
		var ground_faces := PackedVector3Array()
		for e in entries:
			var mesh: Mesh = e.mesh
			var t: Transform3D = e.transform
			t.origin -= offset
			var group := str(mesh.get_instance_id())
			if t.basis.determinant() <= 0.0 or _transparent(mesh):
				unique.append({"mesh":mesh,"t":t,"merge":false})
			else:
				if not grouped.has(group):
					grouped[group] = {"mesh":mesh,"transforms":[],"label":e.label}
				grouped[group].transforms.append(t)
			if _solid(String(e.label)):
				var faces := mesh.get_faces()
				var invert := t.basis.determinant() < 0.0
				for i in range(0,faces.size()-2,3):
					if "landscapecomponent" in String(e.label).to_lower():
						ground_faces.append(t * faces[i])
						ground_faces.append(t * faces[i+(2 if invert else 1)])
						ground_faces.append(t * faces[i+(1 if invert else 2)])
					else:
						collision_faces.append(t * faces[i])
						collision_faces.append(t * faces[i+(2 if invert else 1)])
						collision_faces.append(t * faces[i+(1 if invert else 2)])
			source_meshes += 1
		for group in grouped.values():
			var mesh: Mesh = group.mesh
			var transforms: Array = group.transforms
			if transforms.size() == 1:
				unique.append({"mesh":mesh,"t":transforms[0],"merge":true})
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = transforms.size()
			for i in range(transforms.size()):
				mm.set_instance_transform(i,transforms[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			if not _solid(String(group.label)):
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_own(root,node)
			multimesh_count += 1
		# Combine only triangle surfaces with identical material and array format.
		# Preserve non-opaque surfaces, mirrored objects and other topology individually.
		var merge_groups: Dictionary = {}
		for e in unique:
			var mesh: Mesh = e.mesh
			var t: Transform3D = e.t
			if not e.merge or not mesh is ArrayMesh or not _mergeable(mesh):
				_mesh_node(root,mesh,t)
				continue
			for i in range(mesh.get_surface_count()):
				var mat := mesh.surface_get_material(i)
				var id := 0 if mat == null else mat.get_instance_id()
				var group := "%d_%d" % [id,mesh.surface_get_format(i)]
				if not merge_groups.has(group):
					merge_groups[group] = {"material":mat,"parts":[]}
				merge_groups[group].parts.append({"mesh":mesh,"surface":i,"t":t})
		for group in merge_groups.values():
			var parts: Array = group.parts
			if parts.size() == 1:
				var p: Dictionary = parts[0]
				var single := SurfaceTool.new()
				single.append_from(p.mesh,p.surface,p.t)
				single.set_material(group.material)
				_mesh_node(root,single.commit(),Transform3D.IDENTITY)
				continue
			var st := SurfaceTool.new()
			for p in parts:
				st.append_from(p.mesh,p.surface,p.t)
			st.set_material(group.material)
			var combined := st.commit()
			_mesh_node(root,combined,Transform3D.IDENTITY)
			merged_surfaces += parts.size()-1
		if not collision_faces.is_empty():
			var body := StaticBody3D.new()
			_own(root,body)
			var col := CollisionShape3D.new()
			var concave := ConcavePolygonShape3D.new()
			concave.set_faces(collision_faces)
			col.shape = concave
			_own(body,col,root)
		if not ground_faces.is_empty():
			var ground_body := StaticBody3D.new()
			ground_body.collision_layer = 2
			_own(root,ground_body)
			var ground_col := CollisionShape3D.new()
			var ground_shape := ConcavePolygonShape3D.new()
			ground_shape.set_faces(ground_faces)
			ground_shape.backface_collision = true
			ground_col.shape = ground_shape
			_own(ground_body,ground_col,root)
		var scene := PackedScene.new()
		if scene.pack(root) != OK:
			printerr("Pack failed: ",key)
			quit(1)
			return
		var path := OUT + "chunk_" + String(key) + ".scn"
		if ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS) != OK:
			printerr("Save failed: ",path)
			quit(1)
			return
		root.free()
		manifest.append({"path":path,"origin":[offset.x,offset.y,offset.z],"min":[bounds.position.x,bounds.position.z],"max":[bounds.end.x,bounds.end.z]})
		print("Baked ",key," objects=",entries.size())
		cells.erase(key)
	var f := FileAccess.open(OUT+"index.json",FileAccess.WRITE)
	if f == null:
		quit(1)
		return
	f.store_string(JSON.stringify(manifest))
	f.close()
	var report := FileAccess.open(OUT+"report.json",FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify({"chunks":manifest.size(),"source_mesh_instances":source_meshes,"multimesh_batches":multimesh_count,"merged_surfaces_saved":merged_surfaces,"invalid_inputs":invalid}))
		report.close()
	print("CITY_QUARANTINE_PLACEMENTS ",skipped_placements)
	print("FOUNTAIN_STONE_REPORT surfaces=",fountain_stone_surfaces)
	print("FOUNTAIN_REPORT animated=",water_instances," overflow=",overflow_instances)
	print("BAKE_OK chunks=",manifest.size()," source=",source_meshes," batches=",multimesh_count," merged_surfaces_saved=",merged_surfaces)
	quit()

func _transparent(mesh: Mesh) -> bool:
	for i in range(mesh.get_surface_count()):
		var mat := mesh.surface_get_material(i)
		if mat is BaseMaterial3D:
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				return true
		elif mat != null:
			return true
	return false

func _mergeable(mesh: ArrayMesh) -> bool:
	for i in range(mesh.get_surface_count()):
		if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		# Do not merge imported custom streams, skin data, or morph targets.
		var format := mesh.surface_get_format(i)
		if (format & (Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_CUSTOM2 | Mesh.ARRAY_FORMAT_CUSTOM3 | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS)) != 0:
			return false
	return mesh.get_blend_shape_count() == 0

func _water_kind(label: String) -> int:
	var name := label.to_lower()
	for word in ["plazawater_overflow","waterfall","waterstream","water_stream","waterjet","water_jet"]:
		if word in name:
			return 2
	for word in ["plazawater_pools","waterplane","water_surface"]:
		if word in name:
			return 1
	return 0

func _solid(label: String) -> bool:
	if _water_kind(label) > 0:
		return false
	for word in ["flower","sm_grass","ta_grass_","fern","bush","leaves","foliage","skybox","skydome","particle","mist","waterplane","water_surface","plazawater","waterjet","water_jet","waterfall","waterstream","water_stream"]:
		if word in label:
			return false
	return true

func _own(parent: Node, node: Node, owner_node: Node = null) -> void:
	parent.add_child(node)
	node.owner = parent if owner_node == null else owner_node

func _mesh_node(root: Node3D,mesh: Mesh,t: Transform3D) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if mesh.get_surface_count() > 0 and mesh.surface_get_material(0) in [pool_material,cascade_material]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transform = t
	_own(root,node)
