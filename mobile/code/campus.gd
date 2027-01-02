extends Node3D

const DIR := "res://campus/"
const Apron=preload("res://code/city_apron.gd")
const ART := "res://art/"
var lm: Array[Material] = []
var ground: ShaderMaterial
var blocks := {}
var apron_tiles:=Vector2i.ZERO
var people: Array = []
var passers=preload("res://code/passers.gd").new()
var street_bounds := []
var party := false
var plant_batches: Array = []
# The tree visibility rule is still tested at the exact trunk centre. This
# second broad phase skips only buckets completely beyond the largest radius.
const PLANT_BIN=46.
var plant_bins={}
var plant_range=PackedFloat32Array()
var plant_ids=[]
var plant_detail_ids=[]
var plant_instances=[]
var plant_twigs=[]
var near_batches=[]
var near_checks=0
var near_origin := Vector3(0,10000,0)
var reach := 92.0
var use_normal := true
var field_strip
var up_in_air=false
var lights: DirectionalLight3D
var env: Environment
var sky_material: ShaderMaterial
var district_reflection=preload("res://code/precinct_light.gd").new()
const HAZE=[.00064,.00107,.00213,.00196]
var outskirts:ShaderMaterial
var city
var world_info: Dictionary
const MobileSpace=preload("res://code/phone_space.gd")
var space=MobileSpace.new()
var time_id := 0
var quality := 1
var hit_bodies := []
var bad := []
var ui_count := 0
var last_center := Vector3.ZERO
var range_tree := 0
var tree_trunks := []
var trunk_index := []
var trunk_poses := []
var fallen_trees := {}
var plant_info:Array=[]
var water=preload("res://code/water.gd").new()
var lawn=preload("res://code/lawn.gd").new()
var ornament:ShaderMaterial
var shoots:ShaderMaterial
var plant_shapes:Array=[]
var green_cells:Dictionary={}
var dark_sites:Dictionary={}
var lamp_rows:Dictionary={}
var families:Dictionary={}
const GREEN_GRID=10.0
var lamp_group: Node3D
var lamp_positions := []
var lamps := []
var hidden_count := 0

static func v(a):
	return Vector3(float(a[0]),float(a[1]),float(a[2]))

static func json(path):
	return JSON.parse_string(FileAccess.get_file_as_string(DIR+path+".json"))

static func sh(path:String):
	var result := ShaderMaterial.new()
	result.shader=load("res://materials/"+path+".gdshader")
	return result

