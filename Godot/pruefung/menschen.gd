extends SceneTree
## Paket 5, Menschen: Wie Passanten auf den Spieler reagieren. Bedrohen (zielen) -> Haende hoch,
## danach Flucht und Anruf bei der Polizei; Anrempeln im Lauf -> Stolpern und ein Wort; nah
## vorbeigehen -> der Kopf folgt; Gewalt in der Naehe -> Zeugen fliehen; harmloses Gehen -> nichts.
##   ... -s res://pruefung/menschen.gd -- --spielbeginn=frei --bild=<Pfad ohne Endung>

var welt
var fehler := 0
var bild := ""
var reaktionen: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()


func _check(name: String, ok: bool, wert: String) -> void:
	if not ok:
		fehler += 1
	print("MENSCHEN %s %s %s" % ["ok" if ok else "FEHLT", name, wert])


func _sek(s: float) -> void:
	var ende := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < ende:
		await process_frame


func _foto(name: String) -> void:
	if bild == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s_%s.png" % [bild, name])


func _achse(nr: int, wert: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = nr as JoyAxis
	e.axis_value = wert
	Input.parse_input_event(e)


func _los() -> void:
	for a in ["vorwaerts", "rueckwaerts", "links", "rechts", "rennen"]:
		Input.action_release(a)
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)


func _ist_passant(n: Node) -> bool:
	return n.get_script() != null and String(n.get_script().resource_path).ends_with("/passant.gd")


func _passanten() -> Array:
	var l := []
	for n in welt.get_tree().get_nodes_in_group("verletzbar"):
		if _ist_passant(n) and not n.ist_ausgeschaltet() and not n.in_panik():
			l.append(n)
	return l


## Ein echter Passant mit Figur, allein (niemand in 5 m), nicht im Gespraech, nicht auf dem Platz.
func _einzelner(nahe: Vector3, schon: Array = []) -> Node:
	var alle := _passanten()
	var bester = null
	var nah := INF
	for n in alle:
		if n in schon or n.im_gespraech() or n.platzphase != 0 or not n.weg.gueltig():
			continue
		if n._figur != null and (not n._figur.echt or n._figur.mensch_name == "Rollstuhlfahrer" or n._figur.mensch_name.begins_with("Frau_strasse")):
			continue
		var l: float = n.global_position.distance_to(nahe)
		if l >= nah:
			continue
		var allein := true
		for m in alle:
			if m != n and m.global_position.distance_to(n.global_position) < 5.0:
				allein = false
				break
		if allein:
			nah = l
			bester = n
	return bester


## Wartet, bis die Figur des Passanten in der Naehe aufgebaut ist (hoechstens 4 s).
func _figur_da(p) -> bool:
	var ende := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < ende:
		if p._figur != null and p._figur.echt and _skelett(p) != null:
			return true
		await process_frame
	return false


func _blicke(ziel: Vector3, hoehe := 1.3) -> void:
	var s = welt.spieler
	var d: Vector3 = ziel - s.global_position
	welt.kamera.yaw = atan2(-d.x, -d.z)
	var waag := Vector2(d.x, d.z).length()
	welt.kamera.pitch = atan2(d.y + hoehe - 1.5 - 0.3, waag)


func _stelle(p: Vector3) -> void:
	var s = welt.spieler
	s.setze_auf_boden(Vector3(p.x, p.y + 1.0, p.z))
	s.velocity = Vector3.ZERO
	await _sek(0.5)
	await _spielbar()


## Laeuft eine Filmszene (eine Figur der Geschichte spricht den Spieler an), ist er gesperrt:
## warten, bis man wieder frei spielen kann.
func _spielbar() -> void:
	var s = welt.spieler
	var pad = root.get_node("Gamepad")
	var ende := Time.get_ticks_msec() + 40000
	var gewartet := false
	while (not s.kann_interagieren() or s.gesperrt or pad.lage != pad.Lage.FUSS) and Time.get_ticks_msec() < ende:
		gewartet = true
		await process_frame
	if gewartet:
		print("MENSCHEN_HINWEIS Filmszene abgewartet")
		await _sek(0.5)


func _knochen(p, name: String) -> Vector3:
	var sk: Skeleton3D = null
	for k in p._figur.find_children("*", "Skeleton3D", true, false):
		sk = k
	if sk == null:
		return Vector3.INF
	var i := sk.find_bone(name)
	return Vector3.INF if i < 0 else sk.global_transform * sk.get_bone_global_pose(i).origin


func _skelett(p) -> Skeleton3D:
	for k in p._figur.find_children("*", "Skeleton3D", true, false):
		return k
	return null


