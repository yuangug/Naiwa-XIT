extends Node3D
const LACE=preload("res://lotus_battle/lace.gdshader")
const STAR=preload("res://lotus_battle/speck.gdshader")
const GLYPH=preload("res://lotus_battle/seal.gdshader")
const LANE=preload("res://lotus_battle/lane.gdshader")
const ICE=Color(.137,.779,1.)
const PEARL=Color(.637,1.,.938)
const GOLD=Color(1.,.57,.133)
const FIRE=Color(1.,.159,.04)
const UP=Vector3.UP
const X=Vector3.RIGHT
const F=Vector3.BACK
const GROUND=.171
# Every face still consists of (a,b,c),(c,d,a) in that order. These streams
# contain display data only. No simulation, impact, timing or audio is deferred.
class Quads extends RefCounted:
	var mesh:=ArrayMesh.new()
	var xy:=PackedVector2Array()
	var rgba:=PackedColorArray()
	var position:=PackedVector3Array()
	var elements:=PackedInt32Array()
	var count:int=0
	func begin():
		count=0
	func append(a:Vector3,b:Vector3,c:Vector3,d:Vector3,u:Color,v:Color,y0:float,y1:float):
		var j:=count
		if j==position.size():
			var extent:=maxi(512,j*2)
			position.resize(extent);rgba.resize(extent);xy.resize(extent)
			elements.resize(extent*3/2)
			for i in range(j,extent,4):
				var k:=i*3/2
				elements[k]=i;elements[k+1]=i+1;elements[k+2]=i+2
				elements[k+3]=i+2;elements[k+4]=i+3;elements[k+5]=i
		position[j]=a;position[j+1]=b;position[j+2]=c;position[j+3]=d
		rgba[j]=u;rgba[j+1]=u;rgba[j+2]=v;rgba[j+3]=v
		xy[j]=Vector2(0.,y0);xy[j+1]=Vector2(1.,y0)
		xy[j+2]=Vector2(1.,y1);xy[j+3]=Vector2(0.,y1)
		count=j+4
	func clear_surfaces():
		count=0
		if mesh.get_surface_count():mesh.clear_surfaces()
	func submit():
		if mesh.get_surface_count():mesh.clear_surfaces()
		if count==0:return
		var channel=[]
		channel.resize(Mesh.ARRAY_MAX)
		channel[Mesh.ARRAY_VERTEX]=position.slice(0,count)
		channel[Mesh.ARRAY_COLOR]=rgba.slice(0,count)
		channel[Mesh.ARRAY_TEX_UV]=xy.slice(0,count)
		channel[Mesh.ARRAY_INDEX]=elements.slice(0,count*3/2)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,channel)
var bands:=Quads.new()
var dots:=Quads.new()
var pending_display=false
var silk
var spark
var seals={}
var rings=[]
var rng=RandomNumberGenerator.new()
var sparks=[]
var eye:Vector3
var right:Vector3
var high:Vector3
var time=0.
var dim=0.
var field_light:OmniLight3D
var nova:OmniLight3D
var splash=-100.
var nova_energy=0.
var pointer=0

func drawable(m,material):
	var unit=MeshInstance3D.new()
	unit.mesh=m;unit.material_override=material
	unit.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unit.extra_cull_margin=41.
	add_child(unit)
	return unit
func make_shader(shader):
	var m=ShaderMaterial.new()
	m.shader=shader
	return m
func make_light(tint,reach):
	var lamp=OmniLight3D.new()
	lamp.light_color=tint;lamp.light_energy=0.;lamp.omni_range=reach
	lamp.shadow_enabled=false;add_child(lamp)
	return lamp
