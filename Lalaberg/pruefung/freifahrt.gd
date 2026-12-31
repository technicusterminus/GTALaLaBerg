extends Node
## Kurze echte Fahrabschnitte. Ortswechsel, Aufwärmen und Bildspeicherung
## liegen außerhalb der Messfenster. Keine festgesetzte Bildrate verwenden.
const Kurs:=preload("res://linie/kurs.gd")
const NAMEN:=["Moosrain","Westwerk","Torberg","Nordstrasse","Auen","See","Eisenried","Schichttor"]
var w
var bilder:=""
var leer:=false
var fehler:=0
var anzahl:=0
var bilderzahl:=0
var dauer:=0

func pruefe(titel:String,ok:bool) -> void:
	anzahl+=1
	if not ok: fehler+=1
	print("STADT ",titel," ok=",ok)

func _bild(name:String) -> void:
	if bilder.is_empty(): return
	await RenderingServer.frame_post_draw
	var foto:=get_viewport().get_texture().get_image()
	pruefe("Bild "+name,foto.save_png(bilder+("Vor_" if leer else "Frei_")+name+".png")==OK)

func _startort(i:int) -> Transform3D:
	var p:=Vector3(16,0.205,-2.30)
	var dir:=Vector3.RIGHT
	if i==1 or i==2:
		p=Vector3(-1052 if i==1 else -1708,0.205,-8.56)
		dir=Vector3.LEFT
	elif i>=3:
		var s:float=[0,0,0,199,2040,2650,4654,4914][i]
		p=Vector3(Kurs.achse(s)+2.42,0.205,-6.14-s)
		dir=Vector3(Kurs.achse(s+60)-Kurs.achse(s),0,-60).normalized()
	return Transform3D(Basis.looking_at(dir),p)

func _abschnitt(i:int) -> void:
	var start:=_startort(i)
	var auto:VehicleBody3D=w.frei.wagen
	w.frei.neu()
	auto.global_transform=start
	auto.reset_physics_interpolation()
	w.figuren[0].position=start.origin+Vector3.UP
	w.frei.einsteigen()
	w._bild()
	for j in 35: await get_tree().physics_frame
	Input.action_press("gas",0.85)
	for j in 104: await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	var t:=Time.get_ticks_usec()
	var vorher:=t
	var reihe:=PackedInt32Array()
	var anfang:=auto.position
	while vorher-t<3200000:
		await RenderingServer.frame_post_draw
		var jetzt:=Time.get_ticks_usec()
		reihe.append(jetzt-vorher)
		vorher=jetzt
		if w.frei.kmh()>51: Input.action_press("gas",0.12)
	Input.action_release("gas")
	bilderzahl+=reihe.size()
	dauer+=vorher-t
	reihe.sort()
	var weg:=anfang.distance_to(auto.position)
	print("MESSUNG %s fps=%.2f p95_ms=%.2f weg=%.1f kmh=%d" % [NAMEN[i],reihe.size()*1e6/(vorher-t),reihe[int(0.95*reihe.size())]/1000.0,weg,w.frei.kmh()])
	pruefe(NAMEN[i]+" fährt",weg>25 and w.frei.kmh()>20)
	if not leer:
		var leute=w.alltag
		print("UMFELD ",NAMEN[i]," Autos ",w.autos.bewegt," Fuß ",leute.gehende," Rad ",leute.fahrende," Gespräch ",leute.gespraeche)
		pruefe(NAMEN[i]+" belebt",w.autos.bewegt>0 and leute.gehende>0 and leute.fahrende>0)
	await _bild(NAMEN[i])

func _nahbild(name:String,auge:Vector3,ziel:Vector3) -> void:
	# Die Fahrkamera bleibt an der Physik des Wagens. Ein eigenes Objekt
	# verhindert, dass die Interpolation den Bildausschnitt zurückzieht.
	var nah:=Camera3D.new()
	nah.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	nah.fov=49.0
	add_child(nah)
	nah.global_transform=Transform3D(Basis.IDENTITY,auge).looking_at(ziel)
	nah.make_current()
	await RenderingServer.frame_post_draw
	pruefe("Blick "+name,get_viewport().get_camera_3d()==nah and nah.is_position_in_frustum(ziel))
	await _bild(name)
	w.kamera.make_current()
	nah.queue_free()

func _strassenblick(i:int) -> void:
	var auswahl=w.alltag
	var p:Vector3=w.frei.wagen.position
	var dist:=INF
	var rad:Node3D
	for r in auswahl.touren:
		var m:Node3D=r.modell
		var d:=m.position.distance_to(p)
		if d<dist and r.tempo>1.5:
			rad=m
			dist=d
	if rad:
		var rechts:=rad.basis.x
		var nah:=rad.position+Vector3.UP*0.94
		await _nahbild("Rad_"+NAMEN[i],nah-rad.basis.z*3.35-rechts*2.7+Vector3.UP*0.43,nah)
	dist=INF
	var person:Node3D
	for g in auswahl.wege:
		var m:Node3D=g.modell
		var d:=m.position.distance_to(p)-(13 if g.partner!=null else 0)
		if d<dist:
			person=m
			dist=d
	if person:
		var nah:=person.position+Vector3.UP*0.88
		var seite:=person.basis.x
		if seite.dot(p-nah)<0: seite=-seite
		await _nahbild("Leute_"+NAMEN[i],nah-person.basis.z*2.73+seite*2.56+Vector3.UP*0.34,nah)

func start(welt:Node3D) -> void:
	w=welt
	var args:=OS.get_cmdline_user_args()
	leer="--leer" in args
	for arg in args:
		if arg.begins_with("--bilder="): bilder=arg.trim_prefix("--bilder=")
	pruefe("Maus frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	# Die Engine entfernt --audio-driver aus den an das Projekt gereichten
	# Argumenten. Zusätzlich zum stummen Treiber den Hauptbus stumm schalten.
	AudioServer.set_bus_mute(0,true)
	pruefe("Stumm",AudioServer.is_bus_mute(0))
	pruefe("Getrennter Stand",w.konto.ends_with("_probe.json"))
	await RenderingServer.frame_post_draw
	if not leer:
		pruefe("Küche frei",not w.alltag.visible and not w.autos.visible)
		pruefe("Abstand und Anfahren",w.autos.bremsprobe())
	w.raeume[0]=w.BUS
	for i in NAMEN.size():
		await _abschnitt(i)
		if not leer and "--nahbilder" in args:
			w.hud.hide()
			await _strassenblick(i)
			w.hud.show()
	if not leer:
		var zeit:float=w.alltag.zeit
		var radort:Vector3=w.alltag.touren[0].modell.position
		w.buch=true
		for i in 17: await get_tree().physics_frame
		pruefe("Buch stoppt Verkehr",zeit==w.alltag.zeit and radort==w.alltag.touren[0].modell.position)
		w.buch=false
		for i in 17: await get_tree().physics_frame
		pruefe("Verkehr läuft weiter",zeit<w.alltag.zeit)
		var knoten:int=w.alltag.get_child_count()
		w.neu()
		pruefe("Küche ohne Doppelgänger",not w.autos.visible and not w.alltag.visible and w.alltag.get_child_count()==knoten)
	print("MESSUNG Gesamt fps=%.2f bilder=%d zeit=%.2f" % [bilderzahl*1e6/dauer,bilderzahl,dauer*0.000001])
	print("STADT ENDE pruefungen=",anzahl," fehler=",fehler)
	get_tree().quit(0 if fehler==0 else 1)
