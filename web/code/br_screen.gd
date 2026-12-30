extends RefCounted
const F=preload("res://code/br_modes.gd")
const A=preload("res://code/br_arsenal.gd")
const Field=preload("res://code/br_field.gd")
const Rules=preload("res://code/br_rules.gd")
const HUD=preload("res://code/br_hud.gd")
const WHITE=Color("#f3f8f6")
const LIGHT=Color("#cbdbd9")
const DIM=Color("#93a9ac")
const LIME=Color("#93f2c8")
const GOLD=Color("#ffcf68")
const DANGER=Color("#ffa984")
const BG=Color("#0d1b20f4")
const BOX=Color("#182d32ee")
const DARK=Color("#142428")
const LINE=Color("#bce9e12c")
const SHADOW=Color("#061013a8")
var b
var u
var hud=HUD.new()
var labels=["各自为战","好友组队"]
func txt(value,x,y,size=20,color=WHITE,style=1,align=0):
	u.text_at(value,x,y,size,color,style,align)
func rule(x,y,w):u.line([x,y],[x+w,y],LINE,1.4)
func veil(shade):
	var o=u.origin/u.scaler
	u.box(-o.x,-o.y,1600+2.*o.x,900+2.*o.y,shade,0)
func card(x,y,w,h):
	u.box(x,y+6,w,h,Color("#040e1333"),22)
	u.box(x,y,w,h,BG,22,LINE)
func button(label,x,y,w,h,action,kind=0,px=21):
	var over=u.hot(x,y,w,h,action)
	var fill=[BOX,GOLD,LIME,Color("#264643"),Color("#2b3439"),Color("#bf5c44")][kind]
	if over:fill=fill.lightened(.116 if kind!=0 else .152)
	var fg=DARK if kind in [1,2] else WHITE
	u.box(x,y,w,h,fill,13,LIME if kind==3 else LINE)
	txt(label,x+w*.5,y+h*.492,px,fg,1,1)
func plus(x,y,r,col):
	u.line([x-r,y],[x+r,y],col,2.)
	u.line([x,y-r],[x,y+r],col,2.)
func mark(x,y,col):
	u.arc(x,y,14.,col,2.,.74,-1.)
	u.arc(x,y,7.,col,2.,.71,2.2)
	u.circle(x,y,3.,col)
	for i in 4:
		var p=Vector2.from_angle(i*PI*.5)
		u.line([x+p.x*12,y+p.y*12],[x+p.x*20,y+p.y*20],col,2.4)
func title(kind,sub,leave="br_quit"):
	mark(100,77,GOLD)
	txt(kind,137,74,36,WHITE)
	u.line([380,56],[380,94],LINE,1.6)
	txt(sub,409,78,20,LIGHT,0)
	button("返回",1380,48,144,56,leave)
