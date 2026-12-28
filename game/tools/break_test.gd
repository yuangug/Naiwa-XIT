extends SceneTree
# Headless integration test for the same architecture, player and projectile path as release.
const Campus=preload("res://code/campus.gd")
const Arena=preload("res://code/sandbox.gd")
const Hero=preload("res://code/player.gd")
const Chase=preload("res://code/chase.gd")
var world
var layer
var hero
var cam

func _initialize():start.call_deferred()

func start():
	var node=Node3D.new();root.add_child(node)
	world=Campus.new();node.add_child(world);world.build()
	hero=Hero.new();node.add_child(hero);hero.build(world)
	cam=Chase.new();node.add_child(cam);cam.setup(world,hero)
	layer=Arena.new();node.add_child(layer);layer.build(world)
	await physics_frame
	cam.sandbox=true
	layer.set_mode(true)
	var n=layer.crates.size()
	var failures=[]
	for i in 3:
		var p=Vector3(91.58,-2.825,171.)
		var dir=Vector3(80.554,1.317,155.62)-p
		var yaw=atan2(dir.x,-dir.z)-.047
		hero.set_spawn(p,yaw,0)
		cam.align(yaw,.152)
		layer.choose(i,false)
		for tick in 206:
			await physics_frame
			layer.tick(1./60.)
			layer.pose(cam,hero,1./60.)
			if tick in [18,80]:layer.shoot(cam,hero)
		if layer.atlas.broken==0 or layer.real_shards==0 or layer.projectiles_hit==0:failures.append(i)
		print("WEAPON ",i," removed ",layer.atlas.broken," dropped ",layer.atlas.dropped," hulls ",layer.real_shards)
		layer.reset()
		await physics_frame
		if layer.counter or layer.props.get_child_count()!=n or layer.effects.get_child_count() or not layer.deferred_parts.is_empty():failures.append("reset")
	layer.set_mode(false)
	if layer.props.get_child_count() or layer.mount.visible:failures.append("roam")
	print("WEAPONS ",failures)
	node.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
