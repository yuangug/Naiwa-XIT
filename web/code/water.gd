extends Node3D
# A projected mirror follows the active camera. Only the nearest visible lake
# needs a second render. The other pools share the sky and depth shading.
const WAVE_CAP=24
const DEPTH=4096
const WATER_VISIBLE=1<<17
const REFLECT_ONLY=1<<18
const SPRAY=preload("res://materials/spray.gdshader")
var world
var profile:Array=[]
var bounds=[]
var waves=[]
var clock_time=0.
var mark_interval=.0
var mirror:SubViewport
var eye:Camera3D
var mirror_env:Environment
var selected=-1
var last_frame=-100
var split={}
var sprays:Array=[]
var splash_mesh:SphereMesh
var wet=false
var last_player=Vector3.INF
var last_touch=-1.
var last_sound=-1.
var touch_total:=0
var landing_total:=0
var ring_total:=0
var spray_total:=0
var reflections:=0
var splash_parent:Node3D
var active_mirror=false
var capillary
var seq:RandomNumberGenerator=RandomNumberGenerator.new()
var blank:ShaderMaterial
var texture_refs:Array=[]
var water_mat:ShaderMaterial
var underwater=false
var distant=0
var lens:ColorRect
var layer:CanvasLayer
signal acoustic(at:Vector3,key:String,volume:float,pitch:float)

func raw(name:String,rgba=false):
	var data=FileAccess.get_file_as_bytes("res://campus/"+name+".dat")
	var w=data.decode_u32(0);var h=data.decode_u32(4)
	var out=data.slice(8).decompress(w*h*(4 if rgba else 1),FileAccess.COMPRESSION_DEFLATE)
	var im=Image.create_from_data(w,h,false,Image.FORMAT_RGBA8 if rgba else Image.FORMAT_R8,out)
	if rgba:im.generate_mipmaps()
	return im

func start(scene):
	world=scene
	seq.seed=479215
	profile=world.json("water")
	water_mat=world.lm[2]
	capillary=ImageTexture.create_from_image(raw("capillary",true))
	water_mat.set_shader_parameter("chop",capillary)
	world.ground.set_shader_parameter("shimmer",capillary)
	blank=ShaderMaterial.new()
	blank.shader=Shader.new()
	blank.shader.code="shader_type spatial; void fragment(){discard;}"
	var coast=Image.create(4096,2048,false,Image.FORMAT_R8)
	var coast_x=1
	for k in profile.size():
		var r=profile[k].rect
		var box=Rect2(r[0],r[1],r[2],r[3])
		bounds.append(box)
		var img=raw("shore"+str(k))
		texture_refs.append(img)
		coast.blit_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i(coast_x,1))
		var rect=Vector4(coast_x/4096.,1./2048.,img.get_width()/4096.,img.get_height()/2048.)
		water_mat.set_shader_parameter("coast"+str(k),rect)
		coast_x+=img.get_width()+2
		if k<3:
			world.ground.set_shader_parameter("bed"+str(k),Vector4(r[0],r[1],r[2],r[3]))
			world.ground.set_shader_parameter("coast"+str(k),rect)
		water_mat.set_shader_parameter("bounds"+str(k),Vector4(r[0],r[1],r[2],r[3]))
	var coast_map=ImageTexture.create_from_image(coast)
	water_mat.set_shader_parameter("shores",coast_map)
	world.ground.set_shader_parameter("shores",coast_map)
	mirror=SubViewport.new()
	mirror.name="ReflectedScene"
	mirror.size=Vector2i(640,360)
	mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mirror.msaa_3d=Viewport.MSAA_DISABLED
	mirror.mesh_lod_threshold=3.71
	mirror.gui_disable_input=true
	mirror.disable_3d=false
	mirror.use_taa=false
	mirror.positional_shadow_atlas_size=0
	add_child(mirror)
	mirror.world_3d=get_viewport().world_3d
	eye=Camera3D.new()
	eye.name="LookingGlass"
	eye.cull_mask=1|REFLECT_ONLY
	eye.near=.128;eye.far=284.
	mirror_env=world.env.duplicate()
	mirror_env.ssao_enabled=false;mirror_env.ssil_enabled=false
	mirror_env.ssr_enabled=false;mirror_env.glow_enabled=false
	mirror_env.fog_density=.0014
	eye.environment=mirror_env
	mirror.add_child(eye)
	eye.current=true
	water_mat.set_shader_parameter("mirror_tex",mirror.get_texture())
	splash_parent=Node3D.new();add_child(splash_parent)
	splash_mesh=SphereMesh.new()
	splash_mesh.radius=.043;splash_mesh.height=.092
	splash_mesh.radial_segments=5;splash_mesh.rings=2
	var m=ShaderMaterial.new();m.shader=SPRAY
	splash_mesh.material=m
	fountain_mesh()
	layer=CanvasLayer.new();layer.layer=0
	add_child(layer)
	lens=ColorRect.new()
	layer.add_child(lens)
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader=ShaderMaterial.new();shader.shader=preload("res://materials/submerged.gdshader")
	shader.set_shader_parameter("current",capillary)
	lens.material=shader;lens.visible=false
	update_time()
	reset()

