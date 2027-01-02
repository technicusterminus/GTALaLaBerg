extends RefCounted
## Materialwahl für beide Aufbauwege. Besonders wichtig sind Blöcke, deren
## Mittelpunkt außerhalb des Tors liegt, deren Rand aber noch hineinragt.

static func _wand(x: float, z: float) -> ArrayMesh:
	var netz := ArrayMesh.new()
	var daten := []
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(x,0,z),Vector3(x+25,0,z),Vector3(x,20,z+2)])
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
	return netz


static func pruefe(stadt: Stadt) -> Dictionary:
	var tor := stadt._gebaeudestoff(Vector2i.ZERO)
	var hauser := stadt._gebaeudestoff(Vector2i(-4,-1))
	var ok := {}
	ok["schmalzturm"] = stadt._gebaeudestoff(Vector2i(0,-1),_wand(26,-19)) == tor
	ok["bayertor"] = stadt._gebaeudestoff(Vector2i.ZERO,_wand(352,111)) == tor
	ok["ohne_ausschnitt"] = tor != hauser and stadt._gebaeudestoff(Vector2i(0,-1),_wand(100,-19)) == hauser and stadt._gebaeudestoff(Vector2i.ZERO,_wand(10,100)) == hauser
	var gleich := true
	for parameter in ["gebaeudeblock","hat_wohndach","wohndachkarte","streckenmaske","detail_putz","reliefkarte"]:
		gleich = gleich and tor.get_shader_parameter(parameter) == hauser.get_shader_parameter(parameter)
	ok["belag"] = gleich
	# Die Startauswahl separat prüfen, ohne den Fokus der laufenden Stadt
	# oder die Auftragswarteschlange des Spiels zu verändern.
	var probe := Stadt.new()
	var startort := Node3D.new()
	stadt.add_child(startort)
	startort.global_position = Vector3(-1672.1,28.58,145.3)
	probe.fokus = startort
	probe._eintraege = stadt._eintraege
	probe._bodenbestand = stadt._bodenbestand
	var nord := Vector2i(-1,-3)
	probe.startaufbau = true
	ok["vorlauf"] = probe._kern_noetig(nord)
	probe.startaufbau = false
	ok["vorlauf"] = ok["vorlauf"] and not probe._kern_noetig(nord)
	startort.free()
	probe.free()
	for art in ["Sidewalk","Gehweg","Road","Ground"]:
		var farbe := [0.46,0.45,0.34]
		var normal := stadt._material(art,farbe,false,Vector2i(-3,-1))
		var hof := stadt._material(art,farbe,false,Vector2i(-4,-1))
		var rand: bool = art in ["Sidewalk","Gehweg"]
		ok[art] = normal.shader == Stadt.SHADER_RAND and hof.shader == (Stadt.SHADER_HOF if rand else Stadt.SHADER_RAND) and (normal != hof) == rand
	# Die Überholprüfung erweitert ihre Kopie. Sie darf den Zellindex nie ändern.
	ok["verkehrszelle"] = false
	for zelle: Vector2i in Verkehrsauto._umfeld:
		var mitte := (Vector2(zelle)+Vector2(0.5,0.5))*Verkehrsauto.ZELLGROESSE
		var ort := Vector3(mitte.x,0,mitte.y)
		var kopie := Verkehrsauto.umgebung(ort,5.0)
		ok["verkehrszelle"] = not kopie.is_empty() and kopie == Verkehrsauto._umfeld[zelle] and not is_same(kopie,Verkehrsauto._umfeld[zelle])
		break
	return ok
