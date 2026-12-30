extends RefCounted
# Simplified, assisted jet for a compact game world. SI units, no wind.
# The air path is integrated from forces. Attitude is an angle of attack and
# a slip relative to this path. Roll redirects lift, not the velocity vector.
const Field=preload("res://code/airfield.gd")
const GRAVITY=9.81
const LOAD=.0078
const THRUST=7.34
const STANCE=.96
const MAX_LEVEL=645.
const AIRSPACE=3575.
const ROTATE=33.
const STALL_A=.286
const CLEAN=.324
const SLOPE=4.66
var bank=0.
# Continuous phase for roll control. bank is the signed orientation shown by the HUD.
var roll_phase=0.
var roll_command=0.
var roll_hold=0.
var roll_direction=0.
var roll_goal=0.
var roll_path=0.
var roll_restore=0.
var roll_auto=false
var roll_latch=false
var roll_active=0.
var roll_count=0
var roll_delta=0.
var roll_feedback=0.
var roll_side=0.
var tilt=0.
var spool=0.
var throttle=0.
var alpha=0.
var slip=0.
var rudder=0.
var roll_rate=0.
var pitch_rate=0.
var stick=0.
var mouse=0.
var gear=0.
var gear_down=false
var flap_level=0
var flap_value=0.
var stalled=false
var buffet=0.
var load_g=0.
var flight_angle=0.
var ground_roll=0.
var last_sink=0.
var yaw_rate=0.
var rotation_ok=false
var brake_hold=0.
var launch_mode=0
var warning=""
var warning_left=0.
var near_limit=false

func clear_controls():
	zero_roll()
	roll_count=0;roll_feedback=0.;roll_side=0.
	tilt=0.;spool=0.;throttle=0.
	alpha=0.;slip=0.;rudder=0.;roll_rate=0.;pitch_rate=0.
	stick=0.;mouse=0.;gear=0.;gear_down=false
	flap_level=0;flap_value=0.;stalled=false;buffet=0.;load_g=0.
	flight_angle=0.;ground_roll=0.;last_sink=0.;yaw_rate=0.
	rotation_ok=false;brake_hold=0.;launch_mode=0
	warning="";warning_left=0.;near_limit=false

func zero_roll():
	bank=0.;roll_phase=0.;roll_command=0.;roll_hold=0.;roll_direction=0.
	roll_goal=0.;roll_path=0.;roll_restore=0.;roll_auto=false;roll_latch=false;roll_active=0.;roll_rate=0.
	roll_delta=0.;roll_feedback=0.

func pitch_input(dy:float):
	# Positive screen Y is a pull. Mouse travel is collected between ticks.
	mouse=clampf(mouse+dy*.0098,-1.,1.)

func toggle_gear(body):
	if body.grounded or (gear_down and body.air_height<1.9):
		return "机轮承重中，离地后再收起"
	gear_down=not gear_down
	return "起落架放下中" if gear_down else "起落架收起中"

func cycle_flap():
	flap_level=(flap_level+1)%3
	return ["襟翼收起","襟翼一档　·　起飞","襟翼二档　·　着陆"][flap_level]

func polar(a):
	var loss=smoothstep(STALL_A,.482,a)+smoothstep(.214,.43,-a)
	var cl=(CLEAN+flap_value*.178+SLOPE*clampf(a,-.231,STALL_A))*(1.-.853*loss)
	var cd=.065+.058*cl*cl+.039*gear+.0226*flap_value+.78*absf(slip)+.492*loss
	return Vector2(cl,cd)

func trim(v,angle):
	var q=LOAD*v*v
	var cl=GRAVITY*cos(angle)/maxf(.01,q)
	var a=(cl-CLEAN-flap_value*.178)/SLOPE
	# Account for the small component of engine thrust normal to the path.
	for j in 3:
		var drag=q*polar(a).y
		spool=clampf((drag+GRAVITY*sin(angle))/(THRUST*cos(a)),0.,1.)
		a=(cl-THRUST*spool*sin(a)/q-CLEAN-flap_value*.178)/SLOPE
	throttle=spool
	alpha=a
	tilt=a+angle

