extends RefCounted
## Erpftinger Straße. Die Straßenmitte folgt den Asphaltmasken der Flurkacheln.
## Je 32 m nach Westen ein Paar aus Z und geglätteter Geländehöhe. Der erste
## Querschnitt ist an die Fahrbahn von S_N5_P3 bei X −2165 angeschlossen.
const PROFIL := [
	Vector2(1980.50,43.402),Vector2(2005.83,43.27),Vector2(2030.83,43.03),
	Vector2(2055.67,42.80),Vector2(2079.83,42.51),Vector2(2102.83,42.08),
	Vector2(2125.50,41.49),Vector2(2148.83,40.71),Vector2(2172.17,39.79),
	Vector2(2194.83,38.89),Vector2(2217.83,38.24),Vector2(2240.50,37.95),
	Vector2(2263.33,37.89),Vector2(2282.67,37.83),Vector2(2300.17,37.65),
	Vector2(2313.17,37.40),Vector2(2322.67,37.27),Vector2(2330.00,37.36),
	Vector2(2336.33,37.63),Vector2(2342.33,37.92),Vector2(2348.33,38.11),
	Vector2(2355.33,38.15),Vector2(2363.00,38.04),Vector2(2373.17,37.87),
	Vector2(2385.67,37.71),Vector2(2399.00,37.60),Vector2(2412.67,37.55),
	Vector2(2426.00,37.54),Vector2(2439.33,37.53),Vector2(2453.00,37.53),
	Vector2(2466.33,37.58),Vector2(2479.67,37.68),Vector2(2493.33,37.79),
	Vector2(2506.67,37.84),Vector2(2520.17,37.83),Vector2(2533.83,37.80),
	Vector2(2547.33,37.80),Vector2(2560.83,37.84),Vector2(2574.50,37.86)
]


static func _punkt(west: float) -> Vector2:
	var s := clampf(west/32.0,0.0,PROFIL.size()-1)
	var i := mini(floori(s),PROFIL.size()-2)
	var p: Vector2 = PROFIL[i]
	return p.cubic_interpolate(PROFIL[i+1],PROFIL[maxi(i-1,0)],PROFIL[mini(i+2,PROFIL.size()-1)],s-i)


static func anschliessen(e: Vector2i, hoehen: PackedFloat32Array) -> void:
	if e.x < -3355 or e.x > -2555 or e.y > 2180:
		return
	# Gleiche Weltpunkte auf benachbarten Kacheln erhalten identische Werte.
	# Keine zweite Straßenplatte. Gelände, Physik und Höhenabfrage teilen die Daten.
	for i in 51:
		var west := float(-2165-e.x-i*8)
		if west< -2.0 or west>=1180.0:
			continue
		var mitte := _punkt(west)
		var neigung := (_punkt(west+4.0).x-_punkt(west-4.0).x)/8.0
		var auslauf := 1.0-smoothstep(1090.0,1180.0,west)
		for j in 51:
			var z := float(e.y+j*8)
			var quer := z-mitte.x
			var anteil := auslauf*(1.0-smoothstep(12.0,32.0,absf(quer)))
			if anteil<=0.0:
				continue
			# Auf die Straßenachse projizieren, damit Steigungen quer zur
			# Fahrtrichtung nicht zu einer schiefen Fahrbahn führen.
			var ziel := _punkt(west+quer*neigung/(1.0+neigung*neigung)).y
			if west<38.0:
				var anschluss := 43.397+0.0215*(z-1980.3)-0.006*west
				ziel = lerpf(anschluss,ziel,smoothstep(6.0,38.0,west))
			var k := j*51+i
			hoehen[k] = lerpf(hoehen[k],ziel,anteil)


# Über der durchgehenden Straße steht im LoD2-Export ein 44 m langer
# Betonkörper. An seinem westlichen Ende versperrt er die Fahrbahn um 68 cm.
# Nur seine zwei Höhenebenen und ausschließlich vollständige Dreiecke lösen.
static func _beton(p: Vector3) -> bool:
	return p.x> -1798.0 and p.x< -1754.0 and p.z>1720.0 and p.z<1758.0 and \
		(absf(p.y-33.267143)<0.001 or absf(p.y-30.267143)<0.001)


static func _ohne_beton(p: PackedVector3Array, indizes: PackedInt32Array) -> Variant:
	var mit_index := not indizes.is_empty()
	var daten: Variant = p
	if mit_index:
		daten = indizes
	var rest: Variant = daten.slice(0,0)
	var von := 0
	for i in range(0,daten.size(),3):
		if not _beton(p[indizes[i] if mit_index else i]):
			continue
		if _beton(p[indizes[i+1] if mit_index else i+1]) and _beton(p[indizes[i+2] if mit_index else i+2]):
			if i>von:
				rest.append_array(daten.slice(von,i))
			von = i+3
	if von==0:
		return daten
	rest.append_array(daten.slice(von))
	return rest


static func durchfahrt(e: Dictionary, teile: Array, boden: PackedVector3Array) -> PackedVector3Array:
	for i in teile.size():
		var a: Dictionary = teile[i]
		if e.abschnitte[i].a in ["Flachdach","WandBeton"] and not a.idx.is_empty():
			a.idx = _ohne_beton(a.pos,a.idx)
	return _ohne_beton(boden,PackedInt32Array())
