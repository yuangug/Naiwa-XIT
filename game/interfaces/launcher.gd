extends RefCounted
# Same 1600 x 900 logical coordinates as the HUD. Overlays exclusively own input.
const IV=Color("#fffbed")
const DARK=Color("#102f2b")
const SUN=Color("#ffd15b")
const MINT=Color("#90edcf")
const MUTED=Color("#bfdbd3")
const LINE=Color(1,1,1,.16)
const GLASS=Color(.025,.102,.096,.84)
const LIT=Color("#27574e")
const PILLS=["漫游导览","校外路网","A 餐厅","怀德与图书馆","友达与学生街","一号场与音乐港"]
const KEYS=["I","J","F4","F9","F10","F12"]
const PLACES=["tour","city","foodside","district","live_street","campus_trail"]
var ui
var g
var update
func setup(u,game):
	ui=u;g=game;update=game.updates

func icon(k,x,y,c,w=2.3):
	match k:
		"cross":
			ui.line([x-7,y-7],[x+7,y+7],c,w);ui.line([x-7,y+7],[x+7,y-7],c,w)
		"sound":
			var pts=[[-10,-4],[-6,-4],[0,-9],[0,9],[-6,4],[-10,4],[-10,-4]]
			for i in 6:ui.line([x+pts[i][0],y+pts[i][1]],[x+pts[i+1][0],y+pts[i+1][1]],c,w)
			if g.sound.muted:
				ui.line([x+5,y-4],[x+13,y+4],c,w);ui.line([x+5,y+4],[x+13,y-4],c,w)
			else:
				ui.draw_arc(Vector2(x,y),6.0,-.75,.75,13,c,2.,true)
				ui.draw_arc(Vector2(x,y),11.,-.74,.74,18,c,2.,true)
		"refresh":
			ui.arc(x,y,9,c,w,.81,-.24)
			ui.line([x+8,y-12],[x+8,y-3],c,w);ui.line([x+8,y-3],[x-1,y-3],c,w)
		"download":
			ui.line([x,y-11],[x,y+3],c,w)
			ui.line([x-6,y-3],[x,y+3],c,w);ui.line([x+6,y-3],[x,y+3],c,w)
			ui.line([x-9,y+9],[x+9,y+9],c,w)
			ui.line([x-9,y+9],[x-9,y+5],c,w);ui.line([x+9,y+9],[x+9,y+5],c,w)
		"check":
			ui.line([x-6,y],[x-1,y+5],c,w);ui.line([x-1,y+5],[x+7,y-5],c,w)
		"out":
			ui.line([x-6,y+6],[x+6,y-6],c,w);ui.line([x-4,y-6],[x+6,y-6],c,w);ui.line([x+6,y+4],[x+6,y-6],c,w)
		"friends":
			ui.arc(x-3,y-6,4.5,c,2.2)
			ui.arc(x-3,y+10,8,c,2.2,.5,PI)
			ui.draw_arc(Vector2(x+4,y-6),4.5,-1.45,1.48,15,c,2.2,true)
			ui.draw_arc(Vector2(x+4,y+10),8,-1.35,.0,14,c,2.2,true)
		"grid":
			for j in 4:ui.box(x-9+(j%2)*11,y-9+(j/2)*11,7,7,c,2)
		"pin":
			ui.arc(x,y-3,8.,c,w,.79,PI*.71);ui.circle(x,y-3,2.5,c)
			ui.line([x-5,y+3],[x,y+10],c,w);ui.line([x+5,y+3],[x,y+10],c,w)

