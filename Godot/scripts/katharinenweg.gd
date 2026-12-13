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
