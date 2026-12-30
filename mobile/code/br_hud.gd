extends RefCounted
const F=preload("res://code/br_modes.gd")
const A=preload("res://code/br_arsenal.gd")
const Field=preload("res://code/br_field.gd")
const Rules=preload("res://code/br_rules.gd")
const WHITE=Color("#f7fcf9")
const LIGHT=Color("#c9dbdf")
const Green=Color("#85ffcc")
const Gold=Color("#ffda77")
const Red=Color("#ff9678")
const DARK=Color("#0c191fe5")
const THIN=Color("#e2f5f439")
const BLACK=Color("#081015")
const Fog=Color("#041217b4")
const Shield=Color("#88d4ff")
func text(u,t,x,y,h,c=WHITE,style=1,align=0):
	u.text_at(t,x,y,h,c,style,align,true)
func border(u,x,y,w,h):
	u.box(x,y,w,h,DARK,14,THIN)
func refresh(u,rect,center,scale):
	var tex=u.maptex
	if not tex:return
	var size=tex.get_size()
	var p=Vector2((center.x+679.5)/1500.,(center.y+555.5)/1000.)*size
	var extent=rect.size/scale*Vector2(size.x/1500.,size.y/1000.)
	u.draw_texture_rect_region(tex,rect,Rect2(p-extent*.5,extent),Color("#a8b5b0"),false,true)
func mapxy(origin,actor,center,k):return origin+(Vector2(actor.x,actor.z)-center)*k
func plot(u,b,rect,big):
	var sim=b.sim;var f=sim.field
	var hero=sim.seats[b.watching]
	var center=f.centers[0] if big else Vector2(hero.pos.x,hero.pos.z)
	var scale=rect.size.x/(540. if big else 128.)
	var origin=rect.get_center()
	u.box(rect.position.x,rect.position.y,rect.size.x,rect.size.y,Color("#213336"),1)
	refresh(u,rect,center,scale)
	var mid=origin+(f.center-center)*scale
	var future=origin+(f.next_center()-center)*scale
	for circle in [[mid,f.radius*scale,Green],[future,f.next_radius()*scale,WHITE]]:
		var r=circle[1];var at=circle[0]
		if big:u.arc(at.x,at.y,r,circle[2],2.15);continue
		var first=at+Vector2.RIGHT*r
		for i in range(1,117):
			var next=at+Vector2.from_angle(TAU*i/116.)*r
			if rect.has_point(first) and rect.has_point(next):u.draw_line(first,next,circle[2],1.76,true)
			first=next
	if big:
		u.circle(future.x,future.y,4.5,WHITE)
		if rect.has_point(mapxy(origin,hero.pos,center,scale)):
			u.draw_dashed_line(mapxy(origin,hero.pos,center,scale),future,Color(WHITE,.85),1.62,7.,true,true)
	var inner=rect.grow(-9.)
	for v in f.parking:
		if v.owner!=-1:continue
		var p=mapxy(origin,v.pos,center,scale)
		if inner.has_point(p):
			u.box(p.x-6,p.y-4,12,8,BLACK,1,Gold,2)
	for l in f.loot:
		if l.taken:continue
		var p=mapxy(origin,l.pos,center,scale)
		if inner.has_point(p):u.circle(p.x,p.y,2.66 if big else 2.2,Color(A.COLORS[l.kind]))
	for ally in sim.seats:
		if ally.team!=hero.team or ally.hp<=0. or ally.id==b.watching:continue
		var p=mapxy(origin,ally.pos,center,scale)
		if inner.has_point(p):u.circle(p.x,p.y,6.,BLACK);u.circle(p.x,p.y,4.,Green)
	# Audio markers remember the last audible shot, never track a moving shooter.
	for id in b.reports:
		var signal_info=b.reports[id]
		var age=b.now-signal_info[1]
		if age>1.45 or id==b.watching:continue
		var sound_at=mapxy(origin,signal_info[0],center,scale)
		var limit=inner.grow(-10.)
		var v=sound_at-origin
		var span=limit.size*.5
		var ratio=maxf(absf(v.x)/span.x,absf(v.y)/span.y)
		if ratio>1.:sound_at=origin+v/ratio
		var tint=Green if signal_info[2] else Color("#ff854a")
		var opacity=1.-smoothstep(.52,1.45,age)
		var scale_wave=fmod(age*1.7,1.)
		u.circle(sound_at.x,sound_at.y,6.,Color(BLACK,opacity*.91))
		u.circle(sound_at.x,sound_at.y,3.7,Color(tint,opacity))
		for j in [-1.,1.]:
			var a=0. if j==1. else PI
			for k in [0,1]:
				var rad=7.+4.6*k+scale_wave*3.3
				u.draw_arc(sound_at,rad,a-.73,a+.73,10,Color(tint,opacity*(1.-scale_wave*.47)),2.25,true)
	var me=mapxy(origin,hero.pos,center,scale).clamp(inner.position,inner.end)
	var t_shot=(b.now-b.own_report)/.82
	if hero.id==sim.local and t_shot<1.:
		u.draw_arc(me,16.+t_shot*9.,0.,TAU,32,Color(Gold,1.-t_shot),2.4,true)
	u.pointer(me,b.g.cam.yaw,15.,WHITE)
	if not big:
		text(u,"N",rect.end.x-16,rect.position.y+18,16,WHITE,2,1)
		var diff=mid-origin
		if diff.length()>32.:
			var aim=diff.normalized()
			var tip=origin+aim*84.
			u.draw_line(tip-aim*12.-aim.orthogonal()*6.,tip,Green,3.,true)
			u.draw_line(tip-aim*12.+aim.orthogonal()*6.,tip,Green,3.,true)