func _vorn(p) -> Vector3:
	var b: Vector3 = p.weg.blick
	if b.length_squared() < 0.01:
		b = -p._instanz.global_basis.z
	b.y = 0.0
	return b.normalized()


func _gier_zu(p, ziel: Vector3) -> float:
	var d: Vector3 = ziel - p.global_position
	var soll := atan2(-d.x, -d.z)
	return rad_to_deg(absf(angle_difference(p._gier, soll)))


func _lauf() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	welt = current_scene
	var frist := Time.get_ticks_msec() + 70000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.auto == null:
		_check("welt", false, "nicht geladen")
		quit(1)
		return
	welt.drehbuch.automatisch = false
	await _sek(1.5)
	welt.polizei.set_physics_process(false)
	reaktionen = root.get_node_or_null("Reaktionen")
	var s = welt.spieler
	var pad = root.get_node("Gamepad")
	frist = Time.get_ticks_msec() + 30000
	while (not s.kann_interagieren() or pad.lage != pad.Lage.FUSS) and Time.get_ticks_msec() < frist:
		if pad.lage == pad.Lage.WAGEN and welt.aktuelles_auto != null:
			welt._aussteigen()
			await _sek(1.0)
		await process_frame
	s.waehle_waffe(0)
	await _sek(2.0)
	print("MENSCHEN_START passanten=%d" % _passanten().size())
	await _bedrohung(s)
	await _blick(s)
	await _rempeln(s, true)
	await _rempeln(s, false)
	await _zeugen(s)
	await _fehlalarm(s)
	_sprueche()
	_kosten()
	_los()
	print("MENSCHEN_ENDE fehler=%d" % fehler)
	quit(0 if fehler == 0 else 1)


# --- Bedrohen -----------------------------------------------------------------------------

func _bedrohung(s) -> void:
	var p = _einzelner(s.global_position)
	if p == null:
		_check("bedroht_passant", false, "keiner gefunden")
		return
	p._pause_bis = p._jetzt() + 6.0
	await _stelle(p.global_position + Vector3(12, 0, 0))
	if not await _figur_da(p):
		_check("bedroht_passant", false, "keine Figur")
		return
	p._pause_bis = 0.0
	await _sek(0.3)
	var vorn := _vorn(p)
	# 8 m vor dem Passanten, er geht auf den Spieler zu.
	await _stelle(p.global_position + vorn * 8.0)
	var punkte: float = welt.polizei._punkte
	_blicke(p.global_position)
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	var t0 := Time.get_ticks_msec()
	var t_halt := INF
	var hoch := false
	var gesicht := 180.0
	while Time.get_ticks_msec() - t0 < 2500:
		_blicke(p.global_position)
		# Die Haltung nach Animation und Koerpersprache: direkt nach dem Skelett-Update lesen.
		var sk0 := _skelett(p)
		if sk0 != null:
			await sk0.skeleton_updated
		else:
			await process_frame
		var kopf := _knochen(p, "head")
		var l := _knochen(p, "hand_l")
		var r := _knochen(p, "hand_r")
		hoch = kopf.is_finite() and l.y > kopf.y + 0.05 and r.y > kopf.y + 0.05
		if hoch and p._tempo_jetzt < 0.05 and t_halt == INF:
			t_halt = (Time.get_ticks_msec() - t0) / 1000.0
		await process_frame
	gesicht = _gier_zu(p, s.global_position)
	await _foto("bedroht")
	_check("bedroht_haende_hoch", t_halt <= 0.8, "steht mit erhobenen Haenden nach %.2f s (Haende oben=%s)" % [t_halt, hoch])
	_check("bedroht_schaut_hin", gesicht < 35.0, "Koerper zum Spieler %.0f Grad" % gesicht)
	# Waffe runter: er rennt davon und ruft die Polizei.
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	welt.kamera.pitch = -0.25
	# Waffe runter: er rennt weg; fuehrt sein Weg zurueck zum Spieler, duckt er sich (GTA V).
	# Nie dem Spieler entgegenrennen.
	var start: float = p.global_position.distance_to(s.global_position)
	var naechst := start
	var kauert := false
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 4000:
		naechst = minf(naechst, p.global_position.distance_to(s.global_position))
		kauert = kauert or (p._kauert and p._figur != null and p._figur._aktuell == "Crouch_Idle")
		await process_frame
	var weg: float = p.global_position.distance_to(s.global_position) - start
	await _foto("flucht")
	_check("bedroht_flieht", p.in_panik() and naechst > start - 1.0 and (weg > 4.0 or kauert),
			"Panik=%s, %.1f m weiter weg, kam bis %.1f m heran (Start %.1f m), duckt sich=%s" % [p.in_panik(), weg, naechst, start, kauert])
	_check("bedroht_meldet", welt.polizei._punkte > punkte, "Fahndungspunkte %.1f -> %.1f" % [punkte, welt.polizei._punkte])
	welt.polizei._punkte = punkte
	welt.polizei.sterne = 0