func quality(tier):
	if not mirror:return
	mirror.size=[Vector2i(384,216),Vector2i(672,378),Vector2i(1152,648)][tier]
	mirror.mesh_lod_threshold=[4.9,3.91,2.18][tier]
	water_mat.set_shader_parameter("detail",tier)
	last_frame=-100
func update_time():
	if not mirror:return
	water_mat.set_shader_parameter("sun",world.lights.global_basis.z)
	water_mat.set_shader_parameter("sun_tint",world.lights.light_color)
	water_mat.set_shader_parameter("sky_rim",world.sky_material.get_shader_parameter("horizon"))
	water_mat.set_shader_parameter("sky_cap",world.sky_material.get_shader_parameter("zenith"))
	water_mat.set_shader_parameter("night",1. if world.time_id==3 else 0.)
	jet_mat.set_shader_parameter("dark",1. if world.time_id==3 else 0.)
	water_mat.set_shader_parameter("sun_power",[1.,.812,.21,.123][world.time_id])
	water_mat.set_shader_parameter("breeze",[.96,.683,1.271,.704][world.time_id])
	mirror_env.ambient_light_color=world.env.ambient_light_color
	mirror_env.ambient_light_energy=world.env.ambient_light_energy
	mirror_env.tonemap_exposure=world.env.tonemap_exposure
	mirror_env.fog_light_color=world.env.fog_light_color
	last_frame=-100
func register(mi:MeshInstance3D,key:int):
	var liquid=false
	for s in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(s)==water_mat:liquid=true;break
	if not liquid:return
	mi.layers=WATER_VISIBLE
	var proxy:MeshInstance3D
	if mi.mesh.get_surface_count()>1:
		proxy=MeshInstance3D.new()
		proxy.layers=REFLECT_ONLY
		proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(proxy)
	var wet_block=StaticBody3D.new()
	wet_block.collision_layer=DEPTH;wet_block.collision_mask=0
	wet_block.name="WaterSurface"+str(key)
	var col=CollisionShape3D.new()
	wet_block.add_child(col)
	add_child(wet_block)
	split[key]=[mi,proxy,col]
	sync(key)
