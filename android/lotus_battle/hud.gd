extends Control
const GOLD=Color("#f8cf88")
const CREAM=Color("#fff6dc")
const LIGHT=Color("#fffdf4")
const PEARL=Color("#d5eee8")
const MINT=Color("#6bf3d9")
const HOT=Color("#ff835d")
const OCEAN=Color("#072127")
const LINE=Color("#d7b582")
const FAINT=Color("#bad3ce")
const QUIET=Color("#071619")
const RUBY=Color("#b93322")
const U=Vector2.UP
const S=Vector2(1600.,900.)
var game
var ink:Font
var small:Font
var bold:Font
var face:Texture2D
var numerals:Font
var vignette:Texture2D
var theme_id=0
var warmed=false
var campus_face:FontFile
func font(names,weight):
	if true:
		if campus_face:return campus_face
		var ff=FontFile.new()
		ff.data=FileAccess.get_file_as_bytes("res://lotus_battle/campus_cn.dat")
		ff.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
		campus_face=ff
		return ff
	return desktop_face(names,weight)
static func desktop_face(names,weight):
	var m=SystemFont.new()
	m.font_weight=weight;m.font_names=PackedStringArray(names)
	m.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	m.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_DISABLED
	return m
func start(g,fonts=null):
	game=g
	_create_layers()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	process_mode=Node.PROCESS_MODE_ALWAYS
	if fonts:
		ink=fonts[0];small=fonts[1];bold=fonts[2];numerals=fonts[3]
	else:
		ink=font(["KaiTi","STKaiti","Microsoft YaHei"],600)
		small=font(["Microsoft YaHei UI","Microsoft YaHei","SimHei"],500)
		bold=font(["Microsoft YaHei UI","Microsoft YaHei","SimHei"],700)
		numerals=font(["Bahnschrift","Arial"],600)
	face=g.game.ui.portraits[g.player.avatar.index]
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array([.0,.55,.83,1.])
	grad.colors=PackedColorArray([Color(1.,1.,1.,0.),Color(1.,1.,1.,.06),Color(1.,1.,1.,.482),Color.WHITE])
	var mat=GradientTexture2D.new()
	mat.width=1024;mat.height=576;mat.fill=GradientTexture2D.FILL_RADIAL
	mat.fill_from=Vector2(.5,.5);mat.fill_to=Vector2(.995,.994)
	mat.gradient=grad;vignette=mat
func box(p:Vector2,d:Vector2,c:Color):
	if d.x>0. and d.y>0.:_dest.draw_rect(Rect2(p,d),c)
# Keep the 16:9 interface in the safe area. Overlays should span the full viewport.
func extent():
	var k=minf(size.x/S.x,size.y/S.y)
	return (size/maxf(.001,k)-S)*.5
func block(x,y,w,h,c):
	if x==0 and w==1600:
		var margin=extent()
		x-=margin.x;w+=2.*margin.x
		if y==0 and h==900:y-=margin.y;h+=2.*margin.y
	box(Vector2(x,y),Vector2(w,h),c)
func txt(f:Font,s:String,x,y,px,col,align=0,edge=0):
	if game.mobile:
		s=s.replace("Shift + 方向","摇杆 + 冲刺").replace("鼠标左键","射击").replace("左键开火","按住射击").replace("左键","射击").replace("Q / 右键","点按").replace("右键","闪身").replace("空格","跳跃").replace("Shift","冲刺")
	var w=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var pos=Vector2(x-(w*.5 if align==0 else (w if align>0 else 0.)),y).round()
	if edge>0:_dest.draw_string_outline(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,Color(.012,.026,.037,.7*col.a))
	_dest.draw_string(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
	return w
func line(x,y,xx,yy,c,w=1.):
	_dest.draw_line(Vector2(x,y),Vector2(xx,yy),c,w,true)
func shade(x,y,w,h,c1,c2,vertical=false):
	var margin=extent()
	if x==0:
		x-=margin.x;w+=margin.x
		if w>=1600:w+=margin.x
	if y==0:y-=margin.y;h+=margin.y
	if y+h>=899.:h+=margin.y
	_dest.draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),PackedColorArray([c1,c1,c2,c2] if vertical else [c1,c2,c2,c1]))
func lozenge(x,y,r,c,l=1.,fill=false):
	var a=PackedVector2Array([Vector2(x-r*l,y),Vector2(x,y-r),Vector2(x+r*l,y),Vector2(x,y+r),Vector2(x-r*l,y)])
	if fill:_dest.draw_colored_polygon(a,c)
	else:_dest.draw_polyline(a,c,1.37,true)
func badge(origin,r,col,style=false):
	var k=5
	for j in k:
		var pts=PackedVector2Array()
		var dir=Vector2.UP.rotated((j-2)*.582)
		var right=dir.orthogonal()
		for i in 19:
			var a=TAU*i/18.
			pts.append(origin+dir*r*(1.-cos(a))*.49+right*r*sin(a)*.176)
		if style:_dest.draw_colored_polygon(pts,Color(col,col.a*.12))
		_dest.draw_polyline(pts,col,1.64,true)
	_dest.draw_arc(origin+Vector2.UP*r*.383,r*.447,.65,PI-.65,30,col,1.73,true)
