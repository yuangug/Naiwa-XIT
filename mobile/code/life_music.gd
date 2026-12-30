extends Node
# A short, fully synthesized mallet keyboard. Each key can ring over the next one.
const KEYS=[KEY_A,KEY_S,KEY_D,KEY_F,KEY_G,KEY_H,KEY_J,KEY_K]
const CAPS=["A","S","D","F","G","H","J","K"]
const NOTES=["C","D","E","F","G","A","B","C′"]
const FREQ=[261.6256,293.6648,329.6276,349.2282,391.9954,440.,493.8833,523.2511]
const RATE=22050
var voices=[]
var highlights=[]
var bar=[]
var index=0
var count=0
var tick_left=0.
var stage="free"
var last_hit=-1
var feedback=""
var notes_played=0
var clips={}
var voice=0
var rnd=RandomNumberGenerator.new()

func build():
	rnd.randomize()
	for i in 8:
		var part=AudioStreamPlayer.new()
		if AudioServer.get_driver_name()=="Dummy":part.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		add_child(part);part.volume_db=-10.5
		voices.append(part);highlights.append(0.)
func tone(i:int):
	if clips.has(i):return clips[i]
	var freq=FREQ[i]
	var size=roundi(RATE*1.23)
	var samples=PackedByteArray()
	samples.resize(size*2)
	for n in size:
		var t=float(n)/RATE
		var phase=TAU*freq*t
		var smooth=smoothstep(.0,.0046,t)*(1.-smoothstep(.997,1.23,t))
		var y=sin(phase)*.49*exp(-3.9*t)+sin(phase*1.0019)*.25*exp(-4.13*t)
		y+=sin(phase*2.003+.05)*.24*exp(-7.1*t)+sin(phase*3.995)*.168*exp(-15.4*t)
		y+=.108*sin(phase*5.13)*exp(-38.6*t)
		samples.encode_s16(2*n,roundi(clampf(y*smooth,-1.,1.)*30610.))
	var wave=AudioStreamWAV.new()
	wave.mix_rate=RATE;wave.format=AudioStreamWAV.FORMAT_16_BITS;wave.data=samples
	clips[i]=wave
	return wave

func play(i:int):
	var p=voices[voice];voice=(voice+1)%voices.size()
	p.stream=tone(i);p.play()
	last_hit=i;highlights[i]=.37;notes_played+=1

func reset_session():
	stage="free";feedback="";count=0;tick_left=0.;last_hit=-1
	bar.clear();highlights.fill(0.)

func listen(again=false):
	if not again or bar.size()!=4:
		bar.clear()
		var tonic=rnd.randi_range(0,3)
		bar.append(tonic)
		for k in 3:
			var note=bar.back()
			while note==bar.back():note=rnd.randi_range(0,7)
			bar.append(note)
	highlights.fill(0.);tick_left=.21;index=0;count=0;stage="hear";feedback="看亮起的琴键，记住四个音"
func step(dt):
	for k in highlights.size():highlights[k]=maxf(0.,highlights[k]-dt)
	if stage!="hear":return
	tick_left-=dt
	if tick_left>0.:return
	if index==4:
		stage="echo"
		feedback="轮到你了　·　依次弹出刚才的四个音"
		return
	play(bar[index])
	index+=1;tick_left=.564

func strike(i:int):
	if stage=="hear" or i<0 or i>=8:return false
	play(i)
	if stage!="echo":return false
	if i!=bar[count]:
		count=0
		feedback="从第一个音再来一次　·　空格可重听"
		return false
	count+=1
	feedback="继续　·　还差 %d 个音"%(4-count)
	if count>=4:
		stage="won"
		feedback="四个音都对了！　按空格再来一段"
		return true
	return false
