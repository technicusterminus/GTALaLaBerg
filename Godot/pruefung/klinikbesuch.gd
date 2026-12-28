extends "res://pruefung/alltagstest.gd"
## Derselbe Blick auf die Klinik in beiden Ständen. Die Wegprüfung benutzt
## ab dem ersten Aufstellen nur noch Bewegungsaktionen der Spielfigur.
const SCHWELLE := -6.66
const START := -11.65
const ZIEL := -2.30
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
var score_vorher := {}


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
	if not hit.is_empty() and von.z == -7.30:
		print("KLINIKBESUCH Im Zugang ",hit.collider.get_path())
	return lage.affine_inverse()*hit.position if not hit.is_empty() else Vector3.INF


func _kollisionen() -> void:
	var y: float = portal.fuss+1.35
	for seite: int in [-1,1]:
		var glas := _kontakt(Vector3(seite*2.15,y,-7.2),Vector3(seite*2.15,y,-6.0))
		_pruefe("Seitenglas_%d"%seite,absf(glas.z-SCHWELLE)<0.3,glas)
		var wand := _kontakt(Vector3(seite*3.00,y,-4.38),Vector3(seite*3.98,y,-4.38))
		_pruefe("Wand_%d"%seite,absf(wand.x-seite*3.5)<0.30,wand)
	var personal := _kontakt(Vector3(0.61,y,-0.75),Vector3(0.61,y,0.42))
	_pruefe("Personalkollision",absf(personal.z+0.75)<0.02,personal)
	# Der mittlere Strahl verläuft über dem Kopf der Empfangskraft.
	for x: float in [-2.42,0.0,0.61,2.42]:
		var h := 2.16 if x == 0.61 else y
		var hinten := _kontakt(Vector3(x,h,-0.75),Vector3(x,h,0.42))
		_pruefe("Rueckwand",absf(hinten.z+0.17)<0.33,hinten)
	var pult := _kontakt(Vector3(0,portal.fuss+0.63,ZIEL),Vector3(0,portal.fuss+0.63,-0.45))
	_pruefe("Tresen",absf(pult.z+1.60)<0.53,pult)


func _boden() -> void:
	# Die Figur hält die schiebenden Flügel offen. Bei geschlossener Tür
	# läge der Anfang eines senkrechten Strahls im beweglichen Türblatt.
	var fehlend := 0
	var stufe := 0.0
	for x: float in [-0.75,0.0,0.75]:
		var letzter := INF
		for i in 96:
			var z := START+0.10*i
			var grund := _kontakt(Vector3(x,0.8,z),Vector3(x,-0.9,z))
			if not grund.is_finite():
				fehlend += 1
			elif is_finite(letzter):
				stufe = maxf(stufe,absf(grund.y-letzter))
			letzter = grund.y
	_pruefe("Boden",fehlend == 0 and stufe < 0.15,[fehlend,stufe])


