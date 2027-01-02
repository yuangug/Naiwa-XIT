extends Node
# Rain renders locally. Room snapshots share sky, wetness and puddle timing on the 382 protocol.
var s
var g
var enabled=false
var intensity=0.
var wet=0.
var pool=0.
var elapsed=0.
var drift=Vector2.ZERO
var impacts
var spray
var air_glow
var old_cloud=-1.
var lifted=false
var drops_clock=0.
var covered=0.
var stage=-1
var previous=-1
var film=-1.
var ground_materials=[]
var pond_layer
var field:Image
var hm
var fx
var fall
var ambience
var mobile=false
var lightweight=false
var outside=true
var last_point=Vector3(0,-100,0)
var countdown=0.
var idle=true
var cached_quality=-1
var lamp_mix=-1.
var key_tone=Color.WHITE
const DAY=Vector3(.89,.803,-.223)
const GOLD=Vector3(-.706,.264,.716)
const BLUE=Vector3(.632,.512,.363)
const CLOUD=Vector3(.253,.879,-.406)
func setup(host):
	g=host;s=g.campus
	process_priority=245
	mobile=OS.has_feature("mobile") or OS.has_feature("rainmobile")
	lightweight=OS.has_feature("web") or mobile
	ground_materials=[s.lm[0]]
	if "ground" in s and s.ground:ground_materials.append(s.ground)
	var night_scene=preload("res://code/night.gd").new()
	add_child(night_scene);night_scene.setup(self)
func activate():
	if field:return
	# The mask is stored in the exact upload format. Keep compatibility with PNG source packs.
	var raw=FileAccess.get_file_as_bytes("res://campus/rain_cover.dat")
	if raw.size()>16 and raw.decode_u32(0)==0x32564f43:
		var width=int(raw.decode_u32(4))
		var height=int(raw.decode_u32(8))
		var mode=int(raw.decode_u32(12))
		if width==2560 and height==1600 and mode in [FileAccess.COMPRESSION_ZSTD,FileAccess.COMPRESSION_DEFLATE]:
			var data=raw.slice(16).decompress(width*height*2,mode)
			if data.size()==width*height*2:field=Image.create_from_data(width,height,false,Image.FORMAT_RG8,data)
	else:
		var original=Image.new()
		if original.load_png_from_buffer(raw)==OK:
			original.convert(Image.FORMAT_RG8)
			field=original
	if not field:
		push_error("Cannot read rain mask")
		field=Image.create(1,1,false,Image.FORMAT_RG8)
	hm=ImageTexture.create_from_image(field)
	for m in ground_materials:m.set_shader_parameter("ceiling_map",hm)
	if not lightweight and ResourceLoader.exists("res://code/floor_mirror.gd"):
		pond_layer=load("res://code/floor_mirror.gd").new()
		add_child(pond_layer);pond_layer.setup(self)
	fx=ShaderMaterial.new()
	fx.shader=preload("res://materials/rainfall.gdshader")
	fx.set_shader_parameter("ceiling_map",hm)
	var q=QuadMesh.new()
	q.size=Vector2(1.,1.)
	q.material=fx
	var drops=MultiMesh.new()
	drops.transform_format=MultiMesh.TRANSFORM_3D
	drops.use_custom_data=true
	drops.mesh=q
	drops.instance_count=4200 if mobile else (9600 if lightweight else 23100)
	drops.custom_aabb=AABB(Vector3(-18,-14,-18),Vector3(36,28,36))
	var rng=RandomNumberGenerator.new()
	rng.seed=76018
	# 3x4 identity and the same four RNG calls per drop, one upload instead of 46k server calls.
	var packed=PackedFloat32Array()
	packed.resize(drops.instance_count*16)
	for base in range(0,packed.size(),16):
		packed[base]=1.;packed[base+5]=1.;packed[base+10]=1.
		packed[base+12]=rng.randf();packed[base+13]=rng.randf()
		packed[base+14]=rng.randf();packed[base+15]=rng.randf()
	drops.buffer=packed
	fall=MultiMeshInstance3D.new()
	fall.multimesh=drops
	fall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	fall.visible=false
	fall.layers=1<<15
	add_child(fall)
	if not mobile:
		spray=ShaderMaterial.new()
		spray.shader=preload("res://materials/impacts.gdshader")
		spray.set_shader_parameter("ceiling_map",hm)
		var planes=MultiMesh.new()
		planes.transform_format=MultiMesh.TRANSFORM_3D
		var tile=QuadMesh.new()
		tile.material=spray
		planes.mesh=tile
		planes.instance_count=36*36*4
		var surface=PackedFloat32Array()
		surface.resize(planes.instance_count*12)
		for base in range(0,surface.size(),12):
			surface[base]=1.;surface[base+5]=1.;surface[base+10]=1.
		planes.buffer=surface
		planes.custom_aabb=AABB(Vector3(-8.,-8.,-8.),Vector3(16.,16.,16.))
		impacts=MultiMeshInstance3D.new()
		impacts.multimesh=planes
		impacts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		impacts.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		impacts.layers=1<<15
		impacts.visible=false
		add_child(impacts)
	ambience=AudioStreamPlayer.new()
	ambience.stream=preload("res://sound/rain.wav")
	ambience.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	ambience.stream.loop_end=roundi(ambience.stream.get_length()*ambience.stream.mix_rate)
	add_child(ambience)
	s.sky_material.set_shader_parameter("rain_sky",s.skylight[2])
	air_glow=ShaderMaterial.new()
	air_glow.shader=preload("res://materials/lamp_air.gdshader")
	var plate=QuadMesh.new()
	plate.size=Vector2(6.8,6.8)
	plate.material=air_glow
	for bulb in s.lamps:
		var scatter=MeshInstance3D.new()
		scatter.mesh=plate
		scatter.position.y=.254
		scatter.layers=1<<15
		scatter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scatter.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		bulb.add_child(scatter)
