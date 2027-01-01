extends Node3D
# The manual camera owns its yaw/pitch. No orientation interpolation toward the boss.
# Only the centre of this camera is consulted for the manual pulse ray.
const Hero=preload("res://code/player.gd")
const WEAPON=preload("res://vehicles/flux.glb")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const BASE_FOV=72.0
const AIM_FOV=48.
const RANGE=151.
const FREE_RAY=1|2|4|1024|2048|4096
const JADE=Color("#67f3dc")
const GOLD=Color("#ffca78")
const VIOLET=Color("#dc84ff")
const SENS=[.00094,.00127,.00167,.00206,.00251,.00302,.00356]
var game
var b
var a
var hero
var cam
var yaw=.0
var pitch=.0
var available=false
var engaged=false
var captured=false
var zoom=.0
var precise=false
var sensitivity=3
var changed=-10.
var allow_cursor=false
var sway=Vector2.ZERO
var gun=Node3D.new()
var muzzle=Node3D.new()
var glow=OmniLight3D.new()
var beams=[]
var flash=Node3D.new()
var mark=.0
var spent=.0
var spark_age=1.
var strike_color=JADE
var beat=.0
var start=Vector3.ZERO
var end=Vector3.ZERO
var shot_total=0
var combat_shots=0
var on_target=0
var wrong=0
var shots=[]
var last_hit=""
var last_aim=Vector3.ZERO
var charge=.0
var bob=.0
var gauge=[]
var spinning=Node3D.new()
var eye_height=1.27
var fire_held=false
func finish_mat(tone,metal=.05,rough=.42,light=.0):
	var v=StandardMaterial3D.new()
	v.albedo_color=tone;v.metallic=metal;v.roughness=rough
	if light>.0:
		v.emission_enabled=true;v.emission=tone;v.emission_energy_multiplier=light
	return v
func prop(parent,mesh,ink,at):
	var obj=MeshInstance3D.new()
	obj.mesh=mesh;obj.material_override=ink;obj.position=at
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.layers=1<<15
	parent.add_child(obj)
	return obj
func cyl(top,low,h,steps=36):
	var shape=CylinderMesh.new()
	shape.top_radius=top;shape.bottom_radius=low;shape.height=h;shape.radial_segments=steps
	return shape
func block(parent,center,extent,m):
	var box=BoxMesh.new();box.size=extent
	return prop(parent,box,m,center)
func bead(parent,center,size0,m):
	var s=SphereMesh.new()
	s.radius=1.;s.height=2.;s.radial_segments=30;s.rings=14
	var o=prop(parent,s,m,center);o.scale=size0
	return o
func collar(parent,center,r,t,m):
	var k=TorusMesh.new();k.inner_radius=r-t;k.outer_radius=r+t
	k.rings=48;k.ring_segments=9
	var o=prop(parent,k,m,center)
	o.rotation.x=PI*.5
	return o
