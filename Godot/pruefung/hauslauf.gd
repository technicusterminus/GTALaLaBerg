extends RefCounted
## Nur der Startpunkt wird einmal gesetzt. Die Wege und beide Treppen benutzen
## danach ausschließlich die Bewegungsaktionen und die echte Figurenkapsel.
var h
var w
var figur
var groesster_schritt:=0.0
var innen:=false
var sprung:=false
var zeit:=0
var foto:=""
var motiv:=""

func _bild() -> void:
	if foto.is_empty() or motiv.is_empty():return
	var titel:=motiv
	motiv=""
	await RenderingServer.frame_post_draw
	var datei:=foto+titel+".png"
	if w.get_viewport().get_texture().get_image().save_png(datei)!=OK:
		push_error("Aufnahme fehlt "+datei)

func _los() -> void:
	for a in ["links","rechts","vorwaerts","rueckwaerts"]:Input.action_release(a)

func _ort() -> Vector3:
	return h.to_local(figur.global_position)

func _weg(ziel:Vector2) -> bool:
	var vorher:=_ort()
	var ruhe:=0
	var nah:=0
	for i in 350:
		var rest:=ziel-Vector2(vorher.x,vorher.z)
		_los()
		if rest.length()>0.054:
			var v:=rest.normalized()*clampf(rest.length()*0.95,0.42,0.89)
			Input.action_press("links" if v.x<0 else "rechts",absf(v.x))
			Input.action_press("vorwaerts" if v.y<0 else "rueckwaerts",absf(v.y))
		await w.get_tree().physics_frame
		zeit+=1
		var jetzt:=_ort()
		if not motiv.is_empty() and ((motiv=="Schwelle" and jetzt.z<5.9) or (motiv=="Hinaus" and jetzt.z< -5.2) or (motiv=="Aufstieg" and jetzt.y>1.3)):
			_bild()
		var schritt:=jetzt.distance_to(vorher)
		groesster_schritt=maxf(groesster_schritt,schritt)
		sprung=sprung or Input.is_action_pressed("springen") or w.innen.ort!=0
		innen=innen or w.kamera._kamera.near<0.10
		ruhe=ruhe+1 if schritt<0.001 else 0
		vorher=jetzt
		nah=nah+1 if rest.length()<0.092 else 0
		if nah>=4:
			_los()
			return true
		if ruhe>20 or jetzt.y>4.0 or jetzt.y< -3.4:break
	_los()
	print("HAUS blockiert ",vorher," Ziel ",ziel," gesperrt=",figur.gesperrt)
	for j in figur.get_slide_collision_count():
		var hit=figur.get_slide_collision(j)
		print("HAUS Kontakt ",hit.get_collider().get_path()," bei ",h.to_local(hit.get_position()))
	return false

func _folge(ziele:Array) -> bool:
	for ziel in ziele:
		if not await _weg(ziel):return false
		if ziel==Vector2(-1.13,-5.03) and not foto.is_empty() and zeit<430:motiv="Hinaus"
	return true

func pruefe(welt,haus) -> Dictionary:
	w=welt
	h=haus
	figur=welt.spieler
	var ergebnis:={}
	var start:=Vector3(1.13,0.23,7.83)
	w.kamera.yaw=1.88843
	w.kamera.folge_yaw=NAN
	figur.global_position=h.to_global(start)
	figur.velocity=Vector3.ZERO
	for i in 35:await w.get_tree().physics_frame
	var haustuer:=_ort()
	motiv="Schwelle"
	var weg:=[Vector2(1.13,5.08),Vector2(0.73,4.03),Vector2(0.03,3.41),Vector2(0.00,-0.46),Vector2(-1.13,-5.03),Vector2(-1.13,-7.55)]
	ergebnis.haus_garten=await _folge(weg) and absf(_ort().y)<0.32
	print("HAUS Garten ",_ort())
	if ergebnis.haus_garten:
		weg.reverse()
		weg.pop_front()
		weg.append(Vector2(1.13,7.83))
		ergebnis.haus_rueckweg=await _folge(weg) and _ort().distance_to(haustuer)<0.2 and w.innen.ort==0
		print("HAUS Rückweg ",_ort()," Start ",haustuer)
	else:ergebnis.haus_rueckweg=false
	ergebnis.haus_kamera=innen and w.kamera._kamera.near>0.4
	if ergebnis.haus_rueckweg:
		motiv="Aufstieg"
		var unten:=[Vector2(1.13,5.24),Vector2(1.76,4.41)]
		ergebnis.haus_treppe_auf=await _folge(unten) and await _weg(Vector2(1.81,-1.23)) and absf(_ort().y-2.88)<0.13
		print("HAUS OG ",_ort())
		ergebnis.haus_treppe_ab=ergebnis.haus_treppe_auf and await _weg(Vector2(1.81,4.40)) and absf(_ort().y)<0.13
		var flur:=[Vector2(0.69,4.02),Vector2(0.00,3.28),Vector2(0,-1.34),Vector2(1.81,-1.36)]
		ergebnis.haus_keller_ab=ergebnis.haus_treppe_ab and await _folge(flur) and await _weg(Vector2(1.81,4.39)) and absf(_ort().y+2.88)<0.13
		print("HAUS Keller ",_ort())
		ergebnis.haus_keller_auf=ergebnis.haus_keller_ab and await _weg(Vector2(1.81,-1.34)) and absf(_ort().y)<0.13
	_los()
	ergebnis.haus_durchgehend=groesster_schritt<0.25 and not sprung and zeit>360
	ergebnis.haus_fenster=true
	for i in [-1,1]:
		var a:Vector3=h.to_global(Vector3(-i,1.30,i*5.2))
		var b:Vector3=h.to_global(Vector3(-i,1.30,i*6.2))
		var q:=PhysicsRayQueryParameters3D.create(a,b,1,[figur.get_rid()])
		ergebnis.haus_fenster=ergebnis.haus_fenster and not figur.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var wandprobe:=PhysicsRayQueryParameters3D.create(h.to_global(Vector3(-2,1.3,1)),h.to_global(Vector3(-3.2,1.3,1)),1,[figur.get_rid()])
	ergebnis.haus_trennwand=not figur.get_world_3d().direct_space_state.intersect_ray(wandprobe).is_empty()
	ergebnis.haus_einmal=h.get_parent().find_children("Reiheneckhaus102","Node3D",false,false).size()==1
	ergebnis.haus_ausstattung=h.tiere.size()==4 and h.angebot(h.to_global(Vector3(0,-2.88,2))).contains("Krafttraining") and h.angebot(h.to_global(Vector3(1.5,-2.88,-1.7))).contains("Schrank") and h.angebot(h.to_global(Vector3(1.5,-2.88,-4))).contains("Magazine")
	print("HAUS Lauf ",zeit," Schritte, Maximum ",groesster_schritt," m ",ergebnis)
	return ergebnis
