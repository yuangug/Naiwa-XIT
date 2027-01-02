extends Node
# Daily life is optional. No station or prop exists on the destructive side of the map.
const P=preload("res://code/life_places.gd")
const SUGAR=["无糖","三分糖","半糖","正常糖"]
const ICE=["常温","少冰","正常冰"]
const BREW=["热饮","少冰","正常冰"]
const TIMES=["晴日","夕照","多云","夜游"]
const ASK=["想找个安静的地方","肚子有点饿","周围有什么好玩的"]
const ANSWERS=[
	["pod","去 XIT 书吧的透明阅读舱吧。\n带上从图书馆借的书，里面能坐着慢慢看。"],
	["rice","我刚从 A 餐厅出来。猪脚饭还热着呢。\n要不要一起去窗口看看？"],
	["piano","音乐厅那边能试琴。\n按下亮起的琴键，就能跟着弹一小段。"]]
var company=preload("res://code/life_company.gd").new()
var seats=preload("res://code/life_seats.gd").new()
var props=preload("res://code/life_props.gd").new()
var track=preload("res://code/life_track.gd").new()
var keys=preload("res://code/life_music.gd").new()
var game
var stations=[]
var by_key={}
var here=""
var anchor=Vector3.ZERO
var nearby={}
var peer
var greeter
var old_peer=0.
var old_camera=[]
var help_topics=[]
var replies=[]
var survey=0.
var last_point=Vector3.INF
var panel=""
var venue=""
var guide=0
var page=0
var reading=-1
var sample=false
var stamps={}
var best=0.
var loan=-1
var bookmarks=[0,0,0]
var pages_seen=[0,0,0]
var returns=0
var meal={}
var sugar=2
var ice=1
var setting=0
var choice=0
var prep=0.
var order={}
var served=0.
var bites=0
var order_no=0
var question=0
var questions=[]
var wrong=false
var feedback=""
var chat_stage=0
var chat_answer=0
var drops=[]
var drop_delay=0.
var wake=0.
var needs_save=false
var stay=0.
var desk_note=0

func build(g):
	game=g
	add_child(props);props.build(g)
	add_child(track);track.build(g)
	add_child(keys);keys.build()
	seats.build(g)
	add_child(company);company.build(g)
	for rec in P.SPOTS:
		by_key[rec[0]]=rec
		register(rec[0],rec[1],rec[5])
	for k in P.ALSO:register(P.ALSO[k],k,5.7)
	# The tour stops frame a whole facade. Also detect a walker standing AT the counter.
	for venue_id in ["FOOD_A","FOOD_B"]:
		var label=g.campus.world_info.labels[venue_id]
		var base=Vector3(label.xy[0],label.z,-label.xy[1])
		var a=venue_id=="FOOD_A"
		var floors=[.976,4.752,8.927] if a else [.906,4.238,7.723]
		for j in 3:
			for counter in 17:
				var mid=base+P.X*(-14.83 if a else 14.78)+P.Y*lerpf(-38.,39.,counter/16.)+Vector3.UP*floors[j]
				stations.append(["self" if j==2 and a else "rice" if a else "buffet",mid,4.26,"counter"])
		if a:
			for z in [[47.6,.976],[51.,.681],[54.,.67],[56.6,.05]]:
				stations.append(["rice",base+P.Y*z[0]+Vector3.UP*z[1],4.9,"patio"])
	for x in [-167.,-161.,-157.,-153.,-147.]:
		stations.append(["tea",seats.spot(x,207.011,1.788),5.1,"street"])
	for x in [224.43,229.36,234.52]:
		stations.append(["coffee",seats.spot(x,-.967,-1.988),4.8,"bar"])
	for x in [167.6,175.91,179.33]:
		stations.append(["piano",seats.spot(x,-17.366,-2.269),6.78,"concert"])
	for off in [.24,.52,.8]:
		var foyer=g.campus.v(g.tour.stops.l_foyer.eye)
		var target=g.campus.v(g.tour.stops.l_foyer.at)
		stations.append(["library",foyer.lerp(target,off)-Vector3.UP*1.649,5.2,"loans"])