func configure():
	rng.seed=590417
	silk=make_shader(LACE);spark=make_shader(STAR)
	drawable(bands.mesh,silk);drawable(dots.mesh,spark)
	for key in ["danger","water","aureole","lane"]:
		var s=make_shader(LANE if key=="lane" else GLYPH)
		if key in ["danger","aureole"]:s.set_shader_parameter(key,true)
		var mesh=QuadMesh.new();mesh.size=Vector2.ONE*2.
		seals[key]=[mesh,s]
	field_light=make_light(Color("#2abfff"),9.5)
	nova=make_light(Color("#ff8c39"),6.)
func stamp(key:String,at:Vector3,b:Basis,r:Vector2,alpha:float,u=0.,flash=0.):
	if alpha<.005:return
	if pointer>=rings.size():rings.append(drawable(seals[key][0],seals[key][1]))
	var mi=rings[pointer]
	mi.visible=true;mi.mesh=seals[key][0];mi.material_override=seals[key][1]
	mi.transform=Transform3D(Basis(b.x*r.x,b.y*r.y,b.z),at)
	mi.set_instance_shader_parameter("timing",Vector4(alpha,u,flash,time))
	pointer+=1
func target(pos:Vector3,r:float,fade:float,progress:float,flash=0.):
	stamp("danger",pos+UP*.033,Basis(X,-PI*.5),Vector2.ONE*r/.796,fade,progress,flash)
func lane(pos:Vector3,toward:Vector3,width:float,len_m:float,fade:float,progress:float):
	var z=toward.normalized()
	stamp("lane",pos+UP*(.035+.004*pointer),Basis(z.cross(UP),z,UP),Vector2(width,len_m),fade,progress)
func pulse(at:Vector3,tint:Color,f:float):
	if f<=0.:return
	nova.position=at+UP*1.06
	nova.light_color=tint;nova_energy=7.*f
	nova.light_energy=nova_energy
	splash=time
func begin(clock:float,cam:Camera3D):
	time=clock
	eye=to_local(cam.global_position)
	right=global_basis.inverse()*cam.global_basis.x
	high=global_basis.inverse()*cam.global_basis.y
	pointer=0
	for mi in rings:mi.visible=false
	nova.light_energy=nova_energy*exp(-maxf(0.,time-splash)*6.)
	bands.begin();dots.begin()
func quad(m:Quads,a:Vector3,b:Vector3,c:Vector3,d:Vector3,first:Color,second:Color,y0:float,y1:float):
	m.append(a,b,c,d,first,second,y0,y1)
func flare(pos:Vector3,r:float,color:Color,alpha:float,flat=1.):
	if alpha<.003 or r<=.0:return
	var dx=right*r;var dy=high*r*flat
	var col=Color(color,clampf(alpha,0.,1.))
	quad(dots,pos-dx-dy,pos+dx-dy,pos+dx+dy,pos-dx+dy,col,col,0.,1.)
func ray(a:Vector3,b:Vector3,width:float,tint:Color,bright:float,near=0.,far=1.):
	if bright<.002 or a.distance_squared_to(b)<.000001:return
	var cross=(b-a).cross(eye-a).normalized()*width
	var col=Color(tint,minf(1.,bright))
	quad(bands,a-cross,a+cross,b+cross,b-cross,col,col,near,far)
func ribbon(points:Array,width:float,color:Color,amount:float,shrink=true):
	if points.size()<2 or amount<.003:return
	var low=Vector3.ZERO;var top=Vector3.ZERO
	var n=points.size()-1
	var col=Color(color,clampf(amount,.0,1.))
	for k in n+1:
		var t=float(k)/n
		var p=points[k]
		var dir=points[mini(n,k+1)]-points[maxi(k-1,0)]
		var dx=dir.cross(eye-p).normalized()*width*(.046+.954*t if shrink else 1.)
		if k>0:
			if (top-low).dot(dx)<0.:dx=-dx
			quad(bands,low,top,p+dx,p-dx,col,col,float(k-1)/n if shrink else 1.,t if shrink else 1.)
		low=p-dx;top=p+dx
