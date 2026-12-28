extends "res://pruefung/hausweg.gd"
## Prüfung der Bürgerinitiative am Fliederweg im echten Stadtsektor.
func blick(titel:String,ort:Vector3,ziel:Vector3):
	k.global_position=ort
	k.look_at(ziel)
	k.make_current()
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(bild+titel+".png")!=OK:fehler+=1
	print("RUHE Bild ",titel)

func _lauf():
	var args:=OS.get_cmdline_user_args()
	if not "--testkonto" in args:
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="):bild=a.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt=current_scene
	welt.drehbuch.automatisch=false
	while welt.auto==null:await physics_frame
	welt.hud.hide()
	welt.karte.hide()
	welt.add_child(k)
	k.fov=65
	k.near=0.07
	k.far=2400
	k.global_position=Vector3(-1178,22,-522)
	welt.stadt.fokus=k
	k.make_current()
	for i in 800:
		await physics_frame
		if i>200 and welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty():break
	wetter(15.5,0)
	await warte(40)
	var a=welt.auto
	var r=welt.innen.ruhe
	var konto=root.get_node("Konto")
	var start:int=konto.geld()
	var wagen:=Vector3(-1182.3,21.26,-550.05)
	a.global_position=wagen
	a.rotation.y=-PI/2
	a.angular_velocity=Vector3.ZERO
	a.linear_velocity=Vector3.ZERO
	welt._steige_ein(a)
	welt.kamera.yaw=-PI/2
	welt.kamera.folge_yaw=NAN
	await warte(80)
	probe("Besetzung",is_instance_valid(r.chor) and r.chor.leute.size()==3 and r.chor.plakate.size()==3,a.global_position)
	if not is_instance_valid(r.chor):
		quit(1)
		return
	await blick("Strasse",Vector3(-1187,23.1,-547.6),r.ORT+Vector3.UP*1.35)
	await gruppe("Start")
	r.sperre=0
	await hupe(false,true)
	probe("Echo",r.hupen==0,r.hupen)
	welt.karte.menue_offen=true
	await hupe()
	welt.karte.menue_offen=false
	probe("Menue",r.hupen==0,r.hupen)
	await hupe()
	probe("Auftakt",r.phase=="ansage" and r.hupen==1,r.phase)
	await hupe()
	await hupe(true)
	probe("Verhupt",r.phase=="fehler",r.phase)
	await gruppe("Einspruch")
	await warte(160)
	probe("Neustart",r.phase=="ansage" and r.anzahl==0,r.phase)
	await warte(370)
	probe("Frist",r.phase=="fehler",r.phase)
	await warte(155)
	for durchgang in 2:
		if durchgang>0:await hupe()
		for i in 3:
			probe("Runde"+str(i),r.phase=="ansage" and r.runde==i,[r.phase,r.runde])
			if i==1 and durchgang==0:await gruppe("Runde")
			for j in r.FOLGE[i]:await hupe(j%2==1)
			await warte(48)
			if i<2:
				probe("Weiter",r.phase=="treffer",r.phase)
				await warte(97)
			else:
				probe("Preis",r.phase=="sieg" and konto.geld()==start+73 and r.bezahlt==(durchgang==0),[r.phase,konto.geld()])
				if durchgang==0:
					await gruppe("Preis")
					await warte(456)
	r._phase("warten",0)
	await hupe()
	a.global_position=wagen+Vector3.LEFT*22
	await warte(28)
	probe("Weg",r.phase=="warten" and not r._karte.visible,r.phase)
	await hupe()
	probe("NormaleHupe",r.phase=="warten",r.hupen)
	a.global_position=wagen
	await warte(40)
	await hupe()
	probe("NeueRunde",r.phase=="ansage",r.phase)
	welt.aussteigen_erzwingen()
	await warte(45)
	probe("Ausstieg",r.phase=="warten" and not r._karte.visible,r.phase)
	welt.spieler.setze_auf_boden(Vector3(-1672.1,0,145.3))
	await warte(42)
	probe("Abbau",not is_instance_valid(r.chor),r.phase)
	print("RUHE Ende Fehler=",fehler)
	quit(0 if fehler==0 else 1)

func probe(titel:String,ok:bool,wert:Variant):
	print("RUHE ",titel," ok=",ok," ",wert)
	if not ok:fehler+=1

func hupe(pad:=false,echo:=false):
	if pad:
		var j:=InputEventJoypadButton.new()
		j.button_index=JOY_BUTTON_LEFT_STICK
		j.pressed=true
		Input.parse_input_event(j)
		await warte(2)
		j=j.duplicate()
		j.pressed=false
		Input.parse_input_event(j)
	else:
		var t:=InputEventKey.new()
		t.physical_keycode=KEY_H
		t.pressed=true
		t.echo=echo
		Input.parse_input_event(t)
		await warte(2)
		t=t.duplicate()
		t.pressed=false
		t.echo=false
		Input.parse_input_event(t)
	await warte(13)

func gruppe(titel:String):
	var ort:Vector3=welt.innen.ruhe.ORT
	await blick(titel,ort+Vector3(-6.3,1.56,0),ort+Vector3.UP*1.43)
