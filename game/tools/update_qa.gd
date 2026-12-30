extends Node
var runner
var g
var u
func ok(name,v,info=null):
	runner.test_status[name]={"passed":bool(v),"info":info}
	print("CHECK ",name," ",bool(v)," ",str(info).left(96))
func touch(cmd):
	for item in g.ui.commands:
		if item[1]==cmd:
			return g.ui.handle_mouse(item[0].get_center()*g.ui.scaler+g.ui.origin)
	return false
func release(tag:String):
	var url=u.REPO+"/releases/download/"+tag+"/Naiwa-XIT.exe"
	return {"prerelease":false,"draft":false,"tag_name":tag,"html_url":u.REPO+"/releases/tag/"+tag,"body":"## 版本说明\n- 新增好友联机大厅，可与手机玩家一起进入房间。\n- 优化校园光影与载具表现，修复了切换载具时偶发的画面闪烁问题。\n- 某项其他修复","assets":[{"state":"uploaded","name":"Naiwa-XIT.exe","browser_download_url":url,"size":1584222032}]}
func run(q,plan):
	runner=q;g=q.g;u=g.updates
	await q.snap("home")
	if plan=="update_live":
		g.handle_key(KEY_U)
		ok("request_started",u.opened=="update" and u.state=="checking")
		await q.snap("checking")
		var finish=Time.get_ticks_msec()+12000
		while u.state=="checking" and Time.get_ticks_msec()<finish:await get_tree().process_frame
		ok("github",u.latest!="" and u.state in ["current","new"],[u.current,u.latest,u.state,u.nbytes,u.asset])
		await q.snap("live")
		g.handle_key(KEY_ESCAPE)
		ok("return",u.opened=="" and g.show=="home")
		return
	ok("version",u.current=="3.7.3",u.current)
	ok("versions",u.newer("v3.10.0","3.9.9") and u.newer("4.0.0","3.11.99") and not u.newer("v3.7.3",u.current) and not u.newer("3.7.2",u.current))
	for name in ["", "v03.2.4","4.2","v4.0.0-beta","3.6.7.9","7.7.7/","-1.0.0","9.8.8?x"]:
		ok("invalid "+name,not u.newer(name,u.current))
	var r=release("v3.8.0")
	r.draft=true;ok("draft",not u.ingest(r))
	r.draft=false;r.prerelease=true;ok("preview",not u.ingest(r))
	r.prerelease=false;r.html_url="https://example.org"
	ok("wrong repo",not u.ingest(r))
	r=release("v3.8.0");r.assets[0].browser_download_url="https://example.org"
	ok("foreign exe",u.ingest(r) and not u.asset)
	ok("receive current",u.ingest(release("v3.7.3")))
	u.receive(0,200,[],JSON.stringify(release("v3.7.3")).to_utf8_buffer())
	await q.wait_draw()
	ok("quiet latest",u.opened=="" and u.state=="current")
	ok("manual from menu",touch("launch_check") and u.opened=="update")
	await q.snap("current")
	ok("toggle off",touch("launch_automatic") and not u.automatic)
	await q.wait_draw()
	ok("toggle on",touch("launch_automatic") and u.automatic)
	g.handle_key(KEY_ESCAPE)
	u.manual=false;u.receive(1,0,[],PackedByteArray());await q.wait_draw()
	ok("offline quiet",u.state=="offline" and u.opened=="")
	g.handle_key(KEY_U)
	await q.snap("offline")
	ok("offline manual",u.opened=="update" and u.state=="offline")
	g.handle_key(KEY_ESCAPE)
	u.manual=false
	g.dispatch("start");await q.wait_draw()
	var blob=JSON.stringify(release("v3.8.0")).to_utf8_buffer()
	u.receive(0,200,[],blob);await q.wait_draw()
	ok("no interruption",g.show=="" and u.opened=="" and u.pending)
	g.dispatch("home")
	await q.snap("available",15)
	ok("prompt",u.opened=="update" and u.state=="new" and u.latest=="3.8.0" and u.notes.size()==2)
	var original=g.player.avatar.index
	g.handle_key(KEY_F2);g.dispatch("start");g.dispatch("next");g.handle_key(KEY_C)
	ok("modal",g.show=="home" and g.player.avatar.index==original)
	ok("safe default",u.active==1 and u.focused)
	g.handle_key(KEY_TAB);await q.wait_draw()
	ok("keyboard",u.active==2)
	u.key(KEY_TAB,true);u.key(KEY_TAB,true);u.started=0
	g.handle_key(KEY_ENTER)
	ok("trusted download",u.url_opened==u.REPO+"/releases/download/v3.8.0/Naiwa-XIT.exe")
	ok("notes",touch("launch_notes") and u.url_opened==u.REPO+"/releases/latest")
	ok("defer",touch("launch_later") and u.opened=="")
	await q.wait_draw()
	g.handle_key(KEY_U);await q.wait_draw()
	ok("skip",touch("launch_skip") and u.skipped=="3.8.0" and u.opened=="")
	u.receive(0,200,[],blob);await q.wait_draw()
	ok("skip respected",u.opened=="")
	u.receive(0,200,[],JSON.stringify(release("v3.8.1")).to_utf8_buffer());await q.wait_draw()
	ok("next version visible",u.opened=="update" and u.latest=="3.8.1")
	ok("dismiss",touch("launch_close") and u.opened=="")
	await q.wait_draw()
	ok("places",touch("launch_places") and u.opened=="places")
	await q.snap("places")
	ok("navigate",touch("launch_tour") and g.show=="tour" and u.opened=="")
	g.dispatch("back");g.dispatch("home");g.dispatch("mode1")
	await q.snap("sandbox")
	ok("resume playing",touch("start") and g.show=="" and g.arena.enabled)
