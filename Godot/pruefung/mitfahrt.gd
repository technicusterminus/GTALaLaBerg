extends SceneTree
## Ganze Fahrgastfahrt mit echter F-Eingabe. Die Zugphysik wird zwischen den
## Prüfpunkten in festen Schritten ausgeführt, die übrige Welt läuft normal.

# Ohne festen Typ: Der Zug hängt über Figur und Waffe am Autoload Konto, das beim Laden der Prüfung noch fehlt.
var welt: Node3D
var bahn: Node3D
var fehler := 0
var bildordner := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--reisefotos="):
			bildordner = arg.trim_prefix("--reisefotos=")
	_pruefe.call_deferred()

func _check(bezeichnung: String, ok: bool) -> bool:
	print("RB69 ",bezeichnung," ok=",ok)
	if not ok:
		fehler += 1
	return ok

func _weiter(sekunden: float) -> void:
	for i in roundi(sekunden*60):
		bahn._physics_process(1.0/60)

func _zum_halt(nummer: int) -> bool:
	for i in 12000:
		bahn._physics_process(1.0/60)
		if bahn.letztes_ziel==nummer and bahn.offen():
			return true
	return false

func _f() -> void:
	for gedrueckt: bool in [true,false]:
		var taste := InputEventKey.new()
		taste.physical_keycode = KEY_F
		taste.keycode = KEY_F
		taste.pressed = gedrueckt
		root.push_input(taste,true)

func _sektor(ort: Vector3) -> bool:
	var id := String(welt.stadt.eintrag_fuer(ort).get("id",""))
	var frist := Time.get_ticks_msec()+60000
	while not welt.stadt.ist_geladen(id) and Time.get_ticks_msec()<frist:
		await process_frame
	await physics_frame
	await physics_frame
	return _check("Bahnsteigsektor "+id,welt.stadt.ist_geladen(id))

func _bild(datei: String, kamera: Camera3D = null) -> void:
	if bildordner.is_empty():
		return
	if kamera:
		kamera.make_current()
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var status := root.get_texture().get_image().save_png(bildordner+"/"+datei+".png")
	_check("Spielaufnahme "+datei,status==OK)

