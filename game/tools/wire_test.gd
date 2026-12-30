extends SceneTree
const Rules=preload("res://code/br_rules.gd")
func _initialize():call_deferred("test")
func test():
	var host=Rules.new()
	var peer=Rules.new()
	host.init(null,7327,1,false,2,0,true,true)
	peer.init(null,7327,1,false,2,1,false,true)
	assert(host.field.drops==peer.field.drops)
	assert(host.field.loot==peer.field.loot)
	assert(host.field.parking==peer.field.parking)
	host.elapsed=0.
	var log=FileAccess.open("user://br_packets.jsonl",FileAccess.WRITE)
	print("WIRE_OUTPUT ",ProjectSettings.globalize_path("user://br_packets.jsonl"))
	for frame in range(2700):
		var packet=host.snapshot()
		peer.apply(JSON.parse_string(JSON.stringify(packet)))
		assert(peer.self_state().weapons==host.seats[1].weapons)
		assert(peer.self_state().pos.distance_to(host.seats[1].pos)<.03 or frame>28)
		if frame==1:assert(peer.cmd(Rules.PICK,2))
		if frame>4 and frame<22:peer.cmd(Rules.FIRE)
		if frame==25:peer.cmd(Rules.FILL)
		if frame==29:host.seats[1].bot=true;host.seats[0].bot=true
		if frame==25:assert(host.seats[1].shots>=10 or host.seats[1].shots>0 and host.gun(host.seats[1]) in [3,4])
		var command=peer.controls()
		if frame%5==0 or frame<50:log.store_line(JSON.stringify([command,packet]))
		host.receive(1,JSON.parse_string(JSON.stringify(command)))
		host.receive(1,JSON.parse_string(JSON.stringify(command)))
		for z in 6:
			host.step(.02);peer.step(.02)
		if packet[2]!=-1:break
	log.close()
	assert(host.finished and peer.finished and host.winner==peer.winner)
	print("WIRE_OK ",peer.winner," ",host.elapsed)
	quit()
