extends SceneTree
var w
var feld
var heli
var bild := ""
var fehler := 0
func _initialize():
	call_deferred("_lauf")

func warte(n:int):
	for i in n:
		await physics_frame

func foto(n:String):
	if bild=="" or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(bild+n+".png")

func pruefe(n:String,ok:bool,wert):
	print("FLUG ",n," ", "ok " if ok else "FEHLT ",wert)
	if not ok: fehler+=1

func _lauf():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="): bild=arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w=current_scene
	w.drehbuch.automatisch=false
	while w.auto==null: await physics_frame
	feld=w.get_node_or_null("Fuchstal")
	if feld==null or not "flugzeuge" in feld:
		await warte(160)
		await foto("vor")
		for n in ["Piste","Flugzeuge","Einstieg","Stand","Start","Kurve","Kurse","Tore","Landung","Absprung","Lenken","Fuß"]:
			pruefe(n,false,"kein Flugschulanschluss")
		quit(1)
		return
	while not feld.bereit: await physics_frame
	await warte(150)
	var p=w.aktuelles_sonder
	pruefe("Piste",is_finite(feld.hoehe(feld.START)),feld.hoehe(feld.START))
	pruefe("Flugzeuge",feld.flugzeuge.size()>=2 and feld.flugzeuge[0].typ!=feld.flugzeuge[1].typ,feld.flugzeuge.size())
	for fahrzeug in feld.get_children():
		if fahrzeug.is_in_group("sonderfahrzeug") and fahrzeug.art==fahrzeug.Art.HUBSCHRAUBER:
			heli=fahrzeug
			break
	pruefe("Schulheli",is_instance_valid(heli) and heli.flugschule==feld.kurs,heli)
	if heli==null or feld.flugzeuge.size()<2:
		quit(1)
		return
	pruefe("Klinikheli frei",is_instance_valid(w.hubschrauber) and not w.hubschrauber.gesperrt_fuer_spieler() and w.hubschrauber.sperrtext().is_empty(),w.hubschrauber)
	pruefe("Prüfkonto",feld.kurs.datei.is_empty() and feld.kurs.anzahl_bestanden()==0,feld.kurs.datei)
	if not feld.kurs.datei.is_empty():
		quit(1)
		return
	var blau=feld.flugzeuge[1]
	pruefe("Schulflugzeug",p==feld.flugzeuge[0] and p.steuerungstext()=="Falkenrot" and not p.gesperrt_fuer_spieler(),p.steuerungstext())
	pruefe("Sperren",blau.gesperrt_fuer_spieler() and heli.gesperrt_fuer_spieler() and blau.sperrtext().contains("0/3") and heli.sperrtext().contains("Falkenrot"),[blau.sperrtext(),heli.sperrtext()])
	# Alte Bestwerte einlesen, ohne auf ein echtes Spielkonto zuzugreifen.
	var leer=feld.kurs.best
	feld.kurs.best=ConfigFile.new()
	for nr in [1,3]:
		feld.kurs.best.set_value("punkte",str(nr),500)
	pruefe("Altstand 2/3",feld.kurs.anzahl_bestanden()==2 and blau.gesperrt_fuer_spieler() and heli.gesperrt_fuer_spieler(),heli.sperrtext())
	feld.kurs.best.set_value("punkte","2",240)
	pruefe("Altstand 3/3",feld.kurs.bestanden() and not blau.gesperrt_fuer_spieler() and not heli.gesperrt_fuer_spieler(),feld.kurs.anzahl_bestanden())
	feld.kurs.best=leer
	await foto("piste")
	var k=Camera3D.new()
	w.add_child(k)
	k.make_current()
	k.position=p.global_position+Vector3(10,4,9)
	k.look_at(p.global_position+Vector3.UP)
	await warte(8)
	await foto("maschine")
	k.queue_free()
	w.kamera.aktivieren()
	w._aussteigen()
	await warte(30)
	var frei:bool=w.spieler.visible and not p.hat_fahrer()
	var zu_fuss:Vector3=w.spieler.global_position
	for gesperrt in [blau,heli]:
		w.spieler.global_position=gesperrt.global_position+gesperrt.rechts()*5.8+Vector3.UP*0.1
		w._einsteigen()
		pruefe("Einstieg verweigert",w.aktuelles_sonder==null and not gesperrt.hat_fahrer() and w.spieler.visible,gesperrt.sperrtext())
	w.spieler.global_position=zu_fuss
	w._einsteigen()
	await warte(10)
	pruefe("Einstieg",frei and w.aktuelles_sonder==p and not p.gesperrt_fuer_spieler(),frei)
	Input.action_press("springen")
	await warte(120)
	pruefe("Stand",p.hoehe<0.2 and Input.is_action_pressed("springen"),p.hoehe)
	Input.action_release("springen")
	feld.kurs.start(1)
	Input.action_press("springen")
	Input.action_press("vorwaerts")
	for i in 5:
		await warte(102)
		print("FLUG Steigen ",[p.tempo,p.hoehe,p.fliegt,p._sinkflug,Input.is_action_pressed("springen")])
	pruefe("Start",p.hoehe>5,p.hoehe)
	await foto("flug")
	var a:float=p._gier
	Input.action_press("rechts")
	await warte(65)
	Input.action_release("rechts")
	pruefe("Kurve",absf(a-p._gier)>deg_to_rad(10),rad_to_deg(a-p._gier))
	pruefe("Kurse",feld.kurs.NAMEN.size()-1>=3,feld.kurs.NAMEN.size()-1)
	pruefe("Tore",feld.kurs.treffer>0 and not feld.kurs.durchquert(Vector3(-2,25,0),Vector3(2,25,0),Vector3.ZERO,Vector3.RIGHT,15),feld.kurs.treffer)
	Input.action_release("springen")
	Input.action_release("vorwaerts")
	await foto("kurve")
	var taste:=InputEventAction.new()
	taste.action="einsteigen"
	taste.pressed=true
	w._unhandled_input(taste)
	await warte(49)
	var fall:float=w.spieler.velocity.y
	Input.action_press("springen")
	await warte(45)
	Input.action_release("springen")
	var offen:bool=feld.schirm.offen and w.spieler.velocity.y>fall+1.5
	pruefe("Absprung",offen,[fall,w.spieler.velocity.y])
	await foto("schirm")
	var vor:float=feld.schirm.winkel
	Input.action_press("rechts")
	await warte(38)
	Input.action_release("rechts")
	pruefe("Lenken",absf(vor-feld.schirm.winkel)>0.1,feld.schirm.winkel-vor)
	for i in 1150:
		if not feld.schirm.aktiv:break
		await physics_frame
	await warte(15)
	pruefe("Fuß",not feld.schirm.aktiv and w.spieler.kann_interagieren() and w.spieler.is_on_floor(),w.spieler.global_position)
	await foto("land")
	var reset:=InputEventKey.new()
	reset.pressed=true
	reset.keycode=KEY_R
	w._unhandled_input(reset)
	pruefe("Rückflug",w.aktuelles_sonder==p and not feld.schirm.aktiv,feld.rueckflug)
	feld.kurs.start(3)
	await warte(45)
	Input.action_press("rueckwaerts")
	await warte(600)
	Input.action_release("rueckwaerts")
	pruefe("Landung",p.hoehe<0.3 and p.tempo<1 and not p.kaputt and feld.kurs.ergebnis.contains("Punkte"),[p.hoehe,p.tempo,feld.kurs.landepunkt,p.landestoss,feld.kurs.ergebnis])
	pruefe("Ziellandung anerkannt",feld.kurs.erledigt(3) and not feld.kurs.erledigt(2) and blau.gesperrt_fuer_spieler() and heli.gesperrt_fuer_spieler(),feld.kurs.anzahl_bestanden())
	await foto("ziel")
	if "--alle-kurse" in OS.get_cmdline_user_args():
		await alle_kurse()
	print("FLUG Ende Fehler=",fehler)
	quit(0 if fehler==0 else 1)

