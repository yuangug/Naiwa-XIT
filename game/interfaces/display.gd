extends Control
# All distances and pin coordinates are in a 1600 x 900 design space.
const IV=Color("#fffbed")
const WHITE=Color("#ffffff")
const DARK=Color("#103832")
const GOLD=Color("#ffd159")
const MINT=Color("#80f1cb")
const TEAL=Color("#207968")
const SOFT=Color("#cbe4db")
const GHOST=Color(.027,.096,.087,.792)
const WINE=Color("#e36e43")
const LIGHTS=["晴 日","夕 照","多 云","夜 游"]
const UPPER=Vector2(1600,900)
const DEFINITIONS=[
	["W  A  S  D","移动或驾驶"],["鼠标","转动视角"],["滚轮 / V","漫游缩放，V 换镜头"],["Shift","奔跑或加速"],
	["空格","跳跃、手刹或上升"],["X / Ctrl / ↓","滑翔翼下降，松开悬停"],["B / L","升降推土铲或开关车灯"],["G","移到附近空车道"],
	["1 · 2 · 3 · 4 · 8","步行、跑车、推土机、滑翔翼、夜鸢"],["C / Q","选角或切到下一只"],["M / J / N","校园图、校外路网、切换路标"],["Tab","切换两种模式"],
	["5–7 / 滚轮","更换装备，左键发射或投放，右键俯视或瞄准"],["Y / R","沙盒慢动作 / 复原或回到落点"],["T / P","晴雨时段 / 拍照模式"],["Esc / F11","暂停或全屏"]]
const PILOT_GUIDE=[
	["8","空中出发，保持当前朝向"],["9 / 0","校外跑道滑跑起步或短进近练习"],["W / S","增减油门，松开保持，发动机有延迟"],["鼠标 / ↑ ↓","前推低头，后拉抬头，可用方向键微调"],
	["A / D","按住连续横滚，按住 Shift 再按可滚一圈"],["Q / E","左右方向舵，地面滑行时转向"],["G","收放起落架，落地前检查三轮锁定"],["B","依次切换起飞、着陆、收起襟翼"],
	["空格","空中减速，接地后刹车"],["Ctrl","沙盒中按住连射，弹道跟随机头方向"],["V / Alt + 鼠标","切换镜头或环看，右键按住俯视"],["5–7 / 左键","选弹，单击投一整串，R 复原"],
	["起飞","加油滑跑，出现抬轮提示后轻拉鼠标"],["失速","松杆并适当低头，补油，保持机翼水平"],["着陆","对正跑道，减小下沉率，接地后收油刹车"],["1 / 2 / 3","切回道路，练习机场默认返回校园"]]
var flight_help=false
var launcher=preload("res://interfaces/launcher.gd").new()
var life_ui=preload("res://interfaces/life_ui.gd").new()
var districttex:Texture2D
var game
var font:Font
var bold:Font
var number:Font
var maptex:Texture2D
var portraits=[]
var gradient:GradientTexture2D
var vignette:GradientTexture2D
var alert:String=""
var alert_time:=0.
var toast_icon=""
var real_clock:=0.
var dash=0.
var commands=[]
var active_hover=""
var origin=Vector2.ZERO
var scaler=1.
var general
var page=0
var tab=0
var title_focus=0
var slide=0.
var markers=[]
var last_click=0
var o_draw=0
var world
var route
var hero
var on_dark=false
var round_cache={}
var logo:Texture2D
var ui_now=0.
var ready_to_draw=false
var ss:Texture2D
var progress=0.
var show_loading=true
var progress_label="正在准备游戏"
var save_prompt=""
var force_mouse=Vector2(-800,-800)
signal command(action:String)
func makefont(names:PackedStringArray,boldf=false):
	var f=SystemFont.new()
	f.font_names=names
	f.font_weight=780 if boldf else 480
	f.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	f.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_DISABLED
	return f
