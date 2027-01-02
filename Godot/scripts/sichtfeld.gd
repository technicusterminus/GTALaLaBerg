extends RefCounted
## Godot misst die Sichtweite bis zur Mitte des Netzes. Reicht ein MultiMesh über einen ganzen
## 500-m-Sektor, liegt sie am Sektorrand bis zu 354 m entfernt: Türen und Gesimse mit 260 m
## Sicht fehlten dort unmittelbar vor der Spielfigur. Hier entstehen Felder passend zur Sicht.


static func _zelle(sicht: float) -> float:
	return clampf(sicht*0.6,40.0,250.0)


## Gleiche Aufteilung für gebackene Netze und direkt aus dem Plan gebaute Felder.
## Die Indizes halten die benutzerdefinierten Farben an der richtigen Instanz.
static func _felder(zelle: float, lagen: Array, mm: MultiMesh = null) -> Dictionary:
	var anzahl := mm.instance_count if mm != null else lagen.size()
	var vorhanden := lagen.size() == anzahl
	var felder := {}
	for i in anzahl:
		var ort: Vector3 = lagen[i].origin if vorhanden else mm.get_instance_transform(i).origin
		var k := Vector2i(floori(ort.x/zelle),floori(ort.z/zelle))
		if not felder.has(k):
			felder[k] = PackedInt32Array()
		felder[k].append(i)
	return felder


## Neue Gruppen nur einmal schreiben. Eine einzelne Zelle behält ihren Namen und
## ihre Sichtweite, mehrere erhalten denselben Zuschlag wie beim nachträglichen Teilen.
static func aus_plan(eltern: Node3D, name: String, netz: Mesh, sicht: float, lagen: Array,
		schatten: bool, daten := PackedColorArray(), budget_us := -1) -> int:
	assert(daten.is_empty() or daten.size() == lagen.size())
	var beginn := Time.get_ticks_usec()
	var zelle := _zelle(sicht)
	var felder := _felder(zelle,lagen)
	var geteilt := felder.size() > 1
	var eingesetzt := 0
	for k: Vector2i in felder:
		if budget_us >= 0 and eingesetzt > 0 and Time.get_ticks_usec()-beginn >= budget_us:
			await eltern.get_tree().process_frame
			if not is_instance_valid(eltern) or not eltern.is_inside_tree() or eltern.is_queued_for_deletion():
				return eingesetzt
			beginn = Time.get_ticks_usec()
		var indizes: PackedInt32Array = felder[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = not daten.is_empty()
		mm.mesh = netz
		mm.instance_count = indizes.size()
		for j in indizes.size():
			var i := indizes[j]
			mm.set_instance_transform(j,lagen[i])
			if mm.use_custom_data:
				mm.set_instance_custom_data(j,daten[i])
		var inst := MultiMeshInstance3D.new()
		if geteilt:
			inst.name = "%s_%d_%d" % [name,k.x,k.y]
		elif not name.is_empty():
			inst.name = name
		inst.multimesh = mm
		inst.visibility_range_end = sicht+zelle*0.25 if geteilt else sicht
		if not schatten:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eltern.add_child(inst)
		eingesetzt += indizes.size()
	return eingesetzt


## Hängt das Netz ein, bei Bedarf auf quadratische Felder verteilt. Mit fester Zellengröße
## bleiben die Grenzen unverändert, damit nahe und ferne Stufe im selben Feld wechseln.
static func haenge(eltern: Node3D, inst: MultiMeshInstance3D, fest := 0.0, lagen: Array = []) -> void:
	var mm := inst.multimesh
	var sicht := inst.visibility_range_end
	var zelle := fest if fest > 0.0 else _zelle(sicht)
	if sicht <= 0.0 or mm.instance_count < 2 or mm.transform_format != MultiMesh.TRANSFORM_3D:
		eltern.add_child(inst)
		return
	var aus_vorlage := lagen.size() == mm.instance_count
	var felder := _felder(zelle,lagen,mm)
	if felder.size() < 2:
		eltern.add_child(inst)
		return
	for k: Vector2i in felder:
		var feld := MultiMesh.new()
		feld.transform_format = MultiMesh.TRANSFORM_3D
		feld.use_colors = mm.use_colors
		feld.use_custom_data = mm.use_custom_data
		feld.mesh = mm.mesh
		feld.instance_count = felder[k].size()
		for j in feld.instance_count:
			var i: int = felder[k][j]
			feld.set_instance_transform(j,lagen[i] if aus_vorlage else mm.get_instance_transform(i))
			if mm.use_colors:
				feld.set_instance_color(j,mm.get_instance_color(i))
			if mm.use_custom_data:
				feld.set_instance_custom_data(j,mm.get_instance_custom_data(i))
		var kopie: MultiMeshInstance3D = inst.duplicate()
		kopie.name = "%s_%d_%d" % [inst.name,k.x,k.y]
		kopie.multimesh = feld
		# Die Ecken eines Feldes liegen weiter weg als seine Mitte.
		if fest == 0.0:
			kopie.visibility_range_end = sicht+zelle*0.25
		eltern.add_child(kopie)
	inst.free()


## Fertig geladene Gruppen, zum Beispiel vorgebackene Straßenfronten, nachträglich aufteilen.
static func teile_kinder(gruppe: Node3D) -> void:
	for kind in gruppe.get_children():
		if not kind is MultiMeshInstance3D or kind.multimesh == null or kind.visibility_range_end <= 0.0:
			continue
		var masse: Vector3 = kind.get_aabb().size
		if Vector2(masse.x,masse.z).length()*0.5 > kind.visibility_range_end*0.6:
			gruppe.remove_child(kind)
			kind.owner = null
			haenge(gruppe,kind)
