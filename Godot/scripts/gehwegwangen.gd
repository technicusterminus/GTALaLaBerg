extends RefCounted
## Verwaiste Seitenwände von Gehwegen standen als dünne Platten quer auf der Fahrbahn und
## hielten auch Wagen auf. Tools/gehwegwangen.py bestimmt sie vorab. Hier werden sie in
## Sichtnetz und Kollision auf das Stück gekürzt, das neben der Fahrbahn stehen bleibt.
const PLAN := preload("res://strecke/gehwegwangen.json")
## Fundstellen in den gebackenen Paketen (pruefung/gehwegwangen.gd -- --schreibe): je Abschnitt
## die Dreiecksnummern, je Kollisionsform Paare aus Dreieck und laufender Nummer im Plan.
const STELLEN := preload("res://strecke/gehwegwangen_pakete.json")


static func _cm(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x * 100.0), roundi(z * 100.0))


## Kürzt ein senkrechtes Dreieck. rest: Höhenunterschied von a nach b, dann Anfang und Ende
## des bleibenden Stücks (0 bis 1). Ohne Stück schrumpft es auf einen Punkt.
static func _kuerze(ecken: PackedVector3Array, a: Vector2i, b: Vector2i, rest: Array) -> PackedVector3Array:
	if rest.size() < 3:
		return PackedVector3Array([ecken[0], ecken[0], ecken[0]])
	var am_anfang: Array[bool] = []
	for e in ecken:
		var ort := _cm(e.x, e.z)
		am_anfang.append(ort.distance_squared_to(a) < ort.distance_squared_to(b))
	var weg := Vector3((b.x - a.x) / 100.0, float(rest[0]), (b.y - a.y) / 100.0)
	var neu := PackedVector3Array()
	for i in 3:
		neu.append(ecken[i] + weg * (float(rest[1]) if am_anfang[i] else float(rest[2]) - 1.0))
	return neu


## Liegen alle drei Ecken an den Enden a und b (auf 3 cm)?
static func _passt(p: PackedVector3Array, idx: PackedInt32Array, i: int, a: Vector2i, b: Vector2i) -> bool:
	for j in 3:
		var e := p[idx[i + j]]
		var ort := _cm(e.x, e.z)
		if ort.distance_squared_to(a) > 9 and ort.distance_squared_to(b) > 9:
			return false
	return true