func setup(g):
	launcher.setup(self,g)
	life_ui.setup(self,g)
	game=g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font=makefont(PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei","DengXian"]))
	bold=makefont(PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei","DengXian"]),true)
	number=makefont(PackedStringArray(["Bahnschrift","Segoe UI","Arial"]),true)
	gradient=GradientTexture2D.new()
	gradient.width=512;gradient.height=4
	gradient.fill_from=Vector2(0.,0.);gradient.fill_to=Vector2(1.,0.)
	gradient.gradient=Gradient.new()
	gradient.gradient.offsets=PackedFloat32Array([0.,.22,.66,1.])
	gradient.gradient.colors=PackedColorArray([Color(.018,.079,.078,.95),Color(.018,.079,.078,.81),Color(.029,.087,.078,.395),Color(.029,.087,.078,0.)])
	vignette=GradientTexture2D.new()
	vignette.width=4;vignette.height=192;vignette.fill_from=Vector2(.5,1.);vignette.fill_to=Vector2(.5,0.)
	vignette.gradient=Gradient.new()
	vignette.gradient.colors=PackedColorArray([Color(.007,.026,.026,.714),Color(.014,.054,.054,0.)])
	logo=load("res://art/crest.png")
	queue_redraw()
func connect_scene():
	world=game.campus;route=game.route;hero=game.player
	maptex=load("res://art/map.png")
	districttex=load("res://art/district.png")
	for item in hero.avatar.avatars:portraits.append(load("res://art/portrait_"+item.key+".png"))
	show_loading=false
	ready_to_draw=true

func _process(dt):
	real_clock+=dt
	ui_now+=dt
	alert_time=maxf(alert_time-dt,0.)
	if show_loading or ready_to_draw:queue_redraw()

func notice(text:String,duration=2.38,icon=""):
	alert=text;alert_time=duration;toast_icon=icon
func pos(p):return (p-origin)/scaler
func hover():
	if game.qa!="":return force_mouse
	return pos(get_local_mouse_position())
func handle_mouse(where):
	for c in commands:
		if c[0].has_point(pos(where)):
			command.emit(c[1]);return true
	return false
func _input(event):
	if not ready_to_draw or game.show=="" or show_loading:return
	if event is InputEventMouseButton and event.pressed:
		if game.updates.opened!="" and event.button_index!=MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled();return
		if event.button_index==MOUSE_BUTTON_LEFT:
			if handle_mouse(get_local_mouse_position()):get_viewport().set_input_as_handled()
		elif game.show=="map" and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			page=posmod(page+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),3)
		elif game.show=="home" and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			command.emit("next" if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else "previous")
func box(x,y,w,h,color:Color,r=13.,line:Color=Color.TRANSPARENT,border=1):
	if r<.6:
		draw_rect(Rect2(x,y,w,h),color)
		return
	var k=color.to_html()+"-"+str(r)+line.to_html()+str(border)
	var st=round_cache.get(k)
	if not st:
		st=StyleBoxFlat.new();st.bg_color=color;st.set_corner_radius_all(int(r))
		st.corner_detail=10
		if line.a>.001:st.border_color=line;st.set_border_width_all(border)
		if round_cache.size()<250:round_cache[k]=st
	draw_style_box(st,Rect2(x,y,w,h))
func text_at(s,x,y,px=20,color:Color=WHITE,style=0,align=0,shadow=false,width=-1.):
	var face:Font=[font,bold,number][style]
	var words=str(s)
	var measure=face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	var place=Vector2(round(x-measure.x*.5*align),round(y+(face.get_ascent(px)-face.get_descent(px))*.5))
	if shadow:draw_string(face,place+Vector2(1.,2.),words,HORIZONTAL_ALIGNMENT_LEFT,width,px,Color(.0,.0,.0,.48))
	draw_string(face,place,words,HORIZONTAL_ALIGNMENT_LEFT,width,px,color,TextServer.JUSTIFICATION_NONE)
func label(s,x,y,px=20,clr:Color=WHITE):text_at(s,x,y,px,clr,1,1)
func line(a,b,c,width=1.):
	draw_line(Vector2(a[0],a[1]),Vector2(b[0],b[1]),c,width,true)
func circle(x,y,r,c:Color):draw_circle(Vector2(x,y),r,c,true,-1.,true)
func arc(x,y,r,c:Color,thick=2.,p=1.,offset=-PI/2):
	draw_arc(Vector2(x,y),r,offset,offset+TAU*p,68,c,thick,true)
func hot(x,y,w,h,cmd):
	var rect=Rect2(x,y,w,h)
	commands.append([rect,cmd])
	var inside=rect.has_point(hover())
	if inside:active_hover=cmd
	return inside
func arrow(x,y,d,c,w=2.5,len=8.):
	line([x-len*.56*d,y-len],[x+len*.54*d,y],c,w)
	line([x+len*.54*d,y],[x-len*.56*d,y+len],c,w)
func key(s,x,y,width=40,clr=WHITE,shade=Color(1,1,1,.119)):
	box(x-width*.5,y-15,width,30,shade,6,Color(clr,.394))
	text_at(s,x,y,16,clr,1,1)
func small_btn(title,x,y,w,cmd,select=false):
	var over=hot(x,y,w,53,cmd)
	box(x,y,w,53,GOLD if select else (Color("#31675c") if over else Color(1,1,1,.081)),12,Color(1,1,1,.22) if not select else Color.TRANSPARENT)
	label(title,x+w*.5,y+26,18,DARK if select else IV)
func frog(x,y,r,clr):
	circle(x-r*.44,y-r*.36,r*.42,clr);circle(x+r*.44,y-r*.36,r*.42,clr)
	circle(x,y+r*.096,r*.81,clr)
	circle(x-r*.38,y-r*.329,r*.103,DARK);circle(x+r*.38,y-r*.329,r*.103,DARK)
	draw_arc(Vector2(x,y-r*.054),r*.412,.19*PI,.81*PI,20,DARK,maxf(1.8,.111*r),true)
func header():
	frog(87,66,23,GOLD)
	text_at("厦门工学院",124,65,23,IV,1)
	line([269,54],[269,77],Color(1,1,1,.45),1.5)
	text_at("XIT   /   CAMPUS      v"+str(ProjectSettings.get_setting("application/config/version")),292,66,17,SOFT,2)
func portrait(i:int,x,y,size,alpha=1.):
	draw_texture_rect(portraits[posmod(i,portraits.size())],Rect2(x-size/2,y-size/2,size,size),false,Color(1.,1.,1.,alpha))
func loading_page():
	draw_rect(Rect2(-1200,-800,4000,2500),DARK)
	draw_texture_rect(gradient,Rect2(0,0,1600,900),false)
	frog(800,331,61,GOLD)
	label("奶蛙游厦工",800,463,54,IV)
	box(549,574,502,5,Color(1.,1.,1.,.16),2)
	box(549,574,clampf(progress,.01,1.)*502,5,GOLD,2)
	text_at(progress_label,550,616,17,SOFT)
	text_at(str(roundi(progress*100))+" %",1050,616,18,SOFT,2,2)
	text_at("XIAMEN INSTITUTE OF TECHNOLOGY     /     NAIWA",800,817,15,SOFT,2,1)
func home():
	launcher.home()

func overlay(title,subtitle):
	draw_rect(Rect2(-1200,-800,4000,2700),Color(.008,.044,.046,.713))
	box(83,50,1434,801,Color(.038,.137,.13,.979),28,Color(1,1,1,.168))
	text_at(title,139,124,38,IV,1)
	text_at(subtitle,139,179,18,SOFT)
	var h=hot(1361,91,102,51,"back")
	box(1361,91,102,51,Color("#336153") if h else Color(1,1,1,.08),16)
	text_at("返回",1398,116,18,IV,1,1);text_at("×",1438,115,26,GOLD,1,1)
func collection():
	overlay("换一只奶蛙","点击角色切换，也可以按方向键预览，再按回车返回。")
	for i in 20:
		var x=139+(i%5)*271
		var y=219+floori(i/5.)*144.
		var chosen=hero.avatar.index==i
		var ishot=hot(x,y,249,129,"pick"+str(i))
		box(x,y,249,129,IV if chosen else (Color("#306155") if ishot else Color("#1b423b")),16,Color("#ffe498") if chosen else Color(1,1,1,.082),2 if chosen else 1)
		portrait(i,x+63,y+66,112)
		var a=hero.avatar.avatars[i]
		var word=a.name
		if word.begins_with("奶蛙（"):word=word.replace("（"," · ").replace("）","")
		if word.begins_with("奶蛙 · "):word=word.trim_prefix("奶蛙 · ")+"奶蛙"
		text_at("%02d"%(i+1),x+137,y+39,16,TEAL if chosen else MINT,2)
		text_at(word,x+135,y+81,18 if word.length()<6 else 16,DARK if chosen else IV,1)
		if chosen:
			circle(x+222,y+26,12,TEAL)
			line([x+216,y+26],[x+220,y+30],IV,2.)
			line([x+220,y+30],[x+228,y+22],IV,2.)
	text_at("角色模型   /   sheepbooy    ·    CC BY-NC 4.0",139,818,15,SOFT)
func options():
	if flight_help:
		overlay("夜鸢 08　/　飞行操作","8 直接进入空中，9 从 09 跑道起飞，0 进入着陆练习。碰撞建筑后会爆炸，随后自动回到空中。")
	else:
		overlay("操作与设置","U 互动　O 生活手册　X 用餐　Z 阅读　Y 问路　I 漫游　H 人眼视角　K 楼层图　F12 新景　F10 生活区　F9 图书馆　F4 食堂")
	small_btn("常用按键" if flight_help else "飞行操作",1146,90,182,"flight_help",true)
	var rows=PILOT_GUIDE if flight_help else DEFINITIONS
	for i in rows.size():
		var x=143+int(i/8)*650
		var y=237+(i%8)*52
		var row=rows[i]
		var width=167
		box(x,y-19,width,39,Color("#214d42"),8)
		text_at(row[0],x+width*.5,y,18,GOLD,1,1)
		text_at(row[1],x+196,y,19,IV)
	line([138,656],[1452,656],Color(1,1,1,.239))
	for i in 3:
		small_btn(["流畅","均衡","精细"][i],140+i*141,695,128,"quality"+str(i),world.quality==i)
	small_btn("开启声音" if game.sound.muted else "关闭声音",599,695,186,"sound")
	small_btn(("全房 · " if game.weather.room_host else "跟随 · " if game.weather.room_rev>=0 else "光影 · ")+game.weather.state_name(),806,695,217,"time")
	small_btn("跟随房主天气" if game.weather.room_rev>=0 and not game.weather.room_host else "停雨  ·  逗号键" if game.weather.enabled else "下雨  ·  逗号键",1232,769,186,"weather",game.weather.enabled)
	small_btn("全屏 / 窗口",1045,695,169,"full")
	small_btn("镜头减震" if not game.cam.reduce else "减震已开",1232,695,186,"damp",game.cam.reduce)
	text_at(["较低渲染分辨率和短距离阴影","平衡画面与性能，适合日常漫游","原生分辨率、抗锯齿、屏幕空间反射和间接光"][world.quality],142,791,18,SOFT)
func credits():
	overlay("制作信息","个人非商业体验版　 /　校园光影 3.8.3　  ·　  Windows x64")
	var data=[
		["校园场景","厦门工学院三维校园重建。依据卫星图、实拍及用户批注制作，部分高差、房间和外观为估算。"],
		["奶蛙角色","sheepbooy  /  Naiwa 3D Models　 ·　CC BY-NC 4.0"],
		["","github.com/sheepbooy/naiwa-models　 ·　角色使用轻量模型，调整比例、材质与运动姿态。"],
		["","creativecommons.org/licenses/by-nc/4.0/"],
		["纹理与渲染","Poly Haven  /  CC0　 ·　Godot Engine  /  MIT　 ·　完整授权文本随游戏附带。"],
		["模式","单人模式可离线游玩。联机房间内，所有玩家共享场景破坏和复原。"],
		["校外路网","© OpenStreetMap contributors · ODbL 1.0      www.openstreetmap.org/copyright"],
		["地形高程","Copernicus DEM GLO-30   /   标高、桥隧、车道和建筑高度为模型估算。"],
		["来源说明","此项目为个人创作，非学校官方作品。实拍资料用于复原建筑和部分牌面。"]]
	for i in data.size():
		text_at(data[i][0],144,257+66*i,19,GOLD,1)
		text_at(data[i][1],311,257+66*i,19,IV)
	small_btn("返回",1273,734,173,"back",true)
func pause_screen():
	draw_rect(Rect2(-1200,-800,4000,2700),Color(.008,.041,.039,.639))
	box(523,90,554,717,DARK,28,Color(1.,1.,1.,.157))
	var party=game.room.active
	if party:
		var client=game.room.wire
		var title_bar="公开房间    "+client.room_name if client.listed else "仅邀请房间"
		label(title_bar+"     /     "+game.room.server_name(),800,131,18,IV)
		label("房间码   "+client.code,800,181,31,MINT)
		label("同房 %d / 4 人   ·   其他玩家仍在游戏中"%(game.room.people.size()+1),800,233,19,SOFT)
	else:
		frog(800,164,38,GOLD);label("游戏已暂停",800,238,37)
	var names=["继续游戏","校园地图","切换角色","返回日常漫游" if game.arena.enabled else "进入破坏沙盒","操作与设置","返回首页","退出游戏"]
	var commands_pause=["back","map","actors","toggle","help","home","quit"]
	if party:
		names[3]="F2   复制邀请链接"
		commands_pause[3]="room_share"
		names[5]="退出房间，返回首页"
	for i in names.size():
		small_btn(names[i],588,296+i*66,424,commands_pause[i],i==0)
func to_uv(p):
	return Vector2((p.x+679.5)/1500.,(p.z+555.5)/1000.)
func pointer(center:Vector2,yaw:float,r:float,clr:Color):
	var dir=Vector2(sin(yaw),-cos(yaw))
	var right=Vector2(-dir.y,dir.x)
	draw_colored_polygon(PackedVector2Array([center+dir*r,center+right*r*.699-dir*r*.769,center-dir*r*.434,center-right*r*.699-dir*r*.769]),clr)
func campus_page():
	overlay("校园地图","点地图编号或右侧地名即可前往。滚轮翻页，按 M 收起。校外跑道为虚构练习场。")
	small_btn("校园新景",345,91,163,"scenery",true)
	small_btn("I    校内漫游",529,91,182,"tour")
	small_btn("J    校外路网",731,91,184,"city",true)
	small_btn("9    跑道起步",940,91,184,"taxi")
	small_btn("0    进近练习",1144,91,182,"approach")
	var start=Vector2(139,221)
	var scale_map=Vector2(849,566)
	draw_texture_rect(maptex,Rect2(start,scale_map),false)
	var me=start+to_uv(hero.position)*scale_map
	var dots=[]
	for i in route.spots.size():
		var pos=start+to_uv(route.scene_floor[i])*scale_map
		var pin=pos
		for attempt in range(36):
			var collision=false
			for old in dots:
				if old.distance_squared_to(pin)<34*34:collision=true;break
			if not collision:break
			pin=pos+Vector2.from_angle(attempt*2.39)*sqrt(attempt+1)*11.91
		dots.append(pin)
		if pos.distance_to(pin)>6.:
			draw_line(pos,pin,Color("#fff4d8"),1.8,true)
			draw_circle(pos,2.7,IV)
		var h=hot(pin.x-15.6,pin.y-15.6,31.2,31.2,"goto"+str(i))
		var clr=GOLD if h or i==route.goal else (MINT if route.gains.has(str(i)) else IV)
		draw_circle(pin,16.3,Color("#0a2929"),true,-1,true)
		draw_circle(pin,13.95,clr,true,-1,true)
		text_at(str(i+1),pin.x,pin.y,16,DARK,2,1)
	if Rect2(start,scale_map).has_point(me):
		pointer(me,game.cam.yaw,18.9,WHITE);pointer(me,game.cam.yaw,14.7,WINE)
	text_at("橙色箭头是你的位置　 ·　绿色为已打卡地点　 ·　黄色为当前目标",140,812,16,SOFT)
	for j in range(10):
		var i=page*10+j
		if i>=route.spots.size():break
		var y=221+51*j
		var h=hot(1023,y,429,46,"goto"+str(i))
		var cut=route.spots[i]
		var done=route.gains.has(str(i))
		box(1023,y,429,46,TEAL if h else Color(1,1,1,.07),8)
		text_at("%02d"%(i+1),1044,y+23,17,GOLD if route.goal==i else SOFT,2)
		text_at(cut.title,1090,y+23,19,IV,1)
		text_at("已打卡" if done else cut.area,1397,y+23,15,MINT if done else SOFT,0,2)
		arrow(1428,y+23,1,IV,2.,6.)
	small_btn("上一页",1023,747,138,"pageL")
	small_btn("下一页",1314,747,138,"pageR")
	text_at("%d   /   3"%(page+1),1237,774,20,IV,2,1)

func mini_map():
	if hero.mode==0 and not game.arena.enabled and game.tour.plans.display(self,hero,game.cam):return
	var center=Vector2(156,740)
	var uv=to_uv(hero.position)
	var citymap=not world.city.inside(hero.position) and not route.on_gate_apron(hero.position)
	if not citymap:
		for gate in world.city.gates:
			if Vector2(hero.position.x-gate.center[0],hero.position.z-gate.center[1]).length()<78.:citymap=true;break
	var r=104.
	var rad=lerpf(87.,158.,clampf(absf(hero.speed)/39.,0.,1.))
	if citymap:rad=lerpf(113.,201.,clampf(absf(hero.speed)/39.,0.,1.))
	var points=PackedVector2Array()
	var uvs=PackedVector2Array()
	for i in 64:
		var vector=Vector2.from_angle(i*TAU/64.)
		points.append(center+vector*r)
		var co=Vector2(hero.position.x,hero.position.z)/Vector2(4600.,4000.)+Vector2(.5,.5)+vector*rad/Vector2(4600.,4000.)
		uvs.append(co.clamp(Vector2.ZERO,Vector2.ONE) if citymap else uv+vector*rad/Vector2(1500.,1000.))
	circle(center.x,center.y,r+9,GHOST)
	draw_polygon(points,PackedColorArray([WHITE]),uvs,districttex if citymap else maptex)
	arc(center.x,center.y,r+1.92,Color("#d8eadb"),2.)
	circle(center.x,center.y-r-1,15,DARK)
	text_at("N",center.x,center.y-r-1,16,IV,2,1)
	if route.goal>=0 and not game.arena.enabled:
		var v=(to_uv(route.scene_floor[route.goal])-uv)*Vector2(1500.,1000.)*r/rad
		var mark=center+v.limit_length(r-11)
		circle(mark.x,mark.y,10.,DARK);circle(mark.x,mark.y,6.41,GOLD)
	if game.arena.enabled:
		for box_piece in game.arena.crates:
			if not box_piece.visible:continue
			var rel=(to_uv(box_piece.position)-uv)*Vector2(1500.,1000.)*r/rad
			if rel.length()<r-8:
				var pt=center+rel
				circle(pt.x,pt.y,4.7,WINE)
	var yaw=game.cam.yaw
	var ring=PackedVector2Array([center])
	for i in 10:ring.append(center+Vector2(sin(yaw-.465+.93*i/9),-cos(yaw-.465+.93*i/9))*52.)
	draw_colored_polygon(ring,Color(1.,1.,1.,.282))
	pointer(center,hero.heading,18.6,DARK)
	pointer(center,hero.heading,15.4,WHITE)
	pointer(center,hero.heading,12.6,WINE)
	key("J" if citymap else "M",234,829,41,IV,DARK)
	if citymap:
		text_at("© OpenStreetMap contributors",49,868,12,IV,0,0,true)
		for k in 4:
			var gate=world.city.gates[k]
			var rel=Vector2(gate.center[0]-hero.position.x,gate.center[1]-hero.position.z)*r/rad
			if rel.length()<r-9. and rel.length()>24.:
				circle(center.x+rel.x,center.y+rel.y,11.,GOLD)
				text_at(str(k+1),center.x+rel.x,center.y+rel.y,15,DARK,2,1)
func game_ui():
	if game.photo:return
	var playing=game.arena.enabled
	if hero.mode==4:flight_map()
	else:mini_map()
	box(43,37,348,91,GHOST,15,Color(1,1,1,.14))
	circle(91,82,32,Color("#fff4d5"));portrait(hero.avatar.index,91,82,57)
	var location=route.near_name
	if route.on_gate_apron(hero.position):location=route.spots[route.GATE].title
	elif not world.city.inside(hero.position):location=world.city.street.left(10) if world.city.street!="" else "集美  ·  校外"
	if hero.mode==4:
		if hero.wing.Field.on_strip(hero.position):location="校外跑道   09 / 27"
		elif hero.grounded and hero.wing.Field.on_apron(hero.position):location="校外停机区"
		elif absf(hero.position.z-2720.)<110. and absf(hero.position.x-55.)<1250.:location="跑道进近区"
		elif not Rect2(0.,0.,1.,1.).has_point(to_uv(hero.position)):location="校外空域"
	text_at(location,139,68,24,IV,1)
	if playing:
		text_at("沙盒   /   "+str(game.arena.atlas.broken+game.arena.broken_crates)+" 块  ·  "+str(game.campus.fallen_trees.size())+" 株",139,103,16,GOLD,1)
	else:
		text_at("日常漫游   /   "+str(route.gains.size())+" 枚印章，共 "+str(route.total)+" 枚",139,103,16,MINT,1)
	if hero.mode==4:
		wing_display(playing)
	elif playing:
		var c=GOLD if game.arena.pulse_time>.01 else IV
		var kit=game.arena
		var ready=clampf(1.-kit.pulse_time/kit.LOCKS[kit.weapon],0.,1.)
		circle(800,450,2.3,c)
		for d in [-1.,1.]:
			draw_line(Vector2(800.+d*7.,450.),Vector2(800.+d*16.,450.),c,2.,true)
			draw_line(Vector2(800.,450.+d*7.),Vector2(800.,450.+d*16.),c,2.,true)
		if kit.pulse_time>0.:arc(800,450,22,GOLD,2.,1.-ready)
		box(43,142,348,117,GHOST,13,Color(1,1,1,.118))
		var col=[GOLD,MINT,Color("#edb9ff")][kit.weapon]
		for k in 3:
			var current=kit.weapon==k
			key(str(k+5),78+k*41,177,34,DARK if current else IV,col if current else Color(1,1,1,.068))
		text_at(kit.NAMES[kit.weapon],192,177,18,col,1)
		box(294,161,82,31,Color("#ffd363") if game.slow_motion else Color(1.,1.,1.,.105),7)
		text_at("Y  0.35×" if game.slow_motion else "Y  慢动作",335,177,14,DARK if game.slow_motion else IV,1,1)
		box(62,202,310,4,Color(1.,1.,1.,.19),2)
		box(62,202,maxf(1.,310.*ready),4,col,2)
		var fast_tree=hero.mode==1 and absf(hero.speed)*3.6>=game.arena.green.TREE_KMH
		var hint="按住左键连发   ·   右键瞄准   ·   R 复原"
		if hero.mode==2:hint="W 推墙推树   ·   B 升降铲斗   ·   R 复原"
		if hero.mode==1:
			hint=("可撞断树干" if fast_tree else "撞树需 30 km/h")+"   ·   左键发射   ·   R 复原"
		text_at(hint,63,231,15,MINT if fast_tree else SOFT)
	elif route.goal>=0:
		var d=route.scene_floor[route.goal]-hero.position
		var entry=route.spots[route.goal]
		box(49,143,327,45,GHOST,10)
		var yaw=atan2(d.x,-d.z)-game.cam.yaw
		pointer(Vector2(76,165),yaw,10.4,GOLD)
		text_at(entry.title,99,165,17,IV,1)
		text_at(str(roundi(d.length()))+" m",355,165,18,GOLD,2,2)
		var pin=route.scene_floor[route.goal]+Vector3.UP*2.73
		if d.length()>8 and d.length()<103. and not game.cam.is_position_behind(pin):
			var v=game.cam.unproject_position(pin)
			v=(v-origin)/scaler
			if v.y>128 and v.y<700 and v.x>244 and v.x<1370:
				var a=Vector2(v.x,v.y+sin(real_clock*3.)*3.)
				draw_line(a,a+Vector2.DOWN*32,Color("#fff9cd"),1.4,true)
				circle(a.x,a.y,17.,GHOST);circle(a.x,a.y,10.4,GOLD)
				frog(a.x,a.y,7.,GOLD)
	for i in 3:
		var x=1169+i*133
		box(x,42,123,46,GHOST,10)
		key(["C","T","Esc"][i],x+31,65,44)
		text_at(["选角","天气","暂停"][i],x+64,65,17,IV,1)
	# A common right-hand gauge is shared by all vehicles.
	var mode=hero.mode
	if mode>0 and mode<4:
		box(1275,621,276,134,GHOST,18,Color(1.,1.,1.,.16))
		text_at("%03d"%floori(absf(hero.speed)*3.6),1298,672,64,IV,2,0)
		text_at("km/h",1423,687,19,SOFT,2)
		var gear=("R" if hero.speed<-.4 else "D" if hero.speed>.4 else "N") if mode<3 else ("↓" if hero.ascent<-.33 else "↑" if hero.ascent>.33 else "—")
		text_at(gear,1513,670,25,GOLD,1,1)
		box(1302,718,222,7,Color(1,1,1,.22),3)
		box(1302,718,clampf(hero.boost*2.22,1.,222.),7,GOLD if hero.boosting else MINT,3)
		text_at("加速",1301,739,12,SOFT,1)
		text_at(("贴地   ·   空格上升" if hero.air_height<.14 else (("下降   " if hero.ascent<-.33 else "上升   " if hero.ascent>.33 else "X 下降   ")+"离地 %.1f m"%hero.air_height)) if mode>=3 else ("B 升降铲  ·  G 脱困" if mode==2 else "空格 手刹  ·  G 脱困"),1524,740,13,IV,0,2)
	var labels=["步行","跑车","推土机","滑翔","夜鸢"]
	box(1006,779,545,75,GHOST,15,Color(1,1,1,.146))
	for i in labels.size():
		var x=1016+i*105
		if i==mode:box(x,789,103,55,GOLD,9)
		var clr=DARK if i==mode else IV
		key(str(8 if i==4 else i+1),x+23,817,30,clr,Color(.04,.18,.14,.065) if i==mode else Color(1,1,1,.071))
		text_at(labels[i],x+44,817,16,clr,1)
	if (game.coach>0. or mode>=3 or (mode==2 and playing) or hero.assistance>0.) and not hero.wing.air_restart and not game.life.track.active:
		var t=["W A S D  移动    ·    Shift  跑步    ·    空格  跳跃    ·    O  生活手册" if not playing else "W A S D  移动    ·    Shift  跑步    ·    空格  跳跃    ·    Q  换角色","W S  油门 / 倒车    ·    A D  转向    ·    Shift  加速","B  升降铲斗    ·    A D  原地转向    ·    Shift  加速","空格  上升    ·    X / Ctrl  下降    ·    松开悬停    ·    Shift  加速","W S 油门   ·   A D 滚转   ·   Q E 方向舵   ·   鼠标前推低头，后拉抬头"][mode]
		if mode==4 and hero.grounded:t="W S  油门   ·   Q E  滑行转向   ·   鼠标后拉抬轮   ·   空格  刹车"
		if mode==4 and game.cam.wing_under:t="右键松开返回   ·   左键连投   ·   5–7 换弹   ·   R 复原" if playing else "右键松开返回   ·   Tab 切换沙盒   ·   V 换镜头"
		if mode==2 and playing:t="W  向前推墙    ·    A D  原地转向    ·    B  升降铲斗    ·    G  脱困"
		if hero.assistance>0.:t="正在倒车脱离    ·    按 G 可回到附近车道"
		box(370,799,604,50,GHOST,25)
		text_at(t,672,824,17,IV,1,1)
	if not playing and mode==0:life_ui.overlay()
	if game.metrics:
		text_at(str(Engine.get_frames_per_second())+" FPS",1543,121,17,IV,2,2,true)
func _draw():
	scaler=minf(size.x/1600.,size.y/900.)
	if scaler<=.01:return
	origin=(size-UPPER*scaler)*.5
	draw_set_transform(origin,0.,Vector2.ONE*scaler)
	commands=[];active_hover=""
	if show_loading:loading_page();return
	if game.battle.in_mode:game.battle.draw(self);return
	match game.show:
		"home":home()
		"actors":collection()
		"help":options()
		"about":credits()
		"map":campus_page()
		"city":city_page()
		"tour":walk_page()
		"pause":pause_screen()
		"life":life_ui.panel()
		"rooms":room_lobby()
		_:
			if game.room.active and not game.photo:game.room.labels(self)
			game_ui()
			if game.room.active and not game.photo:room_badge()
	if alert_time>0. and not game.photo and game.show=="":
		var w=clampf(bold.get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+83.,227.,1066.)
		box(800.-w*.5,94,w,55,GHOST,29,Color(1,1,1,.124))
		text_at(alert,800.,121,19,IV,1,1)
	if game.show=="home":launcher.draw_modal()
	if game.show!="":
		var point=not active_hover.is_empty()
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if point else Input.CURSOR_ARROW)

