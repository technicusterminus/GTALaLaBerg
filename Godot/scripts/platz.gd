class_name Platz
extends Node
## Leben auf dem Hauptplatz, nach den Fotos: Markisen ueber den Laeden, davor
## Cafes mit Marktschirmen, Bistrotischen und Stuehlen, dazwischen Blumenkuebel
## und Baenke. Die Modelle baut Tools/baue_platzmoebel.py.
##
## Verteilt wird entlang des Platzumrisses aus orte.json: alle 7 m ein Strahl
## waagerecht zur Hausfront. Trifft er eine Wand, sitzt dort die Markise und
## davor auf dem Pflaster das Cafe; trifft er nichts (eine Gasse muendet), bleibt
## die Stelle frei. Gesetzt wird einmal, sobald die vier Sektoren um den Platz
## samt Kollision stehen - der Platz liegt genau auf einer Sektorgrenze.

const SCHRITT_M := 7.0

var stadt: Stadt
var gesetzt := {}              ## Modellname -> Anzahl, fuer Pruefung und Fotomodus

var _umriss: Array[Vector2] = []
var _netze := {}
var _fertig := false


func _ready() -> void:
	var o = JSON.parse_string(FileAccess.get_file_as_string("res://daten/orte.json"))
	if o == null:
		return
	for p: Dictionary in o["plaetze"]:
		if p["n"] == "Hauptplatz":
			var z: Array = p["p"]
			for i in range(0, z.size() - 1, 2):
				_umriss.append(Vector2(z[i], z[i + 1]) / 100.0)
	for name in ["Sonnenschirm", "Bistrotisch", "Stuhl", "Blumenkuebel", "Bank", "Markise"]:
		var pfad := "res://daten/modelle/Platz_%s.glb" % name
		if ResourceLoader.exists(pfad):
			var szene := (load(pfad) as PackedScene).instantiate()
			var mis := szene.find_children("*", "MeshInstance3D", true, false)
			if mis.size() > 0:
				_netze[name] = (mis[0] as MeshInstance3D).mesh
			szene.free()
	if _umriss.size() >= 3 and _netze.size() == 6:
		stadt.sektor_bereit.connect(_sektor_bereit)


func _sektor_bereit(_id: String) -> void:
	if _fertig:
		return
	# Alle Sektoren, die der Platz beruehrt, muessen stehen.
	var noetig := {}
	for p in _umriss:
		noetig[stadt.sektor_an(Vector3(p.x, 0, p.y))] = true
	for k: Vector2i in noetig:
		var e: Dictionary = stadt.eintrag_fuer(Vector3((k.x + 0.5) * stadt.sektorgroesse, 0, (k.y + 0.5) * stadt.sektorgroesse))
		if e.is_empty() or not stadt.ist_geladen(e["id"]):
			return
	_fertig = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	_verteile()


func _verteile() -> void:
	var raum := stadt.get_world_3d().direct_space_state
	var lagen := {}
	for name: String in _netze:
		lagen[name] = [] as Array[Transform3D]
	var n := _umriss.size()
	for i in n:
		var a := _umriss[i]
		var b := _umriss[(i + 1) % n]
		var laenge := a.distance_to(b)
		if laenge < SCHRITT_M:
			continue
		var d := (b - a) / laenge
		var innen := Vector2(-d.y, d.x)       # der Umriss laeuft gegen den Uhrzeigersinn
		var s := SCHRITT_M * 0.5
		var k := 0
		while s < laenge - SCHRITT_M * 0.3:
			var p := a + d * s
			k += 1
			s += SCHRITT_M
			var boden := _boden(raum, p + innen * 4.0)
			if is_nan(boden):
				continue
			# Die Hausfront: waagerechter Strahl in drei Metern Hoehe nach aussen.
			var von := Vector3(p.x + innen.x * 6.0, boden + 3.0, p.y + innen.y * 6.0)
			var nach := Vector3(p.x - innen.x * 5.0, boden + 3.0, p.y - innen.y * 5.0)
			var q := PhysicsRayQueryParameters3D.create(von, nach)
			q.collision_mask = 1
			var wand := raum.intersect_ray(q)
			if wand.is_empty():
				continue  # eine Gasse muendet hier
			var front := Vector2(wand["position"].x, wand["position"].z)
			var richtung := Vector2(wand["normal"].x, wand["normal"].z).normalized()
			if richtung.dot(innen) < 0.3:
				continue
			var gierung := atan2(-richtung.x, -richtung.y)   # Modellvorderseite (-Z) zum Platz
			var basis := Basis(Vector3.UP, gierung)
			var los := hash(Vector2i(i, k)) % 100
			var boden_front := _boden(raum, front + richtung * 1.2)
			if is_nan(boden_front):
				continue
			# Markise ueber dem Laden: gut die Haelfte der Fronten.
			if los < 60:
				lagen["Markise"].append(Transform3D(basis, Vector3(front.x, boden_front + 3.15, front.y) + Vector3(richtung.x, 0, richtung.y) * 0.05))
			if los < 38:
				# Cafe: Schirm 3,2 m vor der Front, darunter zwei Tische mit Stuehlen.
				var mitte := front + richtung * 3.3
				var y := _boden(raum, mitte)
				if is_nan(y):
					continue
				lagen["Sonnenschirm"].append(Transform3D(basis, Vector3(mitte.x, y, mitte.y)))
				for seite: float in [-0.85, 0.85]:
					var t: Vector2 = mitte + d * seite
					lagen["Bistrotisch"].append(Transform3D(basis, Vector3(t.x, y, t.y)))
					for w: float in [0.0, 2.1, 4.2]:
						var wink: float = gierung + w + float(los) * 0.01
						var stuhl: Vector2 = t + Vector2(sin(wink), cos(wink)) * 0.55
						lagen["Stuhl"].append(Transform3D(Basis(Vector3.UP, wink + PI), Vector3(stuhl.x, y, stuhl.y)))
			elif los < 62:
				var kp := front + richtung * 0.8
				var y := _boden(raum, kp)
				if not is_nan(y):
					lagen["Blumenkuebel"].append(Transform3D(basis, Vector3(kp.x, y, kp.y)))
			elif los < 74:
				var bp := front + richtung * 1.4
				var y := _boden(raum, bp)
				if not is_nan(y):
					lagen["Bank"].append(Transform3D(basis, Vector3(bp.x, y, bp.y)))
	for name: String in lagen:
		var liste: Array[Transform3D] = lagen[name]
		gesetzt[name] = liste.size()
		if liste.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _netze[name]
		mm.instance_count = liste.size()
		for j in liste.size():
			mm.set_instance_transform(j, liste[j])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.name = "Platz_" + name
		inst.visibility_range_end = 400.0
		stadt.add_child(inst)
	print("LALABERG_PLATZ %s" % gesetzt)


func _boden(raum: PhysicsDirectSpaceState3D, p: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 200, p.y), Vector3(p.x, -50, p.y))
	q.collision_mask = 1
	var t := raum.intersect_ray(q)
	if t.is_empty() or t["normal"].y < 0.85:
		return NAN
	return t["position"].y