## Sichtnetz eines Abschnitts. Die Nummern gelten für das Rohnetz. In gebackenen Netzen fehlen
## ausgeschnittene Dreiecke, die Reihenfolge bleibt: ab der letzten Verschiebung rückwärts suchen.
## stellen: bekannte Dreiecksnummern (-1 fehlt); fund nimmt die gefundenen auf.
static func schneide(id: String, abschnitt: int, felder: Array, stellen: Array = [], fund: Array = []) -> int:
	var zeilen: Array = PLAN.data.get(id, {}).get(str(abschnitt), [])
	if zeilen.is_empty():
		return 0
	var p: PackedVector3Array = felder[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = felder[Mesh.ARRAY_INDEX]
	var uv: Variant = felder[Mesh.ARRAY_TEX_UV]
	var uv2: Variant = felder[Mesh.ARRAY_TEX_UV2]
	var anzahl := 0
	var versatz := 0
	var letztes := -1
	var bekannt := stellen.size() == zeilen.size()
	for k in zeilen.size():
		var z: Array = zeilen[k]
		var a := _cm(z[1], z[2])
		var b := _cm(z[3], z[4])
		var nr := int(stellen[k]) if bekannt else mini(int(z[0]) - versatz, idx.size() / 3 - 1)
		if bekannt:
			if nr < 0 or nr * 3 + 2 >= idx.size() or not _passt(p, idx, nr * 3, a, b):
				continue
		else:
			while nr > letztes and not _passt(p, idx, nr * 3, a, b):
				nr -= 1
			fund.append(nr if nr > letztes else -1)
			if nr <= letztes:
				continue  # diese Wand ist im Netz schon ausgeschnitten
		versatz = int(z[0]) - nr
		letztes = nr
		var i := nr * 3
		var ecken := PackedVector3Array([p[idx[i]], p[idx[i + 1]], p[idx[i + 2]]])
		anzahl += 1
		var neu := _kuerze(ecken, a, b, z.slice(5))
		for j in 3:
			if uv is PackedVector2Array: uv.append(uv[idx[i + j]])
			if uv2 is PackedVector2Array: uv2.append(uv2[idx[i + j]])
			idx[i + j] = p.size()
			p.append(neu[j])
	felder[Mesh.ARRAY_VERTEX] = p
	felder[Mesh.ARRAY_INDEX] = idx
	felder[Mesh.ARRAY_TEX_UV] = uv
	felder[Mesh.ARRAY_TEX_UV2] = uv2
	return anzahl


static func netz(id: String, abschnitt: int, alt: Mesh) -> Mesh:
	if not PLAN.data.get(id, {}).has(str(abschnitt)):
		return alt
	var felder := alt.surface_get_arrays(0)
	if schneide(id, abschnitt, felder, STELLEN.data.get(id, {}).get("netz", {}).get(str(abschnitt), [])) == 0:
		return alt
	felder[Mesh.ARRAY_NORMAL] = null if felder[Mesh.ARRAY_NORMAL] == null \
			or felder[Mesh.ARRAY_NORMAL].size() != felder[Mesh.ARRAY_VERTEX].size() else felder[Mesh.ARRAY_NORMAL]
	var neu := ArrayMesh.new()
	neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
	return neu


## Kollision (je drei Ecken ein Dreieck): Zuordnung über die beiden Enden der Wand.
static func flaechen(id: String, ecken: PackedVector3Array, fund: Array = []) -> int:
	var plan := {}
	var nummer := -1
	for liste: Array in PLAN.data.get(id, {}).values():
		for z: Array in liste:
			nummer += 1
			var a := _cm(z[1], z[2])
			var b := _cm(z[3], z[4])
			for anfang: Vector2i in [a, b]:
				# Eine Rundungsstelle Spiel: Enden derselben Wand weichen bis 1 cm ab.
				for x in range(-1, 2):
					for y in range(-1, 2):
						var stelle := anfang + Vector2i(x, y)
						if not plan.has(stelle):
							plan[stelle] = []
						plan[stelle].append([a, b, z.slice(5), nummer])
	if plan.is_empty():
		return 0
	var anzahl := 0
	for i in range(0, ecken.size() - 2, 3):
		var eins := Vector2i(roundi(ecken[i].x * 100.0), roundi(ecken[i].z * 100.0))
		if not plan.has(eins):
			continue
		var zwei := _cm(ecken[i + 1].x, ecken[i + 1].z)
		var drei := _cm(ecken[i + 2].x, ecken[i + 2].z)
		for z: Array in plan[eins]:
			var a: Vector2i = z[0]
			var b: Vector2i = z[1]
			var orte := 0
			for ort: Vector2i in [eins, zwei, drei]:
				orte |= 1 if ort.distance_squared_to(a) <= 9 else (2 if ort.distance_squared_to(b) <= 9 else 4)
			if orte == 3:
				var hoch := maxf(ecken[i].y, maxf(ecken[i + 1].y, ecken[i + 2].y)) \
						- minf(ecken[i].y, minf(ecken[i + 1].y, ecken[i + 2].y))
				if hoch > 0.9:
					continue  # Mauer oder Brücke auf derselben Linie
				var neu := _kuerze(ecken.slice(i, i + 3), a, b, z[2])
				for j in 3:
					ecken[i + j] = neu[j]
				fund.append_array([i / 3, z[3]])
				anzahl += 1
				break
	return anzahl


static func formen(id: String, alt: Array) -> Array:
	if not PLAN.data.has(id):
		return alt
	var liste := []
	var stellen: Array = STELLEN.data.get(id, {}).get("formen", [])
	var zeilen: Array = []
	for teil: Array in PLAN.data[id].values():
		zeilen.append_array(teil)
	for nr in alt.size():
		var form: ConcavePolygonShape3D = alt[nr]
		if stellen.size() == alt.size() and stellen[nr].is_empty():
			liste.append(form)
			continue
		var v := form.get_faces()
		var anzahl := 0
		if stellen.size() == alt.size():
			for k in range(0, stellen[nr].size(), 2):
				var i := int(stellen[nr][k]) * 3
				var z: Array = zeilen[int(stellen[nr][k + 1])]
				var a := _cm(z[1], z[2])
				var b := _cm(z[3], z[4])
				if i + 2 >= v.size() or not _passt(v, PackedInt32Array([i, i + 1, i + 2]), 0, a, b):
					continue
				var neu_ecken := _kuerze(v.slice(i, i + 3), a, b, z.slice(5))
				for j in 3:
					v[i + j] = neu_ecken[j]
				anzahl += 1
		else:
			anzahl = flaechen(id, v)
		if anzahl == 0:
			liste.append(form)
			continue
		var neu := ConcavePolygonShape3D.new()
		neu.backface_collision = form.backface_collision
		neu.set_faces(v)
		liste.append(neu)
	return liste
