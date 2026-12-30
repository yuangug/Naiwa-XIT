extends RefCounted
# Model-space stops are exported from the same surveyed frames as the meshes.
const GROUPS=[
	["学生街","师生路","ss_row",["ss_walk","ss_east","ss_market","ss_gate","k_cross","west_step"]],
	["食堂 A","颐膳堂","a_two",["a_one","a_two","a_buffet","k_aeast","k_astair","a_rice","a_pit"]],
	["食堂 B","餐厅天桥","ab_bridge",["b_one","b_two","b_three","ab_bridge","b_west","k_front"]],
	["友达书院","生活区","yd_front",["yd_front","yd_lobby","yd_room","yd_arch"]],
	["厚德大厦","教学区","hd_green",["hd_gate","hd_green","hd_light","hd_strip"]],
	["主图书馆","镜池与挑廊","l_entry",["l_entry","l_foyer","l_koi","l_landing","l_reading","l_verge"]],
	["至未园","孔子广场","l_avenue",["l_monument","l_teacher","l_flight","l_avenue","l_thinker"]],
	["怀德大厦","实验楼与连廊","l_bay",["l_lab","l_lightwell","l_hall","l_labroom","l_link"]],
	["一号场周边","运动区","l_north_bend",["strip_bend","track_bend","track_foot","track_strip"]],
	["书院街巷","生活区","l_rear_lane",["yd_east","lane_stone","lane_exam","lane_cross","lane_shops","tea_alley"]],
	["书吧与音乐港","中轴","l_music_cafe",["xit_shade","xit_pod","zx_link","music_door","port_arch","port_cafe"]],
	["景观长廊","园林","l_engine_pond",["baishu","tianlu","tongzhou","gear_water","tiangong","alumni"]],
	["问津园","二号门","l_wen_bridge",["wen_west","wen_link","wen_sail","wen_rest","wen_east"]],
	["太极广场","至善楼前","rc_tairaked",["row_seats","rc_pattern","rc_steps","rc_field"]],
	["日新大厦","博物馆","rc_museum2",["rc_museum","rc_door","rc_rx","rc_rxin","rc_east"]],
	["明德大厦","西区书院","rc_mdfront",["rc_mdwest","rc_md","rc_mdcourt","rc_west","rc_opp"]],
	["音乐港","学生交流","rc_musicgate",["rc_music","rc_concert","rc_student","rc_bridge","rc_expo"]],
	["天鹭园","林间步道","rc_bankway",["rc_stone","rc_pool","rc_platform","rc_tong","rc_bai","rc_work"]]
]
const PRECINCT=["l_verge","l_entry","l_monument","l_lab","l_link","l_koi","l_avenue"]
func switch_page():
	column=5 if column<5 else (8 if column<8 else (13 if column<13 else 0))
	row=0
const STREET=["hd_strip","track_strip","yd_arch","yd_east","a_rice","a_pit","tea_alley","west_step"]
const TRAIL=["row_seats","rc_pattern","rc_steps","rc_field","rc_museum","rc_door","rc_rx","rc_rxin","rc_east","rc_mdwest","rc_md","rc_mdcourt","rc_west","rc_opp","rc_music","rc_concert","rc_student","rc_bridge","rc_expo","rc_stone","rc_pool","rc_platform","rc_tong","rc_bai","rc_work","strip_bend","track_bend","track_foot","lane_stone","lane_exam","lane_cross","lane_shops","xit_shade","xit_pod","zx_link","music_door","port_arch","port_cafe","baishu","tianlu","tongzhou","gear_water","tiangong","alumni","wen_west","wen_link","wen_sail","wen_rest","wen_east"]
func visit_trail(g):
	var backward=Input.is_key_pressed(KEY_SHIFT)
	var base=TRAIL.find(active)
	var i=posmod(base+(-1 if backward else 1),TRAIL.size()) if base>=0 else (TRAIL.size()-1 if backward else 0)
	if go(g,TRAIL[i]):
		g.cam.on_foot_eyes=true
		g.cam.step(.016,true)
		g.ui.notice("%02d / %02d   "%[i+1,TRAIL.size()]+stops[active].label+"     ·     F12 下一站     I 选地点",3.37)