func tag(s,x,y,factor=1.):
	var pos=Vector2(x,y)
	_dest.draw_colored_polygon(PackedVector2Array([pos,pos+Vector2(32,-1),pos+Vector2(31,37),pos+Vector2(-1,36)]),Color(RUBY,factor*.95))
	_dest.draw_rect(Rect2(pos+Vector2(2,2),Vector2(28,32)),Color(CREAM,factor*.78),false,1.)
	txt(ink,s,x+16,y+27,25,Color(CREAM,factor))
func motif(cx,cy,r,k=1.):
	var point=Vector2(cx,cy)
	_dest.draw_circle(point,r,Color(QUIET,k*.94),true,-1.,true)
	_dest.draw_arc(point,r+.65,0.,TAU,96,Color(GOLD,k*.81),1.21,true)
	_dest.draw_arc(point,r-4,0.,TAU,96,Color(GOLD,k*.53),1.,true)
	badge(point+Vector2.DOWN*.41*r,r*1.04,Color(GOLD,k),true)
func wait_card():
	block(0,0,1600,900,Color("#071719"))
	for i in 6:_dest.draw_arc(S*.5,138.+i*51.,0.,TAU,94,Color(GOLD,.09-i*.014),1.4,true)
	motif(800,346,44)
	txt(ink,"白 莲 · 两 仪",800,487,62,CREAM)
	txt(small,"正在载入莲花池与校园场景",800,553,21,FAINT)
	txt(small,"奶蛙游厦工     /     沙盒挑战",800,819,19,Color(GOLD,.83))
func upper(b,on):
	if on<.001:return
	var w=610.
	var x=800.-w*.5;var y=82.
	var second=b.phase==2
	var limit=b.eclipse.MAXIMUM if second else b.MAX_HP
	var ratio=b.hp/float(limit)
	var open=smoothstep(4.98,6.21,b.clock)
	var amount=ratio*open
	var a=Color(GOLD,on)
	var dark=Color(QUIET,on*.94)
	txt(ink,"烬心魔丸" if second else "守池白莲",800,57,42,Color(CREAM,on),0,5)
	for j in [-1,1]:
		var l=800+j*113
		var n=800+j*191
		line(l,43,n,43,Color(GOLD,on*.661),1.41)
		lozenge(l,43,3.9,a,1.36,true)
		lozenge(n,43,3.,a)
	txt(small,"二 阶" if second else "一 阶",800-271,57,19,Color(GOLD,on),-1,4)
	txt(numerals,str(b.hp)+" / "+str(limit),x+w-4,59,20,Color(CREAM,on),1,4)
	block(x-3,y-11,w+6,22,dark)
	_dest.draw_rect(Rect2(x-2,y-10,w+4,20),Color(LINE,on*.906),false,1.3)
	block(x+2,y-7,w-4,14,Color(Color("#381c1a"),on))
	block(x+2,y-7,(w-4)*b.boss_ease*open,14,Color(LIGHT,on*.921))
	shade(x+2,y-7,(w-4)*amount,14,Color(Color("#e98054"),on),Color(Color("#b72d28"),on),true)
	block(x+2,y-7,(w-4)*amount,1.7,Color(Color("#ffd09b"),on*.967))
	for j in range(1,9):
		var p=x+w*j/8.
		line(p,y-8,p,y+8,Color(QUIET,on*.871),2.)
		lozenge(p,y+10,2.94,a,1.15,true)
	for j in [-1,1]:
		var corner=800+(w*.5+3)*j
		lozenge(corner,y,11.5,a,1.38,true);lozenge(corner,y,8.,dark,1.31,true)
		lozenge(corner,y,4.35,a,1.16,true)
		line(corner+17.*j,y,corner+57.*j,y,Color(GOLD,on*.71),1.58)
		lozenge(corner+58.*j,y,2.3,a,1.3,true)

func offset_ui(offset):
	var factor=minf(size.x/1600.,size.y/900.)
	_dest.draw_set_transform((size-S*factor)*.5+offset*factor,0.,Vector2.ONE*factor)
func hero_box(b,on):
	if on<.001:return
	if game.mobile:offset_ui(Vector2(0.,-547.))
	var health=b.life
	var value=clampf(health*.01,.0,1.)
	var hit=clampf((b.clock-b.hurt_time)*1.86,.0,1.)
	var bright=Color(MINT if health>30 else HOT,on)
	shade(0,739,389,144,Color(QUIET,.73*on),Color(QUIET,0.))
	var center=Vector2(86,811)
	_dest.draw_circle(center,44.,Color(QUIET,.925*on),true,-1.,true)
	_dest.draw_circle(center,38.,Color(CREAM,on),true,-1.,true)
	_dest.draw_arc(center,42.,0.,TAU,86,Color(GOLD,on*.98),1.76,true)
	_dest.draw_texture_rect(face,Rect2(center-Vector2(36.,36.),Vector2(72.,72.)),false,Color(LIGHT,on))
	txt(bold,str(game.player.avatar.avatars[game.player.avatar.index].label),145,803,23,Color(CREAM,on),-1,4)
	txt(numerals,str(health),342,804,33,Color(LIGHT,on),1,4)
	block(145,816,197,15,Color(QUIET,on))
	block(147,818,193.*minf(1.,b.health_ease),11,Color(CREAM,on))
	shade(147,818,193.*value,11,bright,Color(bright.darkened(.204),on),true)
	for j in range(1,4):block(147+193.*j/4.,817,1.6,13,Color(QUIET,.84*on))
	if hit<1.:
		txt(numerals,"−"+str(b.last_power),306,779-hit*33.,32,Color(HOT,1.-hit),0,4)
	if game.mobile:offset_ui(Vector2.ZERO)
