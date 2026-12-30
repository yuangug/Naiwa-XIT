extends RefCounted
# 3 m visibility grid baked from the walkable campus. Edges join real surfaces only.
const SX=-615
const SZ=-408
const WIDTH=460
const DIRS=[1,460,461,459]
const REGIONS=[
	["一号场 · 厚德",Vector2(-222,99)],
	["主图书馆 · 卓尔园",Vector2(-94,35)],
	["一号门 · 孔子广场",Vector2(44,68)],
	["弘本 · 正心",Vector2(140,-18)],
	["友达 · 学生街",Vector2(-373,92)],
	["二号场 · 东区",Vector2(392,-227)]]
const COUNT=12
const RADII=[247.,174.,132.,106.,86.,70.,60.,52.]
var radii=[]
const PAUSES=[34.,25.,24.,21.,19.,18.,15.]
const TIMES=[28.,24.,23.,20.,18.,17.,14.]
var raw=PackedByteArray()
var nodes=PackedInt32Array()
var route=AStar3D.new()
var zone=0
var centers=[]
var drops=[]
var loot=[]
var parking=[]
var rng=RandomNumberGenerator.new()
var phase=0
var left=0.
var shrinking=false
var center=Vector2.ZERO
var radius=247.
var path_ready=false
func grid(p):
	return roundi((p.x-SX)/3.)+roundi((p.z-SZ)/3.)*WIDTH
func surface(i):
	return raw.decode_u16(i*4) if i>=0 and i*4+3<raw.size() else 0
func point(i):
	return Vector3(SX+(i%WIDTH)*3,float(surface(i))*.01-29.97,SZ+floori(float(i)/WIDTH)*3)
func flat(p):return Vector2(p.x,p.z)
func block(p):return flat(p).distance_to(center)
func nearest(p,limit=21):
	var base=grid(p)
	var best=-1
	var length=INF
	for r in range(0,limit):
		for z in range(-r,r+1):
			for x in range(-r,r+1):
				if absi(x)!=r and absi(z)!=r:continue
				var n=base+x+z*WIDTH
				if surface(n)==0:continue
				var cost=point(n).distance_squared_to(p)
				if cost<length:
					best=n;length=cost
		if best>=0 and (r>1 or length<4.):break
	return best
func walk_to(a,b):
	var first=nearest(a,5)
	var end=nearest(b)
	if first<0 or end<0 or not path_ready:return PackedVector3Array()
	return route.get_point_path(first,end)
func mesh():
	if path_ready:return
	route.reserve_space(nodes.size()+2)
	for i in nodes:route.add_point(i,point(i))
	for i in nodes:
		var links=raw[i*4+3]
		for j in 4:
			if links&(1<<j):route.connect_points(i,i+DIRS[j])
	path_ready=true
