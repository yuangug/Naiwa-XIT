extends Node
const Cast=preload("res://code/br_fieldview.gd")
const Formats=preload("res://code/br_modes.gd")
var stage
var clothes
var person
var library
var last=-1
var facing=-.25
var spin=false
var side=-2
var tex
func setup(g):
	library=g.campus.passers
	stage=SubViewport.new();stage.size=Vector2i(544,600) if not g.battle.phone else Vector2i(408,450)
	stage.own_world_3d=true;stage.transparent_bg=true
	stage.msaa_3d=Viewport.MSAA_DISABLED if g.battle.phone or OS.has_feature("web") else Viewport.MSAA_4X
	stage.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(stage)
	tex=stage.get_texture()
	var camera=Camera3D.new();stage.add_child(camera)
	camera.position=Vector3(0.,1.36,2.35)
	camera.fov=40.
	camera.look_at(Vector3(.0,1.04,.0))
	var env=Environment.new();camera.environment=env
	env.background_mode=Environment.BG_COLOR;env.background_color=Color(0.,0.,0.,0.)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#dce5ff");env.ambient_light_energy=.61
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	for setup_light in [[-.61,.68,1.02,"#ffe3c1"],[-.32,-2.23,1.45,"#a4e5fc"],[.11,-.18,.26,"#eff7ff"]]:
		var light=DirectionalLight3D.new();stage.add_child(light)
		light.rotation=Vector3(setup_light[0],setup_light[1],0.)
		light.light_energy=setup_light[2];light.light_color=Color(setup_light[3])
	clothes=Cast.new();stage.add_child(clothes)
	clothes.dark=clothes.paint("#23282b",.56,.28);clothes.cloth=clothes.paint("#354440",.94,.0)
func rotate_by(amount):
	facing+=amount*.009
	spin=false
func frame(skin,dt,now):
	if library.library.is_empty():return
	var battle=get_parent()
	var layout=battle.mode
	var seat=battle.seat
	if battle.net.joined and battle.net.people.size()>battle.net.slot:seat=int(battle.net.people[battle.net.slot][0])
	var team=seat/Formats.SIZE[layout] if Formats.SIZE[layout]>1 else -1
	if skin!=last or team!=side:
		if person:person.queue_free()
		side=team;last=skin
		person=Cast.Actor.new();clothes.add_child(person)
		clothes.sim={teams=team>=0,roster=[maxi(team,0)]}
		clothes.dress(person,library,skin,0)
		stage.get_camera_3d().fov=46. if skin==9 else 50. if skin==10 else 43.
		person.position.y=(1.81 if skin==10 else 1.76)-person.peak
		facing=-.28
	if spin:facing+=dt*.83
	person.rotation.y=facing+sin(now*.83)*.046
	person.posture(now,.0,.0)
	clothes.animate_extra(person,now,false)