func palette():
	var base: ShaderMaterial = sh("campus")
	preload("res://code/surfaces.gd").install(base)
	var nature_bank=preload("res://code/nature.gd").maps()
	base.set_shader_parameter("nature_pack",nature_bank)
	# RG stores the diffuse occlusion and the amount of skylight + fixture light.
	var buffer=FileAccess.get_file_as_bytes(DIR+"lamplit.dat")
	var xres=buffer.decode_u32(0);var yres=buffer.decode_u32(4)
	var baked=buffer.slice(8).decompress(2*xres*yres,FileAccess.COMPRESSION_DEFLATE)
	var shade_image=Image.create_from_data(xres,yres,false,Image.FORMAT_RG8,baked)
	shade_image.generate_mipmaps()
	base.set_shader_parameter("room_shade",ImageTexture.create_from_image(shade_image))
	for pair in [["grass","grass_path_2_color.jpg"],["grassn","grass_path_2_normal.jpg"],["asphalt","asphalt_02_color.jpg"],["roadn","asphalt_02_normal.jpg"],["grain","chinese_cedar_bark_color.jpg"]]:
		base.set_shader_parameter(pair[0],load(ART+pair[1]))
	var raw=FileAccess.get_file_as_bytes(DIR+"footprints.dat")
	var width=raw.decode_u32(0)
	var height=raw.decode_u32(4)
	var pad=Image.create_from_data(width,height,false,Image.FORMAT_R8,raw.slice(8).decompress(width*height,FileAccess.COMPRESSION_DEFLATE))
	base.set_shader_parameter("buried",ImageTexture.create_from_image(pad))
	var site=FileAccess.get_file_as_bytes(DIR+"site37.dat")
	var rw=site.decode_u32(0)
	var rh=site.decode_u32(4)
	var cw=site.decode_u32(8)
	var ch=site.decode_u32(12)
	var samples=site.slice(16).decompress(rw*rh+4*cw*ch,FileAccess.COMPRESSION_DEFLATE)
	var bed=Image.new()
	var decode=bed.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR+"roof_night.dat"))
	if decode!=OK:push_error("Invalid campus light atlas")
	var patina=Image.create_from_data(cw,ch,false,Image.FORMAT_RGBA8,samples.slice(rw*rh))
	bed.generate_mipmaps()
	patina.generate_mipmaps()
	base.set_shader_parameter("roof_exposure",ImageTexture.create_from_image(bed))
	base.set_shader_parameter("climate",ImageTexture.create_from_image(patina))
	lawn.load_into(self,base)
	var textures:Array[Image]=[]
	for n in ["grass_path_2_color.jpg","asphalt_02_color.jpg","chinese_cedar_bark_color.jpg","asphalt_02_normal.jpg"]:
		var image:Image=load(ART+n).get_image()
		if image.is_compressed():image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		textures.push_back(image)
	var stack=Texture2DArray.new()
	stack.create_from_images(textures)
	base.set_shader_parameter("surfs",stack)
	ground=sh("web_ground")
	ground.set_shader_parameter("nature_pack",nature_bank)
	for name in ["fabric_color","fabric_bump","ground_cover","buried","surfs","climate","roof_exposure"]:
		ground.set_shader_parameter(name,base.get_shader_parameter(name))
	lm.append(base)
	lm.append(sh("glass"))
	lm[1].set_shader_parameter("nature_pack",nature_bank)
	lm.append(sh("water"))
	shoots=sh("shoots")
	for i in 2:
		var tree_name=["tree_small_02","jacaranda_tree"][i]
		var kind=["a","b"][i]
		for j in [["leaf","diff"],["veins","nor_gl"],["mask","alpha"]]:
			var tex=load(ART+"branches/"+tree_name+"_leaves_"+j[1]+"_2k.jpg")
			shoots.set_shader_parameter(j[0]+"_"+kind,tex)
	for i in range(3,6):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture=load(ART+"onsite"+str(i)+(".png" if i==3 else ".jpg"))
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.roughness=.64
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if i==3:
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		lm.append(mat)
	for mode in 3:
		var mat: ShaderMaterial=sh("trees")
		mat.set_shader_parameter("mode",mode)
		mat.set_shader_parameter("nature_pack",nature_bank)
		mat.set_shader_parameter("canopy",load(ART+("distant.png" if mode==2 else "canopy.png")))
		mat.set_shader_parameter("bark",load(ART+"chinese_cedar_bark_color.jpg"))
		mat.set_shader_parameter("bark_relief",load(ART+"chinese_cedar_bark_normal.jpg"))
		lm.append(mat)
	var atlas=StandardMaterial3D.new()
	atlas.albedo_texture=load(ART+"onsite9.png")
	atlas.cull_mode=BaseMaterial3D.CULL_DISABLED
	atlas.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	atlas.emission_enabled=true
	atlas.emission_texture=atlas.albedo_texture
	atlas.emission_energy_multiplier=.37
	atlas.roughness=.68
	lm.append(atlas)

const SKY_MAPS=[
	"kloofendal_48d_partly_cloudy_puresky_hdri_4k.hdr",
	"qwantani_sunset_puresky_hdri_4k.hdr",
	"mud_road_puresky_hdri_2k.hdr",
	"qwantani_dusk_2_puresky_hdri_2k.hdr"
]
var skylight:Array=[]
func atmosphere():
	var world := WorldEnvironment.new()
	add_child(world)
	env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	sky_material=sh("sky")
	for source in SKY_MAPS:
		skylight.append(load(ART+"sky/"+source))
	env.sky.sky_material=sky_material
	env.sky.radiance_size=Sky.RADIANCE_SIZE_128
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=.873
	env.ambient_light_color=Color("#c9daed")
	env.ambient_light_energy=.74
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.02
	env.tonemap_white=5.62
	env.ssao_enabled=false
	env.ssao_radius=1.28
	env.ssao_intensity=2.733
	env.ssao_power=1.649
	env.ssao_detail=1.094
	env.ssao_light_affect=.214
	env.ssao_ao_channel_affect=.307
	env.ssao_sharpness=.896
	env.ssr_fade_out=1.722
	env.ssr_max_steps=69
	env.ssr_depth_tolerance=.382
	env.ssil_enabled=false
	env.ssil_radius=4.74
	env.ssil_intensity=.961
	env.ssil_sharpness=.812
	env.fog_enabled=true
	env.fog_density=.00142
	env.fog_light_color=Color("#cddfea")
	env.fog_light_energy=.764
	env.fog_sun_scatter=.22
	env.fog_aerial_perspective=.546
	env.glow_enabled=true
	env.glow_intensity=.177
	env.glow_strength=.82
	env.glow_bloom=.008
	env.glow_hdr_threshold=1.793
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled=true
	env.adjustment_saturation=.991
	env.adjustment_contrast=.991
	world.environment=env
	lights=DirectionalLight3D.new()
	add_child(lights)
	lights.shadow_enabled=true
	lights.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	lights.directional_shadow_max_distance=132.
	lights.directional_shadow_blend_splits=false
	lights.directional_shadow_split_1=.095
	lights.directional_shadow_split_2=.254
	lights.directional_shadow_split_3=.541
	lights.directional_shadow_fade_start=.823
	# Texel-scaled normal offset protects grazing faces at every shadow split.
	lights.shadow_bias=.034
	lights.shadow_normal_bias=1.74
	lights.shadow_opacity=.973
	lights.shadow_blur=.94
	lights.light_angular_distance=.45
	lights.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	lamp_group=Node3D.new()
	add_child(lamp_group)
	for li in 12:
		var lamp := OmniLight3D.new()
		lamp.light_color=Color("#ffbc77")
		lamp.light_energy=5.3
		lamp.omni_range=16.
		lamp.omni_attenuation=1.74
		lamp.light_size=.34
		lamp_group.add_child(lamp)
		lamps.append(lamp)
	for point in json("lights"):
		var x=v(point)-Vector3.UP*.283
		lamp_positions.append(x)
		var k="OBJ_%03d"%int(point[3])
		if not lamp_rows.has(k):lamp_rows[k]=[]
		lamp_rows[k].append(x)
	# Soft ambient sources for open corridors without a street fitting.
	for c in ["mufeng","zhuo_bench","boat","food_p47","gate","shiyu_front","dorm_entry","gym_down","museum","turn","mufeng_hall","mufeng_steps2"]:
		lamp_positions.append(v(world_info.cameras[c].aim)+Vector3.UP*3.3)
	set_light(0)