func configure(ref,allow):
	game=ref;b=game.boss;hero=game.player;cam=game.cam;a=game.arena
	allow_cursor=allow
	cam.add_child(gun)
	var body=WEAPON.instantiate()
	gun.add_child(body)
	cam.set_cull_mask_value(16,true)
	for n in body.find_children("*","GeometryInstance3D",true,false):
		n.layers=1<<15
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Isolate the first-person tool from the pool and decorative mirror views.
	if game.w.water.eye:game.w.water.eye.set_cull_mask_value(16,false)
	if game.storm.pond_layer and game.storm.pond_layer.mirror:game.storm.pond_layer.mirror.set_cull_mask_value(16,false)
	var steel=finish_mat(Color("#355054"),.89,.238,.076)
	var bronze=finish_mat(Color("#bea06e"),.69,.271,.152)
	var rubber=finish_mat(Color("#15252d"),.062,.684,.078)
	var stripe=finish_mat(Color("#69fff3"),.37,.27,1.38)
	var painted=finish_mat(Color("#1a685e"),.37,.381,.136)
	var palm=finish_mat(Color("#ffce57"),.014,.422,.47)
	var shade=finish_mat(Color("#efac3a"),.034,.495,.315)

	# Five small charge windows and a brass sight base on the receiver.
	block(gun,Vector3(.0,.156,.182),Vector3(.191,.029,.332),rubber)
	for i in 7:
		block(gun,Vector3(.0,.175,.309-i*.043),Vector3(.173,.016,.018),steel)
	for j in 2:
		var u=1. if j==0 else -1.
		var obj=block(gun,Vector3(u*.128,.081,.246),Vector3(.017,.105,.272),steel)
		obj.rotation.z=-.319*u
		for i in 5:
			var dot=block(gun,Vector3(u*.147,.084,.344-.046*i),Vector3(.012,.064,.025),stripe)
			dot.rotation.z=-.319*u
			gauge.append(dot)
		for z in [.116,.374]:
			var bolt=prop(gun,cyl(.014,.014,.023,8),bronze,Vector3(u*.152,.069,z))
			bolt.rotation.z=PI*.5
	# Disc charger around the original pulse barrel.
	gun.add_child(spinning);spinning.position=Vector3(.0,.0,-.439)
	for side in [-1.,1.]:
		collar(spinning,Vector3(.0,.0,side*.048),.181,.008,bronze)
	for j in 12:
		var k=j*TAU/12.
		var d=Vector3(sin(k),cos(k),0.)
		var shard=block(spinning,d*.178,Vector3(.037,.022,.076),steel)
		shard.rotation.z=-k
		var led=block(spinning,d*.191,Vector3(.013,.005,.048),stripe)
		led.rotation.z=-k
	# Round yellow paws support the weapon under the fore-end and grip.
	var p=bead(gun,Vector3(-.096,-.204,-.269),Vector3(.131,.104,.154),palm)
	p.rotation.z=-.321
	bead(gun,Vector3(-.172,-.121,-.245),Vector3(.064,.112,.066),palm).rotation.x=.936
	# Wrist fillet and tapered forearm run past the bottom edge in both
	# optical positions. The narrow copper inlays frame the teal cuff.
	var start0=Vector3(-.181,-.217,-.258)
	var fore=Vector3(-.865,-.684,.531)
	var down=(fore-start0).normalized()
	var axis=Basis(Quaternion(UP,down))
	var forearm=prop(gun,cyl(.138,.092,start0.distance_to(fore),38),shade,(start0+fore)*.5)
	forearm.basis=axis
	bead(gun,start0,Vector3(.093,.095,.102),palm)
	for k in 4:
		var centre=start0+down*[.254,.174,.331,.259][k]
		var r=[.128,.132,.132,.130][k]
		var order=prop(gun,cyl(r,r,[.16,.017,.019,.021][k],37),[rubber,bronze,bronze,painted][k],centre)
		order.basis=axis
	for i in 5:
		var local=axis*Basis(UP,(i-2)*.31+.114)
		var node=block(gun,start0+down*.24+local.z*.13,Vector3(.022,.079,.009),stripe)
		node.basis=local
	bead(gun,Vector3(.073,-.256,.254),Vector3(.138,.136,.17),palm)
	bead(gun,Vector3(.134,-.137,.094),Vector3(.069,.059,.134),shade)
	for side in [-1.,1.]:
		var q=Vector3(.0,.0,-.734)
		collar(gun,q+Z*(.039+side*.018),.139,.007,painted)
	gun.add_child(muzzle);muzzle.position=Vector3(.0,.0,-.801)
	muzzle.add_child(flash)
	var flare=finish_mat(JADE,.05,.22,3.72)
	var inner=finish_mat(Color("#fff6cf"),.0,.3,5.46)
	collar(flash,Vector3.ZERO,.157,.017,flare)
	bead(flash,Vector3(0.,0.,-.116),Vector3(.064,.074,.248),inner)
	for i in 7:
		var k=i*TAU/7.
		var v=Vector3(sin(k),cos(k),0.)
		var branch=prop(flash,cyl(.003,.044,.315),flare,v*.15-Z*.114)
		branch.basis=Basis(Z,-k)*Basis(X,-.974)
	gun.add_child(glow);glow.position=Vector3(-.197,.28,-.69)
	glow.omni_range=1.24;glow.light_color=JADE;glow.shadow_enabled=false
	glow.light_energy=.0
	gun.hide();flash.hide()
	var ray=prop(self,cyl(.0023,.0098,1.,8),flare,Vector3.ZERO)
	ray.hide();beams.append(ray)
	var fine=prop(self,cyl(.0012,.005,1.,8),inner,Vector3.ZERO)
	fine.hide();beams.append(fine)
	available=true
	reset()