# --- Kopf folgt ---------------------------------------------------------------------------

func _blick(s) -> void:
	var p = _einzelner(s.global_position + Vector3(40, 0, 0))
	if p == null:
		_check("blick_passant", false, "keiner gefunden")
		return
	p._pause_bis = p._jetzt() + 20.0
	var vorn := _vorn(p)
	var seite := Vector3(-vorn.z, 0, vorn.x)
	await _stelle(p.global_position + seite * 25.0)
	await _figur_da(p)
	var sk := _skelett(p)
	var kopf_i := sk.find_bone("head") if sk != null else -1
	if kopf_i < 0:
		_check("blick_passant", false, "kein Kopfknochen")
		return
	# Steht still; erst aus der Ferne die Ruhehaltung des Kopfes messen.
	await _sek(1.0)
	await sk.skeleton_updated
	var koerper := Basis(Vector3.UP, p._gier)
	var ruhe_vorn: Vector3 = (sk.global_basis * sk.get_bone_global_pose(kopf_i).basis).inverse() * (koerper * Vector3.FORWARD)
	# Der Spieler tritt schraeg vorn daneben (60 Grad zur Seite, 2,5 m).
	var neben: Vector3 = p.global_position + (vorn * 0.5 + seite * 0.866).normalized() * 2.5
	await _stelle(neben)
	await _sek(1.2)
	await sk.skeleton_updated
	var winkel := _kopfwinkel(p, sk, kopf_i, ruhe_vorn, s.global_position)
	await _foto("blick")
	_check("blick_nah", winkel < 25.0, "Kopf zum Spieler %.0f Grad (Spieler 60 Grad seitlich, 2,5 m)" % winkel)
	await _stelle(p.global_position + seite * 15.0)
	await _sek(1.5)
	await sk.skeleton_updated
	var gerade := _kopfwinkel(p, sk, kopf_i, ruhe_vorn, p.global_position + Basis(Vector3.UP, p._gier) * Vector3.FORWARD * 5.0)
	_check("blick_fern", gerade < 15.0, "aus 15 m schaut der Kopf wieder geradeaus (%.0f Grad)" % gerade)
	p._pause_bis = 0.0


func _kopfwinkel(p, sk: Skeleton3D, i: int, ruhe_vorn: Vector3, ziel: Vector3) -> float:
	var kopf := sk.global_transform * sk.get_bone_global_pose(i).origin
	var jetzt: Vector3 = (sk.global_basis * sk.get_bone_global_pose(i).basis) * ruhe_vorn
	var zu := ziel - kopf
	return rad_to_deg(absf(Vector2(jetzt.x, jetzt.z).angle_to(Vector2(zu.x, zu.z))))


# --- Anrempeln ----------------------------------------------------------------------------

func _rempeln(s, im_lauf: bool) -> void:
	var name := "rempeln_lauf" if im_lauf else "rempeln_gehen"
	var p = _einzelner(s.global_position + Vector3(0, 0, 60 if im_lauf else -60))
	if p == null:
		_check(name, false, "kein Passant")
		return
	p._pause_bis = p._jetzt() + 12.0
	await _stelle(p.global_position + Vector3(10, 0, 0))
	await _figur_da(p)
	var vorn := _vorn(p)
	await _stelle(p.global_position + vorn * 4.5)
	_blicke(p.global_position)
	await _sek(0.2)
	Input.action_press("vorwaerts")
	if im_lauf:
		Input.action_press("rennen")
	var tempo := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		_blicke(p.global_position)
		tempo = maxf(tempo, Vector2(s.velocity.x, s.velocity.z).length())
		if s.global_position.distance_to(p.global_position) < 0.7:
			break
		await physics_frame
	await _sek(0.15)
	_los()
	var stolpert := false
	var text := ""
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 700:
		stolpert = stolpert or p._jetzt() < p._stolpert_bis
		var l: Label3D = p.get_node_or_null("Untertitel")
		if l != null and l.visible and l.text != "":
			text = l.text
		await process_frame
	await _foto(name)
	if im_lauf:
		_check(name, stolpert and text != "", "im Lauf (%.1f m/s): stolpert=%s, sagt \"%s\"" % [tempo, stolpert, text])
	else:
		_check(name, not stolpert and text != "", "im Gehen (%.1f m/s): stolpert=%s, sagt \"%s\"" % [tempo, stolpert, text])
	p._pause_bis = 0.0
	await _sek(1.0)


# --- Zeugen -------------------------------------------------------------------------------

