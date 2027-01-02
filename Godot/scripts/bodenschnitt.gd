extends RefCounted
## Das grobe Geländeraster (10 m) stößt stellenweise durch Fahrbahn und Gehweg. Hier entfällt
## genau der Teil eines Geländedreiecks, der über dem Belag oder knapp darunter liegt. Endet der
## Belag dort, schließt eine kleine Böschung den Höhenunterschied.
## Läuft beim Backen der Bodenpakete. Von den kleinen Außensektoren, die roh geladen werden,
## haben nur zwei überwachsene Wege. Dort läuft der Schnitt im Ladethread mit.
const ROH := ["S_P0_P4", "S_N4_P0"]
const STADT := preload("res://scripts/kartenkante.gd").STADT
const BELAG := ["Road", "Gehweg", "Sidewalk"]
const FELD := 5.0
## So weit unter dem Belag entfällt das Gelände ebenfalls. Das verhindert Flimmern in der Ferne.
const TIEFE := 0.02
## Was höher über dem Belag liegt, ist ein Hang über einer Unterführung.
const HOEHE := 0.9
const STUFE := 0.012


static func _felder(a: Vector3, b: Vector3, c: Vector3) -> Rect2i:
	var von := Vector2i(floori(minf(a.x, minf(b.x, c.x)) / FELD), floori(minf(a.z, minf(b.z, c.z)) / FELD))
	var bis := Vector2i(floori(maxf(a.x, maxf(b.x, c.x)) / FELD), floori(maxf(a.z, maxf(b.z, c.z)) / FELD))
	return Rect2i(von, bis - von)


## Ebene eines Dreiecks als y = v.x * x + v.y * z + v.z (doppelt genau, Weltkoordinaten sind groß).
static func _ebene(a: Vector3, b: Vector3, c: Vector3) -> Array:
	var abx: float = b.x - a.x
	var abz: float = b.z - a.z
	var acx: float = c.x - a.x
	var acz: float = c.z - a.z
	var det := abx * acz - acx * abz
	if absf(det) < 0.0004:
		return []
	var aby: float = b.y - a.y
	var acy: float = c.y - a.y
	var gx := (aby * acz - acy * abz) / det
	var gz := (acy * abx - aby * acx) / det
	return [gx, gz, a.y - gx * a.x - gz * a.z, signf(det)]


static func _y(e: Array, p: Vector3) -> float:
	return e[0] * p.x + e[1] * p.z + e[2]


## Teilt ein konvexes Vieleck an f(p) = 0 in [innen f <= 0, außen f >= 0].
static func _teile(p: PackedVector3Array, f: PackedFloat64Array) -> Array:
	var innen := PackedVector3Array()
	var aussen := PackedVector3Array()
	for i in p.size():
		var j := (i + 1) % p.size()
		if f[i] <= 0.0:
			innen.append(p[i])
		if f[i] >= 0.0:
			aussen.append(p[i])
		if (f[i] < 0.0 and f[j] > 0.0) or (f[i] > 0.0 and f[j] < 0.0):
			var s := p[i].lerp(p[j], f[i] / (f[i] - f[j]))
			innen.append(s)
			aussen.append(s)
	return [innen, aussen]


static func _flaeche(p: PackedVector3Array) -> float:
	var summe := 0.0
	for i in range(1, p.size() - 1):
		summe += (p[i].x - p[0].x) * (p[i + 1].z - p[0].z) - (p[i + 1].x - p[0].x) * (p[i].z - p[0].z)
	return absf(summe) * 0.5


