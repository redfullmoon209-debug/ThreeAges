extends Node3D
# New city, authored independently of the archived Unreal map.
const Ground = preload("res://clean_city/ground.gdshader")
const Water = preload("res://clean_city/water.gdshader")
const SPAWN := Vector3(0,0.12,14)
const FOUNTAIN_CENTER := Vector3(0,0,0)
const RiverShader = preload("res://clean_city/river.gdshader")
const SkyCloud = preload("res://clean_city/cloud.gdshader")
var mats: Dictionary = {}
var meshes: Dictionary = {}
var batches: Dictionary = {}
var drops: MultiMesh
var clock := 0.0
var building_count := 0
var batch_count := 0
var instance_count := 0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 53021
	_materials()
	_geometry()
	_finish_batches()
	_fountain_drops()
	print("CLEAN_CITY_READY buildings=",building_count," batches=",batch_count," instances=",instance_count)

func _mat(key: String, color: String, rough: float = 0.85) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats[key] = m

func _materials() -> void:
	_mat("stone","bdb8a5")
	_mat("stone_dark","929281")
	_mat("stone_light","d6ccba")
	_mat("plaster","e3d7bd")
	_mat("wood","855a39")
	_mat("wood_dark","392c29")
	_mat("roof","a65a43")
	_mat("roof_ridge","ce875b")
	_mat("gold","c4a36a",0.55)
	_mat("leaf","77a946")
	_mat("leaf_light","76954c")
	_mat("leaf_dark","345e40")
	_mat("bark","74533c")
	_mat("soil","776548")
	_mat("flower","d1a9b7")
	_mat("flower_white","e8d8b8")
	_mat("lantern","bb6443")
	_mat("window","344649")
	_mat("hill","8ab65b")
	_mat("hill_far","92b9a0")
	var ground := ShaderMaterial.new()
	ground.shader = Ground
	mats["ground"] = ground
	var water := ShaderMaterial.new()
	water.shader = Water
	mats["water"] = water
	var drop := StandardMaterial3D.new()
	drop.albedo_color = Color(0.73,0.88,0.91,0.58)
	drop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.roughness = 0.16
	drop.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats["drop"] = drop
	meshes["box"] = BoxMesh.new()
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 24
	cylinder.rings = 1
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	meshes["cylinder"] = cylinder
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 12
	sphere.rings = 6
	meshes["sphere"] = sphere
	meshes["roof"] = _roof_mesh()
	meshes["ring"] = _ring_mesh()
	_mat("fence","9c704b")
	_mat("fence_cap","c6a477")
	_mat("petal","f7d87c")
	_mat("petal_pink","eaa4b2")
	_mat("flower_center","c18a35")

func _roof_mesh() -> ArrayMesh:
	# Sloping four-sided roof with a raised ridge, upturned corners and overhanging eaves.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 10
	for face in range(4):
		var angle := float(face)*PI*0.5
		var outward := Vector3(sin(angle),0,cos(angle))
		var sideways := Vector3(cos(angle),0,-sin(angle))
		for i in range(steps):
			var u := -1.0+2.0*float(i)/float(steps)
			var v := -1.0+2.0*float(i+1)/float(steps)
			var p := outward*0.5+sideways*u*0.5+Vector3.UP*(0.06+0.12*pow(absf(u),4))
			var q := outward*0.5+sideways*v*0.5+Vector3.UP*(0.06+0.12*pow(absf(v),4))
			var mid_p := outward*0.30+sideways*u*0.35+Vector3.UP*0.42
			var mid_q := outward*0.30+sideways*v*0.35+Vector3.UP*0.42
			var top_p := outward*0.09+sideways*u*0.12+Vector3.UP*0.83
			var top_q := outward*0.09+sideways*v*0.12+Vector3.UP*0.83
			for pt in [p,q,mid_p,q,mid_q,mid_p,mid_p,mid_q,top_p,mid_q,top_q,top_p]:
				st.add_vertex(pt)
	st.generate_normals()
	return st.commit()

