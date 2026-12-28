extends SceneTree
## Paket 3 Teil A, Kampf: Waffenrad (Tab/LB halten, Zeitlupe, Maus oder Stick zeigt, Loslassen
## nimmt), Tippen, Sperren in Wagen und Pause, Bilder der Waffen. Maus nie eingefangen.
##   ... -s res://pruefung/kampf.gd -- --spielbeginn=frei --bild=<Pfad ohne Endung>

var welt
var rad
var fehler := 0
var bild := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()


func _check(name: String, ok: bool, wert: String) -> void:
	if not ok:
		fehler += 1
	print("KAMPF %s %s %s" % ["ok" if ok else "FEHLT", name, wert])


func _sek(s: float) -> void:
	# Echte Zeit, auch in der Zeitlupe.
	var ende := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < ende:
		await process_frame


func _foto(name: String) -> void:
	if bild == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s_%s.png" % [bild, name])


func _knopf(nr: int, an: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = nr as JoyButton
	e.pressed = an
	e.pressure = 1.0 if an else 0.0
	Input.parse_input_event(e)


func _achse(nr: int, wert: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = nr as JoyAxis
	e.axis_value = wert
	Input.parse_input_event(e)


func _maus(d: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = d
	Input.parse_input_event(e)


func _taste_tab(an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_TAB
	e.keycode = KEY_TAB
	e.pressed = an
	Input.parse_input_event(e)


## Zurueck zur Tastatur: das Pad gilt als nicht mehr benutzt.
func _tastatur() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = true
	Input.parse_input_event(e)
	e = InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = false
	Input.parse_input_event(e)
	await _sek(0.1)


## Zaehlt Mausbewegungen, die bis zur Kamera durchkommen (_unhandled_input wie kamera.gd).
class Fuehler extends Node:
	var zahl := 0
	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			zahl += 1


func _lauf() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	welt = current_scene
	rad = root.get_node_or_null("Waffenrad")
	for name in ["Waffenrad", "Nahkampf", "Deckung", "Kamerafuehrung"]:
		var knoten := root.get_node_or_null(name)
		if knoten == null or knoten.get_script() == null or not knoten.get_script().can_instantiate():
			_check("geladen_" + name, false, "Autoload fehlt oder Skript fehlerhaft")
			print("KAMPF_ENDE fehler=%d" % fehler)
			quit(1)
			return
	var konto = root.get_node("Konto")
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
	if not konto._pruefung:
		_check("testkonto", false, "Die Inventarprobe braucht das Testkonto.")
		quit(1)
		return
	# Nur für die Sperrprobe ein Inventar mit fehlendem linken Feld anlegen.
	var ausruestung: int = konto._stand.waffen
	konto._stand.waffen = 1
	# Gekauft: die Felder rechts und unten, nicht das linke.
	for art in [_feld(Vector2.RIGHT), _feld(Vector2.DOWN), 4]:
		konto.gib_waffe(art)
	var s = welt.spieler
	var pad0 = root.get_node("Gamepad")
	print("KAMPF_START interagiert=%s gesperrt=%s lage=%d schwimmt=%s pause=%s" % [s.kann_interagieren(), s.gesperrt, pad0.lage, s.schwimmt, paused])
	# Laeuft noch ein Film oder Ladebild, warten, bis man spielen kann.
	frist = Time.get_ticks_msec() + 30000
	while (not s.kann_interagieren() or pad0.lage != pad0.Lage.FUSS) and Time.get_ticks_msec() < frist:
		await process_frame
	s.waehle_waffe(0)
	await _sek(0.3)
	await _rad_tastatur(s)
	konto._stand.waffen = ausruestung
	await _rad_pad(s)
	await _sperren(s)
	await _bilder()
	await _fernrohr(s)
	await _nahkampf(s)
	await _deckung(s)
	print("KAMPF_ENDE fehler=%d" % fehler)
	quit(0 if fehler == 0 else 1)


## Feld des Rads, das in dieser Bildschirmrichtung liegt (Feld 0 oben, im Uhrzeigersinn).
func _feld(richtung: Vector2) -> int:
	var n: int = welt.spieler.waffe.NAMEN.size()
	var beste := 0
	var abstand := INF
	for i in n:
		var d := absf(angle_difference(richtung.angle(), -PI / 2.0 + TAU * i / n))
		if d < abstand:
			abstand = d
			beste = i
	return beste


func _rad_tastatur(s) -> void:
	await _tastatur()
	var fuehler := Fuehler.new()
	welt.add_child(fuehler)
	_maus(Vector2(5, 0))
	await process_frame
	await process_frame
	var ohne_rad := fuehler.zahl
	fuehler.zahl = 0
	_taste_tab(true)
	var t_tab := Time.get_ticks_msec()
	await _sek(0.1)
	_check("rad_tippen_zu", not rad.offen, "nach 0,1 s offen=%s" % rad.offen)
	while not rad.offen and Time.get_ticks_msec() - t_tab < 1000:
		await process_frame
	var bis_offen := (Time.get_ticks_msec() - t_tab) / 1000.0
	_check("rad_oeffnet", rad.offen and bis_offen < 0.5 and is_equal_approx(Engine.time_scale, 0.3),
			"offen=%s nach %.2f s, zeit=%.2f" % [rad.offen, bis_offen, Engine.time_scale])
	# Maus nach rechts: das rechte Feld, die Kamera dreht nicht.
	var rechts := _feld(Vector2.RIGHT)
	for i in 6:
		_maus(Vector2(40, 0))
		await process_frame
	_check("rad_maus_waehlt", rad.gewaehlt == rechts, "gewaehlt=%d soll %d" % [rad.gewaehlt, rechts])
	_check("rad_kamera_steht", ohne_rad > 0 and fuehler.zahl == 0, "Maus bei der Kamera: ohne Rad %d, mit Rad %d" % [ohne_rad, fuehler.zahl])
	await _foto("rad")
	_taste_tab(false)
	await _sek(0.15)
	_check("rad_nimmt", s.waffe.art == rechts and not rad.offen and is_equal_approx(Engine.time_scale, 1.0),
			"art=%d offen=%s zeit=%.2f" % [s.waffe.art, rad.offen, Engine.time_scale])
	# Kurz tippen: die vorige Waffe.
	_taste_tab(true)
	await _sek(0.08)
	_taste_tab(false)
	await _sek(0.15)
	_check("rad_tippen_vorige", s.waffe.art == 0 and not rad.offen, "art=%d" % s.waffe.art)
	# Nicht gekaufte Waffe (links): bleibt bei der jetzigen.
	var links := _feld(Vector2.LEFT)
	_taste_tab(true)
	await _sek(0.35)
	for i in 6:
		_maus(Vector2(-40, 0))
		await process_frame
	var gezeigt: int = rad.gewaehlt
	await _foto("rad_gesperrt")
	_taste_tab(false)
	await _sek(0.15)
	_check("rad_nicht_gekauft", gezeigt == links and not konto_hat(links) and s.waffe.art == 0, "gezeigt=%d art=%d" % [gezeigt, s.waffe.art])


func konto_hat(art: int) -> bool:
	return root.get_node("Konto").hat_waffe(art)


func _rad_pad(s) -> void:
	var pad = root.get_node("Gamepad")
	_knopf(JOY_BUTTON_A, true)
	_knopf(JOY_BUTTON_A, false)
	await _sek(0.1)
	var vorher: int = s.waffe.art
	# Kurz tippen: naechste Waffe.
	_knopf(JOY_BUTTON_LEFT_SHOULDER, true)
	await _sek(0.08)
	_knopf(JOY_BUTTON_LEFT_SHOULDER, false)
	await _sek(0.15)
	_check("lb_tippen_weiter", s.waffe.art == (vorher + 1) % 4 or (s.waffe.art != vorher), "vorher=%d jetzt=%d" % [vorher, s.waffe.art])
	# Halten, Stick nach unten: das untere Feld.
	var unten := _feld(Vector2.DOWN)
	var gier: float = welt.kamera.yaw
	_knopf(JOY_BUTTON_LEFT_SHOULDER, true)
	await _sek(0.35)
	var offen: bool = rad.offen
	_achse(JOY_AXIS_RIGHT_Y, 1.0)
	await _sek(0.2)
	var gezeigt: int = rad.gewaehlt
	var dreh := angle_difference(gier, welt.kamera.yaw)
	_knopf(JOY_BUTTON_LEFT_SHOULDER, false)
	await _sek(0.05)
	_achse(JOY_AXIS_RIGHT_Y, 0.0)
	await _sek(0.15)
	_check("lb_halten_rad", offen and gezeigt == unten and s.waffe.art == unten and absf(dreh) < 0.001 and is_equal_approx(Engine.time_scale, 1.0),
			"offen=%s gezeigt=%d art=%d dreh=%.3f zeit=%.2f pad=%s" % [offen, gezeigt, s.waffe.art, dreh, Engine.time_scale, pad.aktiv])


func _sperren(s) -> void:
	await _tastatur()
	# Pause schliesst das Rad und stellt die Zeit zurueck.
	_taste_tab(true)
	await _sek(0.35)
	var war: bool = rad.offen
	paused = true
	await _sek(0.1)
	_check("rad_pause", war and not rad.offen and is_equal_approx(Engine.time_scale, 1.0), "war=%s offen=%s zeit=%.2f" % [war, rad.offen, Engine.time_scale])
	paused = false
	_taste_tab(false)
	await _sek(0.1)
	# Im Wagen geht es nicht auf.
	var a = welt.auto
	a.global_position = s.global_position + Vector3(3, 0.5, 0)
	await _sek(0.3)
	welt._steige_ein(a)
	await _sek(0.5)
	var im_wagen: bool = welt.aktuelles_auto != null
	_taste_tab(true)
	await _sek(0.4)
	_check("rad_nicht_im_wagen", not im_wagen or not rad.offen, "im_wagen=%s offen=%s" % [im_wagen, rad.offen])
	_taste_tab(false)
	await _sek(0.1)
	if im_wagen:
		welt._aussteigen()
		await _sek(0.5)


func _bilder() -> void:
	var gut := 0
	for i in welt.spieler.waffe.NAMEN.size():
		var t: Texture2D = rad._bilder.get(i)
		if t == null:
			continue
		var img := t.get_image()
		# Das Modell soll das Bild ausfuellen: deckend ueber mindestens 70 % der Breite,
		# und nicht nur ein Strich (lange, schlanke Gewehre decken wenig Flaeche).
		var voll := 0
		var n := 0
		var x0 := img.get_width()
		var x1 := 0
		for x in range(0, img.get_width(), 4):
			for y in range(0, img.get_height(), 4):
				n += 1
				if img.get_pixel(x, y).a > 0.5:
					voll += 1
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
		var breite := float(x1 - x0) / img.get_width()
		if float(voll) / n > 0.02 and breite > 0.7:
			gut += 1
		else:
			print("KAMPF_BILD %s deckung=%.3f breite=%.2f" % [welt.spieler.waffe.NAMEN[i], float(voll) / n, breite])
	_check("rad_bilder", gut == welt.spieler.waffe.NAMEN.size(), "%d von %d Waffenbildern zeigen ein Modell" % [gut, welt.spieler.waffe.NAMEN.size()])


# --- Nahkampf ---------------------------------------------------------------------------

func _taste(code: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = an
	Input.parse_input_event(e)


func _tippe(code: Key) -> void:
	_taste(code, true)
	await process_frame
	_taste(code, false)


func _blicke(ziel: Vector3) -> void:
	var d: Vector3 = ziel - welt.spieler.global_position
	welt.kamera.yaw = atan2(-d.x, -d.z)


class Radiozaehler extends Node:
	var zahl := 0
	func _unhandled_input(e: InputEvent) -> void:
		if e.is_action_pressed("radio"):
			zahl += 1


func _nahkampf(s) -> void:
	await _tastatur()
	var nk = root.get_node("Nahkampf")
	var f = s._figur
	# Ein Passant in der Naehe, angehalten, damit er fuer die Messung stehen bleibt.
	var p = null
	var nah := INF
	for n in welt.get_tree().get_nodes_in_group("verletzbar"):
		if String(n.get_script().resource_path).ends_with("/passant.gd") and not n.ist_ausgeschaltet() and n._figur != null and n._figur.echt:
			var l: float = n.global_position.distance_to(s.global_position)
			# Allein stehend: sonst peilt der Schlag zu Recht den naeheren Nachbarn an.
			var allein := true
			for m in welt.get_tree().get_nodes_in_group("verletzbar"):
				if m != n and m != s and m is Node3D and (m as Node3D).global_position.distance_to(n.global_position) < 4.0:
					allein = false
					break
			if allein and l < nah:
				nah = l
				p = n
	if p == null:
		_check("nahkampf_passant", false, "kein Passant gefunden")
		return
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var vorn: Vector3 = p.global_position + Vector3(1.5, 0, 1.0)
	s.setze_auf_boden(Vector3(vorn.x, p.global_position.y + 1.0, vorn.z))
	await _sek(0.8)
	s._koerper.rotation.y = 1.5   # schaut vom Passanten weg
	_blicke(p.global_position)
	var leben_vorher: float = p.leben
	await _tippe(KEY_C)
	await physics_frame
	await physics_frame
	var r: Vector3 = p.global_position - s.global_position
	var dreh: float = rad_to_deg(absf(angle_difference(s._koerper.rotation.y, atan2(-r.x, -r.z))))
	_check("schlag_startet", f._aktuell == "Punch_Jab" and nk.ziel == p, "Clip %s, Ziel %s" % [f._aktuell, "Passant" if nk.ziel == p else str(nk.ziel)])
	_check("schlag_dreht_hin", dreh < 20.0, "Abweichung %.0f Grad" % dreh)
	# Ab jetzt lebt der Passant wieder: Treffer lassen ihn stolpern, der Sturz laeuft als Animation.
	p.process_mode = Node.PROCESS_MODE_INHERIT
	var sturz := false
	# Zweimal nachdruecken: Haken, dann der harte Schlag.
	await _sek(0.2)
	await _tippe(KEY_C)
	var clips := {}
	var ende := Time.get_ticks_msec() + 3800
	var gedrueckt := false
	var abstand := INF
	var zahl: int = nk.treffer
	while Time.get_ticks_msec() < ende:
		clips[f._aktuell] = true
		if p._figur.liegt() or (p._sturz and p._figur._aktuell == "Death"):
			sturz = true
		if nk.treffer != zahl:
			zahl = nk.treffer
			var jetzt: Vector3 = p.global_position - s.global_position
			abstand = minf(abstand, Vector2(jetzt.x, jetzt.z).length()) if abstand < INF else Vector2(jetzt.x, jetzt.z).length()
		if nk.schlag == 1 and not gedrueckt:
			await _sek(0.15)
			await _tippe(KEY_C)
			gedrueckt = true
		if nk.schlag < 0 and gedrueckt and (sturz or Time.get_ticks_msec() > ende - 1200):
			break
		await process_frame
	await _foto("schlag")
	_check("schlag_folge", clips.has("Punch_Jab") and clips.has("Punch_Cross") and nk.treffer >= 3,
			"Clips %s, Treffer %d" % [str(clips.keys()), nk.treffer])
	_check("schlag_schaden", leben_vorher - p.leben >= 40.0, "Leben %.0f -> %.0f" % [leben_vorher, p.leben])
	_check("schlag_wirft_um", sturz, "Sturz=%s Clip %s" % [sturz, p._figur._aktuell])
	_check("schlag_heran", abstand < 1.35 and Vector2(r.x, r.z).length() > 1.5, "Start %.2f m, beim ersten Treffer %.2f m" % [Vector2(r.x, r.z).length(), abstand])
	_check("schlag_ende", nk.schlag < 0 and s._gang.pose == "" and s._gang.bremse == 1.0, "schlag=%d pose=%s" % [nk.schlag, s._gang.pose])
	# Pad: B schlaegt nur, wenn jemand nah ist, sonst laedt es nach (Aktion radio).
	var zaehler := Radiozaehler.new()
	welt.add_child(zaehler)
	await _sek(1.5)
	var neben: Vector3 = p.global_position + Vector3(1.0, 0, 0.6)
	s.setze_auf_boden(Vector3(neben.x, p.global_position.y + 1.0, neben.z))
	await _sek(0.6)
	_blicke(p.global_position)
	var t_vor: int = nk.treffer
	_knopf(JOY_BUTTON_B, true)
	await _sek(0.05)
	_knopf(JOY_BUTTON_B, false)
	await _sek(1.0)
	var mit_ziel: int = zaehler.zahl
	s.setze_auf_boden(s.global_position + Vector3(25, 1, 0))
	await _sek(0.8)
	_knopf(JOY_BUTTON_B, true)
	await _sek(0.05)
	_knopf(JOY_BUTTON_B, false)
	await _sek(0.3)
	_check("pad_b", nk.treffer > t_vor and mit_ziel == 0 and zaehler.zahl == 1,
			"Treffer %d->%d, Nachladen mit Ziel %d, ohne Ziel %d" % [t_vor, nk.treffer, mit_ziel, zaehler.zahl])
	zaehler.queue_free()
	# Ohne Gegenueber: Schlag in die Luft, kein Treffer.
	await _tastatur()
	await _sek(0.8)
	var t0: int = nk.treffer
	await _tippe(KEY_C)
	await _sek(0.1)
	var luft: String = f._aktuell
	await _sek(0.8)
	_check("schlag_luft", luft == "Punch_Jab" and nk.treffer == t0 and s._gang.pose == "", "Clip %s, Treffer %d" % [luft, nk.treffer - t0])


# --- Deckung ----------------------------------------------------------------------------

func _deckung(s) -> void:
	# Fester Suchmittelpunkt am Klinikum: dort gibt es hohe und niedrige Mauern auf Strassenhoehe.
	var start := Vector3(-1527.9, 25.4, 103.8)
	s.setze_auf_boden(start + Vector3(0, 2, 0))
	await _sek(1.0)
	start = s.global_position
	await _deckung_art(s, start, true)
	await _deckung_art(s, start, false)


func _deckung_art(s, start: Vector3, will_hoch: bool) -> void:
	var d = root.get_node("Deckung")
	var f = s._figur
	var art := "hoch" if will_hoch else "niedrig"
	# Eine Wand in der Naehe suchen, vor der man 2 bis 4 m entfernt steht.
	var gefunden := false
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	for ring in [8.0, 16.0, 26.0, 40.0, 60.0, 90.0, 130.0, 180.0, 240.0, 320.0, 420.0]:
		var zahl := int(ring * 1.2)
		for i in zahl:
			var ort: Vector3 = start + Vector3(cos(TAU * i / zahl), 0, sin(TAU * i / zahl)) * ring
			var q := PhysicsRayQueryParameters3D.create(ort + Vector3(0, 40, 0), ort + Vector3(0, -40, 0))
			var b := raum.intersect_ray(q)
			if b.is_empty() or absf(b["position"].y - start.y) > 2.5 or b["normal"].y < 0.9:
				continue
			for k in 8:
				var r := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0))
				var von: Vector3 = b["position"] + Vector3(0, 0.6, 0)
				var w := raum.intersect_ray(PhysicsRayQueryParameters3D.create(von, von + r * 3.5, 1, [s.get_rid()]))
				if w.is_empty() or absf(w["normal"].y) > 0.3 or von.distance_to(w["position"]) < 2.0:
					continue
				# Vorab nur mit Strahlen: hat die Wand die gesuchte Hoehe?
				var dort: Vector3 = w["position"] - r * 0.0
				var oben := raum.intersect_ray(PhysicsRayQueryParameters3D.create(von + Vector3(0, 0.35, 0), von + Vector3(0, 0.35, 0) + r * 4.0, 1, [s.get_rid()]))
				var kopf := raum.intersect_ray(PhysicsRayQueryParameters3D.create(von + Vector3(0, 0.85, 0), von + Vector3(0, 0.85, 0) + r * 4.0, 1, [s.get_rid()]))
				if oben.is_empty() or (oben["position"] as Vector3).distance_to(dort) > 0.6 + 0.35:
					continue
				var ist_hoch: bool = not kopf.is_empty() and (kopf["position"] as Vector3).distance_to(dort) < 1.2
				if ist_hoch != will_hoch:
					continue
				s.setze_auf_boden(b["position"] + Vector3(0, 0.5, 0))
				await _sek(0.6)
				_blicke(w["position"])
				var fund: Dictionary = d.suche(s)
				if not fund.is_empty() and fund["ort"].distance_to(s.global_position) > 1.5 and fund["hoch"] == will_hoch:
					gefunden = true
					break
			if gefunden:
				break
		if gefunden:
			break
	if not gefunden:
		_check("deckung_%s_wand" % art, false, "keine Wand gefunden")
		return
	await _tippe(KEY_Q)
	var t0 := Time.get_ticks_msec()
	while not d.in_deckung and Time.get_ticks_msec() - t0 < 2000:
		await process_frame
	var dauer := (Time.get_ticks_msec() - t0) / 1000.0
	await _sek(0.3)
	var abstand := _wandabstand(s, d)
	var pose: String = f._aktuell
	var soll := "Idle" if d.hoch else "Crouch_Idle"
	await _foto("deckung_" + art)
	_check("deckung_hin_" + art, d.in_deckung and dauer < 1.5, "%.2f s bis in Deckung (%s)" % [dauer, "hoch" if d.hoch else "niedrig"])
	_check("deckung_an_wand_" + art, abstand > 0.2 and abstand < 0.65, "Abstand zur Wand %.2f m" % abstand)
	_check("deckung_pose_" + art, pose == soll, "Clip %s (soll %s)" % [pose, soll])
	# An der Wand entlang: seitlich bewegen, Abstand bleibt, nie in die Wand.
	var vorher: Vector3 = s.global_position
	var tang: Vector3 = d.normale.cross(Vector3.UP).normalized()
	# Zur Seite, auf der die Wand weitergeht (die andere Ecke prueft deckung_kante).
	var mitte: Vector3 = s.global_position + Vector3(0, 0.6, 0)
	var weiter := 0.0
	for meter in [0.6, 1.0, 1.5, 2.0]:
		var a := raum.intersect_ray(PhysicsRayQueryParameters3D.create(mitte + tang * meter, mitte + tang * meter - d.normale * 1.2, 1, [s.get_rid()]))
		var b := raum.intersect_ray(PhysicsRayQueryParameters3D.create(mitte - tang * meter, mitte - tang * meter - d.normale * 1.2, 1, [s.get_rid()]))
		weiter += (1.0 if not a.is_empty() else 0.0) - (1.0 if not b.is_empty() else 0.0)
	if weiter < 0.0:
		tang = -tang
	var taste := "rechts" if tang.dot(welt.kamera.rechts()) > 0.0 else "links"
	Input.action_press(taste)
	var kleinster := INF
	var groesster := 0.0
	var gehclip := ""
	for i in 50:
		await physics_frame
		var a := _wandabstand(s, d)
		if a < INF:
			kleinster = minf(kleinster, a)
			groesster = maxf(groesster, a)
		if i == 30:
			gehclip = f._aktuell
	var weg: float = (s.global_position - vorher).dot(tang)
	_check("deckung_seitlich_" + art, absf(weg) > 0.5 and kleinster > 0.15 and groesster < 0.75 and d.in_deckung,
			"Weg %.2f m, Abstand %.2f–%.2f m, Clip %s" % [weg, kleinster, groesster, gehclip])
	# Lange weiter: am Ende der Wand bleibt die Figur stehen, statt ins Leere zu laufen.
	for i in 240:
		await physics_frame
	Input.action_release(taste)
	await _sek(0.2)
	var hinten := _wandabstand(s, d)
	_check("deckung_kante_" + art, d.in_deckung and hinten < 0.75, "nach 4 s noch in Deckung=%s, Wand hinter der Figur %.2f m" % [d.in_deckung, hinten])
	# Zielen richtet auf, loslassen bringt zurueck in die Hocke.
	s._zielt_bis = Time.get_ticks_msec() / 1000.0 + 0.5
	await _sek(0.2)
	var zielclip: String = f._aktuell
	await _sek(0.6)
	_check("deckung_zielen_" + art, zielclip != soll and f._aktuell == soll, "im Anschlag %s, danach %s" % [zielclip, f._aktuell])
	await _tippe(KEY_Q)
	await _sek(0.3)
	_check("deckung_verlassen_" + art, not d.aktiv() and s._gang.wand == Vector3.ZERO and s._gang.pose == "", "aktiv=%s" % d.aktiv())
	# Hindernis auf dem Weg zur Wand: kein Hocken mitten im Raum. Die Figur wird festgehalten.
	s.setze_auf_boden(s.global_position + d.normale * 2.2 + Vector3(0, 1, 0))
	await _sek(0.6)
	_blicke(s.global_position - d.normale * 3.0)
	var fund: Dictionary = d.suche(s)
	await _tippe(KEY_Q)
	await _sek(0.1)
	var halt: Vector3 = s.global_position
	for i in 120:
		s.global_position = halt
		s.velocity = Vector3.ZERO
		await physics_frame
	_check("deckung_blockiert_" + art, not fund.is_empty() and not d.aktiv() and s._gang.pose == "", "Wand gefunden=%s aktiv=%s pose=%s" % [not fund.is_empty(), d.aktiv(), s._gang.pose])
	# Q, waehrend man umgesetzt wird (Laden eines Spielstands): raus aus der Deckung.
	await _tippe(KEY_Q)
	await _sek(0.1)
	s.setze_auf_boden(s.global_position + Vector3(30, 1, 0))
	await _sek(0.3)
	_check("deckung_versetzt_" + art, not d.aktiv() and s._gang.zug == Vector3.INF, "aktiv=%s" % d.aktiv())


func _wandabstand(s, d) -> float:
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	var von: Vector3 = s.global_position + Vector3(0, 0.6, 0)
	var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(von, von - d.normale * 1.5, 1, [s.get_rid()]))
	return INF if t.is_empty() else von.distance_to(t["position"])


# --- Fernrohr ---------------------------------------------------------------------------

func _fernrohr(s) -> void:
	var kf = root.get_node("Kamerafuehrung")
	var cam: Camera3D = welt.kamera._kamera
	s.waehle_waffe(4)
	await _sek(0.3)
	_knopf(JOY_BUTTON_A, true)
	_knopf(JOY_BUTTON_A, false)
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _sek(0.8)
	# Gemessen wird, was gezeichnet wird: der Federarm setzt die Kamera in der Physik zurueck.
	await RenderingServer.frame_pre_draw
	var fov := cam.fov
	var lage: Vector3 = cam.position
	var alpha := 0.0
	for mi in s._figur.find_children("*", "GeometryInstance3D", true, false):
		alpha = maxf(alpha, (mi as GeometryInstance3D).transparency)
	await _foto("fernrohr")
	_check("fernrohr_im_kopf", kf.im_fernrohr() and fov < 20.0 and lage.length() < 0.01 and alpha > 0.99,
			"Bildwinkel %.0f, Kamera %.2f m vom Kopf, Figur ausgeblendet %.2f" % [fov, lage.length(), alpha])
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _sek(0.8)
	await RenderingServer.frame_pre_draw
	var sichtbar := 1.0
	for mi in s._figur.find_children("*", "GeometryInstance3D", true, false):
		sichtbar = minf(sichtbar, 1.0 - (mi as GeometryInstance3D).transparency)
	_check("fernrohr_zurueck", cam.fov > 65.0 and cam.position.z > 1.0 and sichtbar > 0.99,
			"Bildwinkel %.0f, Arm %.2f m, Figur sichtbar %.2f" % [cam.fov, cam.position.z, sichtbar])
	s.waehle_waffe(0)
	await _sek(0.2)
