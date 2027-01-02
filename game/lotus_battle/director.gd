extends Node3D
# Lives under the ordinary world. The first real break instantiates effects and audio.
const Hero=preload("res://code/player.gd")
const Encounter=preload("res://lotus_battle/encounter.gd")
const Audio=preload("res://lotus_battle/sound.gd")
const Hud=preload("res://lotus_battle/hud.gd")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const DEFEAT="你被抓住并处分了"
const END_LENGTH=5.75
var game
var player
var w
var cam
var arena
var storm
var boss
var music
var hud
var sight
var sky
var running=false
var paused=false
var manual=true
var film=false
var detail=false
var high=false
var cinematic_mode=false
var duration=0.
var take_time=.0
var cam_alt=.0
var focus_angle=.0
var wants_jump=false
var wants_dash=false
var wants_shot=false
var physical_hits=0
var saved={}
var mobile=false
var dead=false
var shared=false
var waiting=false
var warm_frame=0
var notified_phase=0
var hits=0
var lost_sparks=0
var key=0
var finished_id=0
var latest={}
var stamp=0
var lag=0.
var is_seeking=false
var pending_id=-1
var pending_ms=-1
var ack=0
var party={}
var result=""
var previous_loss=false
var fights=0
var close_time=.0
var invulnerable_until=.0
var retry_lock=false
var released=false
var stop_hold=0.
var over_ms=-1
var awaiting_exit=false
var return_weapon=1
var start_angle=.0
var last_ruin=0

func attach(g):
	game=g;w=g.campus;player=g.player;cam=g.cam;arena=g.arena;storm=g.weather
	arena.battle_gate=self
	mobile="touch" in g and g.touch.bridge!=null

func struck(k):
	if running or pending_id>=0 or game.battle.in_mode or not arena.enabled or is_instance_valid(arena.ruins):return
	pending_id=k
	pending_ms=Time.get_ticks_msec()

# This job owns the result until wait_for_task_completion(). It has no
# Node or scene reference. Pressing fire immediately still uses the normal path.
var prior_media=[]
var media_job=-1
var last_near=0
static func _read_lotus_media(out:Array):
	var index={}
	var samples={}
	for file in ["score","eclipse"]:
		Audio.read_bank(file,index,samples,false)
	out.append(index)
	out.append(samples)
	out.append(Hud.desktop_faces())

func _join_media():
	if media_job>=0:
		WorkerThreadPool.wait_for_task_completion(media_job)
		media_job=-1

func _exit_tree():
	_join_media()
	prior_media.clear()

func _process(_dt):
	if not arena or boss:return
	var now=Time.get_ticks_msec()
	if media_job>=0 and WorkerThreadPool.is_task_completed(media_job):_join_media()
	if arena.enabled and not game.battle.in_mode and game.show=="" and player.position.distance_squared_to(Encounter.O)<64.*64.:
		last_near=now
		if media_job<0 and prior_media.is_empty() and OS.get_processor_count()>=4:
			media_job=WorkerThreadPool.add_task(_read_lotus_media.bind(prior_media),false,"Lotus sound banks and typefaces")
	elif media_job<0 and not prior_media.is_empty() and (not arena.enabled or now-last_near>20000):
		prior_media.clear()

func prepare():
	if boss:return
	_join_media()
	var cached=prior_media if prior_media.size()==3 else null
	set_process(false)
	music=Audio.new();add_child(music);music.configure(false,cached)
	boss=Encounter.new();boss.net=self;add_child(boss);boss.build(w,arena,player,music)
	sight=preload("res://lotus_battle/sight.gd").new()
	add_child(sight)
	sight.configure(self,false)
	var canvas=CanvasLayer.new();canvas.layer=16;add_child(canvas)
	hud=Hud.new();canvas.add_child(hud);hud.start(self,cached[2] if cached else null)
	prior_media.clear()