func wing_display(playing:bool):
	var sky=game.arena.sky
	var q=hero.wing
	if q.air_restart:
		var remaining=clampf(q.crash_left/q.IMPACT_TIME,0.,1.)
		box(592,702,416,93,Color(.049,.071,.082,.912),16,Color(1.,.733,.388,.67))
		text_at("夜鸢  /  机体撞毁",617,732,21,GOLD,1)
		text_at("%.1f s"%q.crash_left,981,732,21,IV,2,2)
		text_at("即将回到空中",617,763,16,IV,1)
		box(744,761,236,5,Color(1.,1.,1.,.22),2)
		box(744,761,maxf(1.,236.*(1.-remaining)),5,GOLD,2)
		return
	var under=game.cam.wing_under
	var slot=sky.pattern if sky.remaining>0 else game.arena.weapon
	var gun=game.arena.wing_gun
	var col=Color(sky.TONES[slot]) if playing else Color("#85eaff")
	var ready=1. if sky.cooldown<.01 else clampf(1.-sky.charge/sky.cooldown,0.,1.)
	var glass=Color(.019,.067,.101,.852)
	var pale=Color("#dffaff")
	box(43,142,348,182 if playing else 104,glass,14,Color(.41,.92,1.,.29))
	var mark=PackedVector2Array([Vector2(62,167),Vector2(89,153),Vector2(116,167),Vector2(102,165),Vector2(107,171),Vector2(93,167),Vector2(89,176),Vector2(85,167),Vector2(71,171),Vector2(76,165)])
	draw_colored_polygon(mark,col)
	text_at("夜鸢",128,168,20,pale,1)
	text_at("N Y  •  0 8",191,168,13,col,2)
	var note="跟随镜头" if game.cam.observing_drop else "机腹俯视" if under else "机首视角" if game.cam.alternate==2 else "广角跟随" if game.cam.alternate==1 else "追随视角"
	text_at(note,372,168,15,SOFT,1,2)
	line([63,190],[371,190],Color(.61,.83,1.,.264))
	if playing:
		for k in 3:
			key(str(5+k),79+40*k,218,32,DARK if slot==k else IV,col if slot==k else Color(1.,1.,1.,.104))
		var count=sky.COUNTS[slot]
		text_at(sky.NAMES[slot]+"  × "+str(count),189,218,17,col,1)
		var status=("%d / %d"%[sky.released,count]) if sky.remaining>0 else "%.1f s"%sky.charge if sky.charge>.0 else "就绪"
		var free=sky.can_release(hero)
		if not free:status="锁定"
		text_at(status,369,218,16,IV if free else SOFT,1,2)
		var gap=4.
		var step=(308.+gap)/count
		for i in count:
			var left=63.+step*i
			box(left,242,step-gap,5,Color(1.,1.,1.,.171),2)
			var filled=float(i>=sky.released) if sky.remaining>0 else clampf(ready*count-i,0.,1.)
			if filled>.01 and free:box(left,242,(step-gap)*filled,5,col,2)
		var gun_col=Color("#76ebff") if gun.firing else pale if free else SOFT
		key("Ctrl",87,271,48,DARK if gun.firing else gun_col,gun_col if gun.firing else Color(1.,1.,1.,.103))
		text_at("机枪连射中" if gun.firing else "前射机枪",121,271,16,gun_col,1)
		var other="Y  慢动作" if not game.slow_motion else "Y   0.35×"
		if sky.remaining>0 and slot!=game.arena.weapon:other="下一串  "+sky.NAMES[game.arena.weapon]
		text_at(other,370,271,15,GOLD if game.slow_motion else SOFT,1,2)
		text_at("左键连投    ·    右键俯视    ·    R 复原",63,304,15,SOFT)
	else:
		text_at("按住右键俯视   ·   Tab 切至破坏沙盒",63,218,15,SOFT)
	if under:
		# Reticle is attached to the virtual floor camera, with no target selection.
		var a=Vector2(800,450)
		for i in 4:
			var angle=i*PI*.5
			draw_arc(a,42.,angle+.211,angle+1.36,29,Color(0.,.079,.131,.671),4.,true)
			draw_arc(a,42.,angle+.211,angle+1.36,29,col,1.58,true)
			var r=Vector2.from_angle(angle)
			draw_line(a+r*15.,a+r*34.,DARK,3.,true)
			draw_line(a+r*15.,a+r*34.,pale,1.51,true)
		circle(800,450,4.,DARK)
		circle(800,450,2.31,col)
		for x in [-1.,1.]:
			for y in [-1.,1.]:
				var c=a+Vector2(x*264.,y*163.)
				var p=c-Vector2(x*28.,0.)
				var t=c-Vector2(.0,y*28.)
				draw_polyline(PackedVector2Array([p,c,t]),Color(.038,.094,.142,.69),4.,true)
				draw_polyline(PackedVector2Array([p,c,t]),pale,1.585,true)
		if playing and ready<.999:arc(800,450,52.,col,3.,ready)
		if sky.flash_age<.452 and playing:
			arc(800,450,56.+sky.flash_age*96.,Color(sky.active_color,1.-sky.flash_age/.46),2.11)
	if playing and not under and sky.can_release(hero):gun_sight(gun)
	compass_strip(col,pale,glass)
	flying_gauges(col,pale,glass)
	if q.crash_left>0.:
		box(559,362,482,129,Color(.102,.035,.035,.916),16,Color(1.,.722,.366,.68))
		text_at(q.crash_reason,800,405,27,GOLD,1,1)
		text_at(["即将回到空中","即将回到跑道起点","即将重新开始进近"][q.crash_entry],800,450,18,IV,0,1)
		return
	var caption=""
	var urgent=false
	if q.stalled:
		caption="失速　·　松杆低头，回平并补油";urgent=true
	elif q.near_limit or hero.position.y>q.MAX_LEVEL-93.:
		caption="接近空域边界，调头返航" if q.near_limit else "接近高度上限，放低机头";urgent=true
	elif hero.grounded:
		if q.warning_left>0. and q.warning!="离地":caption=q.warning
		elif hero.brake>.36:caption="轮刹"
		elif q.Field.on_apron(hero.position):caption="慢速滑行　·　沿黄线返回跑道"
		elif q.rotation_ok:caption="可抬轮　·　轻拉鼠标"
		elif hero.speed<.7:caption="W 增加油门　·　滑跑至约 120 km/h"
		else:caption="滑跑　·　保持跑道中线"
	elif hero.air_height<16. and hero.ascent<-.51 and q.gear<.985:
		caption="低空　·　起落架未放下";urgent=true
	elif absf(q.alpha)>.241:
		caption="迎角过大　·　减小拉杆";urgent=true
	elif q.warning_left>0.:
		caption=q.warning+"　·　G 收起落架，B 切换襟翼"
	elif hero.air_height<16. and hero.ascent< -4.:
		caption="下沉过快　·　轻拉鼠标";urgent=true
	elif hero.brake>.31:caption="减速板打开"
	elif q.roll_feedback>.0:
		caption=("向左" if q.roll_side<0. else "向右")+"横滚  360°     ×  "+str(q.roll_count)
	elif q.roll_auto or (q.roll_hold>1. and absf(q.roll_rate)>1.61):
		caption=("向左" if q.roll_rate<0. else "向右")+"横滚    %03d° / 360°"%floori(absf(rad_to_deg(q.roll_delta)))
	if not caption.is_empty():
		var w=bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+57.
		box(800.-w*.5,709,w,42,Color(.37,.074,.037,.933) if urgent else glass,21,Color(GOLD,.6) if urgent else Color(col,.312))
		text_at(caption,800,730,17,GOLD if urgent else pale,1,1)
	if not under:
		box(43,337 if playing else 258,348,44,glass,11)
		text_at("9  跑道起步     0  进近练习     F1  飞行操作" if hero.grounded else "按住 A / D 横滚  ·  Shift + A / D 单圈  ·  F1",217,359 if playing else 280,15,pale,1,1)
		if game.cam.alternate==2:attitude_ladder(pale)

