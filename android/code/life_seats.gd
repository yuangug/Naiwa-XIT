extends RefCounted
const Places=preload("res://code/life_places.gd")
const SHADE=[[116.778,-70.281],[122.44,-69.57],[120.137,-64.392],[114.763,-64.531],[119.029,-58.735]]
const DOME=[[113.712,-118.157],[122.456,-118.035],[112.61,-131.637],[123.584,-131.183],[112.573,-137.344],[123.442,-136.941],[112.594,-142.916],[123.355,-142.611]]
const CELL=6.
var red_rows=[]
var cells={}
var counts={}
var current={}
var before=Vector3.ZERO
var facing=0.
var prior=[]
var game
var enabled=false
var clock=0.
func bucket(p):
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))
func add(tag,position,direction,table=Vector3.INF,n=0):
	var k=bucket(position)
	if not cells.has(k):cells[k]=[]
	cells[k].append({"kind":tag,"pos":position,"dir":direction,"table":table,"num":n})
	if tag=="seat":red_rows.append(cells[k].back())
	counts[tag]=int(counts.get(tag,0))+1
func spot(x,y,z):
	return Places.LIB+Places.X*x+Places.Y*y+Vector3.UP*z

func build(g):
	game=g
	for idx in Places.SEATS:
		add("seat",Places.seat_point(idx),-Places.Y,Vector3.INF,idx+1)
	# Table sets from reading_gardens.shade, .pod, dining.hall and food_b.
	for row in SHADE:
		var p=spot(row[0],row[1],-2.768)
		for i in 7:
			var theta=i*TAU/7.+.359
			var radius=Places.X*cos(theta)+Places.Y*sin(theta)
			add("shade",p+radius*1.709+Vector3.UP*.428,-radius,p+radius*1.097+Vector3.UP*.814)
	for row in DOME:
		var p=spot(row[0],row[1],-2.864 if row[1]> -125. else -3.027)
		for s in [-1.,1.]:
			for b in [-1.,1.]:
				var along=Places.Y*(b*.413)
				add("pod",p+Places.X*s*.887+along+Vector3.UP*.594,-Places.X*s,p+Places.X*s*.228+along+Vector3.UP*.898)
	for area in ["FOOD_A","FOOD_B"]:
		var a=area=="FOOD_A"
		var building=g.campus.world_info.labels[area]
		var p=Vector3(building.xy[0],building.z,-building.xy[1])
		var cols=[-10.545,-7.985,-2.974,-.516,5.398,8.078] if a else [-12.753,-9.837,-6.58,-.746,2.284,8.018,11.036]
		var z=[.976,4.752,8.927] if a else [.906,4.238,7.723]
		for i in 3:
			for j in (22 if a else 21):
				var y=lerpf(-36.742,37.442,j/21.) if a else lerpf(-33.755,37.035,j/20.)
				for x in cols:
					if a:
						if absf(y-1.01)<1.51 or (x>4 and 2.644<y and y<12.31) or j in [5,16]:continue
					elif j in [3,8,14,18] or (x< -8 and -27.3<y and y< -20.66) or (x< -8 and 3.11<y and y<14.09) or (i==2 and y>29.) or (i==1 and x< -12.):continue
					var c=p+Places.X*x+Places.Y*y+Vector3.UP*z[i]
					for s in [-1.,1.]:
						for b in [-1.,1.]:
							var edge=c+Places.X*(b*.356)
							add("self" if a and i==2 else "rice" if a else "buffet",edge+Places.Y*s*.64+Vector3.UP*.434,-Places.Y*s,edge+Places.Y*s*.125+Vector3.UP*.771)
	# Yellow benches outside the A counter and the three Music Harbour tables.
	var food=g.campus.world_info.labels.FOOD_A
	var forecourt=Vector3(food.xy[0],food.z+.681,-food.xy[1])+Places.Y*50.995
	for side in [-1.,1.]:
		for s in [-1.,1.]:
			for offset in [-.362,.362]:
				var center=forecourt+Places.X*(side*2.936+offset)
				add("rice",center+Places.Y*(s*.882)+Vector3.UP*.449,-Places.Y*s,center+Places.Y*(s*.135)+Vector3.UP*.777)
	for loc in [[201.923,5.641],[208.443,8.533],[213.128,4.115]]:
		var center=spot(loc[0],loc[1],-1.988)
		for i in 4:
			var angle=lerpf(.72,5.47,i/3.)
			var axis=Places.X*sin(angle)+Places.Y*cos(angle)
			add("coffee",center+axis*1.292+Vector3.UP*.486,-axis,center+axis*.616+Vector3.UP*.875)
	# Full-size green and blue lecture-room seats, in the local lower-left frame.
	var hd=g.campus.world_info.labels.HOUDE
	var base=Vector3(hd.xy[0],hd.z,-hd.xy[1])
	var floors=[4.964,9.557,14.15,18.743]
	for span in [[-60.51,-9.346,3],[-2.989,23.426,2],[29.799,61.98,2]]:
		for room in span[2]:
			var start=lerpf(span[0],span[1],float(room)/span[2])
			var end=lerpf(span[0],span[1],float(room+1)/span[2])
			var far_wall=13.068+start*.02857 if start<15. else 17.075+.0114*start
			var length=minf(4.325,(far_wall-1.451-3.21)*.5)
			var rows=clampi(roundi((end-start-5.35)/1.137),4,9)
			var columns=maxi(3,roundi(length/.769))
			for i in rows:
				var x=lerpf(start+3.697,end-2.396,float(i)/(rows-1))
				for s in [-1.,1.]:
					var mid=(far_wall+1.451)*.5+s*(length*.5+.733)
					for j in columns:
						var y=mid+((float(j)+.5)/columns-.5)*length
						for level in floors:
							var c=base+Places.X*x+Places.Y*y+Vector3.UP*level
							add("lesson",c+Places.X*.437+Vector3.UP*.441,-Places.X,c+Vector3.UP*.781)
	# Six fitted desks under the bunks in the furnished Youda room.
	var hall=g.campus.world_info.labels.DORM_RONG
	var a=deg_to_rad(hall.a)
	var xx=Vector3(cos(a),0.,-sin(a))
	var yy=Vector3(-sin(a),0.,-cos(a))
	var room_center=Vector3(hall.xy[0],hall.z+3.964,-hall.xy[1])+xx*6.181-yy*13.793
	for s in [-1.,1.]:
		for off in [-2.095,0.,2.095]:
			var c=room_center+xx*s*2.334-yy*s*(off+.059)
			add("home",c-xx*s*1.137+Vector3.UP*.492,xx*s,c-xx*s*.671+Vector3.UP*.784)
	# Painted seats on the real arc at the north bend.
	for span in [[51.807,62.007],[64.74,88.67],[99.802,116.652]]:
		for j in 4:
			var r=47.695+j*.767
			var amount=roundi(deg_to_rad(span[1]-span[0])*r/.513)
			for k in amount:
				var angle=deg_to_rad(lerpf(span[0],span[1],(k+.5)/amount))
				var axis=Places.X*cos(angle)+Places.Y*sin(angle)
				add("stand",spot(-150.139,18.558,-3.465+.366*j+.097)+axis*(r+.184),-axis)
	print("LIFE_SEATING ",JSON.stringify(counts))

