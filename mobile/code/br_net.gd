extends Node
# Single outstanding request. HTTPClient keeps the native TLS socket; the
# browser's fetch implementation performs its own connection pooling.
var endpoint=""
var token=""
var room=""
var invited=""
var listed=[]
var public_room=false
var slot=0
var zone=0
var mode=0
var match_seed=1
var count=0
var leader=false
var pending=""
var planned=""
var data=""
var planned_data={}
var message=""
var status=""
var available=false
var running=false
var joined=false
var next=0
var since=0
var delay_ms=0
var retries=0
var http
var fetch
var response=PackedByteArray()
var written=false
var code=0
var origin=""
var game
var bridge
var last_valid=0
var begin=false
var stopped=false
var live=false
var opening=false
var interval=112
var local_test=false
var people=[]
var notice=""
var notice_until=0
var delayed_start=false
var notified=false
const ERRORS={"version":"版本不一致，请更新后重试","closed":"房间已关闭或房间码有误","full":"这个房间已满","playing":"对局已开始","owner":"需要房主开始对局","busy":"服务器繁忙，请稍后再试","sync":"同步数据未通过检查","quota":"服务器本月流量已达限额","waiting":"尚未开始","format":"请求无效，请更新客户端"}
func setup(g):
	game=g
	if OS.has_feature("web"):
		bridge=Engine.get_singleton("JavaScriptBridge").get_interface("window")
		origin=str(bridge.location.origin)+"/"
		var query=str(bridge.location.search).trim_prefix("?")
		for entry in query.split("&"):
			if entry.begins_with("battle="):invited=filter(entry.trim_prefix("battle="))
	else:
		origin=load("res://code/room_wire.gd").setting()
		var url=OS.get_environment("XIT_LOCAL_MATCH")
		if (OS.has_feature("editor") or g.qa.begins_with("br")) and url.begins_with("http://127.0.0.1:"):
			origin=url.trim_suffix("/")+"/";local_test=true
	endpoint=origin+"api/match"
func filter(value,entry=false):
	var text=value.strip_edges().to_upper()
	if "BATTLE=" in text:text=text.split("BATTLE=")[1].split("&")[0]
	var out=""
	for c in text:
		if c in "23456789ABCDEFGHJKLMNPQRSTUVWXYZ":out+=c
	return out.left(8 if entry and out.is_valid_int() else 6)
func invite():
	return origin+"?battle="+room
func copy():
	if bridge:
		DisplayServer.clipboard_set(invite())
	else:DisplayServer.clipboard_set(invite())
func fresh():
	token=Crypto.new().generate_random_bytes(16).hex_encode()
	joined=false;running=false;room="";count=0;slot=0;retries=0
	begin=false;stopped=false;message="";last_valid=0
	people=[];delayed_start=false;notice="";notice_until=0
func create(format_id,area,is_open):
	if opening or joined:return
	fresh();mode=int(format_id);zone=area;public_room=is_open;opening=true
	queue("create",{mode=mode,zone=zone,public=public_room,skin=game.battle.skin})
func join(key):
	if opening or joined:return
	var clean=filter(key,true)
	if clean.length()!=6:message="请输入六位房间码";return
	fresh();room=clean;opening=true
	queue("join",{skin=game.battle.skin})
func start():
	if joined and leader and not running:
		if planned=="pick" or pending=="pick":delayed_start=true
		else:queue("start")
func select(values):
	if not joined or running or planned=="start" or pending=="start":return
	if planned=="pick":planned_data.merge(values,true)
	else:queue("pick",values)
func directory():
	if joined or opening or pending!="" or planned!="":return
	queue("list")
func queue(op,body={}):
	planned=op;planned_data=body;next=0
	if op!="list":message=""
func socket_down():
	if http:http.close();http=null
	if fetch:
		fetch.cancel_request();fetch.queue_free();fetch=null
	pending="";written=false
func leave():
	if joined and room!="" and is_inside_tree():
		var bye=HTTPRequest.new();add_child(bye);bye.timeout=2.3
		bye.request_completed.connect(func(_a,_b,_c,_d):bye.queue_free())
		var err=bye.request(endpoint,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify({op="leave",v=382,code=room,token=token}))
		if err:bye.queue_free()
	socket_down();fresh();planned="";planned_data={};opening=false;leader=false;listed=[];next=0
