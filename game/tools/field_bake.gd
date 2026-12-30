extends SceneTree
const World=preload("res://code/campus.gd")
const DIST=3
const SX=-615
const SZ=-408
const NX=460
const NZ=236
func _initialize():
	bake.call_deferred()
func bake():
	var world=World.new()
	root.add_child(world)
	await process_frame
	world.build()
	await physics_frame
	await physics_frame
	var shape=PackedVector2Array()
	for p in world.json("roads").site:shape.append(Vector2(p[0],p[1]))
	var lakes=[]
	for w in world.json("water"):
		var r=w.rect
		lakes.append(Rect2(r[0],r[1],r[2],r[3]))
	var f=FileAccess.open(OS.get_environment("XIT_GRID"),FileAccess.WRITE)
	assert(f!=null)
	var start=Time.get_ticks_msec()
	var heights={}
	var info={}
	var roads=0
	for j in NZ:
		for i in NX:
			var n=i+j*NX
			var x=SX+i*DIST
			var z=SZ+j*DIST
			var q=Vector2(x,z)
			if not Geometry2D.is_point_in_polygon(q,shape):continue
			var dry=true
			for r in lakes:
				if r.has_point(q):dry=false
			if not dry:continue
			var hit=world.cast(Vector3(x,88.,z),Vector3(x,-35.,z),1|2|4|1024)
			if hit.is_empty() or hit.normal.y<.72 or hit.position.y>7. or hit.position.y< -19.:continue
			var layer=hit.collider.collision_layer
			if not (layer&32):continue
			var tag=(2 if layer&64 else 1 if hit.collider.has_meta("pavement") else 0)
			heights[n]=hit.position
			info[n]=tag
			if tag==2:roads+=1
	print("GROUND ",heights.size()," ROAD ",roads," ",Time.get_ticks_msec()-start)
	var dirs=[1,NX,NX+1,NX-1]
	var adj=PackedByteArray()
	adj.resize(NX*NZ)
	for n in heights:
		var a=heights[n]+Vector3.UP*.79
		for k in 4:
			var b=n+dirs[k]
			if not heights.has(b):continue
			var end=heights[b]+Vector3.UP*.79
			if absf(end.y-a.y)>1.45 or not world.cast(a,end,1|2|4|1024).is_empty():continue
			adj[n]|=(1<<k)
			adj[b]|=(16<<k)
	for i in NX*NZ:
		if not heights.has(i):f.store_32(0);continue
		f.store_16(roundi((heights[i].y+30.)*100.))
		f.store_8(info[i])
		f.store_8(adj[i])
	f.close()
	print("BAKED ",Time.get_ticks_msec()-start)
	quit()
