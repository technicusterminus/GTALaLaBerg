extends SceneTree

func _initialize() -> void:
	_lauf.call_deferred()


func _lauf() -> void:
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.position=Vector3(-263,4,-125)
	var stadt := Stadt.new()
	stadt.fokus=kamera
	root.add_child(stadt)
	var frist := Time.get_ticks_msec()+40000
	while not stadt.ist_geladen("S_N1_N1") and Time.get_ticks_msec()<frist:
		await process_frame
	await physics_frame
	await physics_frame
	var bad := stadt.get_node_or_null("S_N1_N1/Inselbad")
	if bad==null:
		quit(1)
		return
	var daten: Dictionary=preload("res://strecke/inselbad.json").data
	var raum := kamera.get_world_3d().direct_space_state
	var fehler := 0
	var kanten := 0
	for art: String in daten.becken:
		var profil: Dictionary=daten.becken[art]
		if not bad.has_node(art+"Wasser"):
			fehler+=1
		for i in profil.ring.size():
			var p: Array=profil.ring[i]
			var q: Array=profil.ring[(i+1)%profil.ring.size()]
			# Mitten auf dem Randsegment messen. An exakt gemeinsamen Kanten
			# kann ein punktförmiger Strahl numerisch zwischen Dreiecken liegen.
			var a := Vector3(p[0]+p[2]*0.24,profil.pegel,p[1]+p[3]*0.24)
			var b := Vector3(q[0]+q[2]*0.24,profil.pegel,q[1]+q[3]*0.24)
			var rand := a.lerp(b,0.5)
			var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(rand+Vector3.UP*0.55,rand-Vector3.UP*0.25,1))
			if hit.is_empty() or absf(hit.position.y-rand.y)>0.10:
				print("RAND ",art," ",rand," ",hit.get("position"))
				fehler+=1
			kanten+=1
			var kontakt := PhysicsShapeQueryParameters3D.new()
			var kugel := SphereShape3D.new()
			kugel.radius=0.033
			kontakt.shape=kugel
			kontakt.transform.origin=a+Vector3.UP*0.018
			kontakt.collision_mask=1
			if raum.intersect_shape(kontakt,1).is_empty():
				print("RANDNAHT ",art," ",a)
				fehler+=1
	var gaeste := get_nodes_in_group("inselbad_gaeste")
	var ohne_gaeste: Array[RID]=[]
	var start := {}
	for person: Passant in gaeste:
		ohne_gaeste.append(person.get_rid())
		start[person]=person.global_position
	var wegpunkte := 0
	var anschlusspunkte := 0
	for band: Array in daten.anschluesse:
		for i in range(1,band.size()):
			var erwartet := Vector3.ZERO
			for knoten: Array in [band[i-1][0],band[i][0],band[i][1]]:
				erwartet+=Vector3(knoten[0],knoten[1],knoten[2])/3.0
			var abfrage := PhysicsRayQueryParameters3D.create(erwartet+Vector3.UP*0.4,erwartet-Vector3.UP*0.12,1,ohne_gaeste)
			var treffer := raum.intersect_ray(abfrage)
			if treffer.is_empty() or absf(treffer.position.y-erwartet.y)>0.06:
				fehler+=1
				print("ANSCHLUSS ",erwartet," ",treffer.get("position"))
			anschlusspunkte+=1
	for route: Array in daten.wege:
		for punkt: Array in route:
			var p := Vector3(punkt[0],punkt[1],punkt[2])
			var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.8,p-Vector3.UP*0.5,1,ohne_gaeste)
			var hit := raum.intersect_ray(ray)
			if hit.is_empty() or absf(p.y-hit.position.y)>0.20:
				print("WEG ",p," ",hit.get("position"))
				fehler+=1
			wegpunkte+=1
	for i in 125:
		await physics_frame
	var bewegen := 0
	for gast: Passant in gaeste:
		if gast.global_position.distance_to(start[gast])>0.45:
			bewegen+=1
	var ok: bool = fehler==0 and bewegen==gaeste.size() and gaeste.size()==daten.wege.size() and gaeste.size()==5
	var betrieb := bad.get_node("Badbetrieb")
	# Die Modelle an der Kasse werden beim Annähern nebenläufig geladen.
	var kassenfrist := Time.get_ticks_msec()+15000
	while betrieb.kundschaft.size()<4 and Time.get_ticks_msec()<kassenfrist:
		await process_frame
	if betrieb.kundschaft.size()!=4 or betrieb.schalter == null:
		printerr("INSELBAD Kasse unvollständig: ",betrieb.kundschaft.size()," Gäste")
		quit(1)
		return
	var anzahl: int=betrieb.schwimmer.size()
	var vorher: Vector3=betrieb.schwimmer[0].position
	var wartend: Vector3=betrieb.kundschaft[1].position
	var wasser_ok := true
	for schritt in 120:
		betrieb._process(0.5)
		for gast: Node3D in betrieb.schwimmer:
			var ecken := PackedVector2Array()
			for p: Array in daten.becken.Sport.ecken:
				ecken.append(Vector2(p[0],p[1]))
			wasser_ok=wasser_ok and Geometry2D.is_point_in_polygon(Vector2(gast.position.x,gast.position.z),ecken)
			wasser_ok=wasser_ok and absf(gast.position.y-(daten.becken.Sport.pegel-0.085))<0.01
	var bahnwechsel: float=vorher.distance_to(betrieb.schwimmer[0].position)
	betrieb._process(14.0)
	var nachruecken: float=wartend.distance_to(betrieb.kundschaft[1].position)
	ok=ok and wasser_ok and anzahl==5 and betrieb.ruhende.size()==6 and betrieb.kundschaft.size()==4 and bahnwechsel>1.0 and nachruecken>0.55
	print("BADEBETRIEB Schwimmer=",anzahl," Liegewiese=",betrieb.ruhende.size()," Kassenkunden=",betrieb.kundschaft.size()," Bahnfahrt=",bahnwechsel," Nachruecken=",nachruecken," ok=",ok)
	print("INSELBAD Randproben=",kanten," Wegproben=",wegpunkte," Anschlussproben=",anschlusspunkte," Abweichungen=",fehler," Besucher unterwegs=",bewegen," ok=",ok)
	stadt.fokus=null
	while not stadt._in_arbeit.is_empty():
		await process_frame
	stadt.queue_free()
	kamera.queue_free()
	await process_frame
	quit(0 if ok else 1)