func send(op,body):
	since=Time.get_ticks_msec()
	pending=op;written=false;code=0;response=PackedByteArray()
	var value={v=382,op=op,code=room,token=token}
	value.merge(body,true)
	if op=="tick" and leader and game.weather.requested>=0:value.wx=game.weather.snapshot_request()
	data=JSON.stringify(value)
	if origin=="":fail("offline");return
	if bridge:
		fetch=HTTPRequest.new();add_child(fetch)
		fetch.timeout=5.;fetch.body_size_limit=49152
		fetch.request_completed.connect(web_done)
		var err=fetch.request(endpoint,["Content-Type: application/json"],HTTPClient.METHOD_POST,data)
		if err:fail("offline")
		return
	if not http or http.get_status()!=HTTPClient.STATUS_CONNECTED:
		if http:http.close()
		http=HTTPClient.new()
		var secure=origin.begins_with("https:")
		var net=origin.trim_suffix("/").split("://")[1]
		var address=net.get_slice(":",0)
		var port=int(net.get_slice(":",1)) if ":" in net else (443 if secure else 80)
		var err=http.connect_to_host(address,port,TLSOptions.client() if secure else null)
		if err:fail("offline")
func web_done(result,status_code,_h,buf):
	fetch.queue_free();fetch=null
	if result!=HTTPRequest.RESULT_SUCCESS:fail("offline");return
	code=status_code;response=buf;read_packet()
func pump():
	if Time.get_ticks_msec()-since>5300:fail("offline");return
	if bridge or http==null:return
	for turn in 4:
		http.poll()
		match http.get_status():
			HTTPClient.STATUS_CONNECTED:
				if written:read_packet();return
				var e=http.request(HTTPClient.METHOD_POST,"/api/match",["Content-Type: application/json","Accept-Encoding: identity","Connection: keep-alive"],data)
				if e:fail("offline");return
				written=true;return
			HTTPClient.STATUS_BODY:
				if code==0:code=http.get_response_code()
				var piece=http.read_response_body_chunk()
				response.append_array(piece)
				if response.size()>49152:fail("format");return
				if http.get_status()==HTTPClient.STATUS_CONNECTED:read_packet();return
				if piece.is_empty():return
			HTTPClient.STATUS_CONNECTING,HTTPClient.STATUS_REQUESTING,HTTPClient.STATUS_RESOLVING:return
			_:
				if code==200 and not response.is_empty():read_packet()
				else:fail("offline")
				return
func fail(err):
	var what=pending
	socket_down()
	retries+=1
	message=ERRORS.get(err,"暂时无法连接，可先玩单机")
	next=Time.get_ticks_msec()+mini(3500,410*retries)
	if what=="list":listed=[];next+=5900;return
	if joined and err=="offline" and retries<5:
		message="正在重连…";return
	opening=false
	if joined:stopped=true
	joined=false;running=false;planned=""
func read_packet():
	var result=JSON.parse_string(response.get_string_from_utf8())
	if not result is Dictionary:fail("offline");return
	if code!=200 or result.has("error"):fail(str(result.get("error","offline")));return
	var op=pending
	pending="";written=false;retries=0;message="";available=true
	last_valid=Time.get_ticks_msec()
	delay_ms=last_valid-since
	next=last_valid+795
	if op=="list":
		listed=result.get("rooms",[]);next=last_valid+5700;return
	if op=="tick":
		next=maxi(last_valid+2,since+interval)
		var sim=game.battle.sim
		if sim==null or not sim.online:return
		game.weather.receive_room(result.get("wx"))
		if leader:
			for entry in result.get("inputs",[]):
				if entry is Array and entry.size()==2 and entry[1] is Array:sim.receive(int(entry[0]),entry[1])
		else:sim.apply(result.get("frame",[]))
		return
	joined=true;opening=false;room=result.code;slot=int(result.slot)
	leader=slot==0;count=int(result.count);match_seed=int(result.seed);mode=int(result.mode);zone=int(result.zone)
	public_room=result.public
	people=result.get("people",[])
	if people.size()!=count or slot<0 or slot>=count:fail("version");return
	if result.get("notice","")!="":
		notice={"changed":"赛制已改变，请重新选位","taken":"这个位置刚被选走，请选其他位置","capacity":"已有玩家人数超过这个赛制的上限"}.get(result.notice,"请选择其他位置")
		notice_until=last_valid+2450;delayed_start=false
	game.battle.mode=mode;game.battle.pair=mode!=0 and mode!=8
	if planned!="pick":game.battle.skin=int(people[slot][1])
	if op=="pick" and delayed_start and planned=="":
		delayed_start=false;queue("start")
	next=last_valid+510
	if result.playing and not running:
		game.weather.receive_room(result.get("wx"))
		running=true;begin=true;next=0
func poll(list_screen):
	if pending!="":
		pump()
		if pending!="":return
	var now=Time.get_ticks_msec()
	if planned!="":
		var op=planned;planned=""
		send(op,planned_data)
		return
	if now<next or begin:return
	if joined:
		if not running:send("wait",{})
		elif game.battle.sim!=null:
			var sim=game.battle.sim
			if sim.finished and sim.round_age-sim.packet_time>15. and not leader:return
			send("tick",{data=sim.snapshot() if leader else sim.controls()})
	elif list_screen and not stopped:send("list",{})
