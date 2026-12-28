extends SceneTree
const Hero=preload("res://code/player.gd")
const Campus=preload("res://code/campus.gd")
const Driver=preload("res://tools/city_steer.gd")
var world
var hero
var report={}
func _initialize():start.call_deferred()
func run(path,k,vel,mode):
	var driver=Driver.new()
	driver.start(path,k,vel,mode)
	var begin=driver.spawn(world)
	if begin==null:print("NO_SPAWN ",k);return
	hero.set_spawn(begin,driver.heading,mode)
	await physics_frame
	while not driver.finished:
		await physics_frame
		hero.tick(1./60.,driver.input(hero))
		driver.observe(hero)
	print("DRIVE ",JSON.stringify(driver.report))
	report[k]={stats=driver.report,samples=driver.samples}
func start():
	var node=Node3D.new();root.add_child(node)
	world=Campus.new();node.add_child(world);world.build()
	hero=Hero.new();node.add_child(hero);hero.build(world)
	await physics_frame
	await physics_frame
	var args=OS.get_cmdline_user_args()
	var mode=2 if "--track" in args else 1
	var vv=13. if "--fast" in args else 7.
	for gate in world.city.gates:
		if args.has("--west") and gate.gate!=4:continue
		for side in ["ex","enter"]:
			await run(gate[side],"G%d_%s"%[gate.gate,side],vv,mode)
	var suffix="_loader" if mode==2 else "_fast" if vv>10 else ""
	var file=FileAccess.open("res://../checks/game/v32/driven"+suffix+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report));file.close()
	node.queue_free()
	await process_frame
	quit()
