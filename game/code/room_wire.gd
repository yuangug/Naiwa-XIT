extends RefCounted
# One nonblocking, reusable TLS connection per game. Only a code is shared.
# A separate short-lived instance handles a graceful leave on the same socket.
const HOST="35.215.140.71"
const PREVIOUS="https://naiwa-xit-campus-ride.aheadelm9.chatgpt.site/"
const BASE="https://"+HOST+"/"
var address=HOST
var port=443
var secure=true
var base_url=BASE

static func hosts()->Array:
	# The VM uses a temporary IP. Do not offer it after the planned VM
	# retirement. A migrated server can still be set beside the executable.
	if Time.get_date_string_from_system(false)>="2027-03-28":return [PREVIOUS]
	return [BASE,PREVIOUS]

static func setting()->String:
	# Clipboard contents are never used as an arbitrary network destination.
	if "--lotus-local" in OS.get_cmdline_user_args():
		# Opt-in loopback / private IPv4 only. Never derive a host from a room code or a URL.
		for option in OS.get_cmdline_user_args():
			if option.begins_with("--lotus-host="):
				var addr=option.trim_prefix("--lotus-host=")
				if not addr.is_valid_ip_address() or addr.split(".").size()!=4:return ""
				var parts=addr.split(".")
				if parts[0]=="10" or (parts[0]=="192" and parts[1]=="168") or (parts[0]=="172" and int(parts[1])>=16 and int(parts[1])<=31):
					return "http://"+addr+":8787/"
				return ""
		return "http://127.0.0.1:8787/"
	var fallback=hosts()[0]
	var filename=OS.get_executable_path().get_base_dir().path_join("联机服务器.txt")
	if OS.has_feature("editor") or not FileAccess.file_exists(filename):return fallback
	var file=FileAccess.open(filename,FileAccess.READ)
	if not file or file.get_length()>1024:return ""
	var raw=file.get_as_text().trim_prefix("\ufeff").strip_edges().trim_suffix("/").to_lower()
	if raw.is_empty():return fallback
	var rx=RegEx.new()
	rx.compile("^https?://[a-z0-9][a-z0-9.-]{0,251}(:[0-9]{1,5})?$")
	if not rx.search(raw):return ""
	var authority=raw.split("://")[1]
	var host=authority.get_slice(":",0)
	if host.contains("..") or host.ends_with(".") or host.ends_with("-"):return ""
	if not raw.begins_with("https://") and host not in ["localhost","127.0.0.1"]:return ""
	if authority.contains(":"):
		var remote_port=int(authority.get_slice(":",1))
		if remote_port<1 or remote_port>65535:return ""
	return raw+"/"

func configure(origin:String):
	base_url=origin
	secure=origin.begins_with("https://")
	var authority=origin.trim_suffix("/").split("://")[1]
	address=authority.get_slice(":",0)
	port=int(authority.get_slice(":",1)) if authority.contains(":") else (443 if secure else 80)
const ALPHABET="23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const MESSAGES={"quota":"本服联机流量已用完，请尝试其他服务器","code":"房间码应为 8 位字母或数字","full":"这间房已满 4 人，请换一间","missing":"房间不存在或已过期","offline":"暂时连不上房间，请检查网络后重试","expired":"正在恢复连接","pose":"角色状态异常，已退出房间","action":"同步未成功，请重新加入房间","tls":"无法验证服务器连接，请检查网络和系统时间"}
var link=HTTPClient.new()
var packet=""
var sent_at=0
var deadline=0
var written=false
var response=PackedByteArray()
var status_code=0
var channel=""
var error_message=""
var last_net=0
var retries=0
var listed=false
var room_name=""
var list_page=0
var listing=null
var code=""
var token=""
var player=""
var key=""
var serial=0
var climate
var lotus
var seat=-1
var tick=0
var since=0
var next_sync=0
var last_moved=0
var frame_pose=[]
var last_pose=[]
var pending=[]
var inflight=0
var alive=false
var resuming=false
var replaying=true
var rtt=0
var count=1
var last_time=0
var roster=[]
var inbox=[]
var jumped=false
var notice=""
var leaving=false
var sent_syncs=0
var recv_syncs=0
var acked=0

