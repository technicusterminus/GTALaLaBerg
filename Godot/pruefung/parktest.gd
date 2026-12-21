extends SceneTree
## Physische Parkhüllen, echte Bewegung und Deckung am nächstgelegenen freien Fahrzeugrand.
## Verdeckter Aufruf mit -s res://pruefung/parktest.gd -- --spielbeginn=frei --bild=Pfad

var fehler := 0
var bild := ""
var welt

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()

func _pruefe(name: String, ok: bool, wert) -> void:
	print("PARK ", name, " ok=",ok," ",wert)
	if not ok:
		fehler += 1

func _warte(schritte: int) -> void:
	for i in schritte:
		await physics_frame

func _foto(name: String) -> void:
	if not bild.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(bild+"_"+name+".png")

func _suche(plaetze: Array, s) -> Dictionary:
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	var modelle = load("res://scripts/wagenmesh.gd")
	for p: Dictionary in plaetze:
		if p.frei or not p.get("geprueft",false) or p.modell not in ["klein", "limousine", "kombi"]:
			continue
		var t: Transform3D = p.lage
		var breite: float = modelle.masse(p.modell).y * 0.5
		for seite in [1.0, -1.0]:
			var n := t.basis.z.slide(Vector3.UP).normalized() * float(seite)
			var start := t.origin + n * (breite + 1.65)
			var b := raum.intersect_ray(PhysicsRayQueryParameters3D.create(start + Vector3.UP*2.7, start - Vector3.UP, 1, [s.get_rid()]))
			if b.is_empty() or absf(b.position.y - start.y)>0.12 or b.normal.y<0.98:
				continue
			var q := PhysicsRayQueryParameters3D.create(start+Vector3.UP*0.65, t.origin + Vector3.UP*0.65, 17, [s.get_rid()])
			var h := raum.intersect_ray(q)
			if not h.is_empty() and h.collider == p.get("ziel") and h.normal.dot(n) > 0.98:
				# Die Figur darf beim Aufstellen nicht bereits in einem anderen Wagen stecken.
				if s.test_move(Transform3D(Basis.IDENTITY,start+Vector3.UP*0.22),-n*0.75):
					continue
				return {"platz":p, "ort":start, "normale":n, "breite":breite}
	return {}

func _lauf() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null:
		await physics_frame
	await _warte(140)
	var v = welt.verkehr
	var s = welt.spieler
	var d = root.get_node("Deckung")
	var plaetze := []
	var huellen := 0
	var gleich := 0
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	for feld in v.parkfelder.values():
		for p: Dictionary in feld:
			if p.frei:
				continue
			plaetze.append(p)
			if not p.has("ziel"):
				continue
			var ort: Vector3 = p.lage.origin
			var strahl := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*5, ort,16)
			var hit := raum.intersect_ray(strahl)
			if not hit.is_empty() and hit.collider == p.ziel:
				huellen += 1
			if p.lage.is_equal_approx(p.ziel.transform) and p.lage.is_equal_approx(p.nah.get_instance_transform(p.id)):
				gleich += 1
	_pruefe("alle_physisch", plaetze.size() == v.geparkt and huellen == v.geparkt and huellen > 1000, [huellen,v.geparkt])
	_pruefe("sichtbar_gleich_physik", gleich == v.geparkt, gleich)
	var spawn: Vector3 = s.global_position
	plaetze.sort_custom(func(a,b):return a.lage.origin.distance_squared_to(spawn)<b.lage.origin.distance_squared_to(spawn))
	var fund := _suche(plaetze,s)
	_pruefe("zugang", not fund.is_empty(),fund.get("ort"))
	if fund.is_empty():
		quit(1)
		return
	var platz: Dictionary = fund.platz
	var n: Vector3 = fund.normale
	var ort: Vector3 = platz.lage.origin
	var kapsel := s._spielform.shape as CapsuleShape3D
	var stehend := kapsel.height
	for probe in ["anlaufen","deckung"]:
		s.setze_auf_boden(fund.ort)
		welt.kamera.yaw = atan2(n.x,n.z)
		await _warte(35)
		if probe == "anlaufen":
			var k := KinematicCollision3D.new()
			var trifft: bool = s.test_move(Transform3D(Basis.IDENTITY,s.global_position + Vector3.UP*0.12), -n*3.0,k)
			_pruefe("koerper", trifft and k.get_collider() == platz.ziel, s.collision_mask)
			Input.action_press("vorwaerts")
			await _warte(58)
			Input.action_release("vorwaerts")
			var abstand: float = (s.global_position - ort).dot(n)-fund.breite
			_pruefe("kein_durchlaufen", abstand>=0.25 and abstand<0.65, abstand)
		else:
			d.umschalten()
			await _warte(65)
			var abstand: float = (s.global_position - ort).dot(n)-fund.breite
			_pruefe("deckung",d.in_deckung and d.normale.dot(n)>0.95 and abstand>=0.25 and abstand<0.7,[abstand,s._gang.pose])
			_pruefe("hocke",kapsel.height<1.27 and is_equal_approx(kapsel.height*0.5,s._spielform.position.y),kapsel.height)
		await _foto(probe)
	s._zielt_bis = Time.get_ticks_msec() / 1000.0 + 1.0
	await _warte(5)
	_pruefe("aufrichten",d.in_deckung and is_equal_approx(kapsel.height,stehend),kapsel.height)
	s._zielt_bis = 0.0
	await _warte(5)
	_pruefe("erneut_geduckt",kapsel.height<1.27,kapsel.height)
	var anzahl: int = v.geparkt
	var alt = platz.ziel
	var fahrzeug = v.uebernehme_parker(platz,false)
	await _warte(24)
	_pruefe("uebernahme",platz.frei and not is_instance_valid(alt) and platz.wagen == fahrzeug and v.geparkt==anzahl-1, v.geparkt)
	_pruefe("deckung_geloest", not d.aktiv() and is_equal_approx(kapsel.height,stehend),[d.aktiv(),kapsel.height])
	print("PARK_ENDE fehler=",fehler)
	quit(0 if fehler == 0 else 1)
