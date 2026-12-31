extends SceneTree
## Echtes Gelände östlich der Fuchstalbahn: Nähte, Kollision, Gleislage und Wegrampen.
##   --testkonto --kein-mausfang --spielbeginn=frei   --bild=ORDNER/   Bilder ablegen
##   --tempo   Bildrate an vier Blickpunkten messen, dann nichts anderes laufen lassen
##   --kurz   nur die Übergänge fotografieren
const BLICKE := [
	["1-stadtrand",Vector3(-1010,60,2110),Vector3(-1130,34,2420)],
	["2-friedheim",Vector3(-1068,42,2390),Vector3(-1108,33,2350)],
	["3-b17",Vector3(-1100,52,3050),Vector3(-1200,33,3300)],
	["4-luft",Vector3(-1000,190,3250),Vector3(-1000,30,3950)],
	["5-sued",Vector3(-1230,75,4560),Vector3(-1350,37,4330)],
	["6-stausee",Vector3(-900,150,5250),Vector3(-600,12,5800)],
	["7-felder",Vector3(-1290,120,6300),Vector3(-850,40,6900)],
	["8-gewerbe",Vector3(-1050,130,4300),Vector3(-1050,40,4800)],
	["9-dorf",Vector3(-930,75,7550),Vector3(-700,45,7780)],
]
var w
var b
var bild := ""
var fehler := 0
var k := Camera3D.new()


func _initialize() -> void:
	call_deferred("_lauf")


func warte(n: int) -> void:
	for i in n:
		await physics_frame


func pruefe(n: String, ok: bool, wert = "") -> void:
	print("FTB ",n," ","ok " if ok else "FEHLT ",wert)
	if not ok:
		fehler += 1


func strahl(p: Vector3) -> Dictionary:
	return w.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(p+Vector3.UP*60,p-Vector3.UP*60,1))


func _lauf() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w = current_scene
	w.drehbuch.automatisch = false
	while w.auto == null:
		await physics_frame
	b = w.sued.bahn
	b.set_physics_process(false)
	w.hud.hide()
	w.karte.hide()
	w.wetter.stunde = 14.5
	w.wetter.minuten_je_sekunde = 0
	w.wetter.regen = 0
	w.wetter._regen_ziel = 0
	w.wetter._regen_uhr = INF
	w.add_child(k)
	k.far = 4000
	k.fov = 62
	var damm = b.damm
	var land = damm._flurland
	# Nahtlos an Stadt und Flurkacheln.
	var nord := 0.0
	for i in damm.NORD.size():
		nord = maxf(nord,absf(land.hoehe(-1355+i*10.0,2180)-damm.NORD[i]))
	pruefe("Naht zur Stadt",nord<0.002,nord)
	var west := 0.0
	for z in range(2188,7813,4):
		west = maxf(west,absf(land.hoehe(-1355,z)-damm._flur(-1355,z)))
	pruefe("Naht zum Fuchstal",west<0.002,west)
	# Unter dem Gleis bleibt der Boden frei, auch zwischen den Stützpunkten.
	var luft := INF
	for z in range(2182,4500,2):
		var p: Vector4 = damm._bei(z)
		for seite: float in [-1.36,0.0,1.36]:
			luft = minf(luft,p.y-0.05-land.hoehe(p.x+seite,z))
	pruefe("Schotter über dem Boden",luft>0.1,luft)
	damm.lade_bei(Vector3(-900,40,5000))
	await warte(8)
	var schief := 0.0
	var treffer := 0
	for i in 60:
		var ort := Vector3(-1340+i*13.7,0,4900+fposmod(i*37.0,200.0))
		var t := strahl(Vector3(ort.x,land.hoehe(ort.x,ort.z),ort.z))
		if not t.is_empty() and t.position.y<land.hoehe(ort.x,ort.z)+1.0:
			treffer += 1
			schief = maxf(schief,absf(t.position.y-land.hoehe(ort.x,ort.z)))
	pruefe("Kollision gleich Höhenabfrage",treffer>45 and schief<0.02,[treffer,schief])
	# Über jede Rampe ohne Stufe: der Boden steigt zwischen zwei Metermarken nur flach.
	for z: float in damm.WEGE:
		var p: Vector4 = damm._bei(z)
		var mitte := Vector3(p.x,p.y,p.z)
		# Das Fuchstal lädt nach Figur und Kamera, beide müssen am Übergang sein.
		w.spieler.aktiv(false)
		w.spieler.global_position = mitte+Vector3(4,2,0)
		k.global_position = mitte+Vector3.UP*9
		k.make_current()
		w.stadt.fokus = w.spieler
		w.sued._lade(w.sued._ecke(Vector2(mitte.x,mitte.z)))
		damm.lade_bei(mitte)
		var frist := Time.get_ticks_msec()+15000
		while not b.boden_bereit(mitte) and Time.get_ticks_msec()<frist:
			await physics_frame
		await warte(3)
		var stufe := 0.0
		var loch := 0
		for seite: int in 2:
			var hin: Vector2 = damm.WEGE[z][seite].normalized()
			var alt := INF
			for n in 90:
				var ort := mitte+Vector3(hin.x,0,hin.y)*(n*0.2)
				var t := strahl(ort)
				if t.is_empty():
					loch += 1
					continue
				if is_finite(alt):
					stufe = maxf(stufe,absf(t.position.y-alt))
				alt = t.position.y
		pruefe("Rampe %.0f" % z,loch==0 and stufe<0.09,[loch,stufe])
		if not bild.is_empty():
			var weg: Vector2 = damm.WEGE[z][1].normalized()
			await foto("w%.0f" % z,mitte+Vector3(weg.x*17-weg.y*7,6,weg.y*17+weg.x*7),mitte)
	if not bild.is_empty():
		for blick: Array in BLICKE:
			if not "--kurz" in OS.get_cmdline_user_args():
				await foto(blick[0],blick[1],blick[2])
	if "--tempo" in OS.get_cmdline_user_args():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		for blick: Array in [BLICKE[0],BLICKE[2],BLICKE[3],BLICKE[4]]:
			await foto("",blick[1],blick[2])
			var start := Time.get_ticks_usec()
			var bilder := Engine.get_frames_drawn()
			while Time.get_ticks_usec()-start<4000000:
				await process_frame
			print("FTB Tempo ",blick[0]," ",snappedf((Engine.get_frames_drawn()-bilder)*1e6/(Time.get_ticks_usec()-start),0.1)," Bilder/s")
	var zeiten := []
	for nr in [2,9,16]:
		var probe := Node3D.new()
		w.add_child(probe)
		while not land.bereite(nr):
			await physics_frame
		var uhr := Time.get_ticks_usec()
		land.boden(probe,nr)
		var mitte_uhr := Time.get_ticks_usec()
		land.bewuchs(probe,nr)
		zeiten.append([(mitte_uhr-uhr)/1000,(Time.get_ticks_usec()-mitte_uhr)/1000])
		probe.free()
	print("FTB Bauzeit Boden/Bewuchs ms ",zeiten)
	print("FTB Ende Fehler=",fehler)
	quit(1 if fehler else 0)


func foto(n: String, von: Vector3, nach: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	w.spieler.aktiv(false)
	w.spieler.global_position = Vector3(nach.x,nach.y+3,nach.z)
	k.global_position = von
	k.look_at(nach)
	k.make_current()
	await warte(260)
	await RenderingServer.frame_post_draw
	if not n.is_empty():
		root.get_texture().get_image().save_png(bild+n+".png")
