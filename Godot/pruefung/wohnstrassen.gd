extends SceneTree
## Straßenfronten und das Verhalten der Passanten auf der gestreamten Brücke.

func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var daten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/stadtstrecke.json"))
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.make_current()
	var stadt := Stadt.new()
	stadt.fokus=kamera
	Verkehrsauto.fokus=kamera
	kamera.position=Vector3(-804.2,27.1,775.5)
	root.add_child(stadt)
	var ok := await _geladen(stadt,kamera)
	var raum := kamera.get_world_3d().direct_space_state
	var beete := 0
	var bodenfehler := 0
	for front: Array in daten.fronten:
		var ort := Vector3(front[0],front[1],front[2])
		var k := Vector3(front[3],0,front[4]).normalized()
		var beidseits: Array = daten.gaerten.get(str(int(front[7])),[])
		if beidseits.is_empty():
			continue
		kamera.position = ort+Vector3.UP*2
		if not await _geladen(stadt,kamera):
			ok=false
			break
		for beet: Array in beidseits:
			beete+=1
			var p := ort+k*float(beet[2])+Vector3.UP.cross(k)*float(beet[0])+Vector3.UP*float(beet[1])
			var strahl := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.65,p-Vector3.UP*0.65,1)
			var boden := raum.intersect_ray(strahl)
			if boden.is_empty() or absf(boden.position.y-p.y)>0.25:
				bodenfehler+=1
	print("WOHNGARTEN Häuser=",daten.gaerten.size()," Beete=",beete," Bodenfehler=",bodenfehler)
	ok = ok and beete>0 and bodenfehler==0
	kamera.position=Vector3(-180,8.3,246)
	ok = await _geladen(stadt,kamera) and ok
	var personen := get_nodes_in_group("brueckengaeste")
	var bruecke := stadt.wurzel_von("S_N1_P0").get_node("Karolinenbruecke") as Node3D
	var profil: Dictionary = stadt.eintrag_fuer(kamera.position).karolinenbruecke
	var ueberstand := 0
	var ohne_gaeste: Array[RID] = []
	for gast: Passant in personen:
		ohne_gaeste.append(gast.get_rid())
	for j in range(2,profil.hoehen.size()-2,2):
		for q: float in [-5.5,0.0,5.5]:
			var deck := bruecke.to_global(Vector3(float(profil.laenge)*j/(profil.hoehen.size()-1),profil.hoehen[j],q))
			var abfrage := PhysicsRayQueryParameters3D.create(deck+Vector3.UP*1.5,deck-Vector3.UP*0.2,1)
			abfrage.exclude=ohne_gaeste
			var hit := raum.intersect_ray(abfrage)
			if hit.is_empty() or absf(hit.position.y-deck.y-(0.1 if q!=0.0 else 0.0))>0.05:
				ueberstand+=1
	print("BRUECKENDECK Abweichungen=",ueberstand)
	ok = ok and ueberstand==0
	var start := {}
	for person: Passant in personen:
		start[person]=person.weg.ort
	var gelaufen := {}
	var wehrblick := false
	var dialog := false
	var verlassen := false
	var dialog_vorbei := false
	var sprecher: Passant
	var gespraechsort := Vector3.ZERO
	for schritt in 1560:
		await physics_frame
		if schritt%6!=0:
			continue
		for person: Passant in personen:
			var ort: Vector3 = person.get_parent().to_local(person.global_position)
			if absf(ort.z)<3.8 or absf(ort.z)>6.45:
				verlassen=true
			if person.weg.ort.distance_to(start[person])>2:
				gelaufen[person]=true
			wehrblick = wehrblick or person.platzphase==Passant.Platzphase.HALT
			if person.im_gespraech():
				dialog=true
				if sprecher==null:
					sprecher=person
					gespraechsort=person.weg.ort
			elif person==sprecher and person.weg.ort.distance_to(gespraechsort)>0.25:
				dialog_vorbei=true
	print("BRUECKE Menschen=",personen.size()," gelaufen=",gelaufen.size()," Dialog=",dialog," weitergelaufen=",dialog_vorbei," Aussicht=",wehrblick," Gehweg verlassen=",verlassen)
	ok = ok and personen.size()==7 and gelaufen.size()>=4 and dialog and dialog_vorbei and wehrblick and not verlassen
	print("WOHNSTRASSEN ok=",ok)
	stadt.fokus=null
	Verkehrsauto.fokus=null
	while not stadt._in_arbeit.is_empty():
		await process_frame
	stadt.queue_free()
	kamera.queue_free()
	await process_frame
	quit(0 if ok else 1)


func _geladen(stadt: Stadt,kamera: Camera3D) -> bool:
	var id := String(stadt.eintrag_fuer(kamera.global_position).get("id",""))
	var ende := Time.get_ticks_msec()+40000
	while not stadt.ist_geladen(id) and Time.get_ticks_msec()<ende:
		await process_frame
	await physics_frame
	await physics_frame
	return stadt.ist_geladen(id)
