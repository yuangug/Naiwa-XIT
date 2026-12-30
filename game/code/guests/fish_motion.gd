extends RefCounted
# Apply after the walk and hand poses, in the skinned character's own coordinates.
static func grip(body,weapon,sign,side):
	var rig=body.skel
	var hand=body.bones["hand"+side]
	var lower=body.bones["lowerarm"+side]
	var upper=body.bones["upperarm"+side]
	var clavicle=body.bones["clavicle"+side]
	# Transform the source palm frame into the local wrist target. Keep the elbows naturally bent.
	var span=Vector3(.545*sign,-.833,-.136).normalized()
	var lateral=Vector3(.833*sign,.545,.0).normalized()
	var tangent=lateral.cross(span)*(-sign)
	var fingers=(lateral*cos(1.55)-tangent*sin(1.55)).normalized()
	var dorsal=fingers.cross(span)*(-sign)
	var path=Vector3(-.87,.15,.47).normalized() if sign>0 else Vector3(.09,.22,1.).normalized()
	var up=Vector3.DOWN if sign>0 else Vector3.LEFT
	var around=path.cross(up).normalized()*(-sign)
	var grip_rot=Basis(around,path,around.cross(path)*(-sign))*Basis(fingers,span,dorsal).inverse()
	var palm=Vector3(-.122,1.28,.208)
	var yaw=Basis(Vector3.UP,PI)
	if weapon:
		palm=weapon.position
		yaw=weapon.basis*yaw
	if sign>0: palm+=yaw*Vector3(.0,.053,.171)
	else:palm+=yaw*Vector3(-.021,-.007,.005)
	var target=palm-yaw*path*.049-Vector3.UP*body.skel.position.y
	var shoulder_rotation=Quaternion(Vector3.UP,-.62 if sign>0 else -.037)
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
	if body.kind!="fish":return
	var skel=body.skel
	var weapon=null
	if armed:
		for child in body.get_children():
			if child!=skel and child is Node3D and not child.is_queued_for_deletion():weapon=child
		if weapon:
			weapon.position.z-=.125
			weapon.position.y-=.046
	var run=clampf(float(body.speed)*.21,0.,1.)
	var front=.0
	var rear=.0
	for d in [-1.,1.]:
		var k="_l" if d>0. else "_r"
		if weapon:grip(body,weapon,d,k)
		else:
			skel.set_bone_pose_rotation(body.bones["knuckle"+k],Quaternion.IDENTITY)
			skel.set_bone_pose_rotation(body.bones["tips"+k],Quaternion.IDENTITY)
		var angle=skel.get_bone_pose_rotation(body.bones["thigh"+k]).get_euler().x
		var ankle=skel.get_bone_global_pose(body.bones["foot"+k]).origin
		front=minf(front,angle)
		rear=maxf(rear,maxf(angle,-ankle.z))
	body.rotate_bone("skirt_f",rad_to_deg(front)*.58,0.,.0)
	body.rotate_bone("skirt_b",rad_to_deg(rear)*.68,0.,.0)
	for i in 5:
		var phase=time*(2.3+run*2.)-.54*i
		body.rotate_bone("tail_"+str(i),sin(phase)*2.75+run*(3.74 if i==0 else 1.3),sin(phase*.6)*2.6,cos(phase*.72)*(1.45+run*1.25))
	for i in 7:
		var t=time*1.36+i*.32
		body.rotate_bone("hair_B"+str(i)+"_1",run*6.3+sin(t)*1.2,0.,sin(t*.88)*2.31)
		body.rotate_bone("hair_B"+str(i)+"_3",run*4.6+sin(t-.71)*1.6,.0,sin(t*.87-.68)*1.8)
