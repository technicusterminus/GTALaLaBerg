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
		"raeder":gueltig,"hofauswahl":_hofauswahl()}


## Das bisherige vollständige Raster liefert die Referenz samt Reihenfolge.
static func _hofauswahl() -> bool:
	var neu := Siedlungshof._hofpunkte()
	var i := 0
	var gesamt := 0
	var gebiet := Siedlungshof.GEBIET
	for x in range(int(gebiet.position.x), int(gebiet.end.x), 7):
		for z in range(int(gebiet.position.y), int(gebiet.end.y), 7):
			gesamt += 1
			var p := Vector2(x + (Siedlungshof._h(x,z)-0.5)*7.0*0.8, z + (Siedlungshof._h(z,x)-0.5)*7.0*0.8)
			if Siedlungshof._h(p.x*0.71,p.y*1.37) < 0.30:
				if i >= neu.size() or neu[i] != p:
					return false
				i += 1
	print("HOFRASTER geprüft=",gesamt," belegt=",i)
	return i == neu.size() and i > 0 and i < gesamt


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
	var plan := await _direktaufbau(lade)
	plan.merge(await _zubehoer(lade))
	plan.merge(await _gassen(lade))
	lade.free()
	plan.merge(await preload("res://pruefung/autoglas.gd").pruefe(eltern))
	plan.merge(await preload("res://pruefung/wandkontakt.gd").pruefe(eltern))
	plan.merge(await preload("res://pruefung/einsatzhof.gd").pruefe(eltern))
	plan.merge(await preload("res://pruefung/duese.gd").pruefe(eltern))
	plan.merge(preload("res://pruefung/sperrgebiet.gd").pruefe(eltern))
	plan.merge(await preload("res://pruefung/badewasser.gd").pruefe(eltern))
	plan.merge(await preload("res://pruefung/passantenwechsel.gd").pruefe(eltern))
	plan.merge(preload("res://pruefung/fernpanorama.gd").pruefe(eltern))
	plan.merge(preload("res://pruefung/baumabstand.gd").pruefe(eltern))
	plan.merge(preload("res://pruefung/tordurchfahrt.gd").pruefe())
	plan.merge(await preload("res://pruefung/passantensturz.gd").pruefe(eltern))
	plan.merge(await preload("res://pruefung/zweiradtreffer.gd").pruefe(eltern))
	plan.merge(await preload("res://pruefung/motorraeder.gd").pruefe(eltern))
	plan.merge({"bildbudget":verteilt,"sichtbar_und_fest":voll,"sektor_entladen":beendet,
		"tuer_ueber_feldgrenze":tuer,"abstand":frei,"saum":vergleich[0].size()==6 and vergleich[0]==vergleich[1]})
	return plan


static func _direktaufbau(eltern: Node) -> Dictionary:
	const Feld := preload("res://scripts/sichtfeld.gd")
	var sektor := Node3D.new()
	sektor.visible = false
	eltern.add_child(sektor)
	var bilder := {}
	sektor.child_entered_tree.connect(func(_kind: Node):
		bilder[Engine.get_process_frames()] = true)
	var netz := BoxMesh.new()
	var lagen: Array[Transform3D] = []
	var farben := PackedColorArray()
	# Zwei Einträge im selben Feld mit einem anderen dazwischen.
	for x: float in [-0.5, 65.0, -5.0, 130.0]:
		lagen.append(Transform3D(Basis(Vector3.UP,x),Vector3(x,1,0)))
		farben.append(Color(0.25,0.5,0.75,0.125*lagen.size()))
	var anzahl := await Feld.aus_plan(sektor,"Test",netz,100.0,lagen,false,farben,0)
	var voll := anzahl == 4 and sektor.get_child_count() == 3 and bilder.size() == 3
	var geprueft := 0
	for kind: MultiMeshInstance3D in sektor.get_children():
		var mm := kind.multimesh
		voll = voll and mm.mesh == netz and mm.use_custom_data and not mm.use_colors and kind.visibility_range_end == 115.0 and kind.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mm.instance_count:
			var j: int = [0,2,1,3][geprueft]
			if DisplayServer.get_name() != "headless":
				voll = voll and mm.get_instance_transform(i).is_equal_approx(lagen[j]) and mm.get_instance_custom_data(i).is_equal_approx(farben[j])
			geprueft += 1
	var einzel := await Feld.aus_plan(sektor,"Einzeln",netz,100.0,[lagen[0],lagen[2]],true)
	var teil := sektor.get_node_or_null("Einzeln") as MultiMeshInstance3D
	var org := einzel == 2 and teil != null and teil.visibility_range_end == 100.0 and teil.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not teil.multimesh.use_custom_data
	sektor.free()
	var abbruch := Node3D.new()
	eltern.add_child(abbruch)
	abbruch.child_entered_tree.connect(func(_kind: Node): abbruch.queue_free())
	var rest := await Feld.aus_plan(abbruch,"Test",netz,100.0,lagen,false,farben,0)
	return {"direkt_felder":voll and geprueft == 4,"direkt_einzelfeld":org,
		"direkt_entladen":rest == 2 and not is_instance_valid(abbruch)}


