extends SceneTree
## Fuchstalbahn und Segelflugplatz: Trasse, Übergänge, Hin- und Rückfahrt mit F.
##   --bild=ORDNER/   Bilder ablegen     --nur=bahn|platz   Teil auswählen
var w
var b
var bild := ""
var nur := ""
var fehler := 0
var k := Camera3D.new()

func _initialize() -> void:
	call_deferred("_lauf")

func warte(n: int) -> void:
	for i in n:await physics_frame

func pruefe(n: String,ok: bool,wert = "") -> void:
	print("FTB ",n," ","ok " if ok else "FEHLT ",wert)
	if not ok:fehler+=1

func foto(n: String,von := Vector3.INF,nach := Vector3.ZERO) -> void:
	if bild=="" or DisplayServer.get_name()=="headless":return
	if von.is_finite():
		k.position=von
		k.look_at(nach)
		k.make_current()
		while b.gleis_bei(von):pass
		await warte(40)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(bild+n+".png")

func boden(p: Vector3) -> void:
	w.stadt.fokus=w.spieler
	for i in 1500:
		if b.boden_bereit(p):break
		await physics_frame
	pruefe("Boden geladen",b.boden_bereit(p),p)
	await warte(6)

func taste(aktion: String) -> void:
	var e := InputEventAction.new()
	e.action=aktion
	e.pressed=true
	w._unhandled_input(e)

func bis_halt(nr: int) -> bool:
	for i in 60*900:
		b._physics_process(1.0/60)
		if b.letztes_ziel==nr and b.offen():return true
	return false

func am_steig(nr: int) -> Vector3:
	var i := int(b.Bau.DATEN.data.halte[nr][1])
	return b.Bau.achse()[i]+b.Bau.osten(i)*b.seiten[nr]*2.9+Vector3.UP*0.7

