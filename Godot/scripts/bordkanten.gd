extends RefCounted
## Tools/bordsteine.py schneidet vorab die Fahrbahnflächen aus den Bordsteinen.
## Die Quellindizes bleiben für bestehende Sonderkorrekturen unverändert.
const PLAN := preload("res://strecke/bordsteine.json")


static func schneide(id: String, felder: Array) -> int:
	var p: PackedVector3Array = felder[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = felder[Mesh.ARRAY_INDEX]
	var anzahl := 0
	var entfernen := {}
	for zeile:Array in preload("res://scripts/strassenprofil.gd").daten.reste.get(id,[]):
		var i:=int(zeile[0])*6
		if i+5>=p.size() or Vector2(p[i].x,p[i].z).distance_to(Vector2(zeile[1],zeile[3]))>0.004: continue
		entfernen[i]=true
		for j in range(1,6): p[i+j]=p[i]
		anzahl+=1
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
	# Am Danziger Platz überlagert eine ehemalige, quer verlaufende
	# Einfassung die Fußgängerfurt vor dem Ampelmast. Die echte Längskante
	# bleibt erhalten. Nur das vermessene Stück bis zum Inselanfang entfernen.
	if id == "S_N2_P1":
		for i in range(0,p.size()-5,6):
			var von := p[i]
			var bis := p[i+1]
			if minf(von.z,bis.z)<814.82 or maxf(von.z,bis.z)>820.38:
				continue
			if absf(von.x+988.50-0.046*(von.z-814.85))>0.035 or absf(bis.x+988.50-0.046*(bis.z-814.85))>0.035:
				continue
			for j in range(1,6):
				p[i+j] = von
			anzahl += 1
	for zeile: Array in PLAN.data.get(id,[]):
		# Je sechs Ecken: Unterkante, Oberkante und hintere Oberkante.
		var start := int(zeile[0])*6
		if entfernen.has(start) or start+5>=p.size():
			continue
		var a := Vector3(zeile[1],zeile[2],zeile[3])
		var b := Vector3(zeile[4],zeile[5],zeile[6])
		if Vector2(p[start].x,p[start].z).distance_to(Vector2(a.x,a.z))>0.004:
			continue
		if Vector2(p[start+1].x,p[start+1].z).distance_to(Vector2(b.x,b.z))>0.004:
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
	# Die senkrechte Vorderkante zwei Zentimeter unter der Deckfläche abfasen.
	for i in range(0,p.size()-5,6):
		if p[i].distance_to(p[i+1])<0.025 or p[i+2].y-p[i].y<0.05: continue
		# Ein ausgeschnittenes Teilstück hat eventuell keinen Deckel mehr.
		# Nur bei intaktem Indexsatz zwei zusätzliche Ecken für die Fase anlegen.
		if idx.size() < i*2+12 or idx[i*2+6] != i+2 or idx[i*2+7] != i+5:
			continue
		var ix:=p.size()
		for j in 2:
			var oben:=p[i+2+j]
			p.append(oben.move_toward(p[i+4+j],0.025))
			p[i+2+j].y-=0.02
		for k in range(i*2+6,i*2+12):
			if idx[k] in [i+2,i+3]:
				idx[k]=ix+idx[k]-i-2
		idx.append_array(PackedInt32Array([i+2,ix+1,i+3,i+2,ix,ix+1]))
		anzahl+=1
	felder[Mesh.ARRAY_VERTEX] = p
	felder[Mesh.ARRAY_INDEX] = idx
	return anzahl


static func aus_paket(id: String, original: Mesh) -> Mesh:
	var felder := original.surface_get_arrays(0)
	if schneide(id,felder)==0:
		return original
	var neu := ArrayMesh.new()
	neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,felder)
	return neu
