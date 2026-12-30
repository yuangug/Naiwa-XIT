extends Node3D
# Lightweight personal props. All parts share the scene's sun, skylight and indoor lamps.
var cache={}
var game
var active_item=""
var gear:Node3D
var layers=[]
var left=0.
func build(g):
	game=g
	gear=Node3D.new()
	add_child(gear)
	gear.visible=false

func material(hex:String):
	if not cache.has(hex):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(hex)
		m.roughness=.43 if hex not in ["faf4e7","ebdbc0"] else .82
		cache[hex]=m
	return cache[hex]
func part(root,mesh,where,tint):
	var o=MeshInstance3D.new()
	o.position=where;o.mesh=mesh;o.material_override=material(tint)
	root.add_child(o)
	return o
func block(root,pos,extent,tint):
	var m=BoxMesh.new();m.size=extent
	return part(root,m,pos,tint)
func tube(root,p,r0,r1,h,tint):
	var m=CylinderMesh.new();m.top_radius=r1;m.bottom_radius=r0
	m.radial_segments=24;m.rings=1;m.height=h
	return part(root,m,p,tint)
func food(root,p,size,tint):
	var m=SphereMesh.new();m.rings=6;m.radial_segments=12;m.radius=.5;m.height=1.
	var o=part(root,m,p,tint)
	o.scale=size
	return o

func drink(tone,kind):
	tube(gear,Vector3(0,.022,0),.088,.092,.04,"f0e5c7")
	tube(gear,Vector3(0,.149,0),.092,.119,.219,tone)
	tube(gear,Vector3(0,.115,0),.106,.115,.085,"fff8e6")
	for side in [-1,1]:
		block(gear,Vector3(0,.119,.112*side),Vector3(.051,.056,.006),"226251")
		block(gear,Vector3(0,.121,.116*side),Vector3(.009,.036,.004),"f8d45d").rotation.z=.442
	tube(gear,Vector3(0,.277,0),.126,.128,.021,"233d38")
	tube(gear,Vector3(0,.293,0),.122,.11,.018,"fff8e6")
	if kind!="热饮":
		tube(gear,Vector3(.037,.373,0),.012,.012,.155,"348f80").rotation.z=-.189
		tube(gear,Vector3(.052,.451,0),.008,.008,.002,"293a3b")
	else:
		tube(gear,Vector3(0,.312,0),.095,.088,.027,"263c36")
		block(gear,Vector3(0,.327,-.061),Vector3(.042,.003,.011),"081e1e")

func meal(tone):
	block(gear,Vector3(0,.033,0),Vector3(.441,.065,.307),"be8a58")
	block(gear,Vector3(0,.07,0),Vector3(.46,.023,.323),"fff7e5")
	block(gear,Vector3(0,.083,0),Vector3(.432,.009,.298),"6f5036")
	for i in 3:
		var root=Node3D.new();gear.add_child(root);layers.append(root)
		var x=(i-1)*.134
		food(root,Vector3(x,.099,.005),Vector3(.158,.087,.248),"f9f0cf")
		for j in 3:
			var c=["46914a","a4bd46","588d43"][j] if i==0 else tone
			var e=food(root,Vector3(x+.011*cos(i+j),.143,-.083+.065*j),Vector3(.127,.051,.092),c)
			e.rotation.z=sin(i+j*.5)*.191;e.rotation.y=.16*(i+1)
		if i==2:
			food(root,Vector3(x,.169,.045),Vector3(.131,.031,.118),"fff6dc")
			food(root,Vector3(x,.185,.045),Vector3(.067,.036,.064),"f6aa34")
	for j in [-1,1]:
		block(gear,Vector3(.0,.121,.121+j*.012),Vector3(.41,.008,.009),"ead4a3").rotation.y=.061
	block(gear,Vector3(.0,.05,.155),Vector3(.14,.048,.005),"346e57")

func book(tone):
	for side in [-1,1]:
		var half=Node3D.new();gear.add_child(half)
		half.rotation.z=side*.162
		block(half,Vector3(side*.126,.01,0),Vector3(.254,.022,.344),tone)
		block(half,Vector3(side*.121,.031,0),Vector3(.236,.03,.323),"faf4e7")
		for i in 7:
			block(half,Vector3(side*.118,.047,-.095+.03*i),Vector3(.154 if i<6 else .103,.002,.005),"a08a69")
		if side>0:block(half,Vector3(.172,.05,.034),Vector3(.021,.005,.333),"be503b")
	block(gear,Vector3(0,.023,0),Vector3(.015,.036,.342),tone)

func clear():
	for item in gear.get_children():
		gear.remove_child(item);item.queue_free()
	layers.clear()

func update(life,dt):
	left=maxf(.0,left-dt)
	var p=game.player
	var rest=life.seats.enabled
	var ready=game.show in ["","life","pause","map","tour","help","actors"] and p.mode==0 and not game.arena.enabled
	var volume=life.reading if life.panel=="read" else life.loan
	var study=rest and life.seats.current.kind in ["lesson","home"] and life.meal.is_empty()
	var show_book=study or (volume>=0 and (life.panel=="read" or (rest and life.meal.is_empty())))
	var what=""
	if show_book:what="book"+str(volume)
	elif not life.meal.is_empty():what=life.meal.key+str(life.meal.item)+life.meal.temp
	if what!=active_item:
		clear();active_item=what
		if show_book:book("408472" if volume<0 else life.P.BOOKS[volume][2])
		elif not what.is_empty():
			var code=life.meal.key
			var tone=life.P.FOOD[code][life.meal.item][2]
			if code in ["tea","coffee"]:drink(tone,life.meal.temp)
			else:meal(tone)
	p.avatar.material.set_shader_parameter("eating",sin(PI*clampf(left/.86,.0,1.)))
	gear.visible=ready and what!="" and (not game.cam.on_foot_eyes or rest)
	if not gear.visible:return
	var wall=rest and life.seats.current.table!=Vector3.INF
	var mug=not show_book and life.meal.get("key","") in ["coffee","tea"]
	var up=Vector3.UP
	var right=p.right(p.heading)
	var front=p.forward(p.heading)
	var h=p.avatar.height*p.avatar.scale.y
	var beat=sin(p.idle*3.02)*.017
	if not show_book:
		for i in layers.size():
			layers[i].visible=i<life.meal.portions
	var close_at=p.position+up*(h*(.594 if rest else .507)+beat)+front*(.292 if rest else .237)+right*(.036 if show_book else h*(.323 if rest else .426))
	var where=life.seats.current.table if wall else close_at
	var t=sin(PI*clampf(left/.86,0.,1.)) if not show_book else 0.
	var bite=p.position+up*(h*.598)+front*(.34 if rest else .493)+right*.144
	where=where.lerp(bite,t)
	gear.position=where
	gear.rotation=Vector3((-.126 if mug else .057)*t+(.396 if show_book and not wall else 0.),-p.heading,(-.29 if mug else .062)*t)
	gear.scale=Vector3.ONE*(1. if wall else .86 if rest else 1.12)
