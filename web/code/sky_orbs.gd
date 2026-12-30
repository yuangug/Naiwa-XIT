extends RefCounted
# Arcade energy spheres for Nightwing. The same impact and restoration paths
# handle the ground equipment, all destructible surfaces and water.
const NAMES=["星核","三连星","重力环"]
const TONES=["#5ddefe","#69ffbc","#dc97ff"]
# One click commits one finite sequence of arcade orbs. Durations are simulation
# seconds, so pausing and the sandbox slow-motion key affect the entire queue.
const COUNTS=[8,12,5]
const BEAT=[.14,.075,.245]
const REST=[.93,.767,1.42]
const GROUP_REST=.116
const DOOR_LEAD=.109
const DOOR_TAIL=.205
const CAST=1|2|4|1024|2048|4096|16384
var pattern=0
var charge=0.
var cooldown=0.
var remaining=0
var launch_time=0.
var batch=0
var released=0
var connected=0
var in_flight=0
var first=Vector3.ZERO
var follow_age=99.
var follow_floor=0.
var follow_enabled=false
var airborne=[]
var halos=[]
var emitted=0
var arrivals=0
var splashes=0
var last_kind=0
var last_land=Vector3.ZERO
var flash_age=99.
var active_color=Color.WHITE
var origin=Vector3.ZERO
var shells=[]
var hoops=[]
var trims=[]
var motes=[]
var cores=[]
var casing
var host

func light_skin(tint:Color,light:float):
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=tint
	m.emission_enabled=true
	m.emission=tint
	m.emission_energy_multiplier=light
	return m

func build(arena):
	host=weakref(arena)
	casing=arena.material("#193552",.47,.218)
	for i in 3:
		var col=Color(TONES[i])
		var halo=TorusMesh.new()
		halo.rings=48;halo.ring_segments=8
		halo.inner_radius=.934;halo.outer_radius=1.
		halo.material=light_skin(col,1.15)
		hoops.append(halo)
		var band=TorusMesh.new()
		band.rings=32;band.ring_segments=8
		band.inner_radius=.773;band.outer_radius=1.
		band.material=casing
		trims.append(band)
		var sphere=SphereMesh.new()
		sphere.radius=.714;sphere.height=1.428
		sphere.radial_segments=20;sphere.rings=10
		sphere.material=light_skin(lerp(col,Color.WHITE,.513),2.118)
		cores.append(sphere)
		var stream=CylinderMesh.new()
		stream.bottom_radius=.069;stream.top_radius=.006;stream.height=1.
		stream.radial_segments=10
		stream.material=halo.material
		motes.append(stream)

func draw_piece(parent,mesh,scale=1.):
	var mesh_node=MeshInstance3D.new()
	mesh_node.mesh=mesh
	mesh_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_node)
	mesh_node.scale=Vector3.ONE*scale
	return mesh_node

func reset():
	# Props are owned by Arena, including all models and fading halos.
	charge=0.;remaining=0;launch_time=0.;cooldown=0.
	batch=0;released=0;connected=0;in_flight=0;pattern=0
	follow_age=99.;first=Vector3.ZERO;origin=Vector3.ZERO;follow_enabled=false
	airborne.clear();halos.clear()
	emitted=0;arrivals=0;splashes=0;last_kind=0;flash_age=99.;last_land=Vector3.ZERO
	var a=host.get_ref() if host else null
	if a and a.controller:a.controller.wing.reset_bay()

func interval_after(sent:int):
	if pattern==1 and sent%3==0:return BEAT[1]+GROUP_REST
	return BEAT[pattern]

func can_release(hero):
	return hero!=null and hero.mode==4 and not hero.grounded and hero.air_height>=3.9 and hero.wing.crash_left<=0.

func cancel(hero):
	# Leaving the aircraft must not move any pending releases to a new spawn.
	# Already visible orbs still finish, unless the sandbox is restored.
	remaining=0
	launch_time=0.
	follow_enabled=false
	if hero!=null:hero.wing.reset_bay()

func framing():
	if not follow_enabled or released==0 or (in_flight==0 and follow_age>.79):return null
	# Keep the entire string in view instead of jumping to each new object.
	var span=first.distance_to(origin)
	var center=first.lerp(origin,.50)
	var floor_y=follow_floor
	for e in airborne:
		if e[6]==batch:floor_y=minf(floor_y,e[0].position.y)
	center.y=floor_y+clampf(30.+span*.63,30.,102.)
	return center

func fire(hero,weapon:int):
	var arena=host.get_ref()
	if not arena or not arena.enabled or hero.mode!=4 or charge>0. or remaining!=0 or arena.pulse_time>0.:return false
	if not can_release(hero) or weapon<0 or weapon>=COUNTS.size():return false
	pattern=weapon
	batch+=1
	released=0;connected=0;in_flight=0
	follow_age=99.;follow_enabled=true
	remaining=COUNTS[pattern]
	launch_time=DOOR_LEAD
	var duration=DOOR_LEAD
	for sent in range(1,remaining):duration+=interval_after(sent)
	charge=duration+REST[pattern]
	cooldown=charge
	hero.wing.bay_pulse(duration+DOOR_TAIL)
	arena.sound.emit("thunk",-18.9,1.218)
	return true