func flight_map():
	var q=hero.wing
	var corner=Vector2(45.,602.)
	var bottom=Vector2(342.,852.)
	var center=(corner+bottom)*.5
	var glass=Color(.023,.072,.105,.901)
	var cyan=Color("#89f2ff")
	var minimum=Vector2(-2300.,-2000.)
	var maximum=Vector2(2300.,2976.)
	var pos2=Vector2(hero.position.x,hero.position.z)
	minimum=minimum.min(pos2-Vector2.ONE*207.)
	maximum=maximum.max(pos2+Vector2.ONE*207.)
	var span=maximum-minimum
	var pixels=minf(268./span.x,212./span.y)
	var point=center-(minimum+maximum)*.5*pixels
	box(43,598,301,257,glass,17,Color(cyan,.38))
	for x in range(1,7):
		line([44.+x*42.7,604],[44.+x*42.7,848],Color(cyan,.09))
	for y in range(1,6):line([48,598.+y*42.7],[339,598.+y*42.7],Color(cyan,.09))
	var half=Vector2(2300.,2000.)
	var map_start=point-half*pixels
	draw_texture_rect(districttex,Rect2(map_start,half*pixels*2.),false,Color(.827,.946,.982,.947))
	var strip=point+Vector2(q.Field.CENTER.x,q.Field.CENTER.z)*pixels
	line(strip+Vector2.LEFT*q.Field.HALF*pixels,strip+Vector2.RIGHT*q.Field.HALF*pixels,Color(.012,.029,.042),11.)
	line(strip+Vector2.LEFT*q.Field.HALF*pixels,strip+Vector2.RIGHT*q.Field.HALF*pixels,GOLD,5.)
	line(strip+Vector2(-510.,66.)*pixels,strip+Vector2(510.,66.)*pixels,cyan,1.25)
	for exit_x in q.Field.EXITS:
		line(strip+Vector2(exit_x,17.)*pixels,strip+Vector2(exit_x,66.)*pixels,cyan,1.18)
	for side in [-1.,1.]:
		var m=strip+Vector2.RIGHT*(q.Field.HALF*pixels+20.)*side
		text_at("09" if side<0. else "27",m.x,m.y,15,GOLD,2,1)
		line(m+Vector2(-side*17.,-7.),m+Vector2(-side*17.,7.),IV,1.94)
	circle(68,621,13.,DARK);text_at("N",68,621,15,IV,2,1)
	key("M",318,827,34,IV,DARK)
	var me=point+pos2*pixels
	draw_circle(me,18.,Color(.0,.081,.131,.581))
	pointer(me,hero.heading,16.7,WHITE);pointer(me,hero.heading,13.2,WINE)
	var dist=pos2.distance_to(Vector2(q.Field.CENTER.x,q.Field.CENTER.z))
	var message="校外跑道　·　%04d m"%roundi(dist) if not hero.grounded else "滑跑距离　 %.0f m"%q.ground_roll
	box(44,546,299,42,glass,10,Color(cyan,.15))
	text_at(message,192,567,16,cyan,1,1)