## Belagdreiecke mit fertiger Höhe: Eckpunkte, Ebene, Kästchen.
static func _sammle(e: Dictionary, abschnitte: Array, profil: Script) -> Dictionary:
	var dreiecke: Array = []
	var raster := {}
	for i in abschnitte.size():
		if not e.abschnitte[i].a in BELAG:
			continue
		var pos: PackedVector3Array = abschnitte[i].pos.duplicate()
		profil.runde(e.id, pos)
		var idx: PackedInt32Array = abschnitte[i].idx
		for j in range(0, idx.size(), 3):
			var a := pos[idx[j]]
			var b := pos[idx[j + 1]]
			var c := pos[idx[j + 2]]
			var ebene := _ebene(a, b, c)
			# Seitenwände und steile Rampen tragen keinen Belag.
			if ebene.is_empty() or absf(ebene[0]) + absf(ebene[1]) > 0.6:
				continue
			var nr := dreiecke.size()
			dreiecke.append([a, b, c, ebene])
			var r := _felder(a, b, c)
			for x in range(r.position.x, r.end.x + 1):
				for z in range(r.position.y, r.end.y + 1):
					var feld := Vector2i(x, z)
					if not raster.has(feld):
						raster[feld] = PackedInt32Array()
					raster[feld].append(nr)
	return {"dreiecke": dreiecke, "raster": raster}


## Höchster Belag an einer Stelle innerhalb der Schnittgrenzen, sonst NAN.
static func _belag(d: Dictionary, p: Vector3, boden: float) -> float:
	var y := NAN
	for nr: int in d.raster.get(Vector2i(floori(p.x / FELD), floori(p.z / FELD)), PackedInt32Array()):
		var t: Array = d.dreiecke[nr]
		var drin := true
		for k in 3:
			var a: Vector3 = t[k]
			var b: Vector3 = t[(k + 1) % 3]
			if ((b.x - a.x) * (p.z - a.z) - (b.z - a.z) * (p.x - a.x)) * t[3][3] < -0.0001:
				drin = false
				break
		if drin:
			var h := _y(t[3], p)
			if boden > h - TIEFE and boden < h + HOEHE and not (y >= h):
				y = h
	return y