func lobby():
	veil(Color("#06151bba"))
	title("吃鸡模式","第一人称   /   5 分钟计分   /   4 秒复活   /   击杀数决定排名")
	button("装备检视   I" if not b.phone else "装备检视",1134,48,222,56,"br_gear",3)
	card(78,142,813,680)
	card(919,142,604,680)
	txt("对局设置",121,194,28)
	button("全校随机投放" if b.random_area else "切换全校随机",649,169,198,46,"br_random",3 if b.random_area else 0,19)
	var map_rect=Rect2(120,228,727,126)
	u.box(119,227,729,128,Color("#325048"),12)
	var center=Field.REGIONS[b.area][1]
	var uv=Vector2(.5,.52) if b.random_area else Vector2((center.x+679.5)/1500.,(center.y+555.5)/1000.)
	if u.maptex:
		var sz=u.maptex.get_size()
		var cut=Vector2(.945*sz.x,.246*sz.y) if b.random_area else Vector2(.375*sz.x,.09749*sz.y)
		u.draw_texture_rect_region(u.maptex,map_rect,Rect2(uv*sz-cut*.5,cut),Color("#a9bac1"))
	u.box(120,228,727,126,Color("#091a2452"),0)
	if not b.random_area:
		u.arc(483,291,48.,Color(LIME,.82),2.2)
		mark(483,291,WHITE)
	else:
		txt("每局随机分配落点",825,320,19,WHITE,1,2)
	u.box(133,290,253,48,Color("#0b1b21ed"),10)
	txt("全校随机   /   六个区域" if b.random_area else "%02d   "%(b.area+1)+Field.REGIONS[b.area][0],149,314,20)
	for j in 6:
		button(Field.REGIONS[j][0],120+j%3*246,364+j/3*53,235,46,"br_zone_"+str(j),3 if not b.random_area and j==b.area else 0,18)
	txt("选择赛制",120,499,21,LIGHT)
	txt(str(F.LIMIT[b.mode])+" 位参赛者    /    空位由电脑补齐",848,499,18,LIME,0,2)
	for j in F.ORDER.size():
		var z=F.ORDER[j]
		button(F.name_for(z),120+j%3*246,528+j/3*55,235,48,"br_mode_"+str(z),3 if b.mode==z else 0,20)
	button("单机准备",120,714,351,70,"br_solo",1,25)
	button("创建房间",487,714,360,70,"br_create",2,25)
	txt("好友联机",958,194,28)
	txt("最多 12 位真人",1480,196,18,DIM,0,2)
	var over=u.hot(958,236,338,63,"br_code")
	u.box(958,236,338,63,Color("#09161c"),12,LIME if b.focus or over else LINE)
	var key=b.typed
	if b.focus and fmod(b.now,1.)<.5:key+="|"
	if key!="":txt(key,980,266,26,LIME,2)
	else:txt("输入六位房间码",980,266,20,DIM,0)
	button("加入",1310,236,170,63,"br_join",3)
	u.hot(956,314,524,61,"br_public")
	u.box(958,330,49,27,Color("#347765") if b.public_room else BOX,14)
	u.circle(994 if b.public_room else 971,343.5,10,LIME if b.public_room else DIM)
	txt("创建的房间在列表中显示",1027,343,19,LIGHT,0)
	rule(957,388,524)
	txt("可以加入的房间",958,432,23)
	button("刷新",1375,407,106,47,"br_refresh",0,18)
	var net=b.net
	var rooms=net.listed
	if b.next_scroll>=rooms.size():b.next_scroll=0
	if rooms.is_empty():
		for r in [18,31,45]:u.arc(1215,552,r,Color("#3d6461"),1.6)
		u.circle(1215,552,6,LIME)
		u.circle(1215+31*cos(b.now),552+31*sin(b.now),3.7,LIME)
		txt("正在连接…" if net.pending=="list" else ("暂时没有公开房间" if net.message=="" else "未连接到房间服务"),1215,647,22,LIGHT,1,1)
		txt("创建后可以复制链接邀请好友",1215,688,18,DIM,0,1)
	else:
		for idx in range(b.next_scroll,mini(rooms.size(),b.next_scroll+3)):
			var item=rooms[idx]
			var y=475+(idx-b.next_scroll)*78
			var hover=u.hot(957,y,524,68,"br_room_"+str(item[0]))
			u.box(957,y,524,68,Color("#2e494a") if hover else BOX,11)
			txt(item[0],975,y+33,20,WHITE,2)
			txt(F.name_for(int(item[1])),1100,y+20,18,LIME)
			txt(Field.REGIONS[int(item[2])][0],1100,y+47,15,DIM,0)
			txt("%d / %d"%[int(item[3]),F.LIMIT[int(item[1])]],1391,y+34,21,LIGHT,2,2);u.arrow(1447,y+34,1,LIME)
		if rooms.size()>3:button("下一页",1311,721,170,43,"br_scroll",0,18)
	if b.unlock_until>b.now:txt(b.unlock_text,959,776,17,GOLD)
	elif net.message!="":txt(net.message,959,776,18,DANGER)
	elif net.opening:txt("正在加入房间…",959,776,18,LIME)
	elif net.available:txt("房间列表已连接",959,776,17,DIM,0)
	if not b.phone:txt("F  拾取或上车      ·      右键  瞄准      ·      R  换弹      ·      I  检视      ·      H  治疗      ·      M  地图",800,860,18,LIGHT,0,1)
