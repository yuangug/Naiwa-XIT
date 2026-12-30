extends Node
# The overlay shares existing paving meshes. It neither writes depth nor creates a collider.
const OVERLAY=1<<16
var vp:SubViewport
var mirror:Camera3D
var fx:ShaderMaterial
var candidates=[]
var copies={}
var last=Vector3.INF
var position_last=Vector3.INF
var direction=Vector3.ZERO
var interval=-100
var origin
var s
var last_floor=0.
var last_aspect=0.
func setup(controller):
	origin=controller
	s=origin.s
	fx=ShaderMaterial.new()
	fx.shader=preload("res://materials/floor_mirror.gdshader")
	fx.set_shader_parameter("ceiling_map",origin.hm)
	fx.render_priority=-2
	vp=SubViewport.new()
	vp.name="WetPavement"
	vp.size=Vector2i(512,288)
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	vp.mesh_lod_threshold=5.0
	vp.gui_disable_input=true
	vp.positional_shadow_atlas_size=0
	add_child(vp)
	vp.world_3d=get_viewport().world_3d
	mirror=Camera3D.new()
	mirror.cull_mask=1|(1<<18)
	mirror.near=.081;mirror.far=171.
	mirror.environment=s.env.duplicate()
	var scene=mirror.environment
	scene.ssao_enabled=false;scene.ssil_enabled=false;scene.ssr_enabled=false;scene.glow_enabled=false
	vp.add_child(mirror)
	mirror.current=true
	fx.set_shader_parameter("echo_texture",vp.get_texture())
	for child in s.get_children():
		if not child is MeshInstance3D:continue
		var key=str(child.name)
		if not key.begins_with("block") and not key.begins_with("tile"):continue
		var id=key.trim_prefix("block").trim_prefix("tile").to_int()
		var fam=s.families.get(str(id),"")
		if fam in ["roads","paving","edge","stairs","plinth"] or id<9000:
			candidates.append([child,child.get_aabb()])
	print("PAVING ",candidates.size())
func close():
	for obj in copies.values():obj.queue_free()
	copies.clear()
	last=Vector3.INF
func reflect(cam,dusk):
	var p=cam.global_position
	if s.quality==0 or origin.pool<.024 or not origin.outside or abs(p.y)>27. or s.water.underwater:
		if not copies.is_empty():close()
		return
	var depth=s.cast(p+Vector3.UP*.19,p-Vector3.UP*21.3,32|8192|64)
	if not depth:
		if not copies.is_empty():close()
		return
	var h=depth.position.y
	if p.y<h+.06:return
	if last==Vector3.INF or last.distance_squared_to(p)>4.25*4.25:
		last=p
		var aabb=AABB(p-Vector3(46.,24.,46.),Vector3(92.,32.,92.))
		for o in candidates:
			var m=o[0]
			if not is_instance_valid(m):continue
			if aabb.intersects(o[1]):
				if copies.has(m):continue
				var b=MeshInstance3D.new()
				b.layers=OVERLAY;b.mesh=m.mesh;b.material_override=fx
				b.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				b.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
				m.add_child(b)
				copies[m]=b
			elif copies.has(m):
				copies[m].queue_free()
				copies.erase(m)
	if copies.is_empty():return
	cam.cull_mask|=OVERLAY
	for m in copies:
		if copies[m].mesh!=m.mesh:copies[m].mesh=m.mesh
	fx.set_shader_parameter("rainfall",origin.wet)
	fx.set_shader_parameter("pooling",origin.pool)
	fx.set_shader_parameter("rain_flux",origin.intensity)
	fx.set_shader_parameter("rain_clock",origin.drops_clock)
	fx.set_shader_parameter("rainfall_night",dusk)
	var fr=Engine.get_process_frames()
	var cadence=2 if s.quality==2 else 4
	if origin.film<0. and fr-interval<cadence and abs(last_floor-h)<.14 and direction.dot(cam.global_basis.z)>.998 and p.distance_squared_to(position_last)<.59:return
	direction=cam.global_basis.z
	position_last=p
	interval=fr;last_floor=h
	var dims=get_viewport().get_visible_rect().size
	var yy=512 if s.quality==2 else 292
	if dims.y>dims.x:yy=822 if s.quality==2 else 420
	var sz=Vector2i(roundi(yy*dims.x/max(1.,dims.y)),yy)
	if sz!=vp.size:vp.size=sz
	var pos=p;pos.y=2.*h-p.y
	var r=cam.global_basis
	var flip=Vector3(1.,-1.,1.)
	mirror.global_transform=Transform3D(Basis(r.x*flip,-r.y*flip,r.z*flip),pos)
	mirror.fov=cam.fov;mirror.keep_aspect=cam.keep_aspect
	var e=mirror.environment
	e.ambient_light_color=s.env.ambient_light_color;e.ambient_light_energy=s.env.ambient_light_energy
	e.tonemap_exposure=s.env.tonemap_exposure;e.fog_light_color=s.env.fog_light_color;e.fog_density=s.env.fog_density
	s.lm[0].set_shader_parameter("puddle_clip",Vector4(pos.x,pos.y,pos.z,h+.14))
	fx.set_shader_parameter("level",h)
	fx.set_shader_parameter("echo_matrix",mirror.get_camera_projection()*Projection(mirror.global_transform.affine_inverse()))
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
func _exit_tree():
	if fx:fx.set_shader_parameter("echo_texture",null)
