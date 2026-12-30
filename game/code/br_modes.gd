extends RefCounted
# One entry per selectable rule. Empty places are filled at start, never used as player IDs.
const SIZE=[1,4,2,2,4,3,3,2,1]
const LIMIT=[12,12,4,6,8,6,9,8,2]
const NAMES=["个人赛","4v4v4","2v2","2v2v2","4v4","3v3","3v3v3","2v2v2v2","1v1"]
const ORDER=[0,8,2,5,4,3,6,1,7]
const MODELS=["峻峰","夏奕","沐辰","安然","明哲","若岚","远林","清秋","沈川","大肥鱼","龙娘"]
const COATS=["#697d75","#506886","#926353","#745c79","#767858","#47817e","#51617a","#8d725c","#586461"]
const PANTS=["#333b40","#303441","#424342","#3f404b","#363a41","#303c3f","#333746","#443e37","#303641"]
const SIDES=["青队","橙队","紫队","蓝队"]
const COLORS=[Color("#93f2c8"),Color("#ffae7e"),Color("#d0b7ff"),Color("#8cc8ff")]
const SECONDS=300.
const REBIRTH=4.
const GUARD=2.
static func name_for(m):return NAMES[clampi(m,0,NAMES.size()-1)]
static func color_for(t):return COLORS[posmod(t,COLORS.size())]
static func side_for(t):return SIDES[posmod(t,SIDES.size())]
static func clock(t):
	var seconds=ceili(maxf(.0,t))
	return "%02d:%02d"%[seconds/60,seconds%60]
static func build(m,people):
	var filled=[]
	var reserved={}
	for i in people.size():
		var place=int(people[i][0])
		if place<0 or place>=LIMIT[m] or reserved.has(place):return []
		reserved[place]=true
		filled.append([place,clampi(int(people[i][1]),0,10)])
	for place in LIMIT[m]:
		if not reserved.has(place):filled.append([place,-1])
	return filled
