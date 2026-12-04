extends SceneTree
## Vorberechnete statische Geometrie für die Streaming-Sektoren.
## Aus dem Repository: Godot --path Godot -s ../Tools/backe_strassenfronten.gd
const ZIEL := "res://strecke/strassenmodelle"
const Strassenfronten := preload("res://scripts/stadtstrecke.gd")
const Bahnstrecke := preload("res://scripts/rueckweg.gd")

const Vorlagen := preload("res://scripts/stadtvorlagen.gd")

func _initialize() -> void:
	_backe.call_deferred()

func _backe() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Das Backen braucht einen Grafiktreiber für Modelle und Beschriftungen.")
		quit(1)
		return
	var bestand := {}
	var ordner := ZIEL
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ziel="):
			ordner = arg.trim_prefix("--ziel=")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ordner)) != OK:
		quit(1)
		return
	var fronten := Strassenfronten.new()
	var verzeichnis: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/sektoren.json"))
	for eintrag: Dictionary in verzeichnis.sektoren:
		var k := Vector2i(eintrag.index[0],eintrag.index[1])
		var sektor := Node3D.new()
		sektor.name = eintrag.id
		fronten.baue(sektor,k)
		if k.x >= -4 and k.x <= -1 and k.y >= -3 and k.y <= 0:
			Bahnstrecke.new().baue(sektor,k)
		bestand[eintrag.id] = sektor.get_child_count() > 0
		if bestand[eintrag.id]:
			for teil in sektor.find_children("*","",true,false):
				teil.owner = sektor
			var szene := PackedScene.new()
			var pfad := ordner.path_join(String(eintrag.id)+".scn")
			if szene.pack(sektor) != OK or ResourceSaver.save(szene,pfad,ResourceSaver.FLAG_COMPRESS) != OK:
				printerr("Fehler beim Speichern von ",pfad)
				sektor.free()
				quit(1)
				return
			print("STRASSENMODELL ",eintrag.id," ",szene.get_state().get_node_count())
		sektor.free()
	quit(0 if Vorlagen.verzeichne(ordner,Vorlagen.FRONTEN,bestand) == OK else 1)
