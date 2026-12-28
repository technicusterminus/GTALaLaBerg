extends "res://pruefung/alltagstest.gd"
## Von der Welt zum Spiel und zurück, dann aus der Figurenwahl. Die Partie
## bekommt ausschließlich normale Tasten und Maustasten. Kein künstliches Pad.
# Erst laden, wenn die Autoloads der Spielwelt einschließlich Konto existieren.
var Platznetz
var sport
var figur
var konto
var proben := 0
var vorher := {}


func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	proben += 1
	if not ok: fehler += 1
	print("STREETBALL ",titel," ok=",ok," ",wert)


func _bilder(zahl: int) -> void:
	for i in zahl:
		await process_frame


func _foto(titel: String) -> void:
	if bild.is_empty(): return
	await RenderingServer.frame_post_draw
	var pfad := bild + titel + ".png"
	_pruefe("Foto_" + titel,root.get_texture().get_image().save_png(pfad) == OK,pfad)


func _taste(code: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = an
	Input.parse_input_event(e)


func _tippe(code: Key) -> void:
	_taste(code,true)
	await _bilder(2)
	_taste(code,false)
	await _bilder(3)


func _maus(an: bool, wo: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = an
	e.position = wo
	Input.parse_input_event(e)


func _zustand() -> Dictionary:
	return {
		"ort":figur.global_position, "geld":konto.geld(),
		"kleid":konto._stand.get("outfit",-1), "person":figur._figur.get_instance_id(),
		"leben":figur.leben, "waffe":figur.waffe.art, "magazin":figur.waffe.magazin.duplicate(),
		"sterne":welt.polizei.hole_sterne(), "kamera":root.get_camera_3d().get_instance_id(),
		"karte":welt.karte.visible, "hud":welt.hud.visible, "zeit":Engine.time_scale,
	}


func _vergleich() -> void:
	var nachher := _zustand()
	for k in vorher:
		var ok: bool = nachher[k] == vorher[k]
		if k == "ort":
			ok = vorher[k].distance_to(nachher[k]) < 0.06
		_pruefe("Rueckkehr_" + k,ok,[vorher[k],nachher[k]])


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	create_timer(180,true,false,true).timeout.connect(func():
		print("STREETBALL Zeitgrenze ok=false")
		quit(1))
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await process_frame
	sport = welt.innen.sport
	konto = root.get_node("Konto")
	Platznetz = load("res://scripts/minispiele/platz.gd")
	figur = welt.spieler
	await welt._gehe_zu(Platznetz.ZUGANG)
	for i in 550:
		await physics_frame
		if i >= 55 and welt.stadt._in_arbeit.is_empty(): break
	_pruefe("Zugang",figur.is_on_floor() and figur.global_position.distance_to(Platznetz.ZUGANG) < 1.0,figur.global_position)
	var angebot: String = welt.innen.angebot(figur.global_position)
	_pruefe("Angebot",angebot.to_lower().contains("ball"),angebot)
	_pruefe("Platz",is_instance_valid(sport.platz),sport.platz)
	if is_instance_valid(sport.platz):
		await _platzbilder()
		await _vom_platz()
		if not sport.offen and not paused:
			await _von_auswahl()
		else:
			_pruefe("WeltVorAuswahl",false,sport.phase)
	_pruefe("MausFrei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	if sport.offen: sport.ausstieg()
	for i in 350:
		await process_frame
		if i >= 30 and welt.stadt._in_arbeit.is_empty(): break
	print("STREETBALL Ende Proben=",proben," Fehler=",fehler)
	quit(0 if fehler == 0 else 1)


func _platzbilder() -> void:
	var platz: Node3D = sport.platz
	_pruefe("Standort",platz.global_position.distance_to(Platznetz.MITTE) < 0.10,platz.global_position)
	var hoch := Camera3D.new()
	welt.add_child(hoch)
	hoch.fov = 52.0
	hoch.global_position = platz.to_global(Vector3(-11.9,10.8,-4.0))
	hoch.look_at(platz.to_global(Vector3(0,0.65,0)))
	hoch.make_current()
	await _bilder(5)
	await _foto("Platz")
	welt.kamera.aktivieren()
	hoch.queue_free()
	var blick: Vector3 = platz.global_position - figur.global_position
	welt.kamera.yaw = atan2(-blick.x,-blick.z)
	welt.kamera.pitch = -0.07
	welt.kamera.folge_yaw = NAN
	konto.gutschrift(287)
	konto._stand.outfit = 2
	figur.umziehen(2)
	await _warte(30)
	await _foto("Zugang")
	var marke: Vector3 = welt.karte.markierung
	welt.karte.schalte_vollkarte(true)
	await _bilder(3)
	var ziel: Vector2 = welt.karte._auf_vollkarte(Platznetz.ZUGANG)
	welt.karte._setze_marke(ziel+Vector2(7,-2))
	var ort: Vector3 = welt.karte.markierung
	_pruefe("Ziel_am_Tor",ort.is_finite() and Vector2(ort.x,ort.z).distance_to(Vector2(Platznetz.ZUGANG.x,Platznetz.ZUGANG.z))<0.01,ort)
	await _foto("Karte")
	welt.karte.markierung = marke
	welt.karte.schalte_vollkarte(false)
	await _bilder(4)


func _vom_platz() -> void:
	vorher = _zustand()
	var sichtbar: bool = figur.visible
	welt.innen.wechsle(figur)
	await _bilder(6)
	_pruefe("AmFeld",sport.offen and sport.phase == "wahl" and paused,sport.phase)
	if not sport.offen or sport.phase != "wahl": return
	await _foto("Menue")
	await _tippe(KEY_ENTER)
	_pruefe("Einzelspiel",sport.phase == "spiel" and sport.modus == 0 and paused,[sport.phase,sport.modus])
	if sport.phase != "spiel": return
	await _bilder(6)
	var f = sport.feld
	var spiel = f.spiel
	_pruefe("Duelle",spiel.feld.size()==2 and spiel.feld[0].mensch and not spiel.feld[1].mensch,spiel.feld.size())
	_pruefe("Matchkamera",_im_bild(f),f.kamera.global_position)
	_pruefe("Figur_ausgeblendet",not figur.visible,figur.visible)
	await _foto("Duell")
	var start: Vector3 = spiel.feld[0].ort
	# Beim ersten Wurf zurückweichen, damit kein zufälliger Steal die Eingabe unterbricht.
	_taste(KEY_A,true)
	await _bilder(10)
	_taste(KEY_A,false)
	await _bilder(3)
	_pruefe("Bewegen",spiel.feld[0].ort.distance_to(start) > 0.05,spiel.feld[0].ort)
	var punkt: Vector2 = f.kamera.unproject_position(f.to_global(spiel.zielkorb(0)))
	_maus(true,punkt)
	for i in 50:
		await process_frame
		if spiel.feld[0].wurfzeit >= 0.52: break
	_pruefe("Laden",spiel.feld[0].aktion == "laden" and spiel.besitz == 0,spiel.feld[0].wurfzeit)
	await _foto("Wurfanzeige")
	_maus(false,punkt)
	await _bilder(5)
	_pruefe("Wurf",spiel.besitz < 0 and spiel.ball.y > 2.0,spiel.ball)
	_pruefe("Wurfkamera",_im_bild(f) and spiel.angriff() == 0,spiel.ball)
	await _foto("Wurf")
	await _tippe(KEY_ESCAPE)
	var zeit: float = spiel.spielzeit
	await _bilder(6)
	_pruefe("Pausiert",sport.phase == "pause" and spiel.spielzeit == zeit,[sport.phase,zeit,spiel.spielzeit])
	if sport.phase != "pause": return
	await _foto("Pause")
	await _tippe(KEY_ENTER)
	_pruefe("Weiter",sport.phase == "spiel" and spiel.spielzeit > zeit,spiel.spielzeit)
	if sport.phase != "spiel": return
	await _tippe(KEY_ESCAPE)
	await _tippe(KEY_R)
	_pruefe("NeuePartie",sport.phase == "spiel" and sport.feld.spiel.spielzeit < zeit and sport.feld.spiel.punkte == [0,0],sport.phase)
	if sport.phase != "spiel": return
	await _tippe(KEY_ESCAPE)
	await _tippe(KEY_ESCAPE)
	_pruefe("ZurueckImSpiel",not sport.offen and not paused and not welt.karte.menue_offen,[sport.offen,paused,welt.karte.menue_offen])
	if sport.offen: return
	await _bilder(5)
	_vergleich()
	_pruefe("Figur_wieder_da",figur.visible == sichtbar,figur.visible)
	await _foto("Rueckkehr")


func _im_bild(f) -> bool:
	var kamera: Camera3D = f.kamera
	if root.get_camera_3d() != kamera: return false
	var spiel = f.spiel
	for s in spiel.feld:
		for hoehe in [0.0,1.0,2.2]:
			if not kamera.is_position_in_frustum(f.to_global(s.ort+Vector3.UP*hoehe)): return false
	var team: int = spiel.angriff()
	return kamera.is_position_in_frustum(f.to_global(spiel.ball)) and kamera.is_position_in_frustum(f.to_global(spiel.zielkorb(team)))


func _von_auswahl() -> void:
	var wahl = load("res://scripts/figurenwahl.gd").new()
	welt.add_child(wahl)
	wahl.zeigen(figur)
	await _bilder(4)
	await _foto("Figuren")
	var index: int = wahl.index
	await _tippe(KEY_F8)
	_pruefe("VomStart",sport.offen and sport.phase == "wahl" and paused,sport.phase)
	if not sport.offen or sport.phase != "wahl": return
	await _tippe(KEY_RIGHT)
	_pruefe("LokalesDuell",sport.modus == 1,sport.modus)
	if Input.get_connected_joypads().is_empty():
		await _tippe(KEY_ENTER)
		_pruefe("PadFehlt",sport.phase == "wahl" and paused,sport.phase)
		await _foto("PadFehlt")
		if sport.phase != "wahl": return
	await _tippe(KEY_RIGHT)
	await _tippe(KEY_DOWN)
	var stufe: int = sport.stufe
	await _tippe(KEY_RIGHT)
	_pruefe("Schwierigkeit",sport.stufe != stufe and sport.modus == 2,[stufe,sport.stufe,sport.modus])
	await _foto("Teamwahl")
	await _tippe(KEY_ENTER)
	if sport.phase != "spiel":
		_pruefe("Teamstart",false,sport.phase)
		return
	await _bilder(9)
	var f = sport.feld
	_pruefe("VierAufDemFeld",f.spiel.feld.size() == 4 and f.spiel.stufe == sport.stufe,f.spiel.feld.size())
	_pruefe("Teamkamera",_im_bild(f),f.kamera.global_position)
	await _foto("Team")
	await _tippe(KEY_E)
	_pruefe("Pass",f.spiel.feld[0].aktion == "pass" or f.spiel.besitz == 2,f.spiel.besitz)
	_pruefe("Passkamera",_im_bild(f) and f.spiel.angriff() == 0,f.spiel.ball)
	await _foto("Pass")
	# Selbe Szene, selbe Pose und Kamera in allen Lichtstimmungen.
	var wetter = welt.wetter
	var zustand := [wetter.stunde,wetter.regen,wetter.naesse,wetter._regen_ziel]
	f.process_mode = Node.PROCESS_MODE_DISABLED
	for szene in [["Abend",18.9,0.0],["Nacht",23.0,0.0],["Regen",13.0,1.0]]:
		wetter.stunde = szene[1]
		wetter.regen = szene[2]
		wetter.naesse = szene[2]
		wetter._regen_ziel = szene[2]
		wetter._stelle()
		await _bilder(5)
		await _foto(szene[0])
	wetter.stunde = zustand[0]
	wetter.regen = zustand[1]
	wetter.naesse = zustand[2]
	wetter._regen_ziel = zustand[3]
	wetter._stelle()
	f.process_mode = Node.PROCESS_MODE_ALWAYS
	await _tippe(KEY_ESCAPE)
	await _tippe(KEY_ESCAPE)
	_pruefe("ZurueckZurAuswahl",not sport.offen and paused and is_instance_valid(wahl) and wahl.visible and wahl.index == index and root.get_camera_3d() == wahl.kamera,[sport.offen,paused])
	if sport.offen or not is_instance_valid(wahl): return
	await _foto("ZurueckZurAuswahl")
	await _tippe(KEY_ENTER)
	_pruefe("FigurStartet",not paused and not is_instance_valid(wahl) and welt.hud.visible and welt.karte.visible and konto.geld() == vorher.geld,[paused,konto.geld()])