func start():
	var id0=pending_id if pending_id>=0 else 247811
	pending_id=-1;pending_ms=-1
	shared=game.room.active
	key=int(latest.id) if shared else 0
	party.clear();hits=0;lost_sparks=0;ack=0
	dead=false;result="";running=true;paused=false
	awaiting_exit=false;close_time=.0;over_ms=-1
	is_seeking=false;invulnerable_until=-1.;high=false;cam_alt=.0
	game.life.leave_world_action()
	game.pace(false);game.photo=false;game.jumped=false
	game.present("")
	game.ui.hide()
	if OS.has_feature("web") and game.room.js:game.room.js.lotusView(true)
	game.sound.cycle(player,false,.0)
	return_weapon=arena.weapon
	arena.sky.cancel(player);arena.wing_gun.cancel()
	clear_projectiles()
	cache_weather()
	arena.replant()
	prepare()
	arena.choose(1,false)
	arena.mount.hide()
	w.passers.hide()
	boss.show();hud.face=game.ui.portraits[player.avatar.index];hud.show()
	boss.combat_seed=int(latest.seed) if shared else 0
	boss.reset();boss.light()
	boss.demo=false;boss.scripted=false
	boss.extra_intro=(boss.combat_seed%2!=0 if shared else fights%2==1)
	boss.returned=previous_loss and not shared
	music.clear();music.off=game.mute
	take_time=.0;physical_hits=0
	sight.reset()
	sight.allow_cursor=not mobile and game.qa=="" and not OS.has_feature("web")
	cam.near=.065;cam.far=134.
	# Four distinct positions on the approach side of the pool. Everyone can see the core.
	var slot=clampi(game.room.seat,0,3)
	start_angle=[-.102,.225,-.431,.557][slot]
	focus_angle=start_angle
	var start=boss.to_global(Vector3(0.,.168,12.23).rotated(UP,start_angle))
	player.set_spawn(start,view_yaw_for(start_angle),0)
	cam.align(player.heading,0.)
	cam.position=boss.to_global(Vector3(.0,2.478,18.45))
	cam.look_at(boss.to_global(Vector3(0.,1.47,0.)));cam.fov=48.
	player.rig.show()
	arena.pose(cam,player,.0)
	waiting=shared and int(latest.get("preparing",0))>0
	warm_frame=Engine.get_process_frames()
	notified_phase=0
	if not waiting and (not shared or int(latest.p)==1):music.start()
	var group=arena.atlas.groups[arena.atlas.area_owner[id0]].id
	boss.awaken(arena.atlas.box_centers[id0],group,id0)
	fights+=1
	if shared:adopt()
	sight.controls()
	hud.queue_redraw()
	print("LOTUS start ",key," shared=",shared," HP=",boss.hp," seat=",slot," seed=",boss.cadence.seed_value)

func view_yaw_for(angle):
	return Hero.yaw_to(boss.global_basis*(-Z).rotated(UP,angle))

func cache_weather():
	var env=w.env
	saved={"rain":storm.enabled,"wet":storm.wet,"intensity":storm.intensity,"pool":storm.pool,
		"sky_mode":env.sky.process_mode,"env":{},"far":cam.far,"near":cam.near,"fov":cam.fov,
		"mask":cam.cull_mask,"pass":w.passers.visible,"light":w.lamp_group.visible,
		"mirror":w.water.eye.cull_mask if w.water.eye else 0}
	for name0 in ["ambient_light_source","ambient_light_sky_contribution","reflected_light_source","fog_aerial_perspective","background_energy_multiplier","glow_intensity","glow_strength","glow_hdr_threshold","glow_hdr_scale","glow_blend_mode","tonemap_exposure","fog_density","ambient_light_color","ambient_light_energy","fog_light_color"]:
		saved.env[name0]=env.get(name0)
	storm.previous=-1
	storm.idle=false
	storm.activate()
	storm.film=.24 if w.time_id!=3 else .48
	storm.set_process(false)
	if w.water.eye:w.water.eye.set_cull_mask_value(16,false)
	if storm.pond_layer and storm.pond_layer.mirror:storm.pond_layer.mirror.set_cull_mask_value(16,false)

func rain(dt):
	var k=.464*smoothstep(.0,1.42,boss.clock)+.536*smoothstep(.68,4.96,boss.clock)
	var base=[.0,.232,.265,.474][w.time_id]
	if saved.rain:base=.83 if w.time_id==3 else .613
	var fade=1.-smoothstep(.22,4.17,boss.since_end)
	storm.film=lerpf(base,.877,k*fade)
	storm._process(dt)
	var flash0=exp(-absf(boss.clock-2.10)*9.)*.249+exp(-absf(boss.clock-3.18)*7.)*.123
	if boss.phase==2:flash0+=boss.eclipse.rain_flash*.363
	var night=smoothstep(.26,.469,storm.film)
	w.env.background_energy_multiplier=lerpf(float(saved.env.background_energy_multiplier),.413,night*fade)
	w.env.tonemap_exposure=lerpf(w.env.tonemap_exposure,1.06,night*fade)+flash0
	w.env.glow_intensity=lerpf(w.env.glow_intensity,.306,night*fade)
	w.env.glow_hdr_threshold=1.19
	w.env.ambient_light_energy=lerpf(w.env.ambient_light_energy,.57,night*fade)
	w.lights.light_energy+=night*.12+flash0*2.44
	if w.water.mirror_env:
		w.water.mirror_env.tonemap_exposure=w.env.tonemap_exposure
		w.water.mirror_env.fog_light_color=w.env.fog_light_color
		w.water.mirror_env.ambient_light_color=w.env.ambient_light_color
		w.water.mirror_env.ambient_light_energy=w.env.ambient_light_energy

