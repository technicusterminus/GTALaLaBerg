extends RefCounted
## Katharinenstraße: Zwischen Fahrbahn und Radweg liegen im Sektor zwei
## unvollständige Gehwegbänder. Ihre Außenkanten bilden gemeinsam EINEN Belag.
const MITTE := Vector2(-410.735,411.18)
const ACHSE := Vector2(-0.41678,0.90901)

static func _ort(p: Vector3) -> Vector2:
	var delta := Vector2(p.x,p.z) - MITTE
	var x := delta.dot(ACHSE)
	return Vector2(x, ACHSE.cross(delta) + 0.02775*x)


# Die Laternen stehen auf dem Trennstreifen, nicht auf der Radspur.
static func laternenort(p: Vector2) -> Vector2:
	var lokal := _ort(Vector3(p.x,0,p.y))
	if lokal.x < -23.9 or lokal.x > 21.0 or lokal.y < 3.25 or lokal.y > 5.55:
		return p
	return p + Vector2(-ACHSE.y,ACHSE.x)*(5.845+0.007*lokal.x-lokal.y)


static func _einfahrtsborde(bord: Dictionary) -> void:
	# Die Zierkanten der Einfahrt sind reine Sichtgeometrie. Ihre Stirnseiten
	# dürfen nicht quer über den durchgehenden Geh- und Radweg laufen.
	var p: PackedVector3Array = bord.pos
	var alt: PackedInt32Array = bord.idx
	var neu := PackedInt32Array()
	for j in range(0,alt.size(),3):
		var a := _ort(p[alt[j]])
		var b := _ort(p[alt[j+1]])
		var c := _ort(p[alt[j+2]])
		var x := (a.x+b.x+c.x)/3.0
		if x > 12.1 and x < 14.7 and minf(a.y,minf(b.y,c.y)) < 0 and maxf(a.y,maxf(b.y,c.y)) > 4.4 and maxf(a.y,maxf(b.y,c.y)) < 4.6:
			continue
		neu.append(alt[j])
		neu.append(alt[j+1])
		neu.append(alt[j+2])
	bord.idx = neu


static func schnitt(e: Dictionary, abschnitte: Array, boden: PackedVector3Array) -> PackedVector3Array:
	var i: int = e.abschnitte.find_custom(func(a): return a.n == "Gehweg_332")
	if i < 0:
		return boden
	boden = _einmuendungen(e,abschnitte,boden)
	boden = _villa(e,abschnitte,boden)
	var weg: Dictionary = abschnitte[i]
	var p: PackedVector3Array = weg.pos
	var alt: PackedInt32Array = weg.idx
	var neu := PackedInt32Array()
	var entfernt := {}
	var innen: Array[Vector3] = []
	var aussen: Array[Vector3] = []
	for j in range(0,alt.size(),3):
		var a := _ort(p[alt[j]])
		var b := _ort(p[alt[j+1]])
		var c := _ort(p[alt[j+2]])
		var x := (a.x+b.x+c.x)/3.0
		var nah := minf(a.y,minf(b.y,c.y))
		var fern := maxf(a.y,maxf(b.y,c.y))
		var band := x > -24.0 and x < 22.0 and nah > 4.45 and fern < 7.45 and fern-nah > 1.65
		# Die zwei kurzen Querstreifen an der Einfahrt reichen bis in den Radweg.
		var quer := x > 10.5 and x < 16.3 and nah < -1.3 and nah > -1.7 and fern > 4.4 and fern < 4.7
		if not band and not quer:
			neu.append(alt[j])
			neu.append(alt[j+1])
			neu.append(alt[j+2])
			continue
		entfernt[[p[alt[j]],p[alt[j+1]],p[alt[j+2]]]] = true
		if band:
			for k in 3:
				var punkt := p[alt[j+k]]
				var v := _ort(punkt).y
				if absf(v-6.34) < 0.03 and not aussen.has(punkt):
					aussen.append(punkt)
				elif v > 4.95 and v < 5.6 and not innen.has(punkt):
					innen.append(punkt)
	# Am Knick der Einfahrt liegen zwei verschiedene Anschlusspunkte nebeneinander.
	innen.sort_custom(func(a,b): return _ort(a).x < _ort(b).x)
	aussen.sort_custom(func(a,b): return _ort(a).x < _ort(b).x)
	if innen.size() != 8 or aussen.size() != 7:
		return boden
	innen[5] = innen[5].lerp(innen[6],0.5)
	innen.remove_at(6)
	var feld := PackedVector3Array()
	for j in range(1,innen.size()):
		feld.append_array(PackedVector3Array([innen[j-1],innen[j],aussen[j],innen[j-1],aussen[j],aussen[j-1]]))
	for punkt in feld:
		neu.append(p.size())
		p.append(punkt)
	weg.idx = neu
	weg.pos = p
	var bord: int = e.abschnitte.find_custom(func(a): return a.n == "Bordstein_0")
	if bord >= 0:
		_einfahrtsborde(abschnitte[bord])
	if boden.is_empty():
		return boden
	# Nur genau die ersetzten Pflasterdreiecke auch aus der Kollision nehmen.
	var rest := PackedVector3Array()
	var start := 0
	for j in range(0,boden.size(),3):
		if absf(boden[j].x-MITTE.x) < 21.0 and absf(boden[j].z-MITTE.y) < 27.0 and entfernt.has([boden[j],boden[j+1],boden[j+2]]):
			rest.append_array(boden.slice(start,j))
			start = j+3
	rest.append_array(boden.slice(start))
	rest.append_array(feld)
	return rest

