extends Node3D
# New city, authored independently of the archived Unreal map.
const Ground = preload("res://clean_city/ground.gdshader")
const Water = preload("res://clean_city/water.gdshader")
const SPAWN := Vector3(0,0.12,14)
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
	_mat("stone","b7b1a1")
	_mat("stone_dark","777b76")
	_mat("stone_light","d6ccba")
	_mat("plaster","e3d7bd")
	_mat("wood","694237")
	_mat("wood_dark","392c29")
	_mat("roof","345353")
	_mat("roof_ridge","587775")
	_mat("gold","c4a36a",0.55)
	_mat("leaf","537a43")
	_mat("leaf_light","76954c")
	_mat("leaf_dark","345e40")
	_mat("bark","74533c")
	_mat("soil","776548")
	_mat("flower","d1a9b7")
	_mat("flower_white","e8d8b8")
	_mat("lantern","bb6443")
	_mat("window","344649")
	_mat("hill","638064")
	_mat("hill_far","829d91")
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
	# 160m city district, expandable beyond this first playable section.
	_box(Vector3(0,-0.15,0),Vector3(160,0.30,160),"ground")
	_collision(Vector3(0,-0.15,0),Vector3(160,0.30,160))
	for side in [-1.0,1.0]:
		_collision(Vector3(side*79.5,2,0),Vector3(1,4,160))
		_collision(Vector3(0,2,side*79.5),Vector3(160,4,1))
	# Radial avenue borders and a square stone plaza.
	for i in range(4):
		var angle := float(i)*PI*0.5
		var f := Vector3(sin(angle),0,cos(angle))
		var s := Vector3(cos(angle),0,-sin(angle))
		for side in [-1.0,1.0]:
			_box(f*37.5+s*4.5+Vector3.UP*0.06,Vector3(0.45,0.12,43),"stone_light",angle)
			_box(s*17.4+f*13.7+Vector3.UP*0.04,Vector3(0.32,0.08,7),"stone_dark",angle)
		_gate(f*59,angle)
		for j in [-1.0,1.0]:
			_wall(f*59+s*j*34,angle)
	# Separate residential and service buildings from the central avenue.
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:
			var p := Vector3(sx*28,0,sz*23)
			_building(p,PI*0.5 if sx<0 else -PI*0.5,1.0,false)
			_building(Vector3(sx*43,0,sz*40),0.0 if sz<0 else PI,1.12,true)
			_garden(Vector3(sx*12,0,sz*27))
			_garden(Vector3(sx*35,0,sz*9))
	# Main hall beyond the north gate avenue, aligned with the city axis.
	_building(Vector3(0,0,-48),0,1.30,true)
	for i in range(8):
		var a := TAU*float(i)/8.0+PI/8.0
		var p := Vector3(cos(a)*20.5,0,sin(a)*20.5)
		_lantern(p)
	# Mountain silhouettes beyond the playable grounds.
	for i in range(28):
		var a := TAU*float(i)/28.0
		var radius := rng.randf_range(88,125)
		_place("sphere","hill_far",Vector3(cos(a)*radius,-5,sin(a)*radius),Vector3(rng.randf_range(35,63),rng.randf_range(20,46),rng.randf_range(30,52)))
	for i in range(20):
		var a := TAU*float(i)/20.0+0.12
		_place("sphere","hill",Vector3(cos(a)*84,-5,sin(a)*84),Vector3(25,rng.randf_range(14,24),25))
	_fountain()