func state_name():
	if enabled:return "夜 雨" if s.time_id==3 else "阵 雨"
	return ["晴 日","夕 照","多 云","夜 游"][s.time_id]
func set_rain(on):
	enabled=on
	if on:activate()
func toggle():
	if room_change(true):return
	set_rain(not enabled)
	g.ui.notice("天气  ·  "+("开始下雨" if enabled else "雨停了，路面会逐渐变干"),2.1)
	g.ui.queue_redraw()
func advance():
	if room_change(false):return
	var key=s.time_id
	if key==2 and not enabled:set_rain(true)
	elif key==3 and enabled:set_rain(false)
	else:
		if key<2:set_rain(false)
		s.set_light((key+1)%4)
	g.ui.notice("校园光影  ·  "+state_name(),1.6)
	g.ui.queue_redraw()
func top_at(p:Vector3):
	var x=floori((p.x+640.)*2.)
	var y=floori((p.z+416.)*2.)
	if not field or x<0 or y<0 or x>=field.get_width() or y>=field.get_height():return -32.
	var c=field.get_pixel(x,y)
	return c.r8+c.g8/256.-32.
func _process(dt):
	if not is_instance_valid(s) or not g.loaded:return
	if film<0. and not enabled and idle:return
	var eye=get_viewport().get_camera_3d()
	if not eye:return
	var p=eye.global_position
	var cinematic=film>=0.
	activate()
	elapsed+=dt
	var overcast=0.
	if cinematic:
		intensity=smoothstep(.503,.80,film)
		wet=smoothstep(.504,.78,film)
		pool=smoothstep(.544,.87,film)
		overcast=smoothstep(.529,.79,film)
	elif room_rev>=0:
		apply_transition()
		overcast=max(intensity,min(wet,.75)*.77)
	else:
		intensity=move_toward(intensity,1. if enabled else 0.,dt*(.567 if enabled else .692))
		wet=move_toward(wet,1. if enabled else 0.,dt*(.305 if enabled else .088))
		pool=move_toward(pool,smoothstep(.12,.84,wet) if enabled else .0,dt*(.224 if enabled else .143))
		overcast=max(intensity,min(wet,.75)*.77)
	if cached_quality!=s.quality:
		cached_quality=s.quality
		var mm=fall.multimesh
		mm.visible_instance_count=roundi(mm.instance_count*[.501,.788,1.][clampi(s.quality,0,2)])
		for m in ground_materials:m.set_shader_parameter("rainfall_detail",0. if lightweight or s.quality==0 else 1.)
	countdown-=dt
	if countdown<=0. or p.distance_squared_to(last_point)>1.3:
		var on_roof=top_at(p)>p.y+.31
		if on_roof or g.arena.enabled:
			on_roof=not s.cast(p+Vector3.UP*.111,p+Vector3.UP*108.,1).is_empty()
		outside=not on_roof
		last_point=p;countdown=.14
	covered=lerpf(covered,0. if outside else 1.,1.-exp(-dt*7.8))
	if intensity>.005:
		ambience.volume_db=-8.3+linear_to_db(maxf(.001,intensity))-covered*14.5-(4. if g.show!="" and not cinematic else 0.)
		if not ambience.playing:ambience.play()
	elif ambience.playing:ambience.stop()
	var dusk=1. if s.time_id==3 else .0
	if cinematic:dusk=smoothstep(.23,.469,film)
	eye.cull_mask|=1<<15
	fall.visible=intensity>.003 and not s.water.underwater
	fall.global_position=p
	fx.set_shader_parameter("clock_s",elapsed)
	fx.set_shader_parameter("amount",intensity)
	fx.set_shader_parameter("night_strength",dusk)
	var wind=Vector2(1.01+.57*sin(elapsed*1.11),-.36+.39*sin(elapsed*.81))
	drift=(drift+dt*wind).posmod(270.)
	fx.set_shader_parameter("wind",wind)
	fx.set_shader_parameter("rain_drift",drift)
	fx.set_shader_parameter("lens_scale",clampf(840./maxf(1.,get_viewport().get_visible_rect().size.y),.49,1.8))
	var sites=PackedVector4Array()
	for k in 6:
		var loc=Vector4.ZERO
		if k<s.lamps.size() and s.lamps[k].is_visible_in_tree():
			var pos=s.lamps[k].global_position
			loc=Vector4(pos.x,pos.y,pos.z,maxf(.0,lamp_mix))
		sites.append(loc)
	fx.set_shader_parameter("lit_sites",sites)
	air_glow.set_shader_parameter("mix_in",intensity*(.047+.17*dusk) if not s.water.underwater else .0)
	if intensity>.0:drops_clock+=dt*smoothstep(.0,.34,intensity)
	if impacts:
		impacts.visible=fall.visible and s.quality>0 and absf(top_at(p)-p.y)<7.
		impacts.global_position=p
		if impacts.visible:
			spray.set_shader_parameter("wind",wind)
			spray.set_shader_parameter("rainfall",wet)
			spray.set_shader_parameter("pooling",pool)
			spray.set_shader_parameter("rain_flux",intensity)
			spray.set_shader_parameter("rainfall_night",dusk)
			spray.set_shader_parameter("rain_clock",drops_clock)
	for m in ground_materials:
		m.set_shader_parameter("rainfall",wet)
		m.set_shader_parameter("pooling",pool)
		m.set_shader_parameter("rainfall_night",dusk)
		m.set_shader_parameter("rain_flux",intensity)
		m.set_shader_parameter("rain_clock",drops_clock)
		m.set_shader_parameter("rain_tint",Color("#b2c8db").lerp(Color("#779aca"),dusk))
	if cinematic:s.lm[2].set_shader_parameter("night",dusk)
	s.lm[2].set_shader_parameter("rain_flux",intensity)
	s.lm[2].set_shader_parameter("rain_clock",drops_clock)
	light_scene(dusk,overcast)
	if pond_layer:pond_layer.reflect(eye,dusk)
	idle=not enabled and wet<=0. and intensity<=0. and pool<=0. and not cinematic
	if idle:
		s.sky_material.set_shader_parameter("storm",0.)
		s.sky_material.set_shader_parameter("fast_sky",-1.)
		s.set_light(s.time_id)
		for bulb in s.lamps:bulb.light_energy=5.3
		previous=-1