func move_box(b,on):
	if b.moves.step<0 or on<.02:return
	var idx=b.moves.step
	var a=on
	var gold=Color(GOLD,a);var white=Color(LIGHT,a)
	if game.mobile:offset_ui(Vector2(.0,-498.))
	shade(1190,736,410,145,Color(QUIET,0.),Color(QUIET,a*.822))
	var x=1540.
	var num="一二三四五六七八"[idx]
	txt(ink,b.moves.NAMES[idx],x,795,41,white,1,4)
	txt(small,"第"+num+"式",x-182,791,21,gold,1,4)
	var hint=b.moves.HINTS[idx]
	var color=white
	# Recovery can be shorter than the previous dodge / hit label.
	# Keep the next telegraph visible throughout that handoff.
	if b.cadence.fast and b.selected<0 and b.cadence.next_move>=0 and b.elapsed_move>=b.cadence.last_end:
		hint="下招  ·  "+b.moves.NAMES[b.cadence.next_move]
		color=Color(MINT,on)
	elif b.clock-b.repel_time<1.08:hint="已触及屏障";color=Color(HOT,on)
	elif b.clock-b.dodge_time<.472:hint="避开";color=Color(MINT,on)
	elif b.clock-b.hurt_time<.69:hint="受到攻击   −"+str(b.last_power);color=Color(HOT,on)
	elif b.elapsed_move>=b.cadence.last_end:
		hint="莲瓣回收  ·  反击"
		color=Color(MINT,on)
	txt(small,hint,x,840,22,color,1,4)
	lozenge(1540,807,3.,gold,1.,true)
	for j in 8:lozenge(1302+11*j,751,3.6,gold if j==idx else Color(CREAM,on*.55),1.,j==idx)
	if game.mobile:offset_ui(Vector2.ZERO)
func moving_bar(b,on):
	if b.moves.step<0 or on<.02:return
	offset_ui(Vector2(.0,-498.))
	var t=b.moves.meter if b.moves.armed else .0
	var c=Color(HOT if t>.82 else GOLD,on)
	block(1295,806,244,3,Color(QUIET,on))
	block(1295,806,t*244,3,c)
	offset_ui(Vector2.ZERO)
func caption(s,k,y):
	if k<.007 or s.is_empty():return
	var w=ink.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
	var l=800.-w*.5
	var dark=Color(Color("#040e11"),.663*k)
	shade(l-107,y-39,86,56,Color(QUIET,0.),dark)
	shade(l+w+21,y-39,86,56,dark,Color(QUIET,0.))
	block(l-21,y-39,w+42,56,dark)
	txt(ink,s,800,y+1,32,Color(CREAM,k),0,3)
	for j in [-1,1]:
		var pt=800+(w*.5+31)*j
		lozenge(pt,y-10,3.17,Color(GOLD,k),1.36,true)
func title(b):
	var k=clampf((b.clock-3.29)/.76,0.,1.)*(1.-smoothstep(6.05,7.01,b.clock))
	if k>.003:
		var x=427.+26.*(1.-k)
		shade(0.,0.,501.,900.,Color(QUIET,k*.59),Color(QUIET,0.))
		line(x-64,191,x-64,637,Color(GOLD,k*.68),1.2)
		lozenge(x-64,192,4.,Color(GOLD,k),1.,true)
		lozenge(x-64,639,4.,Color(GOLD,k),1.,true)
		var v=["守","池","白","莲"]
		for j in 4:
			var a=k*smoothstep(3.292+j*.154,3.79+j*.154,b.clock)
			txt(ink,v[j],x,282+j*96+31.*(1.-a),91,Color(CREAM,a),0,4)
		tag("壹",x+52,532,k)
func shortcut(s,verb,x,y):
	var w=small.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+22.
	block(x,y-24,w,31,Color(QUIET,.76))
	_dest.draw_rect(Rect2(x,y-24,w,31),Color(LINE,.644),false,1.2)
	txt(small,s,x+w*.5,y,17,GOLD)
	var n=txt(small,verb,x+w+8,y,18,PEARL,-1,3)
	return w+n+32.
func controls():
	var b=game.boss
	if b.ended:return
	var coop=game.shared
	var label="同房挑战" if coop else "沙盒挑战"
	txt(small,label+"    /    "+("白莲" if b.phase==1 else "魔丸"),48,55,21,GOLD,-1,4)
	if not game.mobile:
		var keys="左键  射击      右键  瞄准" if b.phase==1 else "左键  射击      Q  闪身"
		txt(small,keys+"      Esc  菜单",1552,55,19,PEARL,1,4)
	if coop:
		var j=0
		for i in range(4):
			if i==game.game.room.seat or not game.party.has(i):continue
			var life=int(game.party[i])
			var y=(91 if game.mobile else 105)+j*39
			var hue=MINT if life>30 else HOT
			block(48,y-24,247,33,Color(QUIET,.71))
			txt(small,"队友 %d"%(i+1),60,y,18,CREAM,-1)
			block(133,y-12,98,7,Color(LIGHT,.22))
			block(133,y-12,98*life*.01,7,hue)
			txt(small,str(life) if life>0 else "出局",281,y,17,hue,1)
			j+=1
		if Time.get_ticks_msec()-game.stamp>3000:txt(bold,"正在恢复连接",800,229,23,GOLD,0,3)
