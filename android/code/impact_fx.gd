extends Node3D
# Local visual and acoustic aftermath. All state is cleared on restore or mode change.
const COMPRESSION=preload("res://materials/compression.gdshader")
const FIRE=preload("res://materials/fire.gdshader")
const FLECKS=preload("res://materials/flecks.gdshader")
const ATLAS=96
var arena
var world
var rng=RandomNumberGenerator.new()
var vol:ImageTexture3D
var core_mat:ShaderMaterial
var volume:BoxMesh
var plumes:Array=[]
var fronts:Array=[]
var lens:BoxMesh
var thermal:Array=[]
var wakes:Array=[]
var flashes:Array=[]
var stains:Array=[]
var bolts:Array=[]
var trailers:Array=[]
var scorch_tex
var bands:Array=[]
var timer:=0.
var budgets=1
var peak:=0
var acc:=0
var last_blast:=0.
var packs:=0
func build(host):
	arena=host
	world=host.world
	rng.seed=4965678
	var bytes=FileAccess.get_file_as_bytes("res://art/pyro.dat")
	var slices:Array[Image]=[]
	var page=ATLAS*ATLAS*4
	for k in ATLAS:
		slices.append(Image.create_from_data(ATLAS,ATLAS,false,Image.FORMAT_RGBA8,bytes.slice(k*page,(k+1)*page)))
	vol=ImageTexture3D.new()
	var result=vol.create(Image.FORMAT_RGBA8,ATLAS,ATLAS,ATLAS,false,slices)
	if result!=OK:push_error("Turbulence field could not be loaded")
	arena.smoke.material.set_shader_parameter("field",vol)
	core_mat=ShaderMaterial.new();core_mat.shader=FIRE
	core_mat.set_shader_parameter("curl_atlas",vol)
	volume=BoxMesh.new();volume.size=Vector3.ONE*2.;volume.material=core_mat
	var air=ShaderMaterial.new()
	air.shader=COMPRESSION
	air.render_priority=-97
	air.set_shader_parameter("flow",vol)
	lens=BoxMesh.new();lens.size=Vector3.ONE*2.;lens.material=air
	for tone in ["#ff7928","#7afcff","#ffc67d","#ffd479"]:
		var m=ShaderMaterial.new()
		m.shader=FLECKS
		m.set_shader_parameter("light_tint",Color(tone))
		var q=QuadMesh.new();q.material=m
		bands.append(q)
	scorch_tex=scorch()
func scorch():
	var img=Image.create(160,160,true,Image.FORMAT_RGBA8)
	var noise=FastNoiseLite.new()
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency=.055;noise.fractal_octaves=4;noise.seed=421
	for x in 160:
		for y in 160:
			var off=Vector2(x-79.5,y-79.5)
			var radius=off.length()/80.
			var n=noise.get_noise_2d(x,y)
			var spoke=noise.get_noise_2d(off.normalized().x*127.,off.normalized().y*127.)
			var a=clampf(1.-radius*1.461+(.35*n+.41*spoke)*radius,0.,1.)
			var mask=smoothstep(.01,.49,a)*(1.-smoothstep(.68,.985,radius))
			var base=Color("#251e1c").lightened(clampf(.078+.12*n,0.,1.))
			base.a=mask*clampf(.66+n*.41+.13*spoke,.1,.84)
			img.set_pixel(x,y,base)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
func reset():
	for n in get_children():
		remove_child(n)
		n.queue_free()
	fronts.clear();wakes.clear();flashes.clear();stains.clear();bolts.clear();trailers.clear();plumes.clear();thermal.clear()
	timer=0.;last_blast=0.
	spray_count=0
	world.water.reset()

func dir3():
	return Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
func backlight(point:Vector3,tone:Color,energy:float,reach:float,life:float):
	var l=OmniLight3D.new()
	l.light_color=tone
	l.omni_attenuation=1.47
	l.omni_range=reach
	l.light_energy=energy
	l.light_specular=.676
	l.position=point
	l.shadow_enabled=false
	add_child(l);flashes.append([l,timer,energy,life])