func register(id,stop,r):
	var s=game.tour.stops[stop]
	var v=game.campus.v(s.eye)-Vector3.UP*1.605
	stations.append([id,v,r,s.key])
func store_to(f:ConfigFile):
	f.set_value("life","entries",stamps)
	f.set_value("life","lap",best)
	f.set_value("life","loan",loan)
	f.set_value("life","pages",bookmarks)
	f.set_value("life","read",pages_seen)
	f.set_value("life","returns",returns)
	f.set_value("life","order",meal)
	f.set_value("life","number",order_no)
	f.set_value("life","tea",[sugar,ice])
	f.set_value("life","bites",bites)
	f.set_value("life","direction",track.assisted)
	f.set_value("life","desk_light",company.power)
func restore_from(f:ConfigFile):
	var items=f.get_value("life","entries",{})
	if items is Dictionary:
		for pair in P.SPOTS:
			if items.has(pair[0]):stamps[pair[0]]=clampi(int(items[pair[0]]),1,99999)
		if items.has("chat"):stamps.chat=clampi(int(items.chat),1,99999)
	best=clampf(float(f.get_value("life","lap",.0)),0.,36000.)
	if not is_finite(best) or best<48.:best=0.
	loan=clampi(int(f.get_value("life","loan",-1)),-1,P.BOOKS.size()-1)
	returns=clampi(int(f.get_value("life","returns",0)),0,999999)
	var b=f.get_value("life","pages",[])
	var c=f.get_value("life","read",[])
	for i in P.BOOKS.size():
		if b is Array and i<b.size():bookmarks[i]=clampi(int(b[i]),0,2)
		if c is Array and i<c.size():pages_seen[i]=clampi(int(c[i]),0,7)
	order_no=clampi(int(f.get_value("life","number",0)),0,99999)
	var t=f.get_value("life","tea",[])
	if t is Array and t.size()==2:
		sugar=clampi(int(t[0]),0,3);ice=clampi(int(t[1]),0,2)
	bites=clampi(int(f.get_value("life","bites",0)),0,999999)
	track.assisted=bool(f.get_value("life","direction",true))
	company.power=bool(f.get_value("life","desk_light",false))
	var v=f.get_value("life","order",{})
	meal={}
	if v is Dictionary and P.FOOD.has(v.get("key","")):
		var kind=v.key
		var item=clampi(int(v.get("item",0)),0,2)
		var temp=v.get("temp","")
		if not temp in ICE and not temp in BREW:temp=""
		var sweet=v.get("sugar","")
		if sweet not in SUGAR:sweet=""
		meal={key=kind,item=item,temp=temp,sugar=sweet,portions=clampi(int(v.get("portions",3)),1,3)}

func award(id):
	stamps[id]=mini(99999,1+int(stamps.get(id,0)))
	game.save()
func available():
	return not game.arena.enabled and game.player.mode==0
func action_label():
	if seats.enabled:return "起身"
	if here=="stand":return "坐上看台"
	if here=="library" and loan>=0:return "阅读或归还  ·  "+P.BOOKS[loan][0]
	if here=="pump":return "关闭喷泉" if game.campus.water.jets_on else "开启喷泉"
	if here=="chat":return "和同学打招呼"
	if here=="seat" and not nearby.is_empty():return "坐下  ·  "+P.seat_tag(nearby.num)
	if here in P.FOOD and not meal.is_empty() and not nearby.is_empty():return "坐下用餐"
	if here in ["shade","pod"] and not nearby.is_empty():return "坐在花桌旁" if here=="shade" else "坐进阅读舱"
	return by_key[here][3] if by_key.has(here) else ""
func meal_name():
	return "" if meal.is_empty() else P.FOOD[meal.key][meal.item][0]
func drinking():
	return meal.get("key","") in ["coffee","tea"]
func clear_anchor():
	here="";peer=null;nearby={};survey=0.;last_point=Vector3.INF

