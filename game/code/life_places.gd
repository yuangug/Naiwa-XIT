extends RefCounted
# Location, stop ID, title, short action, button caption, walking radius in metres.
# Anchors come from the same model-space stops used by the walking directory.
const SPOTS=[
	["seat","row_seats","至善楼前","坐上红椅","在红椅歇一会儿",2.86],
	["library","l_foyer","主图书馆","借书与还书","在一楼门厅借一本书",7.3],
	["pod","xit_pod","XIT 阅读舱","翻开一本书","读完短篇，带回图书馆",6.2],
	["shade","xit_shade","书吧花桌","伞下小憩","在花桌旁读书或用餐",6.9],
	["rice","a_rice","A 餐厅","猪脚饭窗口","选一份热饭，随身带走",7.4],
	["tea","tea_alley","学生街","点一杯茶","给今天选一杯饮料",7.7],
	["buffet","b_one","B 餐厅","选一份套餐","从三份餐点里挑一份",8.8],
	["coffee","port_cafe","音乐港","来一杯咖啡","在看台旁点一杯咖啡",8.2],
	["piano","music_door","音乐厅","弹奏与跟弹","记住亮起的四个音",8.1],
	["lesson","hd_green","厚德教室","校园小测","答对三题，完成随堂练习",7.1],
	["home","yd_room","友达书院","休息与起床","在寝室调整作息",5.6],
	["track","track_bend","一号运动场","环场计时","从北弯道出发跑完一圈",9.1],
	["pump","gear_water","齿轮水庭","喷泉开关","欣赏开泵时的涟漪",7.6],
	["mirror","l_koi","图书馆镜池","点水听音","让水面漾开三道波纹",7.0],
	["pond","wen_sail","问津园","水岸听音","沿水面弹起小石子",7.9],
	["self","a_buffet","颐膳堂","自选餐","在三楼选一份自选餐",8.5]
]
# Alternate entrances to the same activity. A wall or a full storey always blocks a prompt.
const ALSO={"a_one":"rice","a_two":"rice","b_two":"buffet","b_three":"buffet","l_entry":"library","l_reading":"pod","hd_gate":"lesson"}
const FOOD={
	"rice":[["招牌猪脚饭","卤肉、米饭、青菜和半颗蛋","ce6d3a"],["卤蛋双拼饭","香菇、卤蛋和时蔬","b95132"],["清爽素食饭","玉米、青菜和豆腐","77a260"]],
	"self":[["番茄炒蛋饭","热腾腾的家常味","e18c42"],["双菇鸡肉饭","菌菇、青菜和鸡肉","ac7856"],["时蔬拼盘","两份蔬菜和玉米","67a84d"]],
	"buffet":[["照烧鸡排饭","酱香鸡排配时蔬","c5653b"],["煎蛋肉排饭","一份可以带走的午餐","dd9b44"],["咖喱土豆饭","土豆、豌豆和胡萝卜","eaab50"]],
	"tea":[["青提乌龙","清茶、青提与冰块","85bd71"],["草莓轻乳","奶沫与草莓果粒","db7177"],["柠檬红茶","一片柠檬，半杯冰","e2a843"]],
	"coffee":[["冰拿铁","浓缩咖啡与牛奶","bb8a63"],["海盐可可","咸奶盖与可可","80503c"],["桂花乌龙","花香与焙茶","dcaa56"]]
}
const BOOKS=[
	["榕树下的座位","短篇  /  01","c45546",[
		"雨停之后，红色椅面上留着一汪水。\n我用借书小票折了一只纸船。\n风刚好把船推到旁边的空座。","有人坐下，用指尖将它推了回来。\n纸船的背面，多了一行铅笔字。\n“今天的第二节课，移到树荫下。”","那节课没有点名。我们轮流朗读，\n等树梢最后一滴雨落下，\n才发现纸船已经晒干了。"]],
	["傍晚第四道","随笔  /  02","397f72",[
		"跑第一圈时，我只听得见鞋底。\n一长一短，像有谁在身后叩门。","跑第二圈时，听见看台上的掌声，\n场边的单车铃，还有远处那架钢琴。","等我停下来，天已经暗了。\n第四道的白线把路灯连在一起，\n正好画出一张回去的地图。"]],
	["藏在水里的窗","小诗  /  03","417fa7",[
		"玻璃窗亮了。\n镜池收到另一座图书馆，\n灯光朝下，书脊朝上。","一片叶子落在借阅台，\n水纹替它翻开了书。\n它选中一页很浅的蓝。","等夜风吹平了纸，\n一盏灯也没有熄灭。\n它们只是离岸边更近了。"]]
]
const QUIZ=[
	["从一号场北弯道出发，绕跑道一圈会回到哪里？",["北弯道","二号门","图书馆镜池"],0,"绕完整一圈，终点就是起点。"],
	["校园里的透明阅读舱在哪个地点附近？",["运动场","XIT 书吧","考试中心"],1,"翻开校园手册，可以直接到 XIT 阅读舱。"],
	["友达和友惠间的石板路可以通向哪里？",["音乐厅","怀德大厦","考试中心"],2,"石板路的一端通往考试中心。"],
	["站在 A 餐厅前，哪一侧道路有中央花坛？",["只有厚德一侧","只有一号场一侧","两侧都有"],2,"厚德和一号场方向都能看到中央花坛。"],
	["时雨楼上方的运动场地是什么？",["网球场","棒球场","田径场"],0,"屋顶是围网环绕的网球场。"],
	["图书馆与孔子广场间的连续台阶分几段？",["两段","三段","五段"],1,"沿广场一侧铺开，中段有转折。"]
]
const X=Vector3(.822144041,0.,-.569279523)
const Y=Vector3(-.569279523,0.,-.822144041)
const LIB=Vector3(-93.129,0.,73.4)
const SEATS=71
const SPACING=(58.993-23.712)/71.
const BENCH_Y=-52.275
# Same cross-section and smoothing kernel as shide_grade.ring_grade and red_row.mould.
static func seat_z(x:float):
	var xs=[20.,25.,31.,36.,41.,46.,51.,57.,63.]
	var zs=[-.193,-.313,-.497,-.69,-.872,-1.066,-1.292,-1.573,-1.842]
	var z=0.
	for i in 5:
		var a=x+float(i-2)*.9
		for j in 8:
			if a<=xs[j+1]:
				z+=lerpf(zs[j],zs[j+1],inverse_lerp(xs[j],xs[j+1],a))*[.12,.201,.358,.201,.12][i]
				break
	return lerpf(-2.95,z,smoothstep(-70.25,-49.62,BENCH_Y))-.042+.512
static func seat_point(idx:int):
	var x=23.712+SPACING*(idx+.5)
	return LIB+X*x+Y*(BENCH_Y-.062)+Vector3.UP*seat_z(x)

static func number(p:Vector3):
	return clampi(floori(((p-LIB).dot(X)-23.712)/SPACING),0,SEATS-1)
