extends RefCounted

# Vorberechneter Zuschnitt auf die Geländeebenen nach dem Bahneinschnitt.
const PFAD := "res://strecke/weganschluss.bin"
const ARTEN := ["Road_111", "Gehweg_332", "Bordstein_0", "Kollision"]
static var daten := _lesen()


static func _punkte(f: FileAccess) -> PackedVector3Array:
	var punkte := PackedVector3Array()
	punkte.resize(f.get_32())
	if not punkte.is_empty():
		var xyz := f.get_buffer(punkte.size()*12).to_float32_array()
		for i in punkte.size():
			punkte[i] = Vector3(xyz[i*3],xyz[i*3+1],xyz[i*3+2])
	return punkte


static func _lesen() -> Dictionary:
	var f := FileAccess.open(PFAD, FileAccess.READ)
	var ergebnis := {}
	if f == null:
		push_error("Weganschlüsse fehlen. Bitte Tools/erzeuge_weganschluss.py ausführen.")
		return ergebnis
	for sektor in f.get_32():
		var id := f.get_buffer(f.get_32()).get_string_from_ascii()
		var s := {}
		for art in ARTEN:
			var anzahl := f.get_32()
			s[art] = {"anzahl": anzahl, "aus": f.get_buffer(f.get_32()*4).to_int32_array()}
		s.punkte = _punkte(f)
		s.ohne_profil = f.get_buffer(f.get_32()*4).to_int32_array()
		s.wiese = _punkte(f)
		s.naehte = {}
		for j in f.get_32():
			var ort := Vector3(f.get_float(),f.get_float(),f.get_float())
			var hoehe := f.get_float()
			var indizes := f.get_buffer(f.get_32()*4).to_int32_array()
			s.naehte[ort] = {"hoehe":hoehe,"indizes":indizes}
		ergebnis[id] = s
	return ergebnis


# Zusammenhängende Bereiche in einem Stück übernehmen, auch bei der Kollision.
static func _schneide(alt: Variant, aus: PackedInt32Array) -> Variant:
	var neu: Variant = alt.slice(0,0)
	var anfang := 0
	for i in range(0,aus.size(),2):
		neu.append_array(alt.slice(anfang,aus[i]))
		anfang = aus[i+1]
	neu.append_array(alt.slice(anfang))
	return neu


static func _anfuegen(teil: Dictionary, punkte: PackedVector3Array) -> void:
	var pos: PackedVector3Array = teil.pos
	var idx: PackedInt32Array = teil.idx
	for i in punkte.size():
		idx.append(pos.size()+i)
	pos.append_array(punkte)
	teil.pos = pos
	teil.idx = idx


static func anpassen(e: Dictionary, abschnitte: Array, flaechen: PackedVector3Array) -> PackedVector3Array:
	if not daten.has(e.id):
		return flaechen
	var s: Dictionary = daten[e.id]
	var teile := {}
	var pflaster := {}
	var wiese := {}
	for i in abschnitte.size():
		var art: String = e.abschnitte[i].n
		if art in ARTEN and abschnitte[i].idx.size() == s[art].anzahl:
			teile[art] = abschnitte[i]
		if not s.wiese.is_empty():
			if art == "Ground_221gruen":
				wiese = abschnitte[i]
			elif art == "Plaza_f333" and abschnitte[i].idx.size() == s.wiese.size():
				var ort: Vector3 = abschnitte[i].pos[abschnitte[i].idx[0]]
				if ort.distance_to(s.wiese[0])<0.20:
					pflaster = abschnitte[i]
	if not s.wiese.is_empty() and (pflaster.is_empty() or wiese.is_empty()):
		push_error("Pflaster am Damm veraltet. Bitte Tools/erzeuge_weganschluss.py ausführen.")
		return flaechen
	if teile.size()!=3 or (not flaechen.is_empty() and flaechen.size()!=s.Kollision.anzahl):
		push_error("Weganschlüsse %s veraltet. Bitte Tools/erzeuge_weganschluss.py ausführen." % e.id)
		return flaechen
	# Die langen und kurzen Wiesenränder treffen sich am selben Höhenpunkt.
	# Die Kollision hat hier noch ihre ursprünglichen Dreiecksnummern.
	if not s.naehte.is_empty():
		for i in abschnitte.size():
			if e.abschnitte[i].n != "Ground_221gruen":
				continue
			var pos: PackedVector3Array = abschnitte[i].pos
			for j in pos.size():
				if s.naehte.has(pos[j]):
					pos[j].y = s.naehte[pos[j]].hoehe
			abschnitte[i].pos = pos
		if not flaechen.is_empty():
			for ort: Vector3 in s.naehte:
				for j: int in s.naehte[ort].indizes:
					if flaechen[j]==ort:
						flaechen[j].y = s.naehte[ort].hoehe
	for art in teile:
		teile[art].idx = _schneide(teile[art].idx,s[art].aus)
	var punkte: PackedVector3Array = s.punkte
	_anfuegen(teile.Road_111,punkte)
	if not s.wiese.is_empty():
		pflaster.idx = PackedInt32Array()
		_anfuegen(wiese,s.wiese)
	if not flaechen.is_empty():
		flaechen = _schneide(flaechen,s.Kollision.aus)
		flaechen.append_array(s.wiese)
		flaechen.append_array(punkte)
	return flaechen