func fullmap(u,b):
	var s=b.sim;var f=s.field
	b.screen.veil(Color("#020c11c7"))
	border(u,142,62,778,778)
	plot(u,b,Rect2(163,83,736,736),true)
	border(u,947,62,512,777)
	text(u,"战术地图",997,129,36)
	text(u,Field.REGIONS[b.area][0],997,199,23,Green)
	text(u,"第 %d 阶段     ·     %02d 秒"%( [f.phase+1,ceili(f.left)] ),997,249,22)
	b.screen.rule(997,297,417)
	for j in 6:
		var y=346+56*j
		var color=[Green,WHITE,Gold,Shield,Red,Color("#ff854a")][j]
		if j<2:u.arc(1011,y,10.,color,2.)
		elif j==2:u.box(1001,y-6,20,12,BLACK,2,Gold,2)
		else:u.circle(1011,y,5.,color)
		text(u,["当前安全区","下一个安全区","可用载具","彩色光点为补给和装备","圈外持续损失生命","枪声   橙色敌方  /  绿色队友"][j],1046,y,22,LIGHT)
	b.screen.button("继续对局",995,713,415,73,"br_map",1,24)
func guide(u,b):
	var s=b.sim;var f=s.field
	var hero=s.self_state()
	var warn=f.block(hero.pos)>f.radius
	var left=F.clock(f.left)
	var tint=Red if warn else Green
	var label=("进入安全区" if warn else "安全区缩小" if f.shrinking else "距离缩圈")
	var time=F.clock(s.time_left)
	var points=s.scores[hero.team]
	var stat=F.side_for(hero.team)+" "+str(points) if s.teams else "第 "+str(hero.rank)+" 名"
	if b.phone:
		border(u,47,44,454,85)
		text(u,"%s    ·    击杀 %d    ·    %s"%[time,hero.kills,stat],65,69,23,WHITE)
		text(u,label+"   "+left,65,105,21,tint)
		return
	border(u,33,39,317,118)
	text(u,time,54,74,34,Red if s.time_left<=30. else WHITE,2)
	text(u,"击杀",219,76,19,LIGHT);text(u,str(hero.kills),325,74,34,Gold,2,2)
	text(u,stat,54,125,18,F.color_for(hero.team) if s.teams else WHITE)
	text(u,"#%02d"%hero.rank if s.teams else "",163,125,17,LIGHT,1,1)
	text(u,"Tab   战绩",327,125,18,LIGHT,1,2)
	border(u,33,166,317,43)
	text(u,label,53,187,17,tint);text(u,left,325,187,20,tint,2,2)
	if s.online:text(u,"联机   /   "+str(b.net.delay_ms)+" ms",43,230,16,LIGHT)
	if s.teams:
		var n=0
		for ally in s.seats:
			if ally.team!=hero.team or ally.id==hero.id:continue
			var y=272+n*46;n+=1
			u.box(35,y-18,238,36,Fog,9)
			text(u,s.label(ally.id),49,y,17,WHITE)
			u.box(156,y-4,94,8,THIN,4)
			if ally.hp>0.:u.box(156,y-4,94*ally.hp*.01,8,Green,4)
	for k in b.feed.size():
		var item=b.feed[k];var y=318+k*45
		u.box(1282,y,280,36,Fog,10)
		text(u,item[0],1298,y+18,17,Green if item[2] else WHITE)
		text(u,"击杀",1422,y+18,16,LIGHT,0,1)
		text(u,item[1],1543,y+18,17,Red if item[3] else WHITE,1,2)
