extends SceneTree
## Godot --path Godot -s res://pruefung/gehwegwangen.gd
## Alle verwaisten Gehwegwände müssen im Rohnetz, im gebackenen Netz und in der Kollision
## gefunden und gekürzt werden. Nach neu gebackenen Paketen die Fundstellen mit -- --schreibe
## erneuern; ohne den Schalter meldet die Prüfung veraltete Fundstellen.
const Wangen := preload("res://scripts/gehwegwangen.gd")


func _initialize() -> void:
	var daten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/sektoren.json"))
	var soll := 0
	var roh := 0
	var paket_soll := 0
	var paket_ist := 0
	var form_ist := 0
	var form_soll := 0
	var laengste := 0
	var sicht := 0
	var rest := 0
	var alle := {}
	var veraltet: Array[String] = []
	var schreiben := "--schreibe" in OS.get_cmdline_user_args()
	for e: Dictionary in daten.sektoren:
		var id: String = e.id
		var plan: Dictionary = Wangen.PLAN.data.get(id, {})
		if plan.is_empty():
			continue
		var f := FileAccess.open("res://daten/sektoren/%s.msh" % id, FileAccess.READ)
		for i in e.abschnitte.size():
			var m: Dictionary = e.abschnitte[i]
			var v := int(m.v)
			var n := int(m.i)
			if not plan.has(str(i)):
				f.seek(f.get_position() + v * (20 if m.get("uv", false) else 12) + n * 4)
				continue
			var felder := []
			felder.resize(Mesh.ARRAY_MAX)
			var zahlen := f.get_buffer(v * 12).to_float32_array()
			var ecken := PackedVector3Array()
			for j in range(0, zahlen.size(), 3):
				ecken.append(Vector3(zahlen[j], zahlen[j + 1], zahlen[j + 2]))
			felder[Mesh.ARRAY_VERTEX] = ecken
			felder[Mesh.ARRAY_INDEX] = f.get_buffer(n * 4).to_int32_array()
			if m.get("uv", false):
				f.seek(f.get_position() + v * 8)
			soll += plan[str(i)].size()
			roh += Wangen.schneide(id, i, felder)
		var netzpfad := "res://strecke/bodenpakete/%s.scn" % id
		if not ResourceLoader.exists(netzpfad):
			continue
		var szene := (load(netzpfad) as PackedScene).instantiate()
		var stellen := {"netz": {}, "formen": []}
		for teil in szene.get_children():
			if teil.has_meta("abschnitt") and plan.has(str(teil.get_meta("abschnitt"))):
				var nr: int = teil.get_meta("abschnitt")
				paket_soll += plan[str(nr)].size()
				var fund := []
				paket_ist += Wangen.schneide(id, nr, teil.mesh.surface_get_arrays(0), [], fund)
				stellen.netz[str(nr)] = fund
				var uhr := Time.get_ticks_usec()
				Wangen.netz(id, nr, teil.mesh)
				sicht = maxi(sicht, Time.get_ticks_usec() - uhr)
		szene.free()
		for zeilen: Array in plan.values():
			form_soll += zeilen.size()
		var formen: Array = load("res://strecke/bodenpakete/%s.res" % id).get_meta("formen")
		for form: ConcavePolygonShape3D in formen:
			var fund := []
			form_ist += Wangen.flaechen(id, form.get_faces(), fund)
			stellen.formen.append(fund)
		var start := Time.get_ticks_msec()
		for form: ConcavePolygonShape3D in Wangen.formen(id, formen):
			rest += Wangen.flaechen(id, form.get_faces()) if not schreiben and id == "S_N1_P0" else 0
		laengste = maxi(laengste, Time.get_ticks_msec() - start) if id != "S_N1_P0" else laengste
		alle[id] = stellen
		if not schreiben and JSON.stringify(Wangen.STELLEN.data.get(id)) != JSON.stringify(JSON.parse_string(JSON.stringify(stellen))):
			veraltet.append(id)
	if schreiben:
		var ziel := FileAccess.open("res://strecke/gehwegwangen_pakete.json", FileAccess.WRITE)
		ziel.store_string(JSON.stringify(alle).replace("},", "},\n") + "\n")
		ziel.close()
	# Was in Netz und Kollision gleichermaßen fehlt, hat schon das Backen ausgeschnitten.
	var ok := soll > 0 and roh >= soll - 2 and absi(paket_ist - form_ist) < 60 and paket_ist > paket_soll * 0.97 \
			and veraltet.is_empty() and rest < 20
	print("WANGEN_TEST ok=%s roh=%d/%d paket=%d/%d kollision=%d/%d laengste=%d ms sicht=%.1f ms rest=%d veraltet=%s" % [ok, roh, soll, paket_ist, paket_soll, form_ist, form_soll, laengste, sicht / 1000.0, rest, veraltet])
	quit(0 if ok else 1)
