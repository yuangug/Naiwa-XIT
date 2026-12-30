extends Node3D
const Gloves=preload("res://code/br_glove.gd")
const Rack=preload("res://code/br_rack.gd")
const Arms=preload("res://code/br_arsenal.gd")
var rack
var shell
var fore
var finger
var right
var left
var open
var sleeves=[]
var gun
var anim
var skeleton
var id=-2
var glove=Gloves.new()
var shots=0
var kick=0.
var pose=0.
var look=0.
var pulse=10.
var flash
var lamp
var fire_id=0
var flight=[]
var spent
var mag=0
var aim=0.
var sway=Vector2.ZERO
var turn=Vector2.ZERO
var timer=0.
var switching=.0
var empty=false
var last=""
var bench=false
var yaw=0.
var lift=.0
var zoom=1.
var size_at=Vector2.ZERO
var world_sun
var viewport3
var sensor
var elbow
var a_scope=false
var load_motion=0.
var open_ratio=0.
var tone
var wrap
func setup(bank):
	rack=bank
	shell=Node3D.new();add_child(shell)
	right=glove.part(0);shell.add_child(right)
	finger=glove.part(1);right.add_child(finger)
	left=glove.part(2);shell.add_child(left)
	open=glove.part(3);left.add_child(open);open.visible=false
	for i in 2:
		var arm=glove.part(4)
		add_child(arm);sleeves.append(arm)
	lamp=OmniLight3D.new();shell.add_child(lamp);lamp.omni_range=.97;lamp.light_color=Color("#ffad64")
	lamp.light_energy=0.
	flash=Node3D.new();shell.add_child(flash)
	var bloom=MeshInstance3D.new()
	var panel=QuadMesh.new()
	panel.size=Vector2(.45,.45)
	bloom.mesh=panel
	var flame=ShaderMaterial.new()
	flame.shader=preload("res://code/br_discharge.gdshader")
	bloom.material_override=flame
	bloom.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.add_child(bloom)
	flash.visible=false
	spent=CylinderMesh.new();spent.height=.037;spent.top_radius=.0052;spent.bottom_radius=.0048;spent.radial_segments=10
	var brass=StandardMaterial3D.new();brass.albedo_color=Color("#deb468");brass.metallic=.79;brass.roughness=.33;spent.material=brass
func take(new_id):
	if new_id==id:return
	id=new_id
	right.queue_free()
	right=glove.part(0,id);shell.add_child(right)
	finger=glove.part(1,id);right.add_child(finger)
	if gun:gun.queue_free()
	gun=null;anim=null;skeleton=null;look=0.;aim=0.;pulse=10.;switching=.34;last="";load_motion=0.
	flash.visible=false;lamp.light_energy=0.
	if id<0:
		rack.use(-1);return
	gun=rack.make(id,true)
	shell.add_child(gun)
	skeleton=gun.find_children("*","Skeleton3D",true,false).front() if rack.kits.has(id) else null
	anim=gun.find_child("AnimationPlayer",true,false)
	if anim:anim.speed_scale=0.
	rack.use(id)
func launch(rounds):
	if id<0:return
	pulse=-.001;shots+=1;kick=1.;look=0.;switching=0.
	empty=rounds<=0
	flash.get_child(0).material_override.set_shader_parameter("variant",float(shots%71)*1.67)
	flash.get_child(0).material_override.set_shader_parameter("amplitude",[.83,1.,.66,1.29,1.05,.86][id])
	var chip=MeshInstance3D.new();chip.mesh=spent
	chip.scale*=.85 if id==2 else 1.
	add_child(chip)
	chip.position=shell.transform*Vector3(.025,Rack.AXES[id],-.108)
	flight.append([chip,Vector3(.66+sin(shots*.8)*.24,.59+cos(shots)*.22,.25),.0])
func check():
	if id<0:return
	look=3.51 if look<=0. else 0.
func curve(start,end,t):return smoothstep(start,end,t)
func clip(label,t):
	if not anim or not anim.has_animation(label):return
	if last!=label:
		anim.play(label)
		last=label
	anim.seek(clampf(t,0.,.9999)*anim.current_animation_length,true)
	anim.advance(0.)
func socket(name,fallback):
	if not skeleton:return fallback
	var b=skeleton.find_bone(name)
	if b<0:return fallback
	var p=skeleton.get_bone_global_pose(b).origin
	return Vector3(-p.x,p.y,-p.z)
