extends RefCounted
var g
const IV=Color("#fffbed")
const MINT=Color("#9ef2d2")
const GOLD=Color("#ffda75")
const DARK=Color("#0d2829")
const MUTED=Color("#b3cdca")
const LINE=Color("#d5ffed2b")
const PLATE=Color("#0a2223ed")
const TILE=Color("#1a3b3bf7")
const CLEAR=Color("#163336cd")
func button(u,x,y,w,h,title,action,tone=0,px=27):
	var tint=[TILE,GOLD,MINT,Color("#ec8669"),Color("#264848")][tone]
	var ink=DARK if tone in [1,2,3] else IV
	u.box(x,y,w,h,tint,16,LINE)
	u.hot(x,y,w,h,action)
	u.label(title,x+w*.5,y+h*.5,px,ink)
func shade(u):
	u.draw_rect(Rect2(-1400,-800,4400,2600),Color("#031d226e"))
func home(u):
	if g.touch.settings_open:settings(u);return
	if g.touch.exit_confirm:confirm(u,true);return
	# Keep the central character clear on 16:9 phones.
	u.draw_texture_rect(u.gradient,Rect2(-600,-360,1510,1620),false)
	u.box(42,42,535,804,PLATE,32,LINE)
	u.draw_texture_rect(u.logo,Rect2(86,84,49,49),false)
	u.text_at("厦门工学院",155,110,26,MINT,1)
	u.text_at("XIT    /    "+str(ProjectSettings.get_setting("application/config/version","3.9.1")),532,110,17,MUTED,2,2)
	u.text_at("奶蛙游厦工",82,209,74,IV,1)
	u.text_at("校园实景漫游",88,288,25,MUTED,1)
	u.line([90,341],[530,341],LINE,2)
	button(u,84,388,217,84,"日常漫游","mode0",0 if g.preferred else 2)
	button(u,316,388,217,84,"破坏沙盒","mode1",2 if g.preferred else 0)
	u.text_at("击碎莲花池，挑战白莲与魔丸" if g.preferred else "打卡 22 个地点，探索校园生活",89,520,24,IV,1)
	button(u,84,564,449,94,"进入沙盒" if g.preferred else "开始漫游","start",1,33)
	button(u,84,683,217,100,"好友联机","room_menu",4)
	button(u,316,683,217,100,"组队对战","br_open",4)
	g.presence.draw(u,634)
	button(u,1266,36,133,71,"设置","ad_opts",0,25)
	button(u,1412,36,133,71,"退出","ad_end",0,25)
	u.box(925,719,618,118,PLATE,24,LINE)
	u.portrait(g.player.avatar.index,987,777,85)
	u.text_at(g.player.avatar.title,1046,775,26,IV,1)
	button(u,1213,736,146,84,"换角色","actors",2,25)
	button(u,1374,736,146,84,"看地图","map",0,25)
func settings(u):
	shade(u)
	u.box(259,82,1082,736,PLATE,32,LINE)
	var guide=g.touch.user_controls
	u.text_at("触屏操作" if guide else "画面与声音",322,163,42,IV,1)
	button(u,1104,124,168,78,"返回","ad_controls" if guide else "ad_return",0,25)
	u.line([322,232],[1276,232],LINE,2)
	if guide:
		var rows=[
			["移动","左下拖动摇杆，右侧滑动转向，双指可同时操作。"],
			["校园","点地图选地点，靠近座椅、餐厅和书架可互动。"],
			["载具","点下方载具切换。滑翔可上升或下降，松开悬停。"],
			["夜鸢","摇杆上下控制油门，左右滚转。向下滑动抬头。"],
			["沙盒","按住发射，滑动瞄准。在暂停页可复原场景。"],
			["联机","好友联机输入八位码，对战输入六位码。"]
		]
		for i in rows.size():
			u.text_at(rows[i][0],325,293+i*79,26,MINT,1)
			u.text_at(rows[i][1],485,293+i*79,25,IV,0)
		return
	u.text_at("画质",326,333,27,MUTED,1)
	for i in 3:
		button(u,573+235*i,289,218,88,["流畅","均衡","精细"][i],"quality"+str(i),2 if g.campus.quality==i else 0)
	u.text_at("按设备选择。帧率上限为 30、45 和 60 帧。",575,424,22,MUTED)
	u.text_at("游戏声音",326,513,27,MUTED,1)
	button(u,906,471,356,82,"已关闭" if g.sound.muted else "已开启","sound",0 if g.sound.muted else 2)
	u.text_at("减少镜头晃动",326,616,27,MUTED,1)
	button(u,906,575,356,82,"已开启" if g.cam.reduce else "已关闭","damp",2 if g.cam.reduce else 0)
	button(u,325,693,456,79,"触屏操作","ad_controls")
	button(u,802,693,461,79,"关于游戏","about")