func sync(key:int):
	if not split.has(key):return
	var d=split[key]
	var mi=d[0];var proxy=d[1];var col=d[2]
	if proxy:
		proxy.visible=mi.visible
		proxy.mesh=mi.mesh
	var faces=PackedVector3Array()
	if mi.visible:
		for slot in mi.mesh.get_surface_count():
			var is_water=mi.mesh.surface_get_material(slot)==water_mat
			if proxy:proxy.set_surface_override_material(slot,blank if is_water else null)
			if not is_water:continue
			var arr=mi.mesh.surface_get_arrays(slot)
			var verts=arr[Mesh.ARRAY_VERTEX]
			var idx=arr[Mesh.ARRAY_INDEX]
			for i in range(0,idx.size(),3):
				var a=verts[idx[i]];var b=verts[idx[i+1]];var c=verts[idx[i+2]]
				if absf((b-a).cross(c-a).y)<.000005:continue
				faces.append(a);faces.append(b);faces.append(c)
	col.disabled=faces.is_empty()
	if not faces.is_empty():
		var volume=ConcavePolygonShape3D.new()
		volume.backface_collision=true
		volume.set_faces(faces)
		col.shape=volume
	last_frame=-100

func zone(p:Vector3):
	var v=Vector2(p.x,p.z)
	for j in bounds.size():
		if bounds[j].has_point(v):return j
	return -1
func narrow(p:Vector3,j:int):
	var r=bounds[j]
	var uv=(Vector2(p.x,p.z)-r.position)/r.size
	var img:Image=texture_refs[j]
	var val=img.get_pixel(clampi(int(img.get_width()*uv.x),0,img.get_width()-1),clampi(int(img.get_height()*uv.y),0,img.get_height()-1)).r
	return val*val*10.

func below(p:Vector3,tolerance:float=1.37):
	var j=zone(p)
	if j<0:return {}
	if p.y>profile[j].bounds[1]+tolerance or p.y<profile[j].bounds[0]-3.:return {}
	return world.cast(p+Vector3.UP*3.51,p-Vector3.UP*tolerance,DEPTH)

func select_pool(cam:Camera3D):
	var p=cam.position
	var at=Vector2(p.x,p.z)
	var nearest=10500.
	var result=-1
	for j in bounds.size():
		var area=bounds[j]
		if not area.grow(101.).has_point(at):continue
		var closest=at.clamp(area.position,area.end)
		var flat=closest-at
		var height=profile[j].level
		if p.y<height+.045:continue
		var span=flat.length_squared()+(p.y-height)*(p.y-height)
		var d=Vector3(flat.x,height-p.y,flat.y)
		var looking=-cam.global_basis.z.dot(d.normalized())
		if span>124. and looking<-.12 and not area.has_point(at):continue
		if span>2704. and looking<.239:continue
		if j==selected:span*=.78
		if span<nearest:
			nearest=span;result=j
	distant=nearest
	return result

