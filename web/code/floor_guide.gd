extends RefCounted
# Static plans are generated from the triangles of each floor. Use them in intact, on-foot mode only.
var records=[]
var buffers=PackedByteArray()
var enabled=true
var last_id=""
var last_level=-1
func setup(world):
	records=world.json("floorplans")
	buffers=FileAccess.get_file_as_bytes("res://campus/floorplans.dat")
func select(at):
	if at.x>32. or at.x< -450. or abs(at.z)>203. or at.y>24.:return []
	var p=Vector2(at.x,-at.z)
	for q in records:
		if at.y<q.levels[0].height-.236 or at.y>=q.roof:continue
		var l=(p-Vector2(q.xy[0],q.xy[1])).rotated(-q.angle)
		if l.x<=q.x0+.082 or l.x>q.x1-.082 or l.y<q.y0+.082 or l.y>q.y1-.082:continue
		if q.key=="FOOD_A" and l.x>15.05 and at.y>8.97 and at.y<10.951 and l.y>14.3:continue
		var layer=0
		for j in range(1,q.levels.size()):
			if at.y>=lerpf(q.levels[j-1].height,q.levels[j].height,.552):layer=j
		return [q,layer,l]
	return []
func get_image(t):
	if not t.has("image"):
		var stream=buffers.slice(int(t.offset),int(t.offset+t.size))
		var pixels=stream.decompress(int(t.w*t.h)*3,FileAccess.COMPRESSION_DEFLATE)
		var im=Image.create_from_data(int(t.w),int(t.h),false,Image.FORMAT_RGB8,pixels)
		im.generate_mipmaps()
		t.image=ImageTexture.create_from_image(im)
	return t.image
func display(ui,hero,camera):
	last_id=""
	last_level=-1
	if not enabled:return false
	var s=select(hero.position)
	if s.is_empty():return false
	var q=s[0];var idx=s[1];var l=s[2]
	var t=q.levels[idx]
	last_id=q.key;last_level=idx
	var center=Vector2(156,740);var r=104.
	var area=16.4 if q.key=="DORM_RONG" else 20.4
	var points=PackedVector2Array();var coords=PackedVector2Array()
	var base=Vector2(l.x-q.x0,q.y1-l.y)*q.scale+Vector2(2,2)
	var sheet=Vector2(t.w,t.h)
	for j in 72:
		var v=Vector2.from_angle(j*TAU/72.)
		points.append(center+v*r)
		coords.append((base+v.rotated(q.angle)*q.scale*area)/sheet)
	ui.circle(center.x,center.y,r+9.,ui.GHOST)
	ui.draw_polygon(points,PackedColorArray([Color.WHITE]),coords,get_image(t))
	ui.arc(center.x,center.y,r+2,ui.MINT,2.1)
	var nearest=Vector2.INF
	for j in t.markers.size():
		var m=t.markers[j]
		var diff=(Vector2(m[0],m[1])-l).rotated(q.angle)*Vector2(1,-1)
		if diff.length()<nearest.length():nearest=diff
		var pt=center+diff*r/area
		if diff.length()>area-1.94 or diff.length()<3.4:continue
		var bridge=(q.key=="FOOD_B" and idx==2 and j==1) or (q.key=="FOOD_A" and j==2)
		mark(ui,pt,bridge)
	if nearest.length()>area-1.94 and nearest.is_finite():
		mark(ui,center+nearest.normalized()*89.,false)
	ui.circle(center.x,center.y-r-1,15,ui.DARK)
	ui.text_at("N",center.x,center.y-r-1,16,ui.IV,2,1)
	var yaw=camera.yaw
	var ring=PackedVector2Array([center])
	for i in 10:ring.append(center+Vector2(sin(yaw-.459+.918*i/9),-cos(yaw-.459+.918*i/9))*45.)
	ui.draw_colored_polygon(ring,Color(.112,.513,.447,.369))
	ui.pointer(center,hero.heading,18.6,ui.DARK)
	ui.pointer(center,hero.heading,15.4,Color.WHITE)
	ui.pointer(center,hero.heading,12.6,ui.WINE)
	ui.box(41,598,228,37,ui.GHOST,14)
	ui.text_at("K",60,616,16,ui.MINT,2,1)
	ui.text_at("楼层图",81,616,15,ui.IV,1)
	ui.text_at("5F" if q.key=="CONN_AXIS" else str(idx+1)+"F",151,616,18,ui.GOLD,2,1)
	steps(ui,Vector2(198,616),ui.MINT)
	ui.text_at("楼梯",217,616,15,ui.IV,0)
	ui.key("M",234,829,41,ui.IV,ui.DARK)
	return true
func steps(ui,p,c):
	var path=PackedVector2Array([p+Vector2(-7,5),p+Vector2(-3,5),p+Vector2(-3,1),p+Vector2(1,1),p+Vector2(1,-3),p+Vector2(5,-3),p+Vector2(5,-7),p+Vector2(8,-7)])
	ui.draw_polyline(path,c,2.29,true)
func mark(ui,p,bridge):
	ui.circle(p.x,p.y,12,ui.DARK)
	if bridge:ui.text_at("桥",p.x,p.y-.3,14,ui.GOLD,1,1)
	else:steps(ui,p,ui.MINT)
