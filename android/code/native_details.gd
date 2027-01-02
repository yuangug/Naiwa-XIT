extends RefCounted
# Compressed Godot resources, identical to the original 1,911 phone close-ups.
# A distance index keeps the work bounded. Collision shapes remain owned by MobileSpace.
const GRID=64.
var cells={}
var states={}
var work=[]
var inflight={}
var wanted={}
var saved={}
var retire=[]
var installed=0
var errors=0
var last=Vector3.INF
var last_mode=-1
var last_quality=-1
var distant=false
var deadline=0
var release_at=0
var blocked={}

func load_index():
	var index=JSON.parse_string(FileAccess.get_file_as_string("res://campus/near.json"))
	if not index is Array or index.is_empty():
		push_error("No detail index")
		errors+=1
		return
	for row in index:
		var id=int(row[0])
		states[id]=row
		var start=grid(row[2]-row[4],row[3]-row[5])
		var stop=grid(row[2]+row[4],row[3]+row[5])
		for x in range(start.x,stop.x+1):
			for z in range(start.y,stop.y+1):
				var key=Vector2i(x,z)
				if not cells.has(key):cells[key]=[]
				cells[key].append(id)
func grid(x,z):
	return Vector2i(floori(x/GRID),floori(z/GRID))
func refresh(p,m,quality,now):
	var dim=m==4 and p.y>46. or m==3 and p.y>62.
	if last_mode==m and last_quality==quality and distant==dim and now<deadline and Vector2(p.x-last.x,p.z-last.z).length_squared()<(5. if m==0 else 28.):return
	last=p;last_mode=m;last_quality=quality;distant=dim;deadline=now+1800
	var radius=[36.,56.,81.][quality]
	var hard=[6000000,11000000,17000000][quality]
	var limit=[34,58,82][quality]
	var seen={}
	var candidates=[]
	if not dim:
		var low=grid(p.x-radius-11.,p.z-radius-11.)
		var hi=grid(p.x+radius+11.,p.z+radius+11.)
		for x in range(low.x,hi.x+1):
			for z in range(low.y,hi.y+1):
				for id in cells.get(Vector2i(x,z),[]):
					if seen.has(id):continue
					seen[id]=true
					var r=states[id]
					var dx=maxf(0.,absf(p.x-r[2])-r[4])
					var dz=maxf(0.,absf(p.z-r[3])-r[5])
					var d=sqrt(dx*dx+dz*dz)-(10. if saved.has(id) else 0.)
					if d<=radius:candidates.append([d,r[6],id])
	candidates.sort_custom(func(a,b):return a[0]<b[0] if a[0]!=b[0] else a[1]>b[1])
	var total=0
	work.clear();wanted.clear();retire.clear()
	for item in candidates:
		var id=item[2]
		if wanted.size()>=limit:break
		if total+states[id][1]>hard or blocked.get(id,0)>now:continue
		wanted[id]=true;total+=states[id][1]
		if not saved.has(id) and not inflight.has(id):work.append(id)
	for id in saved:
		if not wanted.has(id):retire.append(id)

func install(id,mesh,world):
	if not mesh is ArrayMesh:return false
	for k in mesh.get_surface_count():
		var slot=int(mesh.surface_get_name(k))
		if slot<0 or slot>=world.lm.size():return false
		mesh.surface_set_material(k,world.lm[slot])
	if world.Apron.active(id,world.apron_tiles):mesh=world.Apron.mesh(mesh)
	var rec=world.blocks[id]
	saved[id]=rec.original
	rec.original=mesh
	rec.mi.mesh=mesh
	installed+=1
	return true

func poll(g,quality):
	var pos=g.player.position
	var now=Time.get_ticks_msec()
	var atlas=g.arena.atlas
	var world=g.campus
	refresh(pos,g.player.mode,quality,now)
	if now<release_at or not atlas.dirty.is_empty():return
	release_at=now+(60 if quality==0 else 32)
	# Only replace a damaged block's source. Reset then uses the right mesh at any distance.
	if not retire.is_empty():
		var id=retire.pop_back()
		if saved.has(id):
			var rec=world.blocks[id]
			rec.original=saved[id]
			if not atlas.damaged.has(id):rec.mi.mesh=rec.original
			saved.erase(id)
	for id in inflight.keys():
		var file=inflight[id]
		var state=ResourceLoader.load_threaded_get_status(file)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		inflight.erase(id)
		var mesh=ResourceLoader.load_threaded_get(file) if state==ResourceLoader.THREAD_LOAD_LOADED else null
		if wanted.has(id) and not atlas.damaged.has(id):
			if not install(id,mesh,world):
				blocked[id]=now+10000;errors+=1
		break
	while inflight.size()<2 and not work.is_empty():
		var id=work.pop_front()
		if atlas.damaged.has(id) or saved.has(id) or not world.blocks.has(id):continue
		var file="res://campus/detail/block"+str(id)+".res"
		var code=ResourceLoader.load_threaded_request(file,"",false,ResourceLoader.CACHE_MODE_IGNORE)
		if code!=OK:blocked[id]=now+10000;errors+=1
		else:inflight[id]=file
func finish():
	for path in inflight.values():
		ResourceLoader.load_threaded_get(path)
	inflight.clear()
