extends Node
const Hero=preload("res://code/player.gd")
const GATE=17
const LIBRARY=10
const WEST=0
var world
var player
var spots:Array
var scene_floor=[]
var gains={}
var total=0
var closest=0
var goal=1
var near_name=""
var distance=0.
var flag_timer=0.
var cache=[]
var actual={}
var valid=[]
var zones=[]
signal stamped(index:int)
# Validated for this immutable campus. Re-bake whenever the collision mesh changes.
# Live casts, destructible obstacles and character collisions are still evaluated.
const ROUTE_ID="881695b3aaeee20cc4253fff26de12aac56d2ac7a8d8400b2793e36cf412ec10"
const FLOORS=[
	[Vector3(-586.0992431640625,-7.2069993019104,120.56768798828125),0.9577034282360464,0.02940774644180422],
	[Vector3(-532.8485717773438,-7.2077717781066895,74.4504165649414),1.62086241161853,0.08254542796616864],
	[Vector3(-492.46539306640625,-7.1529998779296875,127.04920959472656),0.5403333271616737,0.09006127603113906],
	[Vector3(-489.9268493652344,1.4539998769760132,100.19851684570312),2.490017848804571,-0.00571046467290309],
	[Vector3(-497.1753845214844,-5.5556745529174805,56.352508544921875),0.9170125402966895,0.11614792465625425],
	[Vector3(-213.80279541015625,1.2520776987075806,62.1999397277832),-1.5286142924385406,0.19498536267177435],
	[Vector3(-200.59381103515625,1.2376329898834229,42.65325927734375),0.4689657010361133,0.16613495498362607],
	[Vector3(-192.1737823486328,1.77500319480896,33.356170654296875),0.969452582005552,-0.00355218165387333],
	[Vector3(-157.1646728515625,0.20799970626831055,39.094120025634766),0.96516715848491,0.00859576050195101],
	[Vector3(-93.60006713867188,1.1039998531341553,-13.10830020904541),-2.139405214707099,0.02160776305862474],
	[Vector3(-32.513999938964844,0.22400057315826416,13.09000015258789),-2.1587325586641244,0.5850097886383311],
	[Vector3(-59.77109909057617,0.4009981155395508,56.87739944458008),-2.291783820608445,0.06085352944257633],
	[Vector3(7.5877299308776855,-2.3359999656677246,-5.254000186920166),-2.1338982547797625,0.05866624743082137],
	[Vector3(162.93780517578125,-5.212497711181641,-5.157599925994873),-2.192064672452895,0.1576029713577068],
	[Vector3(171.06149291992188,-4.76200008392334,-3.000699996948242),2.0272219371183313,-0.134],
	[Vector3(47.500301361083984,-2.763007164001465,102.94419860839844),0.30990814195003447,0.00819854947932874],
	[Vector3(42.4744987487793,-2.76200008392334,119.46499633789062),-0.6075162289657544,-0.03607958049316186],
	[Vector3(91.58000183105469,-3.434055805206299,171.0),-0.6221429431041217,0.23601920613865443],
	[Vector3(-73.09159851074219,0.6976438760757446,-75.41419982910156),-1.040299583596866,-0.03238175242310641],
	[Vector3(-327.6173400878906,-1.1590006351470947,158.1776885986328),2.511277442657506,-0.09293897018949104],
	[Vector3(-239.18499755859375,-3.6690001487731934,179.59300231933594),-1.6131750271342205,-0.00269803976363652],
	[Vector3(-247.42669677734375,7.143002033233643,14.160990715026855),1.8515479634923184,0.075995723622555],
	[Vector3(-185.0576171875,1.7750030755996704,30.568199157714844),1.7848488327803456,-0.32160810101830956],
	[Vector3(-70.12890625,0.1949995756149292,-21.172290802001953),-2.176425201741469,0.03073005404905203],
	[Vector3(-82.27870178222656,5.441000938415527,48.82419967651367),-2.1567049032310344,0.00459746757018905],
	[Vector3(173.2624053955078,-4.76200008392334,2.3647000789642334),1.2778855333903236,-0.134],
	[Vector3(45.97854995727539,-2.4422335624694824,36.838260650634766),2.49012404432122,-0.04211811705213054],
	[Vector3(-610.7255249023438,-9.682000160217285,123.62700653076172),1.9952533525487424,0.19655912398366487],
	[Vector3(423.4570007324219,-9.181998252868652,-264.9320068359375),-1.4102260356114182,0.0]
]
func prepared_floors():
	if spots.size()!=FLOORS.size() or FileAccess.get_sha256("res://campus/spots.json")!=ROUTE_ID:return false
	for i in spots.size():
		if spots[i].route:total+=1
		scene_floor.append(FLOORS[i][0]);valid.append(true)
		spots[i].yaw=FLOORS[i][1]
		spots[i].pitch=FLOORS[i][2]
	return true

