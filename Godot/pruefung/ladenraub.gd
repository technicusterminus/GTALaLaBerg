extends "res://pruefung/alltagstest.gd"
## Prüfung der drei fiktiven Kassen. Nur die Wege zwischen und in den
## Geschäften werden abgekürzt. Tasten und Kassenuhr laufen im Spiel.
const BETRAG := {1: 95, 4: 220, 5: 145}
var figur
var innen
var konto
var raub
var augen := Camera3D.new()
var anzahl := 0


func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	anzahl += 1
	if not ok: fehler += 1
	print("LADENRAUB ", titel, " ok=", ok, " ", wert)


func _druck(an: bool, pad := false) -> void:
	if pad:
		var j := InputEventJoypadButton.new()
		j.button_index = JOY_BUTTON_Y
		j.pressed = an
		Input.parse_input_event(j)
	else:
		var e := InputEventKey.new()
		e.keycode = KEY_B
		e.physical_keycode = KEY_B
		e.pressed = an
		Input.parse_input_event(e)


func _platz(p: Vector3) -> void:
	figur.global_position = innen.raum.to_global(p + Vector3.UP * 0.035)
	figur._koerper.rotation.y = 0.0
	figur.velocity = Vector3.ZERO
	await _warte(13)


func _zur_kasse() -> void:
	await _platz(Vector3(-2.2, 0, 6.45) if innen.ort == 1 else Vector3(0, 0, -3.85))


func _bild(titel: String, nah := false) -> void:
	if bild.is_empty(): return
	var her := Vector3(-2.46, 1.65, -3.32)
	var hin := Vector3(-0.15, 1.25, -5.57)
	if nah:
		her = Vector3(-1.34, 1.53, -4.47)
		hin = Vector3(-0.63, 1.27, -5.31)
	if innen.ort == 1:
		her = Vector3(-0.51, 1.62, 6.52)
		hin = Vector3(-2.43, 1.14, 5.18)
	augen.global_position = innen.raum.to_global(her)
	augen.look_at(innen.raum.to_global(hin))
	augen.make_current()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var ok := root.get_texture().get_image().save_png(bild + titel + ".png") == OK
	_pruefe("Bild_" + titel, ok, raub.wert)
	welt.kamera.aktivieren()


func _betreten(nr: int) -> bool:
	var ort: Vector3 = innen.MARKT
	if nr != 1:
		ort = welt.laeden.ort_von(welt.laeden.Ladenart.WAFFEN if nr == 4 else welt.laeden.Ladenart.MODE)
	await welt._gehe_zu(ort)
	print("LADENRAUB Eingang_", nr, " ", figur.global_position, " ", innen.angebot(figur.global_position))
	innen.wechsle(figur)
	await _warte(15)
	_pruefe("Eintritt_" + str(nr), innen.ort == nr and figur.is_on_floor(), [innen.ort, figur.global_position])
	return innen.ort == nr


func _verlassen() -> void:
	await _platz(Vector3(0, 0, 6.70))
	innen.wechsle(figur)
	await _warte(8)
	_pruefe("Ausgang", innen.ort == 0, innen.ort)


func _abbruch() -> void:
	var start: int = konto.geld()
	_druck(true)
	await _warte(12)
	await _zur_kasse()
	_pruefe("AmEingangGedrueckt", raub.wert == 0.0, raub.wert)
	_druck(false)
	await _warte(5)
	_druck(true)
	await _warte(40)
	_pruefe("Teilstand", raub.wert > 0.12 and raub.wert < 0.60, raub.wert)
	_druck(false)
	await _warte(24)
	_pruefe("Loslassen", raub.wert == 0.0 and konto.geld() == start, [raub.wert, konto.geld()])
	_druck(true)
	await _warte(32)
	await _platz(Vector3(0, 0, 3.75))
	await _warte(17)
	_pruefe("Weggehen", raub.wert == 0.0 and konto.geld() == start, [raub.wert, konto.geld()])
	_druck(false)
	await _zur_kasse()


func _abschluss(nr: int) -> void:
	var pad := nr == 5
	var vorher: int = konto.geld()
	var sterne: int = welt.polizei.hole_sterne()
	_druck(true, pad)
	await _warte(90)
	_pruefe("NochKeineGutschrift_" + str(nr), raub.wert > 0.5 and raub.wert < 1 and konto.geld() == vorher, [raub.wert, konto.geld()])
	if nr == 5:
		_pruefe("ModusKaufGesperrt", not welt.laeden.kaufe(2) and konto.geld() == vorher, konto.geld())
	await _bild("Kasse" + str(nr), nr == 4)
	await _warte(40)
	var soll: int = vorher + BETRAG[nr]
	_pruefe("Auszahlung_" + str(nr), konto.geld() == soll and raub.sperren.get(nr, 0) > 0, [konto.geld(), raub.sperren])
	_pruefe("Alarm_" + str(nr), welt.polizei.hole_sterne() >= maxi(sterne, 2), welt.polizei.hole_sterne())
	if nr == 5: await _bild("Alarm")
	if nr == 4: await _warte(125)
	_druck(false, pad)
	await _warte(5)
	_pruefe("Einmalig_" + str(nr), konto.geld() == soll, konto.geld())
	if nr == 5:
		_pruefe("SperrzeitKauf", not welt.laeden.kaufe(2) and konto.geld() == soll, konto.geld())
	await _verlassen()


