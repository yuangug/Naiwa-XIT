extends SceneTree
const Rules=preload("res://code/br_rules.gd")
func _initialize():call_deferred("test")
func test():
	var start=Time.get_ticks_msec()
	for i in 6:
		var r=Rules.new()
		r.init(null,34195+i,i,i%2==1,1,0,true,false)
		var slot=r.self_state()
		r.elapsed=.01
		assert(r.near(slot)[0]==1)
		assert(r.cmd(1,0))
		assert(r.gun(slot)>=0)
		slot.swap=0.
		assert(r.cmd(0))
		assert(r.cmd(3))
		assert(not r.cmd(0))
		r.advance(slot,3.)
		assert(slot.clips[0]==Rules.A.MAG[r.gun(slot)])
		var car=r.field.parking[0]
		slot.pos=car.pos+Vector3.LEFT*2.
		assert(r.cmd(Rules.ENTER,0))
		assert(not r.cmd(0));assert(r.cmd(Rules.EXIT))
		assert(slot.car==-1 and car.owner<0)
		slot.hp=20.;slot.med=1
		assert(r.cmd(Rules.USE));r.advance(slot,3.)
		assert(slot.hp>50. and slot.med==0)
		slot.bot=true
		var frame=0
		while not r.finished and frame<3000:
			r.step(.104)
			frame+=1
		assert(r.finished)
		print(i," ",r.alive," ",r.winner," ",roundi(r.elapsed)," s changes ",r.changes.size()," shots ",r.event_id," work ",Time.get_ticks_msec()-start)
	print("BR_RULES_OK")
	quit()