func search():
	clear_anchor()
	var p=game.player.position
	last_point=p;survey=.149
	if not available() or seats.enabled or track.active:return
	if not game.player.grounded and absf(game.player.velocity.y)>.92:return
	var best_dist=INF
	for entry in stations:
		var delta=entry[1]-p
		if absf(delta.y)>1.17 or delta.length_squared()>entry[2]*entry[2]:continue
		var d=delta.length_squared()
		if d>=best_dist:continue
		# Occupied chairs do not hide an indoor encounter, solid partitions do.
		if d>1.76 and game.campus.cast(p+Vector3.UP*1.31,entry[1]+Vector3.UP*1.31,256):continue
		here=entry[0];anchor=entry[1];best_dist=d
	nearby=seats.nearest(p)
	if not nearby.is_empty():
		if nearby.kind in ["seat","stand","pod","shade"] or here=="" or here in P.FOOD or here==nearby.kind:
			here=nearby.kind;anchor=nearby.pos
		else:nearby={}
	find_student()
	if peer and here=="":here="chat";anchor=peer.position

func find_student():
	peer=null
	var p=game.player.position
	# A runner at full speed never stops mid-stride to chat.
	if game.campus.passers.visible:
		var closest=2.98*2.98
		for student in game.campus.passers.active+company.active:
			if not student.visible or student.speed>1.85 or absf(student.position.y-p.y)>.95:continue
			var dist=student.position.distance_squared_to(p)
			if dist>closest or dist<.081:continue
			if game.campus.cast(p+Vector3.UP*1.062,student.position+Vector3.UP*1.168,1|2):continue
			peer=student;closest=dist

func leave_world_action():
	if panel!="":close()
	seats.leave();track.cancel()
	if needs_save:finish_bite()
	props.left=0.
	if prep>0.:serve(false)
	stay=0.;wake=0.;served=0.
	drops.clear();clear_anchor()
	props.gear.visible=false
	company.hide_seated()
	game.player.avatar.material.set_shader_parameter("eating",.0)

func display(mode):
	if panel=="":game.origin_panel=""
	game.present("life")
	game.jumped=false;game.photo=false;game.ui.alert_time=0.
	panel=mode;setting=0;choice=0;wrong=false;feedback=""
	game.sound.play("select",-23.,1.082)
func close():
	if greeter:
		greeter.rotation.y=old_peer
		greeter=null
		if not old_camera.is_empty():
			game.cam.zoom=old_camera[2];game.cam.on_foot_eyes=old_camera[3];game.cam.alternate=old_camera[4]
			game.cam.align(old_camera[0],old_camera[1],false);old_camera.clear()
	if panel=="piano":keys.reset_session()
	if panel=="read":game.save()
	panel="";reading=-1
	game.present("")
	game.jumped=false;game.coach=0.;survey=0.
	props.update(self,0.)
func guide_open():
	if game.arena.enabled:
		game.ui.notice("按 Tab 回到日常漫游，再按 O 打开校园手册",2.4);return
	if game.player.mode==4 and game.player.wing.air_restart:return
	if track.active:
		game.ui.notice("正在计时　·　按 U 停止后再打开手册",1.8);return
	if here in by_key:guide=P.SPOTS.find(by_key[here])
	display("guide")
func travel(id):
	if not by_key.has(id):return
	close()
	if game.tour.go(game,by_key[id][1]):
		guide=P.SPOTS.find(by_key[id])
		game.ui.notice(by_key[id][2]+"　·　U 互动     O 校园手册",2.2)
		search()
func sit(where):
	seats.sit(where)
	here=where.kind
	props.update(self,0.)
	if here in ["seat","shade","pod"]:award(here)
	var txt="U 起身　·　鼠标环看"
	if not meal.is_empty():txt="餐点已摆好　·　X "+("喝一口" if drinking() else "吃一口")
	elif loan>=0 or here in ["shade","pod"]:txt="Z 打开书页　·　U 起身"
	if here=="seat":txt=P.seat_tag(where.num)+"　·　方向键换座　·　U 起身"
	game.ui.notice(txt,2.56 if here=="seat" else 1.95)
func leave_seat():
	seats.leave()
	game.sound.play("swish",-22.,1.15)
	search();props.update(self,0.)