func compass(u,b):
	var degree=posmod(roundi(rad_to_deg(b.g.cam.yaw)),360)
	var left=roundi(degree/15.)*15
	for i in range(-5,6):
		var angle=left+i*15
		var x=800.+(angle-degree)*3.8
		var heading=posmod(angle,360)
		var title=["北","东北","东","东南","南","西南","西","西北"][heading/45] if heading%45==0 else str(heading)
		if absf(x-800)>22.:text(u,title,x,53,17,LIGHT,1,1)
		u.line([x,72],[x,80 if heading%45==0 else 76],WHITE,1.5)
	u.box(772,36,56,32,DARK,6);text(u,"%03d"%degree,800,52,21,Gold,2,1)
	u.line([800,74],[800,88],Gold,3.)
func hands(u,b):
	var sim=b.sim;var p=sim.seats[b.watching]
	var id=sim.gun(p)
	if b.phone:
		border(u,516,782,569,75)
		text(u,"%03d"%ceili(p.hp),538,803,26,WHITE,2)
		u.box(605,798,166,11,THIN,5);u.box(605,798,166.*p.hp*.01,11,Green,5)
		if p.shield>0.:u.box(605,817,166.*p.shield/65.,6,Shield,3)
		text(u,"急救包  "+str(p.med),542,835,18,LIGHT)
		if p.car>=0:text(u,"%d km/h"%roundi(absf(p.speed)*3.6),1055,822,27,WHITE,2,2)
		else:
			text(u,A.NAMES[id] if id>=0 else "空手",824,815,23,Gold)
			if id>=0:text(u,"%d / %d"%[p.clips[p.slot],p.ammo[p.slot]],1063,815,23,WHITE,2,2)
	else:
		border(u,36,745,353,112)
		text(u,"%03d"%ceili(p.hp),57,786,38,WHITE,2)
		text(u,"护甲   "+str(ceili(p.shield)),171,779,17,Shield)
		text(u,"H   急救包  "+str(p.med),366,779,17,LIGHT,1,2)
		u.box(59,811,306,6,THIN,3)
		if p.shield>0.:u.box(59,811,306.*p.shield/65.,6,Shield,3)
		u.box(59,825,306,11,THIN,5)
		if p.hp>0.:u.box(59,825,306.*p.hp*.01,11,Green if p.hp>33. else Red,5)
		border(u,1186,719,379,138)
		if p.car>=0:
			text(u,["","跑车","推土机"][sim.field.parking[p.car].type],1210,757,25,Gold)
			text(u,"%d  km/h"%roundi(absf(p.speed)*3.6),1538,758,28,WHITE,2,2)
			text(u,"W / S  加速或倒车    ·    F  下车",1212,819,18,LIGHT)
		elif id<0:
			text(u,"尚未装备",1211,760,26,Gold)
			text(u,"靠近地面光点，按 F 拾取",1211,813,18,LIGHT)
		else:
			text(u,A.NAMES[id],1211,763,30,Gold,2)
			text(u,"%02d"%p.clips[p.slot],1442,761,42,WHITE if p.clips[p.slot]>4 else Red,2,2)
			text(u,"/  "+str(p.ammo[p.slot]),1452,766,22,LIGHT,2)
			b.screen.rule(1210,796,333)
			var secondary=p.weapons[1-p.slot]
			text(u,"Q  "+(A.NAMES[secondary] if secondary>=0 else "副槽空"),1210,824,16,LIGHT)
			text(u,"R  换弹     I  检视",1543,824,17,WHITE,1,2)
	if p.id!=sim.local:
		pass
	elif p.heal>0. or p.reload>0.:
		var progress=1.-(p.heal/Rules.HEAL if p.heal>0. else p.reload/A.RELOAD[id])
		u.arc(800,574,21.,DARK,6.);u.arc(800,574,21.,Green,4.,progress)
		text(u,"使用急救包" if p.heal>0. else "换弹中",800,619,18,WHITE,1,1)
	elif not b.prompt.is_empty() and p.hp>0. and not b.aim and p.car<0:
		var v=b.prompt
		var what="下车"
		var tint=Green
		if v[0]==Rules.PICK:
			var item=sim.field.loot[v[1]]
			if item.taken:return
			what=("替换   " if item.kind<6 and not -1 in p.weapons and not item.kind in p.weapons else "拾取   ")+A.NAMES[item.kind]
			tint=Color(A.COLORS[item.kind])
		elif v[0]==Rules.ENTER:what="驾驶   "+("跑车" if sim.field.parking[v[1]].type==1 else "推土机")
		var x=800;var y=635 if p.car<0 else 674
		border(u,x-135,y-30,270,60)
		if not b.phone:u.key("F",x-92,y,38,tint)
		text(u,what,x+(0 if b.phone else 21),y,22,tint,1,1)
	if not b.phone and p.car<0 and sim.elapsed<14. and b.stage.hand.look<=0. and not b.aim:
		var tip="WASD 移动    ·    Shift 冲刺    ·    M 地图    ·    Esc 菜单" if p.car<0 else "A / D 转向    ·    空格 制动    ·    M 地图"
		u.box(503,812,594,43,Fog,21);text(u,tip,800,833,17,LIGHT,1,1)
