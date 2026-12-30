extends RefCounted
# Gameplay values are deliberately tuned for short, 12-player matches.
const NAMES=["M4A1","AK-47","MP5","M870","M700","G36C","弹药包","防弹衣","急救包"]
const CLASS=["突击步枪","突击步枪","冲锋枪","泵动霰弹枪","栓动狙击枪","短突击步枪"]
const MAG=[30,30,32,6,5,20]
const COOLDOWN=[.108,.142,.079,.838,1.36,.184]
const RELOAD=[1.64,1.93,1.38,2.22,2.48,1.96]
const DMG=[23.,29.,16.,14.,88.,35.]
const RANGE=[154.,132.,72.,44.,260.,190.]
const KICK=[.0105,.0178,.0074,.034,.042,.019]
const CONE=[.009,.013,.017,.068,.012,.010]
const COLORS=["#90dfbe","#f0b684","#91caff","#ff9877","#d2a3fe","#ffcf74","#80e3ce","#8bb5fe","#ff867c"]
const NOSE=[.83,.86,.60,.91,1.22,.86]
const STEEL=Color("#30383e")
const GRAPHITE=Color("#22272b")
const LIGHT=Color("#5d686c")
const GRIP=Color("#181d20")
const WALNUT=Color("#934b24")
const WOOD=Color("#b05e2c")
const OCHRE=Color("#ab8c5c")
const KHAKI=Color("#625f3c")
const GOLD=Color("#d1ab68")
const AQUA=Color("#409497")
var mesh_cache=[]
var st
var steel=ShaderMaterial.new()
var detail=0
var ridge=0.
var pieces={}
var ready_view=false
func _init():
	var grain=Image.create(128,128,false,Image.FORMAT_RGB8)
	var local_rng=RandomNumberGenerator.new();local_rng.seed=214803
	var noise=FastNoiseLite.new()
	noise.seed=912;noise.frequency=.075
	for j in 128:
		for i in 128:grain.set_pixel(i,j,Color(local_rng.randf(),local_rng.randf(),.5+.42*noise.get_noise_2d(i,j)))
	grain.generate_mipmaps()
	steel.shader=preload("res://code/br_metal.gdshader")
	steel.set_shader_parameter("grain",ImageTexture.create_from_image(grain))
	for i in 9:mesh_cache.append(build_model(i))
func part(id,i):
	detail=i
	if not pieces.has(id*4+i):pieces[id*4+i]=build_model(id)
	var item=MeshInstance3D.new()
	item.mesh=pieces[id*4+i]
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	detail=0
	return item
func finish(c):
	if c==GRIP or c==KHAKI.darkened(.6):return 1.
	if c==WALNUT or c==WOOD:return 2.
	if c==AQUA:return 3.
	if c==OCHRE or c==KHAKI or c==GOLD:return 4.
	if c.r>.82 and c.g<.36:return 5.
	return .0
func instance(id):
	var part=MeshInstance3D.new()
	part.mesh=mesh_cache[id]
	return part
func tri(a,b,c,tint):
	var normal=(b-a).cross(c-a).normalized()
	var uv=Vector2(finish(tint),ridge)
	for p in [a,c,b]:
		st.set_uv(uv);st.set_color(tint);st.set_normal(normal);st.add_vertex(p)
func quad(a,b,c,d,color):
	tri(a,b,c,color);tri(a,c,d,color)
# Join bevelled sections along the local barrel axis. Lengths are in scene units.
func strip(parts,mat,rounds=0,vertical=false):
	var rings=[]
	for a in parts:
		var row=[]
		var x=a[4] if a.size()>4 else 0.
		if rounds>0:
			for s in rounds:
				var ang=TAU*s/rounds
				row.append(Vector3(x+cos(ang)*a[2]*.5,a[1]+sin(ang)*a[3]*.5,-a[0]))
		else:
			for v in [[1.,-.71],[1.,.71],[.73,1.],[-.73,1.],[-1.,.71],[-1.,-.71],[-.73,-1.],[.73,-1.]]:
				row.append(Vector3(x+v[0]*a[2]*.5,a[1]+v[1]*a[3]*.5,-a[0]))
		if vertical:
			for i in row.size():row[i]=Vector3(row[i].x,-row[i].z,row[i].y)
		rings.append(row)
	var count=rings[0].size()
	for i in count:
		var j=(i+1)%count
		for r in range(1,rings.size()):
			var a=rings[r-1];var b=rings[r]
			ridge=1. if rounds==0 and i%2==1 else 0.
			quad(a[i],b[i],b[j],a[j],mat)
	ridge=.0
	for j in range(1,count-1):
		tri(rings[0][0],rings[0][j+1],rings[0][j],mat)
		tri(rings[-1][0],rings[-1][j],rings[-1][j+1],mat)
