extends Node
# One clock for in-game dialogue, music ducking, subtitles, and offline playback.
var bank={}
var combat_track=0
var score_start=.0
var previous_score:AudioStreamPlayer
var cross=.0
var queue_end=-1.
var loop_length=36.
var clips={}
var score:AudioStreamPlayer
var line:AudioStreamPlayer
var outputs=[]
var routes={0:"LotusActions"}
var playing_speech=""
var phrase=""
var history=[]
var clock=0.
var busy=-9.
var next_reaction=-9.
var next_pass=0.
var off=false
var record=false
var looping=true
var started=false
var latest=-5.
var fades=1.
var mix_bus=-1
var finished=false
var fade_clock=0.
var responders={}
var speaker_until=0.
var min_gap=.27
# A beat in the speech should coincide with the mechanism, including during a
# slow frame. These are positions in the finished audio, not wall-clock timers.
const BREAKS={
	"summon":[1.364,"白莲已尽，","你可敢再战？"],
	"inferno":[1.453,"莲心之火，","照破长夜！"],
	"arrival":[2.792,"你竟敢毁我莲池？！","我要你付出代价！"],
	"arrive_b":[3.391,"我守了它这么多年……","你怎么敢？！"],
	"shift":[1.304,"你以为……","这样就能赢我？！"],
	"down":[1.086,"记住了。","一草一木，皆有来处。"]
}
func clear_chapter():
	stop_dialogue()
	for o in outputs:o.stop()
	if mix_bus>=0:AudioServer.set_bus_volume_db(mix_bus,0.)
func stop_dialogue():
	line.stop()
	busy=-9.;speaker_until=0.;latest=-9.
	phrase="";playing_speech="";next_reaction=-9.;responders.clear()
func update_caption():
	if clock>=speaker_until:
		phrase=""
	elif BREAKS.has(playing_speech):
		var cue=BREAKS[playing_speech]
		phrase=cue[2] if clock-latest>=cue[0] else cue[1]
func player():
	var node=AudioStreamPlayer.new();add_child(node)
	if OS.has_feature("web"):node.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	return node
func configure(capture,prepared=null):
	record=capture
	score=player();line=player();previous_score=player()
	if prepared:
		bank=prepared[0];clips=prepared[1]
	else:
		for name in ["score","eclipse"]:
			read_bank(name,bank,clips,record)
	for i in 24:outputs.append(player())
	if record:return
	AudioServer.add_bus()
	mix_bus=AudioServer.bus_count-1
	AudioServer.set_bus_name(mix_bus,"LotusActions")
	AudioServer.set_bus_send(mix_bus,"Master")
	for lane in [-2,-1,1,2]:
		var id=AudioServer.bus_count
		AudioServer.add_bus()
		var label="LotusPan%d"%lane
		routes[lane]=label
		AudioServer.set_bus_name(id,label);AudioServer.set_bus_send(id,"LotusActions")
		var pan=AudioEffectPanner.new()
		pan.pan=lane*.216
		AudioServer.add_bus_effect(id,pan)
	for o in outputs:o.bus="LotusActions"
	var limiter=AudioEffectLimiter.new()
	limiter.threshold_db=-1.2;limiter.ceiling_db=-.6
	AudioServer.add_bus_effect(mix_bus,limiter)
static func read_bank(name0,bank_data,streams,record_only):
	var raw=FileAccess.get_file_as_bytes("res://lotus_battle/"+name0+".dat")
	var size=raw.decode_u32(0)
	var index=JSON.parse_string(raw.slice(4,4+size).get_string_from_utf8())
	bank_data.merge(index)
	if record_only:return
	for key in index:
		var info=index[key]
		if info.get("mp3",false):
			var cursor=4+size+int(info.at)
			var sample=AudioStreamMP3.new()
			sample.data=raw.slice(cursor,cursor+int(info.size))
			sample.loop=info.has("loop_start") or key=="cycle"
			sample.loop_offset=float(info.get("loop_start",0))/48000.
			streams[key]=sample
			continue
		var clip=AudioStreamWAV.new()
		clip.format=AudioStreamWAV.FORMAT_16_BITS;clip.stereo=true;clip.mix_rate=48000
		var wav_cursor=4+size+int(info.at)
		clip.data=raw.slice(wav_cursor,wav_cursor+int(info.size))
		if info.has("loop_start"):
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
			clip.loop_begin=int(info.loop_start);clip.loop_end=int(info.loop_end)
		if key=="cycle":
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD;clip.loop_end=int(info.size/4)
		streams[key]=clip
