extends SceneTree
## Bahnübergänge der Fuchstalbahn und Segelflugbetrieb am Geratshof.
##   --bild=ORDNER/   Bilder ablegen     --nur=uebergang|platz   Teil auswählen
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
		b.damm.lade_bei(von)
		await warte(40)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(bild+n+".png")

## Verkehr am geschlossenen Übergang, dazu auf Wunsch Bilder aller Übergänge.
func _uebergaenge() -> void:
	b.set_physics_process(false)
	var u = b.uebergaenge[0]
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
	if bild.is_empty():return
	for i in b.uebergaenge.size():
		var x = b.uebergaenge[i]
		w.spieler.aktiv(false)
		w.spieler.global_position=x.position+Vector3(6,30,0)
		w.stadt.fokus=w.spieler
		k.make_current()
		# Am ersten und letzten Übergang stehen Häuser dicht am Gleis: Blick längs der Strecke.
		var dicht: bool = i==0 or i==b.uebergaenge.size()-1
		k.global_position=x.position+(x.basis.x*3+x.basis.z*17 if dicht else x.basis.x*17+x.basis.z*9)+Vector3.UP*6.5
		k.look_at(x.position)
		b.damm.lade_bei(x.position)
		var frist := Time.get_ticks_msec()+15000
		while not b.boden_bereit(x.position) and Time.get_ticks_msec()<frist:await physics_frame
		for j in 540:x.aktualisiere(1.0/60,x.bei+60,19,-10.0)
		await warte(90)
		await foto("u%d-%s"%[i,"schranke" if x.gesichert else "kreuz"],k.global_position,x.position)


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
	b=w.sued.bahn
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
	if nur!="platz":await _uebergaenge()
	if nur!="uebergang":await _platz()
	print("FTB Ende Fehler=",fehler)
	w.stadt.fokus=null
	for i in 600:
		if w.stadt._in_arbeit.is_empty():break
		await process_frame
	await warte(4)
	quit(0 if fehler==0 else 1)