func interact():
	if game.arena.enabled or game.player.mode!=0:
		game.ui.notice("日常漫游中步行靠近，再按 U 互动",2.)
		return
	if seats.enabled:
		leave_seat()
		return
	if track.active:
		track.cancel("计时已结束　·　回北弯道可重新开始")
		return
	if prep>0.:
		game.ui.notice("正在准备，请稍等一会儿",1.2)
		return
	search()
	if here=="":
		guide_open();return
	venue=here
	match venue:
		"seat","stand","shade","pod":
			if not nearby.is_empty():sit(nearby)
			elif here in ["shade","pod"]:open_reading()
			else:game.ui.notice("走近椅面再按 U",1.53)
		"library":
			display("library")
		"piano":
			display("piano");keys.reset_session()
		"lesson":
			display("lesson")
		"home":
			display("rest")
		"chat":greet()
		"track":
			display("track")
			choice=0 if track.assisted else 1
		"pump":pump()
		"mirror","pond":skip_stone(here)
		_:
			if venue in P.FOOD:
				if not meal.is_empty() and not nearby.is_empty():sit(nearby)
				else:
					display("food")
					if not meal.is_empty():feedback="手里还有"+meal_name()+"，X 可以先尝一口"

func open_reading():
	if loan<0 and not here in ["shade","pod","library","lesson"]:
		game.ui.notice("先在图书馆借书，或到阅读舱试读　·　O 校园手册",2.3)
		return
	sample=loan<0
	reading=choice if sample and panel=="library" else 0 if sample else loan
	page=bookmarks[reading]
	display("read")
	read_page()
func read_page():
	if reading<0:return
	bookmarks[reading]=page
	pages_seen[reading]=pages_seen[reading] | (1<<page)
	props.update(self,0.)
	game.sound.play("swish",-18.,1.03+.04*page)
	game.save()

func borrow():
	if loan>=0:
		if choice==0:open_reading();return
		var finished=pages_seen[loan]==7
		var name1=P.BOOKS[loan][0]
		if finished:returns+=1
		loan=-1
		close();game.save()
		game.ui.notice("已归还《"+name1+"》　·　"+("读完了整本书" if finished else "已留好书签"),2.41)
		game.sound.play("return",-17.,1.08)
		return
	loan=choice;award("library")
	close()
	game.ui.notice("借到《"+P.BOOKS[loan][0]+"》　·　Z 阅读，O 可找阅读舱",2.69)
	game.sound.play("stamp",-17.,1.12)

func ordering():
	if not meal.is_empty():
		close();eat()
		return
	var liquid=venue in ["tea","coffee"]
	order={key=venue,item=choice,sugar=SUGAR[sugar] if liquid else "",temp=(BREW if venue=="coffee" else ICE)[ice] if liquid else "",portions=3}
	order_no=order_no%999+1
	prep=1.74 if liquid else 2.08
	close()
	game.sound.play("switch",-17.,.81)
	game.ui.notice("已点 "+P.FOOD[venue][choice][0]+"　·　取餐号 %03d"%order_no,1.26)

func serve(notify=true):
	if order.is_empty():return
	meal=order;order={};prep=0.;served=2.12
	award(meal.key)
	props.update(self,0.)
	if notify:
		game.sound.play("stamp",-16.,1.27)
		game.ui.notice("已取 "+meal_name()+"　·　X "+("喝一口" if drinking() else "吃一口")+"　·　O 找座位",2.61)

func eat():
	if meal.is_empty() or props.left>0. or not available() or track.active:return
	props.left=.86
	game.sound.play("swish" if drinking() else "select",-17. if drinking() else -19.,.74 if drinking() else 1.19)
	bites+=1
	needs_save=true
func finish_bite():
	if meal.is_empty() or not needs_save:return
	needs_save=false
	meal.portions-=1
	if meal.portions<=0:
		var end="喝完了　·　杯子已收好" if drinking() else "吃完了　·　餐具已收好"
		meal={};game.ui.notice(end,1.85);game.sound.play("return",-19.,1.21)
	else:
		game.sound.play("select",-23.,.91+float(3-meal.portions)*.1)
	game.save()