func lock_mouse(request):
	if captured==request:return
	captured=request
	if not captured:
		precise=false;fire_held=false
		game.wants_shot=false;game.wants_jump=false;game.wants_dash=false
	if allow_cursor:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
func _exit_tree():
	if allow_cursor and captured:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func reset():
	if not available:return
	disable()
	reset_look()

	shot_total=0;combat_shots=0;on_target=0;wrong=0;shots.clear();last_hit=""
func reset_look():
	yaw=Hero.yaw_to(-b.global_basis.z)
	pitch=-.012
	sway=Vector2.ZERO;zoom=.0;precise=false
	bob=.0;beat=.0;mark=.0;spent=.0;charge=.0
	spark_age=1.;changed=-10.;flash.hide();glow.light_energy=.0
	for ray in beams:ray.hide()
func disable():
	lock_mouse(false)
	if engaged:
		hero.rig.show()
		gun.hide()
		for ray in beams:ray.hide()
		a.mount.visible=a.enabled
		glow.light_energy=.0
		cam.near=.065
		engaged=false
func in_control():
	if game.dead or not game.manual or b.ended:return false
	if not b.active:return true
	if b.phase==2:return b.eclipse.age>=b.eclipse.first-1.113
	return b.clock>=6.544
func controls():
	if not available:return
	var valid=in_control()
	if valid and not engaged:
		engaged=true
		# Facing the centre of the plaza at handover sets an initial heading.
		# Subsequent yaw and pitch only come from real mouse deltas.
		yaw=Hero.yaw_to(b.global_basis*(-Z).rotated(UP,game.radial()))
		pitch=.152 if b.active else -.012
		hero.rig.hide();a.mount.hide();gun.show()
		cam.near=.032;zoom=.0

	elif not valid and engaged:disable()
	lock_mouse(game.manual and not b.ended and not game.dead and not game.paused and game.running)
func motion(event):
	if not engaged or game.paused or not captured:return
	var delta=event.screen_relative
	if delta.length_squared()<.0000001:delta=event.relative
	var gain=SENS[sensitivity]*lerpf(1.,.562,zoom)
	yaw=wrapf(yaw+delta.x*gain,-PI,PI)
	pitch=clampf(pitch-delta.y*gain,-1.434,1.473)
	sway=(sway+delta*.000226).limit_length(.041)
func tweak(sign0):
	sensitivity=clampi(sensitivity+sign0,0,SENS.size()-1)
	changed=game.take_time
func frame(dt):
	controls()
	if not engaged:return false
	var s=hero.speed if hero.grounded else 0.
	var precise0=precise and b.phase==1
	zoom=move_toward(zoom,1. if precise0 else 0.,dt*6.693)
	cam.fov=lerpf(BASE_FOV,AIM_FOV,zoom)
	cam.near=.032;cam.yaw=yaw
	cam.global_basis=Basis(UP,-yaw)*Basis(X,pitch)
	var view_eye=hero.position+UP*(eye_height+hero.visual_step*.629)
	cam.global_position=view_eye
	var moving=clampf(s/7.49,.0,1.)
	beat+=dt*(2.22+s*1.972)
	bob=lerpf(bob,moving,1.-exp(-dt*9.))
	sway=sway.lerp(Vector2.ZERO,1.-exp(-dt*12.))
	charge=move_toward(charge,.0,dt*.671)
	spark_age+=dt
	mark=maxf(.0,mark-dt);spent=maxf(.0,spent-dt)
	update_model(dt)
	return true
