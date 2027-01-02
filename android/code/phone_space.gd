extends RefCounted
# Keep the original collision mesh and complete entity numbering. Distant
# trimeshes need no Jolt copy until they enter a camera/physics query.
const BUCKET=52.
var world
var buckets={}
var active={}
var recent={}
var frame=0
var center=Vector2i(-9999,-9999)
var pinned={}
var by_id={}
var upcoming=[]
var full_physics=false
var pending_loaded=0
var pending_aborted=0
var safety_loads=0
var worst_follow=0
var max_work=0
var last_service=-1
const PREFETCH_US=2300
var loads=0
var frees=0
var failures=0
var city=[]
var view_anchor=Vector3.INF
var view_band=-1
var deferred=[]
var city_visible=0

class PlantShape extends RefCounted:
	var body:StaticBody3D
	var owner:int
	var disabled:bool=false:
		set(value):
			body.shape_owner_set_disabled(owner,value)
			disabled=value
	func _init(parent:StaticBody3D,index:int,form:Shape3D,pos:Vector3):
		body=parent
		set_meta("grove",index)
		owner=body.create_shape_owner(self)
		body.shape_owner_set_transform(owner,Transform3D(Basis.IDENTITY,pos))
		body.shape_owner_add_shape(owner,form)

static func cell(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/BUCKET),floori(p.z/BUCKET))

func remember(tile:int,file:String,box:AABB):
	var lo=cell(box.position-Vector3(10.,0.,10.))
	var hi=cell(box.end+Vector3(10.,0.,10.))
	var desc=[tile,file,Vector2(box.position.x,box.position.z),Vector2(box.end.x,box.end.z)]
	by_id[tile]=desc
	for i in range(lo.x,hi.x+1):
		for j in range(lo.y,hi.y+1):
			var v=Vector2i(i,j)
			if not buckets.has(v):buckets[v]=[]
			buckets[v].append(desc)

# Resource copies supplied by the high detail stream keep precedence.
# Read .res data only. Strong references protect the exact resource cache entries
# until the main thread attaches the same shapes, in the original sequence.
var entry_workers=-1
var entry_hold=[]
static func _load_immutable(index:int,paths:PackedStringArray,results:Array):
	results[index]=ResourceLoader.load(paths[index])
func read_region(key:Vector2i,radius:int,hold:Array):
	var available=OS.get_processor_count()
	if available<4:return -1
	var ids={}
	var paths=PackedStringArray()
	for x in range(key.x-radius,key.x+radius+1):
		for z in range(key.y-radius,key.y+radius+1):
			for entry in buckets.get(Vector2i(x,z),[]):
				if ids.has(entry[0]) or active.has(entry[0]):continue
				ids[entry[0]]=true
				paths.append(world.DIR+entry[1]+"_hit.res")
	if paths.size()<14:return -1
	hold.resize(paths.size())
	var workers=mini(3,available-1)
	return WorkerThreadPool.add_group_task(_load_immutable.bind(paths,hold),paths.size(),workers,false,"Read campus collision geometry")

func first_read(point:Vector3):
	if entry_workers<0:entry_workers=read_region(cell(point),2,entry_hold)
func join_first():
	if entry_workers>=0:
		WorkerThreadPool.wait_for_group_task_completion(entry_workers)
		entry_workers=-1
func end_read():
	join_first()
	entry_hold.clear()

func load_item(item):
	var id=item[0]
	var current=active.get(id)
	if current!=null:
		current[1]=frame
		return
	var rec=world.blocks[id]
	var shape=load(world.DIR+item[1]+"_hit.res")
	if not shape:
		failures+=1
		return
	if world.Apron.active(id,world.apron_tiles):shape=world.Apron.shape(shape)
	if rec.shape==null:rec.shape=shape
	if rec.collider.shape==null:rec.collider.shape=shape
	active[id]=[shape,frame]
	loads+=1

func base_for_detail(tile:int):
	var item=by_id.get(tile)
	if item!=null:load_item(item)

func ensure(key:Vector2i):
	if recent.get(key,-1)==frame:return
	recent[key]=frame
	var group=buckets.get(key)
	if group==null:return
	for item in group:load_item(item)

