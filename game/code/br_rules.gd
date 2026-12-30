extends RefCounted
# One authoritative ruleset for single player and room hosts. Remote players
# only send poses and numbered input events. They never choose a hit or damage.
const Map=preload("res://code/br_field.gd")
const A=preload("res://code/br_arsenal.gd")
const Formats=preload("res://code/br_modes.gd")
var N=Map.COUNT
var mode=0
var scores=[]
var order=[]
var personal=[]
var ties=0
var time_left=Formats.SECONDS
const STORM=[1.35,2.75,4.,6.,9.,14.,23.]
const HEAL=2.6
const START=3.4
const WALLS=1|2|4|1024
const TAGS=["青禾","夏至","云朵","听雨","山海","日落","九月","星野","小满","冬青","北河","十七"]
const FIRE=0
const PICK=1
const EQUIP=2
const FILL=3
const USE=4
const ENTER=5
const EXIT=6
const CYCLE=7
var field
var world
var seats=[]
var roster=[]
var online=false
var host=false
var local=0
var teams=false
var count=0
var elapsed=-START
var finished=false
var winner=-1
var alive=Map.COUNT
var squads=Map.COUNT
var rng=RandomNumberGenerator.new()
var ticker=0
var event_id=0
var events=[]
var outbox=[]
var pending=[]
var marks=[]
var revision=0
var spawn_seed=0
var seq=0
var last_revision=-1
var round_age=0.
var packet_time=.0
var journal=[]
var bots=true
var parked={}
var changes={}
var elapsed_draw=0.
func init(level,match_seed,zone,team,num_players,slot,authority,network,format_id=-1,people=[]):
	world=level
	host=authority
	local=slot
	online=network
	count=num_players
	mode=clampi(format_id,0,8) if format_id>=0 else int(team)
	N=Formats.LIMIT[mode];alive=N
	teams=Formats.SIZE[mode]>1
	spawn_seed=match_seed
	rng.seed=match_seed+101
	field=Map.new()
	var line=Formats.build(mode,people)
	assert(line.size()==N and num_players<=N)
	for i in N:roster.append(int(line[i][0])/Formats.SIZE[mode] if teams else i)
	field.init(match_seed,zone,roster,host)
	for i in N:
		var p=field.drops[i]
		var first=field.loot[i*2]
		first.pos=settle(first.pos)
		var facing=MapFlat(first.pos)-MapFlat(p)
		seats.append({
			id=i,team=roster[i],seat=int(line[i][0]),skin=(int(line[i][1]) if line[i][1]>=0 else posmod(spawn_seed+i,9)),bot=i>=count,pos=p,yaw=atan2(facing.x,-facing.y),pitch=-.15,speed=0.,
			hp=100.,shield=0.,med=0,weapons=[-1,-1],clips=[0,0],ammo=[0,0],slot=0,
			heal=0.,reload=0.,cool=0.,last_hit=-99.,last_shot=-99.,car=-1,
			kills=0,damage=0.,rank=1,deaths=0,respawn=.0,guard=.0,by=-1,target=-1,ads=false,steps=0.,
			rethink=1.+rng.randf(),refresh=0.,path=PackedVector3Array(),index=0,burst=0,
			swap=0.,heard=-1,angle=0.,lock=0.,delay=.0,ram=.0,ack=0,received=.0,
			travel=2.3,shield_time=0.,turns=0,seen=0.,hurt=.0,home=field.grid(p),
			shots=0,found=-1,move=Vector3.ZERO,stale=0.,grace=.0
		})
	squads=N/Formats.SIZE[mode]
	refresh_scores()
func settle(point,distance=1.09):
	if not world:return point
	var hit=world.cast(point+Vector3.UP*distance,point-Vector3.UP*distance,1)
	if not hit or hit.normal.y<.54:return point
	return hit.position+Vector3.UP*.035
func MapFlat(pos):return Vector2(pos.x,pos.z)
func self_state():return seats[local]
func label(id):
	if id<0 or id>=N:return "信号区"
	if id==local:return "你"
	return TAGS[id] if seats[id].bot else "玩家 %02d"%(id+1)
func gun(s):return s.weapons[s.slot]
func direction(yaw,pitch):
	return Vector3(sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))
