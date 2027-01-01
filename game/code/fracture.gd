extends RefCounted
# The original whole tile remains immutable. Only the tiles touched by a cut are replaced.
# The CPU buffers and the collision faces carry exactly the same piece ids.
const DATA := "res://campus/"
const Apron=preload("res://code/city_apron.gd")
var world
var groups: Array
var box_centers: PackedVector3Array
var half: PackedVector3Array
var shade: PackedInt32Array
var sizes: PackedFloat32Array
var intact: PackedByteArray
var roots: PackedByteArray
var adj_offsets: PackedInt32Array
var neighbors: PackedInt32Array
var tile_ranges: PackedInt32Array
var tile_members: PackedInt32Array
var tile_offsets: PackedInt32Array
var links: PackedInt32Array
var removed: PackedByteArray
var stress: PackedFloat32Array
var area_owner: PackedInt32Array
# 0 buildings, 1 furniture, 2 road skin, 3 street lights, 4 parked transport, 5 terraces.
var category: PackedByteArray
var broken_by_type: Array=[0,0,0,0,0,0]
const TYPES={"structure":0,"fixture":1,"roads":2,"paving":2,"lamp":3,"vehicle":4,"edge":5,"stairs":5,"plinth":5}
var owner_boxes: Array = []
var damaged: Dictionary = {}
var changed_groups:Dictionary={}
var dirty: Dictionary = {}
var cache: Dictionary = {}
var cache_order: Array = []
var cascade: Dictionary = {}
var pending: Dictionary = {}
var seen: PackedInt32Array
var work: PackedInt32Array
var serial:=0
var broken:=0
var dropped:=0
var last_label:=""
var burns:Dictionary={}
var last_contact:=Vector3.ZERO
var support_delay:=0.0
var wait_collapse:=0.0
var tick_cost:=0
var rebuilds:=0
var cache_bytes:=0
var cache_peak:=0
var last_collisions:=0
var cut_faces:=0
var hull:=PackedVector3Array()
var axis: Array = []
var loads:=0
var file_errors:=0
var spatial={}
var active_checks:Dictionary={}
var next_scan:int=0
var rebuild_time:=0
var decode_time:=0
var prepare_time:=0
var apply_time:=0
var max_tile:=0
var worst_tile:=0
var max_hit:=0
var digest: Array=[]
const CELLS=8.0
const CACHE_LIMIT:=96000000

class Reader:
	var a:PackedByteArray
	var pos:=0
	func _init(arr:PackedByteArray):
		a=arr
	func val():
		pos+=4
		return a.decode_u32(pos-4)
	func table(n=-1) -> PackedInt32Array:
		if n<0:n=val()
		pos+=4*n
		return a.slice(pos-4*n,pos).to_int32_array()
	func floats() -> PackedFloat32Array:
		var n=val()
		pos+=4*n
		return a.slice(pos-4*n,pos).to_float32_array()
	func bytes() -> PackedByteArray:
		var n=val()
		pos+=n
		return a.slice(pos-n,pos)
	func arr(t,w,n=-1):
		if n<0:n=val()
		var head:=var_to_bytes(t)
		head.encode_u32(4,n)
		head.append_array(a.slice(pos,pos+w*n))
		pos+=w*n
		return bytes_to_var(head)
	func v3(n=-1) -> PackedVector3Array:
		return arr(PackedVector3Array(),12,n)

