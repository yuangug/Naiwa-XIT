extends RefCounted
# All measurements are in the existing 1600 × 900 logical HUD canvas.
const PAPER=Color("#fff9e9")
const FOREST=Color("#133f39")
const SHADE=Color("#0c2b29")
const MINT=Color("#8feac6")
const WHEAT=Color("#ffd361")
const INK=Color("#143b34")
const PALE=Color("#cfdfd3")
const WHITE=Color("#ffffff")
const GHOST=Color(.023,.085,.079,.89)
const HAIR=Color(1.,1.,1.,.16)
const AK=["l_avenue","l_entry","l_music_cafe","l_music_cafe","a_two","ss_row","ab_bridge","l_music_cafe","l_music_cafe","hd_green","yd_front","l_north_bend","l_engine_pond","l_entry","l_wen_bridge","a_two"]
const SYMBOLS=["seat","book","book","cup","food","cup","food","cup","music","book","moon","run","water","water","water","food"]
const TIPS=["坐下后可以环看，按 U 或移动起身。","借书不设期限。按 Z 阅读，回来还书。","坐进透明舱，按 Z 接着上次的页码读。","随身带着餐点时，坐下就会摆上桌。","取餐后，步行按 X 吃一口。","可以选择甜度和温度，偏好会保留。","坐在餐厅的椅子上慢慢吃。","可以点热饮，也可以选冰饮。","随意弹奏，或按空格记住四个音。","选一段自习时间，或参加三道题的小测。","休息一下，醒来时光线就变了。","按 U 开始，跟随跑道上亮起的标记。","听一听关掉喷泉之后的水庭。","站在镜池边，听水面接连响起三声。","从步道上朝水面打个水漂。","选一种搭配，坐下后按 X 用餐。"]
var postcards={}
var ui
var li
var game

func setup(hud,g):
	ui=hud;game=g;li=g.life
	for item in li.P.SPOTS:
		var path="res://art/life/"+item[0]+".jpg"
		if ResourceLoader.exists(path):postcards[item[0]]=load(path)

func pill(x,y,w,h,word,token,gold=false,scale=17):
	var hover=ui.hot(x,y,w,h,"life_"+token)
	ui.box(x,y,w,h,Color("#ffe69b") if hover and gold else WHEAT if gold else Color("#336f5e") if hover else Color(1.,1.,1.,.078),11,HAIR)
	ui.text_at(word,x+w*.5,y+h*.5,scale,INK if gold else PAPER,1,1)
func icon(kind,x,y,c):
	match kind:
		"book":
			for s in [-1.,1.]:
				ui.box(x+2 if s>0 else x-15,y-11,13,22,c,3)
				ui.line([x+3*s,y+10],[x+13*s,y+8],FOREST,1.5)
			ui.line([x,y-10],[x,y+12],c,2.)
		"seat":
			ui.box(x-13,y-12,26,15,c,5)
			ui.box(x-16,y+5,32,4,c,1)
			for a in [-10.,10.]:ui.line([x+a,y+7],[x+a,y+14],c,2.8)
		"cup":
			ui.box(x-11,y-5,22,19,c,5)
			ui.box(x-14,y-9,28,3,c,1)
			ui.line([x+4,y-8],[x+8,y-16],c,2.8)
			ui.circle(x,y+4,4,FOREST)
		"food":
			ui.arc(x,y-1,13,c,4,.5,0.)
			ui.line([x-16,y-1],[x+16,y-1],c,3)
			for i in [-1,0,1]:ui.line([x+i*7,y-6],[x+i*7+2,y-12],c,2.)
		"music":
			ui.circle(x-10,y+9,5,c);ui.circle(x+7,y+6,5,c)
			ui.line([x-6,y+9],[x-6,y-9],c,3.)
			ui.line([x-6,y-9],[x+11,y-13],c,4.)
			ui.line([x+11,y-14],[x+11,y+7],c,3.)
		"moon":
			ui.circle(x-2,y,13,c);ui.circle(x+5,y-5,11,FOREST);ui.circle(x+12,y-7,2,c)
		"run":
			ui.arc(x,y+1,12,c,3);ui.line([x,y-17],[x,y-11],c,4.)
			ui.line([x,y+2],[x+5,y-5],c,2.)
		"water":
			for i in [-1,0,1]:
				ui.arc(x-6,y+7*i+5,7,c,2.7,.31,-2.55)
				ui.arc(x+5,y+7*i-3,7,c,2.7,.31,.59)

