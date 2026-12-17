extends Node3D
# Based on CorpseWar's modular starter and Mixamo retargeting pipeline.
const ROOT := "res://assets/characters/corpsewar/"
var skeleton: Skeleton3D
var uploaded_clips: Dictionary = {}
var target_bones: Dictionary = {}
var target_rest: Dictionary = {}
var frame := Quaternion.IDENTITY
var motion := ""
var motion_time := 0.0
var matched_tracks := 0
var source_ready := false

static func files_available(gender: String) -> bool:
	for part in ["head","shirt","hand","pant","boot"]:
		if not ResourceLoader.exists(ROOT+gender+"/"+String(part)+".glb"):
			return false
	return true

func _find_skeleton(node: Node3D) -> Skeleton3D:
	for child in node.find_children("*","Skeleton3D",true,false):
		return child as Skeleton3D
	return null

func build(gender: String) -> bool:
	if not files_available(gender):
		return false
	var packed := ResourceLoader.load(ROOT+gender+"/head.glb") as PackedScene
	if packed == null:
		return false
	var model := packed.instantiate() as Node3D
	if model == null:
		return false
	add_child(model)
	skeleton = _find_skeleton(model)
	if skeleton == null or skeleton.get_bone_count()<15:
		return false
	for part in ["shirt","hand","pant","boot"]:
		if not _attach(ROOT+gender+"/"+String(part)+".glb",String(part)):
			push_error("CorpseWar starter part missing or incompatible: "+gender+"/"+String(part))
			return false
	var bounds := character_visual_bounds(self)
	if bounds.size.y<0.001 or not bounds.size.is_finite():
		return false
	# Keep original proportions and use the current city test controller's scale.
	var unit_scale := 1.25/bounds.size.y
	scale = Vector3.ONE*unit_scale
	position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*unit_scale
	if ResourceLoader.exists(ROOT+gender+"/hair.glb"):
		if not _attach(ROOT+gender+"/hair.glb","hair"):
			push_warning("CorpseWar hair bind incompatible: "+gender)
	frame = anatomical_frame(skeleton)
	for i in range(skeleton.get_bone_count()):
		target_bones[animation_bone_key(str(skeleton.get_bone_name(i)))] = i
		target_rest[i] = skeleton.get_bone_pose_rotation(i)
	for state in ["idle","walk","run"]:
		if read_uploaded_clip(String(state)).is_empty():
			push_error("CorpseWar animation missing: "+String(state))
			return false
	source_ready = true
	print("CORPSEWAR_AVATAR_READY ",gender," bones=",skeleton.get_bone_count()," parts=5")
	return true

func _attach(path: String, slot: String) -> bool:
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return false
	var source := packed.instantiate() as Node3D
	if source == null:
		return false
	add_child(source)
	var source_rig := _find_skeleton(source)
	if source_rig == null:
		source.free()
		return false
	var mapping: Dictionary = {}
	for i in range(skeleton.get_bone_count()):
		mapping[animation_bone_key(str(skeleton.get_bone_name(i)))] = i
	var pieces: Array[MeshInstance3D] = []
	for child in source.find_children("*","MeshInstance3D",true,false):
		var part := child as MeshInstance3D
		if part.mesh == null or part.skin == null:
			continue
		var skin_copy := part.skin.duplicate() as Skin
		for b in range(skin_copy.get_bind_count()):
			var old_id := skin_copy.get_bind_bone(b)
			var old_name := skin_copy.get_bind_name(b)
			if not old_name.is_empty():
				old_id = source_rig.find_bone(old_name)
			if old_id<0 or old_id>=source_rig.get_bone_count():
				for piece in pieces:
					piece.free()
				source.free()
				return false
			var key := animation_bone_key(str(source_rig.get_bone_name(old_id)))
			var new_id := skeleton.find_bone(source_rig.get_bone_name(old_id))
			if new_id<0:
				new_id = int(mapping.get(key,-1))
			if new_id<0 and key.begins_with("neutral"):
				new_id = int(mapping.get("neutralbone",0))
			if new_id<0:
				for piece in pieces:
					piece.free()
				source.free()
				return false
			var old_rest := source_rig.get_bone_global_rest(old_id)
			var new_rest := skeleton.get_bone_global_rest(new_id)
			skin_copy.set_bind_pose(b,new_rest.affine_inverse()*old_rest*skin_copy.get_bind_pose(b))
			skin_copy.set_bind_bone(b,new_id)
			skin_copy.set_bind_name(b,skeleton.get_bone_name(new_id))
		part.skin = skin_copy
		part.reparent(skeleton,true)
		part.skeleton = part.get_path_to(skeleton)
		part.name = "Starter_"+slot+"_"+str(pieces.size())
		pieces.append(part)
	source.free()
	return not pieces.is_empty()