func compass_strip(col,pale,glass):
	var degrees=fposmod(rad_to_deg(hero.heading),360.)
	box(556,32,488,48,glass,12,Color(col,.247))
	var nearest=roundi(degrees/5.)
	for step in range(nearest-9,nearest+10):
		var bearing=posmod(step*5,360)
		var x=800.+(step*5.-degrees)*4.965
		if absf(x-800.)<42.:continue
		var major=bearing%15==0
		line([x,68 if major else 62],[x,74],pale if major else Color(pale,.47),1.49)
		if major:
			var s=["N","E","S","W"][int(bearing/90)] if bearing%90==0 else "%03d"%bearing
			text_at(s,x,50,15,col if bearing%90==0 else pale,2,1)
	box(759,29,82,53,Color("#124455"),8,col,2)
	text_at("%03d°"%posmod(roundi(degrees),360),800,55,23,pale,2,1)

func flying_gauges(col,pale,glass):
	var q=hero.wing
	var lock=q.gear>.986 and q.gear_down
	var phase="着陆滑跑" if hero.grounded and q.ground_roll>1. and q.launch_mode==2 else "地面滑行" if hero.grounded else "失速" if q.stalled else "爬升" if hero.ascent>1. else "下降" if hero.ascent< -1. else "平飞"
	if not hero.grounded and not q.stalled:
		if absf(q.bank)>2.44:phase="倒飞"
		elif q.roll_auto or absf(q.roll_rate)>1.61:phase="横滚"
	var bank=roundi(rad_to_deg(q.bank))
	box(1242,498,309,259,glass,16,Color(col,.373))
	text_at("空速",1263,523,14,SOFT,1)
	text_at(phase,1351,523,14,GOLD if q.stalled else col,1)
	text_at("%03d"%roundi(hero.speed*3.6),1260,568,57,pale,2)
	text_at("km/h",1362,582,16,SOFT,2)
	var middle=Vector2(1471,553)
	var b=-q.bank
	var lift=clampf(q.tilt*58.,-19.,19.)
	var aft=Vector2.from_angle(b)
	var up=Vector2(-aft.y,aft.x)
	var y=middle+up*lift
	var radius=sqrt(34.*34.-lift*lift)
	circle(middle.x,middle.y,37.,Color(.176,.435,.562,.92))
	var ground=PackedVector2Array([y+aft*radius])
	var dip=asin(lift/34.)
	for i in range(1,21):ground.append(middle+Vector2.from_angle(b+dip+(PI-2.*dip)*i/20.)*34.)
	draw_colored_polygon(ground,Color("#715444"))
	line(y-aft*radius,y+aft*radius,pale,1.71)
	for dir in [-1.,1.]:
		line(middle+Vector2(7.*dir,0.),middle+Vector2(22.*dir,0.),GOLD,2.71)
		line(middle+Vector2(7.*dir,.0),middle+Vector2(7.*dir,4.),GOLD,1.9)
	circle(middle.x,middle.y,2.4,GOLD);arc(middle.x,middle.y,36.,Color(col,.669),1.9)
	text_at("%+d°"%bank,1471,604,14,pale,2,1)
	line([1261,618],[1531,618],Color(pale,.198))
	text_at("离地",1262,642,14,SOFT,1)
	text_at("%.1f m"%hero.air_height,1310,642,17,pale,2)
	text_at("升降",1401,642,14,SOFT,1)
	text_at("%+.1f m/s"%hero.ascent,1531,642,17,GOLD if hero.ascent< -4. else pale,2,2)
	text_at("油门",1262,677,14,SOFT,1)
	box(1310,673,156,8,Color(1.,1.,1.,.194),4)
	box(1310,673,maxf(1.,q.throttle*156.),8,col,4)
	circle(1310+q.spool*156.,677,4.1,pale)
	text_at("%d%%"%roundi(q.throttle*100),1531,676,17,pale,2,2)
	line([1261,696],[1531,696],Color(pale,.198))
	var gear_text="放下" if lock else "收起" if q.gear<.014 and not q.gear_down else "动作中"
	key("G",1276,726,29)
	text_at("轮 "+gear_text,1299,726,15,MINT if lock else GOLD if gear_text=="动作中" else pale,1)
	key("B",1414,726,29)
	text_at("襟翼 "+["收","1","2"][q.flap_level],1438,726,15,pale,1)
	for i in 2:
		box(1509+i*13,718,9,16,col if q.flap_value>i+.83 else Color(pale,.227),3)