static func parse_code(raw:String)->String:
	var t=raw.strip_edges()
	if t.length()>2048:return ""
	if t.contains("?room="):t=t.get_slice("?room=",1).get_slice("&",0).get_slice("#",0)
	t=t.replace(" ","").replace("-","").strip_edges().to_upper()
	if t.length()!=8:return ""
	for letter in t:
		if not ALPHABET.contains(letter):return ""
	return t

func invite():
	return base_url+"?room="+code

func read_directory(page:int):
	listing=null
	list_page=page
	send("list",7500)

func begin(value:String,actor:int,visible=false):
	listed=visible
	code=value
	token=Crypto.new().generate_random_bytes(16).hex_encode()
	key=Crypto.new().generate_random_bytes(6).hex_encode()
	frame_pose=[86.44,-2.85,183.81,.625,0,0,0,actor,0,0,0,0]
	send("create" if code.is_empty() else "join",14000)

func send(op:String,timeout=7900):
	channel=op
	sent_at=Time.get_ticks_msec()
	deadline=sent_at+timeout
	written=false
	status_code=0
	response.clear()
	var body={"op":op,"token":token,"code":code}
	if op=="list":body={"op":"list","page":list_page}
	elif op!="leave":body.pose=frame_pose
	if op=="create" and listed:body.listed=true
	if op=="sync":
		if lotus:body.lotus=lotus.report()
		if climate and climate.requested>=0:body.wx=climate.snapshot_request()
		tick+=1
		sent_syncs+=1
		inflight=mini(8,pending.size())
		body.merge({"tick":tick,"since":since,"actions":pending.slice(0,inflight)})
	packet=JSON.stringify(body,"",false)
	if link.get_status()!=HTTPClient.STATUS_CONNECTED:
		link.close()
		if link.connect_to_host(address,port,TLSOptions.client() if secure else null)!=OK:failed("offline")

func publish(data:Array):
	if not alive or leaving:return
	serial+=1
	if int(data[0])==0:
		pending.resize(inflight)
	pending.append({"a":data,"nonce":key+str(serial)})
	last_moved=Time.get_ticks_msec()
	if retries==0:next_sync=0

func fail_text(kind:String)->String:
	return MESSAGES.get(kind,"房间暂时不可用，请重试")

func failed(kind:String):
	channel=""
	packet=""
	link.close()
	inflight=0
	if leaving:return
	if not alive or kind in ["missing","full","pose","action","code","ticket","size","format","sequence","quota"]:
		error_message=fail_text(kind)
		alive=false
		return
	retries+=1
	if kind=="expired" or retries>=2:resuming=true
	next_sync=Time.get_ticks_msec()+(100 if kind=="expired" else mini(4500,250<<mini(5,retries-1)))

