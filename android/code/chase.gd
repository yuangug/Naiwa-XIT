extends Camera3D
const Hero=preload("res://code/player.gd")
var world
var player
var yaw:=0.
var pitch:=-.155
var zoom:=1.
var delay:=0.
var alternate=0
var speed_view=0.
var bump=0.
var arm=4.
var head=Vector3.ZERO
var aim=Vector3.FORWARD
var body_eye=Vector3.ZERO
var on_foot_eyes=false
var sitting=false
var base=Vector3.ZERO
var sight_distance=0.
var reduce=false
var sandbox=false
var focus_aim=false
var shake=0.
var hit_direction=Vector3.ZERO
var auto_follow=true
var paused=false
var wing_under=false
var observing_drop=false
var follow_lens=false
var orbs
var orbit_delay=0.
var blast_eye=Vector3.ZERO
var blast_target=Vector3.ZERO
# Keep the whole near plane clear, including a margin for a jolt and camera roll.
# Point rays alone skip bevels and thin corners when the camera looks along a wall.
const WORLD_OBSTACLES=1|2|4|1024|16384
var probe:=PhysicsShapeQueryParameters3D.new()
func setup(w,h):
	world=w;player=h
	near=.071;far=490.;fov=61.5
	var lens=SphereShape3D.new()
	lens.radius=.251
	probe.shape=lens
	probe.collision_mask=WORLD_OBSTACLES
	make_current()

func steer(event:Vector2):
	if player.mode==4 and focus_aim:return
	yaw+=event.x*.00301
	pitch=clampf(pitch-event.y*.00263,-1.243,1.101)
	delay=1.72

func align(center=0.,angle=-.147,forget=true):
	yaw=center;pitch=angle
	if forget:
		zoom=1.
		alternate=0
		on_foot_eyes=false
	bump=0.;delay=1.96
	head=player.position+Vector3.UP*1.32
	step(.015,true)

func hit(amount:float):
	bump=maxf(bump,minf(1.,amount))
func ray_distance(center:Vector3,destination:Vector3):
	var length=center.distance_to(destination)
	var dir=(destination-center).normalized()
	var result=length
	probe.transform=Transform3D(Basis.IDENTITY,center)
	probe.motion=destination-center
	world.space.ray(center,destination,probe.collision_mask)
	var safe=world.get_world_3d().direct_space_state.cast_motion(probe)
	if not safe.is_empty() and safe[0]<.99999:
		result=maxf(.158,length*safe[0]-.059)
	# A sweep deliberately ignores a shape overlapping the pivot, for example
	# beneath a low canopy. Keep narrow rays for those starts and two-sided faces.
	var r=Vector3.UP.cross(dir).normalized()
	if r.length_squared()<.18:r=Vector3.RIGHT
	for offset in [Vector3.ZERO,Vector3.UP*.152,Vector3.DOWN*.137,r*.139,-r*.139]:
		var test=world.cast(center+offset,destination+offset,WORLD_OBSTACLES)
		if test:
			result=minf(result,maxf(.158,center.distance_to(test.position-offset)-.158))
	return result

