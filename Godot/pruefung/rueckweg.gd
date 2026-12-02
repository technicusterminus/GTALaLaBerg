extends SceneTree

func _initialize() -> void:
	_pruefe.call_deferred()

func _pruefe() -> void:
	var kamera := Camera3D.new()
	root.add_child(kamera)
	var stadt := Stadt.new()
	stadt.fokus=kamera
	root.add_child(stadt)
	var zug := stadt.get_node("Regionalbahn")
	var daten: Dictionary=preload("res://strecke/rueckweg.json").data
	var letzte_id := ""
	var proben := 0
	var fehler := 0
	var eng := 0
	var vorher := Vector3.ZERO
	var kugel := SphereShape3D.new()
	kugel.radius=0.22
	var ausschliessen: Array[RID]=[]
	for wagen: AnimatableBody3D in zug.wagen:
		ausschliessen.append(wagen.get_rid())
	for i in daten.weg.size():
		var k: Array=daten.weg[i]
		var punkt := Vector3(k[0],k[1],k[2])
		var anzahl := 1 if i==0 else maxi(1,ceili(punkt.distance_to(vorher)/1.2))
		for j in range(1,anzahl+1):
			var p := punkt if i==0 else vorher.lerp(punkt,j/float(anzahl))
			kamera.position=p+Vector3.UP*1.65
			var id := String(stadt.eintrag_fuer(p).get("id",""))
			if id!=letzte_id:
				var frist := Time.get_ticks_msec()+28000
				while not stadt.ist_geladen(id) and Time.get_ticks_msec()<frist:
					await process_frame
				await physics_frame
				await physics_frame
				letzte_id=id
				for gast in get_nodes_in_group("passanten"):
					if not ausschliessen.has(gast.get_rid()):
						ausschliessen.append(gast.get_rid())
			# Am Sektorrand können die benachbarten Bodendreiecke dem nächsten Chunk gehören.
			if absf(p.x/500.0-roundf(p.x/500.0))<0.006:
				var angrenzend := String(stadt.eintrag_fuer(p+Vector3.RIGHT*(-4.0 if p.x>roundf(p.x/500.0)*500 else 4.0)).get("id",""))
				var frist := Time.get_ticks_msec()+12000
				while not stadt.ist_geladen(angrenzend) and Time.get_ticks_msec()<frist:
					await process_frame
				await physics_frame
			var raum := kamera.get_world_3d().direct_space_state
			var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.69,p-Vector3.UP*0.69,1,ausschliessen)
			var boden := raum.intersect_ray(ray)
			if boden.is_empty() or absf(boden.position.y-p.y)>0.42:
				fehler+=1
				print("BODEN ",i," ",p," Treffer ",boden.get("position"))
			else:
				var kontakt := PhysicsShapeQueryParameters3D.new()
				kontakt.shape=kugel
				kontakt.transform.origin=boden.position+Vector3.UP*0.95
				kontakt.exclude=ausschliessen
				kontakt.collision_mask=1
				var hit := raum.intersect_shape(kontakt,1)
				if not hit.is_empty():
					eng+=1
					print("ENG ",i," ",p," ",hit[0].collider.get_path())
			proben+=1
		vorher=punkt
	var gleisproben := 0
	var gleisfehler := 0
	for knoten: Array in daten.gleis:
		var p := Vector3(knoten[0],knoten[1],knoten[2])
		if p.z>=-320 or p.z<=-985:
			continue
		kamera.position=p+Vector3.UP*3.0
		var id := String(stadt.eintrag_fuer(p).get("id",""))
		var frist := Time.get_ticks_msec()+20000
		while not stadt.ist_geladen(id) and Time.get_ticks_msec()<frist:
			await process_frame
		if id!=letzte_id:
			await physics_frame
			await physics_frame
			letzte_id=id
		var raum := kamera.get_world_3d().direct_space_state
		var boden := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.25,p-Vector3.UP*0.30,1,ausschliessen))
		var frei := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.27,p+Vector3.UP*3.69,1,ausschliessen))
		if boden.is_empty() or absf(boden.position.y-p.y)>0.12 or not frei.is_empty():
			print("GLEIS ",p," Boden ",boden.get("position")," Durchfahrt ",frei.get("position"))
			gleisfehler+=1
		gleisproben+=1
	# Ein kompletter Umlauf einschließlich zweier Aufenthalte am Schulhalt.
	var haltefolge: Array[int]=[]
	var letzte_station := -1
	var abstand_ok := true
	var ruhe_ok := true
	var bruecke_ok := false
	var s_bruecke: float=zug.gleis.get_closest_offset(Vector3(-556,10.5,-473))
	for j in 8500:
		var vorher_s: float=zug.strecke
		var wartet: bool=zug.wartezeit>0
		zug._fahrt(0.05)
		zug._setze_wagen()
		if wartet and absf(zug.strecke-vorher_s)>0.001:
			ruhe_ok=false
		var l: float=zug.wagen[0].position.distance_to(zug.wagen[1].position)
		abstand_ok=abstand_ok and l>18.0 and l<19.5
		if absf(zug.strecke-s_bruecke)<0.55:
			bruecke_ok=zug.wagen[0].position.y+3.54<14.8 and zug.wagen[1].position.y+3.54<14.8
		if zug.letztes_ziel!=letzte_station:
			letzte_station=zug.letztes_ziel
			haltefolge.append(letzte_station)
		if haltefolge.size()>=5:
			break
	var fahrplan_ok := haltefolge==[1,0,1,2,1] and abstand_ok and ruhe_ok and bruecke_ok
	var ok := fehler==0 and eng==0 and fahrplan_ok and gleisfehler==0
	print("RUECKWEG Bodenproben=",proben," Abweichungen=",fehler," Hindernisse=",eng," Gleisproben=",gleisproben," Gleisfehler=",gleisfehler," Zughalte=",haltefolge," Wagenabstand=",abstand_ok," Standzeit=",ruhe_ok," Durchfahrt=",bruecke_ok," ok=",ok)
	stadt.fokus=null
	while not stadt._in_arbeit.is_empty():
		await process_frame
	stadt.queue_free()
	kamera.queue_free()
	await process_frame
	quit(0 if ok else 1)