func finish():
	if leaving:
		channel="";link.close();return
	var obj=JSON.parse_string(response.get_string_from_utf8()) if not response.is_empty() else null
	if not (obj is Dictionary) or status_code!=200:
		failed(str(obj.get("error","offline")) if obj is Dictionary else "offline")
		return
	var now=Time.get_ticks_msec()
	rtt=now-sent_at
	last_net=now
	last_time=int(obj.get("now",0))
	if channel=="list":
		if not obj.has_all(["rooms","page","size","total"]) or not obj.rooms is Array or int(obj.page)!=list_page or int(obj.size)!=4 or obj.rooms.size()>4:
			failed("format");return
		var clean=[]
		for info in obj.rooms:
			if not info is Dictionary or not info.has_all(["code","count","name","capacity"]):continue
			var c=parse_code(str(info.code))
			if c!=info.code or c.is_empty() or int(info.capacity)!=4 or int(info.count) not in [1,2,3,4]:continue
			clean.append({"code":c,"name":str(info.name).replace("\n","").left(14),"count":int(info.count)})
		listing={"rooms":clean,"page":list_page,"total":maxi(int(obj.total),0)}
		channel="";packet=""
		link.close()
		return
	if channel in ["create","join"]:
		if not obj.has_all(["player","slot","code"]) or parse_code(str(obj.code))=="" or int(obj.slot) not in [0,1,2,3]:
			failed("format");return
		if alive and player!=obj.player:
			since=0;replaying=true
			inbox.clear();inbox.append([[0],true])
			jumped=true
		if climate:climate.receive_room(obj.get("wx"))
		listed=bool(obj.get("listed",false))
		room_name=str(obj.get("name","")).left(14)
		code=obj.code;seat=int(obj.slot);player=obj.player
		channel=""
		resuming=false;tick=0;alive=true
		next_sync=0
		return
	if not obj.has_all(["people","log","more","now"]) or not obj.people is Array or not obj.log is Array:
		failed("format");return
	if climate:climate.receive_room(obj.get("wx"))
	if lotus:lotus.receive(obj.get("lotus"),rtt)
	recv_syncs+=1;acked+=inflight
	pending=pending.slice(inflight)
	inflight=0
	count=obj.people.size()
	roster=[]
	for row in obj.people:
		if row[1]!=player:
			row.append(last_time-int(row[4]))
			roster.append(row)
	if last_pose!=frame_pose or not obj.log.is_empty():last_moved=now
	last_pose=frame_pose
	var reset=false
	for item in obj.log:
		if int(item[0])<=since:continue
		since=int(item[0])
		var act=item[3]
		var peer=item[1]!=player
		if int(act[0])==0:
			reset=true
			inbox.clear()
		if peer or reset or replaying:
			inbox.append([act,replaying or int(item[4])>2800 or not peer])
	if reset:
		for move in pending:inbox.append([move.a,true])
	if not obj.more:replaying=false
	if retries>0:notice="已恢复联机"
	retries=0;channel=""
	var idle=now-last_moved
	var gap=(397 if idle<1900 else 875) if count<2 else (289 if idle>14000 else 102)
	if lotus and (lotus.running or obj.get("lotus")!=null):gap=96
	next_sync=now if obj.more or not pending.is_empty() or (climate and climate.requested>=0) else now+maxi(5,gap-rtt)

func pump():
	var now=Time.get_ticks_msec()
	if channel.is_empty():
		if not alive or leaving or now<next_sync:return
		send("join" if resuming else "sync")
		if channel.is_empty():return
	if now>deadline:
		failed("offline");return
	# HTTPClient is non-blocking. Drain only buffered data and cap each visit.
	for turn in 6:
		link.poll()
		var state=link.get_status()
		match state:
			HTTPClient.STATUS_CONNECTED:
				if written:
					finish();return
				var result=link.request(HTTPClient.METHOD_POST,"/api/rooms382",["Content-Type: application/json","Accept-Encoding: identity","Connection: keep-alive"],packet)
				if result!=OK:failed("offline");return
				written=true
				return
			HTTPClient.STATUS_BODY:
				if status_code==0:status_code=link.get_response_code()
				var chunk=link.read_response_body_chunk()
				if not chunk.is_empty():response.append_array(chunk)
				if response.size()>1048576:failed("size");return
				if link.get_status()==HTTPClient.STATUS_CONNECTED:
					finish();return
				if chunk.is_empty():return
			HTTPClient.STATUS_REQUESTING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING:return
			HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
				failed("tls");return
			_:
				if written and status_code==200 and not response.is_empty():finish()
				else:failed("offline")
				return

func close():
	# On menus/quit, never block the renderer waiting for presence expiry.
	var need_leave=not code.is_empty() and not token.is_empty() and (alive or not player.is_empty())
	alive=false;leaving=true
	if not channel.is_empty():link.close()
	channel=""
	if need_leave:send("leave",3200)
	else:link.close()
