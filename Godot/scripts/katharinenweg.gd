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
	# Zuerst den durchgehenden Radweg an seinen ursprünglichen
	# Eckpunkten schließen, danach die Enden an den Kreuzungen schneiden.
	boden = _radweg(e,abschnitte,boden,i)
	boden = _einmuendungen(e,abschnitte,boden)
	return _villa(e,abschnitte,boden)


static func _radweg(e: Dictionary, abschnitte: Array, boden: PackedVector3Array, i: int) -> PackedVector3Array:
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
	[Vector2(-294.21,302.22), Vector2(-299.28,291.55), 1.88],
	[Vector2(-397.78,364.28), Vector2(-388.70,352.90), 3.02],
	[Vector2(-388.70,352.90), Vector2(-383.30,348), 3.02],
	[Vector2(-383.30,348), Vector2(-375.80,342.8), 3.02],
	[Vector2(-388.70,352.90), Vector2(-398.55,342.08), 2.72],
	[Vector2(-405.80,377.4), Vector2(-395.0,385.75), 2.55],
]

static func _einmuendungen(e: Dictionary, teile: Array, boden: PackedVector3Array) -> PackedVector3Array:
	var grenzen := []
	var ausschnitte := GASSEN.duplicate()
	for eck: Array in ANSCHLUESSE:
		var d: Vector2 = eck[1].normalized()
		var innen: Vector2 = eck[0]+Vector2(-d.y,d.x)*(eck[2]*0.5)
		ausschnitte.append([innen+d*eck[3].x,innen+d*eck[3].y,absf(eck[2])*0.5])
	for g: Array in ausschnitte:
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
			var saum := PackedVector3Array()
			var ecke := _anschluesse(saum)
			if not boden.is_empty():
				ersatz.append_array(ecke)
			ecke.append_array(saum)
			for punkt in ecke:
				neu.append(p.size())
				p.append(punkt)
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

# Einmündungen im örtlichen System der Hauptstraße. Die Grenzen folgen
# den Plattenstößen des Bestands. Die beiden Kanten des Seitenarms
# laufen wegen der schrägen Einmündung nicht parallel zur Querachse.
# Knoten, Längsrichtung, Rückkante, Schnittbreite, Öffnung vorne und
# hinten, Abstand der Bordkante links/rechts, Höhenebene (y, dx, dz).
# Links und rechts folgen die am Bestand gemessenen Höhenkorrekturen
# in mm für Hauptstraße, Seitenstraße und den äußeren Plattenstoß.
const ANSCHLUESSE := [
	[Vector2(-290.6,300.5),Vector2(0.903,-0.43),9.62,Vector2(-8.77,15.22),
			Vector2(-3.69,2.42),Vector2(-4.54,1.37),Vector2(3.97,4.05),Vector3(5.573,-0.073,-0.033),
			Vector3(0,-30,22),Vector3(-9,-87,38)],
	[Vector2(-290.6,300.5),Vector2(0.903,-0.43),-10.1,Vector2(-10.2,7.35),
			Vector2(-5.93,-2.12),Vector2(-5.81,-2.01),Vector2(3.29,3.15),Vector3(5.586,-0.069,-0.026),
			Vector3(-118,-40,-217),Vector3(-119,18,-12)],
	[Vector2(-319.3,314.2),Vector2(0.903,-0.43),-10.16,Vector2(-6.45,7.65),
			Vector2(-3.24,2.63),Vector2(-3.49,2.39),Vector2(4.56,3.16),Vector3(7.057,-0.025,0.009),
			Vector3(-12,-13,-17),Vector3(-34,-2,-5)],
	[Vector2(-388.7,352.9),Vector2(0.706,-0.708),-8.65,Vector2(-7.2,8.37),
			Vector2(-2.83,3.08),Vector2(-2.56,3.25),Vector2(2.92,2.68),Vector3(8.815,-0.021,0.015),
			Vector3(-17,-10,-21),Vector3(15,10,15)],
	[Vector2(-405.8,377.4),Vector2(0.431,-0.903),8.52,Vector2(-6.05,8.92),
			Vector2(-3.25,2.56),Vector2(-4.45,1.39),Vector2(2.86,3.28),Vector3(9.435,-0.018,0.005),
			Vector3(-23,-17,-16),Vector3(-53,-20,-37)],
]


static func _anschluesse(saum := PackedVector3Array()) -> PackedVector3Array:
	var flaeche := PackedVector3Array()
	for eck: Array in ANSCHLUESSE:
		var d: Vector2 = eck[1].normalized()
		var n := Vector2(-d.y,d.x)*signf(eck[2])
		var ebene: Vector3 = eck[7]
		var tiefe := absf(eck[2])
		for seite in 2:
			var s := -1.0 if seite==0 else 1.0
			var ausgleich: Vector3 = eck[8+seite]*0.001
			var x: float = eck[3][seite]
			var y: float = eck[6][seite]
			var ziel := Vector2(eck[5][seite],tiefe)
			var rand := Vector2(x,y)
			var knick := Vector2(eck[4][seite],lerpf(y,3.17,0.62))
			var vorn := knick+knick.direction_to(rand)*1.21
			var hinten := knick+knick.direction_to(ziel)*1.21
			# Den äußeren Gehweg umlenken. Der rückwärtige Radweg
			# schließt an dieselbe abgesenkte Querung an.
			var runde := PackedVector2Array([rand])
			for j in 11:
				var t := float(j)/10
				runde.append(vorn.lerp(knick,t).lerp(knick.lerp(hinten,t),t))
			runde.append(ziel)
			var ecken := PackedVector3Array()
			for p: Vector2 in runde:
				var ort: Vector2 = eck[0]+d*p.x+n*p.y
				var h := ebene.x+ebene.y*p.x+ebene.z*p.y*signf(eck[2])
				if is_equal_approx(eck[0].x,-290.6):
					# Gefälle wird zum Lech hin flacher.
					h += 0.032*maxf(0,p.x-4.6)+0.012*maxf(0,-p.x-3.0)
				h -= 0.065*(1.0-smoothstep(0.55,1.95,p.distance_to(knick)))
				h += ausgleich.x*(1.0-smoothstep(0.0,2.41,p.distance_to(rand)))
				h += ausgleich.y*(1.0-smoothstep(0.0,2.41,p.distance_to(ziel)))
				ecken.append(Vector3(ort.x,h,ort.y))
			var ort: Vector2 = eck[0]+d*x+n*tiefe
			var anker := Vector3(ort.x,ecken[0].y-ausgleich.x+ausgleich.z+ebene.z*signf(eck[2])*(tiefe-y),ort.y)
			if s*signf(eck[2])<0:
				ecken.reverse()
			# Die schmalen Stirnflächen unter dem Pflaster schließen,
			# ohne unsichtbare Kollisionswände quer zum Weg zu erzeugen.
			var tief := Vector3.DOWN*0.34
			for paar: Array in [[anker,ecken[0]],[ecken[-1],anker]]:
				var u: Vector3 = paar[0]
				var v: Vector3 = paar[1]
				saum.append_array(PackedVector3Array([u,v,v+tief,u,v+tief,u+tief]))
			for j in range(1,ecken.size()):
				var a := ecken[j-1]
				var b := ecken[j]
				flaeche.append_array(PackedVector3Array([anker,b,a,a,b,b+tief,a,b+tief,a+tief]))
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
