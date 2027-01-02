extends "res://pruefung/parktest.gd"
## --testkonto --kein-mausfang --spielbeginn=frei --bild=<Präfix>
## Der Parkplatzfinder aus dem Kollisionsversuch prüft auch den freien Weg zur Tür.
var blick: Camera3D

func _taste(aktion: String) -> void:
	var e := InputEventAction.new()
	e.action = aktion
	e.pressed = true
	welt._unhandled_input(e)

func _blick(von: Vector3, ziel: Vector3, winkel: float) -> void:
	blick.fov = winkel
	blick.global_position = von
	blick.look_at(ziel)
	blick.make_current()
	blick.reset_physics_interpolation()

func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if "--testkonto" not in args or "--kein-mausfang" not in args or "--spielbeginn=frei" not in args:
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	var frist := Time.get_ticks_msec()+120000
	while welt.auto == null and Time.get_ticks_msec()<frist:
		await process_frame
	if welt.auto == null or not root.get_node("Konto")._pruefung:
		_pruefe("Freistart",false,"Kein Wagen oder falsches Konto")
		quit(1)
		return
	await _warte(140)
	var s = welt.spieler
	var ort: Vector3 = s.global_position
	_pruefe("Klinikum",ort.distance_to(Vector3(-1672.1,28.6,145.3))<1.0 and s.kann_interagieren(),ort)
	welt.wetter.stunde = 13.0
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter._regen_uhr = INF
	welt.wetter._stelle()
	blick = Camera3D.new()
	welt.add_child(blick)
	welt.hud.hide()
	welt.karte.hide()
	s._koerper.rotation.y = PI
	_blick(ort+Vector3(0.58,1.53,3.35),ort+Vector3.UP*1.03,37)
	await _warte(15)
	_pruefe("Spielfigur",s.visible and s._figur!=null,s._figur)
	await _foto("klinik")
	# Die Leitstelle bleibt während des kurzen Fahrversuchs stehen.
	welt.polizei.set_physics_process(false)
	await _wagen(ort)
	if welt.aktuelles_auto == null:
		await _gruss(ort)
		await _arbeit(ort)
		await _waffenhand(ort)
	_pruefe("Maus_frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,Input.mouse_mode)
	print("STADTBESUCH_ENDE fehler=",fehler)
	quit(0 if fehler==0 else 1)

func _wagen(ort: Vector3) -> void:
	var v = welt.verkehr
	var s = welt.spieler
	var plaetze := []
	for feld in v.parkfelder.values():
		for p: Dictionary in feld:
			if not p.frei and p.lage.origin.distance_to(ort)<100.0 and p.lage.origin.distance_to(welt.auto.global_position)>6.0:
				plaetze.append(p)
	plaetze.sort_custom(func(a,b):return a.lage.origin.distance_squared_to(ort)<b.lage.origin.distance_squared_to(ort))
	var fund := _suche(plaetze,s)
	_pruefe("Fremder_Parker",not fund.is_empty(),fund.get("ort"))
	if fund.is_empty(): return
	var platz: Dictionary = fund.platz
	var n: Vector3 = fund.normale
	var mitte: Vector3 = platz.lage.origin
	var tuer := mitte+n*(float(fund.breite)+0.75)
	s.setze_auf_boden(tuer)
	_blick(mitte+n*4.85+Vector3.UP*2.15-n.cross(Vector3.UP)*2.1,mitte+Vector3.UP,37)
	await _warte(25)
	var anzahl: int = v.geparkt
	var vorher = platz.ziel
	_taste("einsteigen")
	await _warte(39)
	_pruefe("Tuer",welt._tuer_fahrt and platz.frei and not is_instance_valid(vorher),platz.modell)
	await _foto("einstieg")
	await _warte(57)
	var a = welt.aktuelles_auto
	_pruefe("Uebernahme",a!=null and a!=welt.auto and a==platz.get("wagen") and a.fahrer==s and a.uebernommen and v.geparkt==anzahl-1,[a,v.geparkt])
	if a==null: return
	var start: Vector3 = a.global_position
	welt.kamera.aktivieren()
	welt.kamera.yaw = a.global_rotation.y
	Input.action_press("vorwaerts")
	await _warte(54)
	Input.action_release("vorwaerts")
	var weg := (Vector3(a.global_position)-start).slide(Vector3.UP).length()
	_pruefe("Anfahren",weg>0.15,[weg,a.tempo_ms])
	await _foto("fahrt")
	Input.action_press("handbremse")
	await _warte(55)
	Input.action_release("handbremse")
	_taste("einsteigen")
	await _warte(8)
	_pruefe("Ausstieg",welt.aktuelles_auto==null and a.fahrer==null,a.fahrer)

func _gruss(ort: Vector3) -> void:
	var s = welt.spieler
	s.setze_auf_boden(ort)
	s._koerper.rotation.y = 0
	# Erst nach der Spielszene laden, damit die Autoloads bereitstehen.
	var p = load("res://scripts/passant.gd").new()
	p.farbe = 121
	p.tempo_ms = 0.0
	p.weg.setze(PackedVector3Array([ort+Vector3.FORWARD*1.96,ort+Vector3.BACK*6]),false)
	p.add_to_group("stadtspaziergang")
	welt.add_child(p)
	_blick(ort+Vector3(2.54,1.61,1.84),ort+Vector3(0,1.15,-1.03),39)
	await _warte(42)
	_taste("ansprechen")
	var per_taste: bool = p.redet_mit(s)
	_pruefe("Ansprache mit E",per_taste,p.redet_mit(s))
	var ton := p.get("_stimme") as AudioStreamPlayer3D
	_pruefe("Servus",p.redet_mit(s) and p._gespraech_text.text=="Servus!" and ton!=null and ton.playing,["E" if per_taste else "direkt",ton])
	await _warte(16)
	await _foto("gespraech")
	await _warte(56)
	var antwort: String = p._gespraech_text.text
	_pruefe("Antwort",antwort=="Grüß dich! Ich muss noch schnell zum Einkaufen." and ton!=null and ton.playing,antwort)
	p.gespraech_beenden()
	# Beim zweiten Gruß verschwindet das Gegenüber vor seiner Antwort.
	p._naechstes_gespraech = 0.0
	_taste("ansprechen")
	_pruefe("Zweiter_Gruss",p.redet_mit(s) and p._gespraech_text.text=="Servus!",p._gespraech_text.text)
	var weg := weakref(p) as WeakRef
	p.queue_free()
	await _warte(66)
	welt.hauptplatz_leben._antwort(weg,weg,"Servus!")
	_pruefe("Gespräch_entladen",weg.get_ref()==null,weg.get_ref())

func _arbeit(ort: Vector3) -> void:
	# Kurzer, definierter Arbeitsweg. Der Passant wird vom normalen Tagesplan
	# bewegt. Die Uhr wird nur an den Schichtgrenzen vorgestellt.
	var gast = load("res://scripts/passant.gd").new()
	gast.farbe = 41
	gast.modellwunsch = 11
	gast._naechste_pause = 160.0
	gast.weg.setze(PackedVector3Array([ort+Vector3(-1,0,-6),ort+Vector3(-1,0,-1)]),false)
	var uhr = welt.wetter
	uhr.stunde = 9.0
	gast.tagesplan = load("res://scripts/stadtalltag.gd").new(gast.weg, 1, uhr)
	welt.add_child(gast)
	_blick(ort+Vector3(-3.3,1.66,0.15),ort+Vector3(-1,1.28,-2.05),36)
	await _warte(275)
	var hand = gast._koerper
	var bereit: bool = is_instance_valid(hand) and is_instance_valid(hand._werkzeug)
	_pruefe("Dienst_begonnen",gast.tagesplan.im_dienst() and bereit and hand._werkzeug.visible,gast.tagesplan.antwort())
	if bereit:
		var punkt: Vector3 = hand._werkzeug._stift.global_position
		await _warte(26)
		var bewegung: float = punkt.distance_to(hand._werkzeug._stift.global_position)
		_pruefe("Schreiben",bewegung>0.001 and punkt.distance_to(gast.global_position)<2.1,bewegung)
		await _foto("dienst")
		gast.begegne(welt.spieler,gast.tagesplan.antwort(),2.0,"Reden")
		await _warte(6)
		_pruefe("Arbeit_unterbrochen",not hand._werkzeug.visible and gast._stimme!=null and gast._stimme.playing,hand.arbeit)
		gast.gespraech_beenden()
	uhr.stunde = 12.5
	await _warte(80)
	_pruefe("Mittag",gast.tagesplan.phase==1 and not gast.tagesplan.im_dienst(),gast.weg.ort)
	uhr.stunde = 14.0
	await _warte(105)
	_pruefe("Nachmittagsdienst",gast.tagesplan.im_dienst(),gast.weg.ort)
	uhr.stunde = 19.3
	await _warte(245)
	_pruefe("Heimkehr",gast.tagesplan.phase==4 and gast.tagesplan.rest<0.1 and not gast.tagesplan.im_dienst(),gast.weg.ort)
	gast.queue_free()

func _waffenhand(ort: Vector3) -> void:
	# In der laufenden Szene auch die gerenderten Zwischenposen abtasten.
	var s = welt.spieler
	var w = s.waffe
	s.setze_auf_boden(ort)
	welt.wetter.stunde = 13.0
	welt.kamera.yaw = 0.0
	await _warte(18)
	var schritte := 0
	var maximum := 0.0
	var kontakte := 0
	var stuetzgriffe := 0
	var stuetzabstand := {}
	var sk: Skeleton3D = s._figur._hand_sk
	var knoechel := sk.find_bone("middle_01_l")
	var ring := sk.find_bone("ring_01_r")
	var klein := sk.find_bone("pinky_01_r")
	var griffkante := {}
	# Im Signal steht noch die tatsächlich gezeichnete Pose zur Verfügung.
	var messen := func():
		if s._figur._griff.anschlag<.99: return
		if ring>=0 and klein>=0:
			var lokal: Transform3D = w._ansicht.global_transform.affine_inverse()*sk.global_transform
			var rand := minf((lokal*sk.get_bone_global_pose(ring).origin).x,(lokal*sk.get_bone_global_pose(klein).origin).x)
			griffkante[w.art] = minf(griffkante.get(w.art,INF),rand)
		if knoechel<0 or w.art in [0,6,7]: return
		var punkt: Vector3 = sk.global_transform * sk.get_bone_global_pose(knoechel).origin
		var ort_lokal: Vector3 = w._ansicht.to_local(punkt)
		var ziel := Vector3(.038,.001 if w.art==3 else .013,-.215 if w.art==1 else -.246)
		stuetzabstand[w.art] = ort_lokal.distance_to(ziel)*w.global_basis.x.length()
	sk.skeleton_updated.connect(messen)
	var radbilder := 0
	var rad = root.get_node("Waffenrad")
	for art in 8:
		s.waehle_waffe(art)
		var taste := "vorwaerts" if art%2==0 else "rueckwaerts"
		Input.action_press(taste)
		for zielen in [false,true]:
			# Dieselbe Freigabe wie durch die Kameraführung, ohne Maustaste.
			s._zielt_bis = Time.get_ticks_msec()*0.001+15.0 if zielen else 0.0
			for bildnr in 7:
				await RenderingServer.frame_post_draw
				var fehler_m: float = w.griffmitte().distance_to(s._figur._griff.faust)
				maximum = maxf(maximum,fehler_m)
				if w.art==art and w.is_visible_in_tree() and s._figur.griff_sitzt(w) and s._zielt()==zielen:
					kontakte += 1
				if s.velocity.slide(Vector3.UP).length()>0.5: schritte += 1
		Input.action_release(taste)
		var griff = s._figur._griff
		if griff.stuetzfinger.size()==15 and griff.beugung>.25 and griff.anschlag>.9:
			stuetzgriffe += 1
		var textur: Texture2D = rad._bilder.get(art)
		if textur!=null:
			var bildchen := textur.get_image()
			var flaeche := bildchen.get_used_rect()
			if flaeche.size.x>bildchen.get_width()*.7 and flaeche.size.y>10 and flaeche.size.y<bildchen.get_height():
				radbilder += 1
		if art==0 or art==5:
			var hand: Vector3 = w.griffmitte()
			var seite: Vector3 = w.global_basis.x.normalized()
			_blick(hand+seite*1.45+Vector3.UP*.15,hand.lerp(s.global_position+Vector3.UP*1.43,.23),43)
			await _foto("anschlag" if art==0 else "stuetzhand")
	sk.skeleton_updated.disconnect(messen)
	# Die seitlichen Griffrippen sind 42,8 mm breit. Beide Knöchel
	# müssen sich rechts davon befinden, auch im Gehzyklus.
	_pruefe("Griffkante",griffkante.size()==8 and griffkante.values().min()>.0214,griffkante)
	_pruefe("Schaftkontakt",stuetzabstand.size()==5 and stuetzabstand.values().max()<.03,stuetzabstand)
	_pruefe("Stuetzfinger",stuetzgriffe==8,stuetzgriffe)
	_pruefe("Radbilder",radbilder==8,radbilder)
	# Zum Schluss ein einzelner Schuss in den freien Himmel. Die Finger
	# müssen sich in der Spielzeit bewegen, auch bei fester Bildschrittweite.
	s.waehle_waffe(0)
	await _warte(7)
	var griff = s._figur._griff
	var vorher: float = griff.abzugwinkel
	var abgegeben: bool = s.feuere_auf(s.global_position+Vector3(0,42,-20))
	# feuere_auf setzt die Freigabe auf 0,9 Sekunden Echtzeit. Für die
	# gesamte Probe weiter zielen, auch bei langsamer Bildausgabe.
	s._zielt_bis = Time.get_ticks_msec()*.001+15.0
	var spitze := 0.0
	for i in 12:
		await RenderingServer.frame_post_draw
		spitze = maxf(spitze,griff.abzugwinkel)
	_pruefe("Abzugsbewegung",abgegeben and vorher<.02 and spitze>=.25 and spitze<=.35 and griff.abzugwinkel<.02,[vorher,spitze,griff.abzugwinkel])
	s._zielt_bis = 0.0
	_pruefe("Griff_in_Bewegung",kontakte==112 and maximum<.001 and schritte>50,[kontakte,maximum,schritte])
	if not bild.is_empty():
		await _nahaufnahmen(ort)


func _nahaufnahmen(ort: Vector3) -> void:
	var s = welt.spieler
	var w = s.waffe
	s.setze_auf_boden(ort)
	welt.kamera.yaw = 0.0
	for licht in [["tag",13.0,0.0],["abend",18.65,0.0],["nacht",22.5,0.0],["regen",13.0,1.0]]:
		welt.wetter.stunde = licht[1]
		welt.wetter.regen = licht[2]
		welt.wetter._regen_ziel = licht[2]
		welt.wetter._stelle()
		for art in ([0,1,2,3,4,5,6,7] if licht[0]=="tag" else [5]):
			s.waehle_waffe(art)
			s._zielt_bis = Time.get_ticks_msec()*.001+12.0
			await _warte(10)
			var hand: Vector3 = w.griffmitte()
			var seite: Vector3 = w.global_basis.x.normalized()
			var richtung: Vector3 = -w.global_basis.z.normalized()
			var abstand: float = [.60,.97,1.32,1.23,1.57,1.23,.69,.60][art]
			var mitte := hand+richtung*([.07,.10,.155,.095,.25,.155,.105,.07][art] as float)+Vector3.UP*.046
			_blick(mitte+seite*abstand+richtung*abstand*.36+Vector3.UP*.12,mitte,31)
			await _foto("%s_%d"%[licht[0],art])
			if art==0:
				_blick(mitte-seite*.65+richtung*.31+Vector3.UP*.07,mitte,31)
				await _foto("pistole_links")
			if art==5:
				_blick(hand-seite*2.15+richtung*1.25+Vector3.UP*.39,hand,38)
				await _foto("%s_links"%licht[0])
	s._zielt_bis = 0.0