func set_light(i):
	time_id=i
	district_reflection.invalidate()
	var dir:Vector3=[Vector3(.89,.803,-.223),Vector3(-.706,.264,.716),Vector3(.253,.879,-.406),Vector3(.632,.512,.363)][i].normalized()
	lights.look_at(-dir)
	lights.light_color=Color(["#fff1dd","#ffc28a","#e4edf6","#c8d7e5"][i])
	lights.light_energy=[3.09,3.03,.448,.165][i]
	lights.light_angular_distance=[.57,.68,2.51,.746][i]
	lights.shadow_opacity=[.951,.939,.655,.798][i]
	var upper=Color(["#2763a8","#46669c","#8199ad","#162842"][i])
	var lower=Color(["#cadfed","#f7b47e","#d8e3ed","#4d6682"][i])
	for m in [lm[0],lm[1],ground]:
		m.set_shader_parameter("key_dir",dir)
		m.set_shader_parameter("horizon_rgb",lower)
		m.set_shader_parameter("overhead_rgb",upper)
		m.set_shader_parameter("overcast",.842 if i==2 else 0.)
		m.set_shader_parameter("night",1. if i==3 else 0.)
	for m in [lm[6],lm[7],lm[8],ornament,shoots]:
		if m:
			m.set_shader_parameter("key_dir",dir)
			m.set_shader_parameter("daylight",[1.,.737,.527,.0][i])
	sky_material.set_shader_parameter("sun_dir",dir)
	sky_material.set_shader_parameter("skydome",skylight[i])
	var curve=[Vector4(.5949,0.,1.495,0.),Vector4(.5999,-.139,1.106,1.),Vector4(.2548,0.,1.171,0.),Vector4(.605,0.,.059,0.)]
	sky_material.set_shader_parameter("sky_grade",curve[i])
	for m in [lm[0],lm[1],ground]:
		m.set_shader_parameter("glass_sky",skylight[i])
		m.set_shader_parameter("glass_curve",curve[i])
	sky_material.set_shader_parameter("zenith",upper)
	sky_material.set_shader_parameter("horizon",lower)
	sky_material.set_shader_parameter("sun_tint",lights.light_color)
	sky_material.set_shader_parameter("gray",.88 if i==2 else 0.)
	sky_material.set_shader_parameter("night",1. if i==3 else 0.)
	env.ambient_light_color=Color(["#bedaf4","#ccd4dd","#c7d7e1","#404c5c"][i])
	env.ambient_light_energy=[.626,.566,.823,.879][i]
	env.fog_light_color=Color(["#ccdfef","#eacab2","#ccdde4","#222c3b"][i])
	env.fog_density=HAZE[i]*(.566 if up_in_air else 1.)
	env.tonemap_exposure=[.946,1.09,1.103,1.691][i]
	env.glow_intensity=[.094,.178,.111,.384][i]
	env.glow_hdr_threshold=[1.756,1.323,1.899,.977][i]
	env.adjustment_saturation=[1.006,1.047,1.008,1.018][i]
	ground.set_shader_parameter("damp",.85 if i==3 else .38 if i==2 else 0.)
	lm[0].set_shader_parameter("damp",.85 if i==3 else .38 if i==2 else 0.)
	lamp_group.visible=i==3
	if field_strip:field_strip.lights(i)
	if city:city.lights(i)
	water.update_time()
	last_center=Vector3(0,2000,0)

