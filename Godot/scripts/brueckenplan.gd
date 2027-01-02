extends RefCounted
## Brücken und Stege, die im Sektorexport fehlen (Tools/baue_bruecken.py schreibt den Plan).
## Straßen und Gehwege laufen darin wieder durch, die flachen LoD2-Klötze an ihrer Stelle
## entfallen. Tragwerk und Geländer baut Lechbruecken aus den mitgelieferten Profilen.
const PFAD := "res://strecke/bruecken.json"
const PLAN := preload("res://strecke/bruecken.json")
## Belag eines Decks: Abschnittsart und Farbe wie im Konverter.
const DECKFARBE := [0.24, 0.24, 0.22]


static func hat(id: String) -> bool:
	return PLAN.data.sektoren.has(id)


## Pakete aus älteren Daten verwerfen, sobald sich der Plan dieses Sektors ändert.
static func kennung(id: String) -> String:
	if not hat(id):
		return ""
	var plan: Dictionary = PLAN.data.sektoren[id]
	if plan.belag.is_empty() and plan.huelle.is_empty():
		return ""
	var inhalt := [plan.belag, plan.huelle, plan.steine]
	if plan.has("ausschnitt"):
		inhalt.append(plan.ausschnitt)
	return "-bruecken1" + JSON.stringify(inhalt).md5_text()


static func _punkte(zahlen: Array) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in range(0, zahlen.size(), 3):
		p.append(Vector3(zahlen[i], zahlen[i + 1], zahlen[i + 2]))
	return p


static func _mm(p: Vector3) -> Vector3i:
	return Vector3i((p * 100.0).round())


## Ecken eines alten Klotzes, je mit einem Zentimeter Spiel für die Rundung.
static func _ecken(id: String) -> Dictionary:
	var menge := {}
	for p in _punkte(PLAN.data.sektoren[id].huelle):
		var m := _mm(p)
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					menge[m + Vector3i(x, y, z)] = true
	return menge


## Weg, Fahrbahn und Bordstein innerhalb eines Vierecks (Ecken x, z im Umlauf) entfernen, die
## Reste angeschnittener Dreiecke bleiben. fort nimmt die alten Dreiecke für die Kollision auf.
static func _schneide_aus(ecken: Array, pos: PackedVector3Array, idx: PackedInt32Array, fort: Dictionary, anfang: int) -> PackedInt32Array:
	var mitte := Vector3.ZERO
	for i in range(0, 8, 2):
		mitte += Vector3(ecken[i], 0, ecken[i + 1]) * 0.25
	var kasten := Rect2(ecken[0],ecken[1],0,0)
	for i in range(2, 8, 2):
		kasten = kasten.expand(Vector2(ecken[i], ecken[i + 1]))
	var seiten: Array[Plane] = []
	for i in range(0, 8, 2):
		var a := Vector3(ecken[i], 0, ecken[i + 1])
		var b := Vector3(ecken[(i + 2) % 8], 0, ecken[(i + 3) % 8])
		var n := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		if n.dot(mitte - a) > 0.0:
			n = -n
		seiten.append(Plane(n, n.dot(a)))
	var bleibt := PackedInt32Array()
	# Reste ans Ende: gehwegwangen.gd findet seine Dreiecke nur bei gleicher Reihenfolge.
	var dazu := PackedInt32Array()
	for j in range(0, idx.size(), 3):
		# Die meisten Dreiecke eines Sektors liegen weit neben dem Viereck.
		var p := pos[idx[j]]
		var q := pos[idx[j + 1]]
		var r := pos[idx[j + 2]]
		if maxf(p.x, maxf(q.x, r.x)) < kasten.position.x or minf(p.x, minf(q.x, r.x)) > kasten.end.x \
				or maxf(p.z, maxf(q.z, r.z)) < kasten.position.y or minf(p.z, minf(q.z, r.z)) > kasten.end.y:
			bleibt.append_array(idx.slice(j, j + 3))
			continue
		var innen := PackedVector3Array([p, q, r])
		var alt := innen
		var reste: Array[PackedVector3Array] = []
		for e in seiten:
			if e.distance_to(alt[0]) > -0.001 and e.distance_to(alt[1]) > -0.001 and e.distance_to(alt[2]) > -0.001:
				innen = PackedVector3Array()
				break
			var aussen := Geometry3D.clip_polygon(innen, -e)
			if aussen.size() > 2:
				reste.append(aussen)
			innen = Geometry3D.clip_polygon(innen, e)
			if innen.size() < 3:
				break
		if innen.size() < 3:
			bleibt.append_array(idx.slice(j, j + 3))
			continue
		var neu := PackedVector3Array()
		for rest in reste:
			for k in range(1, rest.size() - 1):
				if (rest[k] - rest[0]).cross(rest[k + 1] - rest[0]).length() > 0.0005:
					neu.append_array([rest[0], rest[k], rest[k + 1]])
		# Reste haben im Netz und in der Kollision dieselben Zahlen. Auf Zentimeter gerundet fielen zwei Schnitte
		# am selben Rest zusammen, und ein Stück der Kollision ginge verloren.
		fort[_dreieck(p, q, r) if idx[j] < anfang else [p, q, r]] = neu
		for e in neu:
			dazu.append(pos.size())
			pos.append(e)
	bleibt.append_array(dazu)
	return bleibt