func crosshair(u,b):
	var p=b.sim.seats[b.watching]
	if p.car>=0:return
	if b.stage.hand.a_scope:
		var o=u.origin/u.scaler
		var thickness=maxf(1190.,o.x*2.+1100.)
		u.draw_arc(Vector2(800,450),363.+thickness*.5,0.,TAU,166,BLACK,thickness,true)
		u.arc(800,450,363.,Color("#41535a"),9.)
		for dir in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			u.draw_line(Vector2(800,450)+dir*11.,Vector2(800,450)+dir*358.,BLACK,1.6,true)
			u.draw_line(Vector2(800,450)+dir*206.,Vector2(800,450)+dir*359.,BLACK,6.,true)
			for j in range(1,8):
				var a=Vector2(800,450)+dir*j*24.
				u.draw_line(a-dir.orthogonal()*5.,a+dir.orthogonal()*5.,BLACK,1.5)
		u.circle(800,450,2.3,Red)
	elif b.stage.hand.look<=0. and p.reload<=0. and p.heal<=0.:
		u.circle(800,450,2.3,BLACK);u.circle(800,450,1.6,WHITE)
		if not b.aim:
			var extent=8.+b.stage.hand.kick*14.+minf(absf(p.speed),7.)*.91
			if b.sim.gun(p)==3:
				extent+=26.
				u.arc(800,450,extent,Color(WHITE,.61),1.35)
			for j in 4:
				var v=Vector2.from_angle(j*PI*.5)
				u.draw_line(Vector2(800,450)+v*extent,Vector2(800,450)+v*(extent+8.),DARK,4.)
				u.draw_line(Vector2(800,450)+v*extent,Vector2(800,450)+v*(extent+8.),WHITE,2.2)
	if b.tag>0.:
		var color=Red if b.critical else Gold
		for i in 4:
			var v=Vector2.from_angle(i*PI*.5+PI*.25)
			u.draw_line(Vector2(800,450)+v*10,Vector2(800,450)+v*22,color,3.5,true)
		text(u,str(b.dmg),845,417,21,color,2)
	if b.sting>0.:
		var dir=b.impact_point-p.pos
		var angle=atan2(dir.x,-dir.z)-b.g.cam.yaw-PI*.5
		u.arc(800,450,110.,Red,6.,.115,angle-.356)