func _building(p: Vector3, angle: float, k: float, tall: bool) -> void:
	building_count += 1
	var width := 11.0*k
	var depth := 8.0*k
	var height := 4.0*k
	var basis := Basis(Vector3.UP,angle)
	_box(p+Vector3.UP*0.20,Vector3(width+1.7,0.4,depth+1.7),"stone_dark",angle)
	_box(p+Vector3.UP*0.45,Vector3(width+1.0,0.20,depth+1.0),"stone_light",angle)
	_box(p+Vector3.UP*(0.55+height*0.5),Vector3(width,height,depth),"plaster",angle)
	_collision(p+Vector3.UP*(0.55+height*0.5),Vector3(width,height,depth),angle)
	for x in [-0.46,-0.15,0.15,0.46]:
		for z in [-0.51,0.51]:
			var v := p+basis*Vector3(x*width,0,z*depth)
			_box(v+Vector3.UP*(0.55+height*0.5),Vector3(0.35*k,height+0.2,0.35*k),"wood",angle)
	for z in [-0.51,0.51]:
		for x in [-0.31,0.31]:
			var v := p+basis*Vector3(x*width,2.6*k,z*depth)
			_box(v,Vector3(1.7*k,1.65*k,0.14),"wood_dark",angle)
			_box(v+basis*Vector3(0,0,z*0.25),Vector3(1.35*k,1.30*k,0.13),"window",angle)
			for bar in [-0.38,0.0,0.38]:
				_box(v+basis*Vector3(bar*k,0,z*0.42),Vector3(0.10,1.35*k,0.12),"gold",angle)
		var door := p+basis*Vector3(0,1.65*k,z*depth)
		_box(door,Vector3(1.9*k,2.65*k,0.22),"wood_dark",angle)
		_box(door+basis*Vector3(0,0.04,z*0.40),Vector3(0.12,2.55*k,0.16),"gold",angle)
	for x in [-0.50,0.50]:
		for z in [-0.42,0.0,0.42]:
			_box(p+basis*Vector3(x*width,0.55+height*0.5,z*depth),Vector3(0.30*k,height,0.30*k),"wood",angle)
	_box(p+Vector3.UP*(height+0.52),Vector3(width+0.7,0.35,depth+0.7),"wood_dark",angle)
	_place("roof","roof",p+Vector3.UP*(height+0.68),Vector3(width+3.0*k,2.9*k,depth+3.0*k),angle)
	_box(p+Vector3.UP*(height+2.94*k),Vector3(width*0.26,0.23*k,0.40*k),"roof_ridge",angle)
	if tall:
		_box(p+Vector3.UP*(height+2.35*k),Vector3(width*0.43,1.25*k,depth*0.46),"wood",angle)
		_place("roof","roof",p+Vector3.UP*(height+3.03*k),Vector3(width*0.62,1.65*k,depth*0.67),angle)
		_box(p+Vector3.UP*(height+4.45*k),Vector3(width*0.13,0.18,0.32),"gold",angle)
	for x in [-1.0,1.0]:
		var pos := p+basis*Vector3(x*width*0.44,0,depth*0.65)
		_place("cylinder","lantern",pos+Vector3.UP*2.7,Vector3(0.52,0.78,0.52))
		_box(pos+Vector3.UP*3.15,Vector3(0.61,0.10,0.61),"gold")

func _wall(p: Vector3, angle: float) -> void:
	_box(p+Vector3.UP*1.6,Vector3(49,3.2,1.6),"stone",angle)
	_box(p+Vector3.UP*3.27,Vector3(49.5,0.32,2.05),"stone_dark",angle)
	_collision(p+Vector3.UP*1.6,Vector3(49,3.2,1.6),angle)
	var b := Basis(Vector3.UP,angle)
	for i in range(12):
		_box(p+b*Vector3(-22.0+float(i)*4.0,3.65,0),Vector3(1.4,0.50,1.65),"stone_light",angle)

func _gate(p: Vector3, angle: float) -> void:
	var b := Basis(Vector3.UP,angle)
	for x in [-4.6,4.6]:
		var v := p+b*Vector3(x,0,0)
		_box(v+Vector3.UP*2.6,Vector3(1.9,5.2,2.2),"stone",angle)
		_box(v+Vector3.UP*5.0,Vector3(2.35,0.45,2.65),"wood",angle)
		_collision(v+Vector3.UP*2.6,Vector3(1.9,5.2,2.2),angle)
	_box(p+Vector3.UP*5.2,Vector3(11.8,0.9,2.5),"wood_dark",angle)
	_box(p+Vector3.UP*6.0,Vector3(7.0,1.1,2.4),"wood",angle)
	_place("roof","roof",p+Vector3.UP*6.50,Vector3(13.7,2.6,5.6),angle)
	_box(p+Vector3.UP*8.55,Vector3(3.2,0.23,0.45),"gold",angle)