## Der Rest eines Ausschnitts kann vom nächsten noch einmal geteilt worden sein.
static func _reste(fort: Dictionary, alt: Array) -> PackedVector3Array:
	var boden := PackedVector3Array()
	var teile: PackedVector3Array = fort[alt]
	for j in range(0, teile.size(), 3):
		var teil := [teile[j], teile[j + 1], teile[j + 2]]
		if fort.has(teil):
			boden.append_array(_reste(fort, teil))
		else:
			boden.append_array(teile.slice(j, j + 3))
	return boden


static func _dreieck(a: Vector3, b: Vector3, c: Vector3) -> Array:
	var e := [_mm(a), _mm(b), _mm(c)]
	e.sort()
	return e


## Rohdaten eines Sektors berichtigen, bevor Hausblöcke und Kollision daraus entstehen.
static func anpassen(e: Dictionary, abschnitte: Array, flaechen: PackedVector3Array) -> PackedVector3Array:
	if kennung(e.id).is_empty():
		return flaechen
	var plan: Dictionary = PLAN.data.sektoren[e.id]
	var ecken := _ecken(e.id)
	var fort := {}
	for i in abschnitte.size():
		var meta: Dictionary = e.abschnitte[i]
		var anzahl: int = abschnitte[i].pos.size()
		for viereck: Dictionary in plan.get("ausschnitt", []):
			if meta.a in viereck.arten:
				var punkte: PackedVector3Array = abschnitte[i].pos
				abschnitte[i].idx = _schneide_aus(viereck.ecken, punkte, abschnitte[i].idx, fort, anzahl)
				abschnitte[i].pos = punkte
		var pos: PackedVector3Array = abschnitte[i].pos
		var idx: PackedInt32Array = abschnitte[i].idx
		if String(meta.n).begins_with("LoD2_") and meta.a in ["Flachdach", "WandBeton", "Sockel"] and not ecken.is_empty():
			var bleibt := PackedInt32Array()
			for j in range(0, idx.size(), 3):
				if not (ecken.has(_mm(pos[idx[j]])) and ecken.has(_mm(pos[idx[j + 1]])) and ecken.has(_mm(pos[idx[j + 2]]))):
					bleibt.append_array(idx.slice(j, j + 3))
			abschnitte[i].idx = bleibt
		elif plan.belag.has(meta.n):
			var neu := _punkte(plan.belag[meta.n])
			for j in neu.size():
				idx.append(pos.size() + j)
			pos.append_array(neu)
			abschnitte[i].pos = pos
			abschnitte[i].idx = idx
		elif meta.n == "Bordstein_0":
			# Je sechs Ecken ein Stein. Zusammenziehen hält die Nummern der übrigen stabil.
			for nr: float in plan.steine:
				var s := int(nr) * 6
				# Je vier Dreiecke. Sie gehen auch aus der Kollision, über die Ecken allein träfe es den Weg daneben.
				for j in range(int(nr) * 12, mini(int(nr) * 12 + 12, idx.size()), 3):
					fort[_dreieck(pos[idx[j]], pos[idx[j + 1]], pos[idx[j + 2]])] = PackedVector3Array()
				for j in range(1, 6):
					if s + j < pos.size():
						pos[s + j] = pos[s]
			abschnitte[i].pos = pos
	if flaechen.is_empty():
		return flaechen
	var boden := PackedVector3Array()
	var anfang := 0
	for j in range(0, flaechen.size(), 3):
		if ecken.has(_mm(flaechen[j])) and ecken.has(_mm(flaechen[j + 1])) and ecken.has(_mm(flaechen[j + 2])):
			boden.append_array(flaechen.slice(anfang, j))
			anfang = j + 3
		elif not fort.is_empty():
			var alt := _dreieck(flaechen[j], flaechen[j + 1], flaechen[j + 2])
			if fort.has(alt):
				boden.append_array(flaechen.slice(anfang, j))
				boden.append_array(_reste(fort, alt))
				anfang = j + 3
	boden.append_array(flaechen.slice(anfang))
	for name: String in plan.belag:
		boden.append_array(_punkte(plan.belag[name]))
	return boden


## Profile, die der Sektor noch nicht selbst mitbringt.
static func fehlende(e: Dictionary) -> Array:
	if not hat(e.id):
		return []
	var da := {}
	for b: Dictionary in e.get("lechbruecken", []):
		da[b.name] = true
	return PLAN.data.sektoren[e.id].bruecken.filter(func(b: Dictionary) -> bool: return not da.has(b.name))


