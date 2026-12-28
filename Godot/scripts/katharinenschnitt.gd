extends RefCounted
## Portal im Altbau der Katharinenschule. Die 48 m breite Fassade bleibt
## beidseits der Öffnung und über dem Sturz im amtlichen Stadtmodell.
## Die ersten beiden Werte sind die lokale Normale, der dritte die Grenze.
const KANTEN := [
	Vector3(1, 0, 2.84), Vector3(-1, 0, 2.84),
	Vector3(0, 1, 3.96), Vector3(0, -1, -0.80),
]


static func _teilen(rest: PackedVector3Array, mitte: Vector3, achse: Vector3,
		grenze: float, neu: PackedVector3Array) -> PackedVector3Array:
	var innen := PackedVector3Array()
	var aussen := PackedVector3Array()
	var a := rest[-1]
	var da := (a - mitte).dot(achse) - grenze
	for b in rest:
		var db := (b - mitte).dot(achse) - grenze
		if (da < 0 and db > 0) or (db < 0 and da > 0):
			# Geteilte Kanten stets von innen her interpolieren, unabhängig
			# von der Umlaufrichtung im jeweiligen Nachbardreieck.
			var punkt := a.lerp(b, da / (da - db)) if da < 0 else b.lerp(a, db / (db - da))
			innen.append(punkt)
			aussen.append(punkt)
		if db <= 0:
			innen.append(b)
		if db >= 0:
			aussen.append(b)
		a = b
		da = db
	# Nur der innere Teil muss noch gegen die übrigen Grenzen geprüft werden.
	for j in range(2, aussen.size()):
		if (aussen[j - 1] - aussen[0]).cross(aussen[j] - aussen[0]).length_squared() > 1e-10:
			neu.append(aussen[0])
			neu.append(aussen[j - 1])
			neu.append(aussen[j])
	return innen


static func oeffne(e: Dictionary, teile: Array, boden: PackedVector3Array) -> PackedVector3Array:
	if e.id != "S_N2_P2":
		return boden
	var basis := Basis(Vector3.UP, Katharinenschule.WINKEL)
	var mitte := Katharinenschule.FRONT + basis * Vector3(-3.2, 0, -1.6)
	var schnitte := {}
	for i in teile.size():
		if e.abschnitte[i].n not in ["LoD2_Wall", "LoD2_WandBlind", "LoD2_Sockel"]:
			continue
		var p: PackedVector3Array = teile[i].pos
		var idx: PackedInt32Array = teile[i].idx
		var behalten := PackedInt32Array()
		var von := 0
		for j in range(0, idx.size(), 3):
			var a := p[idx[j]]
			var b := p[idx[j + 1]]
			var c := p[idx[j + 2]]
			# Die leicht gedrehte Hofwand und die waagerechte Abdeckung
			# ihres Sockels liegen vollständig in diesem schmalen Band.
			if absf((a - mitte).dot(basis.z)) > 0.21 or absf((b - mitte).dot(basis.z)) > 0.21 \
					or absf((c - mitte).dot(basis.z)) > 0.21:
				continue
			var neu := PackedVector3Array()
			var rest := PackedVector3Array([a, b, c])
			for kante: Vector3 in KANTEN:
				rest = _teilen(rest, mitte, basis.x * kante.x + basis.y * kante.y, kante.z, neu)
				if rest.size() < 3:
					break
			if rest.size() < 3:
				continue
			behalten.append_array(idx.slice(von, j))
			von = j + 3
			for k in neu.size():
				behalten.append(p.size() + k)
			p.append_array(neu)
			if not schnitte.has(a):
				schnitte[a] = []
			schnitte[a].append({"b": b, "c": c, "neu": neu})
		if von > 0:
			behalten.append_array(idx.slice(von))
			teile[i].pos = p
			teile[i].idx = behalten

	# Die Kollisionsdatei enthält exakt dieselben Dreiecke in Weltkoordinaten.
	# Schnittpunkte wiederverwenden, Gelände und alle Nachbarflächen auslassen.
	if boden.is_empty() or schnitte.is_empty():
		return boden
	var frei := PackedVector3Array()
	var anfang := 0
	for j in range(0, boden.size(), 3):
		if not schnitte.has(boden[j]):
			continue
		for schnitt: Dictionary in schnitte[boden[j]]:
			if boden[j + 1] == schnitt.b and boden[j + 2] == schnitt.c:
				frei.append_array(boden.slice(anfang, j))
				frei.append_array(schnitt.neu)
				anfang = j + 3
				break
	frei.append_array(boden.slice(anfang))
	return frei
