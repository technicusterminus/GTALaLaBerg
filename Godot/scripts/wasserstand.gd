extends RefCounted

# Nur die Wasserdreiecke der Stadt lesen, unabhängig vom Zeitpunkt des Render-Streamings.
var raster := {}

func _init() -> void:
	var daten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/sektoren.json"))
	for s in daten.sektoren:
		var datei: FileAccess
		var offset := 0
		for a in s.abschnitte:
			if a.a=="Water":
				if datei==null:
					datei=FileAccess.open("res://daten/sektoren/%s.msh"%s.id,FileAccess.READ)
				datei.seek(offset)
				var v := datei.get_buffer(int(a.v)*12).to_float32_array()
				var idx := datei.get_buffer(int(a.i)*4).to_int32_array()
				for i in range(0,idx.size(),3):
					var punkte := PackedVector3Array()
					for j in 3:
						var k := idx[i+j]*3
						punkte.append(Vector3(v[k],v[k+1],v[k+2]))
					var rect := Rect2(Vector2(punkte[0].x,punkte[0].z),Vector2.ZERO)
					for p in punkte:
						rect=rect.expand(Vector2(p.x,p.z))
					for x in range(floori(rect.position.x/16),floori(rect.end.x/16)+1):
						for z in range(floori(rect.position.y/16),floori(rect.end.y/16)+1):
							var feld := Vector2i(x,z)
							if not raster.has(feld): raster[feld]=[]
							raster[feld].append(punkte)
			offset+=int(a.v)*(20 if a.get("uv",false) else 12)+int(a.i)*4

func pegel(pos: Vector3) -> float:
	var p := Vector2(pos.x,pos.z)
	var feld := Vector2i((p/16.0).floor())
	if not raster.has(feld): return -INF
	for tri: PackedVector3Array in raster[feld]:
		var a := Vector2(tri[0].x,tri[0].z)
		var b := Vector2(tri[1].x,tri[1].z)
		var c := Vector2(tri[2].x,tri[2].z)
		var d1 := (b-a).cross(p-a)
		var d2 := (c-b).cross(p-b)
		var d3 := (a-c).cross(p-c)
		if minf(d1,minf(d2,d3))>=-0.00001 or maxf(d1,maxf(d2,d3))<=0.00001:
			var n := (tri[1]-tri[0]).cross(tri[2]-tri[0])
			if absf(n.y)>0.00001:
				return tri[0].y-(n.x*(pos.x-a.x)+n.z*(pos.z-a.y))/n.y
	return -INF