func ball(point:Vector3,n:Vector3,rad:float,life:float,heat:float,delay:float,secondary:=false):
	var ob=MeshInstance3D.new()
	ob.mesh=volume;ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ob.position=point
	ob.set_instance_shader_parameter("incident",Vector4(n.x,n.y,n.z,1. if secondary else .0))
	ob.set_instance_shader_parameter("event",Vector4(.0,rng.randf(),heat,1.))
	ob.visible=false
	add_child(ob)
	var speed=(n*.197+Vector3.UP*(.77 if not secondary else 1.09)+dir3()*.166)*rad
	plumes.append([ob,timer+delay,life,rad,point,speed,heat,rng.randf_range(.03,22.)])
	while plumes.size()>[4,8,10][budgets]:
		var old=plumes.pop_front()
		old[0].queue_free()
func streaks(point:Vector3,n:Vector3,k:int,power:float):
	var count=roundi([59.,19.,94.,9.][k if k>=0 else 3]*[.62,1.,1.23][budgets])
	var multi=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true
	multi.mesh=bands[k if k>=0 else 3]
	multi.instance_count=count
	multi.custom_aabb=AABB(Vector3.ONE*(-31.),Vector3.ONE*62.)
	var mi=MultiMeshInstance3D.new();mi.multimesh=multi
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi);mi.position=point
	var params=[]
	for j in count:
		var vec=(dir3()+n*.32+Vector3.UP*.26).normalized()
		var velocity=vec*rng.randf_range(5.8,29.)*power
		var life=rng.randf_range(.21,1.04)*clampf(power,.573,1.26)
		var size=rng.randf_range(.026,.067) if k!=1 else rng.randf_range(.035,.083)
		params.append([vec*rng.randf_range(.02,.507),velocity,life,size,rng.randf_range(.42,1.)])
		multi.set_instance_transform(j,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.001),Vector3.ZERO))
	bolts.append([mi,multi,params,timer])
func ground_mark(point:Vector3,n:Vector3,rad:float):
	var hit=world.cast(point+Vector3.UP*.42,point+Vector3.DOWN*(rad*.66+.69),1)
	if not hit or absf(hit.normal.y)<.648:return
	var decal=Decal.new()
	decal.texture_albedo=scorch_tex
	decal.size=Vector3(rad*1.619,.414,rad*1.493)
	decal.normal_fade=.26;decal.upper_fade=.561;decal.lower_fade=.575
	decal.position=hit.position
	decal.rotation.y=rng.randf()*TAU
	add_child(decal)
	stains.append([decal,timer])
	if stains.size()>14:stains.pop_front()[0].queue_free()
func pressure(point:Vector3,rad:float,echo:bool):
	var cam=get_viewport().get_camera_3d()
	if budgets==0 or not cam or cam.reduce or cam.position.distance_to(point)>144.:return
	var wave=MeshInstance3D.new()
	wave.mesh=lens
	wave.position=point
	wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.scale=Vector3.ONE*rad*.24
	add_child(wave)
	fronts.append([wave,timer,rad,.216 if echo else .466,rng.randf(),echo])