func eye(s):
	var h=1.57
	if s.car>=0:h=1.26 if field.parking[s.car].type==1 else 2.27
	return s.pos+Vector3.UP*h
func barrel(s):return eye(s)+direction(s.yaw,s.pitch)*.51+Vector3.DOWN*.16
func ray(start,end):
	if not world:return {}
	return world.cast(start,end,WALLS)
func clear(a,b):return ray(a,b).is_empty()
func near(s):
	if s.car>=0:return [EXIT,s.car,.0]
	var pick=[]
	var score=INF
	var gaze=direction(s.yaw,s.pitch)
	for j in field.loot.size():
		var item=field.loot[j]
		if item.taken:continue
		var dp=item.pos-s.pos
		var cost=dp.length_squared()
		if cost>8.15 or absf(dp.y)>1.78:continue
		var q=cost-.83*gaze.dot(dp.normalized())
		if gun(s)<0 and item.kind<6:q-=9.
		if q>=score:continue
		if not clear(s.pos+Vector3.UP*1.17,item.pos+Vector3.UP*.45):continue
		pick=[PICK,j,sqrt(cost)];score=q
	for j in field.parking.size():
		var v=field.parking[j]
		if v.owner!=-1:continue
		var delta=v.pos-s.pos
		var r=delta.length()
		if r>4.1 or absf(delta.y)>2.1:continue
		var cost=(r-1.35)*(r-1.35)-gaze.dot(delta.normalized())+.29
		if cost<score and clear(eye(s),v.pos+Vector3.UP):
			pick=[ENTER,j,r];score=cost
	return pick
func take(s,index):
	if s.car>=0 or index<0 or index>=field.loot.size():return false
	var item=field.loot[index]
	if item.taken or s.pos.distance_to(item.pos)>3.43:return false
	if not clear(s.pos+Vector3.UP*1.17,item.pos+Vector3.UP*.45):return false
	var id=item.kind
	if id<6:
		var k=s.weapons.find(id)
		if k!=-1:
			if s.ammo[k]>=A.MAG[id]*7:return false
			s.ammo[k]=mini(A.MAG[id]*7,s.ammo[k]+A.MAG[id]*2)
		else:
			var next=s.weapons.find(-1)
			if next==-1:
				next=s.slot
				item.kind=s.weapons[next]
				changes[index]=item.kind
			s.weapons[next]=id;s.slot=next
			s.clips[next]=A.MAG[id];s.ammo[next]=A.MAG[id]*3
			s.swap=.283;s.reload=.0;s.heal=.0
	elif id==6:
		if gun(s)<0:return false
		var added=false
		for k in 2:
			var w=s.weapons[k]
			if w<0 or s.ammo[k]>=A.MAG[w]*7:continue
			s.ammo[k]=mini(A.MAG[w]*7,s.ammo[k]+A.MAG[w]*2);added=true
		if not added:return false
	elif id==7:
		if s.shield>=65.:return false
		s.shield=65.
	elif id==8:
		if s.med>=4:return false
		s.med+=1
	item.taken=item.kind==id
	changes[index]=-1 if item.taken else item.kind
	s.found=id
	emit(1,s.id,id)
	return true
func select(s,k):
	if s.car>=0 or k not in [0,1] or k==s.slot or s.weapons[k]<0:return false
	s.slot=k;s.reload=0.;s.heal=.0;s.swap=.32
	emit(2,s.id,gun(s))
	return true
func reload_gun(s):
	var id=gun(s)
	if s.car>=0 or id<0 or s.reload>0. or s.heal>0. or s.clips[s.slot]>=A.MAG[id] or s.ammo[s.slot]<=0:return false
	s.reload=A.RELOAD[id]
	emit(3,s.id,id)
	return true
func heal(s):
	if s.car>=0 or s.med<=0 or s.hp>=99.95 or s.heal>0.:return false
	s.heal=HEAL;s.reload=0.
	emit(4,s.id)
	return true
func drive(s,j):
	if j<0 or j>=field.parking.size() or s.car>=0:return false
	var v=field.parking[j]
	if v.owner>=0 or s.pos.distance_to(v.pos)>4.55 or not clear(eye(s),v.pos+Vector3.UP):return false
	v.owner=s.id;s.car=j;s.pos=v.pos;s.yaw=v.yaw;s.pitch=-.065
	s.speed=0.;s.reload=0.;s.heal=.0;s.ads=false;s.grace=.29
	parked[j]=true
	emit(5,s.id,j)
	return true