func _pruefe() -> void:
	var start := change_scene_to_file("res://szenen/welt.tscn")
	if not _check("Hauptszene geladen", start == OK):
		quit(1)
		return
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	bahn = welt.bahn
	bahn.set_physics_process(false)
	var frist := Time.get_ticks_msec()+60000
	while welt.auto == null and Time.get_ticks_msec()<frist:
		await process_frame
	if not _check("Spielwelt bereit",welt.auto!=null):
		quit(1)
		return
	if not bildordner.is_empty():
		welt.wetter.minuten_je_sekunde=0.0
		welt.wetter._regen_ziel=0.0
		welt.wetter._regen_uhr=INF
		welt.wetter.regen=0.0
		welt.wetter.stunde=10.7
	var body: Node3D = bahn.wagen[0]
	var gruppe: Node3D = bahn.gruppen[0]
	var s: float = gruppe.seite
	var lage: Transform3D = bahn.wagenlage(0,bahn.halte[1])
	var ort := Vector3(s*2.85,0.53,gruppe.TUER_Z)
	welt.spieler.global_position = lage*ort
	welt.spieler.aktiv(false)
	await _sektor(lage*ort)
	welt.spieler.aktiv(true)
	_check("Kein Einstieg während der Einfahrt",bahn.einstieg(lage*ort).is_empty())
	var freier_korridor := true
	for plaetze: Dictionary in welt.strassenmoebel._plaetze.values():
		for art: String in plaetze:
			for kandidat: Dictionary in plaetze[art]:
				if preload("res://scripts/rueckweg.gd").im_lichtraum(kandidat.ort,welt.strassenmoebel.HALBBREITE[art]):
					freier_korridor = false
	_check("Kein generiertes Straßenmöbel ragt in den Zug",freier_korridor)
	_check("Ehemaliger Baum am Fensterplatz erkannt",preload("res://scripts/rueckweg.gd").im_lichtraum(Vector3(-606.158,6.97,-192.537),3.0))
	var erster: Node3D = gruppe.an_bord
	var zweiter: Node3D = gruppe.wartende[1]
	_check("Ankunft Schule Richtung Bahnhof",_zum_halt(1) and bahn.richtung==-1)
	_check("Gegenüberliegende Türen verriegelt",bahn.einstieg(lage*Vector3(-ort.x,ort.y,ort.z)).is_empty())
	var offene := 0
	for tuer: Dictionary in bahn.tueren:
		if tuer.sperre.disabled:
			offene += 1
	_check("Vier von acht Doppeltüren freigegeben",offene==4)
	_weiter(3.2)
	var blick := Camera3D.new()
	root.add_child(blick)
	blick.near = 0.1
	blick.fov = 64.0
	blick.position = body.to_global(Vector3(s*4.60,2.08,gruppe.TUER_Z+3.15))
	blick.look_at(body.to_global(Vector3(s*1.15,1.85,gruppe.TUER_Z-0.50)))
	if not bildordner.is_empty():
		welt.hud.hide()
		welt.karte.hide()
	await _bild("01-Schulhalt-Ausstieg",blick)
	_weiter(4.8)
	_check("Aussteiger auf Bahnsteig, Einsteiger unterwegs",erster.get_parent()==gruppe and zweiter.get_parent()==body)
	await _bild("02-Schulhalt-Einstieg",blick)
	welt.kamera.aktivieren()
	welt.spieler.global_position = body.to_global(ort)
	_f()
	if not _check("F am Schulhalt setzt Spieler auf Fensterplatz",welt.spieler.get_parent()==body and not welt.spieler.kann_interagieren()):
		await _ende()
		return
	_weiter(5.8)
	_check("Fahrgast am Sitz angekommen",gruppe.an_bord==zweiter and gruppe.wartende[1]==erster)
	_weiter(9)
	_f()
	_check("Türen vor Fahrt geschlossen, Ausstieg gesperrt",bahn.tempo>0 and not bahn.offen() and welt.spieler.get_parent()==body)
	# Auch im normalen Physiktakt muss die Aussicht am Sitz bleiben.
	bahn.set_physics_process(true)
	var ort_vorher: Vector3 = welt.spieler.global_position
	for i in 42:
		await physics_frame
	await create_timer(0.0).timeout
	var auge: Vector3 = welt.spieler.global_position + Vector3.UP*welt.kamera.hoehe
	_check("Fensterplatz folgt im laufenden Spiel",ort_vorher.distance_to(welt.spieler.global_position)>1.0 and welt.kamera.global_position.distance_to(auge)<0.23)
	bahn.set_physics_process(false)
	var bewegung: Vector3 = welt.spieler.global_position
	_weiter(21)
	_check("Spieler, Stadtfokus und Kamera reisen mit",bewegung.distance_to(welt.spieler.global_position)>120 and welt.stadt.fokus==welt.spieler and welt.kamera.ziel==welt.spieler)
	await _sektor(welt.spieler.global_position)
	await _bild("03-Fensterplatz")
	_check("Ankunft Bahnhof",_zum_halt(0))
	await _sektor(body.global_position)
	_weiter(2)
	var freie_tueren := 0
	for tuer: Dictionary in bahn.tueren:
		if not tuer.sperre.disabled:
			continue
		var wagen: Node3D = tuer.wagen
		var z: float = tuer.z
		var ost: int = tuer.seite
		var ray := PhysicsRayQueryParameters3D.create(wagen.to_global(Vector3(ost*1.15,1.66,z)),
				wagen.to_global(Vector3(ost*3.50,1.66,z)),1)
		ray.exclude = [welt.spieler.get_rid()]
		var treffer: Dictionary = welt.get_world_3d().direct_space_state.intersect_ray(ray)
		if treffer.is_empty():
			freie_tueren += 1
		else:
			print("RB69 Tür verstellt ",treffer.collider.get_path()," bei ",treffer.position," Tür ",wagen.to_global(Vector3(ost*1.15,1.66,z)))
	_check("Vier freie Durchgänge vom Wagen auf den Bahnsteig",freie_tueren==4)
	_f()
	_check("F am Bahnhof gibt Fußsteuerung zurück",welt.zugtuer.is_empty() and welt.spieler.get_parent()==welt and welt.spieler.kann_interagieren())
	for i in 18:
		await physics_frame
	_check("Fester Boden außerhalb des Zuges",welt.spieler.is_on_floor() and body.to_local(welt.spieler.global_position).x*s>2.1)
	blick.position = body.to_global(Vector3(s*4.45,2.16,gruppe.TUER_Z+6.5))
	blick.look_at(body.to_global(Vector3(s*1.02,1.96,gruppe.TUER_Z-1.5)))
	await _bild("04-Bahnhof",blick)
	_weiter(12)
	_check("Auch am Bahnhof tauschen Fahrgäste",gruppe.wartende[0]==zweiter and gruppe.an_bord!=zweiter)
	_check("Rückfahrt wieder an der Schule",_zum_halt(1) and bahn.richtung==1)
	# Eine Versetzung (z. B. ins Klinikum) darf die Figur nicht am Zug festhalten.
	welt.spieler.global_position = body.to_global(ort)
	_f()
	_check("Wiedereinstieg möglich",not welt.zugtuer.is_empty())
	welt.versetze_spieler(welt.spieler.KLINIKUM)
	_check("Versetzung löst Sitzplatz",welt.zugtuer.is_empty() and welt.spieler.get_parent()==welt and welt.spieler.kann_interagieren())
	blick.queue_free()
	await _ende()

func _ende() -> void:
	print("RB69_MITFAHRT Fehler=",fehler)
	welt.stadt.fokus = null
	while not welt.stadt._in_arbeit.is_empty():
		await process_frame
	# Die zuletzt geladenen Sektoren stellen Mobiliar nach zwei Physiktakten auf.
	# Diese Aufrufe vor dem Entladen abschließen lassen.
	await physics_frame
	await physics_frame
	await process_frame
	unload_current_scene()
	welt = null
	bahn = null
	# Nach dem Szenenwechsel können vorgemerkte Freigaben und ausstehende
	# Grafikframes noch Ressourcen der Stadt halten.
	for i in 5:
		await process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
	quit(0 if fehler==0 else 1)