func greet():
	if not is_instance_valid(peer):return
	greeter=peer
	old_peer=greeter.rotation.y
	if greeter.has_meta("seated"):
		company.pose(greeter,game.elapsed,true)
	else:
		var d=game.player.position-greeter.position
		greeter.rotation.y=atan2(d.x,d.z)
		greeter.posture(game.campus.passers.time,.0,.0)
	chat_stage=0;chat_answer=0
	help_topics=ASK.duplicate()
	replies=ANSWERS.duplicate(true)
	if here in P.FOOD or here in ["shade","pod","library","seat"]:
		help_topics[1]="饭后去哪里散步？"
		replies[1]=["pond","去问津园走走吧，能看到小帆船。\n在桥边按 U，还能打水漂。"]
	if here in ["lesson","library","pod"]:
		help_topics[0]="哪里可以坐着读书？"
		replies[0]=["shade","试试 XIT 的花桌吧，旁边有小圆凳。\n我喜欢靠着花坛读，那里有树荫。"]
	if here in ["lesson","rice","buffet","home"]:
		help_topics[2]="想换换心情"
		replies[2]=["tea","去学生街喝杯茶怎么样？\n我喜欢青提乌龙，三分糖、少冰。"]
	if loan>=0:
		help_topics[0]="借来的书怎么还？"
		replies[0]=["library","回主图书馆的一楼门厅就行。\n借阅台会替你留下读到的页码。"]
	var cam=game.cam
	old_camera=[cam.yaw,cam.pitch,cam.zoom,cam.on_foot_eyes,cam.alternate]
	cam.on_foot_eyes=true
	cam.alternate=0
	var from=game.player.position+Vector3.UP*(.761 if seats.enabled else 1.568)
	var to=greeter.position+Vector3.UP*(.783 if greeter.has_meta("seated") else greeter.peak*.88)
	var dir=(to-from).normalized()
	cam.align(game.player.yaw_to(dir)+.193,clampf(asin(dir.y)-.086,-.96,.86),false)
	display("chat")
func talk():
	if chat_stage==1:
		travel(replies[chat_answer][0])
		return
	chat_answer=choice
	chat_stage=1
	award("chat");game.sound.play("select",-18.,1.05)
func pump():
	var w=game.campus.water
	w.jets_on=not w.jets_on;w.arcs.visible=w.jets_on
	w.water_mat.set_shader_parameter("pumps",w.jets_on)
	w.last_frame=-100
	if w.jets_on:
		for i in 6:
			var a=i*TAU/6.
			w.splash(w.center_gear+Vector3(sin(a),0.,cos(a))*3.7,.47,-17.)
	game.ui.notice("齿轮水庭　·　"+("喷泉已开启" if w.jets_on else "喷泉已关闭"),1.771)
	game.sound.play("switch",-19.,.83)
	award("pump")
func skip_stone(id):
	if not drops.is_empty():return
	var v=game.tour.stops[by_key[id][1]]
	var w=game.campus.water
	var origin=game.player.position
	var heading=(game.campus.v(v.at)-game.campus.v(v.eye)).slide(Vector3.UP).normalized()
	# Use only real water colliders. No spray can originate on the path or the coping.
	for a in [.0,-.24,.24,.48,-.48,-.94,.94]:
		var dir=heading.rotated(Vector3.UP,a)
		var p=origin
		var candidates=[]
		for j in 32:
			p+=dir*.634
			var hit=game.campus.cast(p+Vector3.UP*3.,p-Vector3.UP*6.,w.DEPTH)
			if hit.is_empty():continue
			if hit.position.distance_to(origin)<2.1:continue
			var above=game.campus.cast(hit.position+Vector3.UP*2.56,hit.position+Vector3.UP*.06,1)
			if not above:candidates.append(hit.position)
		if candidates.size()>=3:
			for i in 3:drops.append(candidates[mini(i*3,candidates.size()-3+i)])
			break
	if drops.is_empty():
		game.ui.notice("往水边走几步，再试一次",1.45)
		return
	drop_delay=.081
	var face=drops[1]-origin
	game.cam.yaw=game.player.yaw_to(face);game.cam.pitch=-.28
	game.cam.delay=2.7
	game.sound.play("swish",-20.,1.3)
	award(id)