func exit_at(s):
	if s.car<0:return null
	var v=field.parking[s.car]
	var right=Vector3(cos(v.yaw),0.,sin(v.yaw))
	for offset in [-right,right,direction(v.yaw,0.)*-1.45,direction(v.yaw,0.)*1.65]:
		var q=v.pos+offset*(1.96 if v.type==1 else 2.43)
		if not world:return q
		if not clear(v.pos+Vector3.UP,q+Vector3.UP):continue
		var ground=world.cast(q+Vector3.UP*1.35,q-Vector3.UP*2.2,1)
		if not ground or ground.normal.y<.56:continue
		var place=ground.position+Vector3.UP*.07
		if clear(place,place+Vector3.UP*1.7) and clear(place+Vector3.UP*.55-right*.38,place+Vector3.UP*.55+right*.38):
			return place
	return null
func exit_car(s,force=false):
	if s.car<0:return false
	var q=exit_at(s)
	if q==null and not force:return false
	var id=s.car
	var v=field.parking[id]
	v.owner=-1;s.car=-1;s.speed=0.;s.grace=.35
	if q!=null:s.pos=q
	parked[id]=true
	if not force:emit(6,s.id,id)
	return true
func emit(kind,who=-1,what=-1,info=0,more=[]):
	event_id+=1
	var row=[event_id,kind,who,what,info]+more
	events.append(row)
	if events.size()>144:events.pop_front()
	if online and host:
		outbox.append(row)
		if outbox.size()>34:outbox.pop_front()
func refresh_scores():
	scores.resize(squads);scores.fill(0)
	for s in seats:scores[s.team]+=s.kills
	order=range(squads)
	order.sort_custom(func(a,b):return scores[a]>scores[b] or (scores[a]==scores[b] and a<b))
	personal=range(N)
	personal.sort_custom(func(a,b):return seats[a].kills>seats[b].kills or (seats[a].kills==seats[b].kills and a<b))
	ties=0
	for j in scores:
		if j==scores[order[0]]:ties+=1
	for s in seats:
		s.rank=1
		for points in scores:
			if points>scores[s.team]:s.rank+=1
func retire(s,by):
	if finished or not host or s.respawn>0.:return
	s.by=by;s.hp=.0;s.heal=.0;s.reload=.0;s.speed=.0;s.guard=.0;s.ads=false
	s.deaths+=1;s.respawn=Formats.REBIRTH
	if s.car>=0:exit_car(s,true)
	alive-=1
	if by>=0 and by<N and seats[by].team!=s.team:seats[by].kills+=1
	refresh_scores()
	emit(9,by,s.id,s.deaths)
func respawn_point(s):
	# Candidate points come from the same walkable graph as the bots. Avoid visible enemies and parked vehicles.
	var limit=field.radius*.82
	var best=field.center
	var highest=-INF
	var result=null
	var heading=float(s.team)*TAU/float(squads)+field.phase*.53
	for k in 48:
		var angle=heading+rng.randf_range(-.78,.78) if k<30 else rng.randf()*TAU
		var point=field.center+Vector2.from_angle(angle)*rng.randf_range(limit*.47,limit)
		var index=field.nearest(Vector3(point.x,.0,point.y),7)
		if index<0 or field.surface(index)==0 or field.raw[index*4+3]!=255:continue
		var p=field.point(index)
		if field.block(p)>field.radius-2.:continue
		var score=0.
		var nearest=63.
		var ally=72.
		var danger=null
		for other in seats:
			if other.id==s.id or other.hp<=0.:continue
			var gap=p.distance_to(other.pos)
			if gap<3.2:score-=94.
			if other.team==s.team:ally=minf(gap,ally)
			elif gap<nearest:nearest=gap;danger=other
		for v in field.parking:
			if v.pos.distance_squared_to(p)<15.:score-=80.
		score+=minf(46.,nearest)*1.3-minf(48.,ally)*.23
		if nearest<12.:score-=51.
		if danger!=null and clear(eye(danger),p+Vector3.UP*1.33):score-=18.
		if field.next_center().distance_to(MapFlat(p))<field.next_radius():score+=9.
		if score>highest:
			highest=score;result=p
	if result==null:
		var fallback=field.nearest(Vector3(best.x,.0,best.y))
		result=field.point(fallback) if fallback>=0 else field.drops[s.id]
	return result