func manual(t,r):
	if id!=4 or not skeleton:return
	var i=skeleton.find_bone("BOLT")
	var slide=curve(.26,.47,t)*(1.-curve(.55,.76,t))
	var turn_bolt=curve(.18,.29,t)*(1.-curve(.75,.9,t))
	var pivot=skeleton.get_bone_rest(i)
	var pose3=pivot
	var par=skeleton.get_bone_global_rest(skeleton.get_bone_parent(i)).basis
	pose3.origin+=par.inverse()*Vector3(0.,0.,-.102*slide)
	pose3.basis=par.inverse()*Basis(Vector3.BACK,-1.07*turn_bolt)*par*pivot.basis
	skeleton.set_bone_pose(i,pose3)
	var j=skeleton.find_bone("MAGAZINE")
	var lowered=curve(.11,.39,r)*(1.-curve(.53,.85,r))
	var mount=skeleton.get_bone_rest(j)
	mount.origin+=skeleton.get_bone_global_rest(skeleton.get_bone_parent(j)).basis.inverse()*Vector3(.068*lowered,-.216*lowered,0.)
	skeleton.set_bone_pose(j,mount)
func forearms():
	for idx in 2:
		var start=(left if idx==0 else right)
		var wrist=Vector3(-.043,-.028,.045) if idx==0 else Vector3(.028,.001,.049)
		if idx==1 and id in [3,4]:wrist=Vector3(.057,-.009,.048)
		var p=shell.transform*(start.transform*wrist)
		var target=Vector3(-.29,-.42,.069) if idx==0 else Vector3(.382,-.396,.078)
		if look>0. and idx==0:target.x-=.076
		if look>0. and idx==1 and id in [3,4]:target.x+=.269;target.y-=.231
		var v=target-p
		var dir=v.normalized()
		var axis=Basis.looking_at(-dir,Vector3.UP)
		var length=maxf(.34,v.length()/.416)
		sleeves[idx].transform=Transform3D(axis.scaled_local(Vector3(1.,1.,length)),p)
func idle_hands(heal):
	var beat=sin(timer*1.84)
	shell.transform=Transform3D.IDENTITY
	left.position=Vector3(-.18,-.193,-.33)+Vector3(.035,.048,.0)*heal+Vector3.UP*beat*.004
	right.position=Vector3(.139,-.223,-.261)+Vector3(-.15,.082,-.04)*heal-Vector3.UP*beat*.003
	left.rotation=Vector3(-.46,-.42,.04);right.rotation=Vector3(.02,.66,.71)
	open.visible=false
	forearms()