func rest():
	var t=[0,1,3,2][choice]
	close()
	game.campus.set_light(t);wake=1.06
	award("home")
	game.sound.play("resume",-17.,.89)
	game.ui.notice(["睡到清晨，早上好","午休结束，正是夕照","晚自习后，亮起了路灯","窗外的阳光柔和了些"][choice],2.8)
func quiz():
	var pool=[0,1,2,3,4,5]
	pool.shuffle();questions=pool.slice(0,3);question=0
	display("quiz")
func answer():
	var item=P.QUIZ[questions[question]]
	if feedback!="":
		if not wrong:question+=1
		if question>=3:
			award("lesson");close()
			game.ui.notice("厚德随堂小测　·　三题全部完成",2.3)
			game.sound.play("stamp",-16.,1.02)
			return
		feedback="";wrong=false;choice=0
		return
	wrong=choice!=item[2]
	feedback=("再想一想。 " if wrong else "答对了！ ")+item[3]
	game.sound.play("select",-17.,.76 if wrong else 1.31)

func focus():
	stay=[30.,300.,1500.][choice]
	desk_note=int(stay)
	close()
	if not nearby.is_empty() and nearby.kind=="lesson":sit(nearby)
	game.sound.play("resume",-21.,.846)
	game.ui.notice("自习开始　·　U 提前结束，暂停时停止计时",2.18)
func end_study(completed):
	if seats.enabled and seats.current.kind=="lesson":leave_seat()
	if completed:
		award("lesson")
		game.ui.notice("自习结束，起来活动一下吧",2.62)
		game.sound.play("stamp",-14.,.92)
	else:game.ui.notice("本次自习已结束",1.62)
	stay=0.
func tick(dt):
	company.step(dt)
	if prep>0.:
		prep=maxf(0.,prep-dt)
		if prep<=.0:serve()
	served=maxf(0.,served-dt)
	wake=maxf(0.,wake-dt)
	if not available():
		clear_anchor()
		props.gear.visible=false
		return
	if stay>0.:
		stay=maxf(0.,stay-dt)
		if stay<=0.:end_study(true)
	if not drops.is_empty():
		drop_delay-=dt
		if drop_delay<=0.:
			var force=.18+.14*drops.size()
			game.campus.water.splash(drops.pop_front(),force,-14.,true)
			drop_delay=.27
	track.tick(dt)
	props.update(self,dt)
	if needs_save and props.left<.36:finish_bite()
	survey-=dt
	if seats.enabled:
		if survey<=0.:
			find_student()
			survey=.344
		return
	if track.active:return
	if survey<=0. or last_point.distance_squared_to(game.player.position)>.48:search()

func tick_panel(dt):
	if game.show=="life":
		if panel=="piano":keys.step(dt)
		if seats.enabled:seats.idle(dt)
		if panel=="chat" and greeter:
			if greeter.has_meta("seated"):company.pose(greeter,game.elapsed,true)
			else:
				greeter.posture(game.elapsed,.0,.0)
				greeter.rotate_bone("head",sin(game.elapsed*3.6)*3.2,1.,-1.6)
		props.update(self,0.)

func options():
	match panel:
		"food":return [] if not meal.is_empty() else P.FOOD[venue].map(func(q):return q[0])
		"library":return ["继续阅读","归还这本书"] if loan>=0 else P.BOOKS.map(func(q):return q[0])
		"chat":return help_topics if chat_stage==0 else []
		"rest":return ["睡到清晨","午休至夕照","等到天黑","睡到阴天"]
		"lesson":return ["安静自习","随堂小测","读一本书"]
		"study":return ["半分钟","五分钟","二十五分钟"]
		"quiz":return P.QUIZ[questions[question]][1] if feedback=="" else []
		"track":return ["辅助转弯","自己控制方向"]
	return []
