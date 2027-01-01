extends RefCounted
# An advisory only. No token, profile upload, downloaded executable or remote code.
const REPO="https://github.com/yuangug/Naiwa-XIT"
const API="https://api.github.com/repos/yuangug/Naiwa-XIT/releases/latest"
const CACHE="user://updates.cfg"
var g
var current=""
var latest=""
var asset=""
var nbytes=0
var notes=[]
var state="idle"
var opened=""
var active=0
var skipped=""
var pending=false
var fetch:HTTPRequest
var manual=false
var url_opened=""
var launch_error=false
var started=0
var focused=false
var automatic=true
var check_at=0
var lock_until=0

func attach(game):
	g=game
	current=ProjectSettings.get_setting("application/config/version","0.0.0")
	if g.qa!="":return
	var cfg=ConfigFile.new()
	if cfg.load(CACHE)==OK:
		skipped=str(cfg.get_value("windows","skip",""))
		automatic=cfg.get_value("windows","automatic",true)!=false
	if automatic and "--lotus-local" not in OS.get_cmdline_user_args():check(false)

func save():
	if g.qa!="":return
	var cfg=ConfigFile.new()
	cfg.set_value("windows","skip",skipped)
	cfg.set_value("windows","automatic",automatic)
	if cfg.save(CACHE)!=OK:g.ui.notice("设置暂时无法保存")

static func parts(s:String)->PackedInt32Array:
	var r=PackedInt32Array()
	var v=s.trim_prefix("v").split(".")
	if s.length()>22 or v.size()!=3:return r
	for i in v:
		if i.length()>4 or not i.is_valid_int() or str(int(i))!=i or int(i)<0:return PackedInt32Array()
		r.append(int(i))
	return r
static func newer(a:String,b:String)->bool:
	var p=parts(a);var q=parts(b)
	if p.size()!=3 or q.size()!=3:return false
	for j in 3:
		if p[j]!=q[j]:return p[j]>q[j]
	return false

# Only link to the exact repo. Asset URLs, HTML and Markdown from the response
# never become executable links. If the naming scheme changes use the release page.
func ingest(data)->bool:
	if not data is Dictionary or data.get("draft",true)!=false or data.get("prerelease",true)!=false:return false
	var tag=data.get("tag_name")
	if not tag is String or parts(tag).size()!=3:return false
	if data.get("html_url","")!=REPO+"/releases/tag/"+tag:return false
	var target=tag.trim_prefix("v")
	var assets=data.get("assets",[])
	if not assets is Array:return false
	var allowed=["Naiwa-XIT.exe","Naiwa-XIT-"+target+".exe"]
	var chosen="";var size_bytes=0
	for a in assets:
		if not a is Dictionary or a.get("state")!="uploaded":continue
		var name=a.get("name","")
		if name not in allowed:continue
		var total=a.get("size",0)
		if typeof(total) not in [TYPE_FLOAT,TYPE_INT] or total<1 or total>8589934592:continue
		var url=REPO+"/releases/download/"+tag+"/"+name
		if a.get("browser_download_url","")!=url:continue
		chosen=url;size_bytes=int(total)
		if name==allowed[0]:break
	latest=target;asset=chosen;nbytes=size_bytes;notes.clear()
	var msg=data.get("body","")
	if msg is String:
		for line in msg.left(3500).split("\n"):
			var s=line.strip_edges()
			if not (s.begins_with("- ") or s.begins_with("* ")):continue
			s=s.substr(2).replace("**","").replace("`","").strip_edges()
			if s.is_empty() or s.contains("://") or s.contains("[") or s.contains("<") or s.contains("SHA256"):continue
			notes.append(s.left(28)+"…" if s.length()>29 else s)
			if notes.size()==2:break
	return true