func bar(z,y,l,w,h,col,x=0.):
	var d=minf(l*.17,minf(minf(w,h)*.085,.0028))
	var a=z-l*.5;var b=z+l*.5
	if max(l,h)<.052 or d<.00085:
		strip([[a,y,w,h,x],[b,y,w,h,x]],col)
	else:
		strip([[a,y,w-2*d,h-2*d,x],[a+d,y,w,h,x],[b-d,y,w,h,x],[b,y,w-2*d,h-2*d,x]],col)
func tube(a,b,y,d,col,r=12,x=0.):
	strip([[a,y,d,d,x],[b,y,d,d,x]],col,maxi(20,r))
func grip(z,y,w,h,sweep,col,x=0.,length=.06):
	strip([[z-length*.5,y,w,h,x],[z+length*.5,y+sweep,w,h,x]],col)
func side_pin(z,y,x,d,c):
	for dir in [-1.,1.]:bar(z,y,d,.006,d,c,x*dir)
func optic(z,long_scope):
	for t in [-.055,.055]:
		bar(z+t,.108,.036,.061,.046,GRAPHITE)
		bar(z+t,.092,.053,.081,.019,STEEL)
	if long_scope:
		strip([[z-.194,.162,.091,.091],[z-.18,.162,.089,.089],[z-.113,.162,.086,.086],[z-.089,.162,.053,.053],[z+.130,.162,.053,.053],[z+.193,.162,.105,.105],[z+.246,.162,.105,.105]],GRAPHITE,16)
		tube(z-.193,z-.184,.162,.096,LIGHT,16)
		tube(z-.198,z-.195,.162,.079,AQUA,16)
		tube(z+.239,z+.254,.162,.112,STEEL,16)
		tube(z+.254,z+.256,.162,.09,AQUA,16)
		bar(z,.193,.062,.067,.065,STEEL)
		bar(z,.229,.058,.059,.014,GRAPHITE)
		bar(z,.164,.06,.11,.046,STEEL)
		for w in [-.12,-.081,.073,.218]:tube(z+w,z+w+.012,.162,.072 if w<.1 else .111,LIGHT)
	else:
		bar(z,.124,.124,.075,.05,GRAPHITE)
		for i in [-.038,.038]:bar(z,.177,.086,.012,.085,STEEL,i)
		bar(z,.217,.086,.084,.012,STEEL)
		bar(z,.182,.008,.059,.061,AQUA)
		bar(z-.009,.182,.009,.008,.008,Color("#f4492d"))
func build_model(id):
	st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if id<=5:gun(id)
	else:pack(id)
	var built=st.commit()
	built.surface_set_material(0,steel)
	return built