func revive(s):
	s.pos=respawn_point(s);s.hp=100.;s.shield=.0;s.guard=Formats.GUARD
	s.respawn=.0;s.speed=.0;s.cool=.0;s.ram=.0;s.ads=false;s.stale=.0
	s.target=-1;s.heard=-1;s.last_hit=-99.;s.last_shot=-99.;s.burst=0;s.delay=.0
	s.hurt=.0;s.rethink=.24;s.index=0;s.path=PackedVector3Array();s.travel=2.3
	var face=field.center-MapFlat(s.pos)
	s.yaw=atan2(face.x,-face.y);s.pitch=-.09
	if gun(s)<0:
		s.weapons[s.slot]=field.loot[s.id*2].kind
	for slot in 2:
		var id=s.weapons[slot]
		if id<0:continue
		s.clips[slot]=A.MAG[id]
		s.ammo[slot]=maxi(s.ammo[slot],A.MAG[id]*2)
	alive+=1
	emit(14,s.id)
func finish():
	if finished:return
	finished=true;time_left=.0
	refresh_scores()
	winner=order[0]
	emit(10,winner)
func hurt(s,amount,by,critical=false):
	if not host or finished or s.hp<=0. or amount<=0.:return 0.
	if s.guard>0. or (by>=0 and seats[by].team==s.team):return 0.
	var taken=minf(s.shield,amount*.63) if by>=0 else .0
	s.shield-=taken
	var loss=minf(s.hp,amount-taken)
	s.hp-=loss
	if by>=0:
		s.hurt=.32
		seats[by].damage+=loss+taken
		s.heard=by;s.last_hit=elapsed
		if s.bot and s.target<0:s.rethink=minf(s.rethink,.14)
		emit(8,by,s.id,roundi(loss+taken),[int(critical)])
	if s.hp<=.001:retire(s,by)
	return loss+taken
func trace(s,origin,aim,distance):
	var point=origin+aim*distance
	var hit=ray(origin,point)
	var limit=distance
	if hit:
		point=hit.position;limit=point.distance_to(origin)
	var found=-1
	var head=false
	for t in seats:
		if t.id==s.id or t.hp<=0. or t.team==s.team:continue
		var height=1.57 if t.car<0 else (1.24 if field.parking[t.car].type==1 else 2.2)
		var dp=t.pos+Vector3.UP*(height*.58)-origin
		var proj=dp.dot(aim)
		if proj<-.32 or proj>limit+1.4:continue
		var gap=origin+aim*proj-t.pos
		var width=.391 if t.car<0 else 1.1
		if absf(gap.x)>width+1.05 or absf(gap.z)>width+1.05:continue
		for j in 4:
			var r=[.222,.359,.335,.299][j] if t.car<0 else [.32,.72,1.,.93][j]
			var diff=t.pos+Vector3.UP*(height*[1.02,.756,.491,.239][j])-origin
			var depth=diff.dot(aim)
			if depth<0. or depth>limit+r:continue
			var d2=diff.length_squared()-depth*depth
			if d2>r*r:continue
			var entry=maxf(0.,depth-sqrt(maxf(0.,r*r-d2)))
			if entry>=limit:continue
			found=t.id;limit=entry;head=j==0
	if found>=0:point=origin+aim*limit
	return [found,point,head,limit]