func init(w,p):
	world=w;player=p
	spots=world.json("spots")
	var aliases={"SHIYU":"时雨楼","FOOD_A":"A 餐厅","FOOD_B":"B 餐厅","RIXIN_S":"博物馆","HOUDE":"厚德大厦","PL_LIBRARY":"图书馆广场","WEST_T1":"屋顶网球场","WEST_T2":"屋顶网球场"}
	for id in w.world_info.labels:
		if id.begins_with("CONN"):continue
		var rep=w.world_info.labels[id]
		var poly=PackedVector2Array()
		for xy in rep.poly:poly.append(Vector2(xy[0],-xy[1]))
		if poly.size()<3:continue
		var center=Vector2(rep.xy[0],-rep.xy[1])
		var r=2.
		for corner in poly:r=maxf(r,corner.distance_to(center)+26.)
		var name1=aliases.get(id,rep.n)
		zones.append([center,poly,r*r,name1,rep.z+rep.h,rep.z,id])
	total=0
	if prepared_floors():
		# Spend only a fraction of the previous 29-spot probe on the live entry.
		# No pinned set is retained: normal expiry applies after movement.
		var zone=w.space
		var key=zone.cell(scene_floor[GATE])
		for ix in range(-2,3):
			for iy in range(-2,3):
				zone.ensure(key+Vector2i(ix,iy))
		print("ROUTES ",spots.size()," safe ",valid.count(true)," landmarks ",total," exact")
		return
	var shell=CapsuleShape3D.new()
	shell.height=1.492
	shell.radius=.342
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=shell;q.collision_mask=1|2
	for row in spots:
		world.space.probe(world.v(row.eye))
		if row.route:total+=1
		var data=find_floor(world.v(row.eye),q)
		scene_floor.append(data[0]);valid.append(data[1])
		if row.title in ["弘本书店","弘本 · 阅读席"]:
			var yaw=row.yaw
			var head=data[0]+Vector3.UP*1.212
			var score=-10.
			for offset in [0.,.51,-.51,1.041,-1.041,1.529,-1.529,1.934,-1.934,2.471,-2.471,PI]:
				var axis=Hero.forward(yaw+offset)
				var d=4.23
				for side in [-.15,.182,.383]:
					var start=head+Hero.right(yaw+offset)*side
					var test=world.cast(start,start-axis*4.23+Vector3.UP*.696,1|2)
					if test:d=minf(d,test.position.distance_to(start))
				var weight=minf(3.65,d)-absf(offset)*.226
				if weight>score:score=weight;row.yaw=yaw+offset
			row.pitch=-.134
	print("ROUTES ",spots.size()," safe ",valid.count(true)," landmarks ",total)
