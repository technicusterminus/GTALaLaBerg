extends SceneTree
## Lädt die wirklichen Sektoren, prüft den Straßenboden bis zum Bayertor
## und die lichte Weite der Durchfahrt einschließlich beider Pfeiler.

func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var stadt := Stadt.new()
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.position=Vector3(-1456,24,1)
	stadt.fokus=kamera
	root.add_child(stadt)
	var daten: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://strecke/stadtstrecke.json"))
	var zuletzt := ""
	var ok := _ausstattung(stadt) and _materialien(stadt)
	# Sonst baut die Fahrt die Stadt unbemerkt aus Rohdaten neu auf.
	var pakete := not stadt._bodenbestand.is_empty() and not stadt._frontbestand.is_empty()
	print("STADTPAKETE Boden=",stadt._bodenbestand.size()," Straßenverzeichnis=",stadt._frontbestand.size())
	if not pakete:
		printerr("Stadtpakete fehlen oder sind veraltet. Tools/backe_bodenpakete.gd und Tools/backe_strassenfronten.gd prüfen.")
	ok = ok and pakete
	var bodenhoehe := 22.0
	var gesamt := 0
	var hindernisse := 0
	var letzter_punkt := Vector3.INF
	var raum := kamera.get_world_3d().direct_space_state
	for etappe: Dictionary in daten.etappen:
		var fehlen := 0
		var proben := 0
		var linie: Array=etappe.linie
		for j in range(1,linie.size()):
			var a := Vector2(linie[j-1][0],linie[j-1][1])
			var b := Vector2(linie[j][0],linie[j][1])
			var schritte := maxi(1,ceili(a.distance_to(b)/3.0))
			for n in schritte:
				var pos := a.lerp(b,float(n)/schritte)
				kamera.position=Vector3(pos.x,bodenhoehe+2,pos.y)
				var eintrag := stadt.eintrag_fuer(kamera.position)
				var id := String(eintrag.get("id",""))
				if id!=zuletzt:
					var frist := Time.get_ticks_msec()+45000
					while not stadt.ist_geladen(id) and Time.get_ticks_msec()<frist:
						await process_frame
					await physics_frame
					await physics_frame
					zuletzt=id
				var q := PhysicsRayQueryParameters3D.create(kamera.position+Vector3.UP*1.0,Vector3(pos.x,-16,pos.y),1)
				var treffer := raum.intersect_ray(q)
				if treffer.is_empty():
					fehlen+=1
				else:
					bodenhoehe=treffer.position.y
					var punkt := Vector3(pos.x,bodenhoehe+1.15,pos.y)
					if letzter_punkt.is_finite() and letzter_punkt.distance_to(punkt)>0.02:
						var quer := PhysicsRayQueryParameters3D.create(letzter_punkt,punkt,1)
						var wand := raum.intersect_ray(quer)
						if not wand.is_empty():
							print("FAHRBAHN Hindernis auf ",etappe.name," bei ",wand.position)
							hindernisse+=1
					letzter_punkt=punkt
				proben+=1
		print("STRECKE ",etappe.name," Bodenproben=",proben," Luecken=",fehlen)
		ok = ok and fehlen==0
		gesamt+=proben
	# Die niedrigen Kübel liegen unter dem üblichen Fahrbahnstrahl.
	# Sitznischen auf Höhe der Räder prüfen, ebenso die freie Gasse dazwischen.
	var moebel := 0
	for ort: Vector3 in [Vector3(334,55.17,111),Vector3(347,55.34,108),Vector3(358,55.39,120)]:
		for dx: float in [-1.66,0.0,1.66]:
			if dx==0.0 and ort.z>115:
				continue
			var punkt := ort + Vector3(dx,0,-0.095*dx)
			var probe := PhysicsRayQueryParameters3D.create(punkt+Vector3.UP, punkt+Vector3.UP*0.42,1)
			var hit := raum.intersect_ray(probe)
			if not hit.is_empty() and absf(hit.position.y-punkt.y-0.65)<0.08:
				moebel+=1
	for quer: float in [-2.5,0.0,2.5]:
		var a := Vector3(321,55.44,116.48+quer)
		var b := Vector3(365,55.94,112.3+quer)
		if not raum.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1)).is_empty():
			hindernisse+=1
	print("TORPLATZ Möbel mit Kollision=",moebel)
	ok = ok and moebel==8
	var tor := preload("res://scripts/bayertor.gd")
	var ostblick := PhysicsRayQueryParameters3D.create(Vector3(432,59.08,102),Vector3(382,78.3,107.4),1)
	if not raum.intersect_ray(ostblick).is_empty():
		print("TOR Über dem Vorwerk steht eine Fremdfläche zwischen Kamera und Hauptturm")
		ok=false
	for seite: float in [-1.35,0.0,1.35]:
		for h: float in [0.7,1.85]:
			var a := tor._ort(-7.5,seite,h)
			var b := tor._ort(24.0,seite,h)
			for richtung in [[a,b],[b,a]]:
				var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(richtung[0],richtung[1],1))
				if not hit.is_empty():
					print("TOR blockiert Quer=",seite," Höhe=",h," bei ",hit.position)
					ok=false
	for pfeiler: float in [-3.0,3.0]:
		var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(tor._ort(-6,pfeiler,1.7),tor._ort(-3,pfeiler,1.7),1))
		if hit.is_empty():
			print("TOR Pfeiler fehlt ",pfeiler)
			ok=false
	ok = ok and hindernisse==0
	print("STADTSTRECKE Bodenproben=",gesamt," Fahrbahnhindernisse=",hindernisse," ok=",ok)
	stadt.fokus=null
	while not stadt._in_arbeit.is_empty():
		await process_frame
	stadt.queue_free()
	kamera.queue_free()
	await process_frame
	quit(0 if ok else 1)