func alle_kurse():
	var blau=feld.flugzeuge[1]
	# Die letzten Kurse auf dem Schulflugzeug fliegen. Erst danach
	# beide Belohnungen regulär besteigen und den Hochdecker erneut prüfen.
	await fliege_kurse(feld.flugzeuge[0])
	pruefe("Freigabe",feld.kurs.bestanden() and feld.kurs.anzahl_bestanden()==3 and not heli.gesperrt_fuer_spieler() and not blau.gesperrt_fuer_spieler() and heli.sperrtext().is_empty() and blau.sperrtext().is_empty(),feld.kurs.ergebnis)
	feld.kurs.start(0)
	w._aussteigen()
	w.spieler.global_position=heli.global_position+heli.rechts()*4.5+Vector3.UP*0.1
	await warte(10)
	w._einsteigen()
	await warte(8)
	pruefe("Einstieg Schulheli",w.aktuelles_sonder==heli and heli.hat_fahrer(),w.aktuelles_sonder)
	if w.aktuelles_sonder==heli:
		w._aussteigen()
	w.spieler.global_position=blau.global_position+blau.rechts()*5.8+Vector3.UP*0.1
	await warte(10)
	w._einsteigen()
	await warte(8)
	pruefe("Hochdecker",w.aktuelles_sonder==blau,blau.steuerungstext())
	if w.aktuelles_sonder!=blau:return
	await fliege_kurse(blau)
	pruefe("Wiederholung",feld.kurs.anzahl_bestanden()==3 and not heli.gesperrt_fuer_spieler(),feld.kurs.anzahl_bestanden())