## Ein Geländedreieck zerschneiden. Rückgabe [bleibt, Böschungen] oder leer ohne Treffer.
static func _schneide(d: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> Array:
	var ebene := _ebene(a, b, c)
	if ebene.is_empty():
		return []
	var gesehen := {}
	var reste: Array = [PackedVector3Array([a, b, c])]
	var wand := PackedVector3Array()
	var getroffen := false
	var r := _felder(a, b, c)
	for x in range(r.position.x, r.end.x + 1):
		for z in range(r.position.y, r.end.y + 1):
			for nr: int in d.raster.get(Vector2i(x, z), PackedInt32Array()):
				if gesehen.has(nr):
					continue
				gesehen[nr] = true
				var t: Array = d.dreiecke[nr]
				var unterschied := PackedFloat64Array([_y(ebene, t[0]) - t[0].y, _y(ebene, t[1]) - t[1].y, _y(ebene, t[2]) - t[2].y])
				if maxf(unterschied[0], maxf(unterschied[1], unterschied[2])) < -TIEFE + 0.01 \
						or minf(unterschied[0], minf(unterschied[1], unterschied[2])) > HOEHE:
					continue
				# Erst prüfen, ob überhaupt etwas entfällt. Sonst bleibt das Dreieck ganz.
				var probe := _innen(PackedVector3Array([a, b, c]), t, ebene)
				if probe.size() < 3 or _flaeche(probe) < 0.004:
					continue
				getroffen = true
				var neu: Array = []
				for teil: PackedVector3Array in reste:
					var innen := teil
					for k in 5:
						var h := _teile(innen, _abstand(innen, t, ebene, k))
						if h[1].size() > 2 and _flaeche(h[1]) > 0.0008:
							neu.append(h[1])
						innen = h[0]
						if innen.size() < 3:
							break
				reste = neu
				_boeschung(d, probe, t, ebene, wand)
	return [reste, wand] if getroffen else []


## Abstände der Ecken zu den fünf Grenzen: drei Kanten des Belags, untere und obere Höhe.
static func _abstand(p: PackedVector3Array, t: Array, ebene: Array, k: int) -> PackedFloat64Array:
	var f := PackedFloat64Array()
	if k < 3:
		var a: Vector3 = t[k]
		var b: Vector3 = t[(k + 1) % 3]
		var lang := Vector2(b.x - a.x, b.z - a.z).length()
		for q in p:
			var s := -((b.x - a.x) * (q.z - a.z) - (b.z - a.z) * (q.x - a.x)) * float(t[3][3]) / lang
			f.append(0.0 if absf(s) < 0.0005 else s)
	else:
		for q in p:
			var hoeher := _y(ebene, q) - _y(t[3], q)
			f.append(-TIEFE - hoeher if k == 3 else hoeher - HOEHE)
	return f


static func _innen(p: PackedVector3Array, t: Array, ebene: Array) -> PackedVector3Array:
	for k in 5:
		p = _teile(p, _abstand(p, t, ebene, k))[0]
		if p.size() < 3:
			return PackedVector3Array()
	return p


## Entlang der Belagkanten, hinter denen kein weiterer Belag folgt.
static func _boeschung(d: Dictionary, p: PackedVector3Array, t: Array, ebene: Array, wand: PackedVector3Array) -> void:
	for k in 3:
		var a: Vector3 = t[k]
		var b: Vector3 = t[(k + 1) % 3]
		var laengs := Vector2(b.x - a.x, b.z - a.z).normalized()
		var hinaus := Vector3(laengs.y, 0, -laengs.x) * float(t[3][3])
		var f := _abstand(p, t, ebene, k)
		for i in p.size():
			var j := (i + 1) % p.size()
			if absf(f[i]) > 0.002 or absf(f[j]) > 0.002:
				continue
			var stuecke := maxi(1, ceili(p[i].distance_to(p[j]) / 1.0))
			for n in stuecke:
				var von := p[i].lerp(p[j], n / float(stuecke))
				var bis := p[i].lerp(p[j], (n + 1) / float(stuecke))
				# Auch hinter einer schmalen Fuge geht der Belag weiter.
				var weiter := false
				for weite: float in [0.03, 0.12, 0.3]:
					var mitte := (von + bis) * 0.5 + hinaus * weite
					weiter = weiter or is_finite(_belag(d, mitte, _y(ebene, mitte)))
				if weiter:
					continue
				var von_y := _y(ebene, von)
				var bis_y := _y(ebene, bis)
				var tief_von := minf(von_y, _y(t[3], von) - 0.02)
				var tief_bis := minf(bis_y, _y(t[3], bis) - 0.02)
				if von_y - _y(t[3], von) < STUFE and bis_y - _y(t[3], bis) < STUFE or von.distance_to(bis) < 0.01:
					continue
				var o1 := Vector3(von.x, von_y, von.z)
				var o2 := Vector3(bis.x, bis_y, bis.z)
				var u1 := Vector3(von.x, tief_von, von.z)
				var u2 := Vector3(bis.x, tief_bis, bis.z)
				# Sichtbar von der Fahrbahn her: im Uhrzeigersinn gegen die Blickrichtung.
				if (o2 - o1).cross(u1 - o1).dot(hinaus) > 0.0:
					wand.append_array([o1, o2, u1, o2, u2, u1])
				else:
					wand.append_array([o1, u1, o2, o2, u1, u2])


## Hinter der Nord-, Ost- und Südkante liefen Gehwegstreifen und Bordsteine frei schwebend weiter.
## Dort zeichnet landschaftssaum.gd die Wege in den Boden. Die Dreiecke schrumpfen auf einen
## Punkt, damit alle Nummern gleich bleiben.
static func stutze(e: Dictionary, abschnitte: Array) -> void:
	var g: Array = e.grenzen
	if g[1] >= STADT.position.y and g[2] <= STADT.end.x and (g[3] <= STADT.end.y or g[2] <= -495.0):
		return
	for i in abschnitte.size():
		if not e.abschnitte[i].a in ["Gehweg", "Sidewalk", "Bordstein"]:
			continue
		var pos: PackedVector3Array = abschnitte[i].pos
		var idx: PackedInt32Array = abschnitte[i].idx
		for j in range(0, idx.size(), 3):
			var m := (pos[idx[j]] + pos[idx[j + 1]] + pos[idx[j + 2]]) / 3.0
			if m.z < STADT.position.y - 0.05 or m.x > STADT.end.x + 0.05 or (m.z > STADT.end.y + 0.05 and m.x > -495.0):
				idx[j + 1] = idx[j]
				idx[j + 2] = idx[j]
		abschnitte[i].idx = idx


## Die Lechbrücke der A 96 ist in den amtlichen Daten ein Keil mit ebener Unterseite, am Ostufer
## fast zwölf Meter dick. Die Wände enden nun 2,4 m unter der Fahrbahn.
static func autobahnbruecke(e: Dictionary, abschnitte: Array) -> int:
	if e.id != "S_P0_N4":
		return 0
	var quer := Vector2(-173,247).normalized()
	var zahl := 0
	for i in abschnitte.size():
		if e.abschnitte[i].a != "WandBeton":
			continue
		var pos: PackedVector3Array = abschnitte[i].pos
		var oben := {}
		for p in pos:
			var ort := Vector2i(roundi(p.x*20.0),roundi(p.z*20.0))
			oben[ort] = maxf(oben.get(ort,-INF),p.y)
		for j in pos.size():
			var p := pos[j]
			if absf(p.y-5.1) > 0.1 or p.x < -145.0 or p.x > 132.0 or absf((Vector2(p.x,p.z)-Vector2(-134,-1638)).dot(quer)) > 25.0:
				continue
			var hoch: float = oben[Vector2i(roundi(p.x*20.0),roundi(p.z*20.0))]
			if hoch-p.y > 2.4:
				pos[j].y = hoch-2.4
				zahl += 1
		abschnitte[i].pos = pos
	return zahl


static func anpassen(e: Dictionary, abschnitte: Array, flaechen: PackedVector3Array) -> PackedVector3Array:
	var plan = load("res://scripts/brueckenplan.gd")
	var d := _sammle(e, abschnitte, load("res://scripts/strassenprofil.gd"))
	if d.dreiecke.is_empty():
		return flaechen
	var fort := {}
	var flaeche := 0.0
	var dazu := 0
	for i in abschnitte.size():
		if e.abschnitte[i].a != "Ground":
			continue
		var pos: PackedVector3Array = abschnitte[i].pos
		var idx: PackedInt32Array = abschnitte[i].idx
		var bleibt := PackedInt32Array()
		var neu := PackedInt32Array()
		for j in range(0, idx.size(), 3):
			var a := pos[idx[j]]
			var b := pos[idx[j + 1]]
			var c := pos[idx[j + 2]]
			var schnitt := _schneide(d, a, b, c)
			if schnitt.is_empty():
				bleibt.append_array(idx.slice(j, j + 3))
				continue
			var ecken := PackedVector3Array()
			var rest := 0.0
			for teil: PackedVector3Array in schnitt[0]:
				rest += _flaeche(teil)
				for k in range(1, teil.size() - 1):
					ecken.append_array([teil[0], teil[k], teil[k + 1]])
			flaeche += _flaeche(PackedVector3Array([a, b, c])) - rest
			ecken.append_array(schnitt[1])
			fort[plan._dreieck(a, b, c)] = ecken
			for p in ecken:
				neu.append(pos.size())
				pos.append(p)
		dazu += neu.size() / 3
		bleibt.append_array(neu)
		abschnitte[i].pos = pos
		abschnitte[i].idx = bleibt
	print("BODENSCHNITT %s: %d Dreiecke, %.0f m² entfallen, %d Teile" % [e.id, fort.size(), flaeche, dazu])
	if fort.is_empty() or flaechen.is_empty():
		return flaechen
	var boden := PackedVector3Array()
	var anfang := 0
	for j in range(0, flaechen.size(), 3):
		var alt: Array = plan._dreieck(flaechen[j], flaechen[j + 1], flaechen[j + 2])
		if fort.has(alt):
			boden.append_array(flaechen.slice(anfang, j))
			boden.append_array(fort[alt])
			anfang = j + 3
	boden.append_array(flaechen.slice(anfang))
	return boden