func settings(i):
	quality=i
	district_reflection.invalidate()
	lm[0].set_shader_parameter("surface_quality",i)
	ground.set_shader_parameter("surface_quality",i)
	water.quality(i)
	lawn.quality(i)
	shoots.set_shader_parameter("radius",[.0,5.2,11.][i])
	env.ssao_enabled=false
	env.ssil_enabled=false
	env.glow_enabled=false
	lights.shadow_enabled=i>0
	env.ssr_enabled=false
	shadow_band=-1
	shadow_view(Vector3.ZERO)
	reach=[22.,34.,55.][i]
	for m in lm.slice(6,9):
		m.set_shader_parameter("reach",reach)
	get_viewport().mesh_lod_threshold=[4.2,2.8,1.6][i]
	get_viewport().scaling_3d_scale=1.
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED
	near_origin.y=10000.

func tinted_mesh(path):
	var m:ArrayMesh=load(DIR+path+".res")
	for n in m.get_surface_count():
		var code=m.surface_get_name(n)
		if code.is_empty():bad.append([path,n])
		m.surface_set_material(n,ground if code=="0" and path.begins_with("tile") else lm[int(code)])
	return m

func build_cell(row):
	var mi:=MeshInstance3D.new()
	mi.mesh=tinted_mesh(row.file)
	mi.name=row.file
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)
	var hit=null
	var section=row.file.trim_prefix("tile").trim_prefix("block").to_int()
	var architecture=section>=50000
	if Apron.active(section,apron_tiles):mi.mesh=Apron.mesh(mi.mesh)
	water.register(mi,section)
	var family=families.get(str(section),"structure" if architecture else "ground")
	var road=family=="roads"
	var visual_range={"fixture":83.,"vehicle":129.,"lamp":133.,"stairs":179.,"plinth":180.,"edge":169.,"paving":255.,"roads":305.}
	if visual_range.has(family):
		mi.visibility_range_end=visual_range[family]+mi.mesh.get_aabb().size.length()*.48
		mi.visibility_range_end_margin=6.
	elif architecture:
		mi.visibility_range_end=465.
		mi.visibility_range_end_margin=10.
	if family in ["paving","roads"] or not architecture:
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flooring=section<9000 or family in ["roads","paving","stairs","edge"]
	if section<3500:mi.set_instance_shader_parameter("grade",1.)
	if row.hit:
		hit=StaticBody3D.new()
		hit.name="Collision_"+row.file
		hit.collision_layer=1 | (32 if flooring else 128) | (64 if road else 0) | (256 if family=="structure" else 0)
		if family in ["fixture","plinth","edge","stairs"]:hit.collision_layer|=1024
		if family in ["vehicle","lamp"]:hit.collision_layer=1024
		if family in ["roads","paving"]:hit.set_meta("pavement",true)
		if architecture:hit.set_meta("family",family)
		if section>4000 and section<7000:hit.collision_layer|=512
		if section<9000:hit.collision_layer|=8192
		hit.collision_mask=0
		add_child(hit)
		var collider:=CollisionShape3D.new()
		if architecture and family in ["structure","fixture","vehicle","plinth","lamp"]:
			space.remember(section,row.file,mi.mesh.get_aabb())
		else:
			collider.shape=load(DIR+row.file+"_hit.res")
			if Apron.active(section,apron_tiles):collider.shape=Apron.shape(collider.shape)
		hit.add_child(collider)
		hit_bodies.append(hit)
	if architecture:
		blocks[section]={"kind":family,"mi":mi,"hit":hit,"collider":hit.get_child(0) if hit else null,"original":mi.mesh,"shape":hit.get_child(0).shape if hit else null}
		if hit:hit.set_meta("panel",section)

func set_activity(on:bool):
	if party!=on:district_reflection.invalidate()
	party=on
	lawn.damage(on,lm[0].get_shader_parameter("cut_ground"))
	lm[0].set_shader_parameter("open_campus",on)
	ground.set_shader_parameter("open_campus",on)
	for item in people:item.visible=not on

