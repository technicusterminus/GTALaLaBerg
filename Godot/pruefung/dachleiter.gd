extends RefCounted
## Durchgehende Wege mit der Spielfigur, einschließlich Wende und Versetzung.
var foto := ""
var _w
var _l
var _p: Spieler
var _max_schritt := 0.0
var _handweg := 0.0
var _fussweg := 0.0
var _antrieb := 0.0


func _bild(name: String) -> void:
	if foto.is_empty():
		return
	await RenderingServer.frame_post_draw
	var pfad := foto+name+".png"
	if _w.get_viewport().get_texture().get_image().save_png(pfad) != OK:
		push_error("Aufnahme fehlt: "+pfad)


func _warte(frames: int) -> void:
	for i in frames:
		await _w.get_tree().physics_frame


func _ort() -> Vector3:
	return _l.to_local(_p.global_position)


func _weg(hoch: bool, umkehren: bool) -> bool:
	_w.innen.wechsle(_p)
	if not _l.aktiv() or _p.waffe.visible:
		return false
	var bild := false
	var wechsel := false
	var letzte := _p.global_position
	var hand := Vector3.ZERO
	var fuss := Vector3.ZERO
	var schritte := 0
	var hz := Engine.physics_ticks_per_second
	for i in range(7*hz):
		await _w.get_tree().physics_frame
		schritte += 1
		var jetzt := _p.global_position
		_max_schritt = maxf(_max_schritt,letzte.distance_to(jetzt))
		letzte = jetzt
		var lokal := _ort()
		if not _l.aktiv():
			break
		if lokal.y > 0.22 and lokal.y < _l.HOEHE-0.1 and lokal.z > -0.61:
			return false
		if lokal.y > 1.0 and lokal.y < 3.2 and is_instance_valid(_l._sk):
			var sk: Skeleton3D = _l._sk
			var h := sk.get_bone_global_pose(sk.find_bone("hand_l")).origin
			var f := sk.get_bone_global_pose(sk.find_bone("foot_l")).origin
			if hand == Vector3.ZERO:
				hand = h
				fuss = f
			_handweg = maxf(_handweg,h.distance_to(hand))
			_fussweg = maxf(_fussweg,f.distance_to(fuss))
		if lokal.y > 2.15 and not bild and hoch and not umkehren:
			bild = true
			_bild("Aufstieg")
		if umkehren and not wechsel and lokal.y > 1.36:
			wechsel = _l.wechsle(_p)
	_antrieb = maxf(_antrieb,float(schritte)/float(hz))
	await _warte(14)
	var soll: Vector3 = _l.OBEN if hoch and not umkehren else _l.UNTEN
	print("DACHLEITER Ende ",_ort()," soll ",soll," Schritte ",schritte)
	return not _l.aktiv() and (not umkehren or wechsel) and _ort().distance_to(soll)<0.12 and _p.is_on_floor()


func _dach_frei() -> bool:
	var start: Vector3 = _l.to_global(_l.OBEN)
	var ende: Vector3 = _l.HELI
	var raum := _p.get_world_3d().direct_space_state
	var ausnahme: Array[RID] = [_p.get_rid()]
	if _w.hubschrauber is CollisionObject3D:
		ausnahme.append(_w.hubschrauber.get_rid())
	for i in 73:
		var ort := start.lerp(ende,float(i)/72.0)
		var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*0.28,ort-Vector3.UP*0.3,1,ausnahme)
		var hit := raum.intersect_ray(q)
		if hit.is_empty() or absf(float(hit.position.y)-ende.y)>0.05:
			print("DACHLEITER Lücke bei ",ort)
			return false
	return true


func pruefe(welt, leiter) -> Dictionary:
	_w = welt
	_l = leiter
	_p = welt.spieler
	var lage := _p.global_transform
	var gesperrt := _p.gesperrt
	var tempo := _p.velocity
	var kamera := _p.kamera
	var blick := Vector3(kamera.yaw,kamera.pitch,kamera.folge_yaw)
	var waffe := _p.waffe.visible
	_p.gesperrt = false
	_p.velocity = Vector3.ZERO
	_p.global_position = _l.to_global(Vector3(0,0.10,-2.16))
	kamera.yaw = _l.WINKEL+PI
	kamera.pitch = -0.14
	kamera.folge_yaw = NAN
	await _warte(33)
	var ergebnis := {}
	ergebnis.leiter_fuss = _p.is_on_floor() and absf(_ort().y)<0.05 and _w.innen.angebot(_p.global_position).contains("Dachleiter hoch")
	ergebnis.leiter_bereich = _l.angebot(_l.to_global(Vector3(0,2.1,-0.75))).is_empty() and _l.angebot(_l.to_global(Vector3(0,0,0.13))).is_empty()
	print("DACHLEITER Start ",_ort()," Boden ",_p.is_on_floor()," Angebot ",_w.innen.angebot(_p.global_position))
	await _bild("Vorplatz")
	ergebnis.leiter_auf = await _weg(true,false)
	ergebnis.leiter_clip = _handweg>0.08 and _fussweg>0.08
	ergebnis.leiter_dach = _dach_frei() and _w.innen.angebot(_p.global_position).contains("Dachleiter hinunter")
	var heli = _w.hubschrauber
	ergebnis.leiter_schluessel = is_instance_valid(heli) and not heli.gesperrt_fuer_spieler() and heli.sperrtext().is_empty()
	ergebnis.leiter_rettungsheli = is_instance_valid(heli) and heli.art == Sonderfahrzeug.Art.HUBSCHRAUBER and heli.flugschule == null
	await _bild("Flachdach")
	ergebnis.leiter_ab = await _weg(false,false)
	ergebnis.leiter_wende = await _weg(true,true)
	ergebnis.leiter_stetig = _max_schritt<0.15 and _antrieb<6.0 and _antrieb>2.0
	ergebnis.leiter_frei = _p.is_physics_processing() and _p.kann_interagieren() and _p.waffe.visible==waffe
	_w.innen.wechsle(_p)
	await _warte(30)
	var haengt: bool = _l.aktiv()
	var ziel: Vector3 = _l.to_global(Vector3(0,0,-2.4))
	_p.setze_auf_boden(ziel)
	await _warte(14)
	ergebnis.leiter_versetzung = haengt and not _l.aktiv() and _p.is_physics_processing() and _p.global_position.distance_to(ziel)<0.18
	print("DACHLEITER Maximalschritt ",_max_schritt," längster Weg [s] ",_antrieb," Hand ",_handweg," Fuß ",_fussweg)
	_p.global_transform = lage
	_p.velocity = tempo
	_p.gesperrt = gesperrt
	kamera.yaw = blick.x
	kamera.pitch = blick.y
	kamera.folge_yaw = blick.z
	return ergebnis