func shoot(s,ads=false):
	var id=gun(s)
	if s.car!=-1 or id<0 or s.heal>0. or s.reload>0. or s.swap>0. or s.cool>.0001:return false
	if s.clips[s.slot]<=0:
		reload_gun(s);return false
	s.guard=.0;s.clips[s.slot]-=1
	s.cool=A.COOLDOWN[id]
	s.last_shot=elapsed;s.shots+=1
	var origin=eye(s)
	var cone=A.CONE[id]*(.205 if ads and id!=3 else 1.)
	if s.bot:cone+=.009+minf(.035,1.18/maxf(3.,s.pos.distance_to(seats[s.target].pos))) if s.target>=0 else .0
	elif absf(s.speed)>4.:cone+=.011
	var shots=8 if id==3 else 1
	var total={}
	var main=null
	var aim=direction(s.yaw,s.pitch)
	var right=Vector3(cos(s.yaw),0.,sin(s.yaw))
	var up=right.cross(aim)
	# An even, rotated spread keeps the centre of the pattern on the reticle.
	var turn_angle=rng.randf()*TAU
	for pellet in shots:
		var a=turn_angle+TAU*pellet/float(shots)
		var r=cone*sqrt(rng.randf())
		if id==3:r=cone*(.32 if pellet%2==0 else .87)
		var offset=(right*cos(a)+up*sin(a))*r
		if not s.bot and ads and id!=3 and absf(s.speed)<.25:offset=Vector3.ZERO
		var result=trace(s,origin,(aim+offset).normalized(),A.RANGE[id])
		if main==null or (result[0]>=0 and main[0]<0):main=result
		if result[0]<0:continue
		var amount=A.DMG[id]*(1.65 if result[2] else 1.)*(.51 if s.bot else 1.)
		amount*=1.-.29*smoothstep(.47,1.,result[3]/A.RANGE[id])
		if not total.has(result[0]):total[result[0]]=[.0,false]
		total[result[0]][0]+=amount
		if result[2]:total[result[0]][1]=true
	var point=main[1]
	emit(7,s.id,id,s.clips[s.slot],[roundi(point.x*20.),roundi(point.y*20.),roundi(point.z*20.),int(main[0]>=0)])
	for target in total:hurt(seats[target],total[target][0],s.id,total[target][1])
	return true
func execute(s,op,arg=0):
	if not host or finished or elapsed<0. or s.hp<=0.:return false
	match op:
		FIRE:return shoot(s,arg==1)
		PICK:return take(s,arg)
		EQUIP:return select(s,arg)
		FILL:return reload_gun(s)
		USE:return heal(s)
		ENTER:return drive(s,arg)
		EXIT:return exit_car(s)
		CYCLE:return select(s,1-s.slot)
	return false
func cmd(op,arg=0):
	var s=self_state()
	if host:return execute(s,op,arg)
	if finished or elapsed<0. or s.hp<=0. or pending.size()>=12:return false
	if op==FIRE:
		if gun(s)<0 or s.car>=0 or s.reload>0. or s.heal>0. or s.swap>0. or s.cool>.0001:return false
		if s.clips[s.slot]<=0:return cmd(FILL)
		s.cool=A.COOLDOWN[gun(s)]
	elif op==FILL and (s.reload>.0 or gun(s)<0 or s.ammo[s.slot]<=0):return false
	if op!=FIRE:
		for c in pending:
			if c[1]==op:return false
	seq+=1
	pending.append([seq,op,arg,roundi(wrapf(s.yaw,-PI,PI)*1000.),roundi(s.pitch*1000.)])
	return true
func move_seat(s,pos,yaw,pitch,speed,ads):
	s.pos=pos;s.yaw=yaw;s.pitch=pitch;s.speed=speed;s.ads=ads
	if s.car>=0:
		var v=field.parking[s.car]
		v.pos=pos;v.yaw=yaw
func tick_car(s):
	if absf(s.speed)<7. or s.ram>0.:return
	var v=field.parking[s.car]
	var front=direction(v.yaw,0.)*(1.74 if s.speed>=0. else -1.74)+s.pos
	for other in seats:
		if other.hp<=0. or s.team==other.team:continue
		if other.pos.distance_squared_to(front)>2.85:continue
		s.ram=.79;hurt(other,minf(82.,absf(s.speed)*3.3),s.id)
		return
