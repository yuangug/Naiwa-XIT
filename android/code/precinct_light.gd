extends RefCounted
# Oriented to the campus survey. Capture the nearest facade in normal play only.
# The sandbox uses sky reflection and screen space reflections because the scene
# may change while a cube capture is in flight.
const EAST=Vector3(.822144041,0.,-.569279523)
const NORTH=Vector3(-.569279523,0.,-.822144041)
const ORIGIN=Vector3(-93.129,0.,73.4)
# location in the library frame, size and height of the parallax box
const BOXES=[
	[-28.,-41.,4.6,54.,17.,26.,7.1],
	[23.,-41.,5.6,53.,18.,26.,7.1],
	[-70.,.4,7.3,31.,22.,79.,9.2],
	[74.3,-12.,7.45,41.,37.,48.,14.1],
	[74.3,21.,6.6,41.,37.,41.,14.1],
	[18.,-10.47,2.42,84.,11.,31.,4.2],
	[150.4,81.48,4.7,86.,33.,39.,10.4],
	[155.,101.3,3.9,55.,26.,28.,9.4],
	[114.,96.,20.7,76.,15.,22.,19.8],
	[-79.83,105.21,4.36,42.,26.,58.,6.12],
	[-114.46,80.63,4.84,68.,26.,41.,7.03],
	[-99.4,193.1,3.84,48.,23.,36.,5.4],
	[-146.86,202.95,4.13,55.,22.,35.,5.38],
	[-201.35,202.56,4.9,58.,22.,33.,5.68],
	[-249.94,99.6,3.67,39.,24.,42.,5.2],
	[-343.91,240.91,-4.03,48.,21.,31.,-2.05]
]
var active:=-1
var ready_count:=0
var last_check:=Vector3.INF
var targets=[]
var cache={}
var store:FileAccess
func invalidate():
	last_check=Vector3.INF
	if active>=0:
		for mat in targets:mat.set_shader_parameter("view_origin",Vector4.ZERO)
	active=-1

func load_panorama(hour:int,idx:int):
	var id=hour*BOXES.size()+idx
	if cache.has(id):return cache[id]
	if not store:
		store=FileAccess.open("res://zz_probe.dat",FileAccess.READ)
		if not store or store.get_32()!=BOXES.size() or store.get_32()!=4:
			push_error("Invalid courtyard probe pack")
			return null
	store.seek(8+8*id)
	var offset=store.get_32()
	var size=store.get_32()
	store.seek(8+BOXES.size()*32+offset)
	var img=Image.new()
	if img.load_jpg_from_buffer(store.get_buffer(size))!=OK:
		push_error("Invalid reflection image")
		return null
	img.generate_mipmaps()
	if cache.size()>=3:cache.erase(cache.keys()[0])
	cache[id]=ImageTexture.create_from_image(img)
	return cache[id]

func near_camera(world,eye:Vector3):
	if world.quality<1 or world.party or world.up_in_air or DisplayServer.get_name()=="headless":
		if active>=0:invalidate()
		return
	if eye.distance_squared_to(last_check)<7.5:return
	last_check=eye
	var delta=eye-ORIGIN
	var p=Vector3(delta.dot(EAST),delta.y,delta.dot(NORTH))
	var desired=-1
	var best=1.26
	if p.y<54. and p.y> -14. and p.z> -89. and p.z<280. and p.x> -389. and p.x<242.:
		for j in BOXES.size():
			var r=BOXES[j]
			var span=(p-Vector3(r[0],r[6],r[1])).abs()/(Vector3(r[3],r[4],r[5])*.5+Vector3(12.,5.,12.))
			var rate=maxf(span.x,maxf(span.y,span.z))+.1*span.length()-(.186 if j==active else 0.)
			if rate<best:
				best=rate
				desired=j
	if active==desired:return
	invalidate()
	last_check=eye
	active=desired
	if active==-1:return
	var a=BOXES[active]
	var tex=load_panorama(world.time_id,active)
	if not tex:
		active=-1
		return
	var at=ORIGIN+EAST*a[0]+NORTH*a[1]+Vector3.UP*a[2]
	var gain=[.876,.814,.788,.934][world.time_id]
	targets=[world.lm[0],world.lm[1]]
	for mat in targets:
		mat.set_shader_parameter("campus_view",tex)
		mat.set_shader_parameter("view_extent",Vector4(a[3]*.5,a[4]*.5,a[5]*.5,a[6]-a[2]))
		mat.set_shader_parameter("view_origin",Vector4(at.x,at.y,at.z,gain))
	ready_count+=1
	if ready_count<=3:print("CAMPUS_PROBE ",active," ",world.time_id," ",tex.get_width())
