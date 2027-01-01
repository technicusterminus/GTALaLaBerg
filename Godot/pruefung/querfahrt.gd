extends SceneTree
## Fester Kamerapfad im echten Fahrmodus. Verkehr, Passanten und Streaming
## bleiben aktiv. Misst die Darstellung, nicht die Fahrphysik oder Kollisionen.
## --cockpit mit Live-Spiegel, --bild=...png fuer acht Aufnahmen entlang der Strecke.
## Fuer reine Zeitmessungen --bild weglassen (auch das Auslesen kostet Zeit).
## --schwerpunkte fährt nur REWE und Hauptplatz mit je fünf Sekunden Vorlauf.
## Letzter westlicher Netzknoten mit durchgehendem Kollisionsboden.
const WEST := [[-2154.4,43.2],[-1936.1,-9],[-1748.8,-54.5]]
const KLINIK := [[-1748.8,-54.5],[-1738.9,-8.9],[-1731.9,16.2],[-1727.8,28.5],[-1716.5,62.3],[-1711.1,77.1],[-1700.1,106.8],[-1697.4,113.7],[-1694.8,120.5],[-1697.4,113.7],[-1700.1,106.8],[-1711.1,77.1],[-1716.5,62.3],[-1727.8,28.5],[-1731.9,16.2],[-1738.9,-8.9],[-1748.8,-54.5]]
const REWE := [[-1748.8,-54.5],[-1658.9,-75.5],[-1641.4,-79.5],[-1625.4,-82.7],[-1608.8,-84.9],[-1592.9,-86.2],[-1575.7,-85],[-1560.8,-82.4],[-1552.1,-80],[-1543.5,-77.2],[-1528.8,-71.6],[-1520.9,-67.9],[-1507.3,-60],[-1500.1,-54.7],[-1494.5,-50.2],[-1489.2,-45.1],[-1484.5,-40.2],[-1471.9,-24.2],[-1468.8,-19.8],[-1464.7,-13.6],[-1460.4,-6.1],[-1456.3,0.8]]
const TEMPO := 20.0
var welt: Node3D
var wagen: VehicleBody3D
var kurs := Curve2D.new()
var hoehe := 29.55
var fehler := 0
var stabil := true
var bildzeiten: Array[float] = []
var gesamt: Array[float] = []
var skala := 1.0
var spitze := 0.0
var spitzenort := Vector3.ZERO
var spitzenlast := ""


func _initialize() -> void:
	seed(4713)
	_test.call_deferred()


func _stelle(m: float) -> void:
	var p := kurs.sample_baked(m)
	var d := kurs.sample_baked(maxf(0,m-2)).direction_to(kurs.sample_baked(m+3))
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x,hoehe+2,p.y),Vector3(p.x,hoehe-3,p.y),1)
	q.exclude = [wagen.get_rid()]
	var hit := welt.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		hoehe = hit.position.y
	else:
		fehler += 1
	if d.is_zero_approx():
		d = kurs.sample_baked(m-2).direction_to(p)
	var winkel := atan2(-d.x,-d.y)
	wagen.transform = Transform3D(Basis(Vector3.UP,winkel),Vector3(p.x,hoehe+0.74,p.y))
	welt.kamera.yaw = winkel


func _tempo() -> void:
	if is_instance_valid(wagen):
		wagen.tempo_ms = TEMPO


# Am Ende der jeweiligen Zeitmessung auch die eigentliche Fassade prüfen.
# Aus dem fahrenden Wagen sieht man an der Breslauer nur die Rückseite.
func _ortsblick(markt: bool, bilder: Dictionary) -> bool:
	var kamera := Camera3D.new()
	var vorher := root.get_camera_3d()
	var von := Vector3(-30,0,-5)
	var nach := Vector3(49.5,0,-18.5)
	var name_bild := "turm"
	if markt:
		var front := welt.stadt.find_child("REWEMarktBreslauerStrasse",true,false) as Node3D
		if not front:
			kamera.free()
			return false
		von = front.to_global(Vector3(18,2.4,19))
		nach = front.to_global(Vector3(3,2.15,.5))
		name_bild = "eingang"
	else:
		von = welt._boden(von) + Vector3.UP*1.7
		nach = welt._boden(nach) + Vector3.UP*9.0
	kamera.far = vorher.far
	welt.add_child(kamera)
	kamera.look_at_from_position(von,nach)
	kamera.make_current()
	await create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	bilder[name_bild] = root.get_texture().get_image()
	vorher.make_current()
	kamera.queue_free()
	return true


