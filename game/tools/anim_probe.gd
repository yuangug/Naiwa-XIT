extends SceneTree
func _initialize():call_deferred("run")
func run():
	for id in [0,1,2,3,4,5]:
		var r=load("res://code/fps/rig"+str(id)+".scn").instantiate()
		root.add_child(r)
		var sk=r.find_children("*","Skeleton3D",true,false)[0]
		print(id," ",[sk.get_bone_name(0),sk.get_bone_name(1)]," ",sk.global_transform.origin)
		if id==4:continue
		var anim=r.find_child("AnimationPlayer",true,false)
		for key in ["inspect","reload","reload_empty","fire_pump"]:
			if not anim.has_animation(key):continue
			anim.play(key)
			var details=[]
			for time in [0.,.16,.26,.39,.54,.7,.85,.99]:
				anim.seek(anim.current_animation_length*time,true)
				anim.advance(.0)
				var t=sk.get_bone_global_pose(sk.find_bone("socket_grip"))
				var hand=sk.get_bone_global_pose(sk.find_bone("socket_support")).origin
				var mid=sk.get_bone_global_pose(sk.find_bone("magazine")).origin if sk.find_bone("magazine")>=0 else hand
				if id==0 and key=="inspect":details.append([t.origin.snapped(Vector3.ONE*.01),t.basis.get_euler().snapped(Vector3.ONE*.01)])
				else:details.append((mid-t.origin).snapped(Vector3.ONE*.01))
			print(key," ",details)
		r.free()
	quit()