func waiting():
	var format_id=b.mode
	var practice=b.private_prep
	var host=practice or b.net.leader
	var people=[[b.seat,b.skin]] if practice else b.net.people
	var mine=0 if practice else b.net.slot
	var size=F.SIZE[format_id]
	var capacity=F.LIMIT[format_id]
	var is_team=size>1
	var occupied={}
	for i in people.size():occupied[int(people[i][0])]=i
	veil(Color("#061319cb"))
	title("组队准备",("全校随机投放" if practice and b.random_area else Field.REGIONS[b.area if practice else b.net.zone][0])+"    /    "+("单机练习" if practice else ("公开房间" if b.net.public_room else "私人房间")),"br_leave")
	card(78,137,923,681)
	card(1025,137,497,681)
	var l=118
	txt(F.name_for(format_id),l,202,35,GOLD)
	if host:button("更改赛制",313,176,149,53,"br_choose",0,20)
	txt("%d / %d"%[people.size(),capacity],963,196,30,WHITE,2,2)
	txt("真人",822,197,18,DIM,0,2)
	rule(118,253,842)
	txt("点空位加入队伍" if is_team else "个人计分",119,293,23)
	txt("开局由电脑补齐空位",962,294,18,DIM,0,2)
	var columns=capacity/size if is_team else (2 if capacity==2 else 3)
	var rows=size if is_team else ceili(float(capacity)/columns)
	var dx=856./columns
	var gap=clampf(268./rows,66.,123.)
	for col in columns:
		var x=l+col*dx
		var color=F.color_for(col) if is_team else LIGHT
		if is_team:
			u.box(x,335,9,18,color,4)
			txt(F.side_for(col),x+18,344,19,color)
			var tally=0
			for j in size:
				if occupied.has(col*size+j):tally+=1
			txt("%d / %d"%[tally,size],x+dx-19,344,17,LIGHT,2,2)
		for row in rows:
			var pos=col*rows+row
			var y=370+gap*row if is_team else 345+gap*row
			var height=gap-9
			var id=occupied.get(pos,-1)
			var selected=id==mine
			var over=false
			if id<0 and not b.format_open:over=u.hot(x,y,dx-12,height,"br_seat_"+str(pos))
			var fill=Color("#243f3f") if selected else BOX.lightened(.075 if over else .0)
			u.box(x,y,dx-12,height,fill,13,(LIME if selected else LINE))
			var cy=y+height*.5
			if id<0:
				plus(x+28,cy,8,LIME if over else DIM)
				txt("加入" if is_team else "空位",x+52,cy,19,LIGHT if over else DIM,0)
				txt("%02d"%(pos+1),x+dx-30,cy,16,DIM,2,2)
			else:
				var who="你" if selected else "P%02d"%(id+1)
				var tag_color=LIME if selected else color
				u.box(x+12,cy-17,48,34,tag_color,9)
				txt(who,x+36,cy,16,DARK,1,1)
				txt(F.MODELS[int(people[id][1])],x+72,cy,20,WHITE)
				if id==0 and not practice:txt("房主",x+dx-26,cy,15,GOLD,1,2)
	rule(118,654,842)
	if practice:
		txt("单机练习",118,711,21,LIME)
		txt("5 分钟内比击杀数，4 秒自动复活",118,754,19,LIGHT,0)
	else:
		txt("房间码",118,696,18,DIM,0)
		txt(b.net.room,118,745,39,GOLD,2)
		button("复制邀请链接",343,698,213,62,"br_copy",3,21)
	if host:button("开始对局",649,689,311,82,"br_start",1,26)
	else:txt("等待房主开始",806,733,24,GOLD,1,1)
	txt("选择人物",1064,194,26)
	button("停止旋转" if b.portrait and b.portrait.spin else "旋转预览",1346,169,139,52,"br_turn",0,18)
	u.box(1064,240,422,293,Color("#152f36"),15)
	for n in range(9,0,-1):u.circle(1275,387,139.*n/9,Color("#5d9b9f09"))
	if b.portrait and b.portrait.tex:
		u.draw_texture_rect(b.portrait.tex,Rect2(1132,233,273,301),false)
	u.box(1081,471,111,43,Color("#091719dd"),10)
	txt(F.MODELS[b.skin],1136,493,22,LIME,1,1)
	txt("%02d / %02d"%[b.available_skins.find(b.skin)+1,b.available_skins.size()],1468,495,18,LIGHT,2,2)
	var has_extra=b.available_skins.size()>9
	for idx in b.available_skins.size():
		var k=b.available_skins[idx]
		button(F.MODELS[k],1064+idx%3*144,(547+idx/3*60 if has_extra else 556+idx/3*75),134,53 if has_extra else 65,"br_skin_"+str(k),2 if b.skin==k else 3 if k>8 else 0,21)
	if has_extra:txt("限定",1456,753,16,GOLD,1,2)
	if b.format_open:
		veil(Color("#040e16d2"))
		card(353,191,894,502)
		txt("更改赛制",405,262,31)
		button("取消",1053,234,140,54,"br_choose")
		txt("现有玩家会保留，人数超过上限的赛制不可选",405,330,21,DIM,0)
		for j in 9:
			var z=F.ORDER[j]
			var x=407+j%3*268;var y=389+j/3*80
			if F.LIMIT[z]>=people.size():button(F.name_for(z),x,y,251,67,"br_mode_"+str(z),3 if z==format_id else 0)
			else:txt(F.name_for(z),x+123,y+33,20,DIM,1,1)
	elif b.net.notice_until>Time.get_ticks_msec():txt(b.net.notice,800,858,20,DANGER,1,1)
	elif b.net.message!="":txt(b.net.message,800,858,20,DANGER,1,1)
	else:txt("击杀 +1   ·   复活保留武器   ·   友军伤害关闭" if is_team else "每次击杀 +1   ·   复活保留武器",800,858,18,LIGHT,0,1)