func _ring_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(64):
		var a := TAU*float(i)/64.0
		var b := TAU*float(i+1)/64.0
		var outer_a := Vector3(cos(a)*0.5,0,sin(a)*0.5)
		var outer_b := Vector3(cos(b)*0.5,0,sin(b)*0.5)
		var inner_a := outer_a*0.87
		var inner_b := outer_b*0.87
		for pt in [inner_a,outer_a,outer_b,inner_a,outer_b,inner_b]:
			st.add_vertex(pt)
	st.generate_normals()
	return st.commit()

func _place(kind: String, material: String, p: Vector3, size: Vector3, angle: float = 0.0) -> void:
	var key := kind+"|"+material
	if not batches.has(key):
		batches[key] = []
	var basis := Basis(Vector3.UP,angle).scaled_local(size)
	batches[key].append(Transform3D(basis,p))
	instance_count += 1

func _box(p: Vector3, size: Vector3, mat: String, angle: float = 0.0) -> void:
	_place("box",mat,p,size,angle)

func _collision(p: Vector3, size: Vector3, angle: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = p
	body.rotation.y = angle
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)

func _geometry() -> void:
	# Reference composition: an open rural settlement, a winding road,
	# a stream on the right, hillside ruins and layered green mountains.
	_terrain()
	_river()
	_bridge(24.0,7.0)
	_bridge(28.0,-28.0)
	# Houses are individually placed, not mirrored in a rigid grid.
	for row in [
		[-12.5, 12.0, 0.20, 0.84, false],
		[-19.0, -3.5, -0.17, 1.02, true],
		[-9.5, -22.0, 0.32, 0.75, false],
		[-34.0, -14.5, 0.48, 1.12, true],
		[12.5, -15.0, -0.21, 0.80, false],
		[41.0, 6.5, -0.43, 1.05, true],
		[44.0, -20.0, 0.37, 0.93, false],
		[-31.0, 29.0, -0.43, 0.88, false],
		[8.5, -40.0, 0.12, 0.96, true],
		[-20.0, -48.0, -0.14, 0.91, false]
	]:
		var x := float(row[0])
		var z := float(row[1])
		var p := Vector3(x,_land_y(x,z),z)
		_building(p,float(row[2]),float(row[3]),bool(row[4]))
		_art("crate",p+Vector3(3.6,0,4.1),1.2,0.16)
	# A low ruined stone arch and a fragment of an old defensive wall.
	_ruins(Vector3(-34,_land_y(-34,-37),-37))
	# Wooden fences frame meadows instead of enclosing the whole city.
	_fence_line(Vector2(-8,9),Vector2(-8,20))
	_fence_line(Vector2(-8,20),Vector2(-25,25))
	_fence_line(Vector2(11,16),Vector2(17,18))
	_fence_line(Vector2(35,12),Vector2(39,18))
	_fence_line(Vector2(-13,-9),Vector2(-25,-8))
	_fence_line(Vector2(-36,-26),Vector2(-46,-20))
	# Warm paper lanterns and strings across the village lanes.
	_lantern_string(Vector3(-11,4.6,-9),Vector3(10,4.8,-9))
	_lantern_string(Vector3(-13,4.8,23),Vector3(12,4.8,23))
	for q in [Vector2(-7,7),Vector2(7,-12),Vector2(13,6),Vector2(35,8),Vector2(-9,-20)]:
		_village_lantern(Vector3(q.x,_land_y(q.x,q.y),q.y))
	# Deliberately leave the path and fountain approaches clear.
	for i in range(62):
		var x := rng.randf_range(-66,66)
		var z := rng.randf_range(-66,65)
		if absf(x)<8.5 or absf(x-_river_x(z))<6.0:
			continue
		if absf(x)<46 and absf(z)<48 and i%3!=0:
			continue
		var y := _land_y(x,z)
		_tree(Vector3(x,y,z),rng.randf_range(0.82,1.7))
	for i in range(110):
		var x := rng.randf_range(-50,54)
		var z := rng.randf_range(-54,48)
		if absf(x)<6.8 or absf(x-_river_x(z))<3.9:
			continue
		var y := _land_y(x,z)
		var role := "flower" if i%3!=0 else "bush"
		_art(role,Vector3(x,y,z),rng.randf_range(0.5,1.25),rng.randf_range(0,TAU))
	for i in range(32):
		var z := rng.randf_range(-68,68)
		var x := _river_x(z)+(1.0 if i%2==0 else -1.0)*rng.randf_range(3.6,5.0)
		var p := Vector3(x,_land_y(x,z),z)
		_art("rock",p,rng.randf_range(0.5,1.8),rng.randf_range(0,TAU))
	# Foreground flower beds for the reference's warm, cheerful look.
	for i in range(28):
		var x := (-1.0 if i%2==0 else 1.0)*rng.randf_range(6.3,10.3)
		var z := rng.randf_range(7,25)
		_art("flower",Vector3(x,_land_y(x,z),z),rng.randf_range(0.5,1.05),rng.randf_range(0,TAU))
	for i in range(16):
		var a := TAU*float(i)/16.0
		var radius := rng.randf_range(91,120)
		_mountain(Vector3(cos(a)*radius,-2,sin(a)*radius),rng.randf_range(28,44),rng.randf_range(16,32),i)
	# Keep the tested fountain centered and walkable, but no paved city plaza.
	_fountain()
	_clouds()
	print("REFERENCE_VILLAGE_READY buildings=",building_count," bridges=2 river=1")

