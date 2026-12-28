extends "res://pruefung/alltagstest.gd"
## Derselbe Blick auf die Schule in beiden Ständen. Die Wegprüfung benutzt
## ab dem ersten Aufstellen nur noch Bewegungsaktionen der Spielfigur.
const LICHT := [["Tag",14.0,0.0],["Abend",19.8,0.0],["Nacht",23.0,0.0],["Regen",13.5,1.0]]
const SCHWELLE := 0.18
const START := 8.20
const ZIEL := -9.60
var lage: Transform3D
var figur
var portal
var proben := 0
var fotos := 0
var kamera: Camera3D
var versetzt := 0
var wege := 0
var schritte := 0
var weitester_schritt := 0.0
var kamerarueckweg := 0.0
var kamerahinweg := 0.0
var kamera_querungen := 0
var kamera_bilder := 0
var kamera_rohsprung := 0.0
var letzter_blick := Vector3.INF
var rueckweg := false
var sprung := false
var ortswechsel := false
var groesste_abweichung := 0.0
var freie_breite := INF
var sicherer_halt := false
var startort := Vector3.ZERO


func _versetzt() -> void:
	versetzt += 1


func _zustand() -> Dictionary:
	var konto = root.get_node("Konto")
	return {"Geld":konto.geld(), "Fahndung":welt.polizei.hole_sterne(),
		"Leben":figur.leben, "Figur":figur._figur.get_instance_id(),
		"Kleidung":konto._stand.get("outfit",-1), "Kamera":root.get_camera_3d().get_instance_id(),
		"Welt":current_scene.get_instance_id(), "Besuch":welt.innen.ort}


func _ort() -> Vector3:
	return lage.affine_inverse()*figur.global_position