func attitude_ladder(tone:Color):
	var q=hero.wing
	var mid=Vector2(800,450)
	var axis=Vector2.from_angle(-q.bank)
	var norm=Vector2(-axis.y,axis.x)
	for i in range(-15,16):
		var delta=(rad_to_deg(q.tilt)-i*5.)*9.51
		if absf(delta)>145.:continue
		var point=mid+norm*delta
		for side in [-1.,1.]:
			var d=side*axis
			var edge=point+d*(128. if i==0 else 89.)
			line(point+d*39.,edge,Color(.026,.079,.098,.69),3.7)
			line(point+d*39.,edge,tone,1.28)
			if i%2==0:text_at("%+d"%(i*5),edge.x+d.x*21.,edge.y+d.y*21.,14,tone,2,1,true)
	for k in [-1.,1.]:
		line(mid+Vector2(k*11.,0.),mid+Vector2(k*33.,0.),GOLD,2.72)
	circle(800,450,3.,GOLD)

func city_page():
	overlay("集美  /  校外路网","按 J 收起，按 M 看校园。点地图上的校门从校内开出，也可以选返校方向。")
	small_btn("M    校园地图",1133,91,187,"map")
	var tl=Vector2(139.,210.)
	var extent=Vector2(667.,580.)
	draw_texture_rect(districttex,Rect2(tl,extent),false)
	draw_rect(Rect2(tl,extent),Color(IV,.24),false,1.8)
	var offsets=[Vector2(42.,40.),Vector2(57.,-4.),Vector2(17.,-46.),Vector2(-60.,-14.)]
	for n in [["沈海高速",-1604.,-614.],["集美北大道",492.,1277.],["沙厦高速",1361.,1438.],["海翔大道",-113.,-513.],["杏林湾路",1476.,-909.],["孙坂南路",1336.,273.],["集美大道",174.,-903.],["西亭隧道",-1430.,-1300.]]:
		var pt=tl+(Vector2(n[1],-n[2])/Vector2(4600.,4000.)+Vector2(.5,.5))*extent
		text_at(n[0],pt.x,pt.y,15,IV,1,1,true)
	for i in 4:
		var gate=world.city.gates[i]
		var p=tl+(Vector2(gate.center[0],gate.center[1])/Vector2(4600.,4000.)+Vector2(.5,.5))*extent
		var pill=p+offsets[i]
		var h=hot(pill.x-34,pill.y-15,68,30,"road_"+str(i))
		line(p,pill,GOLD,1.9)
		circle(p.x,p.y,5.3,GOLD)
		box(pill.x-33,pill.y-14,66,28,GOLD if h else DARK,8,GOLD,1.2)
		text_at(gate.name,pill.x,pill.y,15,DARK if h else IV,1,1)
	var current=tl+(Vector2(hero.position.x,hero.position.z)/Vector2(4600.,4000.)+Vector2(.5,.5))*extent
	if Rect2(tl,extent).has_point(current) and game.origin_panel!="home":
		pointer(current,hero.heading,13.2,WHITE);pointer(current,hero.heading,9.6,WINE)
	box(151,220,50,43,GHOST,10);text_at("N ↑",176,242,17,IV,1,1)
	box(645,743,149,35,GHOST,8);text_at("500 m",680,761,13,IV,2,1)
	line([709,761],[781.5,761],IV,2.6)
	text_at("© OpenStreetMap contributors   ·   ODbL 1.0    /    游戏示意，非导航地图",139,814,15,SOFT)
	text_at("驾驶起点",856,247,29,IV,1)
	text_at("跑车  /  4.6 × 4.0 km",1450,247,18,MINT,1,2)
	for i in 4:
		var gate=world.city.gates[i]
		var y=293.+i*95.
		box(853,y,599,83,Color(1.,1.,1.,.055),12)
		key("F"+str(i+5),898,y+41,51,MINT)
		text_at(gate.name,948,y+29,21,IV,1)
		text_at(gate.road,948,y+57,16,SOFT)
		for k in 2:
			var x=1181.+126.*k
			var h=hot(x,y+15.,113,53,"road_"+str(i+4*k))
			box(x,y+15,113,53,GOLD if h else TEAL if k==0 else Color(1,1,1,.095),10)
			text_at("出校" if k==0 else "返校",x+56,y+41,19,DARK if h else IV,1,1)
	text_at("W 加速    S 刹车或倒车    A / D 转向    G 回到附近车道",855,710,18,IV,1)
	text_at("四号门走闸机旁的窄坡。进出门请减速。",855,754,18,SOFT)
	text_at("道路尽头是模型边界，可用 F5 – F8 返回校门。",855,796,17,SOFT)