func animate(state: String, delta: float) -> void:
	if not source_ready:
		return
	# No authored jump clip exists in the source repository. Use idle in air
	# until an actual jump animation is supplied; physics jump is unchanged.
	var key := "idle" if state=="jump" else state
	var data := read_uploaded_clip(key)
	if data.is_empty():
		return
	var clip: Animation = data["clip"]
	if motion != key:
		motion = key
		motion_time = 0.0
	motion_time += delta
	var time := fposmod(motion_time,maxf(0.01,clip.length))
	var tracks: Dictionary = data["tracks"]
	var blend := clampf(delta*18.0,0.0,1.0)
	matched_tracks = 0
	for canonical in target_bones:
		var bone := int(target_bones[canonical])
		var goal: Quaternion = target_rest[bone]
		if tracks.has(canonical):
			var info: Dictionary = tracks[canonical]
			var source_rest: Quaternion = info["rest"]
			var source_global: Quaternion = info["global"]
			var target_global := skeleton.get_bone_global_rest(bone).basis.orthonormalized().get_rotation_quaternion()
			var source_frame: Quaternion = data["anatomical_frame"]
			var axes := target_global.inverse()*frame*source_frame.inverse()*source_global
			var sample := clip.rotation_track_interpolate(int(info["track"]),time)
			var relative := source_rest.inverse()*sample
			goal = (goal*axes*relative*axes.inverse()).normalized()
			matched_tracks += 1
		skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_pose_rotation(bone).slerp(goal,blend))

func character_visual_bounds(node: Node3D, head_only: bool = false) -> AABB:
	var inverse := node.global_transform.affine_inverse()
	var bounds := AABB()
	var found := false
	for child in node.find_children("*","MeshInstance3D",true,false):
		var part := child as MeshInstance3D
		if part.mesh==null or not part.visible or (head_only and not str(part.name).to_lower().contains("head")):
			continue
		var local := inverse*part.global_transform
		var skin_resource := part.skin
		var skeleton := part.get_node_or_null(part.skeleton) as Skeleton3D
		var transforms: Array[Transform3D] = []
		if skin_resource!=null and skeleton!=null:
			skeleton.force_update_all_bone_transforms()
			for bind in range(skin_resource.get_bind_count()):
				var bone := skin_resource.get_bind_bone(bind)
				var bind_name := skin_resource.get_bind_name(bind)
				if not bind_name.is_empty():
					bone=skeleton.find_bone(bind_name)
				var transform := Transform3D.IDENTITY
				if bone>=0 and bone<skeleton.get_bone_count():
					transform=skeleton.get_bone_global_pose(bone)*skin_resource.get_bind_pose(bind)
				transforms.append(transform)
		var part_found := false
		for surface in range(part.mesh.get_surface_count()):
			var arrays := part.mesh.surface_get_arrays(surface)
			if arrays.size()!=Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX]==null:
				continue
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices: Variant=arrays[Mesh.ARRAY_BONES]
			var weights: Variant=arrays[Mesh.ARRAY_WEIGHTS]
			var influence_count := 0
			if not transforms.is_empty() and indices!=null and weights!=null and not vertices.is_empty():
				influence_count=roundi(float(indices.size())/float(vertices.size()))
				if influence_count!=4 and influence_count!=8:
					influence_count=0
				elif weights.size()!=indices.size():
					influence_count=0
			for v in range(vertices.size()):
				var point := vertices[v]
				if influence_count>0:
					var posed := Vector3.ZERO
					var total := 0.0
					for j in range(influence_count):
						var slot := v*influence_count+j
						var bind := int(indices[slot])
						var weight := float(weights[slot])
						if weight>0.0 and bind>=0 and bind<transforms.size():
							posed+=(transforms[bind]*point)*weight
							total+=weight
					if total>0.00001:
						point=posed
				point=local*point
				if not point.is_finite():
					continue
				bounds=bounds.expand(point) if found else AABB(point,Vector3.ZERO)
				found=true
				part_found=true
		if not part_found:
			# Static primitives or headless import fallback.
			var box := local*part.get_aabb()
			if box.size.y>0.00001:
				bounds=bounds.merge(box) if found else box
				found=true
	return bounds