func _kontakt(von: Vector3, nach: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(lage*von,lage*nach,1,[figur.get_rid()])
	q.hit_from_inside = true
	var hit := root.world_3d.direct_space_state.intersect_ray(q)
	return lage.affine_inverse()*hit.position if not hit.is_empty() else Vector3.INF


func _kollisionen() -> void:
	for seite: int in [-1,1]:
		var blatt := _kontakt(Vector3(seite*0.60,1.20,0.76),Vector3(seite*0.60,1.20,-0.36))
		_pruefe("Geschlossener_Fluegel_%d"%seite,absf(blatt.z-SCHWELLE)<0.22,blatt)
		var glas := _kontakt(Vector3(seite*2.2,1.26,0.76),Vector3(seite*2.2,1.26,-0.36))
		_pruefe("Seitenglas_%d"%seite,absf(glas.z-0.16)<0.24,glas)
		var rand := _kontakt(Vector3(seite*3.35,1.2,0.76),Vector3(seite*3.35,1.2,-0.4))
		_pruefe("Altbau_%d"%seite,absf(rand.z)<0.26,rand)
		var wand := _kontakt(Vector3(seite*5.45,2.1,-7.7),Vector3(seite*6.38,2.1,-7.7))
		_pruefe("Wand_%d"%seite,absf(wand.x-seite*5.85)<0.30,wand)
		var flur := _kontakt(Vector3(seite*1.48,1.7,-4.04),Vector3(seite*1.48,1.7,-4.96))
		_pruefe("Klassenzimmerwand_%d"%seite,absf(flur.z+4.30)<0.12,flur)
	var schrank := _kontakt(Vector3(-2,1.7,-3.15),Vector3(-2,1.7,-4.13))
	_pruefe("Garderobenschrank",absf(schrank.z+3.83)<0.12,schrank)
	var sturz := _kontakt(Vector3(0,3.04,0.78),Vector3(0,3.04,-0.38))
	_pruefe("Sturz",absf(sturz.z)<0.29,sturz)
	var wand_hinten := _kontakt(Vector3(0,2.42,-11.33),Vector3(0,2.42,-12.46))
	_pruefe("Rueckwand",absf(wand_hinten.z+11.85)<0.32,wand_hinten)
	var tisch := _kontakt(Vector3(-1.45,0.71,-5.24),Vector3(-1.45,0.71,-6.47))
	var kante := _kontakt(Vector3(-0.88,0.71,-6.0),Vector3(-1.66,0.71,-6.0))
	_pruefe("Tischkante",absf(tisch.z+5.66)<0.06 and absf(kante.x+1.30)<0.06,[tisch,kante])


func _boden() -> void:
	# Erst bei offener Tür senkrecht messen, sonst träfe der Strahl das Glas.
	var fehlend := 0
	var stufe := 0.0
	var kante := Vector3.ZERO
	var abweichung := 0.0
	for x: float in [-0.75,0.0,0.75]:
		var letzter := INF
		for i in 179:
			var z := START-0.10*i
			var grund := _kontakt(Vector3(x,0.60,z),Vector3(x,-1.95,z))
			if not grund.is_finite():
				fehlend += 1
			else:
				if is_finite(letzter) and absf(grund.y-letzter) > stufe:
					stufe = absf(grund.y-letzter)
					kante = grund
				if z <= 0.0:
					abweichung = maxf(abweichung,absf(grund.y))
			letzter = grund.y
	_pruefe("Boden",fehlend == 0 and stufe < 0.15 and abweichung < 0.06,[fehlend,stufe,abweichung,kante])


func _durchlass() -> bool:
	# Zwei voneinander unabhängige Maße. Der Weg ist über 1,50 m Breite
	# durchgehend frei und die lichte Öffnung in der Fassade mindestens 1,80 m.
	for x: float in [-0.75,0.0,0.75]:
		for y: float in [0.26,1.08,1.64,1.90]:
			var hit := _kontakt(Vector3(x,y,START),Vector3(x,y,ZIEL))
			if hit.is_finite():
				print("KATHARINENBESUCH Hindernis ",hit)
				return false
	for x: float in [-0.90,0.90]:
		for y: float in [0.26,1.26,1.90]:
			if _kontakt(Vector3(x,y,0.74),Vector3(x,y,-0.32)).is_finite():
				return false
	return true


func _loslassen() -> void:
	for aktion in ["vorwaerts","rueckwaerts","links","rechts"]:
		Input.action_release(aktion)


func _kamerabild() -> void:
	# Erst nach Kameraführung und Wandschutz entspricht die Ansicht dem
	# gezeichneten Bild. Der Federarm schreibt im Physiktakt eine Rohposition.
	var ort: Vector3 = welt.kamera._kamera.global_position
	if not letzter_blick.is_finite():
		letzter_blick = ort
		return
	kamera_bilder += 1
	if rueckweg:
		kamerarueckweg = maxf(kamerarueckweg,ort.distance_to(letzter_blick))
	else:
		kamerahinweg = maxf(kamerahinweg,ort.distance_to(letzter_blick))
	if ort != letzter_blick:
		var kopf: Vector3 = figur.global_position+Vector3.UP*welt.kamera.hoehe
		var q := PhysicsRayQueryParameters3D.create(kopf,ort,1,[figur.get_rid()])
		q.hit_from_inside = true
		if not root.world_3d.direct_space_state.intersect_ray(q).is_empty():
			kamera_querungen += 1
	letzter_blick = ort


func _gehen(nach_innen: bool, nummer: int) -> bool:
	rueckweg = not nach_innen
	var ziel := ZIEL if nach_innen else START
	var ruhe := 0
	var frei := false
	var breite := INF
	var position := _ort()
	var auge: Vector3 = welt.kamera._kamera.global_position
	var zielzeit := 0
	var aktion := "vorwaerts" if nach_innen else "rueckwaerts"
	var aktiv := false
	# Beim ersten Eintritt bleiben wir länger als Verzögerung und
	# Schließdauer in der Mitte stehen. Kein Flügel darf nachlaufen.
	var halt := nummer == 1 and nach_innen
	var stand := 0
	for i in 560:
		var etappe := SCHWELLE if halt else ziel
		var rest := absf(etappe-position.z)
		var antrieb := clampf(0.54+rest*0.52,0.61,1.0)
		if rest > 0.048 and (etappe-position.z)*(-1 if nach_innen else 1)>0:
			Input.action_press(aktion,antrieb)
			aktiv = true
		elif aktiv:
			Input.action_release(aktion)
			aktiv = false
		await physics_frame
		schritte += 1
		var jetzt := _ort()
		var schritt := jetzt.distance_to(position)
		weitester_schritt = maxf(weitester_schritt,schritt)
		groesste_abweichung = maxf(groesste_abweichung,absf(jetzt.x))
		kamera_rohsprung = maxf(kamera_rohsprung,auge.distance_to(welt.kamera._kamera.global_position))
		auge = welt.kamera._kamera.global_position
		sprung = sprung or Input.is_action_pressed("springen") or Input.is_action_pressed("ansprechen")
		ortswechsel = ortswechsel or welt.innen.ort != 0 or current_scene != welt or figur.get_parent() != welt
		if absf(jetzt.z-SCHWELLE)<0.35:
			breite = minf(breite,portal.breite)
			freie_breite = minf(freie_breite,portal.breite)
		if not frei and absf(jetzt.z-SCHWELLE)<0.09:
			frei = _durchlass()
		if halt and absf(jetzt.z-SCHWELLE)<0.10 and schritt < 0.001:
			stand += 1
			if stand == 50:
				_foto("AufDerSchwelle")
			if stand == 96:
				_boden()
				sicherer_halt = breite >= 1.80 and _durchlass()
				_pruefe("Sicherheitssensor",sicherer_halt,[stand,breite,jetzt])
				halt = false
				ruhe = 0
		else:
			ruhe = ruhe+1 if schritt < 0.0007 else 0
		position = jetzt
		zielzeit = zielzeit+1 if absf(ziel-jetzt.z)<0.12 and schritt < 0.001 and figur.is_on_floor() else 0
		if zielzeit >= 4 or ruhe>32 or absf(jetzt.y)>2.0:
			break
	_loslassen()
	var richtung := "Hin" if nach_innen else "Zurueck"
	var angekommen := zielzeit >= 4 and absf(position.x) < 0.25
	_pruefe("%s_%02d"%[richtung,nummer],angekommen,[position,zielzeit])
	_pruefe("Tuer_%s_%02d"%[richtung,nummer],frei and is_finite(breite) and breite >= 1.80,[breite,frei])
	if not angekommen:
		for j in figur.get_slide_collision_count():
			var hit = figur.get_slide_collision(j)
			print("KATHARINENBESUCH Kontakt ",hit.get_collider().get_path()," bei ",lage.affine_inverse()*hit.get_position())
		return false
	wege += 1
	for i in 150:
		await physics_frame
		kamera_rohsprung = maxf(kamera_rohsprung,auge.distance_to(welt.kamera._kamera.global_position))
		auge = welt.kamera._kamera.global_position
		if i >= 8 and is_zero_approx(portal.breite):
			break
	var nah: float = welt.kamera._kamera.near
	var im_raum: bool = portal.innen(figur.global_position)
	var lage_ok := absf(position.y)<0.09 if nach_innen else position.distance_to(startort)<=0.25
	_pruefe("Standort_%s_%02d"%[richtung,nummer],lage_ok and im_raum == nach_innen,[im_raum,position])
	_pruefe("Kamera_%s_%02d"%[richtung,nummer],nah < 0.1 if nach_innen else absf(nah-0.5)<0.001,nah)
	_pruefe("Schliesst_%s_%02d"%[richtung,nummer],is_zero_approx(portal.breite),portal.breite)
	return true


func _bestand(wurzel: Node3D) -> void:
	# Die Körbe liegen hinter der Hofkamera. Deshalb zusätzlich zum Foto
	# die vorhandenen Bauteile an ihren bisherigen Orten im Sektor prüfen.
	var schule := wurzel.get_node_or_null("Katharinenschule") as Node3D
	_pruefe("Altbau",is_instance_valid(schule),schule)
	if not is_instance_valid(schule):
		return
	var fenster := schule.find_child("Gaubenfenster",true,false) as MultiMeshInstance3D
	var marken := schule.find_child("Stundenmarken",true,false) as MultiMeshInstance3D
	_pruefe("Fenster",is_instance_valid(fenster) and fenster.multimesh.instance_count==56 and fenster.is_visible_in_tree(),fenster)
	_pruefe("Stundenmarken",is_instance_valid(marken) and marken.multimesh.instance_count==12 and marken.is_visible_in_tree(),marken)
	var uhr := 0
	var gauben := 0
	var koerbe := 0
	for teil: MeshInstance3D in schule.find_children("*","MeshInstance3D",true,false):
		if not teil.is_visible_in_tree():
			continue
		var p := schule.to_local(teil.global_position)
		if teil.mesh is CylinderMesh and p.distance_to(Vector3(8.27,12.60,0.54))<0.03:
			uhr += 1
		if teil.mesh is BoxMesh and absf(p.y-14.98)<0.03 and absf(p.z+2.97)<0.03:
			gauben += 1
	for teil in wurzel.get_children():
		if teil is MeshInstance3D and teil.mesh is TorusMesh and teil.is_visible_in_tree():
			for ort: Vector3 in [Vector3(-791.2,28.19,1060.14),Vector3(-786.4,27.96,1078.74)]:
				if teil.global_position.distance_to(ort)<0.03:
					koerbe += 1
	_pruefe("Uhr_Gauben_Koerbe",uhr == 1 and gauben == 4 and koerbe == 2,[uhr,gauben,koerbe])


func _hofbaeume(wurzel: Node3D) -> void:
	# Die Fahrzeugkollision der Stämme liegt auf Ebene 8. Ein normaler
	# Bodenstrahl bemerkt deshalb die Birke zwischen den Tischen nicht.
	var innen: Array[Vector3] = []
	var neu := [false,false]
	for stamm: StaticBody3D in wurzel.find_children("*","StaticBody3D",true,false):
		if stamm.collision_layer != 8:
			continue
		for id in stamm.get_shape_owners():
			if stamm.shape_owner_get_shape_count(id)==0 or not stamm.shape_owner_get_shape(id,0) is CylinderShape3D:
				continue
			var p := lage.affine_inverse() * stamm.to_global(stamm.shape_owner_get_transform(id).origin)
			var punkt := Vector2(p.x,p.z)
			if Rect2(-5.85,-11.85,11.70,12.05).has_point(punkt):
				innen.append(p)
			for i in 2:
				if punkt.distance_to(Vector2(-17.0,19.0-8.5*i))<0.6:
					neu[i] = true
	_pruefe("Keine_Staemme_im_Raum",innen.is_empty(),innen)
	_pruefe("Zwei_Baeume_am_Hof",neu.all(func(v):return v),neu)


func _ausstattung() -> void:
	for name in ["Garderobe","Ausgang","Lernwerkstatt","Lernraum/Tafel"]:
		var teil: Node3D = portal.get_node_or_null(name)
		_pruefe("Ausstattung_"+name,is_instance_valid(teil) and teil.is_visible_in_tree(),teil)
	for name in ["Hoflicht","Flurlicht","Ostlicht","Westlicht"]:
		var licht := portal.get_node_or_null(name) as OmniLight3D
		_pruefe("Licht_"+name,is_instance_valid(licht) and licht.is_visible_in_tree() and licht.light_energy>0.0,licht)
	var unterzug := 0
	var garderobe := portal.get_node_or_null("Garderobe") as Node3D
	if is_instance_valid(garderobe):
		for teil: MeshInstance3D in garderobe.find_children("*","MeshInstance3D",false,false):
			if not teil.mesh is BoxMesh or teil.position.z > -4.5:
				continue
			# Die Unterseite der Balken liegt bei 3,2425 m. Die Leuchtfläche
			# hängt jeweils eine Gehäusehöhe unter diesem Holz.
			var oben: float = teil.position.y+teil.mesh.size.y*0.5
			if absf(oben-3.1465)<0.003 and absf(teil.mesh.size.x-1.86)<0.01:
				unterzug += 1
	_pruefe("Leuchten_unter_Holz",unterzug==6,unterzug)
	var arbeitsplaetze := 0
	for i in range(1,13):
		var platz := portal.get_node_or_null("Lernraum/Kollision/Tisch%02d"%i) as CollisionShape3D
		var stuhl := portal.get_node_or_null("Lernraum/Kollision/Stuhl%02d"%i) as CollisionShape3D
		if is_instance_valid(platz) and platz.shape != null and not platz.disabled \
				and is_instance_valid(stuhl) and stuhl.shape != null and not stuhl.disabled:
			arbeitsplaetze += 1
	_pruefe("Arbeitsplaetze",arbeitsplaetze>=12,arbeitsplaetze)
	var regen: Array[Node] = portal.find_children("*","GPUParticlesCollisionBox3D",true,false)
	var trocken := true
	for p: Vector3 in [Vector3(0,1.56,-2.16),Vector3(-1.30,1.2,-6.0),Vector3(0,1.56,ZIEL)]:
		var bedeckt := false
		for dach: GPUParticlesCollisionBox3D in regen:
			var darunter := dach.to_local(lage*p)
			if absf(darunter.x)<dach.size.x*0.5 and absf(darunter.z)<dach.size.z*0.5 and darunter.y<0:
				bedeckt = true
		trocken = trocken and bedeckt
	_pruefe("Regenschutz",regen.size()>=2 and trocken,[regen.size(),trocken])


func _besuch(args: PackedStringArray) -> void:
	portal = welt.innen.get("katharina")
	if not is_instance_valid(portal):
		_pruefe("Schulhaus",false,"Kein Portal geladen")
		return
	welt.kamera.yaw = lage.basis.get_euler().y
	welt.kamera.pitch = -0.085
	welt.kamera.folge_yaw = NAN
	await _warte(30)
	var identitaet: int = portal.get_instance_id()
	_pruefe("Lage",portal.global_position.distance_to(lage.origin)<0.02 and portal.global_basis.z.distance_to(lage.basis.z)<0.001,portal.global_position)
	_ausstattung()
	_kollisionen()
	welt.innen.sektor_bereit("S_N2_P2")
	await _warte(4)
	var wurzel: Node3D = welt.stadt.wurzel_von("S_N2_P2")
	_bestand(wurzel)
	_hofbaeume(wurzel)
	var anzahl := wurzel.find_children("Katharinenflur","Node3D",true,false).size()
	_pruefe("Genau_ein_Zugang",anzahl == 1 and is_instance_valid(welt.innen.katharina) and welt.innen.katharina.get_instance_id() == identitaet,anzahl)
	if not is_instance_valid(portal):
		return
	var runden := 1 if "--kurz" in args else 10
	var score_vorher := _zustand()
	startort = _ort()
	figur.wird_versetzt.connect(_versetzt)
	RenderingServer.frame_pre_draw.connect(_kamerabild)
	_pruefe("Physik",Engine.physics_ticks_per_second == 60,Engine.physics_ticks_per_second)
	for i in runden:
		var licht: Array = LICHT[i % LICHT.size()]
		_licht(licht[1],licht[2])
		if not await _gehen(true,i+1):
			break
		if i < LICHT.size():
			await _foto("Besuch"+licht[0])
		if not await _gehen(false,i+1):
			break
		if i < LICHT.size():
			await _foto("Rueckkehr"+licht[0])
		_pruefe("Zustand_%02d"%(i+1),score_vorher == _zustand(),_ort().distance_to(startort))
	RenderingServer.frame_pre_draw.disconnect(_kamerabild)
	figur.wird_versetzt.disconnect(_versetzt)
	_loslassen()
	_pruefe("Halt_1_6_s",sicherer_halt,sicherer_halt)
	_pruefe("Wege",wege == 2*runden,[wege,schritte])
	_pruefe("Ohne_Versetzen",versetzt == 0 and not sprung and not ortswechsel,[versetzt,sprung,ortswechsel])
	_pruefe("Schrittweite",weitester_schritt<=0.15 and groesste_abweichung<=0.25,[weitester_schritt,groesste_abweichung])
	_pruefe("Kamera_Physik",kamera_rohsprung<0.58,kamera_rohsprung)
	_pruefe("Kamera_Hinweg",kamera_bilder>0 and kamerahinweg<0.58,kamerahinweg)
	_pruefe("Kamera_Rueckweg",kamera_bilder>0 and kamerarueckweg<0.58 and kamera_querungen==0,[kamerarueckweg,kamera_querungen])
	print("KATHARINENBESUCH Kamerabilder ",kamera_bilder," Rohwert Federarm ",kamera_rohsprung)
	var nachher := _zustand()
	for k in score_vorher:
		_pruefe("Gleich_"+k,score_vorher[k] == nachher[k],[score_vorher[k],nachher[k]])
	print("KATHARINENBESUCH Durchgang min=",freie_breite," m, größter Schritt=",weitester_schritt," m")


func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	proben += 1
	if not ok:
		fehler += 1
	print("KATHARINENBESUCH ",titel," ok=",ok," ",wert)


func _licht(stunde: float, regen: float) -> void:
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.stunde = stunde
	welt.wetter.naesse = regen
	welt.wetter.regen = regen
	welt.wetter._regen_ziel = regen
	welt.wetter._regen_uhr = INF
	welt.wetter._stelle()


func _ansicht(titel: String, von: Vector3, nach: Vector3) -> void:
	kamera.global_position = lage*von
	kamera.look_at(lage*nach)
	kamera.make_current()
	for i in 12:
		await process_frame
	await _foto(titel)


func _foto(titel: String) -> void:
	if bild.is_empty() or "--nur-gehen" in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var datei := bild+titel+".png"
	var ok := root.get_texture().get_image().save_png(datei) == OK
	if ok:
		fotos += 1
	_pruefe("Foto_"+titel,ok,datei)


func _bilder() -> void:
	if bild.is_empty():
		return
	welt.hud.hide()
	welt.karte.hide()
	kamera = Camera3D.new()
	kamera.fov = 63.0
	kamera.near = 0.06
	welt.add_child(kamera)
	for licht: Array in LICHT:
		_licht(licht[1],licht[2])
		var zeit: String = licht[0]
		await _ansicht("Hof"+zeit,Vector3(-11.0,8.65,26.8),Vector3(3.2,6.75,0))
		await _ansicht("Portal"+zeit,Vector3(1.05,1.62,5.93),Vector3(0,1.38,0))
		await _ansicht("Foyer"+zeit,Vector3(-0.88,1.66,-0.83),Vector3(0.27,1.25,-4.4))
		await _ansicht("Klasse"+zeit,Vector3(0,1.56,-4.96),Vector3(0,1.32,-10.75))
		await _ansicht("Zimmer"+zeit,Vector3(4.38,1.65,-5.11),Vector3(-1.35,1.28,-9.48))
		await _ansicht("Ausgang"+zeit,Vector3(0.69,1.43,-4.12),Vector3(-0.18,1.16,0.74))
		if "--kurz" in OS.get_cmdline_user_args():
			break
	_licht(14.0,0.0)
	welt.kamera.aktivieren()
	kamera.queue_free()
	welt.hud.show()
	welt.karte.show()


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec()+120000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.auto == null:
		_pruefe("Welt",false,"Startzeit überschritten")
		quit(1)
		return
	var haus = load("res://scripts/katharinenschule.gd")
	var basis := Basis(Vector3.UP,haus.WINKEL)
	lage = Transform3D(basis,haus.FRONT+basis*Vector3(-3.2,1.22,-1.6))
	welt.kamera.yaw = haus.WINKEL
	welt.kamera.pitch = -0.07
	welt.kamera.folge_yaw = NAN
	figur = welt.spieler
	_licht(14.0,0.0)
	await _warte(65)
	var platz := lage*Vector3(0,0,START)
	await welt._gehe_zu(platz)
	for i in 420:
		await physics_frame
		if i >= 55 and welt.stadt._in_arbeit.is_empty():
			break
	var start: Vector3 = lage.affine_inverse()*figur.global_position
	_pruefe("Start", absf(start.x)<0.15 and absf(start.z-START)<0.15 and figur.is_on_floor(),start)
	for d in [8.2,6.0,4.0,2.0,0.9,0.18,0.0,-1.0,-3.0,-4.5,-6.0,-8.0,-9.6]:
		var ort := lage*Vector3(0,0,d)
		var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*1.1,ort-Vector3.UP*2,1,[figur.get_rid()])
		var hit := root.world_3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			print("KATHARINENBESUCH Boden ",d," ",hit.position.y-lage.origin.y," ",hit.collider.get_path())
	if not "--nur-gehen" in args:
		await _bilder()
	if not "--vorher" in args and not "--nur-bilder" in args:
		await _besuch(args)
	_pruefe("Maus_frei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("KATHARINENBESUCH Ende proben=",proben," fotos=",fotos," fehler=",fehler)
	quit(0 if fehler == 0 else 1)
