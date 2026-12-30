extends Node3D
# Existing campus character rigs, seated in the model, facing their own table.
const Student=preload("res://code/student.gd")
const HOURS=[1.,.8,.91,.33]
var game
var life
var groups=[]
var students=[]
var active=[]
var delay=0.
var lamp_parts=[]
var power=false
var bedside:OmniLight3D
var shade:StandardMaterial3D
var bedside_at=Vector3.INF
var desk:Node3D
var off_material:StandardMaterial3D
var timer=0.

func build(g):
	game=g;life=g.life
	var spots=["hd_green","a_one","a_two","a_buffet","b_one","b_two","b_three","xit_shade","xit_pod","track_foot"]
	var guests=[12,11,7,6,10,6,5,3,2,6]
	for k in spots.size():
		var eye=g.campus.v(g.tour.stops[spots[k]].eye)-Vector3.UP*1.61
		groups.append({mid=eye,capacity=guests[k],places=[],id=spots[k]})
	desk=Node3D.new();add_child(desk)
	bedside=OmniLight3D.new();desk.add_child(bedside)
	bedside.light_color=Color("#ffda9a");bedside.omni_range=2.82
	bedside.light_size=.14;bedside.light_energy=2.56
	bedside.light_specular=.21;bedside.visible=false
	off_material=life.props.material("d1c7a5")
	shade=StandardMaterial3D.new()
	shade.albedo_color=Color("#ffe9ba")
	shade.emission_enabled=true;shade.emission=Color("#ffda9b");shade.emission_energy_multiplier=2.4
	for bucket in life.seats.cells.values():
		for row in bucket:
			if row.kind=="home":lamp(row);continue
			if row.kind=="seat":continue
			for grp in groups:
				var delta=row.pos-grp.mid
				if delta.y< -.38 or delta.y>1.13:continue
				var length=delta.length()
				if length>16.6 or length<2.67:continue
				if grp.id=="hd_green" and (row.kind!="lesson" or length>12.):continue
				if grp.id in ["xit_shade","xit_pod"] and (length<7.2 or row.kind not in ["shade","pod"]):continue
				if grp.id=="track_foot" and row.kind!="stand":continue
				grp.places.append(row)
	for g1 in groups:
		var supply=g1.places
		var out=[]
		if not supply.is_empty():
			for i in supply.size():
				var s=supply[(i*23+9)%supply.size()]
				var suitable=true
				for t in out:
					if s.pos.distance_squared_to(t.pos)<1.10:suitable=false;break
				if not suitable:continue
				out.append(s)
				if out.size()>=g1.capacity:break
		g1.places=out
	desk.visible=false

func lamp(row):
	var dir=row.dir
	var right=dir.cross(Vector3.UP)
	var base=row.table+right*.314+dir*.046
	var n=Node3D.new();desk.add_child(n)
	n.position=base
	n.rotation.y=-game.player.yaw_to(dir)
	var shape=life.props
	shape.tube(n,Vector3.ZERO,.089,.086,.026,"334e50")
	shape.tube(n,Vector3(0,.154,0),.014,.012,.288,"bda377")
	var cover=shape.tube(n,Vector3(.0,.294,0),.121,.074,.114,"688579")
	var face=shape.tube(n,Vector3(.0,.234,0),.107,.109,.016,"d1c7a5")
	lamp_parts.append([row,face,base])
func toggle():
	power=not power
	update_lamp()
	game.sound.play("switch",-20.,1.13 if power else .851)
	game.ui.notice("书桌台灯　·　"+("已点亮" if power else "已关灯"),1.55)
	game.save()

func update_lamp():
	var h=game.player
	var daily=not game.arena.enabled
	var d=9.*9.
	var nearest=-1
	if daily:
		for i in lamp_parts.size():
			var s=lamp_parts[i][0]
			if absf(s.pos.y-h.position.y)>2.16:continue
			var dist=s.pos.distance_squared_to(h.position)
			if dist<d:d=dist;nearest=i
	desk.visible=nearest>=0
	bedside.visible=power and desk.visible
	for i in lamp_parts.size():
		var on=power and i==nearest
		lamp_parts[i][1].material_override=shade if on else off_material
		if on:bedside.position=lamp_parts[i][2]+Vector3.UP*.189
	if nearest>=0:bedside_at=lamp_parts[nearest][0].pos