func advance(s,dt):
	s.swap=maxf(0.,s.swap-dt)
	s.cool=maxf(0.,s.cool-dt)
	s.ram=maxf(0.,s.ram-dt)
	s.hurt=maxf(0.,s.hurt-dt)
	s.grace=maxf(0.,s.grace-dt);s.guard=maxf(0.,s.guard-dt)
	if s.reload>0.:
		s.reload=maxf(0.,s.reload-dt)
		if s.reload<=0. and gun(s)>=0:
			var plus=mini(A.MAG[gun(s)]-s.clips[s.slot],s.ammo[s.slot])
			s.ammo[s.slot]-=plus;s.clips[s.slot]+=plus
			if host:emit(11,s.id,gun(s))
	if s.heal>0.:
		s.heal=maxf(0.,s.heal-dt)
		if s.heal<=0. and s.med>0 and host:
			s.med-=1;s.hp=minf(100.,s.hp+57.);emit(12,s.id)
	if host:
		if field.block(s.pos)>field.radius or field.end_circle():
			hurt(s,dt*(48. if field.end_circle() else STORM[field.phase]),-1)
		if s.car>=0:tick_car(s)
		if s.pos.y < -37.:retire(s,-1)
func next_path(s,destination):
	if s.path.size()>s.index and destination.distance_squared_to(s.path[-1])<24.:return
	s.path=field.walk_to(s.pos,destination)
	s.index=1 if s.path.size()>1 and s.pos.distance_squared_to(s.path[0])<2.4 else 0
func think(s):
	var nearest=-1
	var score=INF
	var target=-1
	var enemy=null
	var view=eye(s)
	for p in seats:
		if p.hp<=0. or p.team==s.team:continue
		var cost=p.pos.distance_squared_to(s.pos)
		if cost>score:continue
		if cost>90.*90. and field.phase<5:continue
		if cost>66.*66. and p.last_shot<elapsed-2. and p.id!=s.heard:continue
		if not clear(view,p.pos+Vector3.UP*1.19):continue
		score=cost;target=p.id;enemy=p
	if s.target!=target:
		s.burst=0;s.delay=rng.randf_range(.46,1.01)
	s.target=target
	var unsafe=field.block(s.pos)>field.radius-9.
	var moving=field.shrinking and field.next_center().distance_to(MapFlat(s.pos))>field.next_radius()*.83
	if s.hp<54. and s.med>0 and s.heal<=0. and (target<0 or score>38.*38.):heal(s)
	var needs=gun(s)<0 or s.clips[s.slot]+s.ammo[s.slot]<1
	var dest=null
	if (target<0 or needs) and not unsafe and not moving:
		var cost=75.*75. if needs else 22.*22.
		for i in field.loot.size():
			var item=field.loot[i]
			if item.taken:continue
			if needs and item.kind>=6:continue
			if not needs and (item.kind<6 or (item.kind==8 and s.med>0) or (item.kind==7 and s.shield>=40.) or (item.kind==6 and s.ammo[s.slot]>=A.MAG[gun(s)])):continue
			var dist=item.pos.distance_squared_to(s.pos)
			if dist<cost:cost=dist;nearest=i
		if nearest!=-1:
			dest=field.loot[nearest].pos
			if cost<4.85:
				take(s,nearest);dest=null
	if dest==null and (unsafe or moving or target<0):
		var mid=field.next_center()
		var offset=Vector2.from_angle(s.team*2.12+s.id*.16+field.phase*.8)*minf(19.,field.next_radius()*.41)
		if field.phase<3 and elapsed<27.:offset*=1.82
		var n=field.nearest(Vector3(mid.x+offset.x,.0,mid.y+offset.y))
		if n>=0:dest=field.point(n)
	elif dest==null and target>=0:
		var reach=A.RANGE[gun(s)] if gun(s)>=0 else 12.
		if score>pow(clampf(reach*.29,10.,33.),2.):dest=enemy.pos
	if dest!=null:
		next_path(s,dest)
	else:s.path=PackedVector3Array();s.index=0
	if target<0 and gun(s)>=0 and s.clips[s.slot]<A.MAG[gun(s)]*.4:reload_gun(s)