func _river_x(z: float) -> float:
	return 26.0+4.0*sin(z*0.045)+2.0*sin(z*0.11)

func _land_y(x: float,z: float) -> float:
	# Continuous terrain with a central flat gameplay strip and a carved riverbed.
	var y := 0.55*sin(x*0.075)*sin(z*0.08)+0.35*cos(x*0.12+z*0.047)
	var flatten := smoothstep(6.0,16.0,absf(x))
	y *= flatten
	y += 4.1*exp(-pow((x+34.0)/19.0,2)-pow((z+37.0)/21.0,2))
	y += 2.7*exp(-pow((x-47.0)/20.0,2)-pow((z+39.0)/25.0,2))
	var distance := absf(x-_river_x(z))
	y = lerpf(-0.85,y,smoothstep(2.6,6.0,distance))
	return y

func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 96
	var step := 160.0/float(n)
	for iz in range(n):
		for ix in range(n):
			var x := -80.0+float(ix)*step
			var z := -80.0+float(iz)*step
			var a := Vector3(x,_land_y(x,z),z)
			var b := Vector3(x+step,_land_y(x+step,z),z)
			var c := Vector3(x+step,_land_y(x+step,z+step),z+step)
			var d := Vector3(x,_land_y(x,z+step),z+step)
			for p in [a,b,c,a,c,d]:
				st.add_vertex(p)
	st.generate_normals()
	st.index()
	var mesh := st.commit()
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mats["ground"]
	add_child(obj)
	var body := StaticBody3D.new()
	add_child(body)
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	for side in [-1.0,1.0]:
		_collision(Vector3(side*79.5,2,0),Vector3(1,12,160))
		_collision(Vector3(0,2,side*79.5),Vector3(160,12,1))

func _river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(100):
		var z := -80.0+float(i)*1.6
		var z2 := z+1.6
		var x := _river_x(z)
		var x2 := _river_x(z2)
		var a := Vector3(x-3.0,-0.27,z)
		var b := Vector3(x+3.0,-0.27,z)
		var c := Vector3(x2+3.0,-0.27,z2)
		var d := Vector3(x2-3.0,-0.27,z2)
		for p in [a,b,c,a,c,d]:
			st.add_vertex(p)
	st.generate_normals()
	var obj := MeshInstance3D.new()
	obj.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = RiverShader
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)