func _bahn() -> void:
	var a: PackedVector3Array = b.Bau.achse()
	pruefe("Halte",b.namen.size()==3 and b.uebergaenge.size()==12,b.namen)
	# Alle Gleisabschnitte bauen und den Bahnkörper außerhalb der Stadt abtasten.
	b.set_process(false)
	var teile := 0
	while b.gleis_bei(a[teile]) or teile<a.size()-1:teile=mini(teile+20,a.size()-1)
	pruefe("Gleisabschnitte",b.gleise.size()==ceili((a.size()-1)/24.0),b.gleise.size())
	var schlecht := 0
	var groesste := 0.0
	for i in range(570,a.size()-1,3):
		w.sued._lade(w.sued._ecke(Vector2(a[i].x,a[i].z)))
		var d: float = a[i].y-w.sued.hoehe(Vector2(a[i].x,a[i].z))
		groesste=maxf(groesste,absf(d-0.42))
		if d< -0.05 or d>1.05:schlecht+=1
	pruefe("Gelände schließt an",schlecht==0,[schlecht,groesste])
	b.set_process(true)
	# Einstieg in Landsberg, der Zug kommt von selbst.
	w.versetze_spieler(am_steig(0))
	await boden(am_steig(0))
	w.kamera.aktivieren()
	b.strecke=b.halte[0]+4000
	b.station=1
	b.letztes_ziel=-1
	b.wartezeit=0
	b._setze_wagen()
	pruefe("Zug kommt",b.anschluss() and b.station==0,b.strecke-b.halte[0])
	b.set_physics_process(false)
	var sekunden := 0.0
	var geschlossen := false
	var gebremst := false
	while not (b.letztes_ziel==0 and b.offen()) and sekunden<90:
		b._physics_process(1.0/60)
		sekunden+=1.0/60
		geschlossen=geschlossen or b.uebergaenge[0].stellung>0.99
	pruefe("Wartezeit",sekunden<60,sekunden)
	pruefe("Schranke schließt",geschlossen)
	await warte(20)
	pruefe("Fester Bahnsteig",w.spieler.is_on_floor() and absf(w.spieler.global_position.y-am_steig(0).y)<0.8,w.spieler.global_position-am_steig(0))
	var p := a[13]
	var o: Vector3 = b.Bau.osten(13)
	await foto("1-landsberg",p+o*11+Vector3(0,4,34),p+Vector3.UP*1.5)
	await foto("1b-landsberg",p+o*3.4+Vector3(0,2.4,18),p+Vector3(0,1.6,-6))
	w.kamera.aktivieren()
	var tuer: Dictionary = {}
	for t: Dictionary in b.tueren:
		if t.sperre.disabled:tuer=t
	var wagen: Node3D = tuer.wagen
	w.spieler.global_position=wagen.to_global(Vector3(tuer.seite*2.6,0.6,tuer.z))
	taste("einsteigen")
	pruefe("Einstieg",not w.zugtuer.is_empty() and w.zug==b)
	for i in 60*45:b._physics_process(1.0/60)
	pruefe("Fahrt nach Süden",b.richtung==1 and b.tempo>8,[b.tempo,b.fahrtziel()])
	pruefe("Vorspulen möglich",b.kann_spulen())
	b.set_physics_process(true)
	var vorher: float = b.strecke
	taste("springen")
	var frist := Time.get_ticks_msec()+30000
	while b.spult and Time.get_ticks_msec()<frist:await process_frame
	pruefe("Vorgespult",not b.spult and b.strecke-vorher>3000 and b.halte[1]-b.strecke<260,b.halte[1]-b.strecke)
	await foto("2-fenster")
	b.set_physics_process(false)
	pruefe("Ankunft Geratshof",bis_halt(1) and b.bahnsteigseite==-1)
	await boden(a[int(b.Bau.DATEN.data.halte[1][1])])
	taste("einsteigen")
	await warte(30)
	pruefe("Ausstieg Geratshof",w.zugtuer.is_empty() and w.spieler.is_on_floor() and w.spieler.kann_interagieren(),w.spieler.global_position-am_steig(1))
	p=a[int(b.Bau.DATEN.data.halte[1][1])]
	await foto("3-geratshof",p+Vector3(-9,5,-38),p+Vector3(0,1,4))
	await foto("3b-geratshof-weg",p+Vector3(-3,3,-6),p+Vector3(-14,0,-24))
	w.kamera.aktivieren()
	w.spieler.global_position=b.tueren[0].wagen.global_position
	for t: Dictionary in b.tueren:
		if t.sperre.disabled:w.spieler.global_position=t.wagen.to_global(Vector3(t.seite*2.6,0.6,t.z))
	taste("einsteigen")
	pruefe("Weiterfahrt",not w.zugtuer.is_empty())
	pruefe("Ankunft Unterdießen",bis_halt(2) and b.bahnsteigseite==1)
	await boden(a[int(b.Bau.DATEN.data.halte[2][1])])
	taste("einsteigen")
	await warte(30)
	pruefe("Ausstieg Unterdießen",w.zugtuer.is_empty() and w.spieler.is_on_floor(),w.spieler.global_position-am_steig(2))
	p=a[int(b.Bau.DATEN.data.halte[2][1])]
	await foto("4-unterdiessen",p+Vector3(12,4.5,36),p+Vector3(0,1.2,0))
	await foto("4b-uebergang",a[1960]+Vector3(-14,3.5,14),a[1960]+Vector3(0,0.8,-3))
	w.kamera.aktivieren()
	for t: Dictionary in b.tueren:
		if t.sperre.disabled:w.spieler.global_position=t.wagen.to_global(Vector3(t.seite*2.6,0.6,t.z))
	taste("einsteigen")
	pruefe("Rückfahrt bis Landsberg",not w.zugtuer.is_empty() and bis_halt(1) and bis_halt(0) and b.haltestelle()=="Landsberg (Lech)")
	await boden(am_steig(0))
	taste("einsteigen")
	await warte(20)
	pruefe("Ausstieg Landsberg",w.zugtuer.is_empty() and w.spieler.is_on_floor(),w.spieler.global_position-am_steig(0))
	# Autos halten vor dem geschlossenen Übergang und räumen das Gleis.
	var u = b.uebergaenge[2]
	u.zu=true
	var auto = load("res://scripts/verkehrsauto.gd").new()
	var werte := []
	for d: float in [30.0,12.0,7.0,2.0]:
		auto._lage=u.position+u.basis.x*d
		auto.weg.ort=auto._lage
		auto._blick=-u.basis.x
		auto._rechts=u.basis.z
		werte.append(u.bremse(auto))
	u.zu=false
	werte.append(u.bremse(auto))
	auto.free()
	pruefe("Verkehr hält",werte[1]<0.6 and werte[2]==0.0 and werte[3]==1.0 and werte[4]==1.0,werte)
	if bild!="":
		for punkt: Array in [["5-schranke",34],["5b-hartmann",366],["5c-halbschranke",410],["6-damm",240],["7-stadtrand",575],["8-b17",800],["9-flur",1095]]:
			var q := a[punkt[1]]
			w.spieler.global_position=q+Vector3(6,30,0)
			w.spieler.aktiv(false)
			w.stadt.fokus=w.spieler
			b.strecke=b.gleis.get_closest_offset(q)+45
			b.tempo=10.0
			b.richtung=-1
			b.wartezeit=0
			for j in 400:
				if b.boden_bereit(q):break
				await physics_frame
			for j in 60*9:
				for x in b.uebergaenge:x.aktualisiere(1.0/60,b.strecke,19,-10.0)
			b._nah=true
			for x in b.wagen:x.visible=true
			b._setze_wagen()
			await foto(punkt[0],q+b.Bau.osten(punkt[1])*17+Vector3(0,6,-20),q+Vector3(0,1,6))
	b.set_physics_process(true)