func handbook():
	ui.box(-500,-200,2800,1500,Color(.01,.037,.042,.64),0)
	ui.box(75,58,1450,784,SHADE,25,HAIR)
	ui.frog(139,124,31,WHEAT)
	ui.text_at("校园生活",197,115,38,PAPER,1)
	ui.text_at("步行时按 U 互动   /   O 随时打开手册",197,155,17,PALE)
	var total=0
	for item in li.P.SPOTS:
		if item[0] in li.stamps:total+=1
	ui.text_at("已体验的地点",1070,119,17,PALE,1,2)
	ui.text_at("%02d / 16"%total,1190,118,23,MINT,2,2)
	pill(1311,94,166,51,"Esc   返回","exit")
	ui.line([114,190],[1483,190],HAIR)
	var index=li.guide
	for i in li.P.SPOTS.size():
		var rec=li.P.SPOTS[i]
		var x=113.+(i%4)*255.;var y=219.+floori(i/4.)*128.
		var current=li.guide==i
		var over=ui.hot(x,y,241,114,"life_go"+str(i))
		if over:index=i
		var accent=WHEAT if current else MINT
		ui.box(x,y,241,114,Color("#22564a") if current or over else Color("#173d38"),14,WHEAT if current else MINT if over else HAIR,2 if current else 1)
		ui.circle(x+38,y+43,24,FOREST)
		icon(SYMBOLS[i],x+38,y+43,accent)
		ui.text_at(rec[2],x+75,y+40,21,PAPER,1)
		ui.text_at(rec[3],x+75,y+77,16,PALE)
		if rec[0] in li.stamps:ui.circle(x+220,y+18,4,MINT)
	var q=li.P.SPOTS[index]
	var actual=game.campus.v(game.tour.stops[q[1]].eye)
	var dist=roundi(game.player.position.distance_to(actual))
	ui.box(1153,219,329,498,PAPER,15)
	var texture=postcards.get(q[0],game.tour.preview.get(AK[index]))
	if texture:
		ui.draw_texture_rect(texture,Rect2(1167,233,301,164),false)
	ui.box(1178,243,77,32,GHOST,8)
	ui.text_at("%d m"%dist,1216,259,15,PAPER,1,1)
	ui.text_at(q[2],1179,434,24,INK,1)
	ui.text_at(q[4],1179,475,18,INK)
	var s=TIPS[index]
	var cut=s.find("，")
	if cut<5 or cut>14:cut=s.find("。")
	if cut<5 or cut>14:cut=12
	ui.text_at(s.left(cut+1),1179,521,17,Color("#46665c"))
	ui.text_at(s.substr(cut+1),1179,549,17,Color("#46665c"))
	ui.line([1179,579],[1457,579],Color(.1,.26,.19,.16))
	ui.text_at("互动   %d 次"%li.stamps.get(q[0],0),1179,607,16,INK,1)
	pill(1175,639,284,56,"前往  "+q[2],"go"+str(index),true,18)
	ui.line([114,745],[1483,745],HAIR)
	var pocket="随身物品"
	pocket+="    "+("还没点餐" if li.meal.is_empty() else li.meal_name()+" × "+str(li.meal.portions))
	pocket+="    /    "+("暂无借书" if li.loan<0 else "《"+li.P.BOOKS[li.loan][0]+"》  第 %d 页"%(li.bookmarks[li.loan]+1))
	ui.text_at(pocket,120,793,17,MINT,1)
	ui.text_at("方向键选择     Enter 出发     也可以直接点击地点",1473,793,17,PALE,0,2)

func reader():
	ui.box(-600,-300,3000,1900,Color(.009,.03,.027,.22),0)
	ui.box(879,93,610,714,Color(.02,.056,.051,.43),21)
	ui.box(868,81,610,714,PAPER,21)
	var book=li.P.BOOKS[li.reading]
	var tone=Color(book[2])
	ui.box(911,81,39,97,tone,4)
	ui.text_at("阅",930,143,21,PAPER,1,1)
	ui.text_at("试读" if li.sample else "图书馆借阅",977,129,18,INK,1)
	ui.text_at(book[1],977,158,16,INK)
	ui.text_at("0%d   /   03"%(li.page+1),1422,132,23,tone,2,2)
	ui.text_at(book[0],926,248,40,INK,1)
	ui.line([926,303],[1420,303],Color(.11,.27,.17,.19))
	var i=0
	for line in book[3][li.page].split("\n"):
		ui.text_at(line,926,385+i*57,24,INK)
		i+=1
	for j in 3:
		ui.box(923+j*43,594,34,5,tone if j==li.page else Color(.1,.34,.25,.19),2)
	ui.text_at("自动保留书签",1414,595,16,Color("#537063"),1,2)
	ui.box(884,650,578,128,SHADE,16)
	pill(902,668,148,54,"上一页","prev")
	pill(1061,668,149,54,"下一页" if li.page<2 else "读完","ok",true)
	pill(1221,668,220,54,"Esc   合上书","exit")
	ui.text_at("A / D    翻页       ·       Z    随时合上",1172,750,15,PALE,0,1)