func light_scene(dusk,cloud):
	var cine=film>=.0
	var i=s.time_id
	if not cine and previous==i and lifted==s.up_in_air and absf(cloud-old_cloud)<.0001 and cloud>=.999:
		if Engine.get_process_frames()%20==0:s.sky_material.set_shader_parameter("cloud_offset",elapsed*.00135)
		return
	old_cloud=cloud
	lifted=s.up_in_air
	var d=[DAY,GOLD,CLOUD,BLUE][i].normalized()
	var sky=Color(["#2763a8","#46669c","#8199ad","#162842"][i])
	var rim=Color(["#cadfed","#f7b47e","#d8e3ed","#4d6682"][i])
	var sun=Color(["#fff1dd","#ffc28a","#e4edf6","#c8d7e5"][i])
	var energy=[3.44,3.26,.448,.165][i]
	var warmth=0.
	var ambient=Color(["#bedaf4","#ccd4dd","#c7d7e1","#404c5c"][i])
	var strength=[.523,.472,.785,.734][i]
	var haze=s.HAZE[i]
	var fog=Color(["#ccdfef","#eacab2","#ccdde4","#222c3b"][i])
	var ev=[.946,1.09,1.103,1.691][i]
	var day=[1.,.737,.527,.0][i]
	if cine:
		warmth=smoothstep(.0,.281,film)
		d=DAY.normalized().slerp(GOLD.normalized(),warmth)
		d=d.slerp(BLUE.normalized(),dusk)
		energy=lerpf(lerpf(3.44,2.876,warmth),.165,dusk)
		sun=Color("#fff1dd").lerp(Color("#ffb570"),warmth).lerp(Color("#c8d7e5"),dusk)
		sky=Color("#2763a8").lerp(Color("#664678"),warmth).lerp(Color("#162842"),dusk)
		rim=Color("#cadfed").lerp(Color("#ffab6a"),warmth).lerp(Color("#4d6682"),dusk)
		ambient=Color("#bedaf4").lerp(Color("#e8cbe1"),warmth).lerp(Color("#435266"),dusk)
		strength=lerpf(.516,.85,dusk)
		haze=lerpf(.00042,.00096,dusk)
		fog=Color("#ccdfef").lerp(Color("#efad85"),warmth).lerp(Color("#222c3b"),dusk)
		ev=lerpf(.97,1.618,dusk)
		day=lerpf(1.,.71,warmth)*(1.-dusk)
		if previous<0:
			s.env.sky.process_mode=Sky.PROCESS_MODE_REALTIME
			s.env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
			s.env.ambient_light_sky_contribution=0.
			s.env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
			s.env.fog_aerial_perspective=.08
			s.sky_material.set_shader_parameter("amber_sky",s.skylight[1])
			s.sky_material.set_shader_parameter("blue_sky",s.skylight[3])
		s.sky_material.set_shader_parameter("fast_sky",film)
	s.lights.look_at(-d)
	s.lights.light_color=sun.lerp(Color("#d3e4f2"),cloud*.66)
	s.lights.light_energy=lerpf(energy,lerpf(.608,.142,dusk),cloud)
	s.lights.shadow_opacity=lerpf(.969,.435,cloud)
	s.lights.light_angular_distance=lerpf(.594,2.8,cloud)
	s.env.ambient_light_color=ambient.lerp(Color("#b6c9e1").lerp(Color("#47586b"),dusk),cloud)
	s.env.ambient_light_energy=lerpf(strength,lerpf(.746,.782,dusk),cloud)
	if cine:s.env.ambient_light_energy*=lerpf(1.,.644,dusk)
	s.env.fog_light_color=fog.lerp(Color("#aabbcd").lerp(Color("#2b3846"),dusk),cloud)
	s.env.fog_density=lerpf(haze,lerpf(.00328,.00326,dusk),cloud)*(.63 if s.up_in_air else 1.)
	s.env.tonemap_exposure=lerpf(ev,lerpf(1.018,1.58,dusk),cloud)
	s.env.glow_intensity=lerpf(.114,.437,dusk)
	s.env.glow_hdr_threshold=lerpf(1.59,.903,dusk)
	sky=sky.lerp(Color("#6d839f").lerp(Color("#172433"),dusk),cloud)
	rim=rim.lerp(Color("#c9d7df").lerp(Color("#46596c"),dusk),cloud)
	s.sky_material.set_shader_parameter("storm",cloud)
	if cine or int(Engine.get_process_frames())%10==0:s.sky_material.set_shader_parameter("cloud_offset",elapsed*.00154)
	s.sky_material.set_shader_parameter("zenith",sky)
	s.sky_material.set_shader_parameter("horizon",rim)
	s.sky_material.set_shader_parameter("sun_dir",d)
	s.sky_material.set_shader_parameter("sun_tint",sun)
	for m in ground_materials+[s.lm[1]]:
		m.set_shader_parameter("night",dusk)
		m.set_shader_parameter("key_dir",d)
		m.set_shader_parameter("horizon_rgb",rim)
		m.set_shader_parameter("overhead_rgb",sky)
		m.set_shader_parameter("overcast",maxf(.842 if i==2 else 0.,cloud))
	for m in [s.lm[6],s.lm[7],s.lm[8],s.ornament,s.shoots]:
		if m:
			m.set_shader_parameter("daylight",day*(1.-cloud*.343))
			m.set_shader_parameter("key_dir",d)
	lamp_mix=maxf(dusk,cloud*.555)
	if s.lamp_group.visible!=(lamp_mix>.02):
		s.last_center=Vector3(0,2000,0)
		s.lamp_group.visible=lamp_mix>.02
	for bulb in s.lamps:bulb.light_energy=7.84*lamp_mix
	previous=i