func options():
	block(0,0,1600,900,Color(QUIET,.68))
	block(464,228,672,427,Color(QUIET,.916))
	line(464,228,1136,228,GOLD,2.)
	txt(ink,"莲池结界" if game.shared else "已暂停",800,299,42,CREAM)
	var note="房间仍在战斗，队友可以继续挑战" if game.shared else "打破白莲后，瞄准魔丸金色的竖瞳"
	txt(small,note,800,354,23,GOLD)
	var keys="左侧移动     右侧拖动视角     按住射击" if game.mobile else "WASD  移动     Shift  疾跑     空格  跳跃"
	txt(small,keys,800,428,22,PEARL)
	txt(small,("白莲时按住瞄准，魔丸时点按闪身" if game.mobile else "左键  射击     右键  瞄准或闪身     Tab  雷达"),800,475,22,PEARL)
	var exit0="退出房间" if game.shared else "返回沙盒"
	txt(bold,("点按下方继续或"+exit0) if game.mobile else ("Esc  继续游戏          X  "+exit0),800,575,24,MINT)
func captured():
	shade(0,481,1600,217,Color(QUIET,0.),Color(QUIET,.72),true)
	shade(0,698,1600,178,Color(QUIET,.72),Color(QUIET,0.),true)
	txt(ink,game.DEFEAT,800,647,44,CREAM,0,5)
	txt(small,"观战中    ·    等待队友完成挑战",800,702,22,GOLD,0,3)
func epilogue(b):
	var on=smoothstep(1.87,2.58,b.since_end) if b.outcome=="clear" else smoothstep(.32,1.32,b.since_end)
	var won=b.outcome=="clear" and not game.dead
	if on<.005:return
	shade(0,0,1600,538,Color(QUIET,.86*on),Color(QUIET,0.),true)
	var y=166
	var reason="挑战成功  ·  破甲 %d 次"%b.eclipse.breaks if won else ("队友已击破魔丸" if b.outcome=="clear" else "挑战结束")
	txt(small,reason,800,y,22,Color(GOLD,on),0,3)
	txt(ink,"魔 丸 已 破" if won else game.DEFEAT,800,y+82,won_scale(won),Color(CREAM,on),0,4)
	for j in [-1,1]:
		line(800+j*119,y-6,800+j*221,y-6,Color(GOLD,on),1.4)
		lozenge(800+j*231,y-6,4.,Color(GOLD,on),1.,true)
	var aim=game.sight
	if aim.combat_shots>0:
		var label="核心命中   %d / %d      ·      命中率   %.1f%%"%[aim.on_target,aim.combat_shots,100.*aim.on_target/aim.combat_shots]
		txt(small,label,800,y+139,21,Color(PEARL,on),0,4)
	var ending="莲池已碎" if b.outcome=="clear" else "莲池即将复原"
	txt(small,ending+"   ·   %d 秒后返回沙盒"%maxi(1,ceili(game.END_LENGTH-b.since_end)),800,y+190,21,Color(GOLD,on),0,4)
func won_scale(won):
	return 58 if won else 53
func actor_mark(b):
	if b.moves.step!=7 or b.ended:return
	var height=game.player.position+Vector3.UP*1.712
	if game.cam.is_position_behind(height):return
	var center=game.cam.unproject_position(height)
	var k=minf(size.x/1600.,size.y/900.)
	center=(center-(size-S*k)*.5)/k
	if center.y<80. or center.y>880.:return
	var guarded=b.moves.saw_data.get("mix",.0)
	var ink0=Color(QUIET,.864*guarded)
	var light=Color(MINT,guarded)
	var p=center+Vector2.UP*21.
	var arrow=PackedVector2Array([p+Vector2(-12,-10),p,p+Vector2(12,-10)])
	_dest.draw_polyline(arrow,ink0,9.,true)
	_dest.draw_polyline(arrow,light,4.81,true)
	var delta=(b.core_body.position-b.to_local(game.player.position)).length()
	if delta<6.91:
		_dest.draw_arc(center+Vector2.DOWN*18.,29.,.0,TAU,48,ink0,4.,true)
		_dest.draw_arc(center+Vector2.DOWN*18.,29.,.0,TAU,48,light,1.68,true)