static func _zubehoer(eltern: Node) -> Dictionary:
	const Kamm := preload("res://scripts/haarkamm.gd")
	var frist := Time.get_ticks_msec() + 10000
	while Figur._vorbereitet < 3 and Time.get_ticks_msec() < frist:
		Figur.zubehoer_vorladen()
		await eltern.get_tree().process_frame
	var voll := Figur._vorbereitet == 3 and Kamm._netze.size() >= 6 and Kamm._radien.size() >= 2
	var vorher := Kamm._netze.size()
	var konturen := Kamm._radien.size()
	for typ in ["Punk","Punkerin"]:
		var vorlage := Figur._menschen_szenen.get(typ) as PackedScene
		if vorlage == null:
			voll = false
		else:
			Kamm.vorbereiten(vorlage,typ)
	var sitz := Figur._rollstuhl_laden()
	return {"frisuren_bereit":voll, "frisuren_geteilt":vorher == Kamm._netze.size() and konturen == Kamm._radien.size(),
		"rollstuhl_vorlage":sitz != null and sitz == Figur._rollstuhl_laden()}


## Gleiche Höhe unter allen Wegpunkten. Die Prüfung soll auch beim Start
## am Klinikum ohne geladene Altstadtkollision jede Besucherroute abdecken.
class Testplatz extends Platz:
	func boden(_ort: Vector2) -> float:
		return 8.0


static func _gassen(eltern: Node) -> Dictionary:
	var leben := HauptplatzLeben.new()
	leben.platz = Testplatz.new()
	leben._berg_bereit = true
	leben.process_mode = Node.PROCESS_MODE_DISABLED
	leben.visible = false
	leben.position.y = -3000.0
	eltern.add_child(leben)
	leben._besucher_vorbereiten(Vector3(-1500,25,-75))
	var getrennt := leben._naechster_weg == 0
	var auge := Vector3(-112,10,12)
	for i in HauptplatzLeben.WEGE.size():
		leben._besucher_vorbereiten(auge)
		leben._besucher_vorbereiten(auge)
		getrennt = getrennt and leben._naechster_weg == i+1 and not leben._gestellt
		await eltern.get_tree().process_frame
	leben._besucher_vorbereiten(auge)
	var voll := leben._gestellt and leben.get_child_count() == HauptplatzLeben.WEGE.size()+4
	for i in [12,15,17]:
		var paar := leben.get_node_or_null("Begleitung%02d" % i) as Passant
		voll = voll and paar != null and paar.begleitung != null and paar.begleitung == leben.get_node_or_null("HauptplatzPassant%02d" % i)
	leben.platz.free()
	leben.free()
	return {"gassen_ein_weg_je_bild":getrennt,"gassen_alle_mit_begleitung":voll}