func add_trees():
	var count:=0
	var specimen=sh("specimen")
	ornament=specimen
	specimen.set_shader_parameter("bark",load(ART+"chinese_cedar_bark_color.jpg"))
	specimen.set_shader_parameter("bark_relief",load(ART+"chinese_cedar_bark_normal.jpg"))
	var rows=json("grove")+json("specimen")
	if city:city.verge(rows)
	for row in rows:
		var detail=row.get("detail",false)
		var all:Array[Transform3D]=[]
		plant_ids.append([])
		plant_detail_ids.append([])
		plant_instances.append([])
		plant_twigs.append([])
		if not detail:near_batches.append(plant_batches.size())
		for item in row.poses:
			var basis:=Basis(Vector3.UP,item[3])*Basis.from_scale(Vector3(item[4],item[5],item[6]))
			var t:=Transform3D(basis,v(item))
			if not detail:
				var bucket=Vector2i(floori(t.origin.x/PLANT_BIN),floori(t.origin.z/PLANT_BIN))
				if not plant_bins.has(bucket):plant_bins[bucket]=[]
				plant_bins[bucket].append(tree_trunks.size())
			plant_range.append(clampf(t.basis.y.length()*1.31,.42,1.21))
			all.append(t)
			count+=1
			tree_trunks.append(t.origin)
			trunk_poses.append([plant_batches.size(),all.size()-1])
			var tree=row.name.begins_with("tree") or row.name.contains("palm")
			var vheight=row.height if detail else item[5]*(10. if tree else 1.01)
			var spread=row.w if detail else (item[4]+item[6])*.5
			plant_info.append({"tree":tree,"height":vheight,"w":spread,"name":row.name})
			var cell=Vector2i(floori(t.origin.x/GREEN_GRID),floori(t.origin.z/GREEN_GRID))
			if not green_cells.has(cell):green_cells[cell]=[]
			green_cells[cell].append(tree_trunks.size()-1)
		index_patches(plant_batches.size(),detail,all,row.name)
		var batch=[all]
		for lod in 2:
			var m:MultiMesh=MultiMesh.new()
			m.transform_format=MultiMesh.TRANSFORM_3D
			var specimen_mesh="pinna" if row.name=="palm_detail" else "orchard"
			m.mesh=tinted_mesh(specimen_mesh+str(int(row.id))) if detail else tinted_mesh("species"+str(int(row.id)*2+lod))
			if detail:m.mesh.surface_set_material(0,specimen)
			m.instance_count=all.size()
			if lod==1:
				for i in all.size():m.set_instance_transform(i,all[i])
			else:
				m.visible_instance_count=0
			var mm:=MultiMeshInstance3D.new()
			mm.name="Trees_"+row.name+str(lod)
			mm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			if detail:
				mm.visibility_range_end=148. if row.name=="palm_detail" else 165.
				mm.visibility_range_end_margin=8.
			mm.multimesh=m
			add_child(mm)
			batch.append(m)
		batch.append(detail)
		var twigs=null
		if not detail and (row.name.begins_with("tree") or row.name.begins_with("hedge")):
			var sprig_path=DIR+"tips%d.res"%int(row.id)
			if ResourceLoader.exists(sprig_path):
				var tips=MultiMeshInstance3D.new()
				twigs=MultiMesh.new()
				twigs.transform_format=MultiMesh.TRANSFORM_3D
				twigs.mesh=load(sprig_path)
				twigs.mesh.surface_set_material(0,shoots)
				twigs.instance_count=all.size()
				twigs.visible_instance_count=0
				tips.name="LeafDetail_"+row.name
				tips.multimesh=twigs
				tips.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(tips)
		batch.append(twigs)
		plant_batches.append(batch)
	# Trunks are simple physics columns. Branches and ornamental shrubs do not block passage.
	var trunk_shape:=CylinderShape3D.new()
	trunk_shape.radius=.285
	trunk_shape.height=3.45
	var clusters={}
	var count_trees=0
	var ray_shapes={}
	for i in tree_trunks.size():
		var pos=tree_trunks[i]
		var row=plant_info[i]
		var key=Vector2i(floori(pos.x/35.),floori(pos.z/35.))
		if not clusters.has(key):
			var zone=[]
			for layer in [2,2048]:
				var tree:=StaticBody3D.new()
				tree.collision_layer=layer;tree.collision_mask=0
				tree.name=("Trunks" if layer==2 else "Foliage")+str(i)
				add_child(tree)
				zone.append(tree)
			clusters[key]=zone
		var shapes=[]
		if row.tree:
			var col=MobileSpace.PlantShape.new(clusters[key][0],i,trunk_shape,pos+Vector3.UP*1.63)
			shapes.append(col)
			count_trees+=1
		trunk_index.append(shapes[0] if not shapes.is_empty() else null)
		# The second layer responds to shots. Branches never form a wall for vehicles.
		var stem_height=row.height*(.739 if row.tree else .86)
		var stem_radius=clampf(row.w*(.263 if row.tree else .774),.183,1.29)
		for t in (2 if row.tree else 1):
			var height=stem_height if t==0 else row.height*.305
			var radius=stem_radius if t==0 else clampf(row.w*1.681,.65,3.1)
			var dimensions=Vector2i(maxi(1,roundi(height*8.)),maxi(1,roundi(radius*12.)))
			if not ray_shapes.has(dimensions):
				var shape=CylinderShape3D.new()
				shape.radius=dimensions.y/12.
				shape.height=dimensions.x/8.
				ray_shapes[dimensions]=shape
			var target=MobileSpace.PlantShape.new(clusters[key][1],i,ray_shapes[dimensions],pos+Vector3.UP*(height*.5 if t==0 else row.height*.761))
			shapes.append(target)
		plant_shapes.append(shapes)
	print("PLANTS ",count," trunk colliders ",count_trees," interactive plantings ",plant_shapes.size())