func fliege_kurse(flieger):
	for nr in [1,2]:
		var taste:=InputEventKey.new()
		taste.pressed=true
		taste.keycode=KEY_1 if nr==1 else KEY_2
		w._unhandled_input(taste)
		pruefe("Tastaturwahl",feld.kurs.uebung and feld.kurs.aktiv==nr,feld.kurs.aktiv)
		for i in 3200:
			if not feld.kurs.uebung:break
			var ziel:Vector3=feld.kurs.ziel(feld.kurs.treffer)
			var delta:Vector3=ziel-flieger.position_jetzt()
			var seite:=atan2(delta.dot(flieger.rechts()),delta.dot(flieger.vorwaerts()))
			var ausschlag:=clampf(4.0*seite-flieger._roll*0.36,-1.0,1.0)
			Input.action_press("vorwaerts",1.0 if flieger.tempo<32 else 0.2)
			if flieger.hoehe<minf(65.0,12.0+feld.kurs.WEGE[nr][feld.kurs.treffer].y):
				Input.action_press("springen")
			else:Input.action_release("springen")
			Input.action_release("links")
			Input.action_release("rechts")
			if absf(ausschlag)>0.01:Input.action_press("rechts" if ausschlag>0 else "links",absf(ausschlag))
			await physics_frame
		for aktion in ["springen","vorwaerts","links","rechts"]:Input.action_release(aktion)
		pruefe("Kursabschluss",feld.kurs.treffer==feld.kurs.WEGE[nr].size() and feld.kurs.ergebnis.contains("Punkte"),[nr,feld.kurs.treffer,feld.kurs.ergebnis])
		if nr==1 and flieger.typ==0:
			pruefe("Zwei verschiedene Erfolge",feld.kurs.anzahl_bestanden()==2 and feld.flugzeuge[1].gesperrt_fuer_spieler() and heli.gesperrt_fuer_spieler(),heli.sperrtext())
		await foto(("kurs" if flieger.typ==1 else "schule")+str(nr))
