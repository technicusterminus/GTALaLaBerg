extends SceneTree
## Verdeckter Einzeltest mit --spielbeginn=frei und optional --bild=<Präfix>.
## Nur der Kartenlayer wird benötigt. Die Fenstergröße bleibt unangetastet.

var karte
var fehler := 0
var pruefungen := 0


func _initialize() -> void:
	_lauf.call_deferred()


func _pruefe(name: String, ok: bool) -> void:
	pruefungen += 1
	if not ok:
		fehler += 1
		print("KARTENZIEL FEHLT ",name)


func _taste(taste: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = taste
	e.pressed = true
	karte._unhandled_input(e)


func _maus(punkt: Vector2, knopf: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.position = punkt
	e.button_index = knopf
	e.pressed = true
	karte._markiere(e)


func _ziele(groesse: Vector2) -> void:
	karte._gross.size = groesse
	var rahmen: Rect2 = karte._kartenrahmen()
	var maximal := 0.0
	for ort: Vector3 in karte.ORTE.values():
		var p: Vector2 = karte._auf_vollkarte(ort)
		karte._zeiger = p
		_taste(JOY_BUTTON_A)
		var ziel: Vector3 = karte.markierung
		_pruefe("Ortsmarkierung %s" % ort, ziel.is_finite() and ziel.distance_to(ort) < 0.01)
		_taste(JOY_BUTTON_X)
		_pruefe("X löscht", not karte.markierung.is_finite())
		_maus(p, MOUSE_BUTTON_LEFT)
		_pruefe("Maus und Pad %s" % ort, ziel.is_finite() and ziel.distance_to(karte.markierung) < 0.01)
		_maus(p, MOUSE_BUTTON_RIGHT)
		_pruefe("Rechtsklick löscht", not karte.markierung.is_finite())
	for x in [-1,0,1]:
		for y in [-1,0,1]:
			var richtung := Vector2(x,y)
			karte._zeiger = rahmen.get_center() + rahmen.size * richtung
			var punkt: Vector2 = karte._zeiger
			var soll := rahmen.get_center() + rahmen.size * richtung * 0.5
			_pruefe("Zeiger begrenzt %s" % richtung, punkt.distance_to(soll) < 0.01)
			karte.markierung = Vector3.INF
			_taste(JOY_BUTTON_A)
			var ziel: Vector3 = karte.markierung
			var daneben: float = karte._auf_vollkarte(ziel).distance_to(punkt) if ziel.is_finite() else INF
			maximal = maxf(maximal, daneben)
			_pruefe("Atlasrand %s" % richtung, daneben < 1.0)
			karte.markierung = Vector3.INF
			_maus(punkt, MOUSE_BUTTON_LEFT)
			_pruefe("Maus am Rand %s" % richtung, ziel.is_finite() and ziel == karte.markierung)
			if richtung != Vector2.ZERO:
				_maus(punkt + richtung, MOUSE_BUTTON_LEFT)
				_pruefe("Außenklick %s" % richtung, ziel == karte.markierung)
	print("KARTENZIEL ", groesse, " maximaler Fehler ",maximal," px")


func _lauf() -> void:
	# Im Einzeltest fehlt die Registrierung aus Welt._eingaben. Die echten
	# Gamepad-Tasten für Menü und Karte kommen aus der Belegung des Spiels.
	for aktion: String in ["menue", "karte"]:
		if not InputMap.has_action(aktion):
			InputMap.add_action(aktion)
	var pad = root.get_node("Gamepad")
	pad._belege(pad.Lage.KARTE)
	karte = load("res://scripts/karte.gd").new()
	root.add_child(karte)
	karte.fokus = Node3D.new()
	root.add_child(karte.fokus)
	karte.fokus.position = Vector3(-1672.1, 0, 145.3)
	karte.schalte_vollkarte(true)
	_pruefe("Atlas geladen", karte.voll and karte._atlas_aktiv)
	if karte.voll:
		karte._gross.set_anchors_preset(Control.PRESET_TOP_LEFT)
		for groesse: Vector2 in [Vector2(1280,720),Vector2(1600,900),Vector2(900,1600)]:
			_ziele(groesse)
		karte._zeiger = karte._auf_vollkarte(karte.FLUGPLATZ)
		karte._gross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_taste(JOY_BUTTON_A)
		_pruefe("Ort nach Größenwechsel", karte.markierung.distance_to(karte.FLUGPLATZ) < 0.01)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--bild="):
				await RenderingServer.frame_post_draw
				var foto := root.get_texture().get_image()
				_pruefe("Foto", foto.save_png(a.trim_prefix("--bild=")+"Atlas.png") == OK)
		karte.schalte_vollkarte(false)
		_pruefe("Spiel läuft", not paused)
	await process_frame
	print("KARTENZIEL Ende Fehler=",fehler," Prüfungen=",pruefungen)
	quit(0 if fehler == 0 else 1)
