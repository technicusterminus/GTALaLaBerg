extends "res://pruefung/alltagstest.gd"

func _lauf() -> void:
	if not ("--testkonto" in OS.get_cmdline_user_args() and "--kein-mausfang" in OS.get_cmdline_user_args()):
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await process_frame
	await _warte(70)
	var test = load("res://pruefung/dachleiter.gd").new()
	test.foto = bild
	var werte: Dictionary = await test.pruefe(welt,welt.innen.leiter)
	for k in werte: _pruefe(k,werte[k],werte[k])
	_pruefe("Maus_frei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("KLINIKWEG Ende ",werte.size()+1," Fehler ",fehler)
	quit(0 if fehler == 0 else 1)