func step(dt,params):
	timer+=dt
	glove.set_skin(int(params.get("skin",0)))
	take(params.gun)
	rack.tick()
	for k in range(flight.size()-1,-1,-1):
		var a=flight[k];a[2]+=dt;a[1].y-=dt*3.37;a[0].position+=a[1]*dt
		a[0].rotation+=Vector3(11.1,17.,14.)*dt
		if a[2]>.55:a[0].queue_free();flight.remove_at(k)
	pulse=.006 if pulse<0. else pulse+dt
	var amount=float(params.reload)
	var acting=amount>0.
	var heal=float(params.med)
	if acting or params.ads or params.run or heal>0.:look=0.
	look=maxf(.0,look-dt)
	kick=maxf(.0,kick-dt*(7.1 if id in [3,4] else 10.7))
	switching=maxf(.0,switching-dt)
	var aim_target=1. if params.ads and not acting and id>=0 and heal<=0. else .0
	aim=move_toward(aim,aim_target,dt*6.4)
	a_scope=aim>.85 and id==4
	right.visible=not bench;left.visible=not bench
	for arm in sleeves:arm.visible=not bench
	if id<0:
		idle_hands(heal)
		return
	if bench:
		clip("idle",.01);manual(1.,0.)
		var spin=Basis(Vector3.UP,yaw-1.56)*Basis(Vector3.RIGHT,lift)*Basis(Vector3.FORWARD,.035)
		var middle=Vector3(0.,[.042,.019,.031,-.033,-.011,.029][id],-[.184,.165,.055,.216,.209,.088][id])
		var size=get_viewport().get_visible_rect().size
		var aspect=size.x/maxf(1.,size.y)
		var width=[.79,.88,.68,1.04,1.07,.735][id]
		var distance=(width+.039)*.987/maxf(.68,minf(1.,aspect/1.77778))/zoom
		var offset=Vector3(-.296*distance,-.051*distance,-distance)
		shell.transform=Transform3D(spin,offset-spin*middle)
		return
	var shoot_t=pulse/([.176,.22,.144,.822,1.26,.149][id])
	var cycle=clampf(shoot_t,.0,1.)
	manual(cycle,amount)
	if acting:clip("reload_empty" if empty else "reload",amount)
	elif shoot_t<1.:clip(("fire_pump" if id==3 else "fire")+("_last" if empty else ""),cycle)
	elif look>0.:clip("inspect",1.-look/3.51)
	else:clip("idle",fmod(timer*.33,1.))
	var center=Vector3(.173,-.231,-.356)
	var pitch=-.014
	var sweep=.112
	var cant=.014
	if id==3 or id==4:
		center=Vector3(.166,-.173,-.391);pitch=.01
	if id==2:center.z=-.386
	var active=sin(timer*1.88)
	pose+=dt*maxf(0.,float(params.speed))*1.71
	var walk=minf(1.,float(params.speed)*.28)
	var sprint=1. if params.run else 0.
	open_ratio=lerpf(open_ratio,sprint,1.-exp(-dt*10.))
	center+=Vector3(sin(pose)*.016*walk,absf(cos(pose))*.013*walk+.003*active,.0)
	cant+=walk*.031*sin(pose)
	sweep+=.29*open_ratio
	cant-=.31*open_ratio
	center+=Vector3(-.067,-.045,.011)*open_ratio
	var aim_point=Vector3(0.,-Rack.SIGHTS[id]-.004,-[.282,.312,.225,.307,.328,.247][id])
	var tight=smoothstep(.0,1.,aim)
	center=center.lerp(aim_point,tight);sweep*=1.-tight;pitch*=1.-tight;cant*=1.-tight
	var u=1.-look/3.51
	var check_t=curve(.0,.182,u)*(1.-curve(.808,1.,u))
	var change=curve(.41,.665,u)
	var extra=.3 if id==4 else .0
	var inspect_point=Vector3(.138,-.057,-.377-extra*.43).lerp(Vector3(-.109,-.044,-.39-extra*.4),change)
	center=center.lerp(inspect_point,check_t)
	sweep=lerpf(sweep,lerpf(1.015,-.948,change),check_t)
	pitch=lerpf(pitch,.208+sin(TAU*u)*.066,check_t)
	cant=lerpf(cant,.48-.92*change+sin(6.*u)*.146,check_t)
	var gait=curve(.0,.194,amount)*(1.-curve(.799,1.,amount))
	load_motion=gait
	center=center.lerp(Vector3(.14,.013,-.445),gait)
	sweep=lerpf(sweep,.73,gait)
	pitch+=.104*gait;cant-=.427*gait
	var rotate=sin((1.-switching/.34)*PI*.5)
	pitch-=.87*(1.-rotate)
	center.y-=.16*(1.-rotate)
	center.y-=.38*heal
	sway=sway.lerp(turn*.69,1.-exp(-dt*12.));turn=turn.lerp(Vector2.ZERO,1.-exp(-dt*17.))
	center+=Vector3(-sway.x,sway.y,.0)*(.03-.02*aim)
	var jolt=kick*kick
	center.z+=jolt*[.036,.051,.03,.07,.084,.043][id]
	pitch+=jolt*Arms.KICK[id]*3.6
	cant+=sin(shots*22.)*.027*jolt
	shell.position=center
	# Aim the bore inward toward the central reticle in the separate arms camera.
	# Keep the offset stock and the existing inspect, ADS and action animations.
	var align_weight=(1.-tight)*(1.-gait)*(1.-check_t)*(1.-open_ratio)*rotate*(1.-heal)
	var to_center=Vector3(0.,0.,-3.25)-center-Vector3.UP*Rack.AXES[id]
	var target_yaw=atan2(-to_center.x,-to_center.z)
	var target_pitch=atan2(to_center.y,Vector2(to_center.x,to_center.z).length())
	sweep=lerpf(sweep,target_yaw,align_weight)
	pitch=lerpf(pitch,target_pitch+jolt*Arms.KICK[id]*3.6,align_weight)
	shell.rotation=Vector3(pitch,sweep+sway.x*.013,cant)
	right.position=Vector3.ZERO;right.rotation=Vector3.ZERO
	if id in [3,4]:right.position=Vector3(.0,-.035,.046)
	var bolt_grab=curve(.144,.28,cycle)*(1.-curve(.81,.99,cycle)) if id==4 else 0.
	if bolt_grab>.0:
		right.position=right.position.lerp(socket("BOLT",Vector3.ZERO)+Vector3(.03,.0,.074),bolt_grab)
		right.rotation.x=-.38*bolt_grab
	finger.rotation.y=.089*kick
	var guard=socket("socket_support",Vector3(.0,Rack.LEVEL[id],-Rack.SUPPORT[id]))
	if id==4:guard.y-=.031;guard.x-=.001
	if id==3:guard.y-=.007
	var grip=socket("magazine" if id!=4 else "MAGAZINE",Vector3(0,.01,-.135))
	var take_mag=curve(.01,.13,amount)*(1.-curve(.847,.981,amount))
	var contact=grip+Vector3(-.006,-.094,-.015)
	if id==3:contact=Vector3(-.009,-.028-.134*absf(sin(amount*PI*3.)), -.105)
	if id==4:contact.y+=.048
	left.position=guard.lerp(contact,take_mag)
	left.rotation=Vector3(1.51*take_mag,.0,-.09+.2*take_mag)
	open.visible=false
	forearms()
	flash.position=Vector3(0.,Rack.AXES[id],-Rack.REACH[id])
	flash.visible=pulse<.44
	if flash.visible:
		flash.rotation=-shell.rotation
		flash.get_child(0).material_override.set_shader_parameter("elapsed",pulse)
	lamp.position=flash.position+Vector3(0.,.03,.126)
	lamp.light_energy=(2.72 if id==3 else 1.68)*pow(maxf(.0,1.-pulse/.078),2.)