func restore_weather():
	cam.near=saved.near;cam.far=saved.far;cam.fov=saved.fov;cam.cull_mask=saved.mask
	if w.water.eye:w.water.eye.cull_mask=saved.mirror
	storm.film=-1.;storm.previous=-1;storm.old_cloud=-1.
	w.env.sky.process_mode=saved.sky_mode
	w.sky_material.set_shader_parameter("fast_sky",-1.)
	w.sky_material.set_shader_parameter("storm",0.)
	w.lamp_group.visible=saved.light
	w.set_light(w.time_id)
	for attr in saved.env:w.env.set(attr,saved.env[attr])
	if storm.room_rev>=0:
		storm.apply_transition()
	else:
		storm.enabled=saved.rain;storm.intensity=saved.intensity;storm.wet=saved.wet;storm.pool=saved.pool
	storm.idle=false
	storm._process(0.)
	storm.set_process(true)
	w.passers.visible=saved["pass"]

func stop(cancelled=false):
	pending_id=-1;pending_ms=-1
	if not running:return
	var was_shared=shared
	if shared:finished_id=key
	var lost=dead or boss.outcome=="down"
	var destroyed=boss.outcome=="clear"
	if not cancelled:previous_loss=lost
	result="reset" if cancelled else ("down" if lost else "clear")
	print("LOTUS finish ",key," ",result," phase=",boss.phase," hp=",boss.hp," life=",boss.life," hits=",sight.on_target)
	running=false;paused=false;shared=false;waiting=false
	if hud:hud.hide()
	sight.disable();sight.gun.hide()
	player.rig.show()
	for node in music.get_children():node.stream_paused=false
	music.clear()
	if destroyed:
		arena.shatter()
		if was_shared:last_ruin=key
	boss.reset();boss.hide()
	if not destroyed:arena.replant()
	arena.choose(return_weapon,false)
	clear_projectiles()
	arena.mount.visible=arena.enabled
	game.ui.show()
	if OS.has_feature("web") and game.room.js:game.room.js.lotusView(false)
	game.ui.alert_time=0.
	if game.loaded and not game.battle.in_mode:
		var spot=boss.to_global(Vector3(0.,.18,12.23).rotated(UP,start_angle))
		player.set_spawn(spot,view_yaw_for(start_angle),0)
		cam.align(player.heading,-.092)
		cam.step(.016,true)
		restore_weather()
		game.jumped=false
		game.cursor(game.show!="")
		game.wait_release=true
		if not cancelled:
			var line="莲池已碎　·　复原校园后可再战" if destroyed else "莲池已复原　·　已返回沙盒"
			game.ui.notice(line,3.8)
	party.clear();dead=false;hits=0;key=0;latest={};awaiting_exit=false
	if was_shared and game.room.active:game.room.send_pose()

func reset_room():
	stop(true)
	latest={};finished_id=0;lag=0.;stamp=0;last_ruin=0

func restart_map():
	if not running:return
	if shared and not boss.ended:
		# A spectator cannot cancel a fight that others are still playing.
		return
	stop(true)
	arena.reset()
	game.restore_player()

func clear_projectiles():
	for r in arena.rockets:
		if is_instance_valid(r[0]):r[0].queue_free()
	arena.rockets.clear();arena.pulse_time=.0;arena.kick=.0
	wants_shot=false;wants_jump=false;wants_dash=false

func fall():
	if dead:return
	dead=true
	boss.life=0;sight.disable()
	sight.fire_held=false;wants_shot=false;wants_dash=false
	player.velocity=Vector3.ZERO;player.rig.hide()
	music.play("return",-5.,.815)
	boss.audit("captured",game.room.seat)

