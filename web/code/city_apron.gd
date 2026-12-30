extends RefCounted
# The removable Gate 1 photo platform in I was 99.11 × 27.46 m. Only the original
# entrance tiles are resized, without editing the approved campus or any gate architecture.
const OFFSET=Vector3(67.432,0.,160.325)
const U=Vector3(.82214404,0.,-.56927952)
const V=Vector3(-.56927952,0.,-.82214404)
const ACROSS=.478
const DEPTH=.207
# Measured in the same rotated frame as the apron and the Haixiang Road connector.
# Grade the intact mesh, collider and loose pieces together.
const RUN_SLOPE=.029
const OUTSET=-8.45
const LIFT=.0856
static func point(x:Vector3):
	var rel=x-OFFSET
	var run=(rel.dot(V)+8.095)*DEPTH
	return OFFSET+U*(rel.dot(U)*ACROSS-4.83)+V*(run+OUTSET)+Vector3.UP*(x.y+LIFT+run*RUN_SLOPE)
static func normal(x:Vector3):
	return (U*(x.dot(U)/ACROSS)+V*(x.dot(V)/DEPTH-RUN_SLOPE*x.y)+Vector3.UP*x.y).normalized()
static func positions(arr:PackedVector3Array):
	for j in arr.size():arr[j]=point(arr[j])
	return arr
static func adjust(a):
	a[Mesh.ARRAY_VERTEX]=positions(a[Mesh.ARRAY_VERTEX])
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	for j in n.size():n[j]=normal(n[j])
	a[Mesh.ARRAY_NORMAL]=n
static func shape(old):
	var s=ConcavePolygonShape3D.new()
	s.backface_collision=old.backface_collision
	s.set_faces(positions(old.get_faces()))
	return s
static func mesh(old):
	var out=ArrayMesh.new()
	for j in old.get_surface_count():
		var a=old.surface_get_arrays(j)
		adjust(a)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		out.surface_set_material(j,old.surface_get_material(j))
	return out
# Full atlas partitions reassign tile numbers whenever any preceding building grows.
# Resolve once per world, then use the same interval for scenery, physics and fractured faces.
const GROUP_ID="OBJ_051"
static func tile_range(groups:Array) -> Vector2i:
	for group in groups:
		if group.id==GROUP_ID and group.title=="广场前坪" and int(group.tiles)>0:
			var first=int(group.first_tile)
			return Vector2i(first,first+int(group.tiles))
	push_error("Gate 1 apron is missing from the fracture atlas")
	return Vector2i.ZERO
static func active(section:int,tiles:Vector2i) -> bool:
	return section>=tiles.x and section<tiles.y
static func pool(group,centers,extents):
	var l=Vector3.INF
	var hi=-Vector3.INF
	var slope=V+Vector3.UP*RUN_SLOPE
	var ex=(U*U.x*ACROSS+slope*V.x*DEPTH).abs()
	var ez=(U*U.z*ACROSS+slope*V.z*DEPTH).abs()
	for i in range(group.first,group.first+group.count):
		centers[i]=point(centers[i])
		var e=extents[i]
		extents[i]=ex*e.x+ez*e.z+Vector3.UP*e.y
		l=l.min(centers[i]-extents[i])
		hi=hi.max(centers[i]+extents[i])
	group.lo=[l.x,l.y,l.z];group.hi=[hi.x,hi.y,hi.z]