func _bridge(_x: float,z: float) -> void:
	var x := _river_x(z)
	# Curved wooden footbridge with matching walkable plank collider.
	for i in range(24):
		var t := -1.0+float(i)*2.0/23.0
		var px := x+t*5.3
		var y := 0.22+1.05*(1.0-t*t)
		_box(Vector3(px,y,z),Vector3(0.48,0.15,3.2),"wood")
		_collision(Vector3(px,y,z),Vector3(0.48,0.15,3.2))
		for side in [-1.0,1.0]:
			_box(Vector3(px,y+0.74,z+side*1.53),Vector3(0.51,0.12,0.13),"fence")
			_collision(Vector3(px,y+0.68,z+side*1.53),Vector3(0.51,1.0,0.13))
			if i%4==0 or i==23:
				_box(Vector3(px,y+0.47,z+side*1.53),Vector3(0.17,0.95,0.17),"fence")
	# Low end ramps make the bridge accessible without jumping.
	for side in [-1.0,1.0]:
		var end_x: float = x+float(side)*5.75
		var yy := _land_y(end_x,z)
		_box(Vector3(end_x,yy+0.11,z),Vector3(0.6,0.22,3.2),"wood")
		_collision(Vector3(end_x,yy+0.11,z),Vector3(0.6,0.22,3.2))

func _fence_line(a: Vector2,b: Vector2) -> void:
	var d := b-a
	var count := maxi(1,ceili(d.length()/1.8))
	var angle := atan2(-d.y,d.x)
	for i in range(count+1):
		var p := a.lerp(b,float(i)/float(count))
		var y := _land_y(p.x,p.y)
		_box(Vector3(p.x,y+0.55,p.y),Vector3(0.17,1.1,0.17),"fence")
		_box(Vector3(p.x,y+1.11,p.y),Vector3(0.22,0.12,0.22),"fence_cap")
		if i<count:
			var q := a.lerp(b,(float(i)+0.5)/float(count))
			var yy := _land_y(q.x,q.y)
			for rail in [0.32,0.76]:
				_box(Vector3(q.x,yy+float(rail),q.y),Vector3(d.length()/float(count)+0.04,0.12,0.12),"fence",angle)
			_collision(Vector3(q.x,yy+0.50,q.y),Vector3(d.length()/float(count)+0.04,1.0,0.13),angle)

func _ruins(p: Vector3) -> void:
	# Use real wall/tower meshes where available; the arch is composed of individual stone voussoirs.
	for side in [-1.0,1.0]:
		for j in range(5):
			var v := p+Vector3(side*2.3,0.45+float(j)*0.85,0)
			_box(v,Vector3(1.15,0.82,1.1),"stone",rng.randf_range(-0.06,0.06))
			_collision(v,Vector3(1.15,0.82,1.1))
	for i in range(13):
		var a := PI*float(i)/12.0
		var v := p+Vector3(cos(a)*2.3,4.05+sin(a)*2.3,0)
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.70,0.82,1.1)
		mesh.mesh = box
		mesh.material_override = mats["stone_light"]
		mesh.position = v
		mesh.rotation.z = a-PI*0.5
		add_child(mesh)
		_collision(v,Vector3(0.7,0.8,1.1))
	_art("wall",p+Vector3(7,0,0),8.0,0)
	_art("wall",p+Vector3(-6,0,-2),5.0,0.3)
	_art("rock",p+Vector3(3,0,2),1.7,0.8)

func _village_lantern(p: Vector3) -> void:
	_box(p+Vector3.UP*1.9,Vector3(0.16,3.8,0.16),"wood_dark")
	_box(p+Vector3(0.42,3.70,0),Vector3(0.95,0.13,0.13),"wood")
	_paper_lantern(p+Vector3(0.76,3.19,0),0.48)

func _paper_lantern(p: Vector3,k: float) -> void:
	_place("cylinder","lantern",p,Vector3(k,k*1.35,k))
	_place("cylinder","gold",p+Vector3.UP*k*0.68,Vector3(k*0.90,k*0.12,k*0.90))
	_place("cylinder","gold",p-Vector3.UP*k*0.68,Vector3(k*0.90,k*0.12,k*0.90))

