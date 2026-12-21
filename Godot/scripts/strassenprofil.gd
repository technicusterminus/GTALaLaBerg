extends RefCounted
static var daten:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/strassenprofil.json"))
static var raster := {}

static func vorbereiten(e:Dictionary) -> void:
	var aus: Array=daten.frei.get(e.id,[[],[]])
	for k in 2:
		var name := "baeume" if k==0 else "hecken"
		var liste: Array=e.get(name,[])
		for i in range(aus[k].size()-1,-1,-1):
			var index := int(aus[k][i])
			if index<liste.size(): liste.remove_at(index)
	var zellen := {}
	for p:Array in daten.hoehen.get(e.id,[]):
		var key := Vector2i(roundi(p[0]*100),roundi(p[2]*100))
		zellen[key]=Vector2(p[1],p[3])
	# Entfallene Fahrbahnecken dürfen den Kollisionsboden unter dem
	# Uferweg nicht anheben. Die neuen Punkte folgen bereits dem Gelände.
	var wege: Dictionary = preload("res://scripts/weganschluss.gd").daten
	if wege.has(e.id):
		var frei: PackedInt32Array = wege[e.id].ohne_profil
		for i in range(0,frei.size(),2):
			zellen.erase(Vector2i(frei[i],frei[i+1]))
	if not zellen.is_empty(): raster[e.id]=zellen

static func runde(id:String,v:PackedVector3Array) -> bool:
	if not raster.has(id):return false
	var z:Dictionary=raster[id]
	var getroffen := false
	for i in v.size():
		var p := v[i]
		var key := Vector2i(roundi(p.x*100),roundi(p.z*100))
		if z.has(key):
			var y:Vector2=z[key]
			if absf(p.y-y.x)<0.24:
				v[i].y+=y.y
				getroffen=true
	return getroffen

static func netz(id:String,alt:Mesh) -> Mesh:
	if not raster.has(id):return alt
	var a := alt.surface_get_arrays(0)
	if not runde(id,a[Mesh.ARRAY_VERTEX]):return alt
	var neu := ArrayMesh.new()
	neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return neu

static func formen(id:String,paket:Resource) -> Array:
	var alt:Array=paket.get_meta("formen")
	if not raster.has(id):return alt
	var neu := []
	for form:ConcavePolygonShape3D in alt:
		var v := form.get_faces()
		if runde(id,v):
			var glatt := ConcavePolygonShape3D.new()
			glatt.backface_collision=form.backface_collision
			glatt.set_faces(v)
			neu.append(glatt)
		else: neu.append(form)
	return neu