func setup(body,entry):
	clear_controls()
	launch_mode=entry
	body.speed=0.;body.ascent=0.;body.steering=0.;body.brake=0.
	body.velocity=Vector3.ZERO;body.grounded=entry==1
	if entry!=0:
		body.heading=PI*.5
		gear_down=true;gear=1.
		flap_level=entry;flap_value=float(entry)
		body.position=Field.START+Vector3.UP*STANCE
	if entry==2:
		body.position=Field.GATE+Vector3.UP*(STANCE+28.52)
		flight_angle=-.061
	if entry!=1:
		body.speed=34.8 if entry==2 else 54.
		trim(body.speed,flight_angle)
		body.velocity=(body.forward(body.heading)*cos(flight_angle)+Vector3.UP*sin(flight_angle))*body.speed
		body.ascent=body.velocity.y
	body.basis=Basis(Vector3.UP,-body.heading)*Basis(Vector3.RIGHT,tilt)
	load_g=1.

func pilot(body,dt,u:Dictionary):
	var power=clampf(u.z,-1.,1.)
	throttle=clampf(throttle+power*.541*dt,0.,1.)
	spool=lerpf(spool,throttle,1.-exp(-dt*(2.24 if throttle>spool else 1.89)))
	gear=move_toward(gear,float(gear_down),dt*.678)
	flap_value=move_toward(flap_value,float(flap_level),dt*.937)
	body.brake=move_toward(body.brake,float(u.get("brake",false)),dt*3.91)
	rudder=lerpf(rudder,u.get("rudder",0.),1.-exp(-dt*5.21))
	roll_command=clampf(u.x,-1.,1.)
	roll_feedback=maxf(0.,roll_feedback-dt)
	var turn=signf(roll_command) if absf(roll_command)>.85 else 0.
	if turn==0.:
		roll_latch=false
		roll_hold=0.
	elif body.grounded:
		roll_hold=0.;roll_latch=true
	elif turn!=roll_direction:
		roll_hold=0.;roll_latch=false
	if not body.grounded and turn!=0.:roll_hold+=dt
	roll_direction=turn
	if roll_auto and turn!=0. and turn*(roll_goal-roll_phase)<0.:
		roll_auto=false;roll_restore=0.
		roll_latch=true
	if not body.grounded and turn!=0. and u.get("fast",false) and not roll_latch and not roll_auto and not stalled:
		roll_auto=true
		roll_latch=true
		roll_delta=0.
		roll_goal=roll_phase+turn*TAU
		if roll_restore<=.0:roll_path=flight_angle
		roll_restore=6.8
	var stick_roll=roll_command
	if roll_auto:stick_roll=signf(roll_goal-roll_phase)
	elif roll_latch and u.get("fast",false):stick_roll=0.
	body.steering=lerpf(body.steering,stick_roll,1.-exp(-dt*7.4))
	stick=lerpf(stick,clampf(mouse+u.get("stick",.0),-1.,1.),1.-exp(-dt*11.2))
	mouse*=exp(-dt*1.52)
	if absf(mouse)<.001:mouse=0.
	if absf(stick)<.001:stick=0.
	body.current_rise=stick
	warning_left=maxf(0.,warning_left-dt)
	near_limit=Vector2(body.position.x,body.position.z).length()>AIRSPACE-392.