func crosshair(b):
	var s=game.sight
	if b.ended or not s.engaged:return
	var p=S*.5
	var on=clampf(s.mark/.19,0.,1.)
	var glance=clampf(s.spent/.24,.0,1.)
	var relax=1.-smoothstep(.0,.141,s.spark_age)
	var r=10.54-2.82*s.zoom+4.57*relax
	var hue=Color(LIGHT,.959)
	for j in 4:
		var v=U.rotated(j*PI*.5)
		_dest.draw_line(p+v*(r-2.2),p+v*(r+8.08),Color(QUIET,.832),4.,true)
		_dest.draw_line(p+v*(r-1.),p+v*(r+6.88),hue,1.91,true)
	_dest.draw_circle(p,3.37,Color(QUIET,.97),true,-1.,true)
	_dest.draw_circle(p,1.939,LIGHT,true,-1.,true)
	if on>0.:
		for j in 4:
			var v=U.rotated(PI*.5*j+PI*.25)
			var x=13.+8.*(1.-on)
			_dest.draw_line(p+v*(x-2),p+v*(x+9.),Color(QUIET,on*.77),5.5,true)
			_dest.draw_line(p+v*x,p+v*(x+7.),Color(s.strike_color,sqrt(on)),3.,true)
	elif glance>.01:
		for j in 4:
			_dest.draw_arc(p,22.+5.*(1.-glance),j*PI*.5+.41,j*PI*.5+1.16,12,Color(s.strike_color,sqrt(glance)),2.17,true)
	if game.take_time-s.changed<1.46:
		var k=1.-smoothstep(1.,1.46,game.take_time-s.changed)
		block(718,517,164,38,Color(QUIET,.834*k))
		txt(small,"灵敏度    %d / %d"%[s.sensitivity+1,s.SENS.size()],800,543,19,Color(CREAM,k))
	if not b.active:return
	if b.phase==1 and b.clock<b.FIRST+.18:
		txt(small,"对准金色莲心   ·   左键开火",800,581,22,CREAM,0,4)
	elif b.phase==2 and b.eclipse.age<b.eclipse.first+.18:
		txt(small,"击中金色竖瞳",800,581,22,CREAM,0,4)
	elif s.spent>0. and s.last_hit in ["false","mirror"]:
		txt(small,"幻象" if s.last_hit=="false" else "反射",800,527,22,Color(s.strike_color,minf(1.,glance*2.)),0,4)

# The inset only communicates ground hazards. It never changes aim or selects
# a damage target. Up is always forward relative to the current free view.
var compass=Transform2D.IDENTITY
var centre=Vector2.ZERO
var metres=0.
func on_floor(p):
	return compass*Vector2(p.x,p.z)
func floor_ring(p,r,c,w=1.79):
	_dest.draw_arc(on_floor(p),r*metres,0.,TAU,59,c,w,true)
func danger(a,z,r,tone):
	var start=on_floor(a);var end=on_floor(z)
	_dest.draw_line(start,end,Color(tone,.271),maxf(2.,2.*r*metres),true)
	_dest.draw_line(start,end,Color(tone,.844),1.78,true)
func dial_background():
	var radius=68.
	centre=Vector2(60.+radius,526.-radius)
	var amber=Color(GOLD,.763)
	_dest.draw_circle(centre,radius+9.,Color(QUIET,.715),true,-1.,true)
	_dest.draw_arc(centre,radius+4.,.0,TAU,83,Color(LINE,.61),1.52,true)
	_dest.draw_arc(centre,radius,.0,TAU,83,Color(LINE,.31),1.59,true)
	_dest.draw_arc(centre,radius*.618,.0,TAU,83,Color(LIGHT,.176),1.,true)
	for j in 16:
		var d=U.rotated(j*PI/8.)
		_dest.draw_line(centre+d*(radius-1),centre+d*(radius-(10 if j%4==0 else 5)),amber,1.515,true)