func gear():
	title("装备检视","第一人称装备    /    0%d   —   06"%(b.gear+1),"br_return")
	var id=b.gear
	txt(A.NAMES[id],94,202,65,WHITE,2)
	txt(A.CLASS[id],97,265,23,LIME)
	for pt in [[86,321,1,1],[1048,321,-1,1],[86,656,1,-1],[1048,656,-1,-1]]:
		u.line([pt[0],pt[1]],[pt[0]+pt[2]*24,pt[1]],Color(LIME,.59),2.)
		u.line([pt[0],pt[1]],[pt[0],pt[1]+pt[3]*24],Color(LIME,.59),2.)
	card(1110,165,411,569)
	txt("武器库",1148,210,25)
	txt("06",1477,211,21,DIM,2,2)
	for j in 6:
		var y=254+j*77
		var over=u.hot(1139,y,354,66,"br_weapon_"+str(j))
		var sel=j==id
		u.box(1139,y,354,66,Color("#264743") if sel else BOX.lightened(.079 if over else .0),11,LIME if sel else LINE)
		u.box(1157,y+18,5,30,Color(A.COLORS[j]),2)
		txt(A.NAMES[j],1180,y+32,24,WHITE,2)
		txt(A.CLASS[j],1469,y+32,17,LIME if sel else LIGHT,0,2)
	txt("拖动旋转，滚轮缩放" if not b.phone else "单指拖动旋转",90,717,20,LIGHT,0)
	button("−",546,685,68,62,"br_zoom_out",0,27)
	button("+",625,685,68,62,"br_zoom_in",0,24)
	button("暂停旋转" if b.auto_spin else "自动旋转",708,685,158,62,"br_spin",3 if b.auto_spin else 0,19)
	button("回到正面",882,685,166,62,"br_center",0,19)
	var words="Stein Games     /     M700     ·     CC0 1.0" if id==4 else "Rilaq     /     "+A.NAMES[id]+"     ·     Rilaq License 1.0"
	rule(87,784,1435)
	txt(words,90,827,17,DIM,0)
	var note="正在读取高清贴图…" if not OS.has_feature("web") and b.stage.rack.active!=id else "实时光照    /    PBR 材质"
	txt(note,1516,827,18,LIME,0,2)
