extends RefCounted
## Godot misst die Sichtweite bis zur Mitte des Netzes. Reicht ein MultiMesh über einen ganzen
## 500-m-Sektor, liegt sie am Sektorrand bis zu 354 m entfernt: Türen und Gesimse mit 260 m
## Sicht fehlten dort unmittelbar vor der Spielfigur. Hier entstehen Felder passend zur Sicht.


## Hängt das Netz ein, bei Bedarf auf quadratische Felder verteilt. Mit fester Zellengröße
## bleiben die Grenzen unverändert, damit nahe und ferne Stufe im selben Feld wechseln.
static func haenge(eltern: Node3D, inst: MultiMeshInstance3D, fest := 0.0, lagen: Array = []) -> void:
	var mm := inst.multimesh
	var sicht := inst.visibility_range_end
	var zelle := fest if fest > 0.0 else clampf(sicht*0.6,40.0,250.0)
	if sicht <= 0.0 or mm.instance_count < 2 or mm.transform_format != MultiMesh.TRANSFORM_3D:
		eltern.add_child(inst)
		return
	# Bei den gerade gesetzten Instanzen sind Transformation und Farben lokal
	# verfügbar. Den gesamten Grafikpuffer dafür nicht wieder zurücklesen.
	# Die Fassaden liefern die ursprünglichen Lagen direkt mit. Damit bleibt
	# die räumliche Aufteilung auch ohne Grafiktreiber reproduzierbar.
	var aus_plan := lagen.size() == mm.instance_count
	var felder := {}
	for i in mm.instance_count:
		var ort: Vector3 = lagen[i].origin if aus_plan else mm.get_instance_transform(i).origin
		var k := Vector2i(floori(ort.x/zelle),floori(ort.z/zelle))
		if not felder.has(k):
			felder[k] = PackedInt32Array()
		felder[k].append(i)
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
			feld.set_instance_transform(j,lagen[i] if aus_plan else mm.get_instance_transform(i))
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