func arc(o:Vector3,u:Vector3,v:Vector3,r:float,ang:float,span:float,width:float,c:Color,alpha:float,steps=38,taper=true):
	if alpha<.004:return
	var line=[]
	for j in steps+1:
		var a=ang+span*(j/float(steps))
		line.append(o+(u*cos(a)+v*sin(a))*r)
	ribbon(line,width,c,alpha,taper)
func bloom(core:Vector3,axes:Basis,on:float,charge:float,spin:=.0):
	var clock=time
	field_light.position=core*.34+UP*.39
	field_light.light_energy=on*(3.1+charge*3.8)
	var wrap=Basis(axes.x,-axes.z,axes.y)
	stamp("aureole",core-axes.y*.81,wrap,Vector2.ONE*(6.39+.14*charge),smoothstep(3.67,4.67,time)*.889*(1.-spin),.0,charge)
	stamp("water",UP*.832,Basis(X,-PI*.5),Vector2.ONE*6.42,on*.89,0.,charge)
	var p=core+axes.y*1.36
	flare(p,1.78+charge,GOLD,on*.75)
	flare(p,2.04+charge*.8,Color(1.,.81,.33),on*(.77+.21*cos(clock*3.)),.13)
	for i in 4:
		var shift=i*PI*.5
		var a=clock*.9+shift
		arc(UP*(.81+.095*sin(shift+clock*2.)),X,F,4.79+.33*sin(clock+shift),a,1.87,.069,ICE,on*.76,23)
		arc(core-axes.y*.37,axes.x,-axes.z,5.13+.14*sin(shift+clock),-a*.422,1.58,.049,GOLD,on*.74*smoothstep(2.4,4.4,time)*(1.-spin),21)
	for j in 112:
		var phase=j*2.399964
		var k=fposmod(float(j)*.7135+clock*(.13+.047*sin(phase*.833)),1.)
		var v=phase+clock*.504+k*.51
		var r=(4.8+1.226*sin(phase*2.87))*(1.-.735*k)
		var point=Vector3(cos(v)*r,.47+k*(6.37+.351*sin(j)),sin(v)*r)
		flare(point,.064+.118*fposmod(j*.769,1.),GOLD if j%3 else ICE,on*sin(PI*k)*.86,1.43)
func explode(point:Vector3,color:Color,strength=1.,count=28):
	for j in count:
		var a=rng.randf_range(0.,TAU)
		var v=Vector3(cos(a),rng.randf_range(.21,2.01),sin(a))*rng.randf_range(1.68,5.93)*strength
		sparks.append([point+Vector3.UP*.041,v,time,rng.randf_range(.25,.76),color,strength])
		if sparks.size()>320:sparks.pop_front()
func end():
	for i in range(sparks.size()-1,-1,-1):
		var s=sparks[i]
		var t=time-s[2]
		var f=1.-t/s[3]
		if f<=.0 or t<0.:
			sparks.remove_at(i);continue
		var tip=s[0]+s[1]*t-UP*t*t*7.44
		if tip.y<.14:continue
		flare(tip,s[5]*.119*f+.019,s[4],f*.86)
		ray(tip-(s[1]-UP*14.88*t)*minf(.047,t),tip,.023+s[5]*.022,s[4],f)
	pending_display=true
	if not Engine.is_in_physics_frame():_submit()
func _process(_dt):
	if pending_display:_submit()
func _submit():
	bands.submit();dots.submit()
	pending_display=false
func reset():
	pending_display=false
	sparks.clear()
	bands.clear_surfaces();dots.clear_surfaces()
	for mi in rings:mi.visible=false
	nova_energy=0.;nova.light_energy=.0;field_light.light_energy=.0
	rng.seed=590417