func piano():
	var k=li.keys
	ui.box(255,364,1090,462,Color(.036,.103,.097,.976),24,HAIR)
	icon("music",309,416,WHEAT)
	ui.text_at("音乐厅   /   试琴",346,418,25,PAPER,1)
	ui.text_at(k.feedback if k.feedback!="" else "弹奏下方琴键，或按空格跟弹。",302,469,19,MINT)
	for i in 4:
		var got=i<k.count or (i<k.index and k.stage=="hear")
		var x=1002+i*73
		ui.box(x,402,61,61,Color("#30574c") if not got else WHEAT,10,HAIR)
		var shown=got and k.bar.size()==4
		ui.text_at(k.CAPS[k.bar[i]] if shown else "·",x+30,433,24,INK if shown else PALE,1,1)
	for j in 8:
		var x=304.+j*124.
		var over=ui.hot(x,506,119,166,"life_play"+str(j))
		var h=k.highlights[j]/.37
		var lit=h>.03
		ui.box(x,506,119,166-8*h,(MINT if over else PAPER).lerp(WHEAT,sqrt(h)),10)
		ui.text_at(k.NOTES[j],x+59,552,17,Color("#507768"),1,1)
		ui.text_at(k.CAPS[j],x+59,620-7*h,28,INK,1,1)
		if lit:ui.circle(x+59,588,4,INK)
	pill(304,707,294,62,"空格   "+("重听" if k.stage in ["hear","echo"] else "开始跟弹"),"ok",true,19)
	pill(609,707,289,62,"R   自由弹奏","reset",false,18)
	pill(1087,707,205,62,"Esc   离开","exit",false,18)

func custom(x,y,labels,id,pick):
	var width=(490.-(labels.size()-1)*8.)/labels.size()
	for i in labels.size():
		var start=x+i*(width+8.)
		var active=pick==i
		var over=ui.hot(start,y,width,41,"life_"+id+str(i))
		var color=MINT if active else Color("#336a5b") if over else Color(1.,1.,1.,.09)
		ui.box(start,y,width,41,color,9,HAIR)
		ui.text_at(labels[i],start+width*.5,y+20,16,INK if active else PAPER,1,1)