# Fahrgassen zwischen den tatsächlichen Knoten des Straßennetzes.
# Jeweils Anfang, Ende und halbe lichte Breite, in Metern.
const GASSEN := [
	[Vector2(-333,320.72), Vector2(-276,293.6), 3.13],
	[Vector2(-319.30,314.20), Vector2(-327.7,302.55), 2.82],
	[Vector2(-290.60,300.50), Vector2(-286.88,313.28), 2.57],
	[Vector2(-290.60,300.50), Vector2(-295.72,289.84), 2.24],
	[Vector2(-397.78,364.28), Vector2(-388.70,352.90), 3.02],
	[Vector2(-388.70,352.90), Vector2(-383.30,348), 3.02],
	[Vector2(-383.30,348), Vector2(-375.80,342.8), 3.02],
	[Vector2(-388.70,352.90), Vector2(-398.55,342.08), 2.72],
	[Vector2(-405.80,377.4), Vector2(-395.0,385.75), 2.55],
]

static func _einmuendungen(e: Dictionary, teile: Array, boden: PackedVector3Array) -> PackedVector3Array:
	var grenzen := []
	# Am östlichen Eck laufen zwei alte Wegbänder versetzt übereinander.
	# Den Ausschnitt bis zum anschließenden Plattenstoß neu schließen.
	var richtung := Vector2(0.903,-0.43).normalized()
	var mitte := Vector2(-290.60,300.50)+Vector2(-richtung.y,richtung.x)*6.65
	var eckfeld := [mitte,mitte+richtung*12.0,3.52]
	for g: Array in GASSEN+[eckfeld]:
		var a: Vector2 = g[0]
		var b: Vector2 = g[1]
		var d := a.direction_to(b)
		var v := Vector3(d.x,0,d.y)
		var n := Vector3(-d.y,0,d.x)
		var p := Vector3(a.x,0,a.y)
		grenzen.append([Rect2(a,Vector2.ZERO).expand(b).grow(g[2]+0.1),
				[Plane(-v,-v.dot(p)), Plane(v,v.dot(p)+a.distance_to(b)),
				Plane(n,n.dot(p)+g[2]), Plane(-n,-n.dot(p)+g[2])]])
	var wegfall := {}
	var ersatz := PackedVector3Array()
	for i in teile.size():
		var name: String = e.abschnitte[i].n
		if name not in ["Gehweg_332","Bordstein_0"]:
			continue
		var teil: Dictionary = teile[i]
		var p: PackedVector3Array = teil.pos
		var idx: PackedInt32Array = teil.idx
		var neu := PackedInt32Array()
		var start := 0
		for j in range(0,idx.size(),3):
			var a := p[idx[j]]
			if a.x < -430 or a.x > -255 or a.z < 265 or a.z > 403:
				continue
			var b := p[idx[j+1]]
			var c := p[idx[j+2]]
			var box := Rect2(Vector2(a.x,a.z),Vector2.ZERO).expand(Vector2(b.x,b.z)).expand(Vector2(c.x,c.z))
			var teile_alt := [PackedVector3Array([a,b,c])]
			var schnitt := false
			for grenze: Array in grenzen:
				if not box.intersects(grenze[0],true):
					continue
				var rest := []
				for poly: PackedVector3Array in teile_alt:
					var innen := poly
					var aussen := []
					for ebene: Plane in grenze[1]:
						var stueck := Geometry3D.clip_polygon(innen,-ebene)
						if stueck.size() >= 3:
							aussen.append(stueck)
						innen = Geometry3D.clip_polygon(innen,ebene)
						if innen.size()<3:
							break
					if innen.size()<3:
						rest.append(poly)
					else:
						schnitt = true
						rest.append_array(aussen)
				teile_alt = rest
			if not schnitt:
				continue
			neu.append_array(idx.slice(start,j))
			start = j+3
			var feld := PackedVector3Array()
			for poly: PackedVector3Array in teile_alt:
				for k in range(2,poly.size()):
					if (poly[k-1]-poly[0]).cross(poly[k]-poly[0]).length_squared() < 0.00000001:
						continue
					for punkt: Vector3 in [poly[0],poly[k-1],poly[k]]:
						neu.append(p.size())
						p.append(punkt)
						feld.append(punkt)
			if name == "Gehweg_332":
				wegfall[[a,b,c]] = feld
		neu.append_array(idx.slice(start))
		if name == "Gehweg_332":
			var ecke := _plattenbogen(richtung)
			for punkt in ecke:
				neu.append(p.size())
				p.append(punkt)
			if not boden.is_empty():
				ersatz.append_array(ecke)
		teil.pos = p
		teil.idx = neu
	# Nur Flächen ersetzen, die auch vorher eine Kollision hatten.
	var von := 0
	for j in range(0,boden.size(),3):
		var a := boden[j]
		if a.x < -430 or a.x > -255 or a.z < 265 or a.z > 403:
			continue
		var key := [a,boden[j+1],boden[j+2]]
		if wegfall.has(key):
			ersatz.append_array(boden.slice(von,j))
			ersatz.append_array(wegfall[key])
			von = j+3
	ersatz.append_array(boden.slice(von))
	return ersatz