func gun(id):
	var pump=id==3
	var sniper=id==4
	var shorty=id==2
	var ak=id==1
	var fde=id==5
	var wood=ak or pump
	var primary=WALNUT if wood else KHAKI if sniper else OCHRE if fde else STEEL
	var rear=-.412 if not shorty else -.289
	var nose=NOSE[id]
	if detail==2:
		if pump:
			tube(.0,.086,.0,.032,Color("#98342a"))
			tube(.0,.017,.0,.035,GOLD)
		else:magazine(id)
		return
	if detail==3:
		moving(id)
		return
	if detail==0:moving(id)
	# Butt, cheek riser and rubber end.
	if id==0:
		tube(rear,-.018,.014,.065,STEEL)
		strip([[rear,-.018,.087,.161],[rear+.084,-.014,.085,.152],[-.155,.012,.085,.096]],GRAPHITE)
		bar(-.295,.038,.226,.093,.045,LIGHT)
		grip(-.296,-.07,.048,.036,.052,GRAPHITE,0.,.141)
	elif wood or shorty:
		strip([[rear,-.066,.074,.14],[rear+.105,-.056,.086,.144],[-.128,-.007,.073,.072],[-.047,.002,.068,.096]],primary)
		if wood:
			for i in range(3):bar(-.321,-.05+.013*i,.122,.088,.004,WOOD)
	else:
		strip([[rear,-.018,.096,.145],[rear+.073,-.012,.086,.138],[-.218,.004,.083,.092],[-.054,.013,.086,.09]],primary)
		bar(-.302,.053,.201,.1,.039,GRAPHITE)
		if sniper:
			bar(-.247,-.086,.243,.079,.04,KHAKI)
			bar(-.156,-.051,.047,.078,.116,primary)
		else:bar(-.167,.012,.058,.093,.111,STEEL)
	bar(rear-.011,-.055 if wood or shorty else -.021,.031,.09,.162,GRIP)
	# Action, grip, guard, side plates.
	bar(.095,.016,.33,.087,.112,primary if fde or sniper else STEEL)
	bar(.101,.05,.337,.092,.048,LIGHT if shorty else GRAPHITE)
	bar(.158,.028,.114,.097,.047,GRIP)
	# bolt and charging tab are movable
	bar(.006,.052,.06,.109,.017,LIGHT)
	for t in [-.035,.039,.222]:
		side_pin(t,-.008,.044,.013,LIGHT)
		side_pin(t,-.008,.047,.006,GRIP)
	for e in [-1,1]:
		bar(.033,.013,.048,.005,.017,GRAPHITE,.046*e)
		bar(.023,.013,.014,.005,.014,LIGHT,.049*e)
		bar(.048,.009,.006,.005,.005,Color("#ed4433"),.049*e)
		for j in 8:bar(.065+j*.004,.023,.002,.001,.006 if j%2 else .008,LIGHT,.045*e)
		bar(.068,.004,.021,.003,.006,GRIP,.045*e)
		for j in 4:bar(.086+.029*j,-.026,.021,.005,.004,GRIP,.044*e)
		if id in [0,5]:
			bar(.149,-.031,.137,.004,.01,GRAPHITE,.045*e)
			for j in 6:bar(.108+.017*j,-.021,.008,.004,.023,primary,.045*e)
			for j in 10:bar(.278+j*.029,-.043,.018,.089,.016,GRAPHITE)
	if not wood:
		for i in [0,1]:
			bar(-.129-i*.02,.011,.008,.092,.098,LIGHT)
		for n in 5:bar(rear-.024,-.064+n*.022,.007,.079,.006,GRAPHITE)
	else:
		for i in 9:
			bar(-.356+.017*i,-.032+sin(i*.55)*.006,.014,.082,.004,WALNUT.lightened(.035))
	if not pump:
		strip([[-.205,.075,.066,.074],[-.174,.061,.064,.073],[-.103,.033,.059,.07],[-.036,.009,.061,.071]],GRAPHITE,0,true)
		bar(-.073,-.201,.081,.072,.014,GRIP)
		for i in 4:bar(-.029-.009*i,-.093-.023*i,.072,.061,.005,STEEL)
	bar(.059,-.098,.119,.023,.013,STEEL)
	bar(.113,-.068,.015,.022,.067,GRAPHITE)
	grip(.04,-.058,.014,.039,.022,STEEL,0.,.022)
	if detail==0 and not pump:magazine(id)
	# Muzzle, barrel, accessory rail.
	tube(.207,nose-.021,.022,.035 if not sniper else .046,GRAPHITE)
	tube(nose-.083,nose,.022,.055 if not sniper else .074,STEEL)
	for t in range(3):tube(nose-.064+.019*t,nose-.058+.019*t,.022,.058 if not sniper else .078,GRIP)
	tube(nose,nose+.003,.022,.039,Color("#101113"))
	var end=.527 if ak else .49 if shorty else .736 if sniper else .58 if pump else .621
	if pump:
		tube(.119,nose-.065,-.045,.044,STEEL)
		# the wooden slide moves independently
		bar(.758,-.009,.022,.044,.102,STEEL)
	elif ak:
		strip([[.222,.0,.085,.095],[.414,.006,.091,.108],[end,.002,.08,.09]],WALNUT)
		bar(.386,.047,.265,.072,.037,WOOD)
		tube(.462,.669,.063,.03,GRAPHITE)
		grip(.64,.048,.04,.057,-.03,STEEL,0.,.075)
		for t in [.235,.493]:bar(t,.018,.022,.096,.125,STEEL)
		for n in 3:bar(.312+.04*n,.032,.03,.094,.019,GRAPHITE)
	else:
		bar((.222+end)/2.,.011,end-.222,.087,.099,primary)
		for j in range(10 if not shorty else 6):
			var h=.257+j*.035
			bar(h,.023,.021,.091,.018,GRIP)
			bar(h,-.009,.025,.091,.011,GRAPHITE if sniper else LIGHT)
		bar((end+.03)*.5,.074,end-.03,.058,.017,STEEL)
		for k in range(19 if shorty else 26):bar(.037+k*.022,.084,.012,.064,.01,GRAPHITE)
		if not sniper and not shorty:grip(.398,-.103,.047,.116,.013,GRIP)
		if sniper:
			for k in [-1,1]:
				bar(.818,-.046,.298,.018,.019,STEEL,k*.054)
				bar(.667,-.057,.044,.026,.048,GRIP,k*.054)
	if not sniper:
		bar(nose-.128,.057,.024,.024,.072,STEEL)
		if shorty:tube(nose-.144,nose-.12,.09,.047,GRIP)
		bar(.048,.092,.044,.045,.032,STEEL)
	if id in [0,4,5]:optic(.137,sniper or fde)