func compass_box(b):
	if not game.sight.engaged or not b.active or b.ended:return
	var radius=68. if game.mobile else (139. if game.high else 82.)
	centre=Vector2(60.+radius,526.-radius) if game.mobile else Vector2(56.+radius,720.-radius)
	metres=radius/b.RADIUS
	var v=b.global_basis.inverse()*game.sight.cam.global_basis.x
	var yaw=-atan2(v.z,v.x)
	compass=Transform2D(yaw,centre).scaled_local(Vector2.ONE*metres)
	var at=on_floor(b.to_local(game.player.position))
	var amber=Color(GOLD,.763)
	var hurt=Color(HOT,.958)
	var safe=Color(MINT,.884)
	var m=b.moves
	if b.phase==1:
		match m.step:
			0:
				for p in m.alerts:floor_ring(p,2.26,hurt)
			1:
				for j in 2:
					var t=m.time-j*2.11
					if t>.09 and t<3.53:floor_ring(Vector3.ZERO,minf(4.+6.87*maxf(.0,t-1.116),b.RADIUS+.43),amber if j==1 else Color.CYAN,2.81)
			2:
				for j in 2:
					var t=m.time-1.96*j
					if t<.09 or t>2.26:continue
					var p=m.anchors.get(j,m.here)
					for sign_dir in [1.,-1.]:
						var axis=m.plane(p).normalized().rotated(Vector3.UP,.765*sign_dir+(.247 if j else .0))
						danger(p-axis*8.24,p+axis*8.24,1.342,HOT)
			3:
				if m.anchors.has(0) and m.time<4.45:
					var p=on_floor(m.anchors[0])
					var dir=on_floor(m.gap)-centre
					var size0=metres*maxf(.2,6.08*(1.-smoothstep(2.16,4.35,m.time)))
					_dest.draw_arc(p,size0,dir.angle()+m.gap_width,dir.angle()+TAU-m.gap_width,46,hurt,2.663,true)
					_dest.draw_line(p,p+dir*6.5,safe,3.25,true)
					_dest.draw_circle(p+dir*6.5,4.47,safe,true,-1.,true)
			4:
				for j in m.anchors:
					if m.time-j*1.435>1.821:continue
					for k in 7:
						var p=m.anchors[j]+(m.circle((k-1)*TAU/6.+.617*j+.43)*3.21 if k else Vector3.ZERO)
						floor_ring(p,1.58,hurt,1.421)
			5:
				if m.beam_ready and m.time<m.BEAM_STOP:
					danger(m.beam_origin,m.beam_tip,m.BEAM_RADIUS,HOT if m.beam_active else GOLD)
					floor_ring(m.beam_ground,m.BEAM_RADIUS,hurt,2.44)
			6:
				for j in m.pursuit:
					if m.status.has("p%d"%j):continue
					var data=m.pursuit[j]
					var a=on_floor(data.tip)
					if data.lock!=null:floor_ring(data.lock,1.23,hurt)
					_dest.draw_circle(a,3.3,hurt,true,-1.,true)
			7:
				if not m.saw_data.is_empty():
					for j in m.saw_data.aim.size():
						var t=m.time-m.DASHES[j]
						if t>-.94 and t<m.TRAVEL[j]:
							danger(m.saw_data.lane[j],m.saw_data.lane[j+1],m.SAW_R,HOT)
		var p=on_floor(b.garden.hub.position)
		_dest.draw_circle(p,4.34,GOLD,true,-1.,true)
	else:
		var kit=b.eclipse.kit
		if kit.index==3:
			for j in kit.collecting.size():
				if kit.fired.has(j):continue
				var p=on_floor(kit.collecting[j])
				_dest.draw_line(at,p,Color(MINT,.38),1.16,true)
				_dest.draw_circle(p,5.133,safe,true,-1.,true)
				_dest.draw_arc(p,8.439,.0,TAU,23,safe,1.31,true)
		elif kit.index==7:
			_dest.draw_circle(centre,metres*8.,Color(HOT,.265),true,-1.,true)
			floor_ring(Vector3.ZERO,8.,hurt)
		var p=on_floor(b.eclipse.point)
		_dest.draw_circle(p,4.28,amber,true,-1.,true)
		if kit.picking():
			for decoy in kit.art.doubles:
				if decoy.visible:_dest.draw_circle(on_floor(decoy.center),4.28,amber,true,-1.,true)
	for side in [-1.,1.]:
		_dest.draw_line(at,at+Vector2(16.*side,-22.),Color(MINT,.539),1.336,true)
	_dest.draw_circle(at,7.771,Color(QUIET,.92),true,-1.,true)
	_dest.draw_colored_polygon(PackedVector2Array([at+U*10.,at+Vector2(-6.62,6.),at+U*.54,at+Vector2(6.62,6.)]),MINT)

func _draw():
	_dest=self
	_layers_used=false
	_base_layer()
	if not _layers_used:
		for key in _panels:_off(key)
func _base_layer():
	var factor=minf(size.x/1600.,size.y/900.)
	_dest.draw_set_transform((size-S*factor)*.5,0.,Vector2.ONE*factor)
	if not game.running:
		wait_card();return
	if game.paused:
		options();return
	var b=game.boss
	if game.waiting:
		_dest.draw_texture_rect(vignette,Rect2(-extent(),S+2.*extent()),false,Color(QUIET,.76))
		var wait_count=int(game.latest.get("preparing",0))
		var faint=.55+.42*cos(Time.get_ticks_msec()*.004)
		var msg="结界将启" if wait_count==0 else "等待同伴就绪   ·   %d 人"%wait_count
		shade(0.,490.,1600.,415.,Color(QUIET,0.),Color(QUIET,.85),true)
		txt(ink,"莲 池 异 动",800,672,45,CREAM,0,4)
		txt(small,msg,800,727,24,Color(PEARL,.94),0,3)
		for side in [-1,1]:
			line(800+side*154,655,800+side*240,655,Color(GOLD,faint),1.6)
			lozenge(800+side*148,655,5.,Color(GOLD,faint),1.,true)
		return
	var t=b.clock
	var combat=smoothstep(4.92,5.718,t)*(1.-smoothstep(.09,1.14,b.since_end))
	if b.phase==2:combat*=smoothstep(4.188,5.483,b.eclipse.age)
	var hit=1.-smoothstep(.0,.531,b.clock-b.hurt_time)
	var repel=1.-smoothstep(.0,.53,b.clock-b.repel_time)
	var nova=1.-smoothstep(.0,.313,t-2.053) if t>=2.053 else 0.
	var color=Color(QUIET,.47+.43*combat)
	color=color.lerp(Color("#cd310f"),hit).lerp(Color("#4298ba"),repel)
	_dest.draw_texture_rect(vignette,Rect2(-extent(),S+2.*extent()),false,color)
	if nova>.0:block(0.,0.,1600.,900.,Color(CREAM,nova*.344))
	if game.cinematic_mode:return
	shade(0.,0.,1600.,163.,Color(QUIET,.59*combat),Color(QUIET,0.),true)
	shade(0.,718.,1600.,182.,Color(QUIET,0.),Color(QUIET,.53*combat),true)
	if not game.film:controls()
	if not b.active:
		if game.manual:crosshair(b)
		return
	if b.phase==1:title(b)
	else:ember_title(b.eclipse)
	_layers_used=true
	var hero_on=smoothstep(.02,.646,t)*(1.-smoothstep(.032,1.,b.since_end))
	if not (game.film and game.detail and game.duration<10.):
		_fill("upper",[size,b.phase,b.hp,b.boss_ease,smoothstep(4.98,6.21,b.clock),combat],combat)
		_fill("hero",[size,b.life,b.health_ease,clampf((b.clock-b.hurt_time)*1.86,.0,1.),b.last_power,face,hero_on],hero_on)
	else:
		_off("upper")
		_off("hero")
	if b.phase==1 and b.moves.step>=0:
		var step=b.moves.step
		_fill("labels",[size,step,combat,b.cadence.fast,b.selected,b.cadence.next_move,b.elapsed_move>=b.cadence.last_end,b.clock-b.repel_time<1.08,b.clock-b.dodge_time<.472,b.clock-b.hurt_time<.69,b.last_power],combat)
	else:_off("labels")
	if game.sight.engaged and not b.ended:
		_fill("dial",[size],1.)
		var s=game.sight
		_fill("cross",[size,s.zoom,clampf(s.mark/.19,0.,1.),clampf(s.spent/.24,0.,1.),smoothstep(.0,.141,s.spark_age),s.strike_color],1.)
	else:
		_off("dial")
		_off("cross")
	_fill("motion",null,combat)
	_fill("overlay",null,combat)