func pressure(turn):
	return clampf(1.-float(turn)/8.,.0,1.)

func radial():
	var target=boss.to_local(player.position)
	return atan2(target.x,target.z)
func view_yaw():
	return Hero.yaw_to(boss.global_basis*(-Z).rotated(UP,radial()))
func frameshot(dt):
	if sight.frame(dt):return
	if boss.phase==2:
		ember_camera(dt)
		return
	var on=boss.active
	var t=boss.clock
	var a=boss.age
	var move=boss.moves.step
	var pos=boss.to_local(player.position)
	var side=clamp(pos.x*.258,-1.8,1.8)
	var elev=smoothstep(.069,2.846,t)
	var recoil=smoothstep(1.798,2.686,t)
	var field=smoothstep(4.694,8.228,t)
	var track=smoothstep(6.9,boss.FIRST+.738,t)
	var cut=smoothstep(.08,1.337,t)*(1.-smoothstep(2.07,3.56,t))
	var high_open=sin(PI*smoothstep(.015,2.223,t))
	var linger=sin(PI*smoothstep(4.289,9.01,t))
	var size=pos.length()
	var end=smoothstep(.0,2.36,boss.since_end)
	var top=1.48+elev*2.665+cut*.36-1.594*smoothstep(.171,1.427,t)*(1.-smoothstep(1.89,2.77,t))+high_open*.114+field*(-.724)+end*1.13
	var center_x=0.
	var center_z=.0+field*4.471-end*.461
	var launch_cam=smoothstep(.044,.884,t)*(1.-smoothstep(4.63,7.16,t))
	var height=2.478+high_open*6.21+recoil*1.48+field*2.06+linger*3.166
	var dist=18.465+field*4.79+elev*2.027-cut*.98-2.92*end+.89*linger+2.98*end
	var fov0=48.4-cut*4.3+recoil*5.65+field*1.58
	var swing=high_open*3.784-linger*4.19
	dist-=5.72*launch_cam
	dist+=5.371*sin(smoothstep(2.921,5.449,t)*PI)
	top+=1.16*launch_cam*smoothstep(1.89,3.03,t)+.25*field
	height+=1.428*launch_cam*high_open
	var bloom_rise=smoothstep(2.72,4.123,t)*(1.-smoothstep(5.093,5.759,t))
	var piston=smoothstep(3.868,5.064,t)*(1.-smoothstep(5.072,5.561,t))
	top+=.41*smoothstep(2.74,3.75,t)+1.647*bloom_rise+1.476*piston
	height+=bloom_rise*1.229
	dist+=2.41*bloom_rise+4.016*piston
	# The body drops a fraction *before* the camera follows the final lock.
	if move>=0:
		var drone=sin(PI*smoothstep(.0,boss.cadence.length-.002,boss.elapsed_move))
		var h=[1.77,.81,4.97,9.54,6.69,2.497,2.862,8.637][move]*drone
		var x=[-2.33,2.25,3.01,-2.31,2.27,4.67,-5.27,1.413][move]*drone
		var approach=sin(PI*smoothstep(.19,4.32,a))
		height+=h
		dist+=approach*.319
		swing+=x
		center_z+=h*.473
		top+=h*.106+.068
		fov0+=drone*(6.73 if move in [3,4,7] else 1.61)
	if move==7:
		var wide=smoothstep(.06,1.128,a)*(1.-smoothstep(5.782,6.801,a))
		dist+=wide*4.25;top-=wide*.911
		height+=wide*7.12;center_z+=wide*1.97;dist-=wide*1.7
	cam_alt=move_toward(cam_alt,1. if high else .0,dt*1.6)
	height+=cam_alt*12.6;center_z+=cam_alt*2.536
	var angle=radial()
	focus_angle=lerp_angle(focus_angle,angle if manual else .0,1.-exp(-dt*8.))
	dist+=clampf(size-12.,-3.,4.)*.83*track
	# Elevated gameplay camera keeps the warning directly under the player's feet visible.
	var orbit=Basis(UP,focus_angle*track)
	var att=orbit*Vector3(swing+side*track, height,dist)
	var target=orbit*Vector3(center_x,top-end*.79,center_z)
	if manual and t>7.:
		att=att.lerp(orbit*Vector3(.44,7.62+cam_alt*9.56,size+10.94),track)
		target=target.lerp(orbit*Vector3(.0,3.132,4.77),track)
		fov0=lerpf(fov0,61.3,track)
		if move==7:
			var lift_cam=smoothstep(.08,1.29,a)*(1.-smoothstep(5.749,6.823,a))
			att=att.lerp(boss.moves.saw_data.frame*Vector3(-.51,21.3,27.6),lift_cam)
			target=target.lerp(boss.moves.saw_data.frame*Vector3(.0,1.883,6.3),lift_cam)
	if detail and not manual and on and not high:
		# Optional second unit, still using the playing combat rig and impact time.
		if t>=.23 and t<1.919:
			var u=(t-.23)/1.689
			var yaw=-.768+1.312*u
			att=Basis(UP,yaw)*Vector3(.0,6.158+1.213*u,5.866-2.32*u)
			target=Basis(UP,yaw)*Vector3(.0,1.232,1.69-.97*u)
			fov0=46.294-.978*u
		if t>=3.032 and t<3.729:
			var u=(t-3.032)/.697
			att=Vector3(6.392-3.212*u,4.951+.749*u,8.344+1.443*u)
			target=Vector3(2.54-1.881*u,7.264+1.158*u,3.217-.738*u)
			fov0=56.3+8.1*u
	cam.position=boss.to_global(att+boss.screen_motion())
	cam.look_at(boss.to_global(target+boss.screen_motion()*.182))
	cam.fov=fov0;cam.yaw=Hero.yaw_to(-cam.global_basis.z)