func release(hero,arena):
	var mode=pattern
	var node=Node3D.new()
	arena.props.add_child(node)
	node.position=hero.position+Vector3.DOWN*.579
	origin=node.position
	if released==0:
		first=origin
		follow_floor=origin.y
	hero.wing.bay_pulse(DOOR_TAIL)
	released+=1;in_flight+=1
	var ball=Node3D.new();node.add_child(ball)
	var radius=[.531,.423,.678][mode]
	draw_piece(ball,cores[mode],radius)
	for i in range(3):
		var ring=draw_piece(ball,trims[mode],radius*(1.+i*.123))
		ring.rotation=Vector3(.277+i*.896,.952*i,.491*i)
		var glint=draw_piece(ring,hoops[mode],1.027)
		glint.scale.y=1.354
	var ray=draw_piece(node,motes[mode])
	var light=OmniLight3D.new()
	light.light_color=Color(TONES[mode]);light.light_energy=6.528
	light.omni_range=4.16;node.add_child(light)
	airborne.append([node,ball,mode,0.,ray,.0,batch])
	var sample=arena.world.cast(node.position,node.position+Vector3.DOWN*809.,CAST)
	if sample and sample.collider.has_meta("panel"):
		arena.atlas.prime(int(sample.collider.get_meta("panel")))
		arena.atlas.prime_point(sample.position,[6.,1.63,7.8][mode])
	var step_pitch=1.+.026*float((released-1)%3)
	var gain=-14.4 if released==1 else (-20.5 if mode==1 else -17.3)
	arena.sound.emit("aether_drop",gain,[1.,1.29,.749][mode]*step_pitch)
	arena.shots+=1
	emitted+=1

func ring_wave(arena,point,normal,mode,wet):
	var dir=normal if normal.y>=.064 else Vector3.UP
	for j in 2:
		var wave=draw_piece(arena.props,hoops[mode],.198)
		wave.position=point+dir*(.177+j*.18)
		wave.quaternion=Quaternion(Vector3.UP,dir.normalized())
		halos.append([wave,-j*.139,[9.24,4.58,12.31][mode]*(.72 if j else 1.),.804 if wet else .675])
		wave.visible=j==0

func tick(arena,dt):
	charge=maxf(0.,charge-dt)
	flash_age+=dt;follow_age+=dt
	if follow_enabled and not can_release(arena.controller):cancel(arena.controller)
	if remaining>0:
		launch_time-=dt
		# Carry fractional beats forward, independent of frame rate.
		while remaining>0 and launch_time<=.000001:
			release(arena.controller,arena)
			remaining-=1
			launch_time=launch_time+interval_after(released) if remaining>0 else 0.
	for j in range(airborne.size()-1,-1,-1):
		var e=airborne[j];var mode=e[2]
		var node=e[0]
		var point=node.position
		e[3]+=dt
		var t=e[3]
		var dir=Vector3.DOWN
		var speed=[28.5,37.,23.6][mode]+minf(39.,32.*t)
		var stop=point+dir*speed*dt
		var hit=arena.world.cast(point,stop,CAST)
		if hit:
			last_land=hit.position
			last_kind=mode
			flash_age=0.
			active_color=Color(TONES[mode])
			var wet=bool(int(hit.collider.collision_layer)&4096)
			if wet:splashes+=1
			arena.impact(hit.position,dir,hit.collider,[1.21,.528,1.543][mode],mode,hit.normal,arena.world.plant_id(hit))
			ring_wave(arena,hit.position,hit.normal,mode,wet)
			arena.projectiles_hit+=1;arrivals+=1
		if hit or t>13.5 or stop.y< -76.:
			if not hit:arena.failed_shots+=1
			if e[6]==batch:
				in_flight-=1
				if hit:
					connected+=1
					follow_age=0.
					follow_floor=minf(follow_floor,last_land.y)
			node.queue_free()
			airborne.remove_at(j)
			continue
		node.position=stop
		e[1].rotation=Vector3(t*6.21,t*2.614,t*3.056)
		var extent=minf(speed*.145,t*speed*.684)
		e[4].scale.y=extent;e[4].position.y=extent*.5
		if e[5]<=0.:
			var tint=Color(TONES[mode]);tint.a=.36
			arena.dust(stop+Vector3.UP*.277,Vector3.UP*1.426,tint,.512,.334,.077)
			e[5]=.044
		e[5]-=dt
	for j in range(halos.size()-1,-1,-1):
		var e=halos[j];e[1]+=dt
		if e[1]<0.:continue
		var t=e[1]/e[3]
		if t>=1.:
			e[0].queue_free()
			halos.remove_at(j);continue
		var r=.554+(1.-pow(1.-t,2.38))*e[2]
		e[0].visible=true
		e[0].scale=Vector3(r,.342,r)
		e[0].transparency=smoothstep(.183,1.,t)