func find_floor(start:Vector3,q):
	var top=world.cast(start,start+Vector3.DOWN*35.,1)
	var prefer=top.position if top else start-Vector3.UP*1.62
	var scale=0.0
	var best=null;var value=1000.
	for r in [0.,.694,1.245,2.284,3.672,5.177,7.42]:
		var cnt=1 if r==0 else 16
		for k in cnt:
			var ang=k*TAU/cnt
			var at=start+Vector3(cos(ang)*r,0.,sin(ang)*r)
			var hit=world.cast(at+Vector3.UP*.104,at+Vector3.DOWN*33.,1)
			if not hit or absf(hit.normal.y)<.718:continue
			var pos=hit.position+Vector3.UP*.041
			q.transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*.772)
			if not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
			var cost=r+absf((at.y-1.63)-pos.y)*1.338
			if cost<value:
				value=cost;best=pos
		if best!=null and value<=r+.79:return [best,true]
	return [best if best!=null else prefer+Vector3.UP*.12,best!=null]

func land(index:int):
	index=posmod(index,spots.size())
	var target=scene_floor[index]
	# Newly placed wooden obstacles are taken into account even when changing map locations.
	var hit=world.cast(target+Vector3.UP*4.,target,4)
	if hit:target=hit.position+Vector3.UP*.027
	player.set_spawn(target,spots[index].yaw)
	closest=index;near_name=spots[index].title
	goal=next_goal(index+1)
	cache.clear()
	return target

func next_goal(first):
	for j in spots.size():
		var i=posmod(first+j,spots.size())
		if spots[i].route and not gains.has(str(i)):return i
	return -1

func on_gate_apron(point:Vector3):
	return scene_floor.size()>GATE and point.distance_squared_to(scene_floor[GATE])<24.*24.

func current(point):
	var winner=closest
	var best=1.e12
	for i in scene_floor.size():
		var d=scene_floor[i]-point
		var score=d.x*d.x+d.z*d.z+d.y*d.y*1.725
		if score<best:best=score;winner=i
	closest=winner
	near_name=spots[closest].title
	if best>11.5*11.5:
		# Distances to the occupied plots, rather than their centres or unrelated camera bookmarks.
		var cost=minf(best,1.0e11)
		var here=Vector2(point.x,point.z)
		for area in zones:
			if here.distance_squared_to(area[0])>area[2]:continue
			var poly:PackedVector2Array=area[1]
			var distance=0.
			if not Geometry2D.is_point_in_polygon(here,poly):
				distance=1.e12
				for j in poly.size():
					distance=minf(distance,here.distance_squared_to(Geometry2D.get_closest_point_to_segment(here,poly[j-1],poly[j])))
			distance+=maxf(0.,area[5]-point.y-1.3)*1.87
			if distance<cost:
				cost=distance
				near_name=area[3]
		var u=1400.+(.82215*here.x-.56928*here.y)/.542894
		var v=700.+(.56928*here.x+.82215*here.y)/.542894
		if u>=1338. and u<1432. and v>548. and v<=618.:near_name="孔子广场西阶"
		if u>=1315. and u<=1382. and v>751. and v<790.:near_name="图书馆南坡"
		if near_name.length()>9:near_name=near_name.left(9)
	var indoor=campus_area(point)
	if not indoor.is_empty():near_name=indoor
	return sqrt(best)

func update(dt,discover):
	flag_timer-=dt
	if flag_timer<=0.:
		flag_timer=.192
		distance=current(player.position)
		if discover and distance<8.77 and spots[closest].route and not gains.has(str(closest)):
			gains[str(closest)]=true
			if goal==closest or goal<0:goal=next_goal(closest+1)
			stamped.emit(closest)