func gun_sight(gun):
	var cam=game.cam
	var muzzle=hero.global_position+hero.global_basis*Vector3(0.,gun.PORT_Y,-103.)
	if cam.is_position_behind(muzzle):return
	var p=pos(cam.unproject_position(muzzle))
	if not Rect2(34.,92.,1532.,674.).has_point(p):return
	var ink=Color(.011,.062,.106,.864)
	var tint=Color("#79f9ff") if gun.firing else Color("#ffe6a6")
	var radius=15.8+maxf(0.,1.-gun.shot_age/.087)*3.
	for i in 4:
		var a=i*PI*.5
		draw_arc(p,radius,a+.255,a+1.316,19,ink,3.7,true)
		draw_arc(p,radius,a+.255,a+1.316,19,tint,1.68,true)
		var d=Vector2.from_angle(a)
		draw_line(p+d*(radius-4.),p+d*(radius+5.),ink,3.9,true)
		draw_line(p+d*(radius-4.),p+d*(radius+5.),tint,1.76,true)
	circle(p.x,p.y,3.1,ink)
	circle(p.x,p.y,1.72,tint)
	if gun.hit_age<.159:
		for i in 4:
			var d=Vector2.from_angle((float(i)+.5)*PI*.5)
			draw_line(p+d*6.,p+d*11.,IV,2.03,true)

func walk_page():
	var tour=game.tour
	var latest=tour.column>=13
	var gardens=tour.column>=8
	var more=tour.column>=5 and not gardens
	overlay("校内漫游    "+("04 / 04" if latest else ("03 / 04" if gardens else ("02 / 04" if more else "01 / 04"))),"方向键选择，回车出发。点击地点也可以直达。    Tab 翻页    /    I 返回    /    F12 下一站    /    Shift + F12 上一站")
	if not latest:small_btn("校园新景",843,90,180,"scenery",true)
	small_btn("Tab    学生街与食堂" if latest else "Tab    校园新景" if gardens else ("Tab    街巷与园林" if more else "Tab    图书馆与怀德"),1046,90,277,"tourpage")
	var sx=133.
	var first=13 if latest else 8 if gardens else (5 if more else 0)
	var wide=430. if more else 252.
	var grow=wide-252.
	for j in range(first,tour.GROUPS.size() if latest else (13 if gardens else (8 if more else 5))):
		var item=tour.GROUPS[j]
		var x=sx+(j-first)*(wide+18.)
		var sel=j==tour.column
		box(x,229,wide,493,Color("#17463e") if sel else Color("#153b36"),17,Color("#467468") if sel else Color(1.,1.,1.,.119))
		var main=hot(x+7,235,wide-14.,186,"visit_"+item[3][0])
		if tour.preview.has(item[2]):
			var tex=tour.preview[item[2]]
			var src=Vector2(tex.get_size())
			var high=minf(src.y,src.x*135./(wide-18.))
			draw_texture_rect_region(tex,Rect2(x+9,238,wide-18.,135),Rect2(0,(src.y-high)*.5,src.x,high),Color.WHITE if sel or main else Color(.859,.929,.91,1.))
		else:
			box(x+9,238,wide-18.,135,Color("#28544b"),7)
			text_at("%02d"%(j+1),x+28,304,48,SOFT,2)
		box(x+17,248,44,27,DARK,7)
		text_at("%02d"%(j+1),x+39,261,16,MINT,2,1)
		text_at(item[0],x+20,410,24,GOLD if main else IV,1)
		text_at(item[1],x+230+grow,411,15,SOFT,0,2)
		line([x+20,441],[x+231+grow,441],Color(1.,1.,1.,.141))
		for i in item[3].size():
			var key_name=item[3][i]
			var target=tour.stops[key_name]
			var tile_height=minf(45.,264./item[3].size()-7.)
			var y=452.+i*(tile_height+7.)
			var focus=sel and i==tour.row
			var over=hot(x+11,y,230+grow,tile_height,"visit_"+key_name)
			var tone=DARK if focus else IV
			box(x+11,y,230+grow,tile_height,GOLD if focus else (TEAL if over else Color(.95,1.,.98,.058)),9)
			text_at(target.short,x+27,y+tile_height*.5,19,tone,1)
			arrow(x+219+grow,y+tile_height*.5,1,tone if focus else MINT,2.,6.)
	key("H",135,752,46)
	text_at("步行时切换人眼或跟随视角",197,770,18,IV)
	key("P",509,752,46)
	text_at("隐藏界面",571,770,18,IV)
	key("Home",735,752,74)
	text_at("回到落脚点",823,770,18,IV)
	key("K",1029,752,46)
	text_at("切换楼层图",1090,770,18,IV)
	small_btn("M     校园地图",1242,742,222,"map")