func context():
	var kind=li.panel
	var place="校园问路" if kind=="chat" else li.by_key[li.venue][2]
	var title=""
	var caption=""
	var action="确认"
	var rows=li.options()
	var footer="方向键选择   ·   U 确认   ·   Esc 离开"
	var rich=false
	var can_sit=kind in ["food","lesson","rest"] and not li.nearby.is_empty()
	match kind:
		"food":
			title=li.by_key[li.venue][3]
			rich=true
			if not li.meal.is_empty():
				title="带着 "+li.meal_name()
				caption=("还剩 %d 口，喝完可以再点。" if li.drinking() else "还剩 %d 口，吃完可以再点。")%li.meal.portions
				action="喝一口" if li.drinking() else "吃一口"
			else:
				action="确认点单"
				caption="今天想来点什么？"
			if li.has_modifiers():footer="上下换选项   ·   左右选择   ·   U 下单"
		"library":
			title="借阅台"
			caption="选一本随身带走，途中可以按 Z 翻阅。"
			rich=li.loan<0
			action="借这一本" if rich else "继续阅读" if li.choice==0 else "确认还书"
			if not rich:caption="《"+li.P.BOOKS[li.loan][0]+"》    书签在第 %d 页"%(li.bookmarks[li.loan]+1)
		"rest":
			title="回到寝室"
			caption="现在是"+li.TIMES[game.campus.time_id]+"，休息到什么时候？"
			action="休息一下"
			footer="B 坐到桌前   ·   漫游时按 L 开关台灯"
		"lesson":
			title="今天的教室"
			caption="在教室里坐一会儿，给自己留点时间。"
			action="开始"
		"study":
			title="安静自习"
			caption="暂停会停表。按 U 或移动可提前结束。"
			action="开始计时"
		"quiz":
			title="随堂小测      %d  /  3"%(li.question+1)
			caption=li.P.QUIZ[li.questions[li.question]][0]
			action="提交答案" if li.feedback=="" else "再答一次" if li.wrong else ("下一题" if li.question<2 else "下课")
		"chat":
			title="邻座的同学" if li.greeter and li.greeter.has_meta("seated") else "路过的同学"
			caption="你好呀！想去哪里逛逛？" if li.chat_stage==0 else li.replies[li.chat_answer][1]
			action="问问同学" if li.chat_stage==0 else "一起过去"
		"track":
			title="环场一圈"
			caption="沿亮起的标记跑，按住 Shift + W 奔跑。\n选择辅助转弯后，按住 W 就能沿跑道前进。"
			action="准备出发"
	var x=928.;var w=573.
	var h=754. if li.has_modifiers() else 641. if rows.size()==4 else 592. if rows.size()==3 else 537. if rows.size()>0 or kind=="quiz" else 428.
	var y=450.-h*.5
	ui.box(x+6,y+7,w,h,Color(0.,.03,.028,.24),24)
	ui.box(x,y,w,h,Color(.04,.127,.116,.981),23,HAIR)
	ui.box(x+41,y+33,7,22,MINT,3)
	ui.text_at(place,x+65,y+44,18,MINT,1)
	pill(x+w-136,y+24,99,40,"Esc  离开","exit",false,15)
	ui.text_at(title,x+41,y+104,31,PAPER,1)
	var iy=y+156.
	for s in caption.split("\n"):
		ui.text_at(s,x+41,iy,18,PALE)
		iy+=32.
	iy+=9.
	for i in rows.size():
		var high=78. if rich else 62.
		var active=li.choice==i
		var over=ui.hot(x+41,iy,490,high,"life_opt"+str(i))
		var mark=WHEAT if active and li.setting==0 else MINT if active else HAIR
		ui.box(x+41,iy,490,high,Color("#28564c") if active or over else Color(1.,1.,1.,.063),11,mark,2 if active else 1)
		var center=iy+high*.5
		if rich:
			var entry=li.P.BOOKS[i] if kind=="library" else li.P.FOOD[li.venue][i]
			ui.circle(x+80,center,24,Color(entry[2]).darkened(.2))
			var symbol="book" if kind=="library" else "cup" if li.has_modifiers() else "food"
			icon(symbol,x+80,center,PAPER)
			ui.text_at(rows[i],x+121,center-12,20,PAPER,1)
			ui.text_at(entry[1],x+121,center+15,15,PALE)
		else:ui.text_at(rows[i],x+65,center,20,PAPER,1)
		ui.arc(x+502,center,9,mark,2.)
		if active:ui.circle(x+502,center,5.4,mark)
		iy+=high+10.
	if li.has_modifiers():
		for i in 2:
			ui.text_at("甜度" if i==0 else "温度",x+43,iy+14,16,WHEAT if li.setting==i+1 else PALE,1)
			var names=li.SUGAR if i==0 else li.BREW if li.venue=="coffee" else li.ICE
			custom(x+41,iy+34,names,"sweet" if i==0 else "temp",li.sugar if i==0 else li.ice)
			iy+=86.
	if kind=="track":
		ui.text_at("个人最好  "+(li.track.time_text(li.best) if li.best>0. else "还没有记录"),x+42,iy+19,18,MINT,1)
	if kind=="quiz" and li.feedback!="":
		ui.text_at(li.feedback,x+42,iy+28,17,WHEAT if li.wrong else MINT,1)
	if kind=="food" and not li.meal.is_empty():
		ui.text_at((li.meal.sugar+"   "+li.meal.temp) if li.drinking() else "餐盒已经备好，找个座位慢慢吃。",x+42,iy+23,17,MINT)
	if can_sit:pill(x+41,y+h-105,156,57,"B   坐下","sit")
	pill(x+(211 if can_sit else 41),y+h-105,320 if can_sit else 490,57,"U    "+action,"ok",true,19)
	ui.text_at(footer,x+w*.5,y+h-24,15,PALE,0,1)

func panel():
	match li.panel:
		"guide":handbook()
		"read":reader()
		"piano":piano()
		_:context()