func burst(at:Vector3,normal:Vector3,energy:float,kind:int):
	var n=normal.normalized() if normal.length_squared()>.16 else Vector3.UP
	var launcher=kind==0
	var lob=kind==2
	var flare=lob or launcher
	budgets=world.quality
	core_mat.set_shader_parameter("slices",[11,19,25][budgets])
	var radius=4.72 if launcher else 6.17 if lob else 1.55 if kind==1 else 1.38
	var darkness=[1.,.74,.84,.342][world.time_id]
	packs+=1
	if flare or kind==1:pressure(at+n*.524,radius*(1.98 if flare else 1.37),kind==1)
	if flare:
		last_blast=timer
		var center=at+n*.521
		thermal.append([center,timer,radius,0.,dir3()*.416+Vector3.UP*.524])
		# Start with a short bright reflection and a dimmer fire bounce that outlasts it.
		var strength=clampf(darkness,.48,1.)
		backlight(at+n*1.71,Color("#ffdc97"),88.*energy*strength,12.34*energy,.18)
		backlight(at+n*2.11+Vector3.UP*.591,Color("#ff7016"),28.*energy*strength,10.62*energy,.716)
		ball(center,n,radius,1.304 if launcher else 1.497,.927,.0)
		var axes=Basis.looking_at(n,Vector3.UP if absf(n.y)<.89 else Vector3.FORWARD)
		var amount=[2,4,5][budgets]+(1 if lob else 0)
		for j in amount:
			var q=TAU*(j+rng.randf_range(-.31,.31))/float(amount)
			var spread=(axes.x*cos(q)+axes.y*sin(q)+n*.32+Vector3.UP*.32)
			var delta=spread.normalized()*radius*rng.randf_range(.34,.639)
			ball(center+delta*.19,n*.82+spread*.18,radius*rng.randf_range(.391,.683),rng.randf_range(.891,1.78),rng.randf_range(.676,1.02),rng.randf_range(.028,.134),true)
			plumes[-1].append(delta)
		if arena.enabled:ground_mark(at,n,radius)
	elif kind==1:
		backlight(at+n*.45,Color("#75f4ff"),12.*darkness,4.77,.154)
	else:
		backlight(at+n*.41,Color("#ffaf54"),2.56*darkness,2.9,.111)
	streaks(at+n*.147,n,kind,energy)
	var qty=[12,19,24][budgets] if flare else 4
	var tangent=Basis.looking_at(n,Vector3.FORWARD if absf(n.y)>.994 else Vector3.UP)
	for k in qty:
		var angle=TAU*(k+rng.randf_range(-.31,.31))/qty
		var along=tangent.x*cos(angle)+tangent.y*sin(angle)
		var speed=along*rng.randf_range(5.,11.)*energy+n*rng.randf_range(.75,4.7)
		var ash=Color("#998879") if k%2==0 else Color("#d3c5af")
		if kind==1:ash=Color("#a0d4dd")
		ash.a=rng.randf_range(.427,.712)
		var start=at+along*radius*.167+n*.212
		wakes.append([start,speed,ash,radius*rng.randf_range(.486,.941),rng.randf_range(.683,1.825)*minf(energy,1.24),timer+(rng.randf_range(.06,.238) if flare else .0)])
	if flare:
		# Small incandescent fragments lose heat and leave a bending soot trail.
		for k in (6 if launcher else 9):
			var outer=(dir3()+Vector3.UP*.492+n*.3).normalized()
			trailers.append([at+n*.314,outer*rng.randf_range(10.,23.91),timer,rng.randf_range(.297,.832),timer+rng.randf_range(.071,.158),false])
