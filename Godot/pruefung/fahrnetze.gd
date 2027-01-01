extends RefCounted
## Eine geteilte Ecke spart Arbeit beim Zeichnen. An scharfen Kanten
## und Farbnähten müssen die unterschiedlichen Eckwerte erhalten bleiben.

static func pruefe() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punkte := PackedVector3Array([
		Vector3.ZERO,Vector3.RIGHT,Vector3.UP,
		Vector3.RIGHT,Vector3.RIGHT+Vector3.UP,Vector3.UP,
		Vector3.ZERO,Vector3.UP,Vector3.BACK,
		Vector3.ZERO,Vector3.RIGHT,Vector3.UP])
	for i in punkte.size():
		st.set_smooth_group(1 if i >= 6 and i < 9 else 0)
		st.set_color(Color.RED if i >= 9 else Color.WHITE)
		st.add_vertex(punkte[i])
	var netz := ArrayMesh.new()
	Wagenmesh._anfuegen(netz,st,null)
	var a := netz.surface_get_arrays(0)
	var ind: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var gleich := ind.size() == punkte.size()
	for i in ind.size():
		gleich = gleich and a[Mesh.ARRAY_VERTEX][ind[i]] == punkte[i]
		gleich = gleich and a[Mesh.ARRAY_COLOR][ind[i]] == (Color.RED if i >= 9 else Color.WHITE)
	var kante := gleich and ind[0] != ind[6] and absf(a[Mesh.ARRAY_NORMAL][ind[0]].dot(a[Mesh.ARRAY_NORMAL][ind[6]])) < 0.001
	var ecken := 0
	var bezuege := 0
	var gueltig := true
	for modell in Wagenmesh.MODELLE:
		var rad := Wagenmesh.rad_netz(modell)
		var zahl := rad.surface_get_array_len(0)
		var anzahl := rad.surface_get_array_index_len(0)
		gueltig = gueltig and anzahl > zahl and zahl > 0 and anzahl % 3 == 0
		if anzahl > 0:
			for punkt: int in rad.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
				gueltig = gueltig and punkt >= 0 and punkt < zahl
		ecken += zahl
		bezuege += anzahl
	print("FAHRNETZE Radmodelle=",Wagenmesh.MODELLE.size()," Ecken=",ecken," Bezüge=",bezuege)
	var geteilt := _sichtfelder(true)
	if DisplayServer.get_name() != "headless":
		geteilt = geteilt and _sichtfelder(false)
	return {"sichtfelder":geteilt,"reihenfolge_und_farbe":gleich,"kante":kante,"geteilt":gleich and ind[1] == ind[3] and ind[2] == ind[5],
		"raeder":gueltig}


static func _sichtfelder(mit_plan: bool) -> bool:
	var eltern := Node3D.new()
	var inst := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = 3
	var lagen := []
	for i in 3:
		var basis := Basis(Vector3.UP,i*0.42).scaled_local(Vector3(2.1,1.3,1))
		lagen.append(Transform3D(basis,Vector3(-3+i*2,i,0)))
		mm.set_instance_transform(i,lagen[i])
		mm.set_instance_color(i,Color(1,i*0.5,0.5))
		mm.set_instance_custom_data(i,Color(i,2,3,4))
	inst.multimesh = mm
	inst.visibility_range_end = 210.0
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preload("res://scripts/sichtfeld.gd").haenge(eltern,inst,40.0,lagen if mit_plan else [])
	var ok := eltern.get_child_count() == 2
	var zahl := 0
	for teil: MultiMeshInstance3D in eltern.get_children():
		ok = ok and teil.visibility_range_end == 210.0 and teil.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var feld := teil.multimesh
		ok = ok and feld.instance_count == (2 if zahl==0 else 1)
		for i in feld.instance_count:
			ok = ok and feld.get_instance_transform(i) == mm.get_instance_transform(zahl)
			ok = ok and feld.get_instance_color(i) == mm.get_instance_color(zahl)
			ok = ok and feld.get_instance_custom_data(i) == mm.get_instance_custom_data(zahl)
			zahl += 1
	eltern.free()
	return ok and zahl == 3


static func nachladen(eltern: Node) -> Dictionary:
	var lade := preload("res://scripts/strassendetail.gd").new()
	eltern.add_child(lade)
	lade.scheibe_us = 0 # Jede der drei Gruppen braucht ein eigenes Bild.
	var sektor := Node3D.new()
	sektor.position = Vector3(0,-1000,0)
	lade.add_child(sektor)
	var lagen := {"Kiste":[]}
	for i in 3:
		lagen.Kiste.append([Transform3D(Basis.IDENTITY,Vector3(i*120,0,0)),Color.WHITE])
	var bilder := {}
	sektor.child_entered_tree.connect(func(kind: Node):
		if kind is MultiMeshInstance3D:
			bilder[Engine.get_process_frames()] = true)
	await lade._uebernimm(sektor,lagen,Time.get_ticks_usec())
	var verteilt := bilder.size() == 3
	var voll := sektor.get_child_count() == 4 and sektor.get_node("Strassendetailkoerper").get_child_count() == 3
	var abbruch := Node3D.new()
	abbruch.position = Vector3(0,-2000,0)
	lade.add_child(abbruch)
	abbruch.child_entered_tree.connect(func(kind: Node):
		if kind is MultiMeshInstance3D:
			abbruch.queue_free())
	await lade._uebernimm(abbruch,{"Karton":lagen.Kiste},Time.get_ticks_usec())
	var beendet := int(lade.gestellt.get("Karton",0)) == 1 and not is_instance_valid(abbruch)
	var fassade := Fassadendetail.new()
	fassade._teile["portal_gruen"] = BoxMesh.new()
	var eingang := Vector3(-8.1,3,7.9)
	fassade._gruppe(sektor,"portal_gruen",[Transform3D(Basis.IDENTITY,eingang)])
	var raster: Dictionary = sektor.get_meta(&"zugangsraster",{})
	var tuer: bool = raster.get(Vector2i(-2,0)) == PackedVector3Array([eingang]) and lade._vor_tuer(raster,Vector3(-7.9,3,8.1))
	# Nur mit Rendering liefert MultiMesh die tatsächlich gezeichnete Position.
	# Das Raster und seine Abstände werden in beiden Betriebsarten geprüft.
	if DisplayServer.get_name() != "headless":
		tuer = tuer and lade._tueren(sektor) == PackedVector3Array([eingang])
	var frei := not lade._vor_tuer(raster,eingang+Vector3.UP*3.5) and not lade._vor_tuer(raster,eingang+Vector3.RIGHT*2.1)
	fassade.free()
	var saum := preload("res://scripts/strassensaum.gd").new()
	var punkte := {"saum":[{"ort":Vector3(-50,0,10),"boden":2.5},{"ort":Vector3(10,0,90),"boden":3.0}]}
	var vergleich := []
	for budget: int in [1000000,0]:
		var rand := Node3D.new()
		rand.name = "Proberand"
		lade.add_child(rand)
		rand.visible = false
		await saum.stelle(rand,punkte,["saum"],budget)
		var stellen: Array[Transform3D] = []
		for gruppe: MultiMeshInstance3D in rand.get_children():
			for i in gruppe.multimesh.instance_count:
				stellen.append(gruppe.multimesh.get_instance_transform(i))
		vergleich.append(stellen)
		rand.free()
	lade.free()
	return {"bildbudget":verteilt,"sichtbar_und_fest":voll,"sektor_entladen":beendet,
		"tuer_ueber_feldgrenze":tuer,"abstand":frei,"saum":vergleich[0].size()==6 and vergleich[0]==vergleich[1]}
