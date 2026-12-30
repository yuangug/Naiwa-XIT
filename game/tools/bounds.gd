extends SceneTree
const Apron=preload("res://code/city_apron.gd")
func _initialize():
 var rows=JSON.parse_string(FileAccess.get_file_as_string("res://campus/architecture_data.json"))
 var apron=Apron.tile_range(JSON.parse_string(FileAccess.get_file_as_string("res://campus/fracture.json")).groups)
 var data=[]
 for row in rows:
  var key=int(row.file.trim_prefix("block"))
  if Apron.active(key,apron):continue
  var mesh=load("res://campus/"+row.file+".res")
  var box=mesh.get_aabb()
  var center=box.get_center()
  var size=box.size
  var mats=[]
  var draws=0
  for i in mesh.get_surface_count():
   mats.append(mesh.surface_get_name(i))
   draws+=mesh.surface_get_array_index_len(i)/3
  data.append([key,center.x,center.y,center.z,size.x*.5,size.y*.5,size.z*.5,mats,draws])
 var f=FileAccess.open(OS.get_environment("TEMP")+"/xitweb-1228/validation/visible.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(data))
 f.close()
 print("Visible tiles: ",data.size());quit()