func _durchlass() -> bool:
	# Prüft die freie Breite und den Spielerkörper auf Höhe von Fuß, Rumpf
	# und Kopf einschließlich des früheren LoD2-Dachs bei Y=1,64 m.
	for x: float in [-0.75,0.0,0.75]:
		for y: float in [0.39,1.08,1.64,1.94]:
			var hit := _kontakt(Vector3(x,y,-7.30),Vector3(x,y,-2.16))
			if hit.is_finite():
				print("KLINIKBESUCH Hindernis ",hit)
				return false
	for x: float in [-1.10,1.10]:
		if _kontakt(Vector3(x,1.28,-7.12),Vector3(x,1.28,-6.13)).is_finite():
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
	if ort.distance_to(letzter_blick) >= 0.58:
		print("KLINIKBESUCH Kamerasprung bei ",_ort()," von ",lage.affine_inverse()*letzter_blick," nach ",lage.affine_inverse()*ort)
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
	for i in 420:
		var etappe := SCHWELLE if halt else ziel
		var rest := absf(etappe-position.z)
		var antrieb := clampf(0.54+rest*0.52,0.61,1.0)
		if rest > 0.048 and (etappe-position.z)*(1 if nach_innen else -1)>0:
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
				_pruefe("Sicherheitssensor",breite>=2.20 and _durchlass(),[stand,breite,jetzt])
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
	_pruefe("Tuer_%s_%02d"%[richtung,nummer],frei and is_finite(breite) and breite >= 2.20,[breite,frei])
	if not angekommen:
		for j in figur.get_slide_collision_count():
			var hit = figur.get_slide_collision(j)
			print("KLINIKBESUCH Kontakt ",hit.get_collider().get_path()," bei ",lage.affine_inverse()*hit.get_position())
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
	var lage_ok := absf(position.y-portal.fuss)<0.09 if nach_innen else absf(position.z-START)<0.12
	_pruefe("Standort_%s_%02d"%[richtung,nummer],lage_ok and im_raum == nach_innen,[im_raum,position])
	_pruefe("Kamera_%s_%02d"%[richtung,nummer],nah < 0.1 if nach_innen else absf(nah-0.5)<0.001,nah)
	_pruefe("Schliesst_%s_%02d"%[richtung,nummer],is_zero_approx(portal.breite),portal.breite)
	return true


func _besuch(args: PackedStringArray) -> void:
	portal = welt.innen.get("klinik")
	if not is_instance_valid(portal):
		_pruefe("Empfang",false,"Kein Portal geladen")
		return
	welt.kamera.yaw = 0.322+PI
	welt.kamera.pitch = -0.085
	welt.kamera.folge_yaw = NAN
	await _warte(30)
	var identitaet: int = portal.get_instance_id()
	var halle: Node3D = portal.get_node_or_null("Empfangshalle")
	_pruefe("Lage",portal.global_position.distance_to(lage.origin)<0.02 and portal.global_basis.z.distance_to(lage.basis.z)<0.001,portal.global_position)
	for name in ["Anmeldung","Ausgang","Empfangskraft","Wartebereich","Raumlicht","Kollision"]:
		var teil: Node = portal.get_node_or_null("Empfangshalle/"+name)
		_pruefe("Ausstattung_"+name,is_instance_valid(teil),teil)
	for x: float in [-0.62,0.62]:
		var blatt := _kontakt(Vector3(x,1.20,-7.1),Vector3(x,1.20,-6.06))
		_pruefe("Geschlossener_Fluegel",is_finite(blatt.z) and absf(blatt.z-SCHWELLE)<0.22,blatt)
	var geschoss := _kontakt(Vector3(0,0.8,-3.7),Vector3(0,-0.25,-3.7))
	_pruefe("Bodenhoehe",absf(portal.fuss-0.2)<0.001 and absf(geschoss.y-portal.fuss)<0.03,geschoss)
	_kollisionen()
	var gast = portal.get_node_or_null("Empfangshalle/Besucher")
	var hoehe := -1.0
	if gast != null and gast._sitzskelett != null and gast._sitzbecken >= 0:
		var skelett: Skeleton3D = gast._sitzskelett
		var becken := skelett.get_bone_global_pose(gast._sitzbecken).origin
		hoehe = portal.to_local(skelett.to_global(becken)).y - portal.fuss
	_pruefe("Sitzbecken",absf(hoehe - 0.548) < 0.025,hoehe)
	welt.innen.sektor_bereit("S_N4_P0")
	await _warte(4)
	var wurzel: Node3D = welt.stadt.wurzel_von("S_N4_P0")
	var anzahl := wurzel.find_children("Empfangshalle","Node3D",true,false).size()
	_pruefe("Genau_ein_Empfang",is_instance_valid(halle) and anzahl == 1 and welt.innen.klinik.get_instance_id() == identitaet,anzahl)
	if not is_instance_valid(portal):
		return
	var runden := 1 if "--kurz" in args else 10
	score_vorher = _zustand()
	figur.wird_versetzt.connect(_versetzt)
	RenderingServer.frame_pre_draw.connect(_kamerabild)
	_pruefe("Physik",Engine.physics_ticks_per_second == 60,Engine.physics_ticks_per_second)
	for i in runden:
		if not await _gehen(true,i+1):
			break
		if i == 0:
			await _foto("Besuch")
		if not await _gehen(false,i+1):
			break
	RenderingServer.frame_pre_draw.disconnect(_kamerabild)
	figur.wird_versetzt.disconnect(_versetzt)
	_loslassen()
	_pruefe("Wege",wege == 2*runden,[wege,schritte])
	_pruefe("Ohne_Versetzen",versetzt == 0 and not sprung and not ortswechsel,[versetzt,sprung,ortswechsel])
	_pruefe("Schrittweite",weitester_schritt<=0.15 and groesste_abweichung<=0.25,[weitester_schritt,groesste_abweichung])
	_pruefe("Kamera_Physik",kamera_rohsprung<0.58,kamera_rohsprung)
	_pruefe("Kamera_Hinweg",kamera_bilder>0 and kamerahinweg<0.58,kamerahinweg)
	_pruefe("Kamera_Rueckweg",kamera_bilder>0 and kamerarueckweg<0.58 and kamera_querungen==0,[kamerarueckweg,kamera_querungen])
	print("KLINIKBESUCH Kamerabilder ",kamera_bilder," Rohwert Federarm ",kamera_rohsprung)
	var nachher := _zustand()
	for k in score_vorher:
		_pruefe("Gleich_"+k,score_vorher[k] == nachher[k],[score_vorher[k],nachher[k]])
	print("KLINIKBESUCH Durchgang min=",freie_breite," m, größter Schritt=",weitester_schritt," m")