# Kleinste Zahl fertiger Bilder in einem gleitenden Sekundenfenster.
# Der strengere Test jedes einzelnen Frames bleibt davon unabhängig.
func _minimum_fps(werte: Array[float]) -> int:
	var ende := 0
	var summe := 0.0
	var minimum := werte.size()
	for start in werte.size():
		while ende < werte.size() and summe+werte[ende] <= 1000.0:
			summe += werte[ende]
			ende += 1
		if ende == werte.size() and summe < 1000.0:
			break
		if ende == start:
			return 0
		minimum = mini(minimum,ende-start)
		summe -= werte[start]
	return minimum


func _bericht(titel: String, werte: Array[float]) -> void:
	var minimum := _minimum_fps(werte)
	werte.sort()
	var p95 := werte[ceili(werte.size()*0.95)-1]
	var p99 := werte[ceili(werte.size()*0.99)-1]
	var fps := 1000.0*werte.size()/float(werte.reduce(func(a,b): return a+b,0.0))
	var langsamere := werte.filter(func(t): return t>1000.0/30.0).size()
	var ziel := langsamere==0
	stabil = stabil and ziel
	print("QUER ",titel," FPS=%.1f P95=%.1f P99=%.1f Max=%.1f Budget=%d/%d Skala=%.2f" % [fps,p95,p99,werte[-1],langsamere,werte.size(),skala]," Minimum_1s=",minimum," Spitze=",spitzenort if titel!="Gesamt" else "-", " Last=",spitzenlast if titel!="Gesamt" else "-")