func visit_street(g):
	var start=g.show=="home" or (g.show=="tour" and g.origin_panel=="home")
	var i=0 if start else (STREET.find(active)+1)%STREET.size()
	if go(g,STREET[i]):
		g.cam.on_foot_eyes=true
		g.cam.step(.016,true)
		var next_key=STREET[(i+1)%STREET.size()]
		g.ui.notice(stops[active].label+"    ·    F10  "+stops[next_key].short+"    /    H  跟随视角",3.16)
func visit_precinct(g):
	var from_home=g.show=="home" or (g.show=="tour" and g.origin_panel=="home")
	var i=0 if from_home else (PRECINCT.find(active)+1)%PRECINCT.size()
	if go(g,PRECINCT[i]):
		g.cam.on_foot_eyes=true
		g.cam.step(.016,true)
		var next_key=PRECINCT[(i+1)%PRECINCT.size()]
		g.ui.notice(stops[active].label+"    ·    F9  "+stops[next_key].short+"    /    I  更多地点",3.16)

var world
var stops={}
var walkway=preload("res://code/moving_walk.gd").new()
var sources=[]
var lamp_phase:=-1
var plans=preload("res://code/floor_guide.gd").new()
var lights=[]
var last=Vector3.INF
var active=""
var column:=0
var row:=0
var preview={}
var request=PhysicsShapeQueryParameters3D.new()
func setup(campus):
	world=campus;plans.setup(campus)
	var data=campus.json("interiors")
	walkway.setup(campus,data.walkways)
	for q in data.stops:stops[q.key]=q
	for line in data.lamps:sources.append([world.v(line),float(line[3]),float(line[4]),Color(line[5]),line[5]=="ffdaaa"])
	var capsule=CapsuleShape3D.new()
	capsule.height=1.494;capsule.radius=.337
	request.shape=capsule;request.collision_mask=1|2|4|1024
	for i in 10:
		var lamp=OmniLight3D.new()
		lamp.visible=false
		world.add_child(lamp)
		lamp.light_size=.49
		lamp.omni_attenuation=1.32
		lamp.shadow_enabled=false
		lamp.light_specular=0.0
		lights.append(lamp)
	for it in GROUPS:
		var p="res://art/tour_"+it[2]+".jpg"
		if ResourceLoader.exists(p):preview[it[2]]=load(p)
func illuminate(here:Vector3,force=false):
	if not force and lamp_phase==world.time_id and last.distance_squared_to(here)<1.7:return
	lamp_phase=world.time_id
	last=here
	var near=[]
	if here.x>-530. and here.x<448. and absf(here.z)<368. and here.y<33.:
		for r in sources:
			var a:Vector3=r[0]
			# Do not stack the lights of successive storeys.
			if r[4]:
				if lamp_phase==0 or a.y>here.y+5.82 or a.y<here.y-4.73 or here.distance_squared_to(a)>671.:continue
				near.append(r)
			elif a.y>=here.y-.42 and a.y<=here.y+4.23 and here.distance_squared_to(a)<228.:near.append(r)
		near.sort_custom(func(a,b):return a[0].distance_squared_to(here)<b[0].distance_squared_to(here))
	for i in lights.size():
		var lamp=lights[i]
		if i>=near.size():
			lamp.visible=false
			continue
		var r=near[i]
		lamp.position=r[0]
		lamp.omni_range=r[1]
		lamp.light_energy=r[2]*([.0,.304,.11,.81][lamp_phase] if r[4] else 1.218)
		lamp.light_color=r[3]
		lamp.visible=true
func key_at():
	return GROUPS[column][3][row]
func navigate(dx,dy):
	column=posmod(column+dx,GROUPS.size())
	row=posmod(row+dy,GROUPS[column][3].size()) if dx==0 else mini(row,GROUPS[column][3].size()-1)