# The same horizontal location can be a shop, an upper residence, or a road under the bridge.
func campus_area(point:Vector3)->String:
	if point.y>28. or point.x>445. or point.x< -550.:return ""
	var ref=world.world_info.labels.LIB
	var area=Vector2(point.x-ref.xy[0],-point.z-ref.xy[1]).rotated(-deg_to_rad(ref.a))
	# Footprints at closely spaced junctions take priority over more distant bookmarks.
	if point.y<5.76:
		if area.x>22.6 and area.x<60.3 and area.y> -77.2 and area.y< -46.9:return "太极广场"
		if area.x> -200. and area.x< -104. and area.y>52.6 and area.y<73.2:return "一号场北弯道"
		if area.x> -338.5 and area.x< -148.5 and absf(area.y-244.)<8.3:
			return "友敏苑路口" if absf(area.x+248.74)<5.4 else "友敏苑沿街"
		if area.x>100.8 and area.x<137.8 and area.y> -152.6 and area.y< -47.3:
			if area.y> -79.:return "XIT 书吧 · 花桌"
			if area.y< -121.8:return "XIT 书吧 · 阅读舱"
		if area.x>180.3 and area.x<202.6 and area.y> -74.97 and area.y< -40.1:return "正心大厦北侧"
		if area.x>172.2 and area.x<301.1 and area.y> -4.52 and area.y<9.1:return "音乐港"
		if area.x>156.7 and area.x<213.21 and area.y> -29.2 and area.y<= -4.52:return "音乐厅"
		if area.x>348.3 and area.x<394.4 and area.y> -4. and area.y<24.3:return "齿轮水庭"
		if area.y>24.3 and area.y<76.7:
			if area.x>=193. and area.x<294.:return "百树园"
			if area.x>=294. and area.x<339.6:return "天鹭园"
			if area.x>=346. and area.x<392.:return "同舟园"
			if area.x>=417. and area.x<459. and area.y>45.:return "天工园"
			if area.x>=477. and area.x<555. and area.y>53.:return "校友园"
		if area.x>299.8 and area.x<517.6 and absf(area.y+143.5)<12.:return "问津园"
		if area.y> -5.2 and area.y<71.1 and absf(area.x+83.61-.013*(area.y-40.45)-.0584*maxf(0.,area.y-40.45))<5.3:return "一号场东弯道"
		if area.x> -349. and area.x< -317. and absf(area.y-135.4)<3.36:return "考试中心南侧"
		if area.x> -317. and area.x< -149. and absf(area.y-137.32)<3.37:return "友达与友惠石板路" if area.x< -243. else "书院石板路"
		if area.y>83.24 and area.y<130.16 and absf(area.x+80.8923-.028863*(area.y-78.4519))<5.131:return "厚德与 A 餐厅"
		if area.x> -240.52 and area.x< -87.5 and absf(area.y-79.534+.015952*(area.x+147.667))<5.279:
			return "一号场 · 看台" if area.x< -151.35 else "一号场 · A 餐厅"
		if area.x> -259.24 and area.x< -246.69 and absf(area.y-107.51)<5.33:return "友达东侧楼门"
		if area.x> -257.93 and area.x< -239.64 and area.y>73.16 and area.y<96.78:return "友达书院路口"
		if area.x> -121.331 and area.x< -91.4 and area.y>187.4 and area.y<201.21:
			return "A 餐厅 · 猪脚饭" if area.x< -107.34 else "A 餐厅北侧"
		if area.x> -162.13 and area.x< -151.88 and area.y>198.4 and area.y<222.45:return "学生街 · 首层连铺"
		if area.x> -351.21 and area.x< -341.81 and area.y>235.2 and area.y<245.61:return "时雨楼外阶"
	if point.x>59.:return ""
	var street_ref=world.world_info.labels.DORM_GONG
	var road_xy=Vector2(point.x-street_ref.xy[0],-point.z-street_ref.xy[1]).rotated(-deg_to_rad(street_ref.a))
	if road_xy.x> -41. and road_xy.x<115.6 and absf(road_xy.y-35.56-.0154*road_xy.x)<4.2 and point.y<6.8:
		if road_xy.x>100.:return "学生街东口"
		return "学生街" + ("西段" if road_xy.x<46. else "东段")
	if absf(area.x-90.66)<27.86 and absf(area.y-95.28)<5.517 and point.y>17.86 and point.y<23.32:
		return "怀德至厚德 · 连廊"
	if absf(area.x-153.636)<35.61 and absf(area.y-105.86)<16.6 and point.y>.61 and point.y<23.61:
		return "怀德大厦  "+str(1+int(point.y>5.14)+int(point.y>9.65)+int(point.y>14.18)+int(point.y>18.73))+"F"
	if area.y>=76.14 and area.y<89.37 and absf(area.x-152.524)<9.11 and point.y<2.91:return "怀德南阶"
	if area.x>=-66.02 and area.x<=55.7 and area.y< -36.08 and area.y> -40.24 and point.y<3.67:
		if absf(area.x+29.598)<4.25:return "图书馆南侧门"
		return "师德路 · 图书馆"
	if area.x< -63.45 and area.x> -77.11 and area.y> -34.2 and area.y<33.96 and point.y<4.31:return "师道路 · 图书馆"
	if absf(area.x)<63.44 and absf(area.y)<36.35 and point.y>=.287 and point.y<26.34:
		if point.y<5.11 and area.x> -7.652 and area.x<43.364 and area.y< -1.6 and area.y> -22.28:return "图书馆 · 镜池"
		return "主图书馆  "+str(1+int(point.y>5.17)+int(point.y>10.21)+int(point.y>15.24)+int(point.y>20.26))+"F"
	if point.y<9.55:
		if area.x>120.38 and area.x<172.76 and area.y> -19.15 and area.y<55.664:return "至未园 · 孔子广场"
		if area.x>=108.53 and area.x<122.2 and area.y>-14.432 and area.y<36.91:return "广场西阶"
		if area.x>=63.44 and area.x<108.55 and area.y> -31.2 and area.y<46.82:return "图书馆广场"
	for id in ["CONN_FOOD","HOUDE","FOOD_A","FOOD_B","DORM_RONG","DORM_REN","DORM_AI"]:
		var b=world.world_info.labels[id]
		var local=Vector2(point.x-b.xy[0],-point.z-b.xy[1]).rotated(-deg_to_rad(b.a))
		var h=point.y-b.z
		# The K exterior walkways and shopfronts project beyond the footprint of B.
		if id=="FOOD_B" and local.x>=-43.2 and local.x< -22.53 and local.y>=-48.5 and local.y<45.34:
			if h<3.24:
				if local.y>=20.8 and local.y<36.3:return "B 餐厅 · 临街店"
				if local.y>2.65 and local.y<20.8:return "和膳堂"
				if local.y< -24.36 and local.x>=-34.5:return "丰膳堂南口"
			if local.x>=-29.52 and local.x< -22.53 and h>=.47 and h<8.38:
				if local.x< -25.47 and ((local.y> -22. and local.y< -10.41 and h<4.5) or (local.y>19.77 and local.y<31.48 and h>4.1)):
					return "B 餐厅 · 上行" if local.x< -27.38 else "B 餐厅 · 下行"
				if h>7.39:return "B 餐厅  3F"
				if h>4.01:return "B 餐厅  2F"
		if absf(local.x)>(b.size[0]*.5+1.02):continue
		if id in ["DORM_REN","DORM_AI"]:
			if local.y< -1.18 and local.y> -16.45 and h<5.2:return "学生街" + ("西段" if id=="DORM_REN" else "东段")
			continue
		if absf(local.y)>b.size[1]*.5+.41:continue
		if id=="CONN_FOOD":
			if h>6.78 and h<11.8:return "餐厅天桥"
			continue
		if id=="DORM_RONG" and h<21.:return "友达书院"
		if h<.29 or h>=b.h-.72:continue
		if id=="HOUDE":
			var n=1+int(h>=4.73)+int(h>=9.34)+int(h>=13.97)+int(h>=18.55)
			return "厚德大厦  "+str(n)+"F"
		if id=="FOOD_A":
			if local.x>14.94 and local.y>20. and local.y<30.2 and h>=7.42 and h<8.79:return "A 餐厅东梯厅"
			return "A 餐厅  "+str(1+int(h>=4.52)+int(h>=8.75))+"F"
		if id=="FOOD_B":return "B 餐厅  "+str(1+int(h>=4.08)+int(h>=7.51))+"F"
	return ""