func tick(dt):
	timer+=dt

	peak=maxi(peak,plumes.size())
	for i in range(fronts.size()-1,-1,-1):
		var f=fronts[i]
		var t=(timer-f[1])/f[3]
		if t>=1.:
			f[0].queue_free()
			fronts.remove_at(i)
			continue
		f[0].scale=Vector3.ONE*f[2]*(.19+.81*(1.-pow(1.-t,2.219)))
		f[0].set_instance_shader_parameter("front",Vector4(t,.69 if f[5] else 1.12,f[4],1. if f[5] else 0.))
	for i in range(plumes.size()-1,-1,-1):
		var r=plumes[i];var t=(timer-r[1])/r[2]
		if t<0.:continue
		if t>=.968:
			r[0].queue_free();plumes.remove_at(i);continue
		var scale=(.279+.612*(1.-exp(-12.61*t))+.237*t)*r[3]
		r[0].position=r[4]+r[5]*(.761*t+.26*t*t)
		if r.size()>8:r[0].position+=r[8]*(.93*(1.-exp(-9.08*t)))
		r[0].visible=true
		r[0].scale=Vector3.ONE*scale
		r[0].set_instance_shader_parameter("event",Vector4(t,r[7],r[6],[1.,.75,.827,.375][world.time_id]))
	for i in range(flashes.size()-1,-1,-1):
		var r=flashes[i];var f=(timer-r[1])/r[3]
		if f>=1.:
			r[0].queue_free();flashes.remove_at(i)
		else:r[0].light_energy=r[2]*pow(1.-f,2.43)
	for i in range(wakes.size()-1,-1,-1):
		var r=wakes[i]
		if timer>=r[5]:
			arena.dust(r[0],r[1],r[2],r[3],r[4],0.)
			wakes.remove_at(i)
	for i in range(trailers.size()-1,-1,-1):
		var r=trailers[i];var t=(timer-r[2])/r[3]
		if t>=1.:trailers.remove_at(i);continue
		var p=r[0]+r[1]*dt
		r[1]*=exp(-dt*1.154)
		r[1].y-=dt*12.71
		if not r[5]:
			var contact=world.cast(r[0],p,1)
			if contact:
				r[5]=true
				r[1]=r[1].bounce(contact.normal)*.31
				p=contact.position+contact.normal*.086
		r[0]=p
		if timer>=r[4]:
			var c=Color("#51483f")
			c.a=.647*(1.-t)
			arena.dust(p,Vector3.UP*.476+r[1]*.061,c,.941-.521*t,.58,.704*(1.-t))
			r[4]=timer+(.057 if budgets==0 else .034)
	for i in range(thermal.size()-1,-1,-1):
		var r=thermal[i];var age=timer-r[1]
		if age>2.15:thermal.remove_at(i);continue
		if age<.362 or timer<r[3]:continue
		var pc=r[0]+r[4]*r[2]*minf(1.7,age)+dir3()*r[2]*.211
		var c=Color("#453e39") if age<1. else Color("#746a61")
		c.a=.467*(1.-smoothstep(.381,2.15,age))
		arena.dust(pc,Vector3.UP*1.471+dir3()*.648,c,r[2]*rng.randf_range(.54,1.064),1.816,.0)
		r[3]=timer+rng.randf_range(.09,.24)
	for i in range(stains.size()-1,-1,-1):
		var r=stains[i];var age=timer-r[1]
		if age>41.:
			r[0].queue_free();stains.remove_at(i)
		elif age>32.:r[0].albedo_mix=clampf((41.-age)/9.,0.,1.)
	var cam=get_viewport().get_camera_3d()
	for i in range(bolts.size()-1,-1,-1):
		var r=bolts[i];var age=timer-r[3]
		var visible_count=0
		var to_eye=cam.position-r[0].position if cam else Vector3.UP
		var m:MultiMesh=r[1]
		for j in r[2].size():
			var p=r[2][j];var t=age/p[2]
			if t>=1.:
				if p[4]>0.:
					m.set_instance_color(j,Color.TRANSPARENT);p[4]=0.
				continue
			visible_count+=1
			p[0]+=p[1]*dt
			p[1].y-=dt*10.31;p[1]*=exp(-dt*2.37)
			var up=p[1].normalized()
			var across=up.cross(to_eye-p[0]).normalized()
			if across.length_squared()<.01:across=Vector3.FORWARD
			var width=p[3]*(1.-t*.584)
			var span=clampf(.028*p[1].length(),.03,1.1)
			var b=Basis(across*width,up*span,across.cross(up))
			m.set_instance_transform(j,Transform3D(b,p[0]))
			m.set_instance_color(j,Color(p[4],1.,1.,clampf(1.63-1.78*t,.0,1.)))
		if visible_count==0:
			r[0].queue_free();bolts.remove_at(i)
func _exit_tree():
	arena=null
	world=null

var spray_count=0
func splash(point:Vector3,kind:int):
	var power=[1.1,.44,1.42][kind]
	world.water.splash(point,power,-11.4,true)
	spray_count+=1
	for k in int(9*power):
		var p=dir3()
		p.y=absf(p.y)*1.57+.716
		arena.dust(point+dir3()*.392,p*power*1.77,Color(.66,.853,.917,.65),2.139*power,1.19,.01)