func ember_camera(dt):
	var e=boss.eclipse
	var t=e.age
	var p=boss.to_local(player.position)
	var s=Vector2(p.x,p.z).length()
	var rise=smoothstep(.05,1.528,t)
	var push=smoothstep(1.644,3.384,t)*(1.-smoothstep(3.628,4.687,t))
	var sky=smoothstep(4.239,e.first+.085,t)
	var second=smoothstep(1.98,3.877,t)*(1.-sky)
	var open=sin(smoothstep(.0,4.991,t)*PI)
	var finish=smoothstep(.18,4.648,boss.since_end)
	var h=0.;var arc=0.;var anticipation=0.
	var lift=.0
	if e.kit.index>=0:
		var i=e.kit.index
		var curve=sin(PI*clampf(e.elapsed/e.length,.0,1.))
		var whole=smoothstep(.0,.621,e.elapsed)*(1.-smoothstep(e.length-.597,e.length,e.elapsed))
		h=[2.26,.184,1.436,8.171,3.218,1.754,.266,4.431][i]*curve
		arc=([-2.129,2.11,3.54,-2.437,1.91,-3.79,3.326,1.784][i])*curve
		anticipation=(3.448 if i==6 else 1.422)*whole
		if i==4:lift=maxf(.0,p.y-.236)*.52
	cam_alt=move_toward(cam_alt,1. if high else .0,dt*1.76)
	if manual:
		h*=.621;arc*=.187
	var over=(h+cam_alt*10.887)*(1.-finish)
	var z=25.167+clampf(s-12.,-2.179,4.)*.75+anticipation
	var dist=lerpf(24.446+1.926*rise-10.28*push-1.498*second,z,sky)
	var height=lerpf(7.99+rise*1.774-3.32*push,8.735+over,sky)
	var swivel=lerpf(-.197*open+.308*push,.0,sky)
	focus_angle=lerp_angle(focus_angle,radial(),1.-exp(-dt*(5.574 if manual else 2.574)))
	var orbit=Basis(UP,focus_angle+swivel)
	var loc=Vector3(arc,height,dist)
	var look=Vector3(0.,lerpf(5.876+1.27*rise,4.173+.134*over+lift,sky),lerpf(1.214,5.093+.251*over,sky))
	var fov=lerpf(50.21+3.66*open-5.26*push,57.42+.462*h,sky)+(3.718 if manual else .0)*sky
	if boss.ended:
		var gone=smoothstep(.0,2.189,boss.since_end)
		loc=loc.lerp(Vector3(2.38*finish,8.49,23.778-3.371*finish),gone)
		look=look.lerp(Vector3(0.,4.461-2.775*finish,2.779),gone)
		fov=lerpf(fov,51.67,gone)
	var d=1.-exp(-dt*10.)
	if e.transition_kind and (t<.037 or (boss.selected>=0 and e.elapsed<.037)):d=1.
	cam.position=cam.position.lerp(boss.to_global(orbit*loc),d)+boss.screen_motion()*.77
	var ideal=cam.transform.looking_at(boss.to_global(orbit*look))
	cam.basis=cam.basis.slerp(ideal.basis,d).orthonormalized()
	cam.fov=lerpf(cam.fov,fov,d);cam.yaw=Hero.yaw_to(-cam.global_basis.z)