func pause():
	veil(SHADOW);card(458,122,684,655)
	var stopped=b.remote_notice
	txt("连接已中断" if stopped else ("对局仍在进行" if b.sim.online else "对局暂停"),800,198,36,WHITE,1,1)
	txt("联机时打开菜单或地图，其他人仍可行动" if b.sim.online else "第一人称    /    "+F.name_for(b.mode),800,253,20,LIGHT,0,1)
	rule(514,296,572)
	var inputs=[["W A S D","移动"],["F","拾取 / 上下车"],["左键","射击"],["右键","瞄准"],["R","换弹"],["I","检视"],["H","急救包"],["Q","切换武器"]]
	if b.phone:inputs=[["左摇杆","移动"],["拾取","装备或上车"],["右滑动","转向"],["长按瞄准","开镜"],["换弹","补充弹匣"],["检视","翻看枪身"],["治疗","急救包"],["切枪","备用武器"]]
	for j in 8:
		var x=520+j%2*292;var y=343+j/2*49
		txt(inputs[j][0],x,y,20,LIME,1)
		txt(inputs[j][1],x+114,y,20,WHITE,0)
	if stopped:button("回到吃鸡大厅",515,557,570,70,"br_leave",1,24)

	elif b.sim.online and b.net.leader:
		button("继续对局",515,557,271,70,"br_resume",1,24)
		button("切换天气 · "+b.g.weather.state_name(),812,557,273,70,"br_weather",0,21)
	else:button("继续对局",515,557,570,70,"br_resume",1,24)
	button("打开声音" if b.g.sound.muted else "关闭声音",515,648,272,59,"br_mute")
	button("退出对局",812,648,273,59,"br_quit" if stopped else "br_leave")
	if b.net.leader and b.sim.online:txt("房主中途退出会结束所有人的对局",800,743,17,DANGER,0,1)
func result():
	var sim=b.sim;var s=sim.self_state()
	veil(SHADOW);card(311,130,978,640)
	var win=s.rank==1
	txt(F.name_for(sim.mode)+"     /     05:00     /     击杀计分",378,203,20,LIME)
	txt(("并列第一" if sim.ties>1 else ("小队获胜" if b.pair else "成功吃鸡")) if win else "对局结束",375,284,59,GOLD if win else WHITE)
	txt("#%02d"%maxi(1,s.rank),1210,258,94,GOLD,2,2)
	txt(("小队排名   /   " if b.pair else "个人排名   /   ")+str(sim.squads),1208,333,21,DIM,0,2)
	rule(376,380,848)
	for i in 4:
		var x=380+215*i
		txt(["个人击杀","阵亡","伤害","小队击杀" if b.pair else "最高击杀"][i],x,439,20,LIGHT)
		txt([str(s.kills),str(s.deaths),str(roundi(s.damage)),str(sim.scores[s.team] if b.pair else sim.scores[sim.order[0]])][i],x,508,48,GOLD if i==0 else WHITE,2)
	rule(376,570,848)
	button("回到首页",375,628,225,76,"br_quit",0,22)
	button("查看战绩",613,628,231,76,"br_scores",3,22)
	button("返回联机大厅" if sim.online else "再来一局",857,628,365,76,"br_again",1,24)
