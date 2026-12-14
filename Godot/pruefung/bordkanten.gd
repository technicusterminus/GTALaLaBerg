extends SceneTree
## Prüft die Bordkanten aus allen Rohsektoren sowie deren gebackene Fassungen.
const Kanten := preload("res://scripts/bordkanten.gd")


func _initialize() -> void:
	var daten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/sektoren.json"))
	var roh := 0
	var pakete := 0
	var kanten := 0
	var ok := true
	for e: Dictionary in daten.sektoren:
		var id: String = e.id
		var erwartet: int = Kanten.PLAN.data.get(id,[]).size()
		var f := FileAccess.open("res://daten/sektoren/%s.msh"%id,FileAccess.READ)
		for m: Dictionary in e.abschnitte:
			var v := int(m.v)
			var n := int(m.i)
			if m.n!="Bordstein_0":
				f.seek(f.get_position()+v*(20 if m.get("uv",false) else 12)+n*4)
				continue
			var felder := []
			felder.resize(Mesh.ARRAY_MAX)
			felder[Mesh.ARRAY_VERTEX] = _ecken(f.get_buffer(v*12).to_float32_array())
			felder[Mesh.ARRAY_INDEX] = f.get_buffer(n*4).to_int32_array()
			kanten += int(v/6.0)
			var zahl := Kanten.schneide(id,felder)
			roh += zahl
			if zahl!=erwartet or not _frei(id,felder):
				printerr("Rohsektor ",id," korrigiert ",zahl," erwartet ",erwartet)
				ok = false
			var pfad := "res://strecke/bodenpakete/%s.scn"%id
			if erwartet==0 or not ResourceLoader.exists(pfad):
				continue
			var szene := (load(pfad) as PackedScene).instantiate()
			for teil in szene.get_children():
				if not teil.has_meta("abschnitt") or e.abschnitte[teil.get_meta("abschnitt")].n!="Bordstein_0":
					continue
				var netz := teil as MeshInstance3D
				var gebacken := netz.mesh.surface_get_arrays(0)
				zahl = Kanten.schneide(id,gebacken)
				if zahl!=erwartet or not _frei(id,gebacken):
					printerr("Paket ",id," korrigiert ",zahl," erwartet ",erwartet)
					ok = false
				pakete+=1
			szene.free()
	print("BORDPRÜFUNG Sektoren=",daten.sektoren.size()," Kanten=",kanten," Korrekturen=",roh," Pakete=",pakete," ok=",ok)
	quit(0 if ok else 1)


func _frei(id: String, felder: Array) -> bool:
	if id!="S_N2_P1":
		return true
	# In der Katharinenstraße verlief eine Bordkante von der Einmündung
	# bis zur Fahrbahnmitte. Auch die zweite Hälfte muss frei bleiben.
	var p: PackedVector3Array = felder[Mesh.ARRAY_VERTEX]
	var ziel := Vector3(-582.19,12.6,630.83)
	for j in range(0,p.size()-5,6):
		if p[j].distance_to(p[j+1])>0.1 and Geometry3D.get_closest_point_to_segment(ziel,p[j],p[j+1]).distance_to(ziel)<0.6:
			return false
	return true


func _ecken(werte: PackedFloat32Array) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in range(0,werte.size(),3):
		p.append(Vector3(werte[i],werte[i+1],werte[i+2]))
	return p
