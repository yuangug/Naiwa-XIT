extends SceneTree
# Small deterministic sweep of the actual flight controller without rendering the district.
const Flight=preload("res://code/fixed_wing.gd")
class DemoCraft:
	var position=Vector3(0.,125.,0.)
	var speed=54.
	var heading=0.
	var grounded=false
	var steering=0.
	var brake=0.
	var current_rise=.0
	var ascent=.0
	var velocity=Vector3.ZERO
	var basis=Basis.IDENTITY
	func forward(h):return Vector3(sin(h),0.,-cos(h))

func profile(rate,initial,angle,custom,hold,weight):
	var h=1./rate
	var b=DemoCraft.new()
	var a=Flight.new()
	a.setup(b,0);a.flight_angle=angle;a.trim(initial,angle)
	b.speed=initial
	b.velocity=Vector3(0.,sin(angle),-cos(angle))*initial
	var peak=0.
	var dy=0.
	var graph=[]
	var t=0.
	var time=.0
	var done=false
	var stalled=false
	var max_age=0.
	for i in int(rate*8.):
		t=i*h
		var cmd=1. if t<hold else 0.
		var u={x=cmd,z=0.,fast=custom,stick=weight if t>1.64 and t<2.57 else 0.}
		a.pilot(b,h,u)
		a.in_air(b,h)
		b.position+=b.velocity*h
		var v=b.velocity.y-sin(angle)*b.speed
		if a.roll_count>0 and not done:
			time=t+h;done=true
		if a.stalled:stalled=true
		dy+=v*h
		peak=minf(peak,v)
		if i%int(rate)==int(rate)-1:graph.append(snappedf(v,.01))
		if t>=6. and t<=8.:max_age=maxf(max_age,absf(v))
	print("PHYS ",rate," ",initial,"mps ",angle,"/ ",int(custom),"x",hold," pull=",weight," end=",snappedf(time,.001),"s cycles=",a.roll_count," dh=",snappedf(dy,.01)," slopeErr=",snappedf(max_age,.01)," bank=",snappedf(rad_to_deg(a.bank),.01)," stall=",stalled," deltaVS=",graph)
	return done and not stalled and a.roll_count==1 and absf(a.bank)<.02 and max_age<.57 and t>7. and dy> -18.

func _initialize():
	var good=true
	for rate in [30,60,120]:
		for speed in [48.,54.,81.]:
			var check=profile(rate,speed,0.,true,.121,.0)
			good=good and check
	for angle in [-.07,.053]:profile(60,54.,angle,true,.112,.0)
	profile(60,54.,0.,true,.147,.32)
	profile(60,54.,0.,false,5.55,.0)
	quit(0 if good else 1)