func keep_pool_visible():
	if sight.engaged:return
	# Cut away only the foreground behind the outer ward. The roofs, trees,
	# lamps and the nearby hall remain in the world and reflection cameras.
	if not boss.active or (boss.phase==1 and not manual and not high):
		cam.near=.065
		return
	var view=-cam.global_basis.z
	var h=Vector2(view.x,view.z).length()
	var floor_depth=(boss.global_position-cam.global_position).dot(view)
	var outer=floor_depth-16.614*h+minf(0.,3.861*view.y)
	var actor_depth=(player.position+UP*1.81-cam.global_position).dot(view)
	cam.near=maxf(.065,minf(outer,actor_depth-1.837))

# The event sequence doubles as an encounter ID. Radii and projectile trails are local;
# the same room clock and shuffle seed drive the large animations and move order.
func report():
	if not running or not shared:return [0,0,0,100,0,0]
	var cmd=[key,boss.phase,hits,boss.life,lost_sparks,1 if Engine.get_process_frames()-warm_frame>=5 else 0]
	if boss.phase==1 and boss.moves.step==7 and not boss.ended:
		cmd.append(boss.turn)
		cmd.append(roundi(boss.move_start*1000.))
	return cmd

func wheel_target(turn_id,pass_id):
	var sweep=latest.get("cut",{})
	if sweep is Dictionary and int(sweep.get("turn",-1))==turn_id:
		var locks=sweep.get("locks",[])
		if pass_id<locks.size():return locks[pass_id]
	return []

func receive(packet,rtt=0.):
	if not game.room.active or game.battle.in_mode:return
	if not packet is Dictionary:
		latest={}
		if running and shared:
			if not boss.ended:stop(true)
			elif boss.since_end>2.3:stop()
		return
	if packet.get("ruins",false):
		var cleared=int(packet.id)
		if running and shared and key==cleared:
			if not boss.ended:
				boss.outcome="clear";boss.ended=true;boss.hp=0
			stop()
		finished_id=cleared
		pending_id=-1;pending_ms=-1;latest={}
		if arena.enabled and (last_ruin!=cleared or not is_instance_valid(arena.ruins)):
			last_ruin=cleared
			arena.shatter()
		return
	if not packet.has_all(["id","seed","p","hp","ms","party","age","end","ack","life","cracks","stagger","breach"]):return
	var wanted=int(packet.id)
	if int(packet.p) not in [1,2]:return
	if wanted==finished_id:
		if str(packet.end)=="clear" and not running and arena.enabled and not is_instance_valid(arena.ruins):arena.shatter()
		if pending_id>=0 and str(packet.end)!="":
			pending_id=-1;pending_ms=-1
			if str(packet.end)!="clear":arena.replant()
		return
	if running and key!=wanted:stop(true)
	if not running and str(packet.end)!="":
		# An already resolved fight in a freshly joined room has no participant here.
		finished_id=wanted
		if str(packet.end)=="clear" and arena.enabled:arena.shatter()
		pending_id=-1
		latest={}
		return
	latest=packet
	stamp=Time.get_ticks_msec()
	lag=clampf(float(rtt)*.0005,.0,.2)
	if running and shared:adopt()

func adopt():
	var p=int(latest.p)
	if p<boss.phase:return
	if notified_phase!=p:
		print("LOTUS sync ",key," phase=",p," hp=",latest.hp," player=",latest.life)
		notified_phase=p
	party.clear()
	for pair0 in latest.party:party[int(pair0[0])]=int(pair0[1])
	var fresh=boss.phase!=p
	if fresh:
		waiting=false
		music.stop_dialogue()
		if boss.clock<boss.FIRST:boss.clock=boss.FIRST
		boss.eclipse.enter()
		hits=0;lost_sparks=0
		sight.fire_held=false;wants_shot=false
		if dead:boss.life=0
	ack=int(latest.ack)
	hits=maxi(hits,ack)
	boss.hp=clampi(int(latest.hp),0,boss.MAX_HP if p==1 else boss.eclipse.MAXIMUM)
	if int(latest.life)==0 and not dead:fall()
	if p==2:
		var e=boss.eclipse
		var count=int(latest.cracks)
		if count>e.breaks:
			if float(latest.breach)<650.:
				music.play("basalt",-4.1,1.38);music.play("snap",-1.87,1.17)
				boss.fx.explode(e.point,e.COOL,1.638,46);boss.tremor(.085,.194)
				if not dead:boss.life=mini(100,boss.life+6)
			e.breaks=count
		e.stagger=int(latest.stagger)
		if count>0:e.last_break=server_seconds()-float(latest.breach)*.001-lag
		if boss.hp<=e.MAXIMUM*.275 and not e.marker.has("rage"):
			e.marker.rage=true;music.last_bars()
	if latest.end!="" and not boss.ended:
		if latest.end=="down":dead=true;boss.life=0
		boss.finish(str(latest.end))
		boss.since_end=minf(1.32,maxf(.0,float(latest.age)*.001))
		over_ms=Time.get_ticks_msec()

