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
	var desc=[tile,file]
	for i in range(lo.x,hi.x+1):
		for j in range(lo.y,hi.y+1):
			var v=Vector2i(i,j)
			if not buckets.has(v):buckets[v]=[]
			buckets[v].append(desc)

func ensure(key:Vector2i):
	if recent.has(key):
		recent[key]=frame
		for entry in buckets.get(key,[]):
			if active.has(entry[0]):active[entry[0]][1]=frame
		return
	recent[key]=frame
	var group=buckets.get(key)
	if group==null:return
	for item in group:
		var id=item[0]
		if active.has(id):
			active[id][1]=frame;continue
		var rec=world.blocks[id]
		var shape=load(world.DIR+item[1]+"_hit.res")
		if not shape:failures+=1;continue
		if world.Apron.active(id,world.apron_tiles):shape=world.Apron.shape(shape)
		rec.shape=shape
		if rec.collider.shape==null:rec.collider.shape=shape
		active[id]=[shape,frame];loads+=1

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
	for id in active.keys():
		if pinned.has(id):active[id][1]=frame;continue
		var entry=active[id]
		if frame-entry[1]<3:continue
		var rec=world.blocks[id]
		if rec.shape!=entry[0] or rec.collider.shape!=entry[0] or rec.collider.disabled:continue
		rec.collider.shape=null;rec.shape=null
		active.erase(id);frees+=1
	if frees>0:recent.clear()

func follow(pos:Vector3):
	var key=cell(pos)
	if key==center:return
	center=key;frame+=1
	pinned.clear()
	for i in range(key.x-2,key.x+3):
		for j in range(key.y-2,key.y+3):
			var q=Vector2i(i,j)
			ensure(q)
			for entry in buckets.get(q,[]):pinned[entry[0]]=true
	expire()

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