func ray(a:Vector3,b:Vector3,mask:int):
	if (mask&(1|32|64|128|256|1024))==0:return
	var x=cell(a)
	var y=cell(b)
	if x==y:
		if x!=center:ensure(x)
		return
	# Sample at sub-cell intervals. The 10 m overlap covers all corner grazes.
	var d=Vector2(b.x-a.x,b.z-a.z)
	var n=maxi(1,ceili(d.length()/17.))
	var prev=Vector2i(-9999,-9999)
	for i in range(n+1):
		var next=cell(a.lerp(b,float(i)/n))
		if next!=prev and next!=center:ensure(next)
		prev=next

func probe(pos:Vector3):
	frame+=1
	center=Vector2i(-9999,-9999)
	ensure(cell(pos))
	expire()

func expire():
	for q in recent.keys():
		if frame-recent[q]>2:recent.erase(q)
	var prior=frees
	for id in active.keys():
		if pinned.has(id):active[id][1]=frame;continue
		var entry=active[id]
		if frame-entry[1]<3:continue
		var rec=world.blocks[id]
		if rec.shape!=entry[0] or rec.collider.shape!=entry[0] or rec.collider.disabled:continue
		rec.collider.shape=null;rec.shape=null
		active.erase(id);frees+=1
	if frees>prior:recent.clear()

# On arrival the entire centre cell plus its original 10 m overlap is synchronous.
# Ray and camera queries demand-load every crossed cell before querying the engine.
# Rigid-body and match modes keep the full pinned halo immediately.
func follow(pos:Vector3):
	var key=cell(pos)
	if key==center and world.party==full_physics:return
	var start=Time.get_ticks_usec()
	full_physics=world.party
	center=key;frame+=1
	pinned.clear()
	pending_aborted+=upcoming.size()
	upcoming.clear()
	var local=Vector2(pos.x,pos.z)
	var before=loads
	var hold=[]
	var job=read_region(key,2 if full_physics else 0,hold)
	if job>=0:WorkerThreadPool.wait_for_group_task_completion(job)
	ensure(center)
	for i in range(key.x-2,key.x+3):
		for j in range(key.y-2,key.y+3):
			var q=Vector2i(i,j)
			for entry in buckets.get(q,[]):
				var id=entry[0]
				if pinned.has(id):continue
				pinned[id]=true
				if active.has(id):continue
				var delta=local-local.clamp(entry[2],entry[3])
				if full_physics or delta.length_squared()<=19.*19.:load_item(entry)
				else:upcoming.append([delta.length_squared(),entry])
	hold.clear()
	upcoming.sort_custom(func(a,b):return a[0]>b[0])
	safety_loads+=loads-before
	expire()
	worst_follow=maxi(worst_follow,Time.get_ticks_usec()-start)

func pump():
	var epoch=Engine.get_process_frames()
	if last_service==epoch or upcoming.is_empty():return
	last_service=epoch
	var start=Time.get_ticks_usec()
	while not upcoming.is_empty():
		var item=upcoming.pop_back()[1]
		if not active.has(item[0]) and pinned.has(item[0]):
			load_item(item)
			pending_loaded+=1
		if Time.get_ticks_usec()-start>=PREFETCH_US:break
	max_work=maxi(max_work,Time.get_ticks_usec()-start)

func register_city(mi:MeshInstance3D,key:String,ext:Array,level:int):
	city.append([mi,key,Vector2(ext[0],ext[1]),Vector2(ext[2],ext[3])*.5,level])

func view(p:Vector3):
	if city.is_empty():return
	var band=int(clampf((p.y+25.)/25.,0.,16.))
	if view_band!=band or p.distance_squared_to(view_anchor)>32.*32.:
		var warp=not view_anchor.is_finite() or p.distance_squared_to(view_anchor)>330.*330.
		view_band=band;view_anchor=p
		var at=Vector2(p.x,p.z)
		deferred.clear()
		for d in city:
			var delta=(at-d[2]).abs()-d[3]
			var dist=Vector2(maxf(0.,delta.x),maxf(0.,delta.y)).length()
			var r=(412. if d[4]==0 else 406. if d[4]==1 else 270.)+band*45.
			if d[0].mesh!=null:
				if dist>r+180.:
					d[0].mesh=null
					city_visible-=1
			elif dist<r+80.:
				if warp and dist<r:bring(d)
				else:deferred.push_back([dist,d])
		deferred.sort_custom(func(a,b):return a[0]>b[0])
	for k in 3:
		if deferred.is_empty():break
		bring(deferred.pop_back()[1])

func bring(d):
	d[0].mesh=load(world.DIR+d[1]+".res")
	city_visible+=1