func clear():
	score.stop();previous_score.stop();stop_dialogue()
	combat_track=0;loop_length=36.;cross=.0;queue_end=-1.
	for o in outputs:o.stop()
	history.clear();clock=0.;started=false;fades=1.;finished=false;fade_clock=.0
	if mix_bus>=0:AudioServer.set_bus_volume_db(mix_bus,0.)
func play(key:String,gain:float,speed=1.,node=null,shift=0.):
	if key not in bank:return
	var lane=clampi(roundi(shift/.216),-2,2)
	if record:
		var info=[snappedf(clock,.0001),key,gain,speed]
		if lane:info.append(lane*.216)
		history.append(info)
		return
	if node==null:
		node=outputs.pop_front()
		outputs.append(node)
		if node.playing:
			for o in outputs:
				if not o.playing:node=o;break
		node.bus=routes[lane]
	node.stop();node.stream=clips[key];node.volume_db=gain
	node.pitch_scale=speed;node.play()
func say(key:String,force=false):
	if (clock<busy and not force) or not bank.has(key):return false
	playing_speech=key;phrase=bank[key].caption
	speaker_until=clock+bank[key].dry
	busy=speaker_until+min_gap
	latest=clock;update_caption()
	play(key,1.11,1.,line)
	return true
func react(pair:String,until:float):
	if clock<busy+.22 or clock<next_reaction:return false
	var options=pair.split(" ")
	var n=responders.get(pair,0)
	var key=options[n%options.size()]
	if bank[key].dry+.38>until:return false
	if say(key):
		responders[pair]=n+1;next_reaction=clock+13.28
		return true
	return false
func change_track(key):
	if not record:
		var old=previous_score
		previous_score=score;score=old
		cross=.49
	score_start=clock
	play(key,-5.2,1.,score)
	started=true;finished=false;fade_clock=.0;looping=false
	queue_end=-1.
func awaken_sun():
	combat_track=1
	change_track("darkscore")
func last_bars():
	if combat_track==1 and queue_end<0.:
		# Defer the new pulse to a score downbeat, not a frame-time hit.
		var step=5./3.
		var at=clock-score_start
		queue_end=score_start+.15+ceil((at-.15)/step)*step
func complete_battle():
	combat_track=3
	change_track("coda")
	finished=true
func start(loop=true):
	combat_track=0;queue_end=-1.
	looping=loop;started=true;finished=false;fade_clock=.0
	play("song",-5.2,1.,score)
	next_pass=clock+62.14
func tick(dt):
	clock+=dt
	if queue_end>=0. and clock>=queue_end:
		combat_track=2;change_track("lastscore")
	if started and looping and clock>=next_pass:
		play("cycle",-5.2,1.,score);next_pass+=36.
	update_caption()
	if record:return
	if cross>.0:
		cross=maxf(.0,cross-dt)
		previous_score.volume_db=move_toward(previous_score.volume_db,-60.,dt*91.)
		if cross<=0.:previous_score.stop()
	var talking=latest>=.0 and clock<speaker_until+.06
	var target=-12.53 if talking else -5.2
	AudioServer.set_bus_volume_db(mix_bus,move_toward(AudioServer.get_bus_volume_db(mix_bus),-5.677 if talking else .0,dt*(69. if talking else 12.)))
	if finished:
		fade_clock+=dt
		target-=maxf(.0,fade_clock-(3.75 if combat_track==3 else 1.75))*14.
		if fade_clock>=(6.876 if combat_track==3 else 5.37):
			score.stop();started=false;finished=false;fade_clock=0.
	score.volume_db=move_toward(score.volume_db,target,dt*(61. if talking else 14.))

func mute():
	off=not off
	AudioServer.set_bus_mute(0,off)
