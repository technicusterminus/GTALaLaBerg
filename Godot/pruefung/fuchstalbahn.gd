extends "res://pruefung/alltagstest.gd"
## Die Fahrt wird mit normalen Tasten durchgeführt. Im Zeitraffer wird nur
## der Takt des Zuges weitergeschaltet, nie dessen Position oder Fahrplan.
var zug
var figur
var proben := 0
var spruenge := 0
var spitze := 0.0
var anzug := 0.0
var bremsung := 0.0
var offen_gequert := 0
var gequert := {}


func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	proben += 1
	if not ok:
		fehler += 1
	print("FUCHSTAL ", titel, " ok=", ok, " ", wert)


func _tippe() -> void:
	for an in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_F
		e.keycode = KEY_F
		e.pressed = an
		Input.parse_input_event(e)
		await process_frame
	await _warte(3)


func _takt() -> void:
	var start: float = zug.strecke
	var vorher: float = zug.tempo
	zug._physics_process(0.1)
	var schritt := absf(zug.strecke-start)
	if schritt > 4.001 or absf(schritt-(vorher+zug.tempo)*0.05) > 0.003:
		spruenge += 1
	anzug = maxf(anzug,(zug.tempo-vorher)*10.0)
	bremsung = maxf(bremsung,(vorher-zug.tempo)*10.0)
	spitze = maxf(spitze, zug.tempo)
	for u in zug.uebergaenge:
		if absf(u.bei-zug.strecke) < 19.0 and zug.tempo > 0.0:
			gequert[u] = true
			if not u.zu or (u.gesichert and u.stellung < 1.0):
				offen_gequert += 1


func _sicht(titel: String, ort: Vector3, ziel: Vector3) -> void:
	if bild.is_empty():
		return
	var alt := root.get_camera_3d()
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.global_position = ort
	kamera.look_at(ziel)
	kamera.fov = 58.0
	kamera.make_current()
	welt.hud.hide()
	welt.karte.hide()
	await _warte(18)
	await _foto(titel)
	welt.karte.show()
	welt.hud.show()
	alt.make_current()
	kamera.queue_free()


func _halt(nr: int) -> void:
	var west := 0
	var ost := 0
	var ausgaenge := 0
	for t: Dictionary in zug.tueren:
		if t.wagen.global_basis.x.x*t.seite < 0:
			if t.sperre.disabled:
				west += 1
			var ziel: Vector3 = zug.ausgang(t)
			if ziel.is_finite() and zug.einstieg(ziel) == t:
				ausgaenge += 1
		else:
			var falsch: Vector3 = t.wagen.to_global(Vector3(t.seite*2.85,0.49,t.z))
			if not t.sperre.disabled and zug.einstieg(falsch).is_empty():
				ost += 1
	_pruefe("Halteposition", zug.offen() and zug.letztes_ziel == nr and absf(zug.strecke-zug.halte[nr]) < 0.03, [nr,zug.haltestelle(),zug.strecke])
	_pruefe("Westseite", west == 4 and ost == 4 and ausgaenge == 4, [west,ost,ausgaenge])
	var gewechselt := 0
	for g in zug.gruppen:
		if g.eingestiegen and g.ausgestiegen and g.an_bord.get_parent() == g.wagen and g.wartende[nr].get_parent() == g:
			gewechselt += 1
	_pruefe("Fahrgastwechsel", gewechselt == 2, [nr,gewechselt])
	_pruefe("Zuganzeige", zug._innenanzeigen[0].text.contains(zug.streckenplan[zug.station]) and zug._anzeigen[0].text.contains(zug.fahrtziel()), [zug._innenanzeigen[0].text, zug._anzeigen[0].text])


func _einsteigen() -> bool:
	await _tippe()
	var ok: bool = welt.zugtuer.get("zug") == zug and figur.get_parent() in zug.wagen
	_pruefe("Fensterplatz", ok and not figur.visible and not figur.is_physics_processing(), [figur.global_position,welt.hud.hinweis])
	return ok


func _aussteigen(nr: int) -> bool:
	var ziel: Vector3 = welt._bahnsteig_ausgang()
	await _tippe()
	await _warte(14)
	var ok: bool = welt.zugtuer.is_empty() and figur.visible and figur.is_physics_processing() and figur.get_parent() == welt
	_pruefe("Ausstieg", ok and figur.is_on_floor() and figur.global_position.distance_to(ziel) < 0.24, [nr,figur.global_position,ziel])
	return ok