func server_seconds():
	return (float(latest.ms)+Time.get_ticks_msec()-stamp)*.001+lag

func adjust_tick(dt):
	is_seeking=false
	if not shared or boss.ended or latest.is_empty():return dt
	var e=boss.eclipse
	var two=boss.phase==2
	var server=server_seconds()
	var local=e.age if two else boss.clock
	var gap=server-local
	if gap<=-.14:return .0
	if gap>.46:
		# Late joins skip past cues and damage. Skip old turns using only their
		# deck operations, so no earlier sounds or heals are played in a burst.
		is_seeking=true
		var before=boss.life
		if two:
			e.age=server
			boss.clock+=gap
			if server>=e.first:
				e.marker.voice=true
				if boss.turn<0:
					boss.core_body.collision_layer=2
					boss.garden.hide();boss.garden.light.light_energy=.0
					e.lit=1.;e.sun_scale=1.;boss.domain.heat(1.)
				while boss.turn<0 or e.age-e.start+.00001>=e.length:
					e.begin()
		else:
			boss.clock=server
			if server>=boss.FIRST:
				boss.core_body.collision_layer=2
				while boss.turn<0 or boss.clock-boss.move_start+.00004>=boss.cadence.length:
					boss.begin_turn()
		boss.life=before
		return dt
	return dt*clampf(1.+gap*2.7,.71,1.31)

func pause_combat(value):
	if not running or boss.ended:return
	paused=value
	wants_jump=false;wants_dash=false;wants_shot=false
	sight.fire_held=false;sight.precise=false
	if not shared:
		for node in music.get_children():node.stream_paused=value
	if not mobile:game.cursor(value)
	sight.controls()
	hud.queue_redraw()

func key_press(k):
	if k==KEY_ESCAPE or k==KEY_P:
		pause_combat(not paused);return
	if paused:
		if k==KEY_X:
			if shared:
				game.home()
			else:stop(true)
		elif k==KEY_ENTER:pause_combat(false)
		elif k==KEY_R and not shared:restart_map()
		return
	if k==KEY_R and not shared:restart_map();return
	if dead or boss.ended:return
	match k:
		KEY_Q:if boss.phase==2:wants_dash=true
		KEY_BRACKETLEFT:sight.tweak(-1)
		KEY_BRACKETRIGHT:sight.tweak(1)
		KEY_TAB:high=not high
		KEY_SPACE:wants_jump=true
		KEY_F11:
			var mode=get_window().mode
			get_window().mode=Window.MODE_WINDOWED if mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func control(event):
	if not running:return
	if event is InputEventKey and event.pressed and not event.echo:
		key_press(event.physical_keycode if event.physical_keycode else event.keycode)
		return
	if paused:
		if not mobile and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			pause_combat(false)
		return
	if dead or boss.ended:return
	if event is InputEventMouseMotion:
		sight.motion(event)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			sight.fire_held=event.pressed and sight.engaged
			if event.pressed and sight.engaged:wants_shot=true
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			sight.precise=event.pressed and boss.phase==1 and sight.engaged
			if event.pressed and boss.phase==2 and sight.engaged:wants_dash=true
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			sight.tweak(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)

func tap(cmd):
	match cmd:
		"pause","lotus/menu":key_press(KEY_ESCAPE)
		"lotus/exit":key_press(KEY_X)
		"suspend":pause_combat(true)
		"lotus/dash":key_press(KEY_Q)
		"jump":key_press(KEY_SPACE)
		"fire":if not paused and sight.engaged:wants_shot=true