func team(u,b):
	var view=b.g.cam;var s=b.sim.seats[b.watching]
	if not b.sim.teams:return
	for p in b.sim.seats:
		if p.id==s.id or p.team!=s.team or p.hp<=0.:continue
		var at=p.pos+Vector3.UP*2.1
		if view.is_position_behind(at):continue
		var pos=(view.unproject_position(at)-u.origin)/u.scaler
		if pos.x<38 or pos.x>1560 or pos.y<98 or pos.y>772:continue
		u.circle(pos.x,pos.y,5.,Green)
		text(u,b.sim.label(p.id)+"   %dm"%roundi(at.distance_to(s.pos)),pos.x,pos.y-22,16,Green,1,1)
func draw(u,b):
	var sim=b.sim
	if sim.elapsed<0.:
		border(u,500,88,600,166)
		if sim.waiting_for_players():
			text(u,"组建对局    /    "+Field.REGIONS[b.area][0],800,132,25,Green,1,1)
			text(u,"正在等待其他玩家加载场景",800,183,28,WHITE,1,1)
			text(u,"同步中"+".".repeat(1+int(b.now*2.8)%3),800,226,21,Gold,1,1)
			return
		text(u,"即将落地    /    "+Field.REGIONS[b.area][0],800,132,25,Green,1,1)
		text(u,"寻找光点，拾取第一把武器",800,183,28,WHITE,1,1)
		text(u,"%02d"%ceili(-sim.elapsed),800,226,24,Gold,2,1)
		return
	var own=sim.self_state()
	if own.hp<=0. and not sim.finished:
		guide(u,b)
		border(u,526,588,548,163)
		u.arc(601,663,35.,THIN,5.)
		u.arc(601,663,35.,Gold,5.,clampf(own.respawn/F.REBIRTH,.002,1.))
		text(u,str(ceili(own.respawn)),601,664,32,Gold,2,1)
		text(u,"即将复活    /    保留武器",669,640,24,WHITE)
		var source="离开安全区" if own.by<0 else sim.label(own.by)+" 击倒了你"
		text(u,source,669,682,19,LIGHT,0)
		text(u,"观战   "+sim.label(b.watching) if b.watching!=sim.local else "正在寻找复活位置",669,719,17,Green,0)
		return
	if own.guard>0. and not sim.finished:
		border(u,592,116,416,49);text(u,"复活保护 %.1f 秒    ·    开火解除"%own.guard,800,141,19,Green,1,1)
	crosshair(u,b)
	if b.stage.hand.look<=0. and not b.stage.hand.a_scope:team(u,b)
	if not b.phone:
		border(u,1330,38,234,234)
		plot(u,b,Rect2(1341,49,212,212),false)
		compass(u,b)
	guide(u,b);hands(u,b)
	if sim.field.block(sim.self_state().pos)>sim.field.radius and sim.self_state().hp>0.:
		border(u,676,105,248,49);text(u,"信号区外，尽快进圈",800,129,19,Red,1,1)
	if b.net.retries>0 and sim.online:text(u,"正在重新连接",800,290,24,Gold,1,1)