func nearest(p):
	var k=bucket(p)
	var hit={}
	var score=INF
	for dx in [-1,0,1]:
		for dy in [-1,0,1]:
			for item in cells.get(k+Vector2i(dx,dy),[]):
				if item.get("occupied",false):continue
				var d=item.pos-p
				var tag=item.kind
				var range_m=2.99 if tag=="seat" else 2.54 if tag in ["lesson","home"] else 1.89
				if tag in ["pod","shade"]:range_m=6.52
				if tag=="stand":range_m=2.25
				if absf(d.y-.387)>(.64 if tag!="stand" else .95):continue
				var dist=(d-Vector3.UP*.392).length_squared() if tag=="seat" else d.length_squared()
				if dist>score or dist>range_m*range_m:continue
				if tag not in ["seat","pod","shade","stand"] and game.campus.cast(p+Vector3.UP*1.11,item.pos+Vector3.UP*.62,256):continue
				hit=item;score=dist
	return hit

func sit(item):
	if enabled or item.is_empty():return
	var h=game.player
	var cam=game.cam
	before=h.position;facing=h.heading
	prior=[cam.yaw,cam.pitch,cam.zoom,cam.alternate,cam.on_foot_eyes]
	enabled=true;current=item;clock=0.
	game.jumped=false;game.coach=0.
	h.speed=0.;h.velocity=Vector3.ZERO;h.steering=0.;h.visual_step=0.;h.grounded=true
	h.rig.position=Vector3.ZERO;h.rig.rotation=Vector3.ZERO
	h.contact.visible=false
	h.heading=h.yaw_to(item.dir);h.rotation.y=-h.heading
	h.position=item.pos+Vector3.UP*.009
	h.avatar.scale=Vector3(.682,.662,.682) if item.kind in ["seat","stand"] else Vector3(.58,.593,.58)
	h.avatar.effort=0.;h.avatar.hop=0.
	cam.sitting=true
	var angle=h.heading+2.32
	var zoom=.697
	if item.kind not in ["seat","stand"]:
		angle=h.heading+1.207;zoom=.496
		if item.kind=="pod":angle=h.heading+.91;zoom=.358
	if item.kind=="home":angle=h.heading+.18;zoom=.462
	if item.kind=="pod":angle=h.heading+1.991;zoom=.482
	var pitch=-.228 if item.kind in ["lesson","home","pod"] else -.186
	var distance=zoom*4.18
	var target=h.position+Vector3.UP*h.avatar.height*h.avatar.scale.y*.816
	var longest=0.
	var view=angle
	for az in [angle,2.*h.heading-angle,h.heading+2.78,h.heading-2.78,h.heading+.351,h.heading-.351,h.heading+1.55,h.heading-1.55]:
		var from=target+h.right(az)*.182
		var aim=h.forward(az)*cos(pitch)+Vector3.UP*sin(pitch)
		var room=cam.ray_distance(from,from-aim*distance)
		if room>longest:longest=room;view=az
		if room>=distance-.05:break
	if item.kind=="seat" and cam.on_foot_eyes:view=h.heading;pitch=-.149
	cam.align(view,pitch,not (item.kind=="seat" and prior[4]))
	cam.zoom=zoom
	cam.step(.016,true)
	idle(.01)
	game.sound.play("swish",-21.,.876)

