extends Control
# A transparent, safe-area aware pad separate from the in-world camera.
const INK=Color("#0b2d2e")
const MINT=Color("#94f5cf")
const GOLD=Color("#ffda76")
const IV=Color("#fffdec")
const SOFT=Color("#c1ded8")
const BG=Color("#0f2929cc")
const SHEET=Color("#0c2526fa")
const STROKE=Color("#e2fff647")
var ctrl
var factor=1.
var offset=Vector2.ZERO
var buttons=[]
var styles={}
var title
var regular
var left=38.
var right=1562.
var last_safe=Vector2.ZERO
var safe=Rect2()
var id=""
func bind_to(controller):
	ctrl=controller
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	title=ctrl.g.ui.bold;regular=ctrl.g.ui.font
func screen_to_view(p):return (p-offset)/factor
func target(p):
	if id!=ctrl.state_id()+ctrl.menu:return ""
	for row in buttons:
		if row[0].has_point(p):return row[1]
	return ""
func box(x,y,w,h,color,r=17,border=Color.TRANSPARENT):
	var key=color.to_html()+str(r)+border.to_html()
	if not styles.has(key):
		var b=StyleBoxFlat.new()
		b.bg_color=color;b.set_corner_radius_all(roundi(r))
		b.border_color=border;b.set_border_width_all(1 if border.a>0. else 0)
		b.anti_aliasing=true
		styles[key]=b
	draw_style_box(styles[key],Rect2(x,y,w,h))
func txt(s,x,y,px=25,tone=IV,centre=true,bold=true):
	var f=title if bold else regular
	var label=str(s)
	var w=f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var spot=Vector2(round(x-w*.5 if centre else x),round(y+(f.get_ascent(px)-f.get_descent(px))*.5))
	draw_string(f,spot,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)
func btn(cmd,label,x,y,w=133.,h=79.,tone=0,px=25,r=17):
	var held=cmd in ctrl.active.values()
	var tint=MINT if held else [BG,GOLD,MINT,Color("#315054e8"),Color("#e5a28d")][tone]
	var color=INK if held or tone in [1,2,4] else IV
	box(x,y,w,h,tint,r,STROKE)
	txt(label,x+w*.5,y+h*.5,px,color)
	buttons.append([Rect2(x,y,w,h),cmd])
func disc(cmd,title0,cx,cy,d=119.,tone=0,px=27):
	btn(cmd,title0,cx-d*.5,cy-d*.5,d,d,tone,px,d*.5)
