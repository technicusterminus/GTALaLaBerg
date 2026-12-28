extends SceneTree
## Godot --path Godot -s ../Tools/backe_hauptplatz.gd
## Gebäudeteile lassen sich beim Anfahren einzeln einsetzen. Alle behalten
## dabei die gemeinsam genutzten Materialien und Netze derselben Ressource.
const Vorlagen := preload("res://scripts/stadtvorlagen.gd")
func _initialize() -> void:
	_backe.call_deferred()

func _backe() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Für die Schaufenster und Beschriftungen wird ein Grafiktreiber benötigt.")
		quit(1)
		return
	# Erst im fertigen Szenenbaum laden, damit Konto und Spielereingaben
	# auch über die Abhängigkeiten der Stadt bereitstehen.
	var stadt = load("res://scripts/stadt.gd").new()
	var platz_typ = load("res://scripts/platz.gd")
	root.add_child(stadt)
	stadt.baeume_als_modell = true
	stadt.brunnen_als_modell = true
	var mitte := Node3D.new()
	root.add_child(mitte)
	mitte.position = Vector3(-15,10,-20)
	stadt.fokus = mitte
	var frist := Time.get_ticks_msec() + 60000
	for id: String in platz_typ.SEKTOREN:
		while not stadt.ist_geladen(id) and Time.get_ticks_msec() < frist:
			await process_frame
		if not stadt.ist_geladen(id):
			printerr("Boden am Hauptplatz fehlt: ", id)
			quit(1)
			return
	await physics_frame
	await physics_frame
	var platz = platz_typ.new()
	platz.stadt = stadt
	var gruppe := Node3D.new()
	root.add_child(gruppe)
	var fronten = load("res://scripts/hauptplatz_fronten.gd").new()
	var anzahl: int = await fronten.baue(gruppe,platz.boden)
	platz.free()
	if anzahl != HauptplatzDaten.FRONTEN.size() + 3 or fronten.schaufenster.is_empty():
		quit(1)
		return
	var teile: Array[PackedScene] = []
	var zier := Node3D.new()
	zier.name = "Gemeinsame Fassadenteile"
	for kind in gruppe.get_children():
		if kind is MultiMeshInstance3D:
			kind.reparent(zier,false)
			continue
		var haus := _packe(kind)
		if haus == null:
			quit(1)
			return
		teile.append(haus)
	var details := _packe(zier)
	zier.free()
	if details == null:
		quit(1)
		return
	teile.append(details)
	var paket := Resource.new()
	paket.set_meta("teile",teile)
	paket.set_meta("fronten",anzahl)
	paket.set_meta("schaufenster",fronten.schaufenster)
	var ordner: String = platz_typ.MODELLORDNER
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ziel="):
			ordner = arg.trim_prefix("--ziel=")
	var fehler := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ordner))
	if fehler == OK:
		fehler = ResourceSaver.save(paket,ordner.path_join(platz_typ.MODELLPFAD.get_file()),ResourceSaver.FLAG_COMPRESS)
	if fehler == OK:
		fehler = Vorlagen.verzeichne(ordner,Vorlagen.PLATZ,{"platz":true})
	print("PLATZMODELL Fronten=",anzahl," Ziele=",fronten.schaufenster.size()," Teile=",teile.size()," Fehler=",fehler)
	# Laufende Sektoraufträge auflösen, solange der Szenenbaum noch lebt.
	stadt.fokus = null
	while not stadt._in_arbeit.is_empty():
		await process_frame
	gruppe.queue_free()
	mitte.queue_free()
	stadt.queue_free()
	await process_frame
	quit(0 if fehler == OK else 1)

func _packe(knoten: Node) -> PackedScene:
	for kind in knoten.find_children("*","",true,false):
		kind.owner = knoten
	var szene := PackedScene.new()
	if szene.pack(knoten) != OK:
		return null
	return szene