var _dest:CanvasItem
var _panels={}
var _layers_used=false
func _create_layers():
	for key in ["upper","hero","labels","dial","motion","cross","overlay"]:
		var item=Node2D.new()
		add_child(item)
		item.hide()
		_panels[key]=[item,null,0.]
		item.draw.connect(_paint_layer.bind(key))
func _off(key):
	var a=_panels[key]
	if a[0].visible:a[0].hide()
	a[1]=null
func _fill(key,stamp,amount):
	var a=_panels[key]
	if stamp!=null and stamp==a[1] and a[0].visible:return
	a[1]=stamp;a[2]=amount
	if not a[0].visible:a[0].show()
	a[0].queue_redraw()
func _paint_layer(key):
	if not game or not game.running or not _layers_used:return
	var b=game.boss
	var rec=_panels[key]
	var combat=rec[2]
	_dest=rec[0]
	offset_ui(Vector2.ZERO)
	match key:
		"upper":upper(b,combat)
		"hero":hero_box(b,combat)
		"labels":move_box(b,combat)
		"dial":dial_background()
		"motion":dynamic_layer(b,combat)
		"cross":crosshair(b)
		"overlay":overlay_layer(b)
	_dest=self
func dynamic_layer(b,combat):
	if b.phase==2:armor(b.eclipse,combat)
	if b.phase==1:
		moving_bar(b,combat)
		if not game.sight.engaged and not game.dead:actor_mark(b)
	else:
		ember_box(b,combat)
		if not game.sight.engaged and not game.dead:sun_marker(b)
	if game.sight.engaged:
		compass_box(b)
func overlay_layer(b):
	if b.ended:epilogue(b)
	elif game.dead:captured()
	if game.music.phrase!="":
		var elapsed=game.music.clock-game.music.latest
		var rem=game.music.speaker_until-game.music.clock
		caption(game.music.phrase,minf(smoothstep(.0,.117,elapsed),smoothstep(.0,.166,rem)),848)
	if game.film and game.take_time>game.duration-.571:
		block(0,0,1600,900,Color(QUIET,smoothstep(game.duration-.57,game.duration-.04,game.take_time)))
func ember_title(e):
	var t=e.age
	var fade=smoothstep(3.672,4.278,t)*(1.-smoothstep(5.249,6.126,t))
	if fade<.003:return
	var y=696.-19.*smoothstep(3.714,5.892,t)
	shade(433,y-136,367,185,Color(QUIET,0.),Color(QUIET,.611*fade))
	shade(800,y-136,367,185,Color(QUIET,.611*fade),Color(QUIET,0.))
	txt(small,"第 二 阶 段",800,y-74,21,Color(GOLD,fade),0,4)
	txt(ink,"烬 心 魔 丸",800,y+9.,65,Color(CREAM,fade),0,5)
	for k in [-1,1]:
		lozenge(800+k*103,y-81,4.,Color(HOT,fade),1.5,true)
		line(800+k*113,y-81,800+k*(113.+130.*fade),y-81,Color(GOLD,.84*fade),1.38)
func armor(e,a):
	if a<.002:return
	var t=e.age-e.last_break
	var broken=t<e.BONUS
	var f=(1.-t/e.BONUS) if broken else e.stagger/1530.
	var tint=Color(MINT if broken else GOLD,a)
	for i in 3:
		var x=499+i*125
		block(x-1,105,123,10,Color(QUIET,.936*a))
		block(x,107,121,5,Color(CREAM,.254*a))
		block(x,107,121*clampf(f*3.-i,0.,1.),5,tint)
	txt(small,("破甲  ·  双倍伤害  %.1f 秒"%(e.BONUS-t)) if broken else ("怒意  ·  " if e.marker.has("rage") else "")+"破甲  "+str(int(f*100.))+"%",1100,117,18,tint,1,4)