func scoreboard():
	var s=b.sim;var hero=s.self_state()
	veil(Color("#041018dc"))
	title("战绩排行",F.name_for(s.mode)+"    /    "+("最终战绩" if s.finished else "剩余  "+F.clock(s.time_left)),"br_scores")
	card(78,137,1445,673)
	if s.teams:
		var width=1364./s.squads
		for i in s.squads:
			var t=s.order[i]
			var x=117+i*width
			var color=F.color_for(t)
			var me=t==hero.team
			u.box(x,173,width-13,93,Color(color,.14),13,Color(color,.91 if me else .26))
			txt(F.side_for(t)+("  ·  我方" if me else ""),x+24,220,22,color)
			txt(str(s.scores[t]),x+width-39,218,44,WHITE,2,2)
	else:
		txt("个人击杀",117,184,20,DIM)
		txt(str(hero.kills),117,232,40,GOLD,2)
		txt("当前排名" if not s.finished else "最终排名",350,184,20,DIM)
		txt("#%02d"%hero.rank,350,232,40,WHITE,2)
		txt("最高击杀",593,184,20,DIM)
		txt(str(s.scores[s.order[0]]),593,232,40,WHITE,2)
		txt("击杀数相同则并列",1480,213,21,LIME,1,2)
	var rows=ceili(float(s.N)/2)
	var stride=minf(95.,414./rows)
	for col in 2:
		var x=117+col*697
		txt("玩家",x+74,310,18,DIM)
		for field in 3:
			txt(["击杀","阵亡","伤害"][field],x+400+100*field,310,19,GOLD if field==0 else DIM,1,1)
		rule(x,337,655)
		for j in rows:
			var index=j+col*rows
			if index>=s.N:continue
			var id=s.personal[index]
			var p=s.seats[id]
			var me=p.id==s.local
			var y=348+j*stride
			var cy=y+stride*.5-4
			var tint=F.color_for(p.team) if s.teams else WHITE
			u.box(x,y,658,stride-8,Color("#28514a") if me else BOX,11,LIME if me else LINE)
			var position=1
			for other in s.seats:
				if other.kills>p.kills:position+=1
			txt("%02d"%position,x+17,cy,20,GOLD if position==1 else DIM,2)
			u.box(x+59,cy-12,5,24,tint,2)
			txt(s.label(p.id),x+78,cy,20,tint)
			txt((F.side_for(p.team)+"  " if s.teams else "")+("电脑" if p.bot else F.MODELS[p.skin]),x+211,cy,17,LIGHT,0)
			for field in 3:
				txt(str([p.kills,p.deaths,roundi(p.damage)][field]),x+400+100*field,cy,24,GOLD if field==0 else WHITE,2,1)
	if hero.hp<=0. and not s.finished:
		txt("%.1f 秒后复活"%hero.respawn,800,856,21,GOLD,1,1)
	else:txt("同分并列    /    队伍按全队击杀总数排名" if s.teams else "击杀数最高者获胜",800,856,18,LIGHT,0,1)
func draw(ui):
	u=ui
	match b.g.show:
		"br_lobby":lobby()
		"br_wait":waiting()
		"br_gear":gear()
		"br_result":result()
		"br_scores":scoreboard()
		"br_pause":pause()
		"br_map":hud.fullmap(u,b)
		_:
			if b.sim:hud.draw(u,b)
	if b.toast_time>0. and b.g.show in ["br_wait",""]:
		var y=810 if b.g.show=="br_wait" else 177
		var w=maxf(276.,u.bold.get_string_size(b.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+68.)
		u.box(800-w*.5,y,w,47,BG,22,LINE);txt(b.toast,800,y+22,21,LIME,1,1)
	if b.g.show!="":Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if u.active_hover!="" else Input.CURSOR_ARROW)
