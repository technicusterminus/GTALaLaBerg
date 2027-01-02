extends SceneTree
## Legt die umgewandelten Effekte als Godot-Ressource ab: res://effekte/NAME.efkefc -> res://effekte/NAME.res.
## Die Bilder daneben müssen schon importiert sein. Danach werden die .efkefc nicht mehr gebraucht.
##   Godot --headless --audio-driver Dummy --path Godot -s <dieses Skript>
func _initialize() -> void:
	GDExtensionManager.load_extension("res://addons/effekseer/effekseer.gdextension")
	if not ClassDB.class_exists("EffekseerEffect"):
		print("EFFEKTE Erweiterung fehlt")
		quit(1)
		return
	var fehler := 0
	for datei in DirAccess.get_files_at("res://effekte"):
		if not datei.ends_with(".efkefc"): continue
		var effekt = ClassDB.instantiate("EffekseerEffect")
		effekt.import("res://effekte/"+datei,true)
		var ziel := "res://effekte/%s.res" % datei.get_basename()
		var ergebnis := ResourceSaver.save(effekt,ziel,ResourceSaver.FLAG_COMPRESS)
		var bilder := ResourceLoader.get_dependencies(ziel).size()
		if ergebnis != OK or bilder == 0: fehler += 1
		print("EFFEKT ",datei.get_basename()," ",error_string(ergebnis)," Bilder=",bilder)
	quit(fehler)
