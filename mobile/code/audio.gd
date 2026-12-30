extends Node
signal spatial_cue(point:Vector3,sample_id:String,gain:float,pitch:float)
var channels={}
var sfx:Array=[]
var muted:=false
var pointer:=0
var scene_voices:Array=[]
var voice:=0
var air:AudioStreamPlayer
var motor:AudioStreamPlayer
var skid:AudioStreamPlayer
var airflow:AudioStreamPlayer
var onroad=-1
var next_step=0
func sample(code:String):
	if not channels.has(code):
		channels[code]=load("res://sound/"+code+".wav")
	return channels[code]

func loop_music(code:String,gain):
	var p=AudioStreamPlayer.new()
	if AudioServer.get_driver_name()=="Dummy":p.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	if code!="":
		p.stream=sample(code)
		p.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		p.stream.loop_end=p.stream.get_length()*p.stream.mix_rate
		p.volume_db=gain
		p.play()
	return p
func setup():
	air=loop_music("air",-23.5)
	skid=loop_music("skid",-80.)
	airflow=loop_music("wing_wind",-80.)
	motor=loop_music("",-29.3)
	for k in 9:
		var p=AudioStreamPlayer.new()
		if AudioServer.get_driver_name()=="Dummy":p.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		add_child(p)
		sfx.append(p)
	for k in 12:
		var p=AudioStreamPlayer3D.new()
		if AudioServer.get_driver_name()=="Dummy":p.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.panning_strength=.84
		p.attenuation_filter_cutoff_hz=16500.
		add_child(p)
		scene_voices.append(p)
	for group in preload("res://code/plant_sound.gd").TAKES.values():
		for id in group:sample(id)
	for sample_id in ["eruption","shatter","whoosh","rubble","thunk","flux","masonry","masonry_b","grit","grit_b"]:
		sample(sample_id)

func at(pos:Vector3,id:String,gain:float,pitch:float):
	if scene_voices.is_empty():return
	var p=scene_voices[voice]
	voice=posmod(voice+1,scene_voices.size())
	p.position=pos
	p.stream=sample(id)
	p.volume_db=gain
	p.pitch_scale=pitch
	p.play()
	spatial_cue.emit(pos,id,gain,pitch)

func silence_debris():
	for p in scene_voices:p.stop()

func play(name:String,volume=-13.,pitch=1.):
	if sfx.is_empty():return
	var p=sfx[pointer]
	pointer=posmod(pointer+1,sfx.size())
	p.stream=sample(name)
	p.volume_db=volume
	p.pitch_scale=pitch
	p.play()

func footstep(gain):
	var lt=[.923,1.037,.982,1.043][next_step]
	play("step"+str(next_step),-18.5+gain*6.,lt)
	next_step=(next_step+1)%4

func mute(enable:bool):
	muted=enable
	AudioServer.set_bus_mute(0,enable)

func cycle(player,playing,delta):
	var id=player.mode if playing and not (player.mode==4 and player.wing.air_restart) else 0
	if onroad!=id:
		motor.stop()
		if id!=0:
			motor.stream=sample(["","motor","crawler","jet","aether_drive"][id])
			motor.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			motor.stream.loop_end=motor.stream.get_length()*motor.stream.mix_rate
			motor.volume_db=-31.;motor.play()
		onroad=id
	var speed=absf(player.speed)
	if id>0:
		var rpm=fmod(speed,8.7)*.087+minf(speed*.055,.55)
		var target=.657+rpm if id==1 else .752+speed*.061 if id==2 else .68+.516*player.wing.spool+minf(.214,speed*.00218) if id==4 else .895+speed*.017
		motor.pitch_scale=lerpf(motor.pitch_scale,target,minf(1.,delta*6.))
		var level=-30.+minf(speed*1.5,11.) if id!=4 else -29.+9.27*player.wing.spool+minf(4.69,speed*.069)
		motor.volume_db=lerpf(motor.volume_db,level,minf(1.,delta*5.))
	var wind=-72.
	if id==4:wind=-46.+minf(24.,speed*.262)+7.38*player.brake+6.14*player.wing.buffet
	airflow.volume_db=lerpf(airflow.volume_db,wind,minf(1.,delta*7.))
	airflow.pitch_scale=clampf(.647+speed*.0071,.777,1.397)
	skid.volume_db=lerpf(skid.volume_db,-26. if playing and id==1 and (player.drift>2.34 or player.brake>.6) and speed>9. else -65.,minf(1.,delta*11.))

func stop_all():
	for item in get_children():
		if item is AudioStreamPlayer or item is AudioStreamPlayer3D:
			item.stop()
			item.stream=null
	channels.clear()