func room_badge():
	var room=game.room
	var client=room.wire
	if not room.active or client==null:return
	var friends=room.people.size()+1
	var backoff=client.retries>0
	var tint=GOLD if backoff else MINT
	var caption="重连中" if backoff else ("同步中" if client.replaying or not room.incoming.is_empty() else str(friends)+" / 4 人")
	box(414,40,391,52,GHOST,15,Color(1.,1.,1.,.15))
	circle(435,66,5,tint)
	text_at(caption,450,66,17,tint,1)
	text_at(client.code,544,66,21,IV,1)
	key("F2",703,66,41)
	text_at("邀请",735,66,17,IV,1)

func room_lobby():
	var room=game.room
	var wait=room.wire!=null
	var available=room.server!=room.Wire.PREVIOUS and not room.server.is_empty()
	var edge=Color(1.,1.,1.,.13)
	var card=Color("#1d4038")
	draw_rect(Rect2(-1200,-800,4000,2700),Color(.008,.047,.044,.66))
	box(154,117,1292,666,Color("#102d28"),30,Color(1.,1.,1.,.22))
	frog(228,186,27,GOLD)
	text_at("好友联机",277,181,36,IV,1)
	text_at("2–4 人    /    破坏沙盒",467,185,19,MINT,1)
	var switchable=not wait and (room.choices.size()>1 or room.server=="")
	var server_w=348 if room.server in [room.Wire.BASE,room.Wire.PREVIOUS,""] else 480
	var server_x=1390-server_w
	var over=switchable and hot(server_x,157,server_w,52,"room_server")
	var foot=room.server_name()
	if switchable:foot+="    /    Tab 切换服务器"
	box(server_x,157,server_w,52,Color("#294c44") if over else card,13,edge)
	circle(server_x+25,183,5,GOLD if wait or room.server=="" else MINT)
	text_at(foot,1369,183,17,GOLD if over else MINT,1,2)
	line([210,237],[1390,237],edge)
	line([799,272],[799,730],edge)
	text_at("创建房间",210,287,26,IV,1)
	text_at("进房后按 F2 复制邀请链接",751,289,17,SOFT,0,2)
	for i in 2:
		var pub=i==0
		var y=327+i*87
		var enabled=not wait and (not pub or available)
		var hover_btn=enabled and hot(210,y,541,75,"room_public" if pub else "room_new")
		var bright=pub and available
		var focus_btn=wait and room.inviting and room.public_create==pub
		var color=DARK if bright else (SOFT if not enabled else IV)
		var detail=DARK if bright else SOFT
		var bg=(Color("#ffe289") if hover_btn else GOLD) if bright else (Color("#2c544a") if hover_btn else card)
		box(210,y,541,75,bg,14,Color.TRANSPARENT if bright else edge)
		var head="公开房间" if pub else "仅邀请"
		text_at("创建中…" if focus_btn else head,232,y+37,23,color,1)
		var caption=("所有人都能在列表中加入" if available else "请切到支持列表的服务器") if pub else "仅限房间码或邀请链接加入"
		text_at(caption,373,y+38,18,detail,0)
		if enabled:arrow(722,y+37,1,color,2.4,7.)
	text_at("房间码加入",210,540,23,IV,1)
	if not wait:
		var paste_hot=hot(471,514,195,51,"room_paste")
		text_at("Ctrl + V   粘贴邀请",656,540,17,GOLD if paste_hot else MINT,1,2)
		var clear_hot=hot(678,514,76,51,"room_clear")
		text_at("清空",749,540,17,GOLD if clear_hot else SOFT,1,2)
	for i in 8:
		var x=210+i*51
		var next=i==room.entry.length() and not wait and room.selected.is_empty()
		box(x,576,44,61,Color("#213e38"),10,MINT if next else edge,2 if next else 1)
		if i<room.entry.length():label(room.entry[i],x+22,606,26,IV)
		elif next and fmod(real_clock,1.05)<.63:line([x+22,594],[x+22,618],MINT,2.)
	var can=room.entry.length()==8 and not wait
	var joining=not wait and hot(629,576,122,61,"room_join")
	box(629,576,122,61,(Color("#bbfdef") if joining else MINT) if can else Color("#354c47"),12)
	label("连接中" if wait and not room.inviting else "加入",690,606,21,DARK if can else SOFT)
	var note="输入 8 位房间码，或粘贴邀请链接"
	if wait:note="正在连接，按 Esc 可取消"
	elif room.hint!="":note=room.hint
	text_at(note,210,668,18,Color("#ffcd97") if room.hint!="" else SOFT)
	var back_hot=hot(205,699,217,56,"room_cancel")
	key("Esc",235,726,48)
	text_at("取消连接" if wait else "回到首页",275,726,18,GOLD if back_hot else IV,1)
	text_at("房间列表",847,287,26,IV,1)
	if room.got_rows:text_at("%d 个公开房间"%room.total,980,289,18,SOFT)
	if available:
		var again=not wait and not room.finder and hot(1246,262,144,53,"room_refresh")
		key("F5",1291,287,43)
		text_at("刷新中" if room.finder else "刷新",1389,288,18,GOLD if again else MINT,1,2)
	if room.directory.is_empty():
		box(847,327,543,335,Color("#16362f"),18,edge)
		frog(1119,432,33,GOLD)
		var loading=not room.got_rows and room.message.is_empty()
		var head="正在查找公开房间…" if loading else "还没有公开房间"
		var caption="开个房间，等同学来一起玩吧"
		if not available:
			head="当前服务器不提供房间列表"
			caption="可凭房间码加入，或按 Tab 切换服务器"
		elif room.message!="":
			head="暂时无法获取列表";caption=room.message
		elif loading:caption="可以先输入房间码"
		label(head,1118,515,24,IV)
		label(caption,1118,557,18,SOFT)
	else:
		for i in room.directory.size():
			var data=room.directory[i]
			var y=327+i*87
			var full=data.count>=4
			var h=not full and not wait and hot(847,y,543,75,"room_pick_"+data.code)
			var selected=room.selected==data.code or h
			box(847,y,543,75,Color("#2a5448") if selected else (Color("#16362f") if full else card),13,MINT if selected else edge)
			text_at(data.name,868,y+25,21,SOFT if full else IV,1)
			text_at("房间码  "+data.code,868,y+52,15,SOFT)
			text_at("%d / 4 人"%data.count,1141,y+27,18,SOFT if full else IV,1)
			for j in 4:
				var fill=(SOFT if full else MINT) if j<data.count else Color(1.,1.,1.,.16)
				box(1141+j*19,y+47,15,6,fill,2)
			box(1260,y+15,111,46,Color("#315048") if full or wait else (Color("#c2ffe6") if h else MINT),10)
			label("已满" if full else "加入",1315,y+38,19,SOFT if full or wait else DARK)
	if available:
		var footer=room.message if room.message!="" else "自动刷新   /   ↑ ↓ 选择，回车加入"
		text_at(footer,847,721,16,SOFT if room.message=="" else GOLD)
		var pages=maxi(1,ceili(float(room.total)/4.))
		if pages>1:
			label("%d / %d"%[room.page+1,pages],1299,721,17,IV)
			for d in [-1,1]:
				var x=1299+d*69
				var enabled=not wait and room.page+d>=0 and room.page+d<pages
				var hover_btn=enabled and hot(x-22,700,44,43,"room_prev" if d<0 else "room_next")
				box(x-22,700,44,43,Color("#2b5449") if hover_btn else card,10)
				arrow(x,721,d,GOLD if hover_btn else (IV if enabled else Color("#647972")),2.,6.)
