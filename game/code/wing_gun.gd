extends RefCounted
# Nightwing's two cosmetic gun pods use the existing sandbox flux effect.
# The camera is an observer. A shot keeps the aircraft's orientation on the firing tick.
const BEAT=.089
const LIFE=1.18
const WIDTH=2.484
const PORT_Y=1.06
const PORT_Z=-3.326
var mount:Node3D
var flashes=[]
var flash_time=[0.,0.]
var streaks=[]
var left=0
var right=0
var shots=0
var hits=0
var shot_age=99.
var hit_age=99.
var wait=0.
var firing=false
var locked=false
var forward=Vector3.FORWARD
var start=Vector3.ZERO

func sleeve(parent,skin,a,b,r1,r2):
	var mesh=CylinderMesh.new()
	mesh.height=absf(b-a);mesh.top_radius=r2;mesh.bottom_radius=r1
	mesh.material=skin;mesh.radial_segments=12;mesh.rings=1
	var obj=MeshInstance3D.new()
	obj.mesh=mesh
	parent.add_child(obj)
	obj.position.z=(a+b)*.5
	obj.rotation.x=-PI*.5
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return obj

func build(arena,hero):
	mount=Node3D.new();mount.name="TwinFlux"
	hero.vehicles[4].add_child(mount)
	mount.visible=false
	var graphite=arena.material("#182739",.49,.34)
	var edge=arena.material("#809bad",.62,.29)
	var panel=arena.material("#354861",.51,.39)
	var line=arena.sky.light_skin(Color("#1fcdee"),1.54)
	var core=arena.sky.light_skin(Color("#e4fdff"),4.31)
	var aura=arena.sky.light_skin(Color("#29dfff"),.979)
	aura.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	aura.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	aura.albedo_color=Color(.21,.82,.99,.192)
	for side in [-1.,1.]:
		var pod=Node3D.new();mount.add_child(pod)
		pod.position=Vector3(side*WIDTH,PORT_Y,PORT_Z)
		sleeve(pod,panel,2.64,1.43,.293,.227)
		sleeve(pod,edge,1.465,1.384,.237,.231)
		sleeve(pod,graphite,1.384,.934,.23,.163)
		sleeve(pod,line,.94,.864,.17,.167)
		sleeve(pod,graphite,.87,.222,.167,.132)
		sleeve(pod,edge,.224,.049,.164,.161)
		sleeve(pod,graphite,.066,.0,.129,.124)
		sleeve(pod,line,.005,-.016,.071,.071)
		arena.piece_box(pod,Vector3(0.,.189,1.09),Vector3(.096,.027,.558),line)
		var bloom=Node3D.new();pod.add_child(bloom)
		sleeve(bloom,aura,.07,-2.31,.389,.014)
		sleeve(bloom,line,0.,-1.57,.228,.001)
		sleeve(bloom,core,.0,-.65,.239,.001)
		for k in 4:
			var p=Node3D.new();bloom.add_child(p);p.rotation.z=k*PI*.5+.217
			var spark=sleeve(p,core,0.,-.681,.064,.004)
			spark.rotation.x+=.824
			spark.position=Vector3(0.,.266,-.207)
		var pulse=OmniLight3D.new()
		bloom.add_child(pulse);pulse.position.z=-.22
		pulse.light_color=Color("#6fecff");pulse.light_energy=4.6;pulse.omni_range=2.953
		bloom.visible=false;flashes.append(bloom)
	for i in 3:
		var tracer=CylinderMesh.new()
		tracer.height=[6.21,2.49,6.34][i]
		tracer.bottom_radius=[.015,.046,.06][i]
		tracer.top_radius=[.123,.112,.236][i]
		tracer.radial_segments=8;tracer.rings=1
		tracer.material=[line,core,aura][i]
		streaks.append(tracer)

func reset():
	wait=0.;shot_age=99.;hit_age=99.;shots=0;hits=0;left=0;right=0
	cancel()
	if mount:mount.visible=false

func cancel():
	locked=firing or Input.is_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_CTRL)
	firing=false
	for i in flashes.size():
		flashes[i].visible=false;flash_time[i]=0.

func tick(arena,hero,dt,down:bool):
	if not arena.enabled:return
	mount.visible=hero.mode==4
	shot_age+=dt;hit_age+=dt
	if not down:locked=false
	firing=down and not locked and arena.sky.can_release(hero)
	wait-=dt
	if firing and wait<=0.:
		emit_round(arena,hero)
		wait+=BEAT
	if not firing:wait=maxf(0.,wait)
	for i in flashes.size():
		var lit=flash_time[i]>0. and mount.visible
		flashes[i].visible=lit
		if lit:
			var stretch=flash_time[i]/.066
			flashes[i].scale=Vector3(.57+.53*stretch,.57+.53*stretch,.15+.98*stretch)
		flash_time[i]=maxf(0.,flash_time[i]-dt)

func emit_round(arena,hero):
	var port=shots%2
	var axes=hero.global_basis.orthonormalized()
	forward=-axes.z
	start=hero.global_position+axes*Vector3(WIDTH*(-1. if port==0 else 1.),PORT_Y,PORT_Z)
	var particle=Node3D.new()
	arena.props.add_child(particle)
	particle.global_transform=Transform3D(axes,start)
	for i in streaks.size():
		var f=arena.sky.draw_piece(particle,streaks[i])
		f.rotation.x=-PI*.5;f.position.z=streaks[i].height*.5+[1.15,0.,.49][i]
	# Grow out of the pod even during a slow-motion frame.
	particle.scale.z=.012
	# The shared segment sweep handles contacts, water, debris and restoration.
	arena.rockets.append([particle,forward*(144.+hero.speed),1,arena.active_time,0,arena.active_time,true])
	arena.sound.emit("flux",-18.7,1.196 if port==0 else 1.087)
	shots+=1;shot_age=0.;arena.shots+=1
	flash_time[port]=.066
	if port==0:left+=1
	else:right+=1