func bot_step(s,dt):
	s.rethink-=dt;s.delay-=dt
	if s.rethink<=0.:
		s.rethink=rng.randf_range(.49,.93)
		think(s)
	var aiming=s.target>=0 and seats[s.target].hp>0.
	var speed=0.
	if s.index<s.path.size() and s.heal<=0.:
		var next=s.path[s.index]
		var d=next-s.pos
		speed=3.33+fmod(s.id*.85,2.65)
		if field.block(s.pos)>field.radius:speed=6.63
		elif aiming:speed*=.76
		if d.length_squared()<.032 or d.length()<speed*dt:s.pos=next;s.index+=1
		else:
			s.pos+=d.normalized()*speed*dt
		if not aiming:
			s.yaw=lerp_angle(s.yaw,atan2(d.x,-d.z),minf(1.,dt*12.));s.pitch=lerpf(s.pitch,-.03,minf(1.,dt*10.))
	s.speed=speed
	if not aiming:return
	var victim=seats[s.target]
	var to=victim.pos+Vector3.UP*(1.22+sin(elapsed*3.+s.id)*.11)-eye(s)
	if victim.car>=0:to.y+=.21
	var yaw=atan2(to.x,-to.z)
	var pitch=atan2(to.y,maxf(.01,MapFlat(to).length()))
	s.yaw=lerp_angle(s.yaw,yaw,minf(1.,dt*10.))
	s.pitch=lerpf(s.pitch,pitch,minf(1.,dt*10.))
	if gun(s)<0 or s.delay>0. or s.cool>0. or absf(angle_difference(s.yaw,yaw))>.051:return
	if to.length()>A.RANGE[gun(s)]:return
	if shoot(s):
		s.burst+=1
		s.cool=maxf(s.cool,.27)
		if s.burst>=rng.randi_range(3,5):s.burst=0;s.delay=rng.randf_range(.79,1.61)
func waiting_for_players():
	if not online or count<2 or elapsed> -START+.0001:return false
	if not host:return true
	if round_age>=32.:return false
	# A participant has finished building the local scene once two independent input frames arrive.
	for i in range(1,count):
		if seats[i].received<2:return true
	return false
func step(dt):
	round_age+=dt
	if finished or waiting_for_players():return
	elapsed+=dt
	if elapsed<0.:return
	time_left=maxf(.0,Formats.SECONDS-elapsed)
	if time_left<=.0:
		elapsed=Formats.SECONDS
		if host:finish()
		return
	ticker+=1
	field.update_ring(elapsed)
	for i in N:
		var s=seats[(i+ticker)%N]
		if s.hp<=0.:
			s.respawn=maxf(.0,s.respawn-dt)
			if host and s.respawn<=0.:revive(s)
			continue
		advance(s,dt)
		if s.hp<=0. or finished:continue
		if host and s.bot and bots:bot_step(s,dt)
		if host and not s.bot and s.id!=local:
			s.stale+=dt
			s.travel=minf(5.5 if s.car<0 else 25.,s.travel+dt*(10.6 if s.car<0 else 72.))
			if s.stale>12.:
				s.bot=true;s.speed=0.
				if s.car>=0:exit_car(s,true)
				emit(13,s.id)
# Integer wire format. Only the host writes snapshots. Messages are replay-safe:
# an input stays queued until a snapshot explicitly acknowledges its sequence.
func pack_pose(s):
	return [roundi(s.pos.x*50.),roundi(s.pos.y*50.),roundi(s.pos.z*50.),roundi(wrapf(s.yaw,-PI,PI)*1000.),roundi(s.pitch*1000.),roundi(s.speed*10.),int(s.ads)]
func pose_vec(a):return Vector3(a[0],a[1],a[2])*.02
func controls():
	var s=self_state()
	return pack_pose(s)+[s.car,event_id,pending.duplicate(true),s.deaths]
func receive(i,a):
	if not host or i<=0 or i>=count or finished or a.size()!=11:return
	var s=seats[i]
	if s.bot:return
	s.stale=0.;s.received+=1
	if s.hp<=0. or int(a[10])!=s.deaths:return
	if elapsed<0.:return
	var p=pose_vec(a)
	var gap=p.distance_to(s.pos)
	if s.car==int(a[7]) and gap<s.travel+.09 and absf(p.y-s.pos.y)<9.:
		var reachable=gap<.35 or clear(s.pos+Vector3.UP*.96,p+Vector3.UP*.96)
		if reachable:
			s.travel=maxf(.0,s.travel-gap)
			move_seat(s,p,float(a[3])*.001,float(a[4])*.001,float(a[5])*.1,bool(a[6]))
	for action in a[9]:
		var key=int(action[0])
		if key<=s.ack or key>s.ack+12:continue
		var op=int(action[1])
		var prev=s.yaw;var angle=s.pitch
		if op==FIRE:
			s.yaw=float(action[3])*.001;s.pitch=float(action[4])*.001
			if s.cool>0. and s.cool<.041:s.cool=0.
			if s.cool>0.:
				s.yaw=prev;s.pitch=angle;break
		s.ack=key
		execute(s,op,int(action[2]))
		if op==FIRE:s.yaw=prev;s.pitch=angle