func plants_near(point:Vector3,reach_m:float):
	var result=[]
	for x in range(floori((point.x-reach_m)/GREEN_GRID),floori((point.x+reach_m)/GREEN_GRID)+1):
		for z in range(floori((point.z-reach_m)/GREEN_GRID),floori((point.z+reach_m)/GREEN_GRID)+1):
			for id in green_cells.get(Vector2i(x,z),[]):
				if not fallen_trees.has(id):result.append(id)
	return result

func plant_id(ray):
	if not ray or not (int(ray.collider.collision_layer)&(2|2048)):return -1
	var oid=ray.collider.shape_find_owner(ray.shape)
	var shape=ray.collider.shape_owner_get_owner(oid)
	return int(shape.get_meta("grove",-1)) if shape else -1

func release_tree(id:int):
	if fallen_trees.has(id) or id<0 or id>=trunk_index.size():return null
	var ref=trunk_poses[id]
	var batch=plant_batches[ref[0]]
	var t=batch[0][ref[1]]
	fallen_trees[id]=t
	var off=Transform3D(Basis.IDENTITY,Vector3(0,-1400.,0))
	batch[0][ref[1]]=off
	batch[2].set_instance_transform(ref[1],off)
	for col in plant_shapes[id]:col.disabled=true
	near_origin.y=10000.
	return [t,batch[1].mesh]

func reset_trees():
	for id in fallen_trees:
		var ref=trunk_poses[id]
		var batch=plant_batches[ref[0]]
		var t=fallen_trees[id]
		batch[0][ref[1]]=t
		batch[2].set_instance_transform(ref[1],t)
		for col in plant_shapes[id]:col.disabled=false
	if not fallen_trees.is_empty():near_origin.y=10000.
	fallen_trees.clear()
	if not dark_sites.is_empty():
		dark_sites.clear();last_center.y=5000.
		for light in lamps:light.visible=true

func is_dark(pos:Vector3):
	return dark_sites.has(pos)

func lose_light(point:Vector3,source:String):
	var candidates=lamp_rows.get(source)
	if candidates==null:return
	var closest=-1
	var best=4.997
	for i in candidates.size():
		var p=candidates[i]
		var horizontal=(p.x-point.x)*(p.x-point.x)+(p.z-point.z)*(p.z-point.z)
		if horizontal<best and absf(p.y-point.y)<(27. if source in ["OBJ_246","OBJ_247"] else 10.):
			best=horizontal;closest=i
	if closest<0:return
	var target=candidates[closest]
	if dark_sites.has(target):return
	dark_sites[target]=true
	last_center.y=5000.
	for lamp in lamps:
		if lamp.position.is_equal_approx(target):lamp.visible=false

# At 120 m above the roofs the ground used to fall outside the sun cascade.
# Keep the nearest split short on foot. Hysteresis prevents a flicker near each transition.
var shadow_band:=-1
func shadow_view(eye:Vector3):
	var band=shadow_band
	if band<0:band=0
	if eye.y>238.:band=3
	elif eye.y>128. and (band<3 or eye.y<202.):band=2
	elif eye.y>47. and (band<2 or eye.y<108.):band=1
	elif eye.y<34.:band=0
	if shadow_band==band:return
	shadow_band=band
	lights.directional_shadow_max_distance=[[34.,46.,65.,90.],[52.,73.,105.,155.],[85.,116.,162.,235.]][quality][band]
	lights.directional_shadow_split_1=[.14 if quality==2 else .19,.33,.44,.49][band]
	lights.directional_shadow_split_2=[.229,.314,.431,.474][band]
	lights.directional_shadow_split_3=[.524,.602,.689,.715][band]
	lights.directional_shadow_fade_start=.846