func on_wheels(body,dt):
	var v=body.speed
	var wheel_rate=minf(.729,v*.115)
	var want=rudder*lerpf(wheel_rate,.089,smoothstep(7.,48.,v))
	yaw_rate=lerpf(yaw_rate,want,1.-exp(-dt*6.))
	body.heading=wrapf(body.heading+yaw_rate*dt,-PI,PI)
	var q=LOAD*v*v
	rotation_ok=v>=ROTATE
	var tail=smoothstep(24.6,36.,v)
	var aim=clampf(stick*.264*tail,0.,.229)
	if tilt>0. and body.brake<.1 and v>24.:aim=maxf(aim,tilt-dt*.662)
	pitch_rate=lerpf(pitch_rate,clampf((aim-tilt)*5.13,-.324,.315),1.-exp(-dt*8.))
	tilt=clampf(tilt+pitch_rate*dt,0.,.229)
	alpha=tilt
	var coeff=polar(alpha)
	# Nosewheel on the ground limits incidence. Lifting the nose transfers
	# load from wheels to wing. Holding W alone should never trigger rotation.
	var up=q*coeff.x*lerpf(.166,1.,smoothstep(.003,.087,tilt))+spool*THRUST*sin(tilt)
	var decel=q*(coeff.y+.14*body.brake)+.224+body.brake*7.61
	v=clampf(v+(THRUST*spool*cos(tilt)-decel)*dt,0.,108.)
	body.speed=v
	body.velocity=body.forward(body.heading)*v
	body.basis=Basis(Vector3.UP,-body.heading)*Basis(Vector3.RIGHT,tilt)
	load_g=up/GRAVITY
	ground_roll+=v*dt
	if up>GRAVITY*1.018 and v>27. and body.brake<.23:
		body.grounded=false
		body.velocity.y=(up-GRAVITY)*dt
		pitch_rate=0.;slip=0.;yaw_rate=0.;rotation_ok=false
		warning="离地";warning_left=1.5

func wheels_height():
	return STANCE*cos(tilt)+.733*sin(maxf(.0,tilt))

func roll(body,control,dt):
	var held=smoothstep(.56,1.07,roll_hold)
	var spinning=roll_auto or held>.1 or absf(bank)>1.24
	roll_active=move_toward(roll_active,1. if spinning else 0.,dt*(4.3 if spinning else .77))
	var rate=body.steering*lerpf(1.193,3.12,held)*control
	if roll_auto:
		var gap=roll_goal-roll_phase
		# A discrete assist for a single turn. Rotation and lift still use the normal physics ticks.
		var target=signf(gap)*minf(3.24*control,sqrt(2.*9.4*absf(gap)))
		roll_rate=move_toward(roll_rate,target,dt*10.7)
		if stalled:roll_auto=false
	else:
		rate-=sin(bank)*.044
		if absf(body.steering)<.036 and absf(bank)<.208:rate-=bank*2.35
		roll_rate=lerpf(roll_rate,rate,1.-exp(-dt*(10.68 if roll_hold==0. and roll_active>.12 else 6.276)))
	var step=roll_rate*dt
	var done=roll_auto and absf(roll_goal-roll_phase)<=maxf(.00015,absf(step)) and (roll_goal-roll_phase)*step>=0.
	if done:
		step=roll_goal-roll_phase
		roll_rate=0.
		roll_auto=false
		body.steering=0.
		roll_hold=0.
	roll_phase+=step
	roll_delta+=step
	bank=wrapf(roll_phase,-PI,PI)
	if absf(roll_delta)>=TAU-.00001 or done:
		roll_side=signf(roll_delta)
		roll_count+=1
		roll_feedback=1.05
		roll_delta=0. if done else roll_delta-roll_side*TAU
	if absf(bank)<.09 and absf(roll_rate)<.08 and not roll_auto and roll_hold==0.:
		roll_delta=0.
	if absf(roll_phase)>TAU*1024. and not roll_auto:roll_phase=bank