## Belag und Trittfläche einer nachgereichten Brücke.
static func deck(sektor: Node3D, bruecke: Dictionary, material: Callable) -> void:
	if not bruecke.has("deck") or bruecke.deck.is_empty():
		return
	var boden := PackedVector3Array()
	for teil: Dictionary in bruecke.deck:
		var p := _punkte(teil.p)
		var ecken := PackedVector3Array()
		for nr: float in teil.i:
			ecken.append(p[int(nr)])
		boden.append_array(ecken)
		if DisplayServer.get_name() == "headless":
			continue
		var felder := []
		felder.resize(Mesh.ARRAY_MAX)
		felder[Mesh.ARRAY_VERTEX] = ecken
		var netz := ArrayMesh.new()
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
		var instanz := MeshInstance3D.new()
		instanz.name = "%s_%s" % [bruecke.name, teil.a]
		instanz.mesh = netz
		instanz.material_override = material.call(teil.a, DECKFARBE)
		instanz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sektor.add_child(instanz)
	var form := ConcavePolygonShape3D.new()
	form.set_faces(boden)
	form.backface_collision = true
	var koll := CollisionShape3D.new()
	koll.shape = form
	var koerper := StaticBody3D.new()
	koerper.name = "%s_Deck" % bruecke.name
	koerper.add_child(koll)
	sektor.add_child(koerper)


static var _fuesse := {}


## Bäume und Wiesenbüschel, die im Einschnitt der B 17 standen, rücken auf die Böschung (Tools/baue_b17einschnitt.py).
## Wo jetzt Fahrbahn liegt, ist die Höhe NAN.
static func fuss(p: Vector3) -> Vector3:
	if _fuesse.is_empty():
		_fuesse[Vector2i.MAX] = NAN
		for f: Array in PLAN.data.get("fuesse",[]):
			_fuesse[Vector2i(roundi(f[0]*10.0),roundi(f[1]*10.0))] = NAN if f[2]==null else float(f[2])
	var ort := Vector2i(roundi(p.x*10.0),roundi(p.z*10.0))
	return Vector3(p.x,_fuesse[ort],p.z) if _fuesse.has(ort) else p


## Über dem Einschnitt führt die Straße auf einer Brücke weiter. Dort stehen weder Laternen noch Büsche am Rand.
static func im_einschnitt(id: String, p: Vector2) -> bool:
	for v: Dictionary in PLAN.data.sektoren.get(id,{}).get("ausschnitt",[]):
		if "Ground" in v.arten:
			var e: Array = v.ecken
			if Geometry2D.is_point_in_polygon(p,PackedVector2Array([Vector2(e[0],e[1]),Vector2(e[2],e[3]),Vector2(e[4],e[5]),Vector2(e[6],e[7])])):
				return true
	return false


## Neuer Bewuchs der Böschungen in diesem Sektor: "hangbaeume" wie in sektoren.json, "hangbuesche" als x, y, z, Größe.
static func bewuchs(art: String, k: Vector2i, groesse := 500.0) -> Array:
	return PLAN.data.get(art,[]).filter(func(o: Array) -> bool: return floori(o[0]/groesse)==k.x and floori(o[2]/groesse)==k.y)


## Das Straßennetz und die alten Rundkurse liegen durchweg 12 cm über dem Asphalt. Ohne
## Abzug schwebt jeder Wagen, der ihnen folgt.
const NETZHOEHE := 0.12


## Punkt des Straßennetzes auf den Asphalt oder das Brückendeck setzen.
static func netzpunkt(p: Vector3) -> Vector3:
	p.y -= NETZHOEHE
	p.y = hoehe(p)
	return p


## Fahrlinien auf die gebaute Oberfläche legen.
static func hoehen(weg: PackedVector3Array) -> void:
	for i in weg.size():
		weg[i].y = hoehe(weg[i])


## Lange gerade Netzkanten über eine Brücke unterteilen, sonst führe die Streife durch den Bogen.
static func verdichtet(weg: PackedVector3Array) -> PackedVector3Array:
	var neu := PackedVector3Array()
	for i in weg.size():
		if i > 0:
			var stuecke := floori(weg[i - 1].distance_to(weg[i]) / 8.0)
			for j in range(1, stuecke):
				var p := weg[i - 1].lerp(weg[i], j / float(stuecke))
				var y := hoehe(p)
				if absf(y - p.y) > 0.05:
					neu.append(Vector3(p.x, y, p.z))
		neu.append(weg[i])
	return neu


static func hoehe(p: Vector3) -> float:
	for f: Dictionary in PLAN.data.fahrbahnen:
		var g: Array = f.grenzen
		if p.x < g[0] or p.z < g[1] or p.x > g[2] or p.z > g[3]:
			continue
		var achse: Array = f.achse
		for i in range(1, achse.size()):
			var a := Vector2(achse[i - 1][0], achse[i - 1][2])
			var b := Vector2(achse[i][0], achse[i][2])
			var ort := Vector2(p.x, p.z)
			var t := (ort - a).dot(b - a) / (b - a).length_squared()
			if t < 0.0 or t > 1.0 or ort.distance_to(a.lerp(b, t)) > f.halb:
				continue
			var y := lerpf(achse[i - 1][1], achse[i][1], t)
			if absf(p.y - y) < 2.5:
				return y
	return p.y