# Optional room snapshot, independent of the destruction replay cursor.
var room_rev=-1
var room_host=false
var room_sky=-1
var requested=-1
var transition_ms=0
var transition=Vector3.ZERO

func disconnect_room():
	room_rev=-1
	room_host=false
	room_sky=-1
	requested=-1
	transition=Vector3.ZERO
	transition_ms=0

func snapshot_request():
	if requested<0 or room_rev<0 or not room_host:return []
	return [room_rev,requested]

func room_change(rain_only):
	if room_rev<0:return false
	if not room_host:
		if g.battle.active:g.battle.cue("天气跟随房主")
		else:g.ui.notice("天气跟随房主",1.7)
		return true
	var value=room_sky if requested<0 else requested
	var idx=value%4
	var showers=value>=4
	if rain_only:requested=value^4
	elif idx==2 and not showers:requested=6
	elif idx==3 and showers:requested=3
	else:requested=(idx+1)%4+(4 if showers and idx==2 else 0)
	if g.room.active:g.room.climate_changed()
	return true

func receive_room(row):
	if not (row is Array) or row.size()!=7:return
	var rev=int(row[0])
	var sky=int(row[1])
	if rev<room_rev or sky<0 or sky>7:return
	var now=Time.get_ticks_msec()
	var elapsed_ms=clampi(int(row[2]),0,15000)
	if rev==room_rev:
		transition_ms=mini(transition_ms,now-elapsed_ms)
		if requested==sky:requested=-1
		return
	var prior=room_rev
	var was_host=room_host
	room_host=int(row[6])==1
	room_rev=rev
	room_sky=sky
	transition_ms=now-elapsed_ms
	transition=Vector3(row[3],row[4],row[5])*.0001
	if requested==sky or not room_host or not was_host:requested=-1
	if s.time_id!=sky%4:s.set_light(sky%4)
	set_rain(sky>=4)
	if enabled or transition.length_squared()>.0 or not idle:
		idle=false
		apply_transition()
	if g.room.active and requested>=0:g.room.climate_changed()
	if prior>=0:
		var note="全房天气  ·  "+state_name()
		if room_host and not was_host:note="你已成为房主，可以切换天气"
		if g.battle.active:g.battle.cue(note)
		else:g.ui.notice(note,1.86)
	g.ui.queue_redraw()

func apply_transition():
	var seconds=maxf(0.,(Time.get_ticks_msec()-transition_ms)*.001)
	intensity=move_toward(transition.x,1. if enabled else 0.,seconds*(.567 if enabled else .692))
	wet=move_toward(transition.y,1. if enabled else 0.,seconds*(.305 if enabled else .088))
	if enabled:
		var target=smoothstep(.12,.84,wet)
		var lag=maxf(.0,(.12-transition.y)/.305) if target>=transition.z else .0
		pool=move_toward(transition.z,target,maxf(.0,seconds-lag)*.224)
	else:pool=move_toward(transition.z,0.,seconds*.143)