func _lantern_string(a: Vector3,b: Vector3) -> void:
	for i in range(12):
		var t := float(i)/12.0
		var t2 := float(i+1)/12.0
		var p := a.lerp(b,t)-Vector3.UP*(sin(PI*t)*1.1)
		var q := a.lerp(b,t2)-Vector3.UP*(sin(PI*t2)*1.1)
		var diff := q-p
		var obj := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.018
		mesh.bottom_radius = 0.018
		mesh.height = diff.length()
		mesh.radial_segments = 5
		obj.mesh = mesh
		obj.material_override = mats["wood_dark"]
		obj.position = (p+q)*0.5
		obj.quaternion = Quaternion(Vector3.UP,diff.normalized())
		add_child(obj)
		if i%2==1:
			_paper_lantern(p-Vector3.UP*0.42,0.40)

func _mountain(p: Vector3,radius: float,height: float,seed: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var local := RandomNumberGenerator.new()
	local.seed = 8001+seed
	var peak := p+Vector3(local.randf_range(-6,6),height,local.randf_range(-6,6))
	var ring: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for i in range(12):
		var a := TAU*float(i)/12.0
		var r := radius*local.randf_range(0.72,1.18)
		ring.append(p+Vector3(cos(a)*r,0,sin(a)*r))
		mid.append(p+Vector3(cos(a)*r*0.47,height*local.randf_range(0.45,0.70),sin(a)*r*0.47))
	for i in range(12):
		var j := (i+1)%12
		for v in [ring[i],ring[j],mid[i],ring[j],mid[j],mid[i],mid[i],mid[j],peak]:
			st.add_vertex(v)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mats["hill_far" if seed%2==0 else "hill"]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _clouds() -> void:
	# Camera-facing cloud cards are generated from a soft procedural shader.
	for i in range(12):
		var a := TAU*float(i)/12.0
		var node := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2(28.0+rng.randf_range(0,18),10.0+rng.randf_range(0,5))
		node.mesh = mesh
		var material := ShaderMaterial.new()
		material.shader = SkyCloud
		material.set_shader_parameter("seed",float(i)*0.731)
		node.material_override = material
		node.position = Vector3(cos(a)*110,29.0+rng.randf_range(0,16),sin(a)*110)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

func _building(p: Vector3, angle: float, k: float, tall: bool) -> void:
	var role := "house_b" if tall else "house_a"
	var bounds := _art(role,p,12.0*k,angle)
	if bounds.size.length_squared()<=0.0:
		push_error("Curated building missing: "+role)
		return
	building_count += 1
	_box(p-Vector3.UP*0.22,Vector3(bounds.size.x*0.83,0.46,bounds.size.z*0.83),"stone",angle)
	_collision(p+Vector3.UP*minf(bounds.size.y*0.35,2.0),Vector3(bounds.size.x*0.76,minf(bounds.size.y*0.7,4.0),bounds.size.z*0.76),angle)

func _wall(p: Vector3, angle: float) -> void:
	_box(p+Vector3.UP*1.6,Vector3(49,3.2,1.6),"stone",angle)
	_box(p+Vector3.UP*3.27,Vector3(49.5,0.32,2.05),"stone_dark",angle)
	_collision(p+Vector3.UP*1.6,Vector3(49,3.2,1.6),angle)
	var b := Basis(Vector3.UP,angle)
	for i in range(12):
		_box(p+b*Vector3(-22.0+float(i)*4.0,3.65,0),Vector3(1.4,0.50,1.65),"stone_light",angle)

func _gate(p: Vector3, angle: float) -> void:
	var bounds := _art("gate",p,13.0,angle)
	if bounds.size.length_squared()<=0.0:
		push_error("Curated city gate missing")
		return
	var b := Basis(Vector3.UP,angle)
	for x in [-4.9,4.9]:
		_collision(p+b*Vector3(x,2.0,0),Vector3(1.4,4.0,1.6),angle)

func _tree(p: Vector3, scale_factor: float) -> void:
	var role := "tree_a" if scale_factor>=0.9 else "tree_b"
	var bounds := _art(role,p,3.6*scale_factor,rng.randf_range(0,TAU))
	if bounds.size.length_squared()>0.0:
		_collision(p+Vector3.UP*1.2,Vector3(0.42,2.4,0.42))

func _garden(p: Vector3) -> void:
	_place("cylinder","soil",p+Vector3.UP*0.025,Vector3(7.2,0.05,7.2))
	_place("ring","stone_light",p+Vector3.UP*0.08,Vector3(7.6,1,7.6))
	_tree(p+Vector3(-1.2,0,0.5),1.0)
	_tree(p+Vector3(1.8,0,-1.2),0.72)
	for i in range(8):
		var a := TAU*float(i)/8.0
		var v := p+Vector3(cos(a)*2.6,0.02,sin(a)*2.6)
		_art("bush",v,0.85,a)
		if i%2==0:
			_art("flower",v+Vector3(0.22,0,0.2),0.65,a)
	_art("rock",p+Vector3(0,0,2.0),1.5,0)
	_box(p+Vector3(0,0.45,4.1),Vector3(2.5,0.20,0.65),"wood")
	for x in [-0.85,0.85]:
		_box(p+Vector3(x,0.2,4.1),Vector3(0.18,0.40,0.48),"stone_dark")

func _lantern(p: Vector3) -> void:
	if _art("lamp",p,1.2,0).size.length_squared()>0.0:
		return
	_box(p+Vector3.UP*0.18,Vector3(0.65,0.36,0.65),"stone")
	_box(p+Vector3.UP*1.7,Vector3(0.22,3.0,0.22),"wood_dark")
	_place("cylinder","lantern",p+Vector3.UP*3.05,Vector3(0.65,0.76,0.65))
	_place("roof","roof",p+Vector3.UP*3.45,Vector3(1.15,0.52,1.15))

func _cylinder_collision(p: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.position = p
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	body.add_child(col)
	add_child(body)

func _fountain() -> void:
	# Fresh circular limestone basin, independent water surface and new jet simulation.
	_place("cylinder","stone_dark",Vector3(0,0.18,0),Vector3(9.0,0.36,9.0))
	# Solid basin floor at y=0.45, below the water surface at y=0.6525.
	_place("cylinder","stone",Vector3(0,0.39,0),Vector3(8.65,0.12,8.65))
	_cylinder_collision(Vector3(0,0.18,0),4.5,0.36)
	_cylinder_collision(Vector3(0,0.39,0),4.325,0.12)
	_place("cylinder","water",Vector3(0,0.64,0),Vector3(7.70,0.025,7.70))
	_place("ring","stone_light",Vector3(0,0.82,0),Vector3(8.85,1,8.85))
	for i in range(32):
		var a := TAU*float(i)/32.0
		# Matching visible and physical rim segments: no invisible teleport or wall.
		var p := Vector3(cos(a)*4.10,0.50,sin(a)*4.10)
		_box(p,Vector3(0.84,0.64,0.62),"stone",PI*0.5-a)
		_collision(p,Vector3(0.84,0.64,0.62),PI*0.5-a)
	_place("cylinder","stone_light",Vector3(0,1.03,0),Vector3(1.25,0.85,1.25))
	_place("cylinder","stone",Vector3(0,1.60,0),Vector3(0.72,1.10,0.72))
	_place("cylinder","stone_light",Vector3(0,2.15,0),Vector3(3.0,0.32,3.0))
	_place("cylinder","water",Vector3(0,2.33,0),Vector3(2.66,0.025,2.66))
	_place("ring","stone_light",Vector3(0,2.42,0),Vector3(3.08,1,3.08))
	_place("cylinder","stone",Vector3(0,2.65,0),Vector3(0.44,0.62,0.44))
	_place("sphere","gold",Vector3(0,3.02,0),Vector3(0.45,0.45,0.45))
	# Collision for stone pedestal and upper dish, never for water or droplets.
	_cylinder_collision(Vector3(0,1.03,0),0.625,0.85)
	_cylinder_collision(Vector3(0,1.60,0),0.36,1.10)
	_cylinder_collision(Vector3(0,2.15,0),1.50,0.32)
	_cylinder_collision(Vector3(0,2.65,0),0.22,0.62)
	print("FOUNTAIN_PHYSICS_READY floor=0.45 rim=0.82 water=0.6525")

func _finish_batches() -> void:
	for key in batches:
		var parts: PackedStringArray = String(key).split("|")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[parts[0]]
		var transforms: Array = batches[key]
		mm.instance_count = transforms.size()
		for i in range(transforms.size()):
			mm.set_instance_transform(i,transforms[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mats[parts[1]]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		batch_count += 1

func _fountain_drops() -> void:
	drops = MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.mesh = meshes["sphere"]
	drops.instance_count = 144
	var node := MultiMeshInstance3D.new()
	node.multimesh = drops
	node.material_override = mats["drop"]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-5,0,-5),Vector3(10,6,10))
	add_child(node)

func _process(delta: float) -> void:
	clock += delta
	if drops == null:
		return
	for i in range(drops.instance_count):
		var jet := i%12
		var a := TAU*float(jet)/12.0
		var t := fposmod(clock*0.73+float(i/12)/12.0,1.0)
		var radius := 0.24+3.35*t
		var height := lerpf(2.92,0.70,t)+1.65*4.0*t*(1.0-t)
		var p := Vector3(cos(a)*radius,height,sin(a)*radius)
		var direction := Vector3(cos(a)*3.35,-2.22+6.6*(1.0-2.0*t),sin(a)*3.35).normalized()
		var right := Vector3.FORWARD.cross(direction).normalized()
		if right.length_squared()<0.01:
			right = Vector3.RIGHT
		var forward := right.cross(direction).normalized()
		var basis := Basis(right*0.055,direction*0.14,forward*0.055)
		drops.set_instance_transform(i,Transform3D(basis,p))

# Real imported geometry, centered at its own ground level and uniformly scaled.
func _art(role: String, p: Vector3, size: float, angle: float = 0.0) -> AABB:
	var path := "res://clean_city/art/"+role+"/mesh.gltf"
	if not ResourceLoader.exists(path):
		return AABB()
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return AABB()
	var sample := packed.instantiate() as Node3D
	if sample == null:
		return AABB()
	var bounds := AABB()
	var found := false
	for n in sample.find_children("*","MeshInstance3D",true,false):
		var m := n as MeshInstance3D
		var transform := Transform3D.IDENTITY
		var cur: Node = m
		while cur != null:
			if cur is Node3D:
				transform = (cur as Node3D).transform * transform
			if cur == sample:
				break
			cur = cur.get_parent()
		var bb: AABB = transform * m.get_aabb()
		bounds = bounds.merge(bb) if found else bb
		found = true
	if not found or maxf(bounds.size.x,bounds.size.z)<0.01:
		sample.free()
		return AABB()
	var factor := size/maxf(bounds.size.x,bounds.size.z)
	var wrapper := Node3D.new()
	wrapper.position = p
	wrapper.rotation.y = angle
	wrapper.scale = Vector3.ONE*factor
	add_child(wrapper)
	var anchor := Node3D.new()
	anchor.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	wrapper.add_child(anchor)
	anchor.add_child(sample)
	for n in sample.find_children("*","MeshInstance3D",true,false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if role in ["house_a","house_b","gate","tower","shrine","wall"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return AABB(Vector3.ZERO,bounds.size*factor)


func _ramp(p: Vector3, dimensions: Vector3, angle: float) -> void:
	var body := StaticBody3D.new()
	body.position = p
	body.rotation.x = angle
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mats["stone_light"]
	body.add_child(obj)
	add_child(body)
