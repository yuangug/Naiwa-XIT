extends CanvasLayer
# A separate depth buffer keeps the near field stable beside columns and doors.
const Rack=preload("res://code/br_rack.gd")
const View=preload("res://code/br_view.gd")
var rack
var hand
var window
var plane
var cam
var sun
var rim
var main
var device=false
var live=false
var warm=.0
var light_test=.0
var shade=.0
var next_light=.0
var table=false
var backing
func init(g,phone):
	main=g;device=phone
	layer=0
	rack=Rack.new()
	window=SubViewport.new();window.own_world_3d=true
	window.transparent_bg=true;window.disable_3d=false
	window.render_target_update_mode=SubViewport.UPDATE_DISABLED
	# WebGL transparent MSAA buffers on some drivers retain older resolves.
	window.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	window.use_taa=false
	window.msaa_3d=Viewport.MSAA_DISABLED if phone or OS.has_feature("web") else Viewport.MSAA_4X
	add_child(window)
	backing=ColorRect.new();add_child(backing);backing.mouse_filter=Control.MOUSE_FILTER_IGNORE
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backing.material=ShaderMaterial.new();backing.material.shader=preload("res://code/br_backdrop.gdshader");backing.visible=false
	plane=TextureRect.new();add_child(plane);plane.texture=window.get_texture()
	plane.stretch_mode=TextureRect.STRETCH_SCALE;plane.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	plane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plane.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if OS.has_feature("web") and not phone:
		# Compatibility has no screen-space FXAA. Resolve this frame in canvas only.
		plane.material=ShaderMaterial.new()
		plane.material.shader=preload("res://code/br_edges.gdshader")
	plane.visible=false
	cam=Camera3D.new();window.add_child(cam);cam.near=.008;cam.far=4.;cam.fov=60.
	var env=Environment.new();cam.environment=env
	env.background_mode=Environment.BG_COLOR;env.background_color=Color(0.,0.,0.,0.)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d7e6f5");env.ambient_light_energy=.91
	env.sky=Sky.new()
	var sky=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("#627997");sky.sky_horizon_color=Color("#dddcd2")
	sky.ground_horizon_color=Color("#888d83");sky.ground_bottom_color=Color("#353733")
	env.sky.sky_material=sky
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	var lights=[]
	for cfg in [[-.92,.48,2.,Color("#ffeed6")],[-.50,-2.31,2.34,Color("#d6ebff")],[.21,-.75,.38,Color("#fff2d9")]]:
		var light=DirectionalLight3D.new();window.add_child(light)
		light.rotation=Vector3(cfg[0],cfg[1],0.)
		light.light_energy=cfg[2];light.light_color=cfg[3]
		lights.append(light)
	sun=lights[0];rim=lights[1]
	if not phone:
		sun.shadow_enabled=true
		sun.directional_shadow_max_distance=2.
		sun.shadow_bias=.023;sun.shadow_normal_bias=1.34
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	hand=View.new();window.add_child(hand);hand.setup(rack)
func toggle(on):
	if live==on:
		if not on:plane.visible=false
		return
	live=on
	window.render_target_update_mode=SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	plane.visible=on;backing.visible=on and table
func display(dt,params,showcase=false):
	toggle(true)
	var bounds=main.get_viewport().get_visible_rect().size
	var factor=minf(1.,(720. if device else 1080. if OS.has_feature("web") else 2160.)/maxf(1.,bounds.y))
	var size=Vector2i(bounds*factor)
	if window.size!=size:window.size=size
	if table!=showcase:
		table=showcase;backing.visible=table
		hand.yaw=0.;hand.lift=.0;hand.zoom=1.;hand.look=0.;hand.kick=0.;hand.aim=0.
		cam.environment.ambient_light_energy=1.
		sun.light_energy=1.97;sun.rotation=Vector3(-.92,.48,0.)
		rim.light_energy=2.41
	hand.bench=showcase
	hand.step(dt,params)
	if not showcase:
		var day=main.campus.time_id
		var blend=1.-exp(-dt*7.)
		var energy=[1.,.89,.74,.39][clampi(day,0,3)]
		light_test-=dt
		if light_test<=0.:
			light_test=.198
			var a=main.cam.position
			next_light=.32 if main.campus.cast(a,a+Vector3(-7,12,4),1|2|4) else 1.
		shade=lerpf(shade,next_light,blend)
		sun.light_energy=lerpf(sun.light_energy,(.37+shade*1.61)*energy,blend)
		sun.rotation=Vector3(-.92,.48+main.cam.yaw,0.)
		rim.light_energy=lerpf(rim.light_energy,(1.1+.47*shade)*energy,blend)
		cam.environment.ambient_light_energy=lerpf(cam.environment.ambient_light_energy,(.69+.235*shade)*energy,blend)
	cam.fov=60.-hand.aim*6.
func _exit_tree():
	if rack:rack.close()
