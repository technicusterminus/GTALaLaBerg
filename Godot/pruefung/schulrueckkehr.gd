extends "res://pruefung/schulweg.gd"
## Rückkehr nach echten Klinik- und Polizeiereignissen. Nur die lange
## Anreise wird übersprungen. Vom Hof aus läuft die normale Spielfigur.

var s
var konto
var proben:=0

func _probe(titel:String,ok:bool,wert:Variant) -> bool:
	proben+=1
	if not ok:fehler+=1
	print("SCHULRUECK ",titel," ok=",ok," ",wert)
	return ok

func _lauf():
	var args:=OS.get_cmdline_user_args()
	konto=root.get_node("Konto")
	if not _probe("testkonto","--testkonto" in args and konto._pfad.is_empty(),konto._pruefung):
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="):bild=a.trim_prefix("--bild=")
	# Auch bei einem fehlenden Sektor oder einer unterbrochenen Ladung beenden.
	create_timer(125.0,true,false,true).timeout.connect(func():
		print("SCHULRUECK Zeitgrenze ok=false")
		quit(1))
	if change_scene_to_file("res://szenen/welt.tscn")!=OK:
		quit(1)
		return
	await scene_changed
	welt=current_scene
	welt.drehbuch.automatisch=false
	while welt.auto==null:await physics_frame
	s=welt.spieler
	welt.kino_modus(false)
	welt.hud.hide()
	welt.karte.hide()
	welt.add_child(k)
	k.global_position=LAGE*HOF[0]
	k.look_at(LAGE*HOF[1])
	k.make_current()
	welt.stadt.fokus=k
	welt.wetter.minuten_je_sekunde=0
	_wetter(14,0)
	for i in 850:
		await physics_frame
		if i>220 and welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty():break
	k.clear_current()
	welt.kamera.aktivieren()
	welt._fokus_auf(s)
	konto.gutschrift(800)
	var fertig:=await _besuch()
	_probe("vollstaendig",fertig,proben)
	print("SCHULRUECK Ende Proben=",proben," Fehler=",fehler)
	quit(0 if fehler==0 else 1)

func _boden() -> bool:
	for i in 480:
		await physics_frame
		if i>=40 and not s._warte_boden and s.is_on_floor():return true
	return false

func _foto(titel:String) -> void:
	if bild.is_empty():return
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	var datei:=bild+titel+".png"
	_probe("Bild_"+titel,root.get_texture().get_image().save_png(datei)==OK,datei)

func _aussen() -> bool:
	return welt.innen.ort==0 and welt.kamera._kamera.near>0.4 and is_equal_approx(welt.kamera._arm.spring_length,4.5)

func _hinein(titel:String,klasse:int) -> bool:
	# Unter dem Vordach würde der Bodenstrahl zuerst das Dach treffen.
	# Deshalb vor der Überdachung beginnen und ab hier nur gehen.
	welt.kamera.yaw=LAGE.basis.get_euler().y
	welt.kamera.folge_yaw=NAN
	welt.kamera.pitch=-0.14
	s.setze_auf_boden(LAGE*Vector3(5.27,0,4.32))
	var boden:=await _boden()
	var h=welt.innen.schule
	if not _probe(titel+"_Hof",boden and is_instance_valid(h) and _aussen(),s.global_position):return false
	var anzahl:=0
	for kind in h.get_parent().get_children():
		if kind.get_script()==h.get_script():anzahl+=1
	_probe(titel+"_Schule",anzahl==1 and h._raeume.size()==4 and h._nah.visible,[anzahl,h._raeume.size()])
	_probe(titel+"_geschlossen",h.spalt==0.0 and not h._sperren[0].disabled and not h._sperren[1].disabled,h.spalt)
	var lauf=load("res://pruefung/hauslauf.gd").new()
	lauf.h=h
	lauf.w=welt
	lauf.figur=s
	var tor:bool=await lauf._folge([Vector2(5.10,1.02),Vector2(5.10,-0.85)])
	if not _probe(titel+"_Tor",tor and h.spalt>1.17 and h._sperren[0].disabled and h._sperren[1].disabled,h.spalt):return false
	await _foto(titel+"Flur")
	var z:float=-1.70-klasse*8.62
	var da:bool=await lauf._folge([Vector2(5.1,z),Vector2(7.55,z),Vector2(11.19,z),Vector2(11.19,z-2.85)])
	var ort:Vector3=h.to_local(s.global_position)
	var nah:bool=welt.kamera._kamera.near<0.1 and is_equal_approx(welt.kamera._arm.spring_length,1.47)
	_probe(titel+"_Weg",not lauf.sprung and lauf.groesster_schritt<0.25 and lauf.innen,[lauf.zeit,lauf.groesster_schritt])
	if not _probe(titel+"_Klasse",da and nah and s.is_on_floor() and ort.distance_to(Vector3(11.19,0,z-2.85))<0.15,ort):return false
	await _foto(titel+"Klasse")
	return true

func _ankunft(titel:String,ziel:Vector3) -> void:
	var boden:=await _boden()
	var delta:Vector3=s.global_position-ziel
	var distanz:=Vector2(delta.x,delta.z).length()
	_probe(titel+"_Ziel",boden and distanz<15.0,[s.global_position,distanz])
	_probe(titel+"_Frei",welt.polizei.hole_sterne()==0 and _aussen(),[welt.polizei.hole_sterne(),welt.kamera._kamera.near,welt.kamera._arm.spring_length])
	var h=welt.innen.schule
	_probe(titel+"_Ruhe",not is_instance_valid(h) or (not h._nah.visible and h.spalt==0.0),s.global_position)

func _besuch() -> bool:
	if not await _hinein("Start",0):return false
	var besuche:int=s.krankenhausbesuche
	var geld:int=konto.geld()
	welt.polizei.setze_sterne(1)
	s.verletze(150.0,Vector3.ZERO,load("res://scripts/schaden.gd").Art.STURZ)
	await _ankunft("Klinik",s.KLINIKUM)
	_probe("Behandlung",s.krankenhausbesuche==besuche+1 and s.leben==100 and konto.geld()==geld-mini(500,geld/4),[s.leben,geld,konto.geld()])
	if not await _hinein("NachKlinik",1):return false
	geld=konto.geld()
	var zugriff:int=welt.polizei.festnahmen
	welt.polizei.setze_sterne(3)
	var beamter=load("res://scripts/polizist.gd").new()
	beamter.polizei=welt.polizei
	welt.add_child(beamter)
	beamter.global_position=s.global_position+LAGE.basis.z*1.12+Vector3.UP*0.06
	var griff:=false
	for i in 300:
		await physics_frame
		if welt.polizei.festnahmen>zugriff:break
		if is_instance_valid(beamter) and beamter._griff>0:griff=true
	await _ankunft("Inspektion",welt.polizei.INSPEKTION)
	_probe("Festnahme",griff and welt.polizei.festnahmen==zugriff+1 and konto.geld()==geld-100-geld/10,[griff,geld,konto.geld()])
	return await _hinein("NachInspektion",0)