func animation_bone_key(value: String) -> String:
	var key := value.to_lower().replace("mixamorig","").replace("_","").replace(":","").replace(" ","")
	while not key.is_empty() and key.substr(0,1).is_valid_int():
		key=key.substr(1)
	return key

# Infer a common anatomical coordinate frame from the actual bind pose.
# Blender GLB and Mixamo FBX can use different skeleton-space up axes.
func anatomical_frame(rig: Skeleton3D) -> Quaternion:
	var indices: Dictionary={}
	for i in range(rig.get_bone_count()):
		indices[animation_bone_key(str(rig.get_bone_name(i)))]=i
	for key in ["hips","neck","leftarm","rightarm"]:
		if not indices.has(key):
			return Quaternion.IDENTITY
	var up := (rig.get_bone_global_rest(int(indices["neck"])).origin-rig.get_bone_global_rest(int(indices["hips"])).origin).normalized()
	var across := rig.get_bone_global_rest(int(indices["leftarm"])).origin-rig.get_bone_global_rest(int(indices["rightarm"])).origin
	var right := (across-up*across.dot(up)).normalized()
	if right.length_squared()<0.5 or up.length_squared()<0.5:
		return Quaternion.IDENTITY
	return Basis(right,up,right.cross(up).normalized()).orthonormalized().get_rotation_quaternion()

func anatomical_hip_up(rig: Skeleton3D, bone: int) -> Vector3:
	var up := anatomical_frame(rig)*Vector3.UP
	var parent := rig.get_bone_parent(bone)
	if parent>=0:
		up=rig.get_bone_global_rest(parent).basis.inverse()*up
	return up.normalized()

func read_uploaded_clip(key: String) -> Dictionary:
	if uploaded_clips.has(key):
		return uploaded_clips[key]
	if not key in ["idle","walk","run"]:
		return {}
	var path := ROOT+"motion/"+key+".fbx"
	if not ResourceLoader.exists(path):
		uploaded_clips[key]={}
		return {}
	var packed := load(path) as PackedScene
	if packed==null:
		uploaded_clips[key]={}
		return {}
	var source := packed.instantiate()
	var skeleton: Skeleton3D
	for node in source.find_children("*","Skeleton3D",true,false):
		skeleton=node as Skeleton3D
		break
	var clip: Animation
	if is_instance_valid(skeleton):
		for node in source.find_children("*","AnimationPlayer",true,false):
			var ap := node as AnimationPlayer
			for name_value in ap.get_animation_list():
				if name_value=="RESET":
					continue
				var candidate := ap.get_animation(name_value)
				if candidate!=null and (clip==null or candidate.length>clip.length):
					clip=candidate
	if clip==null or not is_instance_valid(skeleton):
		source.free()
		uploaded_clips[key]={}
		return {}
	var source_bones: Dictionary={}
	for i in range(skeleton.get_bone_count()):
		source_bones[animation_bone_key(str(skeleton.get_bone_name(i)))]=i
	var tracks: Dictionary={}
	var hip_track := -1
	var hip_rest := Vector3.ZERO
	var hip_up := Vector3.UP
	for i in range(clip.get_track_count()):
		var path_value := clip.track_get_path(i)
		if path_value.get_subname_count()==0:
			continue
		var name_value := animation_bone_key(str(path_value.get_subname(0)))
		if not source_bones.has(name_value):
			continue
		var bone := int(source_bones[name_value])
		if clip.track_get_type(i)==Animation.TYPE_ROTATION_3D and clip.track_get_key_count(i)>0:
			tracks[name_value]={"track":i,"rest":skeleton.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion(),"global":skeleton.get_bone_global_rest(bone).basis.orthonormalized().get_rotation_quaternion()}
		elif name_value=="hips" and clip.track_get_type(i)==Animation.TYPE_POSITION_3D and clip.track_get_key_count(i)>0:
			hip_track=i
			hip_rest=skeleton.get_bone_rest(bone).origin
			hip_up=anatomical_hip_up(skeleton,bone)
	var data := {}
	if tracks.size()>=12:
		data={"clip":clip,"tracks":tracks,"hip_track":hip_track,"hip_rest":hip_rest,"hip_up":hip_up,"anatomical_frame":anatomical_frame(skeleton)}
		print("CORPSEWAR MOTION ",key," duration=",clip.length," rotation_tracks=",tracks.size())
	source.free()
	uploaded_clips[key]=data
	return data

