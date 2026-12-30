extends RefCounted
# One metre per texel. Gravel shading and the ragged edge are evaluated in world
# coordinates in the terrain shader, independently of the footprint grid.
const CORNER=Vector2(704.,448.)
const WIDTH=1536
const HEIGHT=864
var surface:Image
var gpu:ImageTexture
var changed=false
var stamps=0
var world
func init(w):
	world=w
	surface=Image.create(WIDTH,HEIGHT,false,Image.FORMAT_R8)
	gpu=ImageTexture.create_from_image(surface)
	world.lm[0].set_shader_parameter("cut_ground",gpu)
	world.ground.set_shader_parameter("cut_ground",gpu)

func record(where:Vector3,radius:float,depth:float):
	var center=Vector2(where.x,where.z)+CORNER
	var ix=maxi(0,floori(center.x-radius-1.))
	var iz=maxi(0,floori(center.y-radius-1.))
	var x1=mini(WIDTH,ceili(center.x+radius+1.))
	var z1=mini(HEIGHT,ceili(center.y+radius+1.))
	for z in range(iz,z1):
		for x in range(ix,x1):
			var d=(Vector2(float(x)+.5,float(z)+.5)-center).length()
			var strength=clampf((radius-d)*.61,0.,1.)*depth
			if strength>.0 and strength>surface.get_pixel(x,z).r:
				surface.set_pixel(x,z,Color(strength,0.,0.))
				changed=true
	stamps+=1

func stamp(at:Vector3,rad:float,ids,atlas,blade:bool):
	var max_radius=0.
	for k in ids:
		if atlas.category[k] not in [2,5]:continue
		var pos=atlas.box_centers[k]
		var size=atlas.half[k]
		var distance=Vector2(at.x-pos.x,at.z-pos.z).length()
		max_radius=maxf(max_radius,distance+minf(1.9,Vector2(size.x,size.z).length()))
	var level=world.cast(at+Vector3.UP*.39,at+Vector3.DOWN*maxf(2.87,rad+.89),8192)
	if not level:return
	var above=absf(at.y-level.position.y)
	if max_radius>.0:
		record(at,clampf(max_radius+.93,2.05,rad*.84+2.35),.67)
	if not blade and above<rad*.863:
		record(at,maxf(1.69,rad*.876-above*.422),1.)

func tick():
	if changed:
		gpu.update(surface)
		changed=false

func reset():
	if stamps:
		surface.fill(Color.BLACK)
		gpu.update(surface)
		changed=false
		stamps=0
