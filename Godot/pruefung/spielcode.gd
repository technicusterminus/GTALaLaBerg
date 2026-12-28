extends "res://pruefung/alltagstest.gd"
## Echte Tastaturereignisse im Spiel, keine direkte Gutschrift durch den Test.
var konto
var proben := 0


func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	proben += 1
	if not ok: fehler += 1
	print("SPIELCODE ", titel, " ok=", ok, " ", wert)


func _tippe(text: String, echo := false, nur_physisch := false) -> void:
	for buchstabe in text:
		for an in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = buchstabe.to_upper().unicode_at(0) as Key
			if not nur_physisch: e.keycode = e.physical_keycode
			e.shift_pressed = buchstabe == buchstabe.to_upper()
			e.unicode = buchstabe.unicode_at(0) if an else 0
			e.pressed = an
			e.echo = echo and an
			Input.parse_input_event(e)
		await process_frame
	await process_frame


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	create_timer(160.0, true, false, true).timeout.connect(func():
		print("SPIELCODE Zeitgrenze ok=false")
		quit(1))
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	konto = root.get_node("Konto")
	await _warte(78)
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.stunde = 18.5
	welt.wetter._stelle()
	var regen: float = welt.wetter._regen_ziel
	var start: int = konto.geld()
	await _foto("Vorher")
	await _tippe("bi")
	await _tippe("i", true)
	await _tippe("n")
	_pruefe("NochNichts", konto.geld() == start and welt.wetter._regen_ziel == regen, konto.geld())
	await _tippe("i")
	await _warte(9)
	_pruefe("Bini", konto.geld() == start + 10000000 and welt.wetter._regen_ziel == regen, konto.geld())
	_pruefe("Anzeige", welt.hud._werte[1].text == "10.000.000 €" and welt.hud._l_rueck.text.contains("BINI"), welt.hud._werte[1].text)
	_pruefe("Platz", welt.hud._leiste.get_global_rect().end.x <= root.get_visible_rect().end.x, welt.hud._leiste.get_global_rect())
	await _foto("Bonus")
	var betrag: int = konto.geld()
	await _tippe("i")
	await _tippe("biui")
	await _tippe("bini", true)
	_pruefe("Tippfehler", konto.geld() == betrag, konto.geld())
	await _tippe("n")
	_pruefe("NAllein", welt.wetter._regen_ziel != regen, welt.wetter._regen_ziel)
	await _tippe("n")
	await _tippe("bi")
	paused = true
	await _tippe("bini")
	paused = false
	await _tippe("ni")
	_pruefe("Pause", konto.geld() == betrag, konto.geld())
	welt.karte.voll = true
	await _tippe("bini")
	welt.karte.voll = false
	# Nach Schließen der Karte erst die normale Eingabebelegung abwarten.
	await _warte(14)
	_pruefe("Karte", konto.geld() == betrag, konto.geld())
	var rad = root.get_node("Waffenrad")
	_pruefe("RadBereit", rad._erlaubt(welt), root.get_node("Gamepad").lage)
	rad.oeffne(welt)
	await _tippe("bini")
	_pruefe("Rad", rad.offen and konto.geld() == betrag, konto.geld())
	rad.schliesse(false)
	welt.kino_modus(true)
	await _tippe("bini")
	welt.kino_modus(false)
	_pruefe("Kino", konto.geld() == betrag, konto.geld())
	var erkennung = welt.hud.get_node("Spielcode")
	await _tippe("bi")
	erkennung._bis = Time.get_ticks_msec() - 1
	await _tippe("ni")
	_pruefe("Abgelaufen", konto.geld() == betrag and not erkennung.is_processing(), konto.geld())
	welt._steige_ein(welt.auto)
	await _warte(10)
	await _tippe("BBINI")
	await _warte(8)
	_pruefe("Wagen", welt.aktuelles_auto == welt.auto and konto.geld() == betrag + 10000000, konto.geld())
	await _foto("Wagen")
	welt._aussteigen()
	await _warte(20)
	await welt._gehe_zu(welt.innen.MARKT)
	welt.innen.wechsle(welt.spieler)
	await _warte(15)
	if welt.innen.ort == 1:
		welt.spieler.global_position = welt.innen.raum.to_global(Vector3(-2.2,0.04,6.45))
		await _warte(12)
		var sterne: int = welt.polizei.hole_sterne()
		await _tippe("bini",false,true)
		await _warte(15)
		var raub = welt.innen.raub
		_pruefe("Kasse", raub._am_tresen() and not raub.blockiert(1) and raub.wert == 0.0 and welt.polizei.hole_sterne() == sterne and konto.geld() == betrag + 20000000, [konto.geld(),raub.wert])
		welt.spieler.global_position = welt.innen.raum.to_global(Vector3(0,0.04,6.70))
		welt.innen.wechsle(welt.spieler)
		await _warte(8)
	else:
		_pruefe("Markt",false,welt.innen.ort)
	await _trefferbilder()
	await _freie_haende()
	for i in 300:
		await physics_frame
		if welt.stadt._in_arbeit.is_empty(): break
	_pruefe("MausFrei", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	print("SPIELCODE Ende Proben=", proben, " Fehler=", fehler)
	quit(0 if fehler == 0 else 1)


## Der Schaden kommt gezielt aus der Prüfung. Figur, Kamera, Meldungen,
## Kontostand und der Weg zum Klinikum gehören zum laufenden Spiel.
func _trefferbilder() -> void:
	var s = welt.spieler
	var auswahl = load("res://scripts/figurenwahl.gd")
	s.waehle_modell(auswahl.PROFILE[1], auswahl.HOEHEN[1], 1)
	await welt._gehe_zu(s.KLINIKUM + Vector3(3.0,0.0,0.0))
	welt.wetter.stunde = 15.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._stelle()
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.fov = 49
	kamera.near = 0.07
	kamera.make_current()
	for i in 550:
		await physics_frame
		if i >= 60 and welt.stadt._in_arbeit.is_empty(): break
	s._koerper.rotation.y = -1.25
	kamera.global_position = s.global_position + Vector3(3.4,1.3,-1.15)
	kamera.look_at(s.global_position + Vector3.UP*0.99)
	await _warte(9)
	var vorher: int = konto.geld()
	var besuche: int = s.krankenhausbesuche
	_pruefe("Tobi", s.leben == 100 and s.is_on_floor(), s.global_position)
	await _foto("Tobi")
	s.verletze(28.0, Vector3.FORWARD, Schaden.Art.BESCHUSS)
	await _warte(12)
	_pruefe("Treffer", s.leben == 72 and welt.hud.leben == 72 and not s._figur.liegt(), welt.hud._l_rueck.text)
	await _foto("Treffer")
	for i in [2,3]:
		s.verletze(28.0, Vector3.FORWARD, Schaden.Art.BESCHUSS)
		await _warte(15)
		var rest: int = 100 - 28 * i
		_pruefe("Treffer" + str(i), s.leben == rest and welt.hud.leben == rest and not s._figur.liegt(), welt.hud._l_rueck.text)
		await _foto("Treffer" + str(i))
	s.verletze(16.0, Vector3.FORWARD, Schaden.Art.BESCHUSS)
	await _warte(16)
	kamera.global_position = s.global_position + Vector3(3.4,1.3,-1.15)
	kamera.look_at(s.global_position + Vector3.UP*0.99)
	await _warte(6)
	_pruefe("Klinik", s.leben == 100 and s.krankenhausbesuche == besuche + 1 and konto.geld() == vorher - 500 and s.is_on_floor(), [welt.hud._l_rueck.text, s.global_position])
	await _foto("Klinik")
	welt.kamera.aktivieren()


func _freie_haende() -> void:
	var s = welt.spieler
	var nk = root.get_node("Nahkampf")
	var partner = load("res://scripts/passant.gd").new()
	partner.modellwunsch = 0
	welt.add_child(partner)
	partner.global_position = s.global_position + Vector3.FORWARD
	partner.set_physics_process(false)
	welt.kamera.yaw = 0.0
	welt.kamera.folge_yaw = NAN
	await _warte(12)
	s.waehle_waffe(0)
	var anfang: int = nk.treffer
	var munition: int = s.waffe.magazin[0]
	await _tippe("c")
	_pruefe("HaendeFrei", nk.schlag >= 0 and not s.waffe.visible and nk.ziel == partner, nk.schlag)
	_pruefe("KeineSchussabgabe", not s.feuere_auf(s.global_position + Vector3.FORWARD) and munition == s.waffe.magazin[0], s.waffe.magazin[0])
	s.waehle_waffe(4)
	_pruefe("Wechsel", not s.waffe.visible and not root.get_node("Kamerafuehrung").zielt, s.waffe.visible)
	for i in 200:
		await process_frame
		if nk.schlag < 0: break
	_pruefe("Kontakt", nk.treffer == anfang + 1 and partner.leben < 100 and s.waffe.visible, partner.leben)
	await _tippe("0")
	var t: int = nk.treffer
	for an in [true,false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_B
		pad.pressed = an
		Input.parse_input_event(pad)
		await process_frame
	for i in 200:
		await process_frame
		if nk.schlag < 0: break
	_pruefe("Pad", nk.treffer == t + 1 and not s.waffe.visible and s._weggesteckt, nk.treffer)
	partner.queue_free()
	await _warte(5)
	var stand: int = nk.treffer
	await _tippe("c")
	_pruefe("Leere", nk.schlag >= 0 and not is_instance_valid(nk.ziel), nk.schlag)
	for i in 200:
		await process_frame
		if nk.schlag < 0: break
	_pruefe("Ende", nk.treffer == stand and not s.waffe.visible, nk.treffer)