func _zeugen(s) -> void:
	# Zwei echte Passanten 5 bis 14 m auseinander, beide ruhig.
	var alle := _passanten()
	var a = null
	var b = null
	var nah := INF
	for x in alle:
		if x.im_gespraech():
			continue
		var d0: float = x.global_position.distance_to(s.global_position)
		if d0 > 300.0 or d0 > nah:
			continue
		for y in alle:
			if y == x or y.im_gespraech() or x.begleitung == y or y.begleitung == x:
				continue
			var d: float = x.global_position.distance_to(y.global_position)
			if d > 6.0 and d < 14.0 and absf(x.global_position.y - y.global_position.y) < 1.5:
				a = x
				b = y
				nah = d0
				break
	if a == null:
		_check("zeuge_flieht", false, "kein Paar gefunden")
		return
	await _stelle(a.global_position + _vorn(a) * 1.5)
	await _sek(2.0)
	_blicke(a.global_position)
	var abstand: float = a.global_position.distance_to(b.global_position)
	var vorher: bool = b.in_panik()
	# Ein harter Schlag des Spielers (wie Nahkampf: Anprall, wirft um).
	a.verletze(30.0, (a.global_position - s.global_position).normalized(), Schaden.Art.ANPRALL)
	var t0 := Time.get_ticks_msec()
	var t_flucht := INF
	while Time.get_ticks_msec() - t0 < 2500:
		if b.in_panik() and t_flucht == INF:
			t_flucht = (Time.get_ticks_msec() - t0) / 1000.0
		await process_frame
	await _foto("zeuge")
	_check("zeuge_flieht", not vorher and t_flucht <= 1.5, "Zeuge in %.1f m flieht nach %.2f s" % [abstand, t_flucht])
	welt.polizei._punkte = 0.0
	welt.polizei.sterne = 0


# --- Kein Fehlalarm -----------------------------------------------------------------------

func _fehlalarm(s) -> void:
	# Ruhig durch belebte Strassen gehen, ohne zu zielen: niemand flieht, niemand stolpert.
	# Die belebteste Stelle in 300 m: der Passant mit den meisten Nachbarn in 20 m.
	var alle := _passanten()
	var mitte = null
	var meiste := -1
	for x in alle:
		if x.global_position.distance_to(s.global_position) > 300.0:
			continue
		var n := 0
		for y in alle:
			if y.global_position.distance_squared_to(x.global_position) < 400.0:
				n += 1
		if n > meiste:
			meiste = n
			mitte = x
	if mitte != null:
		await _stelle(mitte.global_position + Vector3(2, 0, 2))
	await _sek(2.0)
	var panik := {}
	for x in _passanten():
		if x.global_position.distance_to(s.global_position) < 40.0 and x.in_panik():
			panik[x] = true
	var vorher := panik.size()
	var neu := 0
	var gestolpert := 0
	Input.action_press("vorwaerts")
	var t0 := Time.get_ticks_msec()
	var gesehen := {}
	while Time.get_ticks_msec() - t0 < 12000:
		welt.kamera.yaw += 0.004
		if Engine.get_process_frames() % 20 == 0:
			for x in welt.get_tree().get_nodes_in_group("verletzbar"):
				if not _ist_passant(x) or x.global_position.distance_to(s.global_position) > 25.0:
					continue
				gesehen[x] = true
				if x.in_panik() and not panik.has(x):
					panik[x] = true
					neu += 1
				if x._jetzt() < x._stolpert_bis:
					gestolpert += 1
		await process_frame
	_los()
	_check("kein_fehlalarm", neu == 0 and gestolpert == 0, "%d Passanten in der Naehe gesehen, neu in Panik %d, gestolpert %d (vorher schon %d)" % [gesehen.size(), neu, gestolpert, vorher])


# --- Sprueche und Kosten ------------------------------------------------------------------

func _sprueche() -> void:
	if reaktionen == null:
		_check("sprueche_vielfalt", false, "Autoload Reaktionen fehlt")
		return
	var alle := {}
	var doppelt := 0
	for art in ["bedroht", "rempeln", "rempeln_leicht", "zeuge"]:
		var letzt := ""
		for i in 8:
			var t: String = reaktionen.spruch(art, i)
			alle[t] = true
			if t == letzt:
				doppelt += 1
			letzt = t
	_check("sprueche_vielfalt", alle.size() >= 14 and doppelt == 0, "%d verschiedene Sprueche, %d direkte Wiederholungen" % [alle.size(), doppelt])


func _kosten() -> void:
	if reaktionen == null:
		_check("kosten", false, "Autoload Reaktionen fehlt")
		return
	_check("kosten", reaktionen.kosten_us() < 120.0, "%.0f µs je Bild im Mittel (Spitze %.0f µs)" % [reaktionen.kosten_us(), reaktionen.spitze_us()])
