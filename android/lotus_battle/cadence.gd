extends RefCounted
# One set of eight distinct attacks per exchange. A private RNG keeps play
# independent of rain, collision sounds and the camera. The fixed screening
# and the individual practice loops never spend a draw from this sequence.
const ORDER=[0,1,2,3,4,5,6,7]
const FAMILIES=[0,1,2,3,0,4,5,5]
# Seconds in the original animations. Never accelerate before the last
# possible hit, release or dodge. Rejoin once the last petal is home.
const LAST_ACTIVE=[4.66,4.964,4.167,4.204,4.747,4.612,5.825,5.558]
const AT_REST=[5.858,5.973,5.793,5.798,5.929,5.734,6.983,6.911]
const RECOVER=[.662,.624,.656,.671,.693,.618,.738,.768]
const ACCEL=[.136,.116,.143,.159,.144,.119,.172,.181]
var families=FAMILIES
var rng=RandomNumberGenerator.new()
var order:Array[int]=[]
var recent:Array[int]=[]
var plays=PackedInt32Array()
var generation=0
var last_end=0.
var at_rest=0.
var length=0.
var fast=false
var announced=false
var recovery=0.
var pressure=0.
var seed_value=0
var next_move=-1
func start(value:int=0):
	if value==0:rng.randomize()
	else:rng.seed=value
	seed_value=rng.seed
	recent.clear();order.clear();generation=0
	plays.resize(ORDER.size());plays.fill(0)
	next_move=-1;length=0.;fast=false;announced=false;pressure=0.;recovery=0.
func remember(i:int):
	recent.append(i)
	if recent.size()>3:recent.pop_front()
	plays[i]+=1
func fill():
	var hand=ORDER.duplicate()
	var tail=recent.duplicate()
	# Reject an unlucky deal instead of forcing two heavy moves together
	# at the end. Keep the last three choices across bag boundaries.
	for attempt in 48:
		for j in range(hand.size()-1,0,-1):
			var k=rng.randi_range(0,j)
			var old=hand[j];hand[j]=hand[k];hand[k]=old
		tail.assign(recent)
		var ok=true
		for choice in hand:
			if tail.has(choice) or (tail.size()>0 and families[tail.back()]==families[choice]):
				ok=false;break
			tail.append(choice)
			if tail.size()>3:tail.pop_front()
		if ok:
			order.assign(hand);break
	# A bounded guaranteed fallback for highly constrained deals.
	if order.is_empty():
		var backtrack:Array[int]=[]
		var valid=complete(hand.duplicate(),backtrack)
		assert(valid)
		order.assign(backtrack)
	generation+=1
func complete(remaining:Array,prefix:Array[int])->bool:
	if remaining.is_empty():return true
	var last=prefix.back() if not prefix.is_empty() else (recent.back() if not recent.is_empty() else -1)
	for i in remaining:
		if last>=0 and families[last]==families[i]:continue
		var blocked=false
		for j in range(prefix.size(),recent.size()):
			if recent[j]==i:blocked=true;break
		if blocked:continue
		var rest=remaining.duplicate()
		rest.erase(i);prefix.append(i)
		if complete(rest,prefix):return true
		prefix.pop_back()
	return false
func peek()->int:
	if order.is_empty():fill()
	next_move=order.front()
	return next_move
func draw()->int:
	var i=peek()
	order.pop_front();remember(i)
	peek()
	return i
func plan(i:int,normal:float,remaining:float,quick:bool):
	announced=false
	fast=quick
	pressure=1.-clampf(remaining,0.,1.)
	last_end=LAST_ACTIVE[i]
	at_rest=AT_REST[i] if fast else normal
	recovery=RECOVER[i]-ACCEL[i]*smoothstep(.12,.88,pressure) if fast else normal-last_end
	length=last_end+recovery
func pose_time(seconds:float)->float:
	if not fast or seconds<=last_end:return seconds
	# The return starts and ends with the original velocity. Only the
	# middle of the motion is sped up. No hard seek or pose truncation.
	var u=clampf((seconds-last_end)/recovery,0.,1.)
	return minf(seconds+(at_rest-length)*u*u*(3.-2.*u),at_rest)
func remaining_time(seconds:float)->float:
	return maxf(0.,length-seconds)
func bridge(seconds:float)->float:
	if not fast or seconds<last_end:return 0.
	return smoothstep(last_end,length,seconds)
