extends RefCounted
# Each track is positioned in the same local frame as the Blender model. All distances are metres.
const TAKE=[
	["ss_gate",116,0,[-8.16,-.072,.16],[-10.44,.184,-1.12],"学生街","从友恭书院东口进入"],
	["ss_lane",93,0,[-6.14,-.104,-.066],[-2.044,4.458,.314],"学生街","师生路林荫步道"],
	["ss_row",114,0,[5.37,.56,.045],[-1.51,2.2,-.17],"学生街","师生路沿街店面"],
	["ss_walk",90,0,[6.7,.17,.04],[-.85,.18,0.],"学生街","骑楼与棕榈树列"],
	["ss_seat",74,0,[1.115,-1.071,.044],[.421,-.763,.02],"学生街","树下的黄色桌椅"],
	["ss_door",75,0,[1.046,.905,.03],[-.713,-.03,.54],"学生街","书院门厅"],
	["ss_market",81,0,[.03,2.78,.082],[.98,1.6,.08],"学生街","街边便利店"],
	["ss_shop",72,0,[.75,1.63,.067],[-.64,-.445,.01],"学生街","饮品铺"],
	["a_south",88,0,[.22,3.1,.786],[.31,1.53,.81],"颐膳堂","A 餐厅南入口"],
	["a_one",112,0,[-.371,4.2,.071],[-6.931,-1.11,.015],"颐膳堂","一楼蓝椅与售餐窗"],
	["a_escalator",76,0,[.12,4.63,.611],[.028,5.1,1.51],"颐膳堂","通往二楼的扶梯"],
	["a_two",83,0,[-.264,5.12,.022],[-6.52,1.25,-.088],"颐膳堂","二楼就餐区"],
	["a_buffet",83,0,[.24,4.87,.056],[5.41,-3.51,.16],"颐膳堂","三楼自助餐区"],
	["ab_bridge",110,0,[9.42,.456,.037],[2.66,.381,.028],"餐厅天桥","从 A 餐厅走向 B 餐厅"],
	["b_three",81,0,[.172,3.26,.054],[3.89,-6.83,.11],"丰膳堂","B 餐厅三楼"],
	["b_kfc",81,0,[4.642,-1.236,.032],[.045,-2.224,.226],"丰膳堂","临街台阶与西侧入口"],
	["b_two",78,0,[.356,-4.12,.083],[4.64,-.487,.09],"丰膳堂","二楼蓝墙卡座"],
	["b_one",92,0,[1.18,4.71,.027],[6.1,-6.45,.097],"丰膳堂","一楼方框灯与餐台"],
	["yd_side",136,0,[-12.51,18.181,-12.48],[-3.24,-4.01,-3.31],"友达书院","从停车场一侧看书院"],
	["yd_approach",108,0,[-3.45,6.82,.024],[.096,.099,-.534],"友达书院","南门与两侧宣传栏"],
	["yd_lobby",80,0,[.13,4.43,.06],[.417,3.02,.08],"友达书院","门厅与门禁"],
	["yd_light",74,0,[-.032,-.268,1.36],[1.131,-.168,2.521],"友达书院","内天井与连廊"],
	["yd_room",85,0,[.015,-3.42,.056],[-1.187,.01,-.063],"友达书院","二楼寝室示意"],
	["hd_gate",90,0,[-1.465,5.19,.041],[.366,4.694,.156],"厚德大厦","从外廊进入教学楼"],
	["hd_step",70,0,[-.65,2.224,.076],[.289,2.639,.853],"厚德大厦","折返楼梯"],
	["hd_light",95,0,[-1.01,-.371,2.56],[5.762,.83,5.771],"厚德大厦","抬头看采光天井"],
	["hd_hall",79,0,[6.92,-.005,.045],[2.28,3.57,.127],"厚德大厦","连通教室的楼层走廊"],
	["hd_blue",92,0,[.039,2.48,.096],[-1.224,-4.51,.17],"厚德大厦","蓝色座椅教室"],
	["hd_green",110,0,[-4.17,.007,.068],[.033,-.098,.38],"厚德大厦","绿色座椅教室"],
	["ab_bridge",100,3,[7.18,.438,.073],[1.541,1.39,.038],"天桥夜景","校内漫游"]
]
func add_local(v,ang):
	return Vector3(v[0],v[2],-v[1]).rotated(Vector3.UP,deg_to_rad(ang))
func render(q,check):
	var g=q.g;var school=q.school;var cam=q.cam;var qa=q.qa
	g.present("pause");g.ui.visible=false;q.hero.rig.visible=false
	var refs={}
	for s in q.survey.spots:refs[s.key]=s
	var frame=0;var seq=0;var prev=-1
	var dir=qa.directory
	var index=[]
	g.get_viewport().scaling_3d_scale=1.0
	for part in TAKE:
		var s=refs[part[0]]
		var angle=35.7 if s.key.begins_with("yd_") or s.key.begins_with("ss_") else 34.7
		var src=school.v(s.eye);var target=school.v(s.at)
		var d=add_local(part[3],angle);var sweep=add_local(part[4],angle)
		var count=3 if check else part[1]
		if prev!=part[2]:
			prev=part[2]
			school.set_light(prev)
		index.append([part[0],frame,count,part[5],part[6]])
		print("SHOT ",seq," ",part[0]," ",frame)
		for i in count:
			var u=(i+.5)/count
			u=lerpf(u,smoothstep(0.,1.,u),.34)
			cam.position=src+d*u
			cam.look_at(target+sweep*u,Vector3.UP)
			cam.fov=s.fov-4.5-u*.92
			school.recenter(cam.position);g.tour.illuminate(cam.position,true)
			await qa.wait_draw(8 if i==0 else 1)
			await RenderingServer.frame_post_draw
			var im=g.get_viewport().get_texture().get_image()
			if im.save_jpg(dir+"/%05d.jpg"%frame,.961)!=OK:
				q.verify("write_frame",false,frame)
				return
			frame+=1
		seq+=1
	var f=FileAccess.open(dir+"/sequence.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(index));f.close()
	q.verify("full_sequence",index.size()==TAKE.size(),frame)