func _fahrt(nr: int, fotos: bool) -> void:
	var vorher: int = zug.letztes_ziel
	var zeit := 0.0
	for i in 150:
		if zug.wartezeit <= 0.0:
			zeit += 0.1
		_takt()
	await _warte(4)
	# Der Hinweis entsteht je gezeichnetem Bild. Vier Physikschritte passen in ein einziges.
	var frist := Time.get_ticks_msec()+600
	while not welt.hud.hinweis.contains("Fuchstalbahn") and Time.get_ticks_msec()<frist:
		await process_frame
	var offen := 0
	for t: Dictionary in zug.tueren:
		if t.sperre.disabled:
			offen += 1
	_pruefe("Unterwegs", zug.tempo > 1 and offen == 0 and welt.hud.hinweis.contains("Fuchstalbahn"), [zug.tempo, offen, welt.hud.hinweis])
	await _tippe()
	_pruefe("Ausstieg_gesperrt", welt.zugtuer.get("zug") == zug, figur.global_position)
	var im_tal := false
	for i in 4200:
		if zug.wartezeit <= 0.0:
			zeit += 0.1
		_takt()
		if fotos and not im_tal and zug.strecke > 3180:
			im_tal = true
			await _warte(40)
			var ort: Vector3 = figur.global_position
			await _sicht("Fahrt",ort+Vector3(-37,14,24),ort)
			await _foto("Fensterplatz")
			if "--regen" in OS.get_cmdline_user_args():
				var wetter = welt.wetter
				var matrix: Transform3D = wetter._fensterregen.get_shader_parameter("welt_in_wagen")
				var innen: Vector3 = matrix * root.get_camera_3d().global_position
				var halb: Vector3 = wetter._fensterregen.get_shader_parameter("halbe_groesse")
				_pruefe("Fensterregen",wetter._tropfen.emitting and wetter._tropfen.material_override == wetter._fensterregen and AABB(-halb,2.0*halb).has_point(innen),innen)
		if zug.letztes_ziel == nr and zug.wartezeit > 0.0 and zug.wartezeit < 3.6:
			break
	await _warte(32)
	var dauer: float = [156.2,53.3,59.5][mini(nr,vorher)]
	_pruefe("Fahrzeit",absf(zeit-dauer)<0.25,[vorher,nr,zeit])
	_halt(nr)


## Von Unterdießen bis Geratshof mit der Leertaste. Danach muss dort Boden liegen.
func _vorspulen() -> void:
	await _tippe()
	for i in 90:
		_takt()
	var vorher: float = zug.strecke
	_pruefe("Vorspulen_angeboten",zug.kann_spulen() and welt.zugtuer.get("zug") == zug,vorher)
	var e := InputEventAction.new()
	e.action = "springen"
	e.pressed = true
	Input.parse_input_event(e)
	var frist := Time.get_ticks_msec()+20000
	# Eingaben wirken erst mit dem nächsten Bild, das länger dauern kann als vier Physikschritte.
	while not zug.spult and Time.get_ticks_msec() < frist:
		await process_frame
	e = InputEventAction.new()
	e.action = "springen"
	Input.parse_input_event(e)
	while zug.spult and Time.get_ticks_msec() < frist:
		await process_frame
	_pruefe("Vorgespult",not zug.spult and absf(zug.strecke-zug.halte[2]-zug.VORLAUF) < 40.0 and not zug.kann_spulen(),[vorher,zug.strecke])
	for i in 600:
		_takt()
		if zug.letztes_ziel == 2 and zug.wartezeit > 0.0 and zug.wartezeit < 3.6:
			break
	await _warte(20)
	await _aussteigen(2)