func _sperre() -> void:
	var vorher: int = konto.geld()
	if not await _betreten(4): return
	await _zur_kasse()
	var rest: float = raub.sperren.get(4, 0.0)
	paused = true
	for i in 10: await process_frame
	paused = false
	_pruefe("Pause", rest > 0.0 and is_equal_approx(raub.sperren.get(4, 0.0), rest), rest)
	_druck(true)
	await _warte(128)
	_druck(false)
	await _warte(4)
	_pruefe("Wiedereintritt", konto.geld() == vorher and raub.wert == 0.0, [konto.geld(), raub.wert])
	# Nur die lokale Sperrfrist im Test vorspulen.
	raub.sperren[4] = 0.1
	await _warte(20)
	_druck(true)
	await _warte(38)
	_pruefe("WiederOffen", raub.wert > 0.12 and konto.geld() == vorher, raub.wert)
	var besuche: int = figur.krankenhausbesuche
	figur.ins_krankenhaus()
	await _warte(12)
	_druck(false)
	_pruefe("Versetzt", figur.krankenhausbesuche == besuche + 1 and innen.ort == 0 and raub.wert == 0.0, [innen.ort, raub.wert])
	_pruefe("KeineGutschrift", konto.geld() == vorher - mini(500, vorher / 4), konto.geld())


func _festnahme() -> void:
	if not await _betreten(4): return
	await _zur_kasse()
	var vorher: int = konto.geld()
	var zugriff: int = welt.polizei.festnahmen
	_pruefe("Rueckkehr", raub.wert == 0.0 and not raub.blockiert(4), raub.wert)
	_druck(true)
	await _warte(30)
	_pruefe("VorVersetzen", raub.wert > 0.05, raub.wert)
	welt.polizei.setze_sterne(3)
	welt.polizei._festnahme()
	await _warte(15)
	_druck(false)
	_pruefe("Inspektion", welt.polizei.festnahmen == zugriff + 1 and innen.ort == 0 and raub.wert == 0.0 and konto.geld() == maxi(0, vorher - 100 - vorher/10), [innen.ort, raub.wert, konto.geld()])


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	create_timer(180, true, false, true).timeout.connect(func():
		print("LADENRAUB Zeitgrenze ok=false")
		quit(1))
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	figur = welt.spieler
	innen = welt.innen
	raub = innen.raub
	konto = root.get_node("Konto")
	konto.gutschrift(300)
	# Die Leitstelle zählt die Alarmstufen. Zufällige Festnahmen auf dem
	# Weg zum nächsten Laden bleiben aus. Der Zugriff folgt als eigene Probe.
	welt.polizei.set_physics_process(false)
	welt.add_child(augen)
	augen.fov = 52.0
	augen.near = 0.035
	augen.far = 70
	_druck(true)
	await _warte(15)
	_druck(false)
	_pruefe("Draussen", raub.wert == 0.0 and not raub.is_physics_processing(), raub.wert)
	await welt._gehe_zu(Vector3(-376.3, 0, 260))
	if await _betreten(4):
		await _abbruch()
		await _abschluss(4)
	if await _betreten(5):
		await _zur_kasse()
		var geld: int = konto.geld()
		_pruefe("Kaufen", welt.laeden.kaufe(1) and konto.geld() == geld - 45, [geld, konto.geld()])
		_pruefe("GetrennteKassen", raub.blockiert(4) and not raub.blockiert(5), raub.sperren)
		welt.polizei.setze_sterne(4)
		await _abschluss(5)
	if await _betreten(1):
		await _zur_kasse()
		figur.leben = 70.0
		var vorher: int = konto.geld()
		innen.wechsle(figur)
		_pruefe("EinkaufMarkt", innen.ort == 1 and konto.geld() == vorher - 5 and figur.leben > 70.0, [innen.ort, konto.geld()])
		if innen.ort == 1: await _abschluss(1)
	await _sperre()
	await _festnahme()
	_pruefe("MausFrei", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	for i in 470:
		await physics_frame
		if i >= 45 and welt.stadt._in_arbeit.is_empty(): break
	print("LADENRAUB Ende Proben=", anzahl, " Fehler=", fehler)
	quit(0 if fehler == 0 else 1)
