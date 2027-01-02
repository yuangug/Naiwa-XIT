extends RefCounted
# Apply after the walk and hand poses, in the skinned character's own coordinates.
static func grip(body,weapon,sign,side):
	var rig=body.skel
	var hand=body.bones["hand"+side]
	var lower=body.bones["lowerarm"+side]
	var upper=body.bones["upperarm"+side]
	var clavicle=body.bones["clavicle"+side]
	# Transform the source palm frame into the local wrist target. Keep the elbows naturally bent.
	var span=Vector3(.57*sign,-.818,.076).normalized()
	var lateral=Vector3(.818*sign,.57,.0).normalized()
	var tangent=lateral.cross(span)*(-sign)
	var fingers=(lateral*cos(.459)-tangent*sin(.459)).normalized()
	var dorsal=fingers.cross(span)*(-sign)
	var path=Vector3(-.87,.15,.47).normalized() if sign>0 else Vector3(.09,.22,1.).normalized()
	var up=Vector3.DOWN if sign>0 else Vector3.LEFT
	var around=path.cross(up).normalized()*(-sign)
	var grip_rot=Basis(around,path,around.cross(path)*(-sign))*Basis(fingers,span,dorsal).inverse()
	var palm=Vector3(-.122,1.357,.243)
	var yaw=Basis(Vector3.UP,PI)
	if weapon:
		palm=weapon.position
		yaw=weapon.basis*yaw
	if sign>0: palm+=yaw*Vector3(.0,.048,.191)
	else:palm+=yaw*Vector3(-.021,-.007,.005)
	var target=palm-yaw*path*.049-Vector3.UP*body.skel.position.y
	var shoulder_rotation=Quaternion(Vector3.UP,-.66 if sign>0 else -.043)
	rig.set_bone_pose_rotation(clavicle,shoulder_rotation)
	var upper_base=rig.get_bone_global_pose(upper)
	var shoulder=upper_base.origin
	var vector=target-shoulder
	var a=rig.get_bone_rest(lower).origin.length()
	var b=rig.get_bone_rest(hand).origin.length()
	var dst=clampf(vector.length(),absf(a-b)+.01,a+b-.006)
	var projected=(a*a+dst*dst-b*b)/(2.*dst)
	var bend=sqrt(maxf(.00001,a*a-projected*projected))
	var axis=vector.normalized()
	var bias=Vector3(sign*.4,-1.,-.12)
	var elbow=axis*projected+(bias-axis*bias.dot(axis)).normalized()*bend
	var arm=Quaternion(body.vectors["lowerarm"+side],elbow.normalized())
	var fore=Quaternion(arm*body.vectors["hand"+side],(vector-elbow).normalized())*arm
	var parent=rig.get_bone_global_pose(clavicle).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(upper,parent.inverse()*arm)
	rig.set_bone_pose_rotation(lower,arm.inverse()*fore)
	rig.set_bone_pose_rotation(hand,fore.inverse()*(yaw*grip_rot).orthonormalized().get_rotation_quaternion())
	rig.set_bone_pose_rotation(body.bones["knuckle"+side],Quaternion(fingers,sign*1.09))
	rig.set_bone_pose_rotation(body.bones["tips"+side],Quaternion(fingers,sign*.98))
static func pose(body,time,armed):
	if body.kind!="dragon":return
	var skel=body.skel
	var weapon=null
	if armed:
		for child in body.get_children():
			if child!=skel and child is Node3D and not child.is_queued_for_deletion():weapon=child
		if weapon:weapon.position.z-=.101
	var walking=clampf(float(body.speed)*.21,0.,1.)
	var front=.0;var rear=.0
	for d in [-1.,1.]:
		var k="_l" if d>0. else "_r"
		if armed and weapon:grip(body,weapon,d,k)
		else:
			skel.set_bone_pose_rotation(body.bones["knuckle"+k],Quaternion.IDENTITY)
			skel.set_bone_pose_rotation(body.bones["tips"+k],Quaternion.IDENTITY)
		var angle=skel.get_bone_pose_rotation(body.bones["thigh"+k]).get_euler().x
		var ankle=skel.get_bone_global_pose(body.bones["foot"+k]).origin
		front=minf(front,angle)
		rear=maxf(rear,maxf(angle,-ankle.z))
		var node=body.bones["sleeve"+k]
		var parent=skel.get_bone_global_pose(skel.get_bone_parent(node)).basis.get_rotation_quaternion()
		var natural=Quaternion.from_euler(Vector3(.043+walking*.10+.016*sin(time*2.+d),.065*d,.03*d))
		if armed:natural=Quaternion.from_euler(Vector3(-.056,.042*d,.058*d))
		skel.set_bone_pose_rotation(node,parent.inverse()*natural)
		body.rotate_bone("wing"+k,1.1*sin(time*1.72),d*(1.28+sin(time*2.08)*2.21),.88*d*sin(time*1.35))
	body.rotate_bone("gown_f",rad_to_deg(front)*.83,0.,.0)
	body.rotate_bone("gown_b",rad_to_deg(rear)*.88,0.,.0)
	body.rotate_bone("tail",1.47*sin(time*1.34),4.04*sin(time*.91),.61*sin(time*1.2))