func pack(id):
	var tint=[KHAKI,Color("#465765"),Color("#963638")][id-6]
	bar(0.,.016,.38,.298,.197,tint)
	bar(0.,.131,.389,.316,.046,tint.lightened(.16))
	for side in [-1.,1.]:
		bar(.115*side,.018,.031,.321,.259,GRIP)
		bar(.115*side,.034,.037,.332,.051,LIGHT)
	if id==6:
		for i in 5:tube(-.079,.079,.17,.029,GOLD,8,(i-2)*.037)
	if id==7:
		for i in 5:bar((i-2)*.055,.18,.039,.193,.054,LIGHT)
	if id==8:
		bar(0.,.16,.065,.199,.024,Color.WHITE);bar(0.,.162,.196,.063,.022,Color.WHITE)

func moving(id):
	if id==3:
		tube(.274,.58,-.037,.098,WALNUT)
		for j in 14:tube(.302+j*.017,.309+j*.017,-.037,.103,WOOD)
	else:
		bar(.161,.034,.087,.101,.019,LIGHT)
		bar(.146,.029,.074,.105,.004,GRAPHITE)
		bar(.185,.038,.016,.103,.024,STEEL)
		bar(.123,.044,.019,.104,.005,GOLD)
		var k=.074 if id!=4 else .017
		bar(k,.024,.021,.054,.017,STEEL,.061)
		bar(k,.016,.024,.019,.029,GRIP,.089)
		if id==4:bar(.019,.001,.044,.04,.043,GRAPHITE,.098)
func magazine(id):
	var pump=id==3;var sniper=id==4;var shorty=id==2;var ak=id==1;var fde=id==5
	if not pump:
		var mag=Color("#393c3f") if not fde else Color("#564e3d")
		var width=.049 if shorty else .075
		var levels=3 if sniper else 7 if ak or shorty else 5
		var frames=[]
		var notches=[[],[],[],[]]
		for j in range(levels,-1,-1):
			var m=.161+j*.004+(j*j*.0018 if ak or shorty else .0)
			var y=-.055-j*.033
			frames.append([y,-m,.056,width])
			for k in 4:notches[k].append([y,-m+width*(.18 if k%2==0 else -.18),.004,.008,.028 if k<2 else -.028])
		strip(frames,mag,0,true)
		for detail in notches:strip(detail,STEEL.lightened(.05),0,true)
		bar(-frames[0][1],frames[0][0],width+.009,.062,.014,GRIP)