func init(w):
	world=w
	var info=world.json("fracture")
	groups=info.groups
	var index_bytes:PackedByteArray
	if FileAccess.file_exists(DATA+"fracture.dat"):
		index_bytes=FileAccess.get_file_as_bytes(DATA+"fracture.dat")
	else:
		var compressed=FileAccess.open_compressed(DATA+"fracture.gcz",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
		index_bytes=compressed.get_buffer(compressed.get_length())
		compressed.close()
	var rd=Reader.new(index_bytes)
	if rd.a.slice(0,4).get_string_from_ascii()!="XBV4":
		push_error("Wrong fracture atlas version")
		file_errors+=1
	rd.pos=4
	box_centers=rd.v3()
	half=rd.v3()
	shade=rd.table()
	sizes=rd.floats()
	roots=rd.bytes()
	adj_offsets=rd.table()
	neighbors=rd.table()
	tile_ranges=rd.table()
	tile_members=rd.table()
	tile_offsets=rd.table()
	links=rd.table()
	var n=box_centers.size()
	intact=FileAccess.get_file_as_bytes(DATA+"support.dat")
	if intact.size()!=n:
		push_error("Missing intact support graph")
		file_errors+=1
		intact.resize(n);intact.fill(250)
	if rd.pos!=rd.a.size() or n!=int(info.vertices) or world.blocks.size()!=int(info.tiles):
		push_error("Architecture data mismatch")
		file_errors+=1
	removed.resize(n)
	seen.resize(n)
	work.resize(n)
	stress.resize(n)
	area_owner.resize(n)
	category.resize(n)
	for index in groups.size():
		var row=groups[index]
		row.first=int(row.first)
		row.count=int(row.count)
		if row.id==Apron.GROUP_ID and Apron.active(int(row.first_tile),world.apron_tiles):
			Apron.pool(row,box_centers,half)
		var family=TYPES[row.get("kind","structure")]
		for k in range(row.first,row.first+row.count):
			area_owner[k]=index
			category[k]=family
		owner_boxes.append(AABB(world.v(row.lo),world.v(row.hi)-world.v(row.lo)))
	for k in n:
		var cell=Vector3i((box_centers[k]/CELLS).floor())
		if not spatial.has(cell):spatial[cell]=[]
		spatial[cell].append(k)
	print("CUTS ",groups.size()," assemblies, ",n," pieces, ",links.size()," visual and physics ranges")

const MAX_READS=6
var read_tasks:Dictionary={}
var waits:int=0
var misses:int=0
class DecodeJob:
	var apron_tiles:Vector2i
	func _init(tiles:Vector2i):
		apron_tiles=tiles
	var task:int=-1
	var result
	func run(tile:int):
		result=parse(tile)
	func parse(tile:int):
		var data=FileAccess.get_file_as_bytes(DATA+"fracture/"+str(tile)+".dat")
		if data.size()<5:
			push_error("Missing fracture tile "+str(tile))
			return null
		var n=data.decode_u32(0)
		var raw=data.slice(4).decompress(n,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=n:
			push_error("Invalid fracture tile "+str(tile))
			return null
		var rd=Reader.new(raw)
		var surfaces=[]
		for s in rd.val():
			var code=rd.val()
			var nv=rd.val()
			var ni=rd.val()
			var a=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=rd.v3(nv)
			a[Mesh.ARRAY_NORMAL]=rd.v3(nv)
			a[Mesh.ARRAY_COLOR]=rd.arr(PackedColorArray(),16,nv)
			a[Mesh.ARRAY_TEX_UV]=rd.arr(PackedVector2Array(),8,nv)
			var indices=rd.table(ni)
			var ranges=rd.table()
			surfaces.append([code,a,indices,ranges,rd.table()])
		var item={"surfaces":surfaces,"faces":rd.v3(),"coarse":rd.v3(),"pieces":rd.table(),"bytes":n}
		if Apron.active(tile,apron_tiles):
			for s in surfaces:Apron.adjust(s[1])
			item.faces=Apron.positions(item.faces)
			item.coarse=Apron.positions(item.coarse)
		if rd.pos!=n:
			push_error("Unaligned fracture data")
			return null
		return item

func prime(tile:int):
	if tile<50000 or read_tasks.size()>=MAX_READS or cache.has(tile) or read_tasks.has(tile):return
	var job=DecodeJob.new(world.apron_tiles)
	job.task=WorkerThreadPool.add_task(job.run.bind(tile),false,"read facade")
	read_tasks[tile]=job

func prime_point(contact:Vector3,r:float):
	for bucket in neighbors_in_radius(contact,r+2.84):
		for k in bucket:
			if removed[k] or box_centers[k].distance_squared_to(contact)>(r+2.84)*(r+2.84):continue
			for i in range(tile_offsets[k],tile_offsets[k+1]):prime(links[i])
			if read_tasks.size()>=MAX_READS:return

func drain_reads(force:bool):
	for tile in read_tasks.keys():
		if force or WorkerThreadPool.is_task_completed(read_tasks[tile].task):fetch(tile)

func fetch(tile:int):
	if cache.has(tile):return cache[tile]
	var start_usec=Time.get_ticks_usec()
	var item
	if read_tasks.has(tile):
		var job=read_tasks[tile]
		if not WorkerThreadPool.is_task_completed(job.task):waits+=1
		WorkerThreadPool.wait_for_task_completion(job.task)
		read_tasks.erase(tile)
		item=job.result
	else:
		misses+=1
		item=DecodeJob.new(world.apron_tiles).parse(tile)
	if item==null:
		file_errors+=1
		return null
	var n=item.bytes
	loads+=1
	cache[tile]=item
	cache_order.push_back(tile)
	cache_bytes+=n
	while cache_bytes>CACHE_LIMIT and cache_order.size()>3:
		var first=cache_order.pop_front()
		cache_bytes-=cache[first].bytes
		cache.erase(first)
	cache_peak=maxi(cache_peak,cache_bytes)
	decode_time+=Time.get_ticks_usec()-start_usec
	return item

func remainder(arr,spans:PackedInt32Array):
	# Mostly long contiguous runs. Usually only one or two index slices change.
	var result=null
	var begin:=0
	for k in range(0,spans.size(),3):
		if not removed[spans[k]]:continue
		var end=spans[k+1]
		if result==null:result=arr.slice(0,end)
		elif begin<end:result.append_array(arr.slice(begin,end))
		begin=end+spans[k+2]
	if result==null:return arr
	if begin<arr.size():result.append_array(arr.slice(begin))
	return result

func collision_for(src):
	# Copy unchanged runs as their source triangles, so only pieces on the rim
	# contribute new triangle soup to the physics engine.
	var chunks:PackedInt32Array=src.pieces
	var base:PackedVector3Array=src.coarse
	var cut:PackedVector3Array=src.faces
	var out=PackedVector3Array()
	var j:=0
	var keep:=0
	while j<chunks.size():
		var end:=j+3+chunks[j+2]*3
		var first:=j+3
		while first<end and removed[chunks[first]]==0:first+=3
		if first<end:
			if keep<chunks[j]:out.append_array(base.slice(keep,chunks[j]))
			keep=chunks[j]+chunks[j+1]
			for e in range(j+3,end,3):
				if removed[chunks[e]]==0:
					out.append_array(cut.slice(chunks[e+1],chunks[e+1]+chunks[e+2]))
		j=end
	if keep==0:return base
	if keep<base.size():out.append_array(base.slice(keep))
	return out

func rebuild(tile:int):
	var t0=Time.get_ticks_usec()
	var src=fetch(tile)
	var t1=Time.get_ticks_usec()
	if src==null:return
	var m=ArrayMesh.new()
	var region=world.blocks[tile]
	var seam_v=PackedVector3Array()
	var seam_n=PackedVector3Array()
	var seam_c=PackedColorArray()
	var seam_uv=PackedVector2Array()
	for surf in src.surfaces:
		var indices=remainder(surf[2],surf[3])
		if indices.is_empty():continue
		var arrays=surf[1].duplicate(false)
		arrays[Mesh.ARRAY_INDEX]=indices
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		m.surface_set_material(m.get_surface_count()-1,world.lm[surf[0]])
		if not surf[4].is_empty():
			append_lining(surf,seam_v,seam_n,seam_c,seam_uv)
	if seam_v.size()>0:
		var arr=[]
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=seam_v
		arr[Mesh.ARRAY_NORMAL]=seam_n
		arr[Mesh.ARRAY_COLOR]=seam_c
		arr[Mesh.ARRAY_TEX_UV]=seam_uv
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		m.surface_set_material(m.get_surface_count()-1,world.lm[0])
		cut_faces+=seam_v.size()/3
	var t2=Time.get_ticks_usec()
	region.mi.visible=m.get_surface_count()>0
	if region.mi.visible:region.mi.mesh=m
	if region.collider:
		var faces=collision_for(src)
		if faces.is_empty():
			region.collider.disabled=true
		else:
			var shape=ConcavePolygonShape3D.new()
			shape.backface_collision=true
			shape.set_faces(faces)
			region.collider.shape=shape
			region.collider.disabled=false
		last_collisions=faces.size()/3
	world.water.sync(tile)
	damaged[tile]=true
	rebuilds+=1
	var t3=Time.get_ticks_usec()
	rebuild_time+=t3-t0
	prepare_time+=t2-t1;apply_time+=t3-t2
	if t3-t0>max_tile:
		max_tile=t3-t0;worst_tile=tile

func flush(budget:=4500):
	var t=Time.get_ticks_usec()
	if budget<100000:
		for tile in dirty:
			prime(tile)
			if read_tasks.size()>=MAX_READS:break
	for tile in dirty.keys():
		if budget<100000 and not cache.has(tile):continue
		rebuild(tile)
		dirty.erase(tile)
		if Time.get_ticks_usec()-t>budget:break
	tick_cost=Time.get_ticks_usec()-t

func inside_changed_building(foot:Vector3):
	var here=Vector2(foot.x,-foot.z)
	for id in changed_groups:
		var group=groups[id]
		if foot.y>group.hi[1]-.72 or foot.y<group.lo[1]-2.76:continue
		var site=world.world_info.labels.get(group.id)
		if site==null or group.id.begins_with("GATE") or group.id.begins_with("CONN"):continue
		var poly=PackedVector2Array()
		for v in site.poly:poly.append(Vector2(v[0],v[1]))
		if Geometry2D.is_point_in_polygon(here,poly):return group.id
	return ""

func restore():
	drain_support()
	for tile in dirty:
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
	for tile in dirty:
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
	for tile in dirty:
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
	for tile in dirty:
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
	for tile in burns:
		if not damaged.has(tile):damaged[tile]=true
	for tile in damaged:
		var region=world.blocks[tile]
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
		if world.opaque_map.has(tile):world.opaque_map[tile].visible=true
		region.mi.mesh=region.original
		if burns.has(tile):
			region.mi.set_instance_shader_parameter("scorch_a",Vector4.ZERO)
			region.mi.set_instance_shader_parameter("scorch_b",Vector4.ZERO)
		region.mi.visible=true
		world.water.sync(tile)
		if region.collider:
			region.collider.shape=region.shape
			region.collider.disabled=false
	damaged.clear()
	changed_groups.clear()
	burns.clear()
	dirty.clear()
	cascade.clear()
	pending.clear()
	removed.fill(0)
	stress.fill(0.)
	broken=0
	broken_by_type=[0,0,0,0,0,0]
	dropped=0
	cut_faces=0
	last_label=""
	support_delay=0.
	wait_collapse=0.

func remove_panel(k:int):
	if removed[k]:return
	removed[k]=1
	changed_groups[area_owner[k]]=true
	broken+=1
	broken_by_type[category[k]]+=1
	if category[k]==3 or category[k]==1:
		world.lose_light(box_centers[k],groups[area_owner[k]].id)
		if groups[area_owner[k]].id=="OBJ_304":world.water.disable_pump(box_centers[k])
	for i in range(tile_offsets[k],tile_offsets[k+1]):
		if not dirty.has(links[i]) and world.opaque_map.has(links[i]):world.opaque_map[links[i]].visible=false
		if not dirty.has(links[i]) and world.opaque_map.has(links[i]):world.opaque_map[links[i]].visible=false
		if not dirty.has(links[i]) and world.opaque_map.has(links[i]):world.opaque_map[links[i]].visible=false
		if not dirty.has(links[i]) and world.opaque_map.has(links[i]):world.opaque_map[links[i]].visible=false
		dirty[links[i]]=true
		prime(links[i])

func support(group:int):
	# Walk the remaining contact graph from its original ground or bridge attachments.
	var row=groups[group]
	serial+=1
	var top:=0
	var cur:=0
	for k in range(row.first,row.first+row.count):
		if roots[k] and not removed[k]:
			seen[k]=serial
			work[top]=k
			top+=1
	while cur<top:
		var k=work[cur]
		cur+=1
		for j in range(adj_offsets[k],adj_offsets[k+1]):
			var m=neighbors[j]
			if removed[m] or seen[m]==serial:continue
			seen[m]=serial
			work[top]=m
			top+=1
	var order=[]
	for k in range(row.first,row.first+row.count):
		if seen[k]!=serial and not removed[k] and not cascade.has(k):
			order.append(k)
	if order.is_empty():return
	order.sort_custom(func(a,b):return box_centers[a].y<box_centers[b].y)
	for k in order:cascade[k]=true
	wait_collapse=maxf(.061,wait_collapse)

func settle(dt:float):
	var fallen=[]
	if not pending.is_empty():
		support_delay-=dt
		check_results()
		if support_delay<=0. and active_checks.size()<3:
			for group in pending:
				if active_checks.has(group):continue
				var job=Support.new()
				var row=groups[group]
				job.task=WorkerThreadPool.add_task(job.scan.bind(row.first,row.count,removed.slice(row.first,row.first+row.count),roots,adj_offsets,neighbors,intact),true,"panel connectivity")
				active_checks[group]=job
				support_delay=.037
				break
	wait_collapse-=dt
	if wait_collapse>0. or not dirty.is_empty() or cascade.is_empty():return fallen
	for k in cascade.keys():
		cascade.erase(k)
		if not removed[k]:
			fallen.append(k)
			remove_panel(k)
			dropped+=1
		if fallen.size()>=clampi(12+cascade.size()/17,12,86):break
	wait_collapse=.04
	return fallen

func neighbors_in_radius(center:Vector3,r:float):
	var a=Vector3i(((center-Vector3.ONE*r)/CELLS).floor())
	var b=Vector3i(((center+Vector3.ONE*r)/CELLS).floor())
	var result=[]
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			for z in range(a.z,b.z+1):
				var bucket=spatial.get(Vector3i(x,y,z))
				if bucket!=null:result.append(bucket)
	return result

func hit(at:Vector3,direction:Vector3,radius:float,force:float,blade:=false,contact_tile:=-1):
	var struck=[]
	var best_score=INF
	var nearby=neighbors_in_radius(at,radius+3.21)
	var front=direction.normalized()
	var side=Vector3(front.z,0.,-front.x).normalized()
	for bucket in nearby:
		for k in bucket:
			if removed[k]:continue
			var group=area_owner[k]
			var kind=category[k]
			# A rolling wheel and a blade should not strip the road they rest on.
			if blade and kind==2:continue
			var rel=box_centers[k]-at
			var ext=half[k]
			var abs_delta=rel.abs()
			if abs_delta.x>radius+ext.x or abs_delta.z>radius+ext.z or abs_delta.y>radius+ext.y:continue
			var near=(abs_delta-ext).max(Vector3.ZERO)
			var dist=near.length()*.79+rel.length()*.21
			if kind==2 or kind==5:
				if blade:
					if near.length_squared()>.28 or rel.y+ext.y<-.29:continue
				elif near.length()>radius*(.52 if kind==2 else .71):continue
				# Long, thin pieces are still reachable at their ends.
				dist=minf(dist,near.length()+.32)
			elif kind!=0:
				dist=minf(dist,near.length()+.39)
			if blade and near.length_squared()>.035:
				var local=rel.dot(front)
				if local< -1.14 or local>2.49 or absf(rel.dot(side))>1.86+.51*ext.length():continue
				if rel.y>1.8+ext.y*.58 or rel.y< -1.66:continue
			if dist>=radius:continue
			var style=shade[k]>>24
			var weight=clampf(sqrt(sizes[k])*.114+.54,.61,1.16)
			var strength=[1.0,.53,1.14,.72][style]*weight
			var energy=force*(1.-.76*dist/radius)
			if dist<.39 or (radius<2.3 and near.length()<.13):energy=maxf(energy,1.4)
			stress[k]+=energy
			if stress[k]<strength:continue
			remove_panel(k)
			struck.append(k)
			var owner=groups[group]
			if owner.anchors<owner.count:
				if active_checks.has(group):active_checks[group].repeat_once=true
				if not pending.has(group):
					if pending.is_empty():support_delay=.117
					pending[group]=true
			var score=dist+(.86 if kind in [2,5] else .0)
			if score<best_score:
				best_score=score
				last_label=groups[group].title
				last_contact=at
	if not blade and not struck.is_empty():
		var marked={}
		for k in struck:
			for pos in range(tile_offsets[k],tile_offsets[k+1]):
				var tile_id=links[pos]
				if marked.has(tile_id):continue
				var target=world.blocks[tile_id].mi
				if burns.has(tile_id):target.set_instance_shader_parameter("scorch_b",burns[tile_id])
				var patch=Vector4(at.x,at.y,at.z,radius*1.176+.371)
				burns[tile_id]=patch
				marked[tile_id]=true
				target.set_instance_shader_parameter("scorch_a",patch)
	if contact_tile>=50000 and dirty.has(contact_tile):
		rebuild(contact_tile)
		dirty.erase(contact_tile)
	return struck

func color_of(k:int):
	var v=shade[k]
	return Color((v&255)/255.,((v>>8)&255)/255.,((v>>16)&255)/255.).linear_to_srgb()

func detached_mesh(k:int):
	# Carry the actual sliced surfaces with the body, including text, windows, frames and signs.
	var m=ArrayMesh.new()
	var middle=box_centers[k]
	hull=PackedVector3Array([Vector3.UP*.054,Vector3.DOWN*.054,Vector3.RIGHT*.054,Vector3.LEFT*.054,Vector3.FORWARD*.054,Vector3.BACK*.054])
	var used:=0
	for a in range(tile_offsets[k],tile_offsets[k+1]):
		var src=fetch(links[a])
		if src==null:continue
		for surf in src.surfaces:
			if surf[0]==2:continue
			var ranges:PackedInt32Array=surf[3]
			var at:=-1
			for pos in range(0,ranges.size(),3):
				if ranges[pos]==k:
					at=pos
					break
			if at<0:continue
			var nums=ranges[at+2]
			if nums>9300 or used+nums>12600:continue
			var data:Array=surf[1]
			var indices:PackedInt32Array=surf[2]
			var begin=ranges[at+1]
			var verts=PackedVector3Array()
			var norm=PackedVector3Array()
			var color=PackedColorArray()
			var uv=PackedVector2Array()
			var v:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var c:PackedColorArray=data[Mesh.ARRAY_COLOR]
			var u:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
			verts.resize(nums);norm.resize(nums);color.resize(nums);uv.resize(nums)
			for p in nums:
				var idx=indices[begin+p]
				verts[p]=v[idx]-middle
				norm[p]=n[idx]
				color[p]=c[idx]
				uv[p]=u[idx]
			for ii in range(0,nums,maxi(1,nums/54)):
				hull.append(verts[ii]*.843)
			used+=nums
			var arrays=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=verts
			arrays[Mesh.ARRAY_NORMAL]=norm
			arrays[Mesh.ARRAY_COLOR]=color
			arrays[Mesh.ARRAY_TEX_UV]=uv
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			m.surface_set_material(m.get_surface_count()-1,world.lm[surf[0]])
	return m if m.get_surface_count()>0 else null

func append_lining(surface,verts:PackedVector3Array,norms:PackedVector3Array,colors:PackedColorArray,tex:PackedVector2Array):
	# Rim faces are generated only where a missing shard touches a surviving one.
	var edges:PackedInt32Array=surface[4]
	var v:PackedVector3Array=surface[1][Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=surface[1][Mesh.ARRAY_NORMAL]
	var c:PackedColorArray=surface[1][Mesh.ARRAY_COLOR]
	var u:PackedVector2Array=surface[1][Mesh.ARRAY_TEX_UV]
	for j in range(0,edges.size(),4):
		var a=edges[j];var b=edges[j+1]
		if removed[a]==removed[b]:continue
		var i=edges[j+2];var p=edges[j+3]
		var start=v[i];var end=v[p]
		if removed[b]:start=v[p];end=v[i]
		var type=int(u[i].x)
		var glass=surface[0]==1 or type==3
		var width=.031 if glass else .054 if type==5 else .184 if type==9 or type==7 else .126
		var rear=n[i]*(-width)
		var cross=(end-start).cross(rear).normalized()
		if cross.length_squared()<.45:continue
		var tint=c[i].lerp(Color(.232,.218,.194,1.),.49) if not glass else Color(.089,.239,.265,1.)
		tint.a=.794
		var shade_in=tint.darkened(.51)
		shade_in.a=.623
		for k in [0,1,3,0,3,2]:
			var pt=start if k%2==0 else end
			if k>=2:pt+=rear
			verts.append(pt);norms.append(cross)
			colors.append(shade_in if k>1 else tint)
			tex.append(Vector2(5. if glass else 7.,0.))

func solid_envelope() -> PackedVector3Array:
	# Fit a bevelled convex prism in the local axes of each loose piece. The thickness floor
	# avoids coplanar-hull failures on paired glass sheets and sub-centimetre trim.
	var axis=Vector3.RIGHT
	var radius=.001
	for sample in hull:
		if sample.length_squared()>radius:
			radius=sample.length_squared()
			axis=sample
	axis=axis.normalized()
	var side=Vector3.ZERO
	for sample in hull:
		var projected=sample-axis*axis.dot(sample)
		if projected.length_squared()>side.length_squared():side=projected
	if side.length_squared()<.0005:side=axis.cross(Vector3.UP if absf(axis.y)<.91 else Vector3.RIGHT)
	side=side.normalized()
	var third=axis.cross(side).normalized()
	var basis=Basis(axis,side,third).orthonormalized()
	var inv=basis.transposed()
	var lo=Vector3.ZERO
	var hi=Vector3.ZERO
	for sample in hull:
		var local=inv*sample
		lo=lo.min(local)
		hi=hi.max(local)
	var mid=(lo+hi)*.421
	var radii=((hi-lo)*.425).max(Vector3(.062,.062,.062))
	var pts=PackedVector3Array()
	for s in [-1.,1.]:
		for t in [-1.,1.]:
			pts.append(basis*(mid+Vector3(s,t*.784,-.653)*radii))
			pts.append(basis*(mid+Vector3(s*.868,t,.591)*radii))
			pts.append(basis*(mid+Vector3(s*.559,t*.552,1.)*radii))
			pts.append(basis*(mid+Vector3(s*.418,t*.598,-1.)*radii))
	return pts

class Support:
	var task=-1
	var repeat_once=false
	var failed=PackedInt32Array()
	func scan(first:int,n:int,cut:PackedByteArray,anchor:PackedByteArray,offset:PackedInt32Array,adj:PackedInt32Array,baseline:PackedByteArray):
		var queue=PackedInt32Array()
		queue.resize(n)
		var distance=PackedInt32Array()
		distance.resize(n)
		var used=0
		var cur=0
		for i in n:
			if anchor[first+i] and not cut[i]:
				cut[i]=1;queue[used]=first+i;used+=1
		while cur<used:
			var node=queue[cur];cur+=1
			var steps=distance[node-first]+1
			for j in range(offset[node],offset[node+1]):
				var k=adj[j]
				if cut[k-first]==0:
					# Compare to the intact campus. Long detours through a distant
					# wing no longer hold an isolated strip of windows in the air.
					var flex=2+(1 if (k*3571)%11<4 else 0)
					if steps>int(baseline[k])+flex:
						cut[k-first]=2
						failed.append(k)
						continue
					cut[k-first]=1
					queue[used]=k;used+=1
					distance[k-first]=steps
		for i in n:
			if cut[i]==0:failed.append(i+first)
func check_results():
	for g in active_checks.keys():
		var job=active_checks[g]
		if not WorkerThreadPool.is_task_completed(job.task):continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		active_checks.erase(g)
		if not job.repeat_once:pending.erase(g)
		if job.failed.size()==0:continue
		var sorted=Array(job.failed)
		sorted.sort_custom(func(a,b):return box_centers[a].y<box_centers[b].y)
		for k in sorted:
			if not removed[k]:cascade[k]=true
		wait_collapse=maxf(.051,wait_collapse)
func drain_support():
	drain_reads(true)
	for job in active_checks.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	active_checks.clear()