func home():
	var offset=ui.origin/ui.scaler
	ui.draw_texture_rect(ui.gradient,Rect2(-offset.x,-offset.y,1162+offset.x,900+2.*offset.y),false)
	ui.draw_texture_rect(ui.vignette,Rect2(-offset.x,606.,1600+2.*offset.x,300.+offset.y),false)
	ui.header()
	g.presence.draw(ui,644.)
	var fresh=update.state=="new"
	var xhr=update.state=="checking"
	var h=ui.hot(1251,40,195,54,"launch_check")
	ui.box(1251,40,195,54,LIT if h else GLASS,27,Color(MINT,.55) if fresh else LINE)
	if xhr:ui.arc(1280,67,9,MINT,2.5,.73,ui.real_clock*4.)
	else:icon("download" if fresh else "refresh",1280,67,SUN if fresh else IV)
	var word="有新版本" if fresh else "正在检查" if xhr else "检查更新"
	ui.text_at(word,1301,67,18,SUN if fresh else IV,1)
	ui.key("U",1415,67,30,IV)
	h=ui.hot(1461,40,55,54,"sound")
	ui.box(1461,40,55,54,LIT if h else GLASS,27,LINE)
	icon("sound",1488,67,MUTED if g.sound.muted else IV)
	if h:ui.text_at("打开声音" if g.sound.muted else "关闭声音",1513,116,16,IV,1,2,true)
	var x=88
	var selected=g.preferred
	ui.text_at("奶蛙",x,252,94,IV,1,0,true)
	ui.text_at("游厦工",x+188,252,94,SUN,1,0,true)
	icon("pin",103,347,MINT)
	ui.text_at("一号门" if selected else "四号门",126,346,22,MINT,1,0,true)
	ui.line([213,335],[213,356],Color(1,1,1,.54),1.6)
	ui.text_at("试试三种武器，按 R 复原整个场景。" if selected else "走进书馆，去学生街逛逛，按 U 互动。",232,346,20,IV,0,0,true)
	ui.box(x,410,480,70,GLASS,18,LINE)
	for i in 2:
		var at=x+6+i*235
		var over=ui.hot(at,416,233,58,"mode"+str(i))
		var chosen=(i==1)==selected
		if chosen or over:ui.box(at,416,233,58,IV if chosen else LIT,13)
		if chosen:
			ui.circle(at+47,445,10.,Color("#25745e"));icon("check",at+47,445,IV,2)
		ui.label(["日常漫游","破坏沙盒"][i],at+(128 if chosen else 116),444,23,DARK if chosen else MUTED)
	var br_hit=ui.hot(x+492,410,178,70,"br_open")
	ui.box(x+492,410,178,70,LIT if br_hit else GLASS,18,Color(MINT,.68))
	ui.label("吃鸡模式",x+561,445,22,SUN)
	ui.key("B",x+635,445,34,MINT)
	h=ui.hot(x,515,405,92,"start")
	ui.box(x,521,405,91,Color(0,0,0,.22),21)
	ui.box(x,515,405,92,Color("#ffe08b") if h else SUN,20)
	ui.text_at("开始沙盒" if selected else "进入校园",x+31,560,32,DARK,1)
	ui.key("Enter",x+298,561,69,DARK,Color(.1,.2,.14,.062));ui.arrow(x+365,561,1,DARK,3.5,10.)
	h=ui.hot(x+421,515,249,92,"room_menu")
	ui.box(x+421,515,249,92,Color("#bbfbe7") if h else MINT,20)
	icon("friends",x+453,549,DARK)
	ui.text_at("好友联机",x+477,548,24,DARK,1)
	ui.key("F2",x+632,549,41,DARK,Color(.1,.21,.16,.05))
	ui.text_at("2–4 人    ·    手机与电脑互通",x+443,583,16,DARK,1)
	h=ui.hot(x,635,203,57,"launch_places")
	ui.box(x,635,203,57,LIT if h else GLASS,14,LINE)
	icon("grid",x+29,664,MUTED)
	ui.text_at("快速前往",x+55,663,19,IV,1)
	ui.arrow(x+180,664,1,MUTED,2.1,7)
	if not selected:
		h=ui.hot(x+218,635,187,57,"life_handbook")
		ui.box(x+218,635,187,57,LIT if h else GLASS,14,LINE)
		ui.text_at("校园生活",x+239,663,19,IV,1)
		ui.key("O",x+368,664,34)
	for i in 3:
		var left=x+i*164
		h=ui.hot(left,790,144,60,["help","about","quit"][i])
		if i<2:ui.line([left+142,810],[left+142,831],Color(1,1,1,.33),1.2)
		ui.text_at(["操作与设置","制作信息","退出游戏"][i],left+3,820,20,SUN if h else IV,1,0,true)
	var id=g.player.avatar.index
	var mid=1150
	h=ui.hot(mid-175,645,350,58,"actors")
	ui.box(mid-175,645,350,58,LIT if h else GLASS,29,LINE)
	ui.text_at(g.player.avatar.title,mid-43,674,22,IV,1,1)
	ui.line([mid+69,662],[mid+69,686],LINE,1)
	ui.text_at("%02d / %02d"%[id+1,ui.portraits.size()],mid+123,674,18,SUN,2,1)
	for off in range(-2,3):
		var at=mid+off*86
		h=ui.hot(at-40,723,80,85,"select"+str(posmod(id+off,ui.portraits.size())))
		ui.circle(at,765,36,IV if off==0 else GLASS)
		if off==0 or h:ui.arc(at,765,40,SUN,3.)
		ui.portrait(id+off,at,765,65 if off==0 else 55)
	for d in [-1,1]:
		var at=mid+d*250
		h=ui.hot(at-28,735,56,59,"previous" if d<0 else "next")
		ui.circle(at,765,23,SUN if h else GLASS);ui.arrow(at,765,d,DARK if h else IV)
	ui.text_at("左右键切换      ·      C  查看全部",mid,839,17,IV,1,1,true)

func hit(x,y,w,h,cmd):
	var over=ui.hot(x,y,w,h,"launch_"+cmd)
	if update.focused and update.choices()[update.active]==cmd:
		ui.box(x-4,y-4,w+8,h+8,Color.TRANSPARENT,15,MINT,2)
		return true
	return over