# Abgerundete Gehwegnase an der Johann-Mutter-Straße. Höhen aus
# den Anschlusskanten. Bei der Querung läuft der Bord auf 3 cm aus.
static func _plattenbogen(d: Vector2) -> PackedVector3Array:
	var flaeche := PackedVector3Array()
	var links := PackedVector3Array()
	var rechts := PackedVector3Array()
	for k in 17:
		var t := float(k)/16.0
		var y := lerpf(4.55,9.63,t)
		var u := clampf((y-4.55)/1.46,0,1)
		var x := 3.10-0.16*y+1.54*(1.0-sqrt(u*(2.0-u)))
		for seite in 2:
			var s := x if seite == 0 else 12.0
			var ort := Vector2(-290.60,300.50)+d*s+Vector2(-d.y,d.x)*y
			var h := lerpf(5.419,4.706,s/12.0)-0.031*(y-4.55)
			if seite == 0:
				h -= 0.071*smoothstep(0.24,0.65,t)
			var p := Vector3(ort.x,h,ort.y)
			if seite == 0:
				links.append(p)
			else:
				rechts.append(p)
		if k>0:
			flaeche.append_array(PackedVector3Array([links[k-1],rechts[k-1],rechts[k],links[k-1],rechts[k],links[k]]))
	var rand := PackedVector3Array([rechts[0]])
	rand.append_array(links)
	for j in range(1,rand.size()):
		var a := rand[j-1]
		var b := rand[j]
		var tief := Vector3.DOWN*0.18
		flaeche.append_array(PackedVector3Array([a,b,b+tief,a,b+tief,a+tief]))
	return flaeche


# Vor dem amtlichen Modell der Museumstraße 6 stehen noch zwei ältere
# Wände samt Giebel. Nur diese redundanten Flächen und ihre Formen lösen.
static func _villa(e: Dictionary, teile: Array, boden: PackedVector3Array) -> PackedVector3Array:
	var doppelt := {}
	var feld := AABB(Vector3(-371.1,9.35,469.5),Vector3(8.7,12.6,13.5))
	for i in teile.size():
		if e.abschnitte[i].n not in ["Gesims_443","Sockel_332","Sockel_433","Wall_443"]:
			continue
		var teil: Dictionary = teile[i]
		var p: PackedVector3Array = teil.pos
		var idx: PackedInt32Array = teil.idx
		var neu := PackedInt32Array()
		var start := 0
		for j in range(0,idx.size(),3):
			if feld.has_point(p[idx[j]]) and feld.has_point(p[idx[j+1]]) and feld.has_point(p[idx[j+2]]):
				doppelt[[p[idx[j]],p[idx[j+1]],p[idx[j+2]]]] = true
				neu.append_array(idx.slice(start,j))
				start = j+3
		neu.append_array(idx.slice(start))
		teil.idx = neu
	var rest := PackedVector3Array()
	var von := 0
	for j in range(0,boden.size(),3):
		if feld.has_point(boden[j]) and doppelt.has([boden[j],boden[j+1],boden[j+2]]):
			rest.append_array(boden.slice(von,j))
			von = j+3
	rest.append_array(boden.slice(von))
	return rest
