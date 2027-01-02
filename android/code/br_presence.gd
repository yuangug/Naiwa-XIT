extends Node
# Web shares the landing page's browser controller. Native uses a fresh ID for each launch.
var online=-1
var web=0
var exe=0
var starts=0
var visits=0
var client
var endpoint=""
var session=""
var accepted=false
var enabled=false
var closing=false
var next=0
var bridge
var leaving=false
func setup(game):
	if OS.has_feature("web"):
		bridge=Engine.get_singleton("JavaScriptBridge").get_interface("campusVisitors")
		enabled=bridge!=null
		return
	var base=""
	if game.qa!="" or OS.has_feature("editor") or DisplayServer.get_name()=="headless":
		if OS.get_environment("XIT_PRESENCE_TEST")!="1":return
		var test=OS.get_environment("XIT_LOCAL_MATCH")
		if not test.begins_with("http://127.0.0.1:") or not test.trim_prefix("http://127.0.0.1:").is_valid_int():return
		base=test+"/"
	else:
		base=preload("res://code/room_wire.gd").setting()
	if base.is_empty():return
	endpoint=base+"api/presence"
	session=Crypto.new().generate_random_bytes(16).hex_encode()
	client=HTTPRequest.new()
	add_child(client)
	client.timeout=6.5
	client.max_redirects=0
	client.body_size_limit=2048
	client.request_completed.connect(answer)
	enabled=true
func _process(_dt):
	if not enabled or closing:return
	var now=Time.get_ticks_msec()
	if now<next:return
	if bridge:
		next=now+1000
		var raw=bridge.counts()
		if raw is String and not raw.is_empty():
			var data=JSON.parse_string(raw)
			if data is Array and data.size()==5:
				online=int(data[0]);web=int(data[1]);exe=int(data[2]);starts=int(data[3]);visits=int(data[4])
				return
		online=-1
		return
	next=now+30000
	if send("ping" if accepted else "start")!=OK:online=-1
func send(op):
	return client.request(endpoint,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify({op=op,id=session,channel="exe"}))
func answer(result,code,_headers,body):
	if closing:leaving=false;return
	online=-1
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:return
	var record=JSON.parse_string(body.get_string_from_utf8())
	if not record is Dictionary:return
	for field in ["online","web","exe","starts","visits"]:
		if not record.get(field) is float and not record.get(field) is int:return
		if record[field]<0. or record[field]>9007199254740991.:return
	online=int(record.online);web=int(record.web);exe=int(record.exe);starts=int(record.starts);visits=int(record.visits)
	accepted=true
func leave():
	closing=true
	if client and accepted:
		client.cancel_request()
		leaving=send("leave")==OK
func draw(ui,x):
	var mint=Color("#92f2cd");var light=Color("#e1efe9")
	var shade=Color("#0c2a28e3");var line=Color("#def9f226")
	if online<0:
		ui.box(x,40,265,54,shade,27,line)
		ui.circle(x+25,67,4.,Color("#a5bdb6"))
		ui.text_at("全服统计暂不可用",x+47,67,18,light,1)
		return
	var label="在线  %d 人"%online
	var split="累计游玩  %d 次"%starts
	var total="全服访问  %d 次"%visits
	var length=label.length()+split.length()+total.length()
	var font_size=18 if length<=35 else 16 if length<=43 else 14
	ui.box(x,40,572,54,shade,27,line)
	ui.circle(x+26,67,8.,Color("#9ffadd19"));ui.circle(x+26,67,4.,mint)
	ui.text_at(label,x+44,67,font_size,mint,1)
	ui.line([x+154,57],[x+154,77],line,1.5)
	ui.text_at(split,x+253,67,font_size,light,1,1)
	ui.line([x+351,57],[x+351,77],line,1.5)
	ui.text_at(total,x+460,67,font_size,Color("#ffdf84"),1,1)