func draw_modal():
	if update.opened=="":return
	var u=update
	ui.commands.clear();ui.active_hover=""
	ui.draw_rect(Rect2(-3000,-2300,7500,5600),Color(.009,.035,.037,.721))
	var places=u.opened=="places"
	var fresh=u.state=="new"
	var offline=u.state=="offline"
	var working=u.state=="checking"
	var offset=0 if places or fresh else 64
	var x=421;var y=190+offset;var w=758;var height=520-2*offset
	ui.box(x-8,y+10,w+16,height+4,Color(.0,.01,.008,.21),36)
	ui.box(x,y,w,height,Color("#102f2c"),28,Color(1,1,1,.215))
	var h=hit(1093,y+31,50,50,"close")
	ui.box(1093,y+31,50,50,LIT if h else Color(1,1,1,.05),25,LINE)
	icon("cross",1118,y+56,IV)
	if places:
		ui.text_at("快速前往",470,y+64,33,IV,1)
		ui.text_at("选择一个地点出发，也可以直接使用快捷键。",470,y+117,19,MUTED)
		for i in 6:
			var l=470+(i%2)*338; var t=y+163+int(i/2)*96
			h=hit(l,t,322,79,PLACES[i])
			ui.box(l,t,322,79,LIT if h else Color("#1a403a"),15,MINT if h else LINE)
			ui.key(KEYS[i],l+46,t+40,56,SUN)
			ui.text_at(PILLS[i],l+94,t+40,20,IV,1)
			ui.arrow(l+291,t+40,1,MUTED,2,7)
		ui.text_at("Esc  返回主菜单",470,y+471,16,MUTED)
		return
	ui.box(469,y+42,57,57,MINT if not offline else SUN,17)
	if working:ui.arc(497,y+70,13,DARK,3.4,.72,ui.real_clock*4.)
	elif offline:icon("refresh",497,y+70,DARK,2.8)
	elif fresh:icon("download",497,y+70,DARK,3.)
	else:
		ui.arc(497,y+70,14,DARK,2.8)
		icon("check",497,y+70,DARK,2.7)
	var title="有新版本可用" if fresh else "正在检查更新" if working else "未能检查更新" if offline else "已是最新版本"
	ui.text_at(title,549,y+61,31,IV,1)
	ui.text_at("奶蛙游厦工   /   Windows  64 位",550,y+97,17,MUTED)
	var top=y+131
	if fresh:
		ui.box(469,top,661,150,Color("#1b403b"),16,LINE)
		ui.text_at("v"+u.current,495,top+37,23,MUTED,2)
		ui.line([594,top+37],[627,top+37],MINT,2.)
		ui.arrow(627,top+37,1,MINT,2.,6.)
		ui.text_at("v"+u.latest,651,top+37,25,SUN,2)
		ui.text_at("%.2f GB"%(float(u.nbytes)/1000000000.) if u.nbytes>0 else "GitHub 正式版",1098,top+37,19,MUTED,1,2)
		for i in maxi(1,u.notes.size()):
			var note=u.notes[i] if u.notes else "前往 GitHub 查看完整更新说明。"
			ui.circle(499,top+84+i*34,3.2,MINT)
			ui.text_at(note,516,top+84+i*34,18,IV)
		top+=154
	else:
		ui.text_at("当前版本   v"+u.current,469,top+15,20,MINT,1)
		top+=26
	ui.text_at(u.wall_label(),469,top+34,17,SUN if u.launch_error else MUTED)
	var base=y+height-155
	var cmd="download" if fresh else "retry" if offline else "later"
	var primary="前往下载" if fresh and u.asset!="" else "查看发布页" if fresh else "重新检查" if offline else "继续游戏" if working else "知道了"
	h=hit(904,base,226,62,cmd)
	var cool=offline and u.lock_until>Time.get_ticks_msec()
	if cool:primary="稍后重试  "+str(ceili((u.lock_until-Time.get_ticks_msec())*.001))+" 秒"
	ui.box(904,base,226,62,Color("#658e7e") if cool else Color("#ffe197") if h else SUN,14)
	if fresh:icon("out",1084,base+31,DARK)
	ui.label(primary,1004 if fresh else 1017,base+31,21,DARK)
	if fresh or offline:
		h=hit(731,base,157,62,"later")
		ui.box(731,base,157,62,LIT if h else Color(1,1,1,.06),14,LINE)
		ui.label("稍后再说" if fresh else "返回",809,base+31,19,IV)
	if not working:
		h=hit(465,base,218,62,"notes")
		ui.text_at("查看更新说明",470,base+31,18,SUN if h else MINT,1)
		icon("out",602,base+31,SUN if h else MINT)
	ui.line([469,base+85],[1130,base+85],LINE)
	h=hit(465,base+98,240,45,"automatic")
	ui.box(470,base+110,21,21,MINT if u.automatic else LIT if h else Color.TRANSPARENT,5,LINE,2)
	if u.automatic:icon("check",480,base+120,DARK)
	ui.text_at("启动时自动检查更新",505,base+120,17,IV if h else MUTED)
	if fresh:
		h=hit(971,base+98,159,45,"skip")
		ui.text_at("跳过此版本",1128,base+120,17,SUN if h else MUTED,0,2)
	else:ui.text_at("Esc  关闭",1128,base+120,16,MUTED,1,2)