func adjust(direction):
	if panel=="guide":
		guide=posmod(guide+direction,P.SPOTS.size())
	elif panel=="read":
		var at=clampi(page+direction,0,2)
		if at!=page:page=at;read_page()
		return
	elif panel=="food" and setting>0:
		if setting==1:sugar=posmod(sugar+direction,SUGAR.size())
		else:ice=posmod(ice+direction,3)
	else:
		var amount=options().size()
		if amount==0:return
		choice=posmod(choice+direction,amount)
	game.sound.play("select",-22.,.947)
func accept():
	match panel:
		"guide":travel(P.SPOTS[guide][0])
		"food":ordering()
		"library":borrow()
		"read":
			if page<2:adjust(1)
			else:
				close()
				game.ui.notice("书签留在第 3 页　·　随时可重读" if sample else "读到最后一页了　·　可去图书馆还书",2.11)
		"rest":rest()
		"chat":talk()
		"lesson":
			if choice==0:display("study")
			elif choice==1:quiz()
			else:open_reading()
		"study":focus()
		"quiz":answer()
		"piano":keys.listen(keys.stage in ["hear","echo"])
		"track":
			track.assisted=choice==0
			close();track.begin();game.save()
func play_note(n):
	if keys.strike(n):
		award("piano");game.sound.play("stamp",-20.,1.2)
func has_modifiers():return panel=="food" and venue in ["tea","coffee"] and meal.is_empty()
func key(code):
	if panel=="":
		if code==KEY_O and game.show in ["","home","pause"]:
			if game.show=="home":
				game.preferred=false
				game.start_game()
			if game.show=="pause":game.present("")
			guide_open()
			return true
		if game.show!="" or not available():return false
		if seats.shift_seat(code):
			props.update(self,0.)
			return true
		if code==KEY_U:
			if stay>0.:end_study(false)
			else:interact()
			return true
		if code==KEY_L and here=="home":company.toggle();return true
		if code==KEY_X and not meal.is_empty():eat();return true
		if code==KEY_Z and not track.active:open_reading();return true
		if code==KEY_Y and not track.active:
			find_student()
			if peer:greet()
			else:game.ui.notice("走近同学，按 Y 打招呼",1.6)
			return true
		if code==KEY_SPACE and seats.enabled:
			if stay>0.:end_study(false)
			else:leave_seat()
			return true
		return false
	if code in [KEY_F2,KEY_F3,KEY_F11]:return false
	if code==KEY_ESCAPE or (panel=="guide" and code==KEY_O):
		close();return true
	if code==KEY_O:
		close();guide_open();return true
	if panel=="piano":
		if code in keys.KEYS:play_note(keys.KEYS.find(code))
		elif code in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_U]:accept()
		elif code==KEY_R:keys.reset_session()
		return true
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_U,KEY_SPACE]:accept();return true
	if panel=="food" and code==KEY_X and not meal.is_empty():accept();return true
	if code==KEY_Z and panel=="read":close();return true
	if code==KEY_B and panel in ["food","home","rest","lesson"] and not nearby.is_empty():
		close();sit(nearby);return true
	if code in [KEY_LEFT,KEY_A]:adjust(-1)
	if code in [KEY_RIGHT,KEY_D]:adjust(1)
	if code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_TAB]:
		var step=-1 if code in [KEY_UP,KEY_W] else 1
		if has_modifiers():setting=posmod(setting+step,3)
		elif panel=="guide":adjust(4*step)
		else:adjust(step)
	return true
func click(s:String):
	if s=="handbook":key(KEY_O);return
	if panel=="":return
	if s=="exit":close()
	elif s=="ok":accept()
	elif s=="prev":adjust(-1)
	elif s=="next":adjust(1)
	elif s=="sit":key(KEY_B)
	elif s=="reset":key(KEY_R)
	elif s.begins_with("go"):
		guide=int(s.substr(2))
		accept()
	elif s.begins_with("opt"):
		choice=int(s.substr(3));setting=0
	elif s.begins_with("sweet"):
		sugar=int(s.substr(5));setting=1
	elif s.begins_with("temp"):
		ice=int(s.substr(4));setting=2
	elif s.begins_with("play"):
		play_note(int(s.substr(4)))
