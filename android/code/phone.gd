extends RefCounted
# Native multi-touch controller. Never forwards raw touch events to the room server.
var g
var bridge=true
var pad
var stick=Vector2.ZERO
var hold=0
var quality=1
var details=preload("res://code/native_details.gd").new()
var panels=preload("res://code/native_pages.gd").new()
var active={}
var origin=Vector2.ZERO
var drag=Vector2.ZERO
var thumb=-1
var last_state=""
var menu=""
var entry=""
var code_br=false
var stream_errors=0
var installed=0
var settings_open=false
var exit_confirm=false
var user_controls=false
var ignore_back=0
var last_button=""
var total_buttons=0
const KEYS={"actor":KEY_C,"map":KEY_M,"tour":KEY_I,"life":KEY_O,"use":KEY_U,"eat":KEY_X,"chat":KEY_Y,"read":KEY_Z,"visit":KEY_L,"jump":KEY_SPACE,"view":KEY_V,"first":KEY_H,"blade":KEY_B,"recover":KEY_G,"light":KEY_L,"time":KEY_T,"weather":KEY_COMMA,"mode":KEY_TAB,"slow":KEY_Y,"reset":KEY_R,"walk":KEY_1,"car":KEY_2,"dozer":KEY_3,"wing":KEY_4,"plane":KEY_8,"runway":KEY_9,"land":KEY_0,"wep0":KEY_5,"wep1":KEY_6,"wep2":KEY_7,"left":KEY_LEFT,"right":KEY_RIGHT,"up":KEY_UP,"down":KEY_DOWN,"stop":KEY_ESCAPE,"next":KEY_N}
const MASK={"fast":1,"brake":2,"rise":4,"descend":8,"fire":16,"gun":32,"yaw-":64,"yaw+":128,"pitch-":256,"pitch+":512,"aim":1024,"free":2048}
const BKEY={"loot":KEY_F,"reload":KEY_R,"med":KEY_H,"swap":KEY_Q,"inspect":KEY_I,"jump":KEY_SPACE,"back":KEY_ESCAPE}
func attach(main):
	g=main
	quality=clampi(g.campus.quality,0,2)
	panels.g=g
	details.load_index()
	g.get_tree().quit_on_go_back=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var layer=CanvasLayer.new()
	layer.layer=103
	g.add_child(layer)
	pad=preload("res://code/native_pad.gd").new()
	pad.bind_to(self)
	layer.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.tree_exiting.connect(finish)
	max_rate()
func finish():
	details.finish()
	if pad and is_instance_valid(pad):pad.ctrl=null
	pad=null;panels.g=null
func max_rate():
	Engine.max_fps=[30,45,60][quality]
func dispatch(cmd):
	match cmd:
		"ad_opts":
			settings_open=not settings_open;exit_confirm=false;g.ui.queue_redraw()
		"ad_end":
			exit_confirm=not exit_confirm;settings_open=false;g.ui.queue_redraw()
		"ad_controls":
			user_controls=not user_controls;g.ui.queue_redraw()
		"ad_guide":
			settings_open=true;user_controls=true;g.ui.queue_redraw()
		"ad_code","br_code":
			code_br=cmd=="br_code"
			if code_br and g.battle.net.opening:return true
			entry=g.battle.typed if code_br else g.room.entry
			cancel()
			menu="keypad"
		"full":return true
		"ad_return":
			exit_confirm=false;settings_open=false;user_controls=false;g.ui.queue_redraw()
		"ad_resume":
			settings_open=false;exit_confirm=false;g.present("")
		"ad_restore":
			exit_confirm=false;g.present("");g.handle_key(KEY_R)
		"ad_life":
			g.present("");g.handle_key(KEY_O)
		"ad_change":
			g.present("");g.handle_key(KEY_TAB)
		"ad_share":g.room.copy_invite()
		_:
			if cmd.begins_with("quality"):
				quality=clampi(int(cmd.right(1)),0,2)
				g.campus.settings(quality);max_rate()
				g.save()
				return true
			if cmd in ["home","back","start","quit","br_open","room_menu"]:
				settings_open=false;exit_confirm=false;user_controls=false
			return false
	return true
func home(ui):panels.home(ui)
func hud(ui):panels.hud(ui)
func paused(ui):panels.paused(ui)
func state_id():
	if g.lotus.running:return "lotus"+str(g.lotus.paused)+str(g.lotus.boss.phase)
	return g.show+str(g.battle.in_mode)+str(g.player.mode)+str(g.arena.enabled)
func cancel():
	active.clear();stick=Vector2.ZERO;hold=0;drag=Vector2.ZERO;thumb=-1
	if g and g.cam:g.cam.focus_aim=false
	if g and g.battle:g.battle.input_fire=false
func back_action():
	if menu!="":menu="";cancel();return
	if user_controls:user_controls=false;return
	if settings_open or exit_confirm:settings_open=false;exit_confirm=false;return
	if g.show=="home":exit_confirm=true;return
	if g.lotus.running:g.lotus.tap("lotus/menu");return
	g.handle_key(KEY_ESCAPE)
