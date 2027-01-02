extends Node3D
# Same radius, endpoints and azimuth as templates/fields.py. Project each step onto
# the centre of the running lanes, preserving the distance when changing lanes.
const R=40.6
const HALF=(400.-TAU*36.8)*.25
const TURN=PI*R
const LENGTH=2.*TURN+4.*HALF
const GATES=20
const STEP=LENGTH/GATES
var game
var center=Vector3.ZERO
var east=Vector3.RIGHT
var north=Vector3.FORWARD
var start=0.
var previous=0.
var old=Vector3.ZERO
var done=0.
var next=1
var clock=0.
var active=false
var ready_at=0.
var assisted=true
var cross=false
var outside=0.
var arrows=[]
var centre_mark
var result=0.
var record=false
var finished=0.
var turn_free=0.
func build(g):
	game=g
	var rec=g.campus.world_info.labels["TRACK1"]
	center=Vector3(rec.xy[0],rec.z+.163,-rec.xy[1])
	var a=deg_to_rad(rec.a)
	east=Vector3(cos(a),0.,-sin(a));north=Vector3(-sin(a),0.,-cos(a))
	# Markers have neither collision bodies nor shadow casters. Only the next gate is live.
	var bright=surface("#fff1a4",1.22,.98)
	var green=surface("#73ffcd",1.13,.96)
	var faint=surface("#bdffda",.55,.37)
	var wall=surface("#a8fbd9",.63,.112)
	centre_mark=Node3D.new();add_child(centre_mark)
	for side in [-1.,1.]:
		piece(centre_mark,Vector3(side*4.64,1.21,0.),Vector3(.084,2.42,.084),green)
		piece(centre_mark,Vector3(side*4.64,2.42,0.),Vector3(.19,.23,.19),bright)
		piece(centre_mark,Vector3(side*4.64,.1,0.),Vector3(.34,.17,.36),bright)
	piece(centre_mark,Vector3(0.,1.17,0.),Vector3(9.24,2.3,.036),wall)
	piece(centre_mark,Vector3(0.,.048,0.),Vector3(9.28,.016,.154),bright)
	piece(centre_mark,Vector3(0.,2.39,0.),Vector3(9.31,.049,.068),green)
	for i in 8:
		var loc=Node3D.new()
		add_child(loc)
		arrows.append(loc)
		for side in [-1.,1.]:
			var tip=piece(loc,Vector3(side*.358,.059,.114),Vector3(.993,.018,.176),bright if i<4 else faint)
			tip.rotation.y=-side*.7
	visible=false

func surface(tint,glow,opacity):
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=Color(tint,opacity)
	m.emission_enabled=true;m.emission=Color(tint);m.emission_energy_multiplier=glow
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
func piece(parent,p,extent,skin):
	var o=MeshInstance3D.new();o.mesh=BoxMesh.new();o.mesh.size=extent
	o.mesh.material=skin;o.position=p
	o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(o)
	return o

func sample(offset:float)->Vector3:
	var u=fposmod(offset,LENGTH)
	if u<TURN:return center+east*R*cos(u/R)+north*(HALF+R*sin(u/R))
	u-=TURN
	if u<2.*HALF:return center-east*R+north*(HALF-u)
	u-=2.*HALF
	if u<TURN:return center-east*R*cos(u/R)-north*(HALF+R*sin(u/R))
	return center+east*R+north*(-HALF+u-TURN)

func location(p:Vector3)->Vector2:
	var a=(p-center).dot(east);var b=(p-center).dot(north)
	if b>HALF:return Vector2(atan2(b-HALF,a)*R,Vector2(a,b-HALF).length())
	if b< -HALF:return Vector2(TURN+2.*HALF+atan2(-b-HALF,-a)*R,Vector2(a,b+HALF).length())
	return Vector2(TURN+HALF-b if a<0. else 2.*TURN+3.*HALF+b,absf(a))

func bearing(at:float):
	return game.player.yaw_to(sample(at+.37)-sample(at-.37))