func snapshot():
	revision+=1
	var rows=[]
	for s in seats:
		rows.append(pack_pose(s)+[s.car,ceili(s.hp),ceili(s.shield),s.med,s.slot,s.weapons[0],s.weapons[1],s.clips[0],s.clips[1],s.ammo[0],s.ammo[1],roundi(s.reload*100.),roundi(s.heal*100.),s.kills,roundi(s.damage),s.rank,s.by,int(s.bot),s.ack,roundi(s.swap*100.),s.deaths,ceili(s.respawn*100.),ceili(s.guard*100.)])
	var items=[]
	for i in changes:items.append([i,changes[i]])
	var cars=[]
	for i in parked:
		var v=field.parking[i]
		cars.append([i,v.owner,roundi(v.pos.x*50.),roundi(v.pos.y*50.),roundi(v.pos.z*50.),roundi(wrapf(v.yaw,-PI,PI)*1000.)])
	return [revision,roundi(elapsed*1000.),winner,rows,items,cars,outbox.duplicate()]
func apply(data):
	if host or not data is Array or data.size()!=7 or data[0]<=last_revision or data[3].size()!=N:return
	last_revision=int(data[0])
	packet_time=round_age
	elapsed=float(data[1])*.001
	time_left=clampf(Formats.SECONDS-elapsed,.0,Formats.SECONDS)
	field.update_ring(elapsed)
	winner=int(data[2]);finished=winner!=-1
	alive=0
	var previous_life=self_state().deaths
	var was_dead=self_state().hp<=0.
	for i in N:
		var s=seats[i];var a=data[3][i]
		var p=pose_vec(a)
		var car=int(a[7])
		if car>=field.parking.size():car=-1
		if i!=local or s.deaths!=int(a[27]) or (s.hp<=0. and a[8]>0) or s.car!=car or p.distance_to(s.pos)> (14. if car>=0 else 4.75):
			s.pos=p;s.yaw=float(a[3])*.001;s.pitch=float(a[4])*.001;s.speed=float(a[5])*.1;s.ads=bool(a[6])
		s.car=car;s.hp=float(a[8]);s.shield=float(a[9]);s.med=int(a[10]);s.slot=int(a[11])
		for k in 2:s.weapons[k]=int(a[12+k]);s.clips[k]=int(a[14+k]);s.ammo[k]=int(a[16+k])
		s.reload=float(a[18])*.01;s.heal=float(a[19])*.01;s.kills=int(a[20]);s.damage=float(a[21]);s.rank=int(a[22]);s.by=int(a[23])
		s.bot=bool(a[24]);s.ack=int(a[25]);s.swap=float(a[26])*.01
		s.deaths=int(a[27]);s.respawn=float(a[28])*.01;s.guard=float(a[29])*.01
		if s.hp>0.:alive+=1
	refresh_scores()
	if self_state().deaths!=previous_life or (was_dead and self_state().hp>0.):
		pending.clear();seq=self_state().ack
	while not pending.is_empty() and pending.front()[0]<=self_state().ack:pending.pop_front()
	for row in data[4]:
		var i=int(row[0]);var id=int(row[1])
		if i<0 or i>=field.loot.size():continue
		field.loot[i].taken=id<0
		if id>=0:field.loot[i].kind=id
	for row in data[5]:
		var i=int(row[0]);var owner=int(row[1])
		if i<0 or i>=field.parking.size():continue
		var v=field.parking[i]
		v.owner=owner
		if owner!=local:
			v.pos=Vector3(row[2],row[3],row[4])*.02;v.yaw=float(row[5])*.001
	for event in data[6]:
		if event[0]<=event_id:continue
		event_id=int(event[0])
		var row=[]
		for value in event:row.append(int(value))
		events.append(row)
		if row[1]==7:seats[row[2]].last_shot=elapsed
		if row[1]==8:seats[row[3]].hurt=.32
		if events.size()>144:events.pop_front()
