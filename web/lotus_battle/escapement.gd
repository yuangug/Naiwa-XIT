extends RefCounted
# The clocks below are shared by the rig, the gear train, the lights and the audio.
# Measured in seconds from the sculpture being struck, not the recording epoch.
const TRIP=[.257,.583,.864,1.114,1.331,1.524]
const RELEASE=[3.036,3.156,3.267,3.371,3.472,3.568]
const SEAT=[5.334,5.136,4.953,4.785,4.63,4.488]
const CLOSE=1.901
const TAKE_UP=2.692
const START=[0,12,24,36,48,57]
var twist=.0
var kick=.0
var flash=.0
var throw_out=.0
var lift=.0
var pitch=.0
var offset=.0
var seat=.0
var turn=.0
var spin=.0
var unlock=.0
var load=.0
var pin=.0
static func ringdown(t:float,hz:float,loss:float)->float:
	if t<=.0 or t>=.44:return .0
	return sin(t*hz)*exp(-t*loss)
static func strike(t:float,width:float)->float:
	if t<-.06 or t>width:return .0
	return smoothstep(-.06,.0,t)*(1.-smoothstep(.0,width,t))
func sample(t:float,k:int,velocity:float):
	var t1=t-TRIP[k]
	var t2=t-RELEASE[k]
	var t3=t-SEAT[k]
	var sign0=signf(velocity)
	var scale0=.982-.069*k
	# Small inward take-up. A short angular step reaches a hard stop.
	var pull=smoothstep(-.137,-.049,t1)*(1.-smoothstep(-.049,.009,t1))
	var trip=smoothstep(-.077,.0,t1)
	var engage=trip*(1.-smoothstep(1.583,1.919,t))
	var wind=smoothstep(1.581,1.913,t)*(1.-smoothstep(1.979,2.224,t))
	var aim=smoothstep(TAKE_UP-.238,TAKE_UP+.26,t)*(1.-smoothstep(-.178,.126,t2))
	var bounce=ringdown(t1,55.,13.)
	var wind_stop=ringdown(t-CLOSE,64.,14.)
	var abut=ringdown(t3,49.,10.8)
	var thrust=ringdown(t2-.177,28.,7.8)
	var extend=smoothstep(-.048,.222,t2)
	var stroke=clampf((t3+.324)/.324,0.,1.)
	var descend=stroke*stroke*(1.5-.5*stroke)
	unlock=trip
	load=wind
	kick=engage+.42*bounce-.428*pull
	# Stacked sliding arms pop, hang a beat and retract with a hard landing.
	throw_out=maxf(0.,(extend+thrust*.207)*(1.-descend))
	offset=scale0*(.477*kick-.243*wind-.101*wind_stop)-.283*abut
	seat=descend
	flash=maxf(strike(t1,.247),maxf(strike(t2,.226),strike(t3,.26)))
	lift=scale0*(.207*kick-.14*pull-.15*wind+.128*thrust-.122*abut)
	pitch=.177*kick-.178*wind+.117*wind_stop-.194*aim+.176*thrust-.233*abut
	# Smooth flying spin interrupted by the lock. A small backwards tooth
	# displacement on impact reads even when the rest of the rotor is moving.
	var u=clampf((t2+.244)/(SEAT[k]-RELEASE[k]+.244),0.,1.)
	turn=u*u*(2.51-1.51*u)
	var gear=.235*kick-.076*pull-.188*wind-.331*aim+.072*bounce-.066*wind_stop
	var peel=.0
	if t3<.0:
		peel=-.081*sin(PI*smoothstep(-.193,.0,t3))
	var glide=maxf(.0,t3-.228)
	var axis=velocity*(.71*trip+1.663*smoothstep(2.,3.16,t)+2.547*turn+glide)
	var dwell=.132*abut+peel
	twist=axis+sign0*(gear+(5.271+.422*k)*turn+dwell)
	spin=sign0*(.347*kick-.162*pull-.309*wind+.183*thrust-.219*abut)
	pin=clampf(.85*engage+.159*flash+.58*throw_out+.238*trip,.0,1.)