func _draw():
	if not ctrl or not ctrl.g or not ctrl.g.loaded:return
	buttons.clear()
	var g=ctrl.g
	id=ctrl.state_id()+ctrl.menu
	if size.x<1 or size.y<1:return
	factor=minf(size.x/1600.,size.y/900.)
	offset=(size-Vector2(1600,900)*factor)*.5
	draw_set_transform(offset,0.,Vector2.ONE*factor)
	if last_safe!=size:
		last_safe=size
		var rest=offset.x/factor
		left=42.-rest;right=1558.+rest
		if OS.has_feature("android"):
			var px=DisplayServer.screen_get_size()
			safe=Rect2(DisplayServer.get_display_safe_area())
			if px.x>0 and safe.size.x>0:
				var ratio=size.x/factor/px.x
				left+=maxf(0.,safe.position.x*ratio-14.)
				right-=maxf(0.,(px.x-safe.end.x)*ratio-14.)
	if ctrl.menu=="keypad":keypad();return
	if not g.lotus.running and g.show!="":return
	if ctrl.menu!="":drawer(g);return
	if g.lotus.running:
		var b=g.lotus
		if b.paused:
			btn("lotus/menu","继续",814,629,254,85,2)
			btn("lotus/exit","退出房间" if g.room.active else "返回沙盒",531,629,254,85)
			return
		btn("lotus/menu","暂停",right-124,176,124,74)
		if b.dead or b.boss.ended:return
		joystick()
		disc("fire","发射",right-146,644,169,1,32)
		disc("jump","跳跃",right-74,807,116)
		if b.boss.phase==2:disc("lotus/dash","闪身",right-319,704,125,2)
		else:disc("aim","瞄准",right-319,704,125)
		disc("fast","跑",left+405,757,112)
		return
	if g.battle.in_mode:
		battle(g);return
	var m=g.player.mode
	var playing=g.arena.enabled
	var place=g.route.near_name
	if g.route.on_gate_apron(g.player.position):place=g.route.spots[g.route.GATE].title
	elif not g.campus.city.inside(g.player.position):place=g.campus.city.street.left(10) if g.campus.city.street!="" else "集美 · 校外"
	var status="沙盒   "+str(g.arena.atlas.broken+g.arena.broken_crates)+" 块   "+str(g.campus.fallen_trees.size())+" 株" if playing else "已打卡   "+str(g.route.gains.size())+" / "+str(g.route.total)
	box(left,32,345,102,BG,23,STROKE)
	txt("图",left+55,81,33,MINT)
	draw_line(Vector2(left+99,55),Vector2(left+99,111),STROKE,2)
	txt(place.left(9),left+120,64,25,IV,false)
	txt(status,left+120,103,19,MINT,false,false)
	buttons.append([Rect2(left,32,345,102),"map"])
	btn("tools","更多",right-397,39,120,79)
	btn("camera","视角",right-263,39,120,79)
	btn("pause","暂停",right-129,39,129,79)
	joystick()
	btn("modes",["步行","跑车","推土机","滑翔翼","夜鸢"][m]+"  ·  换乘",552,776,241,89,0,26,27)
	if playing:
		btn("weapons",["火箭筒","连发冲击炮","重力榴弹炮"][g.arena.weapon]+"  ›",807,776,242,89,3,25,27)
		disc("fire","投放" if m==4 else "发射",right-143,625,159,1,31)
		disc("aim","俯视" if m==4 else "瞄准",right-317,672,118)
	elif m==0:
		btn("life","校园生活",807,776,242,89,2,26,27)
		if g.life.here!="" or g.life.seats.enabled or g.life.track.active:
			var action=g.life.action_label()
			btn("use",action.left(9) if action!="" else "互动",right-315,517,304,90,2,26)
		if g.life.seats.enabled:
			btn("left","左",right-350,665,94,76)
			btn("right","右",right-238,665,94,76)
			btn("up","上",right-350,755,94,76)
			btn("down","下",right-238,755,94,76)
	else:
		btn("map","查看地图",807,776,242,89,0,26,27)
	disc("fast","跑" if m==0 else "加速",left+406,753,115)
	if m==0:
		disc("jump","起身" if g.life.seats.enabled else "跳跃",right-74,798,121,0 if playing else 1)
	elif m in [1,2]:
		disc("brake","刹车",right-77,796,121,0 if playing else 1)
		if m==2:disc("blade","铲斗",right-226,796,115)
	elif m==3:
		disc("rise","上升",right-218,798,120,0 if playing else 2)
		disc("descend","下降",right-74,798,120)
	else:
		disc("brake","刹车",right-71,798,112)
		if playing:disc("gun","机枪",right-209,798,117,2)
		disc("yaw-","左舵",left+343,521,109)
		disc("yaw+","右舵",left+467,521,109)
		disc("free","环视",right-83,445,107)
func joystick():
	var centre=ctrl.origin if ctrl.thumb>=0 else Vector2(left+180,682)
	draw_circle(centre,131.,Color("#0c232753"),true,-1.,true)
	draw_arc(centre,129.,0.,TAU,80,Color("#e8fffbae"),2.5,true)
	for i in 4:
		var a=Vector2.from_angle(PI*.5*i)
		draw_line(centre+a*99.,centre+a*114.,STROKE,4.,true)
	var p=centre+Vector2(ctrl.stick.x,-ctrl.stick.y)*85.
	draw_circle(p,52.,Color("#d3fff294") if ctrl.thumb>=0 else Color("#e0fff981"),true,-1.,true)
	draw_arc(p,53.,0.,TAU,60,IV,2.,true)
