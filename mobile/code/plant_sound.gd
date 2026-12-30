extends RefCounted
# Plant sounds follow the physical event. The audio clock also runs in free roam,
# where the destruction simulation stays asleep. No gameplay RNG or collision changes.
const TAKES={
	"bark":["bark","bark_b"],
	"leaves":["leaves","leaves_b","leaves_c"],
	"wood_snap":["wood_snap","wood_snap_b","wood_snap_c"],
	"branches":["branches","branches_b"]
}
const SPACING={"bark":.158,"leaves":.234,"wood_snap":.162,"branches":.261}
var host
var world
var rng=RandomNumberGenerator.new()
var clock:=0.
var last:Dictionary={}
var previous:Dictionary={}
var requests:Dictionary={}
var contact:Dictionary={}
var brushing:Dictionary={}
var probe_mode:=-1
var probe_pos:=Vector3.ZERO

func init(scene):
	host=scene
	world=host.world
	rng.seed=301716
	reset()

func reset():
	clock=0.
	probe_mode=-1
	requests.clear()
	contact.clear()
	brushing.clear()
	for key in TAKES:last[key]=-100.

func queue_cue(kind:String,point:Vector3,gain:float,pitch:float,id:int):
	if clock-last[kind]<SPACING[kind]:return
	var dist=point.distance_to(host.controller.position) if is_instance_valid(host.controller) else 0.
	# Cheap near-field rolloff. Select one close voice per family for a row of
	# shrubs or a whole group of falling trees hit in the same physics step.
	gain-=maxf(0.,dist-2.)*.52
	if gain< -48. or (requests.has(kind) and requests[kind][1]>=gain):return
	requests[kind]=[point,gain,pitch,id]

func trunk(point:Vector3,normal_speed:float,id:int,mode:int):
	if id<0 or world.fallen_trees.has(id):return
	# Track the individual shape, never the static body (shared by a whole grove).
	var held=clock-contact.get(id,-10.)<.206
	contact[id]=clock
	if held or normal_speed<(.94 if mode==0 else .39):return
	var force=sqrt(clampf(normal_speed/9.,0.,1.))
	var gain=-25.8+force*14.7
	if mode==0:gain-=6.3
	queue_cue("bark",point,gain,1.078-.175*force,id)

func snap(id:int,where:Vector3,power:float,h:float):
	var size=clampf((h-4.)/10.,0.,1.)
	queue_cue("wood_snap",where,-14.1+minf(1.65,power)*2.12+.67*size,1.079-.173*size,id)

func settle(id:int,where:Vector3,velocity:float,h:float):
	var force=clampf(velocity*.065+h*.034,0.,1.)
	queue_cue("branches",where,-19.8+force*6.9,1.108-.173*force,id)

func brush(id:int,where:Vector3,power:float,soft:=false):
	var force=clampf(power,0.,1.)
	queue_cue("leaves",where,-22.8+force*8.4-(4.3 if soft else 0.),.906+.181*force,id)

func trace_shrubs(actor):
	var mode=actor.mode
	# Sandbox vehicles already submit a cue for each bush they actually release.
	if mode==4 or (host.enabled and mode in [1,2]):
		if probe_mode!=-1:probe_mode=-1;brushing.clear()
		return
	var pos:Vector3=actor.position
	var distance=probe_pos.distance_squared_to(pos)
	if mode!=probe_mode or distance>25.:
		probe_mode=mode;probe_pos=pos;brushing.clear()
		return
	if distance<.0081:return
	probe_pos=pos
	var forward=Vector3(sin(actor.heading),0.,-cos(actor.heading))
	var side=Vector3(-forward.z,0.,forward.x)
	var width=[.316,1.008,1.647,1.63][mode]
	var head=[.11,2.119,3.183,.35][mode]
	var rear=[.11,2.146,2.193,.39][mode]
	var top=[1.08,1.282,2.43,1.18][mode]
	var touching={}
	for id in world.plants_near(pos,head+width+2.05):
		var info=world.plant_info[id]
		if info.tree:continue
		var root:Vector3=world.tree_trunks[id]
		var t=root-pos
		if t.y>top or t.y+info.height<(.4 if mode==3 else .085):continue
		var z=t.dot(forward)
		var x=t.dot(side)
		# Slight exit hysteresis prevents a vibrating chassis from re-triggering.
		var r=clampf(info.w*.608,.214,1.05)+(.164 if brushing.has(id) else 0.)
		var edge=Vector2(maxf(0.,absf(x)-width),z-clampf(z,-rear,head))
		if edge.length_squared()>r*r:continue
		touching[id]=true
		if brushing.has(id):continue
		var pt=root+Vector3.UP*minf(.67,info.height*.58)
		if t.length_squared()>1.52 and world.cast(pos+Vector3.UP*.65,pt,256):continue
		var intensity=clampf(absf(actor.speed)*.069+.14,.19,1.)
		brush(id,pt,intensity,mode==0)
	brushing=touching

func tick(dt:float):
	clock+=dt
	if is_instance_valid(host.controller):trace_shrubs(host.controller)
	if not contact.is_empty():
		for id in contact.keys():
			if clock-contact[id]>.24:contact.erase(id)
	for kind in requests:
		var event=requests[kind]
		if kind=="bark" and world.fallen_trees.has(event[3]):continue
		var choices=TAKES[kind]
		# One extra offset excludes the previous take, even for two-sample sets.
		var index=(previous.get(kind,-1)+rng.randi_range(1,choices.size()-1))%choices.size()
		previous[kind]=index
		last[kind]=clock
		var gain=event[1]
		if kind=="leaves" and (requests.has("wood_snap") or clock-last["wood_snap"]<.19):gain-=4.8
		host.positioned.emit(event[0],choices[index],gain,event[2]*rng.randf_range(.953,1.048))
	requests.clear()