func check(by_hand=true):
	if by_hand:show("update")
	if is_instance_valid(fetch):
		if by_hand:manual=true
		return
	if Time.get_ticks_msec()<lock_until:return
	manual=by_hand
	state="checking"
	fetch=HTTPRequest.new()
	g.add_child(fetch)
	fetch.use_threads=true
	fetch.timeout=8.0
	fetch.body_size_limit=524288
	fetch.max_redirects=0
	fetch.request_completed.connect(receive,CONNECT_ONE_SHOT)
	var status=fetch.request(API,PackedStringArray(["User-Agent: Naiwa-XIT/"+current,"Accept: application/vnd.github+json"]))
	if status!=OK:receive(-1,0,[],PackedByteArray())

func receive(status,number,_headers,body):
	if is_instance_valid(fetch):
		fetch.queue_free();fetch=null
	var valid=status==HTTPRequest.RESULT_SUCCESS and number==200 and body.size()<=524288 and ingest(JSON.parse_string(body.get_string_from_utf8()))
	state=("new" if newer(latest,current) else "current") if valid else "offline"
	lock_until=Time.get_ticks_msec()+(9000 if valid else 1100)
	if number==403 or number==429:lock_until=Time.get_ticks_msec()+60000
	pending=not manual and state=="new" and latest!=skipped
	manual=false
	if opened=="update":
		active=0;focused=false;started=Time.get_ticks_msec()
	check_at=Time.get_ticks_msec()

func tick():
	if pending and g.show=="home" and opened=="" and g.loaded:
		pending=false;show("update")
		# Enter was normally used to start a game. An unsolicited dialog must not launch a download.
		active=1;focused=true
func show(panel):
	opened=panel;active=0;focused=false;started=Time.get_ticks_msec();launch_error=false
	# Discard hit boxes from the previous page before accepting another click.
	g.ui.commands.clear();g.ui.queue_redraw()
func close():
	pending=false
	show("")
func choices():
	if opened=="places":return ["tour","city","foodside","district","live_street","campus_trail","close"]
	match state:
		"new":return ["download","later","notes","skip","automatic","close"]
		"offline":return ["retry","later","notes","automatic","close"]
		"checking":return ["later","automatic","close"]
		_:return ["later","notes","automatic","close"]
func link(url):
	url_opened=url
	if g.qa!="":return
	launch_error=OS.shell_open(url)!=OK
func run(action):
	if opened=="":
		if g.show!="home":return
		if action=="check":
			if state=="new":show("update")
			else:check()
		if action=="places":show("places")
		return
	if action not in choices():return
	match action:
		"retry":check()
		"notes":link(REPO+"/releases/latest")
		"automatic":
			automatic=not automatic;save()
		"download":link(asset if asset!="" else REPO+"/releases/latest")
		"skip":
			skipped=latest;save();close()
		"close","later":close()
		_:
			close();g.dispatch(action)
func key(code,reverse=false):
	if opened=="":return false
	var list=choices()
	match code:
		KEY_ESCAPE:close()
		KEY_TAB,KEY_RIGHT,KEY_DOWN,KEY_LEFT,KEY_UP:
			var step=-1 if code in [KEY_LEFT,KEY_UP] or (code==KEY_TAB and reverse) else 1
			if opened=="places" and code in [KEY_UP,KEY_DOWN]:step*=2
			active=posmod(active+step,list.size());focused=true
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if Time.get_ticks_msec()-started>190:run(list[active])
		KEY_F11:g.dispatch("full")
	return true

func wall_label():
	if launch_error:return "未能打开浏览器，请前往 GitHub 搜索 yuangug/Naiwa-XIT"
	if state=="checking":return "正在连接 GitHub，关闭后仍可继续游戏。"
	if state=="offline":
		if lock_until-Time.get_ticks_msec()>3000:return "GitHub 暂时限制了请求，请稍后重试。"
		return "暂时无法连接 GitHub，检查网络后可以重试。"
	if state=="new":return "通过浏览器下载，双击新文件即可沿用本机存档。" if asset!="" else "请前往 GitHub 发布页查看最新版本的下载方式。"
	return "下次有新的正式版，会在主菜单提醒你。" if automatic else "已关闭启动检查，随时可以在主菜单手动检查。"