func _tree(p: Vector3, scale_factor: float) -> void:
	_place("cylinder","bark",p+Vector3.UP*1.7*scale_factor,Vector3(0.52,3.4,0.52)*scale_factor)
	_collision(p+Vector3.UP*1.6*scale_factor,Vector3(0.5,3.2,0.5)*scale_factor)
	for i in range(7):
		var a := TAU*float(i)/7.0
		var r := 0.85 if i<6 else 0.0
		var pos := p+Vector3(cos(a)*r,3.3+0.42*cos(a),sin(a)*r)*scale_factor
		_place("sphere",["leaf","leaf_light","leaf_dark"][i%3],pos,Vector3(2.9,1.7,2.8)*scale_factor)

func _garden(p: Vector3) -> void:
	_place("cylinder","soil",p+Vector3.UP*0.08,Vector3(7.2,0.16,7.2))
	_place("ring","stone_light",p+Vector3.UP*0.16,Vector3(7.6,1,7.6))
	_tree(p+Vector3(-1.2,0,0.5),1.0)
	_tree(p+Vector3(1.8,0,-1.2),0.72)
	for i in range(18):
		var a := TAU*float(i)/18.0
		var v := p+Vector3(cos(a)*2.6,0.34,sin(a)*2.6)
		_place("sphere","leaf_dark",v,Vector3(0.70,0.55,0.70))
		_place("sphere","flower" if i%3==0 else "flower_white",v+Vector3.UP*0.28,Vector3(0.32,0.23,0.32))
	_box(p+Vector3(0,0.45,4.1),Vector3(2.5,0.20,0.65),"wood")
	for x in [-0.85,0.85]:
		_box(p+Vector3(x,0.2,4.1),Vector3(0.18,0.40,0.48),"stone_dark")

func _lantern(p: Vector3) -> void:
	_box(p+Vector3.UP*0.18,Vector3(0.65,0.36,0.65),"stone")
	_box(p+Vector3.UP*1.7,Vector3(0.22,3.0,0.22),"wood_dark")
	_place("cylinder","lantern",p+Vector3.UP*3.05,Vector3(0.65,0.76,0.65))
	_place("roof","roof",p+Vector3.UP*3.45,Vector3(1.15,0.52,1.15))

func _fountain() -> void:
	# Fresh circular limestone basin, independent water surface and new jet simulation.
	_place("cylinder","stone_dark",Vector3(0,0.18,0),Vector3(9.0,0.36,9.0))
	_place("cylinder","stone",Vector3(0,0.42,0),Vector3(8.65,0.42,8.65))
	_place("cylinder","water",Vector3(0,0.64,0),Vector3(7.70,0.025,7.70))
	_place("ring","stone_light",Vector3(0,0.82,0),Vector3(8.85,1,8.85))
	for i in range(32):
		var a := TAU*float(i)/32.0
		var p := Vector3(cos(a)*4.05,0.47,sin(a)*4.05)
		_box(p,Vector3(0.92,0.65,0.52),"stone",PI*0.5-a)
		_collision(p,Vector3(0.96,0.85,0.58),PI*0.5-a)
	_place("cylinder","stone_light",Vector3(0,1.03,0),Vector3(1.25,0.85,1.25))
	_place("cylinder","stone",Vector3(0,1.60,0),Vector3(0.72,1.10,0.72))
	_place("cylinder","stone_light",Vector3(0,2.15,0),Vector3(3.0,0.32,3.0))
	_place("cylinder","water",Vector3(0,2.33,0),Vector3(2.66,0.025,2.66))
	_place("ring","stone_light",Vector3(0,2.42,0),Vector3(3.08,1,3.08))
	_place("cylinder","stone",Vector3(0,2.65,0),Vector3(0.44,0.62,0.44))
	_place("sphere","gold",Vector3(0,3.02,0),Vector3(0.45,0.45,0.45))
	_collision(Vector3(0,1.5,0),Vector3(1.2,3,1.2))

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