func make_person(i):
	var w=game.campus.passers
	if w.library.is_empty():return null
	var idx=(i*5+2)%w.library.size()
	var p=Student.new();add_child(p)
	p.setup(w.casting[idx],w.library[idx],800+i)
	if p.props:p.props.visible=false
	p.set_meta("seated",true)
	var note=Node3D.new()
	p.add_child(note)
	var props=life.props
	props.block(note,Vector3(0,.008,0),Vector3(.247,.016,.18),"f9efcf")
	props.block(note,Vector3(-.119,.022,0),Vector3(.016,.016,.186),"336e6a")
	var tray=Node3D.new();p.add_child(tray)
	props.block(tray,Vector3(0,.014,0),Vector3(.366,.027,.228),"a7825e")
	props.tube(tray,Vector3(-.074,.056,0),.054,.087,.068,"f7efcf")
	props.food(tray,Vector3(-.074,.089,0),Vector3(.151,.044,.144),"e79c51")
	props.tube(tray,Vector3(.097,.09,.023),.043,.055,.126,"f8f5dd")
	props.tube(tray,Vector3(.097,.155,.023),.051,.051,.005,"80421e")
	students.append([p,note,tray])
	return p

func refresh():
	update_lamp()
	if DisplayServer.get_name()=="headless":return
	var hero=game.player
	var density=HOURS[game.campus.time_id]
	var total=0
	for p in active:
		p.visible=false
		p.get_meta("place").occupied=false
	active.clear()
	if game.arena.enabled or hero.mode==4:return
	for grp in groups:
		var d=grp.mid-hero.position
		if absf(d.y)>3.06 or d.length_squared()>38.*38.:continue
		for i in mini(grp.places.size(),ceili(grp.capacity*density)):
			var place=grp.places[i]
			if place.pos.distance_squared_to(hero.position)<.16:continue
			if life.seats.enabled and place.pos==life.seats.current.pos:continue
			if total>=students.size():make_person(total)
			if total>=students.size():return
			var pair=students[total]
			var p=pair[0]
			p.visible=true;p.set_meta("place",place)
			place.occupied=true
			p.position=place.pos
			p.rotation.y=atan2(place.dir.x,place.dir.z)
			var dining=place.kind in ["self","buffet","rice","shade"]
			pair[1].visible=place.kind in ["lesson","pod"]
			pair[2].visible=dining
			if place.table!=Vector3.INF:
				var obj=pair[2] if dining else pair[1]
				obj.position=p.to_local(place.table)
			active.append(p)
			pose(p,game.elapsed,false)
			total+=1

func pose(p,t,chat):
	var seat=p.get_meta("place")
	var phase=t+p.offset
	var breathing=sin(phase*1.49)
	var look=sin(phase*.63)
	var down=4.+8.*sin(phase*.71) if chat else 8.+4.*sin(phase*.72)
	p.skel.position=Vector3(0.,.099-p.skel.get_bone_rest(p.bones.pelvis).origin.y,-.045)
	p.rotate_bone("pelvis",0.,0.,0.)
	p.rotate_bone("spine_01",3.+1.1*breathing,0.,.92*look)
	p.rotate_bone("spine_03",2.,1.4*look,0.)
	p.rotate_bone("neck_01",1.66,1.89*look,0.)
	var turn=0.
	if chat:
		var delta=p.to_local(game.player.position)
		turn=clampf(rad_to_deg(atan2(delta.x,delta.z)),-50.,50.)
	p.rotate_bone("head",down,turn+6.*look,-1.43*look)
	for side in [-1.,1.]:
		var suffix="_l" if side>0. else "_r"
		p.rotate_bone("thigh"+suffix,-81.8,2.*side,-2.1*side)
		p.rotate_bone("calf"+suffix,84.2,0.,0.)
		p.rotate_bone("foot"+suffix,-2.4,0.,0.)
		var motion=.35+.48*sin(phase*2.11) if side<0. else .02
		var writing=seat.kind in ["lesson","pod"]
		var lift=.03*motion if writing else .127*maxf(0.,motion)
		var top=Vector3(.164*side,-.866,.47+lift).normalized()
		var low=Vector3(-side*(.31+.16*motion),-.079+lift*4.,1.).normalized()
		var arm=Quaternion(p.vectors["lowerarm"+suffix],top)
		var fore=Quaternion(arm*p.vectors["hand"+suffix],low)*arm
		p.skel.set_bone_pose_rotation(p.bones["upperarm"+suffix],arm)
		p.skel.set_bone_pose_rotation(p.bones["lowerarm"+suffix],arm.inverse()*fore)
func step(dt):
	if game.arena.enabled or game.player.mode==4:
		if not active.is_empty() or desk.visible:hide_seated()
		return
	delay-=dt;timer-=dt
	if delay<=0.:
		delay=.343
		refresh()
	if timer<=0.:
		timer=.044
		for person in active:pose(person,game.elapsed,false)

func hide_seated():
	for p in active:
		p.visible=false
		p.get_meta("place").occupied=false
	active.clear()
	desk.visible=false;delay=0.
