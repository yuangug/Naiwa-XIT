extends Node3D
# Plan coordinates come from the game's opaque mesh, including the small projecting wings.
var host
var roof_light
var outlines
var last=-1.
var previous_damage=-1
var missing=-1
var lamps
var lamp_material
func mount_lamps():
	lamp_material=ShaderMaterial.new()
	lamp_material.shader=preload("res://materials/lamp_bloom.gdshader")
	var billboard=QuadMesh.new();billboard.material=lamp_material
	var batch=MultiMesh.new()
	batch.mesh=billboard
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.instance_count=host.s.lamp_positions.size()
	lamps=MultiMeshInstance3D.new()
	lamps.multimesh=batch
	lamps.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	lamps.visible=false
	add_child(lamps)
func update_rows():
	var i=0
	for p in host.s.lamp_positions:
		if host.s.dark_sites.has(p):continue
		lamps.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p+Vector3.UP*.275))
		i+=1
	lamps.multimesh.visible_instance_count=i
var data
var light_map
func setup(w):
	host=w
	var mask=Image.new()
	if mask.load_png_from_buffer(FileAccess.get_file_as_bytes("res://campus/campus_night.dat"))!=OK:
		push_error("Night plan unavailable");return
	light_map=ImageTexture.create_from_image(mask)
	for mat in host.ground_materials+[host.s.lm[1],host.s.lm[6],host.s.lm[7],host.s.lm[8]]:
		mat.set_shader_parameter("night_map",light_map)
	data=JSON.parse_string(FileAccess.get_file_as_string("res://campus/lights383.json"))
	roof_light=ShaderMaterial.new()
	roof_light.shader=preload("res://materials/cornice.gdshader")
	outlines=MeshInstance3D.new()
	outlines.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outlines.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(outlines)
	outlines.visible=false
	mount_lamps()
	process_priority=247
func make_mesh():
	var affected=[]
	if host.g.arena.enabled:
		var area=host.g.arena.atlas
		for id in area.changed_groups:
			if id>=0 and id<area.owner_boxes.size():
				var box=area.owner_boxes[id]
				if box.size.y>=5.:affected.append(box.grow(.65))
	var v=PackedVector3Array()
	var t=PackedVector3Array()
	var attr=PackedVector2Array()
	for a in data:
		var x=Vector3(a[0],a[1],a[2])
		var y=Vector3(a[3],a[4],a[5])
		var hit=false
		for b in affected:
			if b.intersects_segment(x,y)!=null:hit=true;break
		if hit:continue
		var winding=(y-x).normalized()
		for j in [0,1,2,1,3,2]:
			v.append(x if j<2 else y)
			t.append(winding)
			attr.append(Vector2(1. if j%2 else -1.,a[6]))
	if v.is_empty():outlines.mesh=null;return
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=t;arrays[Mesh.ARRAY_TEX_UV]=attr
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,roof_light)
	outlines.mesh=mesh
func _process(_dt):
	if not host.g.loaded or not outlines:return
	var dusk=smoothstep(.23,.469,host.film) if host.film>=0. else (1. if host.s.time_id==3 else 0.)
	var power=smoothstep(.25,.79,dusk)
	var damage=0
	if power>0. and host.g.arena.enabled:damage=host.g.arena.atlas.changed_groups.size()
	if power>0. and host.s.dark_sites.size()!=missing:
		missing=host.s.dark_sites.size()
		update_rows()
	if power==last and damage==previous_damage:return
	lamps.visible=power>.001
	lamp_material.set_shader_parameter("level",power)
	if power>0. and (not outlines.mesh or damage!=previous_damage):make_mesh()
	previous_damage=damage
	outlines.visible=power>.001 and outlines.mesh!=null
	roof_light.set_shader_parameter("level",power)
	last=power