func draw(cam:Camera3D):
	if not is_instance_valid(cam) or not mirror or DisplayServer.get_name()=="headless":return
	cam.cull_mask=(cam.cull_mask|WATER_VISIBLE)&(~REFLECT_ONLY)
	var sheet=below(cam.position,.034)
	var submersion=0.
	if sheet:submersion=maxf(.0,sheet.position.y-cam.position.y)
	underwater=submersion>.003
	lens.visible=underwater
	if underwater:
		lens.material.set_shader_parameter("depth",clampf(submersion,0.,1.1))
		lens.material.set_shader_parameter("seconds",clock_time)
		lens.material.set_shader_parameter("dark",1. if world.time_id==3 else 0.)
	var id=select_pool(cam)
	if id<0:
		if selected!=-1:
			water_mat.set_shader_parameter("live",false)
			selected=-1
		active_mirror=false
		return
	var changed=id!=selected
	selected=id
	var frame=Engine.get_process_frames()
	if not changed and last_frame>=0 and distant>678. and frame-last_frame<3:return
	var interval=[3,2,1][world.quality] if distant<1800. else [8,4,3][world.quality]
	if not changed and eye and eye.global_basis.z.dot(Vector3(cam.global_basis.z.x,-cam.global_basis.z.y,cam.global_basis.z.z))<.993:interval=1
	if not changed and last_frame>=0 and frame-last_frame<interval:return
	last_frame=frame
	var plane=profile[id].level
	if id in [1,3]:
		var hit=world.cast(cam.position,cam.position-cam.global_basis.z*90.,DEPTH)
		if hit and absf(hit.position.y-plane)<.456:plane=hit.position.y
	var flip=Vector3(1.,-1.,1.)
	var eye_pos=cam.global_position
	eye_pos.y=2.*plane-eye_pos.y
	if absf(eye_pos.y-cam.global_position.y)<.182:eye_pos.y=cam.global_position.y+(.19 if eye_pos.y>cam.global_position.y else -.19)
	var b=cam.global_basis
	var mat=Basis(b.x*flip,-b.y*flip,b.z*flip)
	eye.global_transform=Transform3D(mat,eye_pos)
	eye.fov=cam.fov
	# Keep the main view and mirror aligned with ultrawide and narrow windows too.
	var dims=get_viewport().get_visible_rect().size
	var width=roundi(mirror.size.y*dims.x/maxf(1.,dims.y))
	if width!=mirror.size.x:mirror.size=Vector2i(maxi(160,width),mirror.size.y)
	var clip=Vector4(eye_pos.x,eye_pos.y,eye_pos.z,plane)
	for m in [world.ground,world.lm[0],world.lm[1],world.lm[6],world.lm[7],world.lm[8],world.ornament,world.shoots,world.outskirts]:
		if m:m.set_shader_parameter("reflection_clip",clip)
	water_mat.set_shader_parameter("live",true)
	water_mat.set_shader_parameter("mirror_level",plane)
	# A stored projection also stabilizes the two low-cost reflection cadences.
	water_mat.set_shader_parameter("mirror_matrix",eye.get_camera_projection()*Projection(eye.global_transform.affine_inverse()))
	mirror.render_target_update_mode=SubViewport.UPDATE_ONCE
	reflections+=1
	active_mirror=true
func _exit_tree():
	if is_instance_valid(water_mat):water_mat.set_shader_parameter("mirror_tex",null)

func reset():
	waves.clear()
	for e in sprays:
		if is_instance_valid(e[0]):e[0].queue_free()
	sprays.clear()
	spray_total=0;landing_total=0;touch_total=0;ring_total=0;last_sound=-1.
	last_player=Vector3.INF;wet=false;last_touch=-1.;last_frame=-100
	mark_interval=0.
	jets_on=true
	arcs.visible=true
	water_mat.set_shader_parameter("pumps",true)
	upload()
func upload():
	water_mat.set_shader_parameter("count",waves.size())
	var parameters=PackedVector4Array()
	for e in waves:parameters.append(Vector4(e[0].x,e[0].z,clock_time-e[1],e[2]))
	parameters.resize(WAVE_CAP)
	water_mat.set_shader_parameter("events",parameters)

func ring(point:Vector3,weight:float):
	while waves.size()>=WAVE_CAP:waves.pop_front()
	waves.append([point,clock_time,weight])
	ring_total+=1

func splash(point:Vector3,power:float,audio_level:float=-99.,strong=false):
	var force=clampf(power,.048,1.55)
	ring(point,force)
	var mist=MultiMesh.new()
	mist.transform_format=MultiMesh.TRANSFORM_3D
	mist.use_custom_data=true
	mist.mesh=splash_mesh
	mist.instance_count=clampi(roundi([113,198,274][world.quality]*force),8,350)
	for i in mist.instance_count:
		mist.set_instance_transform(i,Transform3D.IDENTITY)
		mist.set_instance_custom_data(i,Color(seq.randf(),seq.randf(),seq.randf(),seq.randf()))
	var node=MultiMeshInstance3D.new()
	node.multimesh=mist
	node.custom_aabb=AABB(Vector3(-16,-5,-16),Vector3(32,21,32))
	node.position=point;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter("strength",force)
	node.set_instance_shader_parameter("seconds",.0)
	splash_parent.add_child(node)
	if force>.317:
		var skirt=MeshInstance3D.new()
		skirt.mesh=crown;skirt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skirt.extra_cull_margin=5.
		skirt.set_instance_shader_parameter("strength",force)
		node.add_child(skirt)
	while sprays.size()>=20:sprays.pop_front()[0].queue_free()
	sprays.append([node,clock_time,clampf(force*1.954+.193,.453,2.58)])
	spray_total+=1
	if audio_level> -65. and (clock_time-last_sound>.172 or strong):
		last_sound=clock_time
		acoustic.emit(point,"splash" if strong or force>.46 else "swish",audio_level,clampf(1.22-.278*force+seq.randf_range(-.111,.101),.784,1.45))
