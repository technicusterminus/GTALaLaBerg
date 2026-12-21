extends SceneTree
## Mit --spielbeginn=frei --testkonto und optional --bild=<Präfix>.
## Spielwelt und Waffenrad bleiben unverändert. Nur das flüchtige Konto erhält die Waffen.

var fehler := 0
var bild := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--testkonto" not in args:
		printerr("Die Radprüfung benötigt ein flüchtiges Testkonto.")
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()


func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	if not ok:
		fehler += 1
	print("RAD ", titel, " ok=", ok, " ", wert)


func _aufnahme(titel: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if not bild.is_empty():
		var pfad := bild + "_" + titel + ".png"
		_pruefe(titel, root.get_texture().get_image().save_png(pfad) == OK, pfad)


func _unterlage(rad) -> void:
	# Zwei entgegengesetzte Hintergründe auf der Ebene der Pad-Hinweise.
	# Innen müssen Bild, Spalten und Schrift unabhängig davon identisch bleiben.
	var ebene := CanvasLayer.new()
	ebene.layer = rad.layer - 1
	root.add_child(ebene)
	var flaeche := ColorRect.new()
	flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ebene.add_child(flaeche)
	flaeche.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fotos: Array[Image] = []
	for farbe in [Color.BLACK, Color.WHITE]:
		flaeche.color = farbe
		await process_frame
		await RenderingServer.frame_post_draw
		fotos.append(root.get_texture().get_image())
	ebene.queue_free()
	var mitte := fotos[0].get_size() / 2
	var radius := floori(minf(mitte.y * 2.0 / 1080.0, mitte.x * 2.0 / 680.0) * 295.0)
	var anders := 0
	for y in range(-radius, radius, 3):
		for x in range(-radius, radius, 3):
			if x*x + y*y > radius*radius:
				continue
			var p := mitte + Vector2i(x, y)
			if fotos[0].get_pixelv(p) != fotos[1].get_pixelv(p):
				anders += 1
	_pruefe("kontrastprobe", fotos[0].get_pixel(5,5) != fotos[1].get_pixel(5,5), radius)
	_pruefe("rad_deckt_hinweise", anders == 0, anders)


func _lauf() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	var welt = current_scene
	# Während des Bildervergleichs darf keine Startmission die Steuerung sperren.
	welt.drehbuch.automatisch = false
	var konto = root.get_node("Konto")
	var rad = root.get_node("Waffenrad")
	var frist := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < frist:
		await process_frame
		if welt.auto != null and rad._bilder.size() == 7 and rad._erlaubt(welt):
			break
	if welt.auto == null or rad._bilder.size() != 7 or not rad._erlaubt(welt):
		_pruefe("start", false, rad._bilder.size())
		quit(1)
		return
	var s = welt.spieler
	var w = s.waffe
	var zeit := Engine.time_scale
	_pruefe("gesperrt", rad.munitionsstand(w, 6).is_empty(), rad.munitionsstand(w, 6))
	var grenzen := [12,45,9,1,5,24,6]
	for i in grenzen.size():
		konto.gib_waffe(i)
		w.magazin[i] = grenzen[i] - 1
	s.waehle_waffe(0)
	rad.oeffne(welt)
	for i in grenzen.size():
		var text: String = rad.munitionsstand(w, i)
		_pruefe("magazin_%d" % i, text == "%d/%d" % [grenzen[i]-1,grenzen[i]], text)
	rad.gewaehlt = 4
	welt.hud.zeige_rueckmeldung("Pistole")
	await _aufnahme("alle")
	_pruefe("vorschau", rad.offen and w.art == 0 and rad.gewaehlt == 4, w.art)
	await _unterlage(rad)
	rad.gewaehlt = 1
	rad.schliesse(true)
	_pruefe("wechsel", w.art == 1 and w.kapazitaet() == 45 and w.magazin[1] == 44, w.art_name())
	w.magazin[1] = 0
	w.nachladen()
	rad.oeffne(welt)
	_pruefe("leer", rad.munitionsstand(w,1) == "0/45" and w.ladeende > 0.0, w.art_name())
	await _aufnahme("nachladen")
	frist = Time.get_ticks_msec() + 4000
	while w.ladeende > 0 and Time.get_ticks_msec() < frist:
		await process_frame
	_pruefe("nachgeladen", rad.munitionsstand(w,1) == "45/45" and rad.offen, w.art_name())
	rad.schliesse(false)
	_pruefe("schliessen", not rad.offen and is_equal_approx(Engine.time_scale,zeit), Engine.time_scale)
	print("RAD_ENDE fehler=",fehler)
	quit(0 if fehler == 0 else 1)
