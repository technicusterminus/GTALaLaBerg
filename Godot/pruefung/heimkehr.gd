extends "res://pruefung/hausweg.gd"
## Lebenszyklus der 102 im echten Stadtsektor, ausschließlich im flüchtigen Testkonto.
var h
var s
var konto
var lauf

func pruefen(name_test:String, ok:bool, wert:Variant) -> void:
	print("HEIM ",name_test," ",ok," ",wert)
	if not ok:fehler+=1

func _lauf():
	var args:=OS.get_cmdline_user_args()
	konto=root.get_node("Konto")
	if not "--testkonto" in args or not konto._pfad.is_empty():
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="):bild=a.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt=current_scene
	welt.drehbuch.automatisch=false
	while welt.auto==null:await physics_frame
	s=welt.spieler
	welt.hud.hide()
	welt.karte.hide()
	welt.add_child(k)
	k.far=2400
	k.near=0.045
	k.fov=69
	k.global_position=T*Vector3(0,1.6,8)
	welt.stadt.fokus=k
	k.make_current()
	for i in 800:
		await physics_frame
		if i>200 and welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty():break
	h=welt.innen.zuhause
	var serien:=0
	var teile:=0
	for m in h.find_children("*","MultiMeshInstance3D",true,false):
		if m.material_override is StandardMaterial3D:
			serien+=1
			teile+=m.multimesh.instance_count
	if not "--vorher" in args:pruefen("Serien",teile-serien>=50,[teile,serien])
	if not bild.is_empty():
		for lage in [["",15.5,0.0],["Abend",19.3,0.0],["Nacht",23.0,0.0],["Regen",12.0,1.0]]:
			wetter(lage[1],lage[2])
			await warte(16)
			await foto(BLICKE[0],lage[0])
			if not "--vorher" in args and lage[0] in ["","Nacht"]:
				pruefen("Eingangslicht"+lage[0],h.hauslicht.is_visible_in_tree()==(lage[0]=="Nacht"),h.hauslicht.light_energy)
			await foto(BLICKE[9],lage[0])
			await foto(["Schrank",Vector3(0.82,-1.34,1.28),Vector3(1.09,-1.83,-2.1)],lage[0])
	wetter(15.5,0)
	k.clear_current()
	welt.kamera.aktivieren()
	welt._fokus_auf(s)
	welt.kino_modus(false)
	lauf=load("res://pruefung/hauslauf.gd").new()
	lauf.h=h
	lauf.w=welt
	lauf.figur=s
	if not "--vorher" in args:await pruefe_heimkehr()
	await warte(30)
	print("HEIM Ende Fehler=",fehler)
	quit(0 if fehler==0 else 1)

func ort() -> Vector3:
	return h.to_local(s.global_position)

func ankunft() -> bool:
	for i in 480:
		await physics_frame
		if i>=35 and not s._warte_boden and s.is_on_floor():return true
	return false

func rueckkehr() -> bool:
	welt.kamera.yaw=1.88843
	welt.kamera.folge_yaw=NAN
	s.setze_auf_boden(T*Vector3(1.13,0,7.83))
	if not await ankunft():return false
	if not await lauf._weg(Vector2(1.13,4.11)):return false
	await warte(8)
	return h.aktiv and welt.innen.ort==0 and welt.kamera._kamera.near<0.1 and is_equal_approx(welt.kamera._arm.spring_length,1.47) and absf(ort().y)<0.12

func geschlossen() -> bool:
	for i in 2:
		if absf(h.fluegel[i].rotation.y)>0.001 or h.sperren[i].disabled:return false
	return not h.aktiv and not h.nah.visible and h.nah.process_mode==Node.PROCESS_MODE_DISABLED

func verlegt(ziel:Vector3) -> bool:
	var boden:=await ankunft()
	var delta:Vector3=s.global_position-ziel
	return boden and Vector2(delta.x,delta.z).length()<15 and geschlossen() and welt.innen.ort==0 and welt.kamera._kamera.near>0.4 and is_equal_approx(welt.kamera._arm.spring_length,4.5) and welt.polizei.hole_sterne()==0