func confirm(u,quit):
	shade(u)
	u.box(333,241,934,418,PLATE,32,LINE)
	u.label("退出游戏？" if quit else "复原整个房间？" if g.room.active else "复原场景？",800,338,43,IV)
	u.label("将保存角色与校园打卡记录" if quit else "会同时复原所有玩家的场景" if g.room.active else "被破坏的建筑和树木将恢复原样",800,431,26,MUTED)
	button(u,396,515,379,89,"取消","ad_return")
	button(u,818,515,377,89,"退出" if quit else "确认复原","quit" if quit else "ad_restore",1)
func paused(u):
	if g.touch.settings_open:settings(u);return
	if g.touch.exit_confirm:confirm(u,false);return
	shade(u)
	u.box(287,68,1026,763,PLATE,32,LINE)
	u.text_at("联机沙盒" if g.room.active else "破坏沙盒" if g.arena.enabled else "日常漫游",348,159,45,IV,1)
	if g.room.active and g.room.wire:
		u.text_at(g.room.wire.code+"    "+str(g.room.people.size()+1)+" / 4 人",1275,161,24,MINT,1,2)
	else:u.text_at(g.route.near_name,1255,161,27,MINT,1,2)
	u.line([347,221],[1252,221],LINE,2)
	var list=[["校园地图","map"],["更换角色","actors"],["场景导览","tour"],["切换时段","time"],["天气","weather"],["设置","ad_opts"]]
	list.append(["复原场景","ad_end"] if g.arena.enabled else ["生活手册","ad_life"])
	list.append(["复制邀请","ad_share"] if g.room.active else ["切到漫游" if g.arena.enabled else "切到沙盒","ad_change"])
	list.append(["触屏操作","ad_guide"])
	for i in list.size():button(u,350+i%3*306,264+int(i/3)*110,289,92,list[i][0],list[i][1])
	u.text_at("同房玩家仍在游戏中" if g.room.active else "再次点返回键可继续",352,640,22,MUTED)
	button(u,350,687,366,90,"离开房间" if g.room.active else "返回首页","home")
	button(u,739,687,512,90,"继续游戏","ad_resume",1,31)
func hud(u):
	if g.photo or g.lotus.running:return
	var p=g.player
	if g.room.active and g.room.wire:
		u.box(42,149,310,60,PLATE,16,LINE)
		u.text_at(g.room.wire.code,64,178,23,MINT,2)
		u.text_at(str(g.room.people.size()+1)+" / 4",326,178,22,IV,1,2)
	if g.arena.enabled:
		if p.mode==4:
			u.circle(800,450,3,IV);u.arc(800,450,17,IV,2)
		else:
			var shift=8. if g.cam.focus_aim else 14.
			for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				var a=Vector2(800,450)+v*shift
				u.draw_line(a,a+v*13.,Color("#0910129c"),6.,true)
				u.draw_line(a,a+v*13.,IV,3.,true)
			u.circle(800,450,2.6,GOLD)
	if p.mode!=0:
		var suffix="    ·    "+str(roundi(p.air_height))+" m" if p.mode in [3,4] else ""
		u.box(638,28,324,73,PLATE,18,LINE)
		u.label(str(roundi(absf(p.speed)*3.6))+" km/h"+suffix,800,65,26,IV)
	if g.metrics:u.label(str(Engine.get_frames_per_second())+" FPS",800,244,23,MINT)