func idle(dt):
	clock+=dt
	var h=game.player
	h.idle+=dt
	h.avatar.update_pose(dt,0.,0.,0.,1)
	h.avatar.rotation.x=-.046+.013*sin(clock*1.81)
	h.avatar.rotation.y=PI+.074*sin(clock*.64)
	h.avatar.material.set_shader_parameter("seated",.19)
	h.avatar.material.set_shader_parameter("rest_pose",1.)

func leave():
	if not enabled:return
	enabled=false
	var h=game.player
	var cam=game.cam
	cam.sitting=false
	h.position=before;h.heading=facing;h.rotation.y=-facing
	h.velocity=Vector3.ZERO;h.avatar.rotation=Vector3(0.,PI,0.)
	h.avatar.scale=Vector3.ONE;h.avatar.material.set_shader_parameter("seated",0.)
	h.avatar.material.set_shader_parameter("rest_pose",0.)
	h.contact.visible=true;h.grounded=true;game.jumped=false
	cam.zoom=prior[2];cam.alternate=prior[3];cam.on_foot_eyes=prior[4]
	cam.align(prior[0],prior[1],false)
	current={}
	prior.clear()

# Arrow keys only. WASD, jump and U keep their existing get-up behaviour.
func shift_seat(key):
	if not enabled or current.get("kind","")!="seat":return false
	if key not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:return false
	var i=int(current.num)-1
	var col=i%22+int(key==KEY_RIGHT)-int(key==KEY_LEFT)
	var band=floori(i/22.)%3+int(key==KEY_DOWN)-int(key==KEY_UP)
	if col<0 or col>21 or band<0 or band>2:
		game.ui.notice("已到这一组的边缘　·　U 起身走到过道",1.3)
		return true
	var next=red_rows[floori(i/66.)*66+band*22+col]
	if next.get("occupied",false):
		game.ui.notice("这个座位有人",1.4)
		return true
	current=next
	game.player.position=current.pos+Vector3.UP*.009
	game.cam.step(.016,true)
	game.ui.notice(Places.seat_tag(current.num)+"　·　方向键换座　·　U 起身",1.7)
	return true