func drag(v):
	if paused or not sight.engaged:return
	var event=InputEventMouseMotion.new()
	event.relative=v*1.65
	sight.motion(event)

func tick(dt):
	if not running:
		if game.battle.in_mode or not arena.enabled:return false
		if game.room.active:
			if latest.is_empty() or int(latest.id)==finished_id:
				if pending_id>=0 and Time.get_ticks_msec()-pending_ms>4400:
					pending_id=-1;pending_ms=-1
					arena.replant()
					game.ui.notice("莲池未响应，请检查房间连接和服务版本",3.2)
				return false
		elif pending_id<0 or game.show!="":return false
		start()
	if not arena.enabled or game.battle.in_mode or shared!=game.room.active:stop(true);return false
	if paused and not shared:return true
	if waiting:
		if not latest.is_empty() and (int(latest.get("preparing",0))>0 or server_seconds()<0.):
			boss.paint(.0,cam)
			keep_pool_visible()
			w.recenter(cam.position)
			hud.queue_redraw()
			return true
		waiting=false
		music.start()
		print("LOTUS ready ",key," ms=",snappedf(server_seconds()*1000.,1.))
	var pace=adjust_tick(dt)
	music.tick(pace);take_time+=pace
	sight.controls()
	var driving=sight.engaged and not dead and not paused and not boss.ended
	var m={"x":0.,"z":0.,"view":sight.yaw if sight.engaged else view_yaw(),"jump":false,"fast":false,"brake":false,"rise":0.}
	if driving:
		m.x=float(game.pressed(KEY_D))-float(game.pressed(KEY_A))
		m.z=float(game.pressed(KEY_W))-float(game.pressed(KEY_S))
		m.fast=game.pressed(KEY_SHIFT);m.jump=wants_jump
		if mobile:
			var pad=game.touch
			m.x=pad.stick.x;m.z=pad.stick.y;m.fast=bool(pad.hold&1)
			sight.fire_held=bool(pad.hold&16)
			sight.precise=bool(pad.hold&1024) and boss.phase==1
	if boss.phase==2 and not dead and not boss.ended:
		boss.eclipse.kit.apply_controls(m,false,driving and (wants_jump or game.pressed(KEY_SPACE) or (mobile and bool(game.touch.hold&4))),dt)
	if not dead:
		player.tick(dt,m)
		if driving and wants_dash and boss.phase==2:boss.eclipse.dodge(Hero.forward(m.view)*m.z+Hero.right(m.view)*m.x)
		if driving and (wants_shot or sight.fire_held):
			sight.frame(.0)
			if sight.fire():
				music.play("flux",-15.4,.846+.07*cos(physical_hits*.87))
				physical_hits+=1
	else:player.rig.hide()
	wants_dash=false;wants_jump=false;wants_shot=false
	arena.tick(dt)
	w.water.tick(dt,player,arena)
	if boss.phase==2 and not dead and not boss.ended:boss.eclipse.apply_motion(dt)
	boss.clamp_position()
	boss.progress(pace)
	frameshot(dt)
	if dead:player.rig.hide()
	keep_pool_visible()
	rain(dt)
	boss.paint(pace,cam)
	w.recenter(cam.position);w.follow_target(cam.position,player.position,0)
	if boss.phase==2 and not sight.engaged:
		var at=boss.to_global(Vector3(0.,4.32,1.178))
		var frame=Vector4(at.x,at.y,at.z,6.78)
		for material in [w.lm[6],w.lm[7],w.ornament,w.shoots]:
			if material:material.set_shader_parameter("view_target",frame)
	w.water.draw(cam)
	arena.pose(cam,player,dt)
	if shared:
		game.room.clear_lens(cam.global_position)
		for rec in game.room.people.values():
			if party.get(int(rec.slot),100)==0:rec.body.hide()
	hud.queue_redraw()
	if boss.ended:
		if paused:paused=false
		if boss.since_end>=END_LENGTH:stop()
	return true

func status():
	return {"lotus":key,"phase":boss.phase,"hp":boss.hp,"life":boss.life,"turn":boss.turn,
		"move":boss.moves.step if boss.phase==1 else boss.eclipse.kit.index,"dead":dead,
		"seconds":snappedf(boss.clock if boss.phase==1 else boss.eclipse.age,.01),"result":boss.outcome,
		"shots":sight.combat_shots,"hits":sight.on_target,"party":party.size(),"aim":sight.engaged,"pause":paused,"waiting":waiting}
