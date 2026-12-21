extends SceneTree
## Godot --path Godot -s ../Tools/backe_bodenpakete.gd
## Große Sektoren enthalten zehntausende Bodendreiecke. Grundraster und
## Kollisionsformen einmalig aus den gleichen Daten wie im Spiel vorbereiten.
const ZIEL := "res://strecke/bodenpakete"

const Vorlagen := preload("res://scripts/stadtvorlagen.gd")

func _initialize() -> void:
	_backe.call_deferred()

func _backe() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Zum Speichern der Stadtnetze ist ein Grafiktreiber erforderlich.")
		quit(1)
		return
	var bestand := {}
	var waende := {}
	var ordner := ZIEL
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ziel="):
			ordner = arg.trim_prefix("--ziel=")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ordner)) != OK:
		quit(1)
		return
	# Erst nach dem Laden der Autoloads auflösen. Die Stadt verwendet über
	# die Verkehrsmodelle das Spieler-Konto auch beim vorbereitenden Backen.
	var stadt = load("res://scripts/stadt.gd").new()
	root.add_child(stadt)
	stadt.baeume_als_modell = true
	stadt.brunnen_als_modell = true
	for k: Vector2i in stadt._eintraege:
		var e: Dictionary = stadt._eintraege[k]
		# Vom Westufer reicht der Blick bis in den Altstadthang. Auch
		# benachbarte kleine Sektoren würden hier während der Fahrt bauen.
		var ostzugang := k.x >= -3 and k.x <= 1 and k.y >= -2 and k.y <= 2
		if int(e.kollision_ecken) < 95000 and not ostzugang:
			continue
		stadt._lese(e,false)
		var d: Dictionary = stadt._fertig.pop_back()
		var netz := Node3D.new()
		netz.name = e.id
		var auftraege: Array = await stadt._baue_stadtnetz(netz,d,k,false)
		for teil in netz.get_children():
			teil.owner = netz
		var szene := PackedScene.new()
		var netzpfad := ordner.path_join(String(e.id)+".scn")
		if szene.pack(netz) != OK or ResourceSaver.save(szene,netzpfad,ResourceSaver.FLAG_COMPRESS) != OK:
			printerr("Stadtnetz fehlt: ",netzpfad)
			netz.free()
			quit(1)
			return
		netz.free()
		stadt._bereite_boden(e,k,d.flaechen,d.badwege,auftraege)
		var grund: Dictionary = stadt._fertig.pop_back()
		var formen: Array[ConcavePolygonShape3D] = []
		for feld in grund.felder.values():
			var form := ConcavePolygonShape3D.new()
			form.set_faces(feld.ecken)
			formen.append(form)
		var paket := Resource.new()
		paket.set_meta("quelle",stadt.bodenquelle(e))
		var daten: Dictionary = d.waende
		daten["quelle"] = paket.get_meta("quelle")
		waende[e.id] = daten
		paket.set_meta("boden",grund.boden)
		paket.set_meta("formen",formen)
		bestand[e.id] = true
		var pfad := ordner.path_join(String(e.id)+".res")
		if ResourceSaver.save(paket,pfad,ResourceSaver.FLAG_COMPRESS) != OK:
			printerr("Bodenpaket fehlt: ",pfad)
			quit(1)
			return
		print("BODENPAKET ",e.id," Formen=",formen.size())
	var wandpaket := Resource.new()
	wandpaket.set_meta("sektoren",waende)
	if ResourceSaver.save(wandpaket,ordner.path_join("waende.res"),ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Wandpaket konnte nicht gespeichert werden")
		quit(1)
		return
	stadt.free()
	quit(0 if Vorlagen.verzeichne(ordner,Vorlagen.BODEN,bestand) == OK else 1)