func place_markers():
	centre_mark.position=sample(start+next*STEP)
	centre_mark.rotation.y=-bearing(start+next*STEP)
	for i in arrows.size():
		var station=done+3.3+3.9*i
		arrows[i].visible=station<LENGTH
		arrows[i].position=sample(start+station)
		arrows[i].rotation.y=-bearing(start+station)

func begin():
	var p=game.player.position
	var anchor=location(p)
	if anchor.y<36.61 or anchor.y>46.06:
		p=sample(anchor.x)+Vector3.UP*.04
		game.player.set_spawn(p,bearing(anchor.x))
		game.player.grounded=true
	anchor=location(p)
	start=anchor.x;previous=start;old=p;done=0.;clock=0.
	next=1;active=true;cross=false;outside=0.;finished=0.;turn_free=.0
	var yaw=bearing(start+4.)
	game.player.velocity=Vector3.ZERO;game.player.speed=0.
	game.player.heading=yaw;game.player.rotation.y=-yaw
	game.cam.align(yaw,-.223)
	game.cam.delay=0.
	game.ui.alert_time=0.;game.coach=0.
	ready_at=2.6
	game.sound.play("select",-17.,.88)
	visible=true
	place_markers()

func cancel(text=""):
	active=false;visible=false
	ready_at=0.;finished=0.
	if text!="":game.ui.notice(text,2.1)

func input_for(d,dt):
	if not active:return d
	if ready_at>0.:
		var frozen=d.duplicate()
		frozen.x=0.;frozen.z=0.;frozen.jump=false
		return frozen
	turn_free=maxf(0.,turn_free-dt)
	if d.x!=0. or d.z<=0. or not assisted or turn_free>0.:return d
	var p=game.player.position
	var offset=location(p).x
	# W alone follows the bend. Mouse + A/D temporarily take precedence.
	var f=sample(offset+5.7)-p
	var view=game.player.yaw_to(f)
	game.cam.yaw=lerp_angle(game.cam.yaw,view,1.-exp(-dt*5.7))
	var adjusted=d.duplicate()
	adjusted.view=lerp_angle(game.cam.yaw,view,.82)
	return adjusted

func tick(dt):
	finished=maxf(0.,finished-dt)
	if not active:return
	var h=game.player
	if h.mode!=0 or game.arena.enabled or h.position.distance_to(old)>maxf(1.3,dt*12.):
		cancel("本次计时已取消")
		return
	old=h.position
	if ready_at>0.:
		var old_count=ceili(ready_at)
		ready_at=maxf(0.,ready_at-dt)
		if ceili(ready_at)<old_count:game.sound.play("select",-16.,1.43 if ready_at==0. else .98)
		return
	clock+=dt
	var here=location(h.position)
	cross=here.y<36.35 or here.y>46.34 or absf(h.position.y-center.y)>2.88
	if cross:
		outside+=dt
		if outside>.65 or here.y<34.7 or here.y>48.3:
			cancel("已离开跑道，本圈不计时　·　O 可重新前往")
			return
	else:outside=0.
	var delta=wrapf(here.x-previous,-LENGTH*.5,LENGTH*.5)
	previous=here.x
	if absf(delta)>maxf(.99,dt*12.):
		cancel("请按顺序通过跑道标记")
		return
	done+=delta
	if done< -14.:
		cancel("方向相反　·　回到起点再试")
		return
	if done>=STEP*next and not cross:
		next+=1
		if next>GATES:
			result=clock;active=false;visible=false;finished=6.
			var life=game.life
			record=life.best<=0. or result<life.best
			if record:life.best=result
			life.award("track")
			game.sound.play("stamp",-13.,1.12)
			return
		game.sound.play("select",-21.,1.06+.24*float(next%4)/4.)
	place_markers()

static func time_text(seconds:float):
	var units=floori(seconds*100.)
	return "%02d:%02d.%02d"%[floori(units/6000.),floori(units/100.)%60,units%100]