func update_model(dt):
	var k=1.-zoom
	var wobble=Vector3(.012*sin(beat*.5),.009*cos(beat),.003*sin(beat))*bob*k
	wobble+=Vector3(.0024*cos(1.62*b.clock),.00163*sin(2.25*b.clock),.0)*k
	wobble+=Vector3(sway.x,-sway.y,.0)*k*.51
	var recoil=exp(-maxf(.0,spark_age)*22.279)
	var recoil2=sin(minf(spark_age*21.6,PI))*exp(-maxf(.0,spark_age)*11.718)
	var p=Vector3(.242,-.211,-.536).lerp(Vector3(.0,-.141,-.584),zoom)+wobble
	p.z+=.033*recoil+.028*recoil2
	p.y-=.011*recoil
	var aim=Vector3(.0,.0,-13.)-p
	var f=Basis.looking_at(aim,UP)*Basis(X,.048*recoil2)*Basis(Z,-.061*k+sway.x*.833)
	var scale0=.429+zoom*.018
	gun.transform=Transform3D(f.scaled(Vector3.ONE*scale0),p)
	spinning.rotation.z+=dt*(.756+4.612*charge)
	for j in gauge.size():
		gauge[j].visible=j%5<=4-clampi(roundi(4.212*charge),0,4)
	var bright=exp(-maxf(.0,spark_age)*54.)
	flash.visible=spark_age<.061
	flash.rotation.z+=dt*18.
	flash.scale=Vector3.ONE*(.479+.643*bright)
	glow.light_energy=.938*bright
	for ray in beams:ray.visible=spark_age<.04
func core_center():
	if b.phase==2:
		var sun=b.eclipse.sun
		return sun.face.to_global(Z*sun.CAP_DEPTH)
	return b.garden.heart.global_position
func core_size():
	if b.phase==2:return b.eclipse.sun.size_value*b.eclipse.sun.CAP_RADIUS
	return b.garden.heart.mesh.radius*b.garden.hub.scale.x
# Transform each ray to the real, animated model's coordinates. The first
# mesh is an ellipsoid; the second is a convex cap with a circular rim.
func core_contact(origin,dir):
	if b.phase==1:
		var jewel=b.garden.heart
		var ax=jewel.mesh.radius
		var extents=Vector3(ax,jewel.mesh.height*.5,ax)
		var from=jewel.to_local(origin)/extents
		var ray=(jewel.global_basis.inverse()*dir)/extents
		return sphere_hit(from,ray.normalized(),Vector3.ZERO,1.)/ray.length()
	var sun=b.eclipse.sun
	var from=sun.face.to_local(origin)
	var ray=sun.face.global_basis.inverse()*dir
	var distance=sphere_hit(from,ray.normalized(),Vector3.ZERO,sun.CAP_DEPTH)
	if distance<.0:return -1.
	var contact=from+ray.normalized()*distance
	if contact.z<=.0 or Vector2(contact.x,contact.y).length()>sun.CAP_RADIUS:return -1.
	return distance/ray.length()
func sphere_hit(origin,dir,place,r):
	var to=place-origin
	var depth=to.dot(dir)
	if depth<=.0:return -1.
	var miss=(to-dir*depth).length_squared()
	if miss>r*r:return -1.
	return maxf(0.,depth-sqrt(maxf(.0,r*r-miss)))
func trace(origin,dir):
	# Clip the manual ray to the real, animated jewel instead of the broad
	# demonstration collider. Scene geometry always has priority if nearer.
	var skip=[hero.get_rid(),b.core_body.get_rid()]
	var site=b.eclipse.kit.art
	for shape in site.shapes:skip.append(shape.get_rid())
	var hit=game.w.cast(origin,origin+dir*RANGE,FREE_RAY,skip)
	var dist=hit.position.distance_to(origin) if hit else RANGE
	var result=["scenery" if hit else "sky",origin+dir*dist,hit]
	if not b.active:return result
	var c=core_center()
	var t=core_contact(origin,dir)
	if t>=.0 and t<dist and b.core_body.collision_layer==2:
		dist=t;result=["core",origin+dir*t,{}]
	if b.phase==2:
		var m=b.eclipse.kit
		# The activated mirror covers the full aperture and rebounds fire.
		if m.reflecting():
			var lens=b.to_global(m.position_now+m.sun.facing.z*2.863)
			var axes=b.global_basis*m.sun.facing
			var facing=axes.z.dot(dir)
			if facing<-.0001:
				var reach=axes.z.dot(lens-origin)/facing
				var delta=origin+dir*reach-lens
				var angle=atan2(axes.y.dot(delta),axes.x.dot(delta))-.136*b.clock
				var oct=delta.length()*cos(fposmod(angle+PI*.125,PI*.25)-PI*.125)
				if reach>.0 and reach<dist and oct<=3.939:
					dist=reach;result=["mirror",origin+dir*reach,{}]
		if m.picking():
			for j in site.doubles.size():
				var phantom=site.doubles[j]
				if site.shapes[j].collision_layer!=2:continue
				var d=sphere_hit(origin,dir,b.to_global(phantom.center),2.471*phantom.size_value)
				if d>.0 and d<dist:
					dist=d;result=["false",origin+dir*d,{"index":j}]
		var shell=sphere_hit(origin,dir,b.to_global(b.eclipse.point),2.363*b.eclipse.sun_scale)
		if shell>.0 and shell<dist and result[0] not in ["core","mirror"]:
			result=["shell",origin+dir*shell,{}]
	elif result[0]!="core":
		# Rim, petals and empty air do not count towards the core hit tally.
		var ring=sphere_hit(origin,dir,c,1.332*b.garden.hub.scale.x)
		if ring>.0 and ring<dist:result=["rim",origin+dir*ring,{}]
	return result