func drift(dt:float,arena):
	if arena.fragments.is_empty():return
	# Apply drag after first contact, with wood much more buoyant than stone.
	for entry in arena.fragments:
		var rb=entry[0]
		if not is_instance_valid(rb) or rb.is_queued_for_deletion() or rb.freeze or rb.sleeping:continue
		var j=zone(rb.position)
		if j<0:continue
		var wood=rb.has_meta("plant")
		var reach=minf(1.18,maxf(.048,entry[6]*.217)) if entry[4] else .096
		if rb.position.y>profile[j].bounds[1]+reach+.17:continue
		var hit=below(rb.position,reach+.26)
		if not hit:continue
		var depth=hit.position.y-rb.position.y
		var vel=rb.linear_velocity
		var wet_fraction=smoothstep(-reach,reach,depth)
		if depth< -reach or not wet_fraction:continue
		if not rb.has_meta("wet_once"):
			rb.set_meta("wet_once",true)
			var power=clampf((maxf(.3,-vel.y)*.048+.04)*sqrt(rb.mass)*.462,.069,.83)
			if power>.183 and clock_time-last_touch>.027:
				splash(hit.position,power,-22.6)
				last_touch=clock_time
			elif clock_time-last_touch>.024:
				ring(hit.position,power)
				last_touch=clock_time
			landing_total+=1
		if depth>1.99 and not wood:continue
		vel*=exp(-dt*(1.178 if wood else 2.91)*wet_fraction)
		vel.y+=dt*wet_fraction*(18.6 if wood else 7.412)
		rb.linear_velocity=vel
		rb.angular_velocity*=exp(-dt*wet_fraction*.79)
func touch(hero,dt):
	var now=hero.position
	var j=zone(now)
	if j<0:
		hero.immersion=0.;wet=false;last_player=now
		return
	var hit=below(now,.41)
	var entered=last_player.is_finite()
	var gap=now.distance_to(last_player)
	var speed=minf(43.,gap/maxf(.0001,dt)) if gap<2. else .0
	last_player=now
	if not hit or hit.position.y+.034<now.y:
		hero.immersion=0.;wet=false;return
	var depth=maxf(.0,hit.position.y-now.y)
	hero.immersion=clampf((depth+.06)/.93,.0,1.)
	var p=hit.position
	var vehicle=hero.mode in [1,2]
	mark_interval-=dt
	if not wet:
		if entered and gap<2. and (speed>1. or depth>.05):
			splash(p,clampf(.156+speed*.032+(.164 if vehicle else .0),.13,1.2),-19.1)
		wet=true;touch_total+=1
	if speed<.13 or mark_interval>0.:return
	var heading=Vector3(sin(hero.heading),0.,-cos(hero.heading))
	var side=Vector3(-heading.z,0.,heading.x)
	var energy=clampf(speed*.033,.084,.61)
	if vehicle:
		mark_interval=clampf(1.38/maxf(1.,speed),.111,.247)
		for i in [-1.,1.]:
			var pt=p+heading*(1.461*signf(hero.speed))+side*i*(.852 if hero.mode==1 else 1.21)
			var wheel=below(pt,.34)
			if wheel:splash(wheel.position,clampf(.091+energy*.823,.145,.763),-22.6 if i>0 else -99.)
		ring(p-heading*1.81,energy*.872)
	else:
		mark_interval=clampf(.738/maxf(.45,speed),.17,.37)
		var point=p+side*(.166 if ring_total%2==0 else -.166)
		splash(point,energy+.054,-22.4)