func running():
	var race=li.track
	if race.finished>0.:
		ui.box(536,170,528,88,GHOST,16,HAIR)
		ui.text_at("刷新个人纪录" if race.record else "完成一圈",561,214,23,WHEAT,1)
		ui.text_at(race.time_text(race.result),1030,214,32,MINT,2,2)
	if not race.active:return
	ui.box(525,37,550,112,GHOST,15,HAIR)
	ui.text_at("一号场   /   环场一圈",552,68,21,PAPER,1)
	ui.text_at(race.time_text(race.clock),1041,69,28,MINT,2,2)
	ui.box(553,98,489,6,HAIR,3)
	ui.box(553,98,clampf(race.done/race.LENGTH,.001,1.)*489.,6,MINT,3)
	ui.text_at("标记  %02d / %02d"%[race.next-1,race.GATES],553,125,15,PALE,1)
	ui.text_at("辅助转弯" if race.assisted else "自由转向",1041,125,15,PALE,1,2)
	if race.ready_at>0. or race.cross:
		ui.box(665,224,270,91,GHOST,17,HAIR)
		ui.text_at(str(ceili(race.ready_at)) if race.ready_at>0. else "回到跑道",800,269,41,WHEAT,1,1)
	ui.box(372,797,606,54,GHOST,26,HAIR)
	ui.text_at("按住 Shift + W 奔跑       ·       U 结束计时",675,824,18,PAPER,1,1)

func overlay():
	if game.photo or game.arena.enabled or game.player.mode!=0:return
	if li.wake>0.:
		ui.box(-600,-300,3000,1900,Color(.026,.064,.077,smoothstep(.0,1.06,li.wake)*.88),.0)
	if li.track.finished>0. or li.track.active:running()
	if li.track.active:return
	ui.box(1023,42,134,46,GHOST,10,HAIR)
	ui.key("O",1052,65,39)
	ui.text_at("手册",1084,65,17,PAPER,1)
	var quiet=li.stay>0.
	if quiet:
		ui.box(580,161,440,62,GHOST,12,HAIR)
		ui.text_at("自习中",610,191,19,MINT,1)
		ui.text_at("%02d:%02d"%[floori(li.stay/60.),floori(li.stay)%60],981,191,27,PAPER,2,2)
		ui.box(590,215,420.*(1.-li.stay/maxf(1.,li.desk_note)),4,MINT,1)
	var meal=not li.meal.is_empty()
	var book=li.loan>=0 or (li.seats.enabled and li.here in ["pod","shade"])
	var extras=int(meal)+int(book)
	if extras>0:
		var y=756.-extras*56.
		ui.box(1197,y,354,extras*56.+5.,GHOST,13,HAIR)
		if meal:
			ui.key("X",1229,y+31.,37,WHEAT,Color(1.,1.,1.,.09))
			ui.text_at(("喝  " if li.drinking() else "吃  ")+li.meal_name(),1261,y+31.,17,PAPER,1)
			for i in 3:ui.circle(1486.+18*i,y+31.,5.6,WHEAT if li.meal.portions>i else HAIR)
			y+=56.
		if book:
			ui.key("Z",1229,y+31.,37,MINT,Color(1.,1.,1.,.09))
			ui.text_at("试读一本书" if li.loan<0 else li.P.BOOKS[li.loan][0],1261,y+31.,17,PAPER,1)
			if li.loan>=0:ui.text_at("%d / 3"%(li.bookmarks[li.loan]+1),1526,y+31.,16,MINT,2,2)
	if li.prep>0.:
		ui.box(570,663,460,75,GHOST,16,HAIR)
		ui.text_at("准备中    "+li.P.FOOD[li.order.key][li.order.item][0],594,694,19,PAPER,1)
		ui.text_at("#%03d"%li.order_no,995,694,19,WHEAT,2,2)
		ui.box(594,719,403.,5,HAIR,2)
		var total=1.74 if li.order.key in ["tea","coffee"] else 2.08
		ui.box(594,719,maxf(1.,403.*(1.-li.prep/total)),5,MINT,2)
		return
	if li.here=="" and not quiet:return
	var label="结束自习" if quiet else li.action_label()
	var detail=""
	if li.peer and li.here!="chat" and not quiet:detail="Y   和同学说话"
	elif li.seats.enabled:detail="移动也可起身"
	elif li.here=="chat":detail="询问去处"
	elif li.here in li.by_key:detail=li.by_key[li.here][2]
	if li.here in li.P.FOOD and not li.nearby.is_empty() and not meal:detail="可坐下"
	if li.here=="home":detail="L   "+("关台灯" if li.company.power else "开台灯")
	var width=clampf(130.+float(label.length())*21.+float(detail.length())*16.,276.,524.)
	var x=800.-width*.5
	ui.box(x,681,width,62,GHOST,16,Color(.84,.99,.86,.34))
	ui.key("U",x+36,712,42,INK,WHEAT)
	ui.text_at(label,x+72,712,19,PAPER,1)
	ui.text_at(detail,x+width-22,712,15,MINT,1,2)