func battle(g):
	var b=g.battle
	btn("score","战绩",right-387,239,116,76)
	btn("map","地图",right-259,239,116,76)
	btn("pause","暂停",right-129,239,129,76)
	if b.watching:btn("watch","切换观战",right-245,648,240,84,2);return
	if not b.active:return
	joystick()
	if b.last_car>=0:
		disc("brake","刹车",right-238,622)
		disc("loot","下车",right-83,618,133,1)
		return
	disc("fire","开火",right-132,579,156,1,32)
	disc("aim","瞄准",right-315,560,122)
	disc("jump","跳跃",right-65,395,113)
	disc("loot","拾取",right-463,640,115,2)
	btn("swap","切枪",870,790,122)
	btn("med","治疗",730,790,122)
	btn("inspect","检视",590,790,122)
	disc("reload","换弹",right-280,698,118)
	disc("fast","跑",left+402,662,115)
func drawer(g):
	var mode=g.player.mode
	var riding=ctrl.menu=="modes"
	var weapons=ctrl.menu=="weapons"
	draw_rect(Rect2(-1200,-900,4000,2700),Color("#05131c54"))
	var list=[]
	var heading="选择载具" if riding else "更换装备" if weapons else "快捷操作"
	if riding:
		list=[["walk","步行"],["car","跑车"],["dozer","推土机"],["wing","滑翔翼"],["plane","夜鸢"],["runway","从跑道起飞"],["land","进近着陆"]]
	elif weapons:list=[["wep0","火箭筒"],["wep1","连发冲击炮"],["wep2","重力弹"]]
	else:
		list=[["actor","换角色"],["time","切换时段"],["weather","天气"],["recover","脱困" if mode!=4 else "起落架"],["tour","场景导览"],["next","下一地点"]]
		if not g.room.active:list.append(["mode","切到漫游" if g.arena.enabled else "破坏沙盒"])
		if g.arena.enabled:list.append(["slow","恢复速度" if g.slow_motion else "慢动作"])
		elif mode==0:list.append_array([["eat","用餐"],["read","读书"],["chat","交谈"]])
		if mode in [1,2]:list.append(["light","车灯"])
		if mode==4:list.append(["blade","调节襟翼"])
	var top=450.-(211.+ceilf(list.size()/3.)*108.)*.5
	box(301,top,998,211.+ceilf(list.size()/3.)*108.,SHEET,31,STROKE)
	txt(heading,365,top+79,38,IV,false)
	btn("close","返回",1102,top+44,136,73)
	for i in list.size():
		var on=riding and mode==i or weapons and g.arena.weapon==i
		btn(list[i][0],list[i][1],360+299*(i%3),top+157+108*int(i/3),280,93,2 if on else 3,27)
func keypad():
	draw_rect(Rect2(-1200,-900,4000,2700),Color("#0613149c"))
	box(236,74,1128,752,SHEET,26,STROKE)
	txt("对战房间码" if ctrl.code_br else "联机房间码",298,153,33,IV,false)
	btn("close","取消",1147,118,150,72,3)
	box(296,213,997,91,Color("#1d4041"),14,STROKE)
	txt(ctrl.entry if ctrl.entry!="" else "输入房间码",795,257,38,MINT)
	var letters="23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
	for i in letters.length():
		btn("ch/"+letters[i],letters[i],297+126*(i%8),334+84*int(i/8),114,74,3,30)
	btn("erase","退格",296,695,188,83)
	btn("clear","清空",497,695,173,83)
	btn("paste","粘贴",681,695,214,83)
	btn("confirm","确定",909,695,386,83,1)