func pruefe_heimkehr() -> void:
	var probe:="user://heimkehr_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	konto._pfad=probe
	konto.gutschrift(800)
	pruefen("Eingang",await rueckkehr(),ort())
	var weg:=[Vector2(0.69,4.02),Vector2(0,3.28),Vector2(0,-1.34),Vector2(1.81,-1.36),Vector2(1.81,4.39)]
	var unten:bool=await lauf._folge(weg)
	pruefen("Kellertreppe",unten and absf(ort().y+2.88)<0.12,ort())
	var gang:=[Vector2(0.63,4.31),Vector2(0.63,-1.10),Vector2(1.43,-1.28)]
	var gang_frei:bool=await lauf._folge(gang)
	pruefen("Hantel",gang_frei and not lauf.sprung and lauf.groesster_schritt<0.25,[ort(),lauf.groesster_schritt])
	if not bild.is_empty():
		welt.hud.hide()
		await foto(["Front",Vector3(0.49,-1.42,-0.65),Vector3(1.12,-1.73,-1.99)],"")
		var deckend:=true
		var teile:=0
		for m in s._figur.find_children("*","GeometryInstance3D",true,false):
			teile+=1
			if m.transparency!=0.0:deckend=false
		pruefen("Fotokamera",deckend and teile>0,teile)
		k.clear_current()
		welt.kamera.aktivieren()
	var q:=PhysicsRayQueryParameters3D.create(T*Vector3(1.43,-1.55,-1.53),T*Vector3(1.43,-1.55,-2.61),1,[s.get_rid()])
	var raum=s.get_world_3d().direct_space_state
	pruefen("Zu",not h.geheim and not raum.intersect_ray(q).is_empty(),h.fluegel[2].position)
	welt.innen.wechsle(s)
	await warte(7)
	pruefen("Führung",h.geheim and not h.sperren[2].disabled and not raum.intersect_ray(q).is_empty(),h.fluegel[2].position)
	await warte(38)
	pruefen("Offen",h.sperren[2].disabled and raum.intersect_ray(q).is_empty(),h.fluegel[2].position)
	if not bild.is_empty():
		await foto(["Offen",Vector3(0.49,-1.42,-0.65),Vector3(1.12,-1.73,-1.99)],"")
		k.clear_current()
		welt.kamera.aktivieren()
	var drin:bool=await lauf._weg(Vector2(1.43,-3.65))
	for art in [1,2]:konto.gib_waffe(art)
	s.waffe.magazin.fill(0)
	welt.innen.wechsle(s)
	var voll:=true
	for i in s.waffe.magazin.size():
		if s.waffe.magazin[i]!=s.waffe.kapazitaet(i):voll=false
	pruefen("Vorrat",drin and voll and s.waffe.magazin[1]==45 and s.waffe.magazin[2]==9,s.waffe.magazin)
	if not bild.is_empty():
		await foto(["Kammer",Vector3(0.12,-1.36,-2.26),Vector3(-0.15,-1.58,-5.04)],"")
		k.clear_current()
		welt.kamera.aktivieren()
	gang.reverse()
	weg.reverse()
	var zurueck:bool=await lauf._folge(gang+weg+[Vector2(1.76,4.41),Vector2(1.81,1.5)])
	await warte(12)
	pruefen("Treppe",zurueck and ort().y>1.1 and ort().y<1.9,ort())
	konto.speichere()
	konto._lade("")
	var frisch:bool=not konto.hole_flag(h.FUND,false)
	konto._lade(probe)
	pruefen("Laden",frisch and konto.hole_flag(h.FUND,false)==true and konto.geld()==800,konto.geld())
	var stadt=welt.stadt
	var sektor=h.get_parent()
	var id:int=sektor.get_instance_id()
	pruefen("VorAbfahrt",await lauf._folge([Vector2(1.81,4.37),Vector2(1.13,5.15)]) and h.sperren[0].disabled,ort())
	s.setze_auf_boden(Vector3(400,0,-100))
	var boden:=await ankunft()
	await warte(36)
	pruefen("Stadtwechsel",boden and geschlossen() and not sektor.visible and s.global_position.distance_to(h.global_position)>1750,[s.global_position,sektor.visible])
	pruefen("Heimweg",await rueckkehr() and sektor.visible and id==h.get_parent().get_instance_id(),ort())
	# Das Bodenpaket hält diesen Sektor normalerweise im Speicher. Zusätzlich
	# die Wiederherstellung nach echtem Abbau der Einrichtung getrennt prüfen.
	h.queue_free()
	await process_frame
	await process_frame
	welt.innen.sektor_bereit("S_N4_N1")
	h=welt.innen.zuhause
	lauf.h=h
	welt.innen.sektor_bereit("S_N4_N1")
	await warte(12)
	var anzahl:=0
	for kind in sektor.get_children():
		if kind.get_script()==h.get_script():anzahl+=1
	pruefen("Neuaufbau",anzahl==1 and h==welt.innen.zuhause and h.tiere.size()==4 and h.geheim and h.sperren[2].disabled and raum.intersect_ray(q).is_empty(),[anzahl,h.tiere.size(),h.geheim])
	var klinik:int=s.krankenhausbesuche
	var geld:int=konto.geld()
	welt.polizei.setze_sterne(1)
	s.verletze(150.0,Vector3.ZERO,load("res://scripts/schaden.gd").Art.STURZ)
	var da:=await verlegt(s.KLINIKUM)
	pruefen("Klinik",da and s.krankenhausbesuche==klinik+1 and s.leben==100 and konto.geld()==geld-mini(500,geld/4),[s.global_position,konto.geld(),s.leben])
	pruefen("NachKlinik",await rueckkehr(),ort())
	geld=konto.geld()
	var zugriff:int=welt.polizei.festnahmen
	welt.polizei.setze_sterne(3)
	var beamter=load("res://scripts/polizist.gd").new()
	beamter.polizei=welt.polizei
	welt.add_child(beamter)
	beamter.global_position=s.global_position+h.global_basis.z*1.12+Vector3.UP*0.06
	var griff:=false
	for i in 300:
		await physics_frame
		if welt.polizei.festnahmen>zugriff:break
		if is_instance_valid(beamter) and beamter._griff>0:griff=true
	da=await verlegt(welt.polizei.INSPEKTION)
	pruefen("Festnahme",griff and da and welt.polizei.festnahmen==zugriff+1 and konto.geld()==geld-100-geld/10,[s.global_position,konto.geld(),griff])
	pruefen("NachInspektion",await rueckkehr() and h.geheim and h.aktiv and not lauf.sprung,ort())
	if not bild.is_empty():
		welt.hud.hide()
		await foto(["Heimkehr",Vector3(1.13,1.58,6.37),Vector3(0.9,1.12,3.55)],"")
		k.clear_current()
		welt.kamera.aktivieren()
	konto._pfad=""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(probe))