func _flur() -> void:
	var datei := FileAccess.open("res://strecke/flurholz.bin",FileAccess.READ)
	var anzahl := 0
	var behalten := 0
	var konflikte := 0
	for i in datei.get_32():
		var ecke := Vector2i(datei.get_32(),datei.get_32())
		# Kachelpositionen sind vorzeichenbehaftet gespeichert.
		ecke = Vector2i(ecke.x,ecke.y)
		datei.get_32()
		for art in 3:
			var n := datei.get_32()
			if n == 0: continue
			anzahl += n
			var daten: PackedFloat32Array = zug.lichte_flur(ecke,datei.get_buffer(n*64).to_float32_array())
			behalten += daten.size() >> 4
			for j in range(0,daten.size(),16):
				var z := daten[j+11]
				if z <= 7720.0 and absf(daten[j+3] - zug.damm._bei(z).x) < 5.0:
					konflikte += 1
	_pruefe("Flur_frei", konflikte == 0 and anzahl-behalten == 16,[anzahl,behalten,konflikte])


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec()+100000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.auto == null:
		_pruefe("Welt", false, "Start abgelaufen")
		quit(1)
		return
	zug = welt.sued.bahn
	_flur()
	figur = welt.spieler
	zug.set_physics_process(false)
	var rb = welt.bahn
	_pruefe("Zwei_Linien",rb != zug and rb.linie == "RB 69" and rb.bahnsteigseite == 1 and rb.bahnsteige == 2 and rb.wagen.size() == 2 and zug.wagen.size() == 2, [rb.name,zug.name])
	_pruefe("Strecke",zug.halte.size() == 4 and absf(zug.halte[1]-zug.halte[0]-5300) < 2 and absf(zug.halte[2]-zug.halte[0]-6487.9) < 1 and absf(zug.halte[3]-zug.halte[0]-7922.5) < 1 and zug.halte[0] > 28 and zug.gleis.get_baked_length()-zug.halte[3] > 28, zug.halte)
	for i in 230:
		_takt()
	await _warte(5)
	var tuer: Dictionary = {}
	for t: Dictionary in zug.tueren:
		if t.sperre.disabled and t.z > 0:
			tuer = t
			break
	if tuer.is_empty() or not zug.ausgang(tuer).is_finite():
		_pruefe("Start_betretbar",false,zug.wartezeit)
		quit(1)
		return
	await welt._gehe_zu(zug.ausgang(tuer))
	await _warte(42)
	_halt(0)
	var p: Vector3 = figur.global_position
	await _sicht("Landsberg",p+Vector3(-23,5.6,-8),p+Vector3(1,1,0))
	_pruefe("F_Hinweis",welt.hud.hinweis.contains("Fuchstalbahn") and welt.hud.hinweis.contains("einsteigen"),[welt.hud.hinweis,figur.global_position])
	for nr: int in [1,2,3,2,1,0]:
		if not await _einsteigen():
			break
		await _fahrt(nr, nr == 1 and zug.richtung > 0)
		if not await _aussteigen(nr):
			break
		p = figur.global_position
		if nr == 1 and zug.richtung > 0:
			await _sicht("Ellighofen",p+Vector3(-16,6.2,17),p+Vector3(1,1,0))
		elif nr == 2 and zug.richtung > 0:
			await _sicht("Geratshof",p+Vector3(-22,7.5,21),p+Vector3(3,1,0))
		elif nr == 3:
			await _sicht("Unterdiessen",p+Vector3(26,12,-28),p+Vector3(2,1,-2))
	_pruefe("Rundfahrt",zug.letztes_ziel == 0 and zug.richtung == 1 and spruenge == 0 and spitze >= 39.99 and spitze <= 40.01,[spruenge, spitze])
	_pruefe("Anzug_und_Bremsung",absf(anzug-1.6)<0.01 and absf(bremsung-1.8)<0.01,[anzug,bremsung])
	_pruefe("Uebergaenge_gesichert",gequert.size() == zug.uebergaenge.size() and offen_gequert == 0,[gequert.size(),offen_gequert])
	var noch_zu := 0
	for u in zug.uebergaenge:
		noch_zu += int(u.zu)
	_pruefe("Uebergaenge_wieder_offen",noch_zu == 0,noch_zu)
	# Erst nach der abgeschlossenen Rundfahrt getrennt testen, ob der unbesetzte
	# Sonderzug auch bei Anreise aus dem Süden zur Verfügung steht.
	if welt.zugtuer.is_empty():
		var sued: Transform3D = zug.wagenlage(0,zug.halte[3])
		await welt._gehe_zu(sued*Vector3(2.85,0.54,5.33))
		await _warte(30)
		for i in 210:
			_takt()
		await _warte(4)
		_pruefe("Bereitstellung_Sued",zug.letztes_ziel == 3 and zug.offen() and not zug.einstieg(figur.global_position).is_empty(), [zug.letztes_ziel,figur.global_position])
		await _vorspulen()
	print("FUCHSTAL_ENDE proben=",proben," fehler=",fehler)
	quit(0 if fehler == 0 else 1)
