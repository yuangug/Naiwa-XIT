extends "res://code/sandbox.gd"
# Called by all the normal destruction paths, including bulldozer and falling panels.
var flower
var battle_gate
var ruins
const RUIN=preload("res://lotus_battle/basin.gd")
func clear_objects():
	ruins=null
	super.clear_objects()
func shatter(elapsed=5.):
	if is_instance_valid(ruins):
		ruins.advance(elapsed)
		return
	if not enabled:return
	# All 134 panels belong exclusively to these 23 tiles. Mark them in
	# the normal destruction atlas without issuing 134 network fetches.
	atlas.drain_support()
	for k in range(247711,247845):
		if not atlas.removed[k]:
			atlas.removed[k]=1
			atlas.broken+=1
			atlas.broken_by_type[atlas.category[k]]+=1
		atlas.stress[k]=0.
		atlas.cascade.erase(k)
		if k in [247711,247785]:
			atlas.changed_groups[atlas.area_owner[k]]=true
			atlas.pending.erase(atlas.area_owner[k])
	for tile in range(52176,52199):
		atlas.dirty.erase(tile)
		atlas.damaged[tile]=true
		var region=world.blocks[tile]
		if "opaque_map" in world and world.opaque_map.has(tile):world.opaque_map[tile].visible=false
		region.mi.visible=false
		if region.collider:region.collider.disabled=true
		world.water.sync(tile)
	counter=atlas.broken+broken_crates+world.fallen_trees.size()
	ruins=RUIN.new()
	props.add_child(ruins)
	ruins.build()
	ruins.advance(elapsed)
	print("LOTUS shattered 134 panels across 23 tiles, total=",atlas.broken)


# Let the original fracture solver decide whether this contact can wake the lotus.
# If so, that strike is consumed by the seal. This keeps the plaza, its collision,
# lamps and terrain out of the local damage queue and out of the replicated log.
# For a miss, run all other candidates normally without applying lotus stress twice.
class PoolAtlas:
	extends "res://code/fracture.gd"
	var mode=0
	func neighbors_in_radius(center:Vector3,r:float):
		var buckets=super.neighbors_in_radius(center,r)
		if mode==0:return buckets
		var selected=[]
		for bucket in buckets:
			for k in bucket:
				if (k>=247711 and k<247845)==(mode==1):selected.append(k)
		return [selected]
	func hit(at:Vector3,direction:Vector3,radius:float,force:float,blade:=false,contact_tile:=-1):
		if Vector2(at.x-35.512314,at.z-109.45903).length()>radius+10.:
			return super.hit(at,direction,radius,force,blade,contact_tile)
		mode=1
		var ids=super.hit(at,direction,radius,force,blade,contact_tile)
		if ids.is_empty():
			mode=2
			ids=super.hit(at,direction,radius,force,blade,contact_tile)
		mode=0
		return ids

class PoolMarks:
	extends "res://code/ground_marks.gd"
	func stamp(at:Vector3,rad:float,ids,atlas,blade:bool):
		if not ids.is_empty() and ids[0]>=247711 and ids[0]<247845:return
		super.stamp(at,rad,ids,atlas,blade)

func _init():
	atlas=PoolAtlas.new()
	marks=PoolMarks.new()

func release(ids:Array,point:Vector3,dir:Vector3,power:float,kind:int):
	if enabled and battle_gate and not battle_gate.running and not is_instance_valid(ruins) and not (room and room.applying):
		for k in ids:
			if atlas.removed[k] and atlas.groups[atlas.area_owner[k]].id in ["OBJ_075","OBJ_076"]:
				battle_gate.struck(k)
				break
	super.release(ids,point,dir,power,kind)

# Restore only the 23 pool/flower tiles. All unrelated damage survives a battle.
func replant():
	if is_instance_valid(ruins):ruins.hide();ruins.queue_free();ruins=null
	atlas.drain_support()
	for panel in range(247711,247845):
		if atlas.removed[panel]:
			atlas.broken-=1
			atlas.broken_by_type[atlas.category[panel]]-=1
		atlas.removed[panel]=0
		atlas.stress[panel]=0.
		atlas.cascade.erase(panel)
		if panel in [247711,247785]:
			var index=atlas.area_owner[panel]
			atlas.pending.erase(index)
			atlas.changed_groups.erase(index)
	for tile in range(52176,52199):
		var region=world.blocks[tile]
		if "opaque_map" in world and world.opaque_map.has(tile):world.opaque_map[tile].visible=true
		if atlas.burns.has(tile):
			region.mi.set_instance_shader_parameter("scorch_a",Vector4.ZERO)
			region.mi.set_instance_shader_parameter("scorch_b",Vector4.ZERO)
		atlas.burns.erase(tile)
		atlas.dirty.erase(tile)
		atlas.damaged.erase(tile)
		region.mi.mesh=region.original
		region.mi.visible=true
		if region.collider:
			region.collider.shape=region.shape
			region.collider.disabled=false
		world.water.sync(tile)
	counter=atlas.broken+broken_crates+world.fallen_trees.size()

func impact(at:Vector3,dir:Vector3,object,amt:float,kind:int=0,normal=Vector3.UP,plant:int=-1):
	if enabled and flower!=null and flower.phase==2 and object and object.has_meta("black_sun_false"):
		flower.eclipse.kit.fake_impact(int(object.get_meta("black_sun_false")),at)
		flash(at,normal,.415,"#df9cff",1)
		return 1
	if enabled and flower!=null and flower.active and object==flower.core_body:
		var force=[115,30,153][kind] if kind>=0 else 45
		flower.strike(force,at)
		flash(at,normal,.376,"#ffe095",1)
		positioned.emit(at,"flux",-22.,1.28)
		return 1
	return super.impact(at,dir,object,amt,kind,normal,plant)