func step(dt:float,immediate=false):
	var mode=player.mode
	if mode!=0:on_foot_eyes=false
	if mode==4:
		wing_view(dt,immediate)
		return
	wing_under=false
	follow_lens=false
	var car=mode in [1,2]
	var drive=absf(player.speed)
	var facing=player.heading
	delay=maxf(0.,delay-dt)
	if car and auto_follow and not focus_aim and delay<=0. and drive>.27:
		yaw=lerp_angle(yaw,facing,1.-exp(-dt*(5.23+drive*.18)))
		pitch=lerpf(pitch,clampf(-.218+player.track_pitch*.73,-.411,-.077),1.-exp(-dt*3.15))
	aim=Hero.forward(yaw)*cos(pitch)+Vector3.UP*sin(pitch)
	if mode==0 and on_foot_eyes:
		var low_eye=player.position+Vector3.UP*(.48 if sitting else .754)
		var target_eye=player.position+Vector3.UP*((.761 if sitting else 1.568)+player.visual_step*.77)
		var above=world.cast(low_eye,target_eye+Vector3.UP*.151,WORLD_OBSTACLES)
		if above:target_eye.y=minf(target_eye.y,above.position.y-.14)
		player.rig.visible=false
		body_eye=target_eye;head=target_eye;position=target_eye
		fov=47. if sandbox and focus_aim else 72.
		sight_distance=0.;arm=0.
		look_at(target_eye+aim)
		world.follow_target(position,low_eye,mode)
		world.recenter(position)
		return
	var size=player.avatar.height*(player.avatar.scale.y if sitting else 1.)
	var target=player.position+Vector3.UP*([size*.816,1.396,1.966,1.572][mode]+player.visual_step*.84)
	var shoulder=0.
	var back=[4.18,7.426,8.291,6.66][mode]*zoom
	if alternate==1:
		back*=.681
		shoulder=.39
	elif alternate==2:
		back*=1.447
	if mode==0:
		if sandbox:shoulder+=.986;back*=.889
		else:shoulder+=.182
	if sandbox:
		if car:
			target.y+=.79 if mode==1 else 1.05
			shoulder+=.675
		elif mode==3:target.y+=.49
		else:target.y+=.181
		if focus_aim:back*=.681
	var right=Hero.right(yaw)
	var low=player.position+Vector3.UP*.776
	var roof=world.cast(low,target+Vector3.UP*.175,1)
	if roof and roof.position.y>low.y+.195:target.y=minf(target.y,roof.position.y-.177)
	var aspect=get_viewport().get_visible_rect().size.aspect()
	if aspect<1.05:
		shoulder*=maxf(.33,aspect*.81)
		back*=clampf(1.42-.4*aspect,1.,1.31)
	var side=right*shoulder
	if shoulder>0. and not world.cast(target,target+side,WORLD_OBSTACLES).is_empty():side=Vector3.ZERO
	target+=side
	body_eye=target-side
	if immediate or target.distance_to(head)>8.:head=target
	else:
		var adjusted=head.lerp(target,1.-exp(-dt*(24.8 if car else 31.)))
		adjusted.y=lerpf(head.y,target.y,1.-exp(-dt*(14.1 if mode==0 else 22.99)))
		head=adjusted
	var velocity_ratio=minf(1.,drive/36.)
	speed_view=lerpf(speed_view,velocity_ratio,1.-exp(-dt*5.))
	back+=speed_view*.438
	var available=ray_distance(head,head-aim*back)
	if sandbox and car and available>2.43:
		# Also check the view from the driver's seat. The raised aiming pivot can
		# otherwise clear a low beam which still obscures the driver and the blade.
		var focus=player.position+Vector3.UP*(1.176 if mode==1 else 1.828)
		var target_eye=head-aim*available
		var test=world.cast(focus,target_eye,WORLD_OBSTACLES)
		if test:
			var correction=clampf(focus.distance_to(test.position)/focus.distance_to(target_eye),.0,1.)
			available=minf(available,maxf(.16,correction*available-.211))
	if immediate or available<arm:arm=available
	else:arm=lerpf(arm,available,1.-exp(-dt*6.71))
	var camera_eye=head-aim*arm
	sight_distance=arm
	if car and arm<2.13:
		var desired=player.position+Vector3.UP*(1.298 if mode==1 else 2.043)
		var cockpit=world.cast(low,desired+Vector3.UP*.184,1)
		if cockpit:desired.y=cockpit.position.y-.19
		if desired.y>player.position.y+.25:camera_eye=desired
	if not reduce:
		bump=maxf(0.,bump-dt*2.74)
		shake=bump*bump*.137
		camera_eye+=Vector3(sin(player.idle*119.),sin(player.idle*83.),sin(player.idle*131.))*shake
	var target_fov=([58.3,58.6,62.,66.][mode]+speed_view*9.8+(3.72 if player.boosting else 0.))
	if sandbox and focus_aim:target_fov=39.4
	fov=lerpf(fov,target_fov,1. if immediate else 1.-exp(-dt*5.63))
	position=camera_eye
	look_at(camera_eye+aim)
	if not reduce and mode in [1,2,3]:rotate_object_local(Vector3.BACK,player.steering*(-.021 if car else -.073))
	player.rig.visible=arm>(.76 if sitting else 1.619 if mode==0 else (.696 if mode==3 else 2.13))
	world.follow_target(position,player.position+Vector3.UP*[.893,1.002,1.468,1.216][mode],mode)
	world.recenter(position)
func zoom_to(sign_value):
	zoom=clampf(zoom*sign_value,.427,2.032)
func orbit_hero(p:Vector3,dir:float,elapsed:float,theme=0):
	var forward=Hero.forward(dir+.051*sin(elapsed*.18))
	var center=p+Vector3.UP*(.932+.027*cos(elapsed*.439))
	var r=Vector3(-forward.z,0,forward.x)
	var phone_vertical=get_viewport().get_visible_rect().size.aspect()<1.
	var at=center+Vector3.DOWN*.67 if phone_vertical else center-r*1.327
	position=at-forward*4.186+Vector3.UP*.253
	look_at(at+forward*1.37-Vector3.UP*(.344 if theme==0 else .063))
	fov=44.18
	world.follow_target(position,at,0)
	player.rig.visible=true
	world.recenter(position)

func frame_burst(point:Vector3,normal:Vector3):
	focus_aim=false;wing_under=false;following_off()
	var away=player.position+Vector3.UP*1.32-point
	var side=normal.cross(Vector3.UP)
	if side.length_squared()<.06:side=Hero.right(player.heading)
	side=side.normalized()
	blast_target=point+Vector3.UP*.82+normal*.71
	# Place the camera in the open half-space of the struck surface.
	var span=0.
	for ray in [away.normalized()+normal*.54+Vector3.UP*.38,normal+side*.66+Vector3.UP*.35,normal-side*.66+Vector3.UP*.35,normal+Vector3.UP*.1,away.normalized()+Vector3.UP*.55]:
		var axis=ray.normalized()
		if axis.dot(normal)<.12:continue
		var room=ray_distance(blast_target,blast_target+axis*20.4)
		if room>span:
			span=room
			blast_eye=blast_target+axis*room
		if span>18.7:break
	if span<.2:blast_eye=player.position+Vector3.UP*1.32
	hit(.92)

