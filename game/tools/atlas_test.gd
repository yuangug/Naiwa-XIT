extends SceneTree
const World=preload("res://code/campus.gd")
const Atlas=preload("res://code/fracture.gd")
var scene
var atlas
func _initialize():call_deferred("run")
# The intact mesh groups faces by material. The damage stream groups the same
# triangles by shared fragment membership. Compare multiplicity and winding.
func triangle_counts(points:PackedVector3Array):
	var counts={}
	for k in range(0,points.size(),3):
		var key=points.slice(k,k+3).to_byte_array().hex_encode()
		counts[key]=counts.get(key,0)+1
	return counts
func run():
	scene=World.new()
	root.add_child(scene)
	scene.build()
	atlas=Atlas.new()
	atlas.init(scene)
	await physics_frame
	await physics_frame
	var face_count:=0
	var phys_count:=0
	var coarse_count:=0
	var unique_sets:=0
	var apron_tested:=0
	var cell_bounds:=0
	var failures=[]
	var min_triangles=999999999
	var t=Time.get_ticks_msec()
	for i in atlas.groups.size():
		atlas.support(i)
	if atlas.cascade.size()>0:failures.append(["unstable",atlas.cascade.size()])
	for tile in scene.blocks:
		var packed=atlas.fetch(tile)
		if packed==null:
			failures.append(["missing",tile])
			continue
		# A reordered atlas must apply exactly the same transforms to the original
		# city meshes and to meshes reconstructed by the fracture worker.
		var block=scene.blocks[tile]
		var shell:AABB=block.original.get_aabb()
		var bbox=AABB()
		var has_bbox=false
		for surf in packed.surfaces:
			var coords=surf[1][Mesh.ARRAY_VERTEX]
			if coords.is_empty():continue
			if not has_bbox:
				bbox=AABB(coords[0],Vector3.ZERO)
				has_bbox=true
			for pt in coords:bbox=bbox.expand(pt)
		if not has_bbox or shell.position.distance_to(bbox.position)>.012 or shell.end.distance_to(bbox.end)>.012:
			if not has_bbox or not shell.grow(.015).encloses(bbox):failures.append(["mesh_bounds",tile])
		cell_bounds+=1
		var apron=tile>=scene.apron_tiles.x and tile<scene.apron_tiles.y
		if apron:
			apron_tested+=1
			if not block.shape:failures.append(["no_apron_shape",tile])
			else:
				var previous_faces=block.shape.get_faces()
				if previous_faces.size()!=packed.coarse.size():failures.append(["apron_shape_count",tile,previous_faces.size(),packed.coarse.size()])
				else:
					var a0=triangle_counts(previous_faces);var b0=triangle_counts(packed.coarse)
					if a0!=b0:
						failures.append(["apron_shape",tile,a0.size(),b0.size()])
						print("DIFF ",tile," ",previous_faces.slice(0,3)," ",packed.coarse.slice(0,3))
		var k=tile-50000
		var lo=atlas.tile_ranges[k]
		var hi=atlas.tile_ranges[k+1]
		var pi=atlas.tile_members.slice(lo,hi)
		if pi.is_empty():failures.append(["empty",k])
		for a in packed.surfaces:
			var ids=a[3]
			if ids[-1]+ids[-2]!=a[2].size():failures.append(["range",tile])
			face_count+=a[2].size()/3
			min_triangles=mini(min_triangles,a[2].size()/3)
		phys_count+=packed.faces.size()/3
		coarse_count+=packed.coarse.size()/3
		if atlas.collision_for(packed).size()!=packed.coarse.size():failures.append(["start",tile])
		var j:=0
		var original:=0
		var clipped:=0
		var t1=packed.pieces
		while j<t1.size():
			unique_sets+=1
			if original!=t1[j] or t1[j+2]<1:failures.append(["coarse",tile,j]);break
			original+=t1[j+1]
			var bound=j+3+t1[j+2]*3
			for pos in range(j+3,bound,3):
				if clipped!=t1[pos+1] or not t1[pos] in pi:failures.append(["patch",tile,pos]);break
				clipped+=t1[pos+2]
			j=bound
		if original!=packed.coarse.size() or clipped!=packed.faces.size():failures.append(["coverage",tile])
		for id in pi:atlas.removed[id]=1
		if not atlas.collision_for(packed).is_empty():failures.append(["leftover",tile])
		for id in pi:atlas.removed[id]=0
		var pid=pi[pi.size()/2]
		if apron or tile%35==0 or tile==50000 or tile==50003:
			atlas.remove_panel(pid)
			atlas.flush(1000000)
			atlas.restore()
			var r=scene.blocks[tile]
			if r.mi.mesh!=r.original or (r.collider and r.collider.shape!=r.shape):
				failures.append(["reset",tile])
		if atlas.file_errors>0:break
		if tile%280==0:print("CHECKED ",tile," ",face_count," facets")
	if apron_tested!=3:failures.append(["apron_tiles",apron_tested])
	var stats={apron=apron_tested,mesh_bounds=cell_bounds,pieces=atlas.box_centers.size(),tiles=scene.blocks.size(),checks=atlas.rebuilds,fragments=face_count,physics=phys_count,coarse=coarse_count,clusters=unique_sets,errors=failures,load_errors=atlas.file_errors,ms=Time.get_ticks_msec()-t,cache_peak=atlas.cache_peak}
	var f=FileAccess.open(("res://../checks/game/v35/atlas_test.json" if "L" in OS.get_cmdline_user_args() else "res://../checks/game/v34/atlas_test.json" if "K" in OS.get_cmdline_user_args() else "res://../checks/game/v33/atlas_test.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(stats,"\t"));f.close()
	print("ATLAS ",stats)
	scene.queue_free()
	atlas=null
	await process_frame
	quit(0 if failures.is_empty() else 1)