# Ein weiter Sektor wird erst vor der Sichtgrenze eingerichtet, auch wenn
# der ursprüngliche Sektor zwischenzeitlich entladen und neu geladen wurde.
func _ausstattung(stadt: Stadt) -> bool:
	var fern := Node3D.new()
	fern.set_meta(&"index",Vector2i.ZERO)
	var zaehler := [0]
	var auftrag := func(): zaehler[0] += 1
	stadt.vormerken(fern,350.0,auftrag)
	var ok: bool = zaehler[0]==0
	fern.free()
	stadt._ausstattung_nachziehen(Vector2.ZERO)
	ok = ok and zaehler[0]==0
	var neu := Node3D.new()
	neu.set_meta(&"index",Vector2i.ZERO)
	stadt.vormerken(neu,350.0,auftrag)
	stadt._ausstattung_nachziehen(Vector2(-500,20))
	ok = ok and zaehler[0]==0
	stadt._ausstattung_nachziehen(Vector2(-440,20))
	stadt._ausstattung_nachziehen(Vector2.ZERO)
	ok = ok and zaehler[0]==1
	# Zwei Detailstufen belegen nur einen Standort, auch westlich von x=0.
	var lage := Transform3D(Basis.IDENTITY,Vector3(-0.2,0,2))
	preload("res://scripts/baumstaffel.gd").stelle(neu,"Strauch",BoxMesh.new(),[lage],125.0)
	var raster: Dictionary = neu.get_meta(&"baumstandorte",{})
	ok = ok and neu.get_child_count()==2 and raster.get(Vector2i(-1,0),[]).size()==1
	neu.free()
	print("AUSSTATTUNG Aufträge=",zaehler[0]," Baumzellen=",raster.size()," ok=",ok)
	return ok


func _materialien(stadt: Stadt) -> bool:
	var tor := stadt._gebaeudestoff(Vector2i.ZERO)
	var normal := stadt._gebaeudestoff(Vector2i(-3,0))
	var ok := tor != normal and tor == stadt._gebaeudestoff(Vector2i(0,-1))
	for parameter in ["gebaeudeblock","hat_wohndach","wohndachkarte","streckenmaske","detail_putz","reliefkarte"]:
		if tor.get_shader_parameter(parameter) != normal.get_shader_parameter(parameter):
			printerr("Abweichendes Hausmaterial ",parameter)
			ok = false
	var markierung := stadt._material_rand("Markierung",[1.0,1.0,1.0],false)
	ok = ok and markierung.shader != Stadt.SHADER_RAND and markierung.get_shader_parameter("bad_altweg")==true
	print("STADTMATERIAL Torbögen, Putz und Inselbad ok=",ok)
	return ok
