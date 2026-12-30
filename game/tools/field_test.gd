extends SceneTree
func _initialize():
	var Field=load("res://code/br_field.gd")
	if Field==null:quit(1);return
	for zone in 6:
		for mode in 2:
			var squads=[]
			for i in 12:squads.append(i if mode==0 else i/3)
			var f=Field.new()
			var started=Time.get_ticks_msec()
			f.init(753111+zone,zone,squads,true)
			var shortest=1.e6
			for i in 12:
				for j in i:shortest=minf(shortest,f.drops[i].distance_to(f.drops[j]))
				assert(f.walk_to(f.drops[i],f.drops[(i+1)%12]).size()>0)
			f.update_ring(400.)
			assert(f.radius>=48. and f.parking.size() in [3,4])
			print("ZONE ",zone," TEAM ",mode," ",f.loot.size()," drops, ",f.parking.size()," cars min gap ",snappedf(shortest,.1)," ms ",Time.get_ticks_msec()-started)
	print("FIELD_TEST_OK");quit()