func trail(origin,at):
	var delta=at-origin
	if delta.length()<.003:return
	var dir=delta.normalized()
	var axis=dir.cross(X).normalized() if absf(dir.x)<.993 else dir.cross(UP).normalized()
	for j in beams.size():
		var ray=beams[j]
		var side=1.771 if j==0 else 1.
		var basis=Basis(axis*side,delta,axis.cross(dir)*side)
		ray.global_transform=Transform3D(basis,(origin+at)*.5)
		ray.show()
func fire():
	if game.dead or not engaged or not captured or not a.enabled or game.paused or b.ended or a.pulse_time>.0:return false
	if b.active and (b.turn<0 or b.core_body.collision_layer!=2):return false
	if b.phase==2 and not b.eclipse.readied:return false
	if b.phase==1 and b.active and b.clock<b.FIRST:return false
	a.pulse_time=a.LOCKS[1];a.kick=.217;a.shots+=1
	shot_total+=1
	if b.active:combat_shots+=1
	mark=.0;spent=.0
	start=cam.global_position
	last_aim=-cam.global_basis.z
	var result=trace(start,last_aim)
	last_hit=result[0];end=result[1]
	var before=b.hp
	var previous_hits=game.hits
	var chapter=b.phase
	var ext=result[2]
	match last_hit:
		"core","mirror":
			a.impact(end,last_aim,b.core_body,.47,1,-last_aim)
			a.projectiles_hit+=1
			if last_hit=="core" and (b.hp<before or game.hits!=previous_hits or chapter!=b.phase):
				mark=.19;on_target+=1;strike_color=JADE if b.phase==1 or b.eclipse.breach<.08 else GOLD
			else:
				spent=.226;wrong+=1;strike_color=Color("#ff8254")
		"false":
			b.eclipse.kit.fake_impact(ext.index,end)
			spent=.263;wrong+=1;strike_color=VIOLET
		"shell","rim":
			spent=.163;strike_color=Color("#ffad6a")
			b.fx.explode(b.to_local(end),b.fx.GOLD,.431,9)
			game.music.play("rim",-19.477,.786)
		"scenery":
			if not b.active:
				a.impact(end,last_aim,ext.collider,.47,1,ext.normal,game.w.plant_id(ext))
				a.projectiles_hit+=1
			elif end.distance_to(start)<36.:
				b.fx.explode(b.to_local(end),b.fx.ICE,.302,6)
				if end.y<b.global_position.y+.657:b.splash(b.to_local(end),.378)
		"sky":
			pass
	if not b.active and last_hit in ["sky","scenery"]:
		game.music.next_reaction=game.music.clock+.37
	spark_age=.0;charge=clampf(charge+.174,.0,1.)
	update_model(.0)
	trail(muzzle.global_position,end)
	var delta=before-b.hp if chapter==b.phase else before
	var row=[chapter,last_hit,delta,snappedf(game.take_time,.001)]
	if shots.size()>=160:shots.pop_front()
	shots.append(row)
	b.audit("manual_ray",row)
	return true