func keypad(cmd):
	if cmd=="close":menu=""
	elif cmd=="erase":entry=entry.left(maxi(0,entry.length()-1))
	elif cmd=="clear":entry=""
	elif cmd=="paste":
		var raw=DisplayServer.clipboard_get()
		if code_br:entry=g.battle.net.filter(raw,true)
		else:
			g.room.paste(raw)
			entry=g.room.entry
	elif cmd=="confirm":
		if code_br:
			g.battle.typed=g.battle.net.filter(entry,true)
			g.battle.focus=true
		else:
			g.room.entry=entry
			g.room.hint="";g.room.selected=""
		menu=""
	elif cmd.begins_with("ch/"):
		entry=(entry+cmd.right(1)).left(8)
		if code_br:entry=g.battle.net.filter(entry,true)
func operate(cmd):
	last_button=cmd;total_buttons+=1
	if menu=="keypad":keypad(cmd);return
	if cmd=="close" or cmd==menu:menu="";return
	if cmd in ["modes","tools","weapons"]:
		menu=cmd;return
	menu=""
	if g.lotus.running:g.lotus.tap(cmd);return
	if g.battle.in_mode:
		match cmd:
			"score":g.battle.scores()
			"pause":g.battle.pause()
			"map":g.battle.show_map()
			"watch":g.battle.act("br_watch")
			"fire":g.wait_release=false;g.pulse()
			_:
				if BKEY.has(cmd):g.battle.key(BKEY[cmd])
		return
	match cmd:
		"pause":g.present("pause")
		"fire":g.wait_release=false;g.pulse()
		"gun":g.gun_tap=true
		"camera":g.handle_key(KEY_H if g.player.mode==0 else KEY_V)
		"restore":g.present("pause");exit_confirm=true
		"resume":g.present("")
		"halt":g.handle_key(KEY_ESCAPE)
		_:
			if KEYS.has(cmd):g.handle_key(KEYS[cmd])
func recheck():
	var key=state_id()
	if key!=last_state:
		last_state=key
		cancel();menu=""
		if pad:pad.queue_redraw()
func consume(e):
	if not (e is InputEventScreenTouch or e is InputEventScreenDrag):return false
	recheck()
	var i=e.index
	var pos=pad.screen_to_view(e.position)
	if e is InputEventScreenTouch:
		if not e.pressed or e.canceled:
			if thumb==i:thumb=-1;stick=Vector2.ZERO
			active.erase(i)
			aggregate()
			return true
		var cmd=pad.target(pos)
		if cmd!="":
			active[i]=cmd;aggregate()
			operate(cmd)
			return true
		if menu!="":
			if menu!="keypad":menu=""
			return true
		if g.show!="" and not g.lotus.running:
			g.ui.handle_mouse(e.position)
			return true
		if g.lotus.running and g.lotus.paused:return true
		if pos.x<570. and pos.y>376. and thumb<0:
			thumb=i
			origin=pos.clamp(Vector2(108.,481.),Vector2(467.,792.))
			active[i]="stick"
			set_stick(pos)
		else:active[i]="look"
		return true
	if not active.has(i):return true
	if i==thumb:set_stick(pos)
	elif active[i] in ["look","aim","fire","gun","free"]:
		drag+=e.relative/maxf(.01,pad.factor)*.93
	return true
func set_stick(pos):
	var raw=(pos-origin)/101.
	if raw.length()<.085:stick=Vector2.ZERO;return
	stick=Vector2(raw.x,-raw.y).limit_length()
func aggregate():
	hold=0
	for cmd in active.values():hold|=MASK.get(cmd,0)
func sample(d):
	if hold&1:d.fast=true
	if hold&2:d.brake=true
	if hold&4:d.rise=1.
	if hold&8:d.rise=-1.
	if hold&32:d.gun=true
	if hold&64:d.rudder=-1.
	if hold&128:d.rudder=1.
	if hold&256:d.stick=-1.
	if hold&512:d.stick=1.
	if thumb>=0:
		d.x=stick.x;d.z=stick.y
	if hold&16 and not g.lotus.running and not g.battle.in_mode:
		g.wait_release=false;g.pulse()
	return d
func touch_step(_dt):
	recheck()
	g.campus.space.follow(g.player.position)
	g.campus.space.pump()
	var far=[275.,389.,546.][quality]+clampf(g.cam.position.y-9.,0.,655.)*3.2
	if g.player.mode==4:far=maxf(1150.,far)
	if not g.lotus.running and absf(g.cam.far-far)>16.:g.cam.far=far
	if g.show in ["","home","rooms"] or g.lotus.running:
		details.poll(g,quality)
		stream_errors=details.errors;installed=details.installed
	if g.lotus.running:
		if drag.length_squared()>0.:g.lotus.drag(drag)
	elif g.show=="":
		if drag.length_squared()>0.:
			if g.player.mode==4 and not (hold&2048):
				g.player.wing.pitch_input(drag.y)
			else:
				if g.life.track.active:g.life.track.turn_free=1.28
				if g.battle.in_mode:g.battle.rotate(drag)
				else:g.cam.steer(drag)
		g.cam.focus_aim=bool(hold&1024)
		if g.battle.active:g.battle.input_fire=bool(hold&16)
	drag=Vector2.ZERO
	pad.queue_redraw()