func tick(dt:float,hero,arena):
	clock_time+=dt
	jet_mat.set_shader_parameter("seconds",clock_time)
	for i in range(waves.size()-1,-1,-1):
		if clock_time-waves[i][1]>minf(4.42,1.357+waves[i][2]*3.18):waves.remove_at(i)
	for i in range(sprays.size()-1,-1,-1):
		var e=sprays[i];var t=clock_time-e[1]
		if t>e[2]:
			e[0].queue_free()
			sprays.remove_at(i)
		else:
			e[0].set_instance_shader_parameter("seconds",t)
			if e[0].get_child_count():e[0].get_child(0).set_instance_shader_parameter("seconds",t)
	drift(dt,arena)
	touch(hero,dt)
	water_mat.set_shader_parameter("elapsed",clock_time)
	if not waves.is_empty():upload()
	else:water_mat.set_shader_parameter("count",0)

var jet_mat:ShaderMaterial
var arcs:MultiMeshInstance3D
var center_gear=Vector3(205.13942,-6.862,-149.57314)
var crown:ArrayMesh
var jet_pos=PackedVector2Array()
var jets_on=true
func fountain_mesh():
	var s=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=ShaderMaterial.new();mat.shader=preload("res://materials/crown.gdshader")
	s.set_material(mat)
	for i in 92:
		for j in 5:
			for off in [Vector2(0,0),Vector2(1,1),Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]:
				var uv=Vector2((i+off.x)/92.,(j+off.y)/5.)
				s.set_uv(uv);s.add_vertex(Vector3(cos(uv.x*TAU),uv.y,sin(uv.x*TAU)))
	s.generate_normals()
	crown=s.commit()
	var ball=SphereMesh.new()
	ball.radius=1.;ball.height=2.;ball.radial_segments=4;ball.rings=2
	jet_mat=ShaderMaterial.new()
	jet_mat.shader=preload("res://materials/fountain.gdshader")
	ball.material=jet_mat
	var jets=world.json("jets")
	var group=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.use_custom_data=true
	group.mesh=ball
	group.instance_count=jets.size()*55
	var slot=0
	for line in jets:
		var p=world.v(line[0]);var q=world.v(line[-1])
		var d=Vector3(q.x-p.x,.0,q.z-p.z).normalized()
		var end=q+d*.098
		jet_pos.append(Vector2(end.x,end.z))
		var t=Transform3D(Basis.looking_at(d)*Basis.from_scale(Vector3(1.,.796,1.37)),(p+q)*.5-center_gear-Vector3.UP*.198)
		for i in 55:
			group.set_instance_transform(slot,t)
			group.set_instance_custom_data(slot,Color((float(i)+seq.randf()*.8)/55.,seq.randf(),seq.randf(),seq.randf()))
			slot+=1
	arcs=MultiMeshInstance3D.new();arcs.name="Fountain"
	arcs.multimesh=group
	arcs.position=center_gear
	arcs.visibility_range_end=123.
	arcs.custom_aabb=AABB(Vector3(-7,-.5,-7),Vector3(14,2.,14))
	arcs.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arcs)
	water_mat.set_shader_parameter("jet_pos",jet_pos)
	water_mat.set_shader_parameter("pumps",true)
func disable_pump(point:Vector3):
	var delta=point-center_gear
	if not jets_on or absf(delta.y)>2.39 or Vector2(delta.x,delta.z).length()>3.49:return
	jets_on=false
	arcs.visible=false
	water_mat.set_shader_parameter("pumps",false)
	last_frame=-100