func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	proben += 1
	if not ok:
		fehler += 1
	print("KLINIKBESUCH ",titel," ok=",ok," ",wert)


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
	for licht: Array in [["Tag",14.0,0.0],["Abend",19.8,0.0],["Nacht",23.0,0.0],["Regen",13.5,1.0]]:
		_licht(licht[1],licht[2])
		var zeit: String = licht[0]
		await _ansicht("Vorplatz"+zeit,Vector3(-8.1,2.1,-21.5),Vector3(0,3.55,-6.8))
		await _ansicht("Portal"+zeit,Vector3(1.65,1.66,-11.2),Vector3(0,1.37,-5.25))
		await _ansicht("Anmeldung"+zeit,Vector3(1.98,1.77,-5.68),Vector3(-0.45,1.35,-1.27))
		await _ansicht("Ausgang"+zeit,Vector3(-1.32,1.75,-2.62),Vector3(0,1.32,-7.75))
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
	var haus = load("res://scripts/klinikum.gd")
	lage = Transform3D(Basis(Vector3.UP,0.322),haus.EINGANG)
	figur = welt.spieler
	_licht(14.0,0.0)
	await _warte(65)
	var platz := lage*Vector3(0,0,START)
	await welt._gehe_zu(platz)
	await _warte(40)
	var start: Vector3 = lage.affine_inverse()*figur.global_position
	_pruefe("Start", absf(start.x)<0.15 and absf(start.z-START)<0.15 and figur.is_on_floor(),start)
	for d in [-11.65,-9.0,-7.0,-6.66,-6.2,-5.0,-3.0,-2.3]:
		var ort := lage*Vector3(0,0,d)
		var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*1.1,ort-Vector3.UP*2,1,[figur.get_rid()])
		var hit := root.world_3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			print("KLINIKBESUCH Boden ",d," ",hit.position.y-lage.origin.y," ",hit.collider.get_path())
	if not "--nur-gehen" in args:
		await _bilder()
	if not "--vorher" in args and not "--nur-bilder" in args:
		await _besuch(args)
	_pruefe("Maus_frei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("KLINIKBESUCH Ende proben=",proben," fotos=",fotos," fehler=",fehler)
	quit(0 if fehler == 0 else 1)