func recenter(where:Vector3):
	var eye=get_viewport().get_camera_3d()
	shadow_view(eye.global_position if eye else where)
	lawn.follow(self,where)
	if not party:passers.regions(where,quality)
	district_reflection.near_camera(self,where)
	if city:city.follow(where)
	if lamp_group.visible and last_center.distance_squared_to(where)>36.:
		last_center=where
		var nearby=nearby_lights(where)
		var used=0
		for pt in nearby:
			if dark_sites.has(pt):continue
			var lamp=lamps[used]
			lamp.position=pt
			lamp.visible=true
			used+=1
			if used>=lamps.size():break
		for k in range(used,lamps.size()):lamps[k].visible=false
	if near_origin.distance_squared_to(where)<6.*6.:return
	near_origin=where
	range_tree=0
	var coarse=reach*1.21+13.01
	var r_twigs=[0.,6.,12.][quality]
	var r2=r_twigs*r_twigs
	near_checks=0
	for batch_id in near_batches:
		plant_ids[batch_id].clear()
		plant_detail_ids[batch_id].clear()
	for x in range(floori((where.x-coarse)/PLANT_BIN),floori((where.x+coarse)/PLANT_BIN)+1):
		var dx=where.x-clampf(where.x,x*PLANT_BIN,(x+1)*PLANT_BIN)
		for z in range(floori((where.z-coarse)/PLANT_BIN),floori((where.z+coarse)/PLANT_BIN)+1):
			var dz=where.z-clampf(where.z,z*PLANT_BIN,(z+1)*PLANT_BIN)
			if dx*dx+dz*dz>coarse*coarse:continue
			var list=plant_bins.get(Vector2i(x,z))
			if list==null:continue
			for idx in list:
				var d2=where.distance_squared_to(tree_trunks[idx])
				var radius=reach*plant_range[idx]+13.
				near_checks+=1
				if d2>=radius*radius or fallen_trees.has(idx):continue
				var ref=trunk_poses[idx]
				plant_ids[ref[0]].append(ref[1])
				if d2<r2:plant_detail_ids[ref[0]].append(ref[1])
	for batch_id in near_batches:
		var batch=plant_batches[batch_id]
		var list=plant_ids[batch_id]
		var specks=plant_detail_ids[batch_id]
		range_tree+=list.size()
		assign_patches(batch_id,batch[1],batch[0],list)
		if batch[4]:update_instances(batch[4],batch[0],specks,plant_twigs[batch_id])

func update_instances(mesh:MultiMesh,all,list,active,ordered:=false):
	if not ordered:list.sort()
	var count=list.size()
	active.resize(count)
	for i in count:
		var id=list[i]
		if active[i]==id:continue
		mesh.set_instance_transform(i,all[id])
		active[i]=id
	if mesh.visible_instance_count!=count:mesh.visible_instance_count=count

func cast(origin:Vector3,target:Vector3,mask:int=1,skip=[]):
	space.ray(origin,target,mask)
	var ray:=PhysicsRayQueryParameters3D.create(origin,target,mask,skip)
	ray.hit_back_faces=true
	return get_world_3d().direct_space_state.intersect_ray(ray)

func build():
	space.world=self
	var t=Time.get_ticks_msec()
	world_info=json("places")
	families=json("families")
	apron_tiles=Apron.tile_range(json("fracture").groups)
	palette();atmosphere()
	add_child(water);water.start(self)
	build_horizon()
	for file in ["site_data","architecture_data"]:
		for row in json(file):
			if file=="site_data" and outskirts:
				var part=int(row.file.trim_prefix("tile"))
				if part>=4000 and part<7000:continue
				if part>19000 and part<21000:continue
			build_cell(row)
	print("WORLD ",Time.get_ticks_msec()-t," ms, ",blocks.size()," fracture tiles, ",bad.size()," missing surfaces")
	add_trees()
	add_child(passers)
	passers.build(self)
	people.append(passers)
	settings(1)
	print("WORLD_READY ",Time.get_ticks_msec()-t," ms")

func follow_target(eye:Vector3,target:Vector3,mode:int):
	if up_in_air!=(mode==4):
		up_in_air=mode==4
		env.fog_density=HAZE[time_id]*(.566 if up_in_air else 1.)
	var r=[.871,1.74,2.135,1.643,4.16][mode]
	var focus=Vector4(target.x,target.y,target.z,r)
	for m in [lm[6],lm[7],ornament,shoots]:
		m.set_shader_parameter("view_eye",eye)
		m.set_shader_parameter("view_target",focus)

func build_horizon():
	city=preload("res://code/city.gd").new()
	add_child(city)
	city.build(self)
	outskirts=city.mat
	field_strip=preload("res://code/airfield.gd").new()
	add_child(field_strip)
	field_strip.build(self)


# Split only full-detail foliage. Far cards, collision identities and break
# events keep using the original instance indices. A patch is a culling unit,
# not a new LOD. Each camera and each cascade tests its own bounds.
var patch_meta=[]
var patch_live={}
var patch_idle={}
const CELL_WIDTH=82.
func index_patches(batch_id:int,detailed:bool,origin:Array[Transform3D],label:String):
	# Edge-on cards, small potted groups and individually modelled trees stay in their own draw.
	var canopy=label.begins_with("tree") or label.contains("palm")
	var dense=label.begins_with("hedge") or label.begins_with("vine")
	if detailed or origin.size()<10 or not (canopy or dense):
		patch_meta.append(null)
		return
	var group:Array[Vector2i]=[]
	var counts={}
	for pos in origin:
		var key=Vector2i(floori(pos.origin.x/CELL_WIDTH),floori(pos.origin.z/CELL_WIDTH))
		group.append(key)
		counts[key]=counts.get(key,0)+1
	var max_count=1
	for count in counts.values():max_count=maxi(max_count,count)
	patch_meta.append([group,max_count])
	patch_idle[batch_id]=[]
	patch_live[batch_id]={}

