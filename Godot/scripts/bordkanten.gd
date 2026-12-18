extends RefCounted
## Tools/bordsteine.py schneidet vorab die Fahrbahnflächen aus den Bordsteinen.
## Die Quellindizes bleiben für bestehende Sonderkorrekturen unverändert.
const PLAN := preload("res://strecke/bordsteine.json")


static func schneide(id: String, felder: Array) -> int:
	var p: PackedVector3Array = felder[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = felder[Mesh.ARRAY_INDEX]
	var anzahl := 0
	var vorhanden := PackedByteArray()
	# Quer stehendes Endstück am Knick vor den Garagen. Anhand beider
	# Endpunkte erkennen, auch wenn sich die Exportreihenfolge ändert.
	if id == "S_N4_N1":
		for i in range(0,p.size()-5,6):
			if Vector2(p[i].x,p[i].z).distance_squared_to(Vector2(-1651.77,-38.18)) > 0.0001:
				continue
			if Vector2(p[i+1].x,p[i+1].z).distance_squared_to(Vector2(-1652.10,-37.10)) > 0.0001:
				continue
			for j in range(1,6):
				p[i+j] = p[i]
			anzahl += 1
			break
	for zeile: Array in PLAN.data.get(id,[]):
		# Je sechs Ecken: Unterkante, Oberkante und hintere Oberkante.
		var start := int(zeile[0])*6
		if start+5>=p.size():
			continue
		var a := Vector3(zeile[1],zeile[2],zeile[3])
		var b := Vector3(zeile[4],zeile[5],zeile[6])
		if p[start].distance_to(a)>0.003:
			continue
		if p[start+1].distance_to(b)>0.003:
			continue
		anzahl+=1
		if zeile.size()==7:
			# Leere Intervalle zu einer Linie zusammenziehen. So bleiben
			# Dreiecksnummern und Ausschnitte anderer Straßenkorrekturen stabil.
			for i in [0,2,4]:
				p[start+i] = p[start]
				p[start+i+1] = p[start]
			continue
		if zeile.size()>9:
			# Nie bereits entfernte Dreiecke am anderen Ende wieder einsetzen.
			if vorhanden.is_empty():
				vorhanden.resize(p.size())
				for index in idx:
					vorhanden[index] = 1
			if vorhanden[start] and vorhanden[start+5]:
				for j in range(9,zeile.size(),2):
					var s := p.size()
					for i in [0,2,4]:
						p.append(p[start+i].lerp(p[start+i+1],zeile[j]))
						p.append(p[start+i].lerp(p[start+i+1],zeile[j+1]))
					idx.append_array(PackedInt32Array([s,s+3,s+1,s,s+2,s+3,s+2,s+5,s+3,s+2,s+4,s+5]))
		for i in [0,2,4]:
			var links := p[start+i]
			var rechts := p[start+i+1]
			p[start+i] = links.lerp(rechts,zeile[7])
			p[start+i+1] = links.lerp(rechts,zeile[8])
	felder[Mesh.ARRAY_VERTEX] = p
	felder[Mesh.ARRAY_INDEX] = idx
	return anzahl


static func aus_paket(id: String, original: Mesh) -> Mesh:
	if not PLAN.data.has(id):
		return original
	var felder := original.surface_get_arrays(0)
	if schneide(id,felder)==0:
		return original
	var neu := ArrayMesh.new()
	neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,felder)
	return neu