func in_air(body,dt):
	var velocity:Vector3=body.velocity
	var v=maxf(velocity.length(),.15)
	var horizontal=Vector2(velocity.x,velocity.z).length()
	var course=atan2(velocity.x,-velocity.z) if horizontal>.14 else body.heading
	flight_angle=atan2(velocity.y,horizontal)
	var q=LOAD*v*v
	var control=smoothstep(7.,31.,v)
	roll(body,control,dt)
	var slip_goal=(rudder*.139-.014*roll_rate)*control
	slip=lerpf(slip,slip_goal,1.-exp(-dt*4.22))
	# Neutral fly-by-wire trim unloads the stick after a manoeuvre. It cannot
	# create lift at low airspeed. Full aft stick can exceed the stall angle.
	# Ease smoothly through knife-edge flight. Inverted flight requires negative lift.
	# Assistance only changes commanded incidence. Gravity and drag keep acting.
	var c=cos(bank+roll_rate*.19*roll_active)
	var roll_trim=clampf(1.22*c/(c*c+.22),-1.29,1.29)
	var recovery=clampf(-flight_angle*3.2,-.08,.58)*roll_active*(1.-absf(stick))*smoothstep(28.,50.,v)
	# For one-turn assist, damp the path error with lift. Pilot pitch input takes priority.
	if stalled or absf(stick)>.047 or (roll_direction!=0. and not roll_auto and not roll_latch):
		roll_restore=0.
	if roll_restore>0.:
		roll_restore=maxf(.0,roll_restore-dt)
		var diff=sin(roll_path-flight_angle)*v
		var loop_gain=.163 if not roll_auto else .152
		recovery=clampf(diff*loop_gain,-.45,.68)*smoothstep(27.,46.,v)*smoothstep(.0,.82,roll_restore)
	var balance=GRAVITY*(cos(flight_angle)+recovery)*roll_trim-THRUST*spool*sin(alpha)
	var neutral=clampf((balance/maxf(q,.462)-CLEAN-flap_value*.178)/SLOPE,-.196,.338)
	var authority=clampf(15.13/maxf(q,2.21),.127,1.28)
	var command=stick*(.413 if stick>0. else .215)*authority
	var aim=neutral+command
	if flight_angle>.782 or body.position.y>MAX_LEVEL-141.:
		aim=minf(aim,neutral-.051*smoothstep(.782,1.01,flight_angle)-.117*smoothstep(MAX_LEVEL-141.,MAX_LEVEL-32.,body.position.y))
	if flight_angle< -1.021:
		aim=maxf(aim,neutral+.132*smoothstep(1.021,1.366,-flight_angle))
		if not roll_auto and roll_direction==0.:
			roll_phase+=move_toward(bank,0.,dt*1.2)-bank
			bank=wrapf(roll_phase,-PI,PI)
	if stalled:
		aim=minf(aim,.038+.367*maxf(0.,stick))
		if v<20.:aim=minf(aim,.093)
	var desired=clampf((aim-alpha)*4.96,-.886,.741)
	pitch_rate=lerpf(pitch_rate,desired,1.-exp(-dt*12.6))
	alpha=clampf(alpha+pitch_rate*dt,-.316,.512)
	if alpha>STALL_A or alpha< -.211 or v<18.:stalled=true
	elif alpha<.207 and alpha> -.127 and v>26.4:stalled=false
	buffet=lerpf(buffet,maxf(float(stalled),smoothstep(.223,.29,alpha)),1.-exp(-dt*5.52))
	var path=Basis(Vector3.UP,-course)*Basis(Vector3.RIGHT,flight_angle)*Basis(Vector3.BACK,-bank)
	var axes=path*Basis(Vector3.UP,-slip)*Basis(Vector3.RIGHT,alpha)
	var nose=-axes.z
	body.basis=axes
	body.heading=atan2(nose.x,-nose.z)
	tilt=asin(clampf(nose.y,-1.,1.))
	var coeff=polar(alpha)
	var lift=q*coeff.x
	load_g=lift/GRAVITY
	var drag=q*(coeff.y+.328*body.brake)
	var force=Vector3.DOWN*GRAVITY + path.y*lift + path.z*drag + nose*(spool*THRUST)
	force+=path.x*(slip*minf(40.,q*1.74))
	body.velocity+=force*dt
	body.speed=body.velocity.length()