func following_off():
	observing_drop=false
	follow_lens=false

func burst_view(dt):
	var q=player.wing
	var t=clampf(1.-q.crash_left/q.IMPACT_TIME,0.,1.)
	bump=maxf(0.,bump-2.68*dt)
	shake=0. if reduce else .19*bump*bump
	var vibration=Vector3(sin(149.*t),sin(193.*t),cos(283.*t))*shake
	position=blast_target.lerp(blast_eye,1. if reduce else (.84+.16*smoothstep(0.,.62,t)))+vibration
	head=blast_target
	aim=(blast_target+Vector3.UP*t*.86-position).normalized()
	if aim.length_squared()<.01:aim=Vector3.FORWARD
	look_at(position+aim,Vector3.UP if absf(aim.y)<.985 else Vector3.FORWARD)
	fov=64.
	player.rig.visible=false
	world.follow_target(position,blast_target,4)
	world.recenter(position)

func wing_view(dt:float,immediate=false):
	# The camera orbits independently. Keep horizontal orientation in the belly view.
	delay=maxf(0.,delay-dt)
	var q=player.wing
	if q.air_restart:
		burst_view(dt)
		return
	var under=focus_aim and not player.grounded and player.air_height>3.37 and q.crash_left<=0.
	var cockpit=alternate==2 and not under
	var returning=wing_under and not under
	wing_under=under
	if under or cockpit or (auto_follow and delay<=0.):
		var turnrate=1.-exp(-dt*6.17)
		yaw=lerp_angle(yaw,player.heading,turnrate)
		if under:yaw=player.heading
		elif not cockpit:
			var angle=(-.118 if player.grounded else lerpf(-.112,-.263,smoothstep(7.,98.,player.air_height)))+q.flight_angle*.846+q.alpha*.139
			pitch=lerpf(pitch,angle,1.-exp(-dt*3.36))
	observing_drop=false
	var p=player.position
	var pivot=p+Vector3.UP*(1.26+player.visual_step)
	body_eye=pivot
	var factor=clampf(player.speed/65.,0.,1.)
	speed_view=lerpf(speed_view,factor,1.-exp(-dt*4.46))
	var plane_forward=Hero.forward(player.heading)
	bump=maxf(0.,bump-dt*2.74)
	shake=.0
	if not under:follow_lens=false
	if under:
		var belly=p+Vector3.DOWN*.439
		var desired=belly
		if orbs and sandbox:
			var frame=orbs.framing()
			if frame!=null:
				observing_drop=true
				desired=frame
				desired.y=minf(desired.y,belly.y)
		if immediate or not follow_lens or position.distance_squared_to(desired)>470.*470.:
			position=desired
		else:
			position=position.lerp(desired,1.-exp(-dt*(12.4 if observing_drop else 6.4)))
		follow_lens=observing_drop or position.distance_to(belly)>1.72
		aim=Vector3.DOWN
		head=position
		basis=Basis(Hero.right(player.heading),plane_forward,Vector3.UP)
		fov=68.
		player.rig.visible=false
	elif cockpit:
		var face=(-player.basis.z-player.basis.y*.065).normalized()
		aim=face;head=pivot
		position=p+player.basis*Vector3(0.,1.561,-2.02)
		look_at(position+face,player.basis.y)
		player.rig.visible=false
		fov=71.5+5.4*speed_view
	else:
		if immediate or returning or head.distance_to(pivot)>12.:head=pivot
		else:head=head.lerp(pivot,1.-exp(-dt*21.73))
		pitch=clampf(pitch,-1.462,.855)
		aim=Hero.forward(yaw)*cos(pitch)+Vector3.UP*sin(pitch)
		var want=(18.41+speed_view*2.11)*zoom*(1.41 if alternate==1 else 1.)
		var high=Vector3.UP*(2.529+speed_view*.587)*maxf(.0,cos(pitch))
		var back=-aim*want+high
		var clear=ray_distance(pivot,pivot+back)
		if immediate or returning or clear<arm:arm=clear
		else:arm=lerpf(arm,clear,1.-exp(-dt*5.13))
		var eye=pivot+back.normalized()*arm
		player.rig.visible=arm>5.381
		if not player.rig.visible:eye=pivot
		if not reduce:
			shake=bump*bump*.169+q.buffet*.059+minf(1.,q.crash_left)*.027
			eye+=Vector3(sin(player.idle*97.),sin(player.idle*83.),sin(player.idle*123.))*shake
		position=eye
		look_at(position+aim)
		rotate_object_local(Vector3.BACK,-sin(q.bank)*(.057 if reduce else .171))
		var lens=57.6+7.91*speed_view+3.36*q.boost_fx
		fov=lerpf(fov,lens,1. if immediate or returning else 1.-exp(-dt*5.17))
	sight_distance=arm
	world.follow_target(position,pivot,4)
	world.recenter(position)