func _platz() -> void:
	while not w.sued.bereit:
		w.versetze_spieler(w.sued.piste(100,10)+Vector3.UP)
		await warte(20)
	var s = w.sued.segelflug
	pruefe("Segelflug",s!=null and s._helfer.size()==6)
	await warte(100)
	var pi: Callable = w.sued.piste
	var hoch := Vector3.UP
	await foto("a-uebersicht",pi.call(60,-75)+hoch*24,pi.call(140,20))
	await foto("b-halle",pi.call(112,14)+hoch*4,pi.call(133,50)+hoch*2.2)
	await foto("c-stueberl",pi.call(168,30)+hoch*2.6,pi.call(177,46)+hoch*1.6)
	await foto("d-start",pi.call(104,-22)+hoch*2.4,pi.call(121,-28)+hoch*0.9)
	await foto("e-winde",pi.call(890,-38)+hoch*3,pi.call(908,-27)+hoch*1.4)
	await foto("f-anhaenger",pi.call(60,40)+hoch*4,pi.call(75,56)+hoch*0.8)
	s.set_physics_process(false)
	var hoechste := 0.0
	var schraeg := 0.0
	var tiefste := INF
	var sprung := 0.0
	var alt: Vector3 = s.flieger.position
	var bilder := {}
	var dauer := 0.0
	for i in 60*420:
		s._physics_process(1.0/60)
		dauer+=1.0/60
		sprung=maxf(sprung,alt.distance_to(s.flieger.position))
		alt=s.flieger.position
		hoechste=maxf(hoechste,s.hoehe)
		if s.phase==s.FLIEGEN:
			schraeg=maxf(schraeg,absf(s._querlage))
			var g: float = w.sued.grund(alt+Vector3.UP*50)
			if is_finite(g):tiefste=minf(tiefste,alt.y-g)
		var name := ""
		if s.phase==s.ZIEHEN and s.uhr>13:name="g-windenstart"
		elif s.phase==s.FLIEGEN and s._querlage!=0 and absf(s._querlage)>0.4:name="h-kreisen"
		elif s.phase==s.FLIEGEN and s._weg>s._bahn.get_baked_length()-170:name="i-landung"
		if name!="" and not bilder.has(name):
			bilder[name]=true
			await foto(name,alt+s.flieger.basis.x*13+s.flieger.basis.z*7+hoch*3.5,alt)
		if s.starts==1 and s.phase==s.WARTEN and i>4000:break
	pruefe("Platzrunde",s.starts==1 and s.phase==s.WARTEN and bilder.size()==3,dauer)
	pruefe("Flughöhe",hoechste>330 and hoechste<450,hoechste)
	pruefe("Schräglage",schraeg>0.4 and schraeg<0.86,rad_to_deg(schraeg))
	pruefe("Nicht im Boden",tiefste>-0.6,tiefste)
	pruefe("Kein Sprung",sprung<0.75,sprung)

func _lauf() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):bild=arg.trim_prefix("--bild=")
		if arg.begins_with("--nur="):nur=arg.trim_prefix("--nur=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w=current_scene
	w.drehbuch.automatisch=false
	while w.auto==null:await physics_frame
	b=w.fuchstalbahn
	w.hud.hide()
	w.karte.hide()
	w.sued.kurs.anzeige.get_parent().hide()
	w.wetter.stunde=14.5
	w.wetter.minuten_je_sekunde=0
	w.wetter.regen=0
	w.wetter._regen_ziel=0
	w.wetter._regen_uhr=INF
	w.add_child(k)
	k.far=3000
	k.fov=62
	if nur!="platz":await _bahn()
	if nur!="bahn":await _platz()
	print("FTB Ende Fehler=",fehler)
	w.stadt.fokus=null
	for i in 600:
		if w.stadt._in_arbeit.is_empty():break
		await process_frame
	await warte(4)
	quit(0 if fehler==0 else 1)