func ember_box(b,on):
	var e=b.eclipse
	var m=e.kit
	if m.index<0 or on<.02:return
	var key=m.index
	var tone=Color(GOLD,on)
	var white=Color(LIGHT,on)
	var y=795.
	if game.mobile:offset_ui(Vector2(.0,-498.))
	shade(1137,730,463,154,Color(QUIET,0.),Color(QUIET,on*.878))
	txt(ink,m.TITLE[key],1540,y,41,white,1,4)
	txt(small,"第"+"一二三四五六七八"[key]+"式",1356,y-4,21,tone,1,4)
	var action=m.hint
	var tint=Color(m.tint,on)
	var message=m.prompt
	var keycap=m.button
	var portion=m.warning
	var relay=e.elapsed>=m.END[key] and e.deck.next_move>=0
	if relay:
		action="下招  ·  "+m.TITLE[e.deck.next_move]
		message="";tint=Color(MINT,on)
	elif m.time-m.fb_age<.641:
		action=m.feedback;tint=Color(m.fb_tint,on)
	elif b.clock-b.hurt_time<.382:
		action="受击   −"+str(b.last_power);tint=Color(HOT,on)
	txt(small,action,1540,840,21,tint,1,4)
	block(1295,806,244,3.6,Color(QUIET,on))
	block(1295,806,portion*244,3.6,Color(m.tint,on))
	lozenge(1540,808,3.,tone,1.,true)
	for i in m.action_total:
		var p=1300+13*i
		var earned=i<m.action_done
		var err=i>=m.action_total-m.action_missed
		lozenge(p,761,4.,Color(MINT if earned else (HOT if err else GOLD),on),1.2,earned or err)
	if game.mobile:offset_ui(Vector2.ZERO)
	if message!="" and not b.ended:
		var a=on*smoothstep(.0,.153,e.elapsed)
		var h=164.
		var hue=Color(m.tint,a)
		var key_w=maxf(78.,bold.get_string_size(keycap,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+33.)
		var label_w=small.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+45.
		var x=800.-(key_w+label_w)*.5
		block(x-3,h-34,key_w+label_w+6,49,Color(QUIET,.761*a))
		block(x,h-31,key_w,43,hue)
		txt(bold,keycap,x+key_w*.5,h-1,21,Color(QUIET,a))
		txt(small,message,x+key_w+label_w*.5,h-1,22,Color(CREAM,a),0,2)
		block(x+key_w,h+10,label_w*portion,2,hue)
		if key==6:
			var p=800.-129.
			var phase=clampf((m.time-m.BEATS[mini(2,int(maxf(.0,m.time-.421)/1.667))])/1.151,-1.,1.)
			block(p,191,258,7,Color(QUIET,.889*a))
			block(770,191,60,7,Color(MINT,a))
			lozenge(800+129.*phase,194,6.68,Color(LIGHT,a),1.,true)
	if game.manual:
		var remaining=maxf(0.,e.DODGE-e.age+e.launch)
		var ready=remaining<=.001
		var k=Color(MINT if ready else CREAM,on)
		var label="Q / 右键   闪身"+("" if ready else "   %.1f 秒"%remaining)
		if key==6:
			label="Q / 右键   格挡";remaining=.0;k=Color(MINT,on)
		if game.mobile:offset_ui(Vector2(.0,-547.))
		txt(small,label,145,864,19,k,-1,4)
		block(146,836,194.*(1.-remaining/e.DODGE),2.91,k)
		if game.mobile:offset_ui(Vector2.ZERO)
func sun_marker(b):
	if b.ended or b.turn<0:return
	var key=b.eclipse.kit.index
	if key not in [0,3,4,7] and not game.high:return
	var p=game.player.position+Vector3.UP*1.873
	if game.cam.is_position_behind(p):return
	var center=game.cam.unproject_position(p)
	var k=minf(size.x/1600.,size.y/900.)
	center=(center-(size-S*k)*.5)/k
	if center.y<123. or center.y>852.:return
	var s=center+Vector2.UP*14.
	var arrow=PackedVector2Array([s+Vector2(-10,-8),s,s+Vector2(10,-8)])
	_dest.draw_polyline(arrow,Color(QUIET,.833),7.87,true)
	_dest.draw_polyline(arrow,Color(MINT,.954),3.91,true)

static func desktop_faces():
	return [
		desktop_face(["KaiTi","STKaiti","Microsoft YaHei"],600),
		desktop_face(["Microsoft YaHei UI","Microsoft YaHei","SimHei"],500),
		desktop_face(["Microsoft YaHei UI","Microsoft YaHei","SimHei"],700),
		desktop_face(["Bahnschrift","Arial"],600),
	]

var refresh_pending=false
func refresh_on_frame():
	refresh_pending=true
func _process(_dt):
	if refresh_pending:
		refresh_pending=false
		if visible:queue_redraw()