func reserve_patch(batch_id:int,source:MultiMesh,cap:int):
	if not patch_idle[batch_id].is_empty():
		return patch_idle[batch_id].pop_back()
	var mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=source.mesh
	mesh.instance_count=cap
	mesh.visible_instance_count=0
	var inst=MultiMeshInstance3D.new()
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	inst.multimesh=mesh
	inst.visible=false
	# Maximum crown expansion in trees.gdshader is 16.7%, plus wind.
	inst.extra_cull_margin=3.6
	add_child(inst)
	return [inst,mesh,[]]

func assign_patches(batch_id:int,source:MultiMesh,poses,ids):
	var memo=patch_meta[batch_id]
	if memo==null:
		update_instances(source,poses,ids,plant_instances[batch_id])
		return
	var live=patch_live[batch_id]
	var by_cell={}
	var cells=memo[0]
	for idx in ids:
		var cell=cells[idx]
		var cohort=by_cell.get(cell)
		if cohort==null:
			cohort=[]
			by_cell[cell]=cohort
		cohort.append(idx)
	for key in live.keys():
		if by_cell.has(key):continue
		var old=live[key]
		old[0].visible=false
		patch_idle[batch_id].append(old)
		live.erase(key)
	for key in by_cell:
		if not live.has(key):live[key]=reserve_patch(batch_id,source,memo[1])
		var part=live[key]
		var group=by_cell[key]
		group.sort()
		if part[2]!=group:
			update_instances(part[1],poses,group,part[2],true)
			var bounds: AABB=part[1].mesh.get_aabb()
			var box:AABB=poses[group[0]]*bounds
			for i in range(1,group.size()):box=box.merge(poses[group[i]]*bounds)
			part[0].custom_aabb=box
		if not part[0].visible:part[0].visible=true

# Night lighting selects the same 12 closest fixtures. Build its immutable
# index lazily, including the city after its lamp positions are available.
var light_spatial={}
const LIGHT_CELL=96.
func nearby_lights(where:Vector3):
	if light_spatial.is_empty():
		var sources=[lamp_positions]
		if city:sources.append(city.citylights)
		for source in sources:
			for pos in source:
				var key=Vector2i(floori(pos.x/LIGHT_CELL),floori(pos.z/LIGHT_CELL))
				if not light_spatial.has(key):light_spatial[key]=[]
				light_spatial[key].append(pos)
	var origin=Vector2i(floori(where.x/LIGHT_CELL),floori(where.z/LIGHT_CELL))
	var dist2=LIGHT_CELL*LIGHT_CELL
	var points=[]
	for x in range(origin.x-1,origin.x+2):
		for z in range(origin.y-1,origin.y+2):
			for p in light_spatial.get(Vector2i(x,z),[]):
				if not dark_sites.has(p) and p.distance_squared_to(where)<dist2:points.append(p)
	if points.size()<lamps.size():
		# Sparse outskirts keep the original unbounded campus fallback.
		points=lamp_positions.duplicate()
		for x in range(origin.x-1,origin.x+2):
			for z in range(origin.y-1,origin.y+2):
				for p in light_spatial.get(Vector2i(x,z),[]):
					if p.distance_squared_to(where)<dist2 and not p in lamp_positions:points.append(p)
	points.sort_custom(func(a,b):return a.distance_squared_to(where)<b.distance_squared_to(where))
	return points

var sight=JavaScriptBridge.get_interface("xitVisibility")
var disabled_walls={}
var hidden_in_view={}
func open_view(tile:int):
	if not sight or disabled_walls.has(tile):return
	disabled_walls[tile]=true
	sight.damaged(tile)
	if hidden_in_view.has(tile):
		blocks[tile].mi.layers=1
		hidden_in_view.erase(tile)

func original_view():
	if not sight:return
	disabled_walls.clear()
	sight.restore()

func visible_world(cam:Camera3D):
	if not sight:return
	space.view(cam.global_position)
	var basis=cam.get_camera_transform()
	var o=basis.origin
	var r=basis.basis.x
	var u=basis.basis.y
	var f=-basis.basis.z
	var p=cam.get_camera_projection()
	var lens=rad_to_deg(2.*atan(1./p.y.y))
	var changes=sight.cast(o.x,o.y,o.z,r.x,r.y,r.z,u.x,u.y,u.z,f.x,f.y,f.z,lens,p.y.y/p.x.x)
	if not changes or changes=="":return
	for value in changes.split(",",false):
		var id=int(value)
		var tile=absi(id)
		if not blocks.has(tile):continue
		var mi=blocks[tile].mi
		if id<0 and mi.layers==1:
			mi.layers=1<<18
			hidden_in_view[tile]=true
		elif id>0 and hidden_in_view.has(tile):
			mi.layers=1
			hidden_in_view.erase(tile)