func init(match_seed,zone_id,teams,host):
	rng.seed=match_seed
	raw=FileAccess.get_file_as_bytes("res://code/br_walk.dat")
	zone=clampi(zone_id,0,REGIONS.size()-1)
	var pos=REGIONS[zone][1]
	var factor=clampf(.426+teams.size()*.052,.51,1.)
	for value in RADII:radii.append(value*factor)
	radius=radii[0]
	var possible=[]
	var roads=[]
	var paved=[]
	for i in raw.size()/4:
		if raw.decode_u16(i*4)==0:continue
		nodes.append(i)
		if raw[i*4+3]!=255 or flat(point(i)).distance_squared_to(pos)>215.*215.:continue
		if raw[i*4+2]>=2:roads.append(i)
		else:
			possible.append(i)
			if raw[i*4+2]==1:paved.append(i)
	if host:mesh()
	var a=nearest(Vector3(pos.x,0.,pos.y))
	center=flat(point(a))
	centers.append(center)
	for step in range(1,RADII.size()):
		var pool=paved if paved.size()>30 and step<4 else possible
		var best=centers[-1]
		var max_step=(radii[step-1]-radii[step])*.87
		for trial in 45:
			var next=flat(point(pool[rng.randi_range(0,pool.size()-1)]))
			if next.distance_to(centers[-1])<max_step:
				best=next;break
		centers.append(best)
	# One deterministic shuffle per match. Human and AI seats use the same rules.
	var anchors={}
	var candidates=[]
	var inner=radii[0]*.81
	for i in possible:
		if block(point(i))<inner:candidates.append(i)
	var taken=[]
	var gun_deck=range(6)
	for j in range(5,0,-1):
		var k=rng.randi_range(0,j)
		var temp=gun_deck[k];gun_deck[k]=gun_deck[j];gun_deck[j]=temp
	for n in teams.size():
		var cluster=teams[n]
		if not anchors.has(cluster):
			var chosen=select_far(candidates,anchors.values(),inner,minf(90.,inner*.69))
			anchors[cluster]=chosen
		var near=anchors[cluster]
		var best=near
		var top=-INF
		for ref in candidates:
			var sp=point(ref)
			var distance=sp.distance_to(point(near))
			if distance>22. or absf(sp.y-point(near).y)>2.75:continue
			var score=minf(closest(sp,drops),12.)-distance*.24+rng.randf_range(0.,1.7)
			if score>top:top=score;best=ref
		var landing=point(best)
		drops.append(landing);taken.append(best)
		# Give every player a usable pickup with a clear sightline, even in a duel.
		var inside=(center-flat(landing)).normalized()
		var gpos=landing
		var best_angle=-INF
		for delta in [1,-1,WIDTH,-WIDTH,WIDTH+1,WIDTH-1,1-WIDTH,-WIDTH-1]:
			var nr=best+delta
			if surface(nr)==0:continue
			var there=point(nr)
			var dir=(there-landing).normalized()
			var score=flat(dir).dot(inside)-absf(there.y-landing.y)*.63
			if score>best_angle:
				best_angle=score;gpos=landing+dir*1.93
		add_loot(gpos,gun_deck[n%6])
		var q=choose_near(best,1,3)
		add_loot(point(q),rng.randi_range(6,8))
		taken.append(q)
	# Fewer cars. Use roads in the circle, spaced well apart and away from spawns.
	var vehicles=clampi(ceili(teams.size()/3.),1,4)
	var car_spots=[]
	for j in vehicles:
		var best=-1
		var top=-INF
		for ref in roads:
			var p=point(ref)
			var dist=closest(p,drops)
			if dist<12. or block(p)>radii[0]*.91:continue
			var spacing=closest(p,car_spots)
			if spacing<44.:continue
			var score=minf(spacing,100.)-absf(dist-48.)*.44+rng.randf_range(0.,32.)
			if score>top:top=score;best=ref
		if best<0:break
		var p=point(best)
		var kind=2 if j==1 else 1
		car_spots.append(p)
		parking.append({pos=p,type=kind,owner=-1,yaw=deg_to_rad(float(raw[best*4+2]-2)*10.)})
		taken.append(best)
	var extras=3+ceili(teams.size()*.5)
	for j in (extras+teams.size()+5):
		var pool=possible if j%3==0 or paved.is_empty() else paved
		var q=select_far(pool,taken,radii[0]*.87,21.)
		taken.append(q)
		add_loot(point(q),gun_deck[(j+teams.size())%6] if j<extras else rng.randi_range(6,8))
	update_ring(0.)
func add_loot(p,kind):
	loot.append({pos=p,kind=kind,taken=false})
func closest(p,places):
	var dist=1.e7
	for v in places:dist=minf(dist,p.distance_squared_to(v))
	return sqrt(dist)
func choose_near(base,minimum,maximum):
	for j in 26:
		var x=rng.randi_range(-maximum,maximum)
		var z=rng.randi_range(-maximum,maximum)
		var next=base+x+z*WIDTH
		if abs(x)+abs(z)<minimum or surface(next)==0:continue
		if absf(point(next).y-point(base).y)<1.7:return next
	return base
func select_far(pool,occupied,bound,min_gap):
	var result=pool[0]
	var top=-INF
	for k in 112:
		var n=pool[rng.randi_range(0,pool.size()-1)]
		var p=point(n)
		if block(p)>bound:continue
		var cost=1.e7
		for placed in occupied:cost=minf(cost,p.distance_squared_to(point(placed)))
		if cost>top:
			result=n;top=cost
		if top>min_gap*min_gap:break
	return result
func update_ring(time):
	var remaining=maxf(0.,time)
	for k in TIMES.size():
		phase=k
		var t=clampf((remaining-PAUSES[k])/TIMES[k],0.,1.)
		shrinking=remaining>=PAUSES[k]
		left=maxf(.0,PAUSES[k]+(TIMES[k] if shrinking else 0.)-remaining)
		center=centers[k].lerp(centers[k+1],t)
		radius=lerpf(radii[k],radii[k+1],t)
		remaining-=TIMES[k]+PAUSES[k]
		if remaining<0.:return
func end_circle():return false
func next_center():return centers[phase+1]
func next_radius():return radii[phase+1]