func _test() -> void:
	var args := OS.get_cmdline_user_args()
	if "--testkonto" not in args or "--kein-mausfang" not in args or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var innen := "--cockpit" in args
	var paar := "--schwerpunkte" in args
	var bilder := {}
	var pfad := ""
	for arg in args:
		if arg.begins_with("--bild="):
			pfad = arg.trim_prefix("--bild=").get_basename()
	var etappen := [{"name":"Westrand","linie":WEST},{"name":"Klinik","linie":KLINIK},{"name":"REWE","linie":REWE}]
	var daten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/stadtstrecke.json"))
	etappen.append_array(daten.etappen)
	var grenzen := []
	for etappe: Dictionary in etappen:
		for punkt: Array in etappe.linie:
			var p := Vector2(punkt[0],punkt[1])
			if kurs.point_count==0 or kurs.get_point_position(kurs.point_count-1)!=p:
				kurs.add_point(p)
		grenzen.append(kurs.get_baked_length())
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	welt.wetter.stunde = 13.5
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter._regen_uhr = INF
	var frist := Time.get_ticks_msec()+150000
	while welt.auto==null and Time.get_ticks_msec()<frist:
		await process_frame
	if welt.auto==null:
		quit(2)
		return
	wagen = welt.auto
	wagen.freeze = true
	var index := 2 if paar else 0
	var meter: float = grenzen[1] if paar else 0.0
	var start := kurs.sample_baked(meter)
	if paar: hoehe = 27.8
	wagen.position = Vector3(start.x,hoehe+0.74,start.y)
	welt._steige_ein(wagen)
	if innen:
		var taste := InputEventAction.new()
		taste.action = "cockpit"
		taste.pressed = true
		welt._unhandled_input(taste)
		if not is_instance_valid(welt.cockpit) or not welt.cockpit.spiegel.is_inside_tree():
			printerr("Kein Cockpit mit Spiegel")
			quit(2)
			return
		# Der Pfad bewegt den eingefrorenen Wagen. Die Physik liefert daher
		# keine Geschwindigkeit fuer die Instrumente.
		process_frame.connect(_tempo)
	welt.stadt._aktualisiere()
	while not welt.stadt.umgebung_geladen() and Time.get_ticks_msec()<frist:
		await process_frame
	if not welt.stadt.umgebung_geladen():
		printerr("Startsektoren unvollständig")
		quit(2)
		return
	_stelle(meter)
	await create_timer(5.0).timeout
	fehler = 0
	print("QUER Start ",wagen.position," m=",kurs.get_baked_length()," Schwerpunkte=",paar)
	var profil := "--profil" in args
	var ansicht := root.get_viewport_rid()
	if profil: RenderingServer.viewport_set_measure_render_time(ansicht,true)
	var naechste_probe := meter
	var vorher := Time.get_ticks_usec()
	var fotos := {0: "west",2: "rewe",3: "breslau",4: "kath",5: "bruecke",6: "ost",7: "platz",8: "tor"}
	var pipelines := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)
	while index<grenzen.size():
		await RenderingServer.frame_post_draw
		var jetzt := Time.get_ticks_usec()
		var ms := (jetzt-vorher)*0.001
		vorher = jetzt
		bildzeiten.append(ms)
		if profil and meter>=naechste_probe:
			naechste_probe += 20.0
			print("LAST m=%d gpu=%.2f zeichnen=%.2f physik=%.2f prozess=%.2f aufrufe=%d dreiecke=%d" % [
				roundi(meter),RenderingServer.viewport_get_measured_render_time_gpu(ansicht),
				RenderingServer.viewport_get_measured_render_time_cpu(ansicht),
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,
				Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		gesamt.append(ms)
		skala = minf(skala,root.scaling_3d_scale)
		var neu := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)
		if ms>125.0:
			print("RUCKLER m=",roundi(meter)," ms=",ms," Pipelines=",neu-pipelines," Sektoren=",welt.stadt._in_arbeit.keys()," Physik_ms=",Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
		pipelines = neu
		if ms>spitze:
			spitze = ms
			spitzenort = wagen.position
			spitzenlast = str(welt.stadt._in_arbeit.keys())
		if not pfad.is_empty() and fotos.has(index):
			var von := float(grenzen[index-1]) if index>0 else 0.0
			var motiv := lerpf(von,grenzen[index],0.45)
			if index==8:
				motiv = grenzen[index]-56.0
			if index==2 and meter>=grenzen[index]-55.0 and not bilder.has("markt"):
				bilder["markt"] = root.get_texture().get_image()
			if meter>=motiv and not bilder.has(fotos[index]):
				bilder[fotos[index]] = root.get_texture().get_image()
				if index!=2: fotos.erase(index)
		if meter>=grenzen[index]:
			_bericht(etappen[index].name,bildzeiten)
			bildzeiten.clear()
			index += 1
			spitze = 0
			if paar:
				if not pfad.is_empty() and not await _ortsblick(index==3,bilder):
					printerr("Markteingang am Streckenende fehlt")
					quit(2)
					return
				if index==8: break
				index = 7
				meter = grenzen[index-1]
				hoehe = 7.1
				var platz := kurs.sample_baked(meter)
				wagen.position = Vector3(platz.x,hoehe+0.74,platz.y)
				welt.stadt._aktualisiere()
				frist = Time.get_ticks_msec()+150000
				while not welt.stadt.umgebung_geladen() and Time.get_ticks_msec()<frist:
					await process_frame
				if not welt.stadt.umgebung_geladen():
					printerr("Sektoren am Hauptplatz unvollständig")
					quit(2)
					return
				_stelle(meter)
				await create_timer(5.0).timeout
				naechste_probe = meter
				vorher = Time.get_ticks_usec()
				continue
		meter = minf(kurs.get_baked_length(),meter+TEMPO*minf(ms,100)*0.001)
		_stelle(meter)
	if innen:
		process_frame.disconnect(_tempo)
		stabil = stabil and is_equal_approx(skala,1.0) and is_instance_valid(welt.cockpit) and welt.cockpit.blick.current
	_bericht("Gesamt",gesamt)
	print("QUER Ziel ",wagen.position," Bodenfehler=",fehler," stabil=",stabil)
	await preload("res://pruefung/stadtfahrt.gd").ladeende(welt)
	await process_frame
	for motiv in bilder:
		if bilder[motiv].save_png(pfad+"_"+motiv+".png") != OK:
			quit(2)
			return
	quit(0 if stabil and fehler==0 else 1)