func fan_out(rig):
	var shot=smoothstep(2.91,3.62,time)*(1.-smoothstep(4.346,5.376,time))
	if shot<=.001:return
	for p in rig.petals:
		var a=p.pose.origin-rig.center
		var v=rig.tilt.y
		var sign0=signf(rig.SPEED[p.layer])
		var color=GOLD if p.layer%2==0 else ICE
		var trail=[]
		for j in 9:
			var t=j/8.
			var angle=-sign0*(1.-t)*(.226+.419*shot)
			var loc=rig.center+a.rotated(v,angle)*(.938+.062*t)
			trail.append(loc)
		ribbon(trail,.081+.052*shot,color,shot*.634)
		if p.layer%2==0:flare(p.pose.origin+p.pose.basis.y*p.half_size,.217,color,shot*.82)
	var pressure=clampf((time-3.20)/1.092,.0,1.)
	if pressure>0. and pressure<1.:
		arc(rig.center,rig.tilt.x,-rig.tilt.z,4.+7.57*pressure,.0,TAU,.179*(1.-pressure)+.021,PEARL,1.-pressure,118,false)
	var return0=smoothstep(4.72,5.119,time)*(1.-smoothstep(5.119,5.371,time))
	flare(rig.hub.position,6.319,GOLD,return0,.077)
	flare(rig.hub.position,3.351,PEARL,return0*.541)
func spray_track(at:Vector3,dir:Vector3,start:Vector3,progress:float,fade:float,fly:float):
	# Thin ground furrows and two displaced spray crests in the wet wake.
	if fade<.01:return
	var side=UP.cross(dir)
	var span=at.distance_to(start)
	for s in [-1.,1.]:
		var trail=[];var glint=[]
		for v in 15:
			var q=v/14.
			var c=at-dir*minf(span,(1.-q)*10.)
			var y=.388+.112*sin(time*17.+q*23.+s)
			var edge=s*(2.16+2.59*(1.-q))
			trail.append(c+side*edge+UP*y)
			glint.append(c+side*(s*.86)+UP*.174)
		ribbon(trail,.146,ICE,fade*.85)
		ribbon(glint,.092,GOLD,fade*.621)
		if fly>.0:
			for j in 19:
				var phase=fposmod(j*.2093+time*1.86,1.)
				var behind=2.48+phase*4.742
				if span<behind:continue
				var q=s*(.812+phase*2.71+.18*sin(j))
				var p=at-dir*behind+side*q+UP*(.331+sin(phase*PI)*.813*(1.+.39*cos(13.*j)))
				var tone=GOLD if j%4==1 else PEARL
				ray(p,p-dir*.62+side*(s*.412)+UP*(.182-.33*phase),.038,tone,.912*fly*fade)
				flare(p,.128,tone,fade*fly)
func wheel_edges(rig,omega:float,amount:float,attack:float):
	# Trace the twelve actual outer tips. The small wake flips when the rotor
	# brakes or reverses. It never spins at a different rate from the shell.
	if amount<.005:return
	var hub=rig.center
	var up=rig.tilt.y
	var hot=attack*amount
	var velocity=clampf(absf(omega)*.058,.0,1.)
	var hand=signf(omega)
	for i in 12:
		var p=rig.petals[i]
		var tip=p.pose.origin+p.pose.basis.y*p.half_size
		var d=tip-hub
		var radial=(d-up*d.dot(up)).normalized()
		var around=up.cross(radial)*hand
		var tooth=tip+radial*.114+around*.12
		var tint=PEARL if i%3==0 else GOLD
		ray(p.pose.origin,tooth,.086,tint,amount*.86,.3,1.)
		var trace=[]
		for j in 10:
			var f=1.-j/9.
			var a=-hand*f*(.245+velocity*(1.17 if i%3==0 else .403))
			trace.append(hub+d.rotated(up,a)*(1.+f*.092*velocity)+up*(f*.167*velocity))
		ribbon(trace,.153+velocity*.054,tint,amount*(.552+.378*velocity))
		if i%3==0:
			ray(tooth-around*.629-up*.132,tooth,.113,ICE,hot)
			flare(tooth,1.31,GOLD,hot*.967,.101)
			flare(tip,.625,PEARL,amount*.821)
		else:flare(tip,.389,tint,.796*amount)