func candidate(q,offset:=Vector3.ZERO):
	var eye=world.v(q.eye)
	var dir=(world.v(q.at)-eye).normalized()
	eye+=offset
	var yaw=atan2(dir.x,-dir.z)
	var pitch=clampf(asin(dir.y),-.392 if q.key=="wen_sail" else -.21,.47)
	var sizes=[0.,.417,.872,1.31,1.89,2.36]
	var state=world.get_world_3d().direct_space_state
	for radius in sizes:
		for i in (1 if radius<.01 else 12):
			var p=eye+Vector3(cos(i*TAU/12.),0.,sin(i*TAU/12.))*radius
			var h=world.cast(p-Vector3.UP*.282,p-Vector3.UP*2.89,1)
			if h.is_empty() or h.normal.y<.734 or p.y-h.position.y<1.193:continue
			var hit:Vector3=h.position+Vector3.UP*.039
			request.transform=Transform3D(Basis.IDENTITY,hit+Vector3.UP*.75)
			if not state.intersect_shape(request,1).is_empty():continue
			return [hit,yaw,pitch,radius]
	return []
func side_step(key):
	# Step away from the line shared by the street lamps and two signs.
	return walkway.uphill*2.76 if key=="k_cross" else Vector3.ZERO
func go(g,key,food_view=false)->bool:
	if not stops.has(key):return false
	var q=stops[key]
	var result=candidate(q,side_step(key) if food_view else Vector3.ZERO)
	if result.is_empty() and food_view:result=candidate(q)
	if result.is_empty():
		g.ui.notice("落脚处被挡住了，请先复原场景",2.)
		return false
	if g.show=="home" or (g.show=="tour" and g.origin_panel=="home"):
		g.arena.set_mode(g.preferred)
		g.cam.sandbox=g.preferred
	g.life.leave_world_action()
	if g.player.mode==4:g.arena.sky.cancel(g.player)
	g.present("")
	active=key
	for i in GROUPS.size():
		if key in GROUPS[i][3]:
			column=i;row=GROUPS[i][3].find(key)
	g.city_start=-1;g.coach=0.;g.photo=false;g.recovery=0.;g.jumped=false
	g.player.set_spawn(result[0],result[1],0)
	g.route.current(result[0]);g.active_slot=g.route.closest
	g.cam.align(result[1],result[2])
	if key.begins_with("rc_") or key=="row_seats":g.cam.on_foot_eyes=true
	g.cam.zoom=.84;g.cam.step(.016,true)
	illuminate(g.cam.position,true)
	g.ui.notice(q.label+"    ·    H 人眼视角    /    I 选地点",2.62)
	g.sound.play("resume",-18.)
	print("VISIT ",key,"  ",result[0]," offset ",result[3])
	return true
# The earlier road recovery treated every solid-plan shell as a trap.
# Re-test the actual floor and the full capsule before leaving a newly opened interior.
func keep_inside(g,site):
	if not site in ["FOOD_A","FOOD_B","HOUDE","DORM_RONG","DORM_REN","DORM_AI","CONN_FOOD","LIB","HUAIDE","CONN_AXIS"]:return false
	var foot:Vector3=g.player.position
	var b=world.world_info.labels[site]
	var xy=Vector2(foot.x-b.xy[0],-foot.z-b.xy[1]).rotated(-deg_to_rad(b.a))
	var ht=foot.y-b.z
	var public_floor=true
	if site=="DORM_RONG" and ht>2.55 and absf(xy.y)>10.34:
		public_floor=ht<6.29 and absf(xy.x-6.181)<2.29 and xy.y<0.
	if site in ["DORM_AI","DORM_REN"]:public_floor=ht<3.782 and xy.y< -1.18
	if public_floor:
		var h=world.cast(foot+Vector3.UP*.193,foot-Vector3.UP*.438,1)
		if h and h.normal.y>.66 and h.position.distance_to(foot)<.32:
			request.transform=Transform3D(Basis.IDENTITY,h.position+Vector3.UP*.799)
			if world.get_world_3d().direct_space_state.intersect_shape(request,1).is_empty():return true
	if not active.is_empty() and stops[active].place==site:
		if not candidate(stops[active]).is_empty():
			go(g,active)
			return true
	return false
