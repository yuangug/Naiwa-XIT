extends Node3D

const DRIVE=1|32|64|8192
const GRID=92.
var world
var mat
var tiles={}
var index={}
var map_data={}
var street=""
var lane_distance=10000.
var last=Vector3(0.,-900.,0.)
var signs=[]
var night=false
var count=0
var cycle=0
var gates=[]
var roads=[]
var area=PackedVector2Array()

func build(w):
	world=w
	mat=w.sh("district")
	mat.set_shader_parameter("turf",load("res://art/grass_path_2_color.jpg"))
	mat.set_shader_parameter("surf",load("res://art/asphalt_02_color.jpg"))
	mat.set_shader_parameter("bumps",load("res://art/asphalt_02_normal.jpg"))
	var ext=w.json("phone_district")
	for item in w.json("district"):
		var mesh=MeshInstance3D.new()
		w.space.register_city(mesh,item.key,ext[item.key],int(item.level))
		mesh.material_override=mat
		var layer=int(item.level)
		mesh.name=item.key
		if layer==1:
			mesh.visibility_range_end=481.
			mesh.visibility_range_end_margin=32.
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif layer==2:
			mesh.visibility_range_end=328.
			mesh.visibility_range_end_margin=24.
		elif int(item.mask)&(32|64):
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
		if int(item.mask):
			var mask=int(item.mask)
			if not tiles.has(mask):
				var body=StaticBody3D.new()
				body.name="Streets" if mask==DRIVE else "Outer_"+str(mask)
				body.collision_layer=mask
				body.collision_mask=0
				add_child(body)
				tiles[mask]=body
			var shape=CollisionShape3D.new()
			shape.shape=load(w.DIR+item.key+"_hit.res")
			tiles[mask].add_child(shape)
		count+=int(item.tris)
	if FileAccess.file_exists(w.DIR+"roads.json"):
		map_data=w.json("roads")
		gates=map_data.gates
		for pair in map_data.site:area.append(Vector2(pair[0],pair[1]))
		for road in map_data.lines:
			var points=PackedVector3Array()
			for pair in road.p:points.append(Vector3(pair[0],pair[1],pair[2]))
			var key=roads.size()
			roads.append([road.n,points,road.w,road.o,road.t])
			for i in range(1,points.size()):
				var mid=(points[i]+points[i-1])*.5
				var cell=grid(mid)
				if not index.has(cell):index[cell]=[]
				index[cell].append(Vector2i(key,i))
	lights(w.time_id)
	print("DISTRICT ",count," triangles / ",roads.size()," road sections")

func lights(i):
	night=i==3
	mat.set_shader_parameter("night",1. if night else 0.)
	mat.set_shader_parameter("damp",.65 if night else .3 if i==2 else 0.)

static func grid(p):
	return Vector2i(floori(p.x/GRID),floori(p.z/GRID))

func inside(p):
	if absf(p.x)>760. or absf(p.z)>517.:return false
	return area.is_empty() or Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),area)

func nearest(p,dir=Vector2.ZERO,range_cells=1,recover=false):
	var out=[]
	var cell=grid(p)
	var flat=Vector2(p.x,p.z)
	var shortest=100000.
	var candidate=null
	for x in range(-range_cells,range_cells+1):
		for y in range(-range_cells,range_cells+1):
			var key=cell+Vector2i(x,y)
			if not index.has(key):continue
			for row in index[key]:
				var road=roads[row.x]
				var a=road[1][row.y-1];var b=road[1][row.y]
				var start=Vector2(a.x,a.z);var diff=Vector2(b.x,b.z)-start
				var length=diff.length_squared()
				if length<.02:continue
				var t=clampf((flat-start).dot(diff)/length,0.,1.)
				var at=start+t*diff
				var h=lerpf(a.y,b.y,t)
				var score=flat.distance_to(at)
				if absf(p.y-h)<24. or recover:score+=1.62*absf(h-p.y)
				if not recover:
					if score<shortest:
						shortest=score;candidate=[road[0],score,road[2],road[4]]
					continue
				var heading=diff.normalized()
				if not road[3] and dir.dot(heading)<0.:heading=-heading
				var yaw=atan2(heading.x,-heading.y)
				out.append([score,at,yaw,h])
	if recover:return out
	return candidate

func follow(p):
	if last.distance_squared_to(p)<9.:return
	last=p
	street=""
	lane_distance=10000.
	if inside(p):return
	var candidate=nearest(p)
	if candidate!=null:
		lane_distance=candidate[1]
		if lane_distance<maxf(53.,candidate[2]*2.):
			street=candidate[0]
			if street.is_empty():street="校外道路"

var street_trees=0
var citylights=[]
func verge(rows):
	var city=world.json("streetlife")
	var species=[]
	for i in 3:
		species.append({"name":"tree_verge"+str(i),"id":12+i,"poses":[]})
	var i=0
	for tree in city.trees:
		i+=1
		var r=Vector2(tree[0],tree[1])
		if r.length_squared()>860.*860. and i%4!=0:continue
		var s=tree[3]*.112
		species[int(tree[4])].poses.append([tree[0],tree[2],-tree[1],fmod(1.7152*i,6.28),s*.908,s,s*.873])
		street_trees+=1
	for item in species:rows.append(item)
	for p in city.lamps:
		citylights.append(Vector3(p[0],p[1]-.271,-p[2]))
	print("STREET_CANOPY ",street_trees," / ",citylights.size()," luminous fixtures")
