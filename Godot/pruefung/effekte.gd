extends SceneTree
## Partikeleffekte im laufenden Spiel: Motorqualm am stehenden, fahrenden und umgestürzten Wagen, Brand,
## Explosion, Einschläge, Rakete und Sprung ins Wasser. Mit Bildausgabe (verdeckt) läuft Effekseer, ohne sie der Ersatz.
##   --stunde=13.5 --bild=PFAD_ --teil=alles|treffer|brand|rakete|messen --ersatz (alte Partikel zum Vergleich)
const ORT := Vector3(-2140,28.06,200)
# Erst nach dem Start geladen: die Spielskripte brauchen das Autoload Konto.
var effekte
var einschuss
var welt
var kamera: Camera3D
var fehler := 0


func _wert(n: String, v: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+n+"="): return a.trim_prefix("--"+n+"=")
	return v


func _pruefe(name: String, gut: bool, wert = "") -> void:
	if not gut: fehler += 1
	print("EFFEKT ",name," ","ok" if gut else "FEHLT"," ",wert)


func _warte(sek: float) -> void:
	var ende := Time.get_ticks_msec()+roundi(sek*1000)
	while Time.get_ticks_msec() < ende: await process_frame


func _foto(name: String) -> void:
	if DisplayServer.get_name() == "headless" or _wert("bild","") == "": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_wert("bild","")+name+".png")


func _blick(von: Vector3, auf: Vector3) -> void:
	kamera.look_at_from_position(von,auf)


func _boden(ort: Vector3, ohne: CollisionObject3D = null) -> float:
	var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*6.0,ort+Vector3.DOWN*6.0,1,[ohne.get_rid()] if ohne != null else [])
	var t: Dictionary = welt.get_world_3d().direct_space_state.intersect_ray(q)
	return t.position.y if not t.is_empty() else ort.y


func _wagen(ort: Vector3, gier := 0.0) -> Node3D:
	var w = load("res://scripts/verkehrsauto.gd").new()
	w.modell = "klein"
	welt.add_child(w)
	w.set_physics_process(false)
	w._setze_transform(Vector3(ort.x,_boden(ort)+0.02,ort.z),gier)
	return w


func _initialize() -> void: _lauf.call_deferred()


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	effekte = load("res://scripts/effekte.gd")
	einschuss = load("res://scripts/einschuss.gd")
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	var bild := DisplayServer.get_name() != "headless"
	if "--ersatz" in OS.get_cmdline_user_args(): effekte._stand = -1
	else: _pruefe("effekseer",effekte.da() == bild,effekte.da())
	welt.polizei.set_physics_process(false)
	welt.hud.hide()
	welt.karte.hide()
	kamera = Camera3D.new()
	welt.add_child(kamera)
	kamera.fov = 52.0
	kamera.make_current()
	_blick(ORT+Vector3(3,3,10),ORT+Vector3.UP)
	welt.stadt.fokus = kamera
	welt.wetter.stunde = float(_wert("stunde","13.5"))
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter._stelle()
	var frist := Time.get_ticks_msec()+50000
	while not welt.stadt.ist_geladen("S_N5_P0") and Time.get_ticks_msec() < frist: await process_frame
	welt.spieler.setze_auf_boden(ORT+Vector3(0,0,30))
	await _warte(2.0)
	var teil := _wert("teil","alles")
	print("EFFEKT bereit nach ",Time.get_ticks_msec()," ms")
	if teil in ["alles","treffer"]: await _treffer()
	if teil in ["alles","brand"]: await _brand()
	if teil in ["alles","rakete"]: await _rakete(bild)
	if teil == "messen": await _messen()
	print("EFFEKT Ende Fehler=",fehler)
	quit(mini(fehler,1))


func _treffer() -> void:
	# Fahrender und umgestürzter Wagen: der Rauch bleibt zurück und steigt senkrecht.
	var a = _wagen(ORT+Vector3(-14,0,0))
	var b = _wagen(ORT+Vector3(5,0,-4))
	b.global_transform = Transform3D(Basis(Vector3.RIGHT,PI),b.position_jetzt()+Vector3.UP*1.35)
	a.verletze(50.0,Vector3.RIGHT,1)
	b.verletze(50.0,Vector3.RIGHT,1)
	_pruefe("qualm",a.has_node("Qualm") and b.has_node("Qualm"))
	_blick(ORT+Vector3(0,3.2,13),ORT+Vector3(0,1.8,0))
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec()-start < 3200:
		await physics_frame
		var x := ORT.x-14+(Time.get_ticks_msec()-start)*0.0055
		a._setze_transform(Vector3(x,_boden(Vector3(x,ORT.y,ORT.z),a),ORT.z),0.0)
	await _foto("1_qualm")
	if effekte.da():
		var q = b.get_node("Qualm")._quelle
		_pruefe("aufrecht",q.global_basis.y.dot(Vector3.UP) > 0.99 and b.global_basis.y.y < -0.9,[q.global_basis.y,b.global_basis.y])
	a.queue_free()
	b.queue_free()
	# Einschläge: Blech, Putz, Boden
	var c = _wagen(ORT)
	await _warte(0.4)
	_blick(ORT+Vector3(1.0,1.6,4.2),ORT+Vector3(0.3,0.8,0))
	for i in 3: einschuss.setze(c,ORT+Vector3(-0.5+i*0.7,0.85,0.86),Vector3.BACK)
	await _warte(0.10)
	await _foto("2_blech")
	_blick(ORT+Vector3(0.5,1.5,6.2),ORT+Vector3(0.3,0.5,3))
	for i in 3: einschuss._funken(welt,ORT+Vector3(-0.9+i*1.1,0.02,3.0),Vector3.UP)
	await _warte(0.25)
	await _foto("3_stein")
	c.queue_free()


## Motorbrand, Explosion, Ausbrennen
func _brand() -> void:
	var c = _wagen(ORT)
	await _warte(0.3)
	_blick(ORT+Vector3(3.5,2.2,9.5),ORT+Vector3(0.5,1.6,0))
	c.verletze(500.0,Vector3.RIGHT,1)
	await _warte(0.2)
	_pruefe("brand",c.has_meta("wrack") and (c.has_node("Flammen") == effekte.da()))
	await _warte(2.2)
	await _foto("4_brand")
	_blick(ORT+Vector3(6,3.0,21),ORT+Vector3(0.5,3.6,0))
	while not c.has_meta("explodiert"): await process_frame
	await _warte(0.10)
	await _foto("5_explosion")
	await _warte(0.45)
	await _foto("6_explosion")
	await _warte(0.9)
	await _foto("7_explosion")
	await _warte(2.2)
	await _foto("8_explosion")
	_pruefe("explodiert",c.has_meta("explodiert"))
	_blick(ORT+Vector3(3.5,2.2,9.5),ORT+Vector3(0.5,1.6,0))
	await _warte(1.0)
	await _foto("9_wrack")
	c.queue_free()


## Rakete auf den Boden, mit Rauchspur, danach ein Sprung ins Wasser. Zuletzt muss alles verschwunden sein.
func _rakete(bild: bool) -> void:
	_blick(ORT+Vector3(2,3.5,17),ORT+Vector3(-3,2.0,0))
	var r = load("res://scripts/geschoss.gd").new()
	r.wucht_radius = 8.0
	r.rauchspur = true
	welt.add_child(r)
	r.global_position = ORT+Vector3(-28,3.2,4)
	r.abschiessen(Vector3(1,-0.15,0),52.0)
	while is_instance_valid(r): await process_frame
	await _warte(0.12)
	await _foto("10_rakete")
	await _warte(0.2)
	_pruefe("gischt",effekte.spiele(self,"gischt",ORT+Vector3(-3,0.05,6),Vector3.UP,1.0,true) == bild)
	_blick(ORT+Vector3(-1,2.0,12),ORT+Vector3(-3,0.9,6))
	await _warte(0.40)
	await _foto("11_gischt")
	# Nach dem Ausklingen bleibt nichts liegen.
	await _warte(8.6)
	var rest := 0
	for n in welt.get_children():
		if n.get_class() == effekte.KLASSE or n is OmniLight3D and n.light_energy > 20.0:
			rest += 1
			print("EFFEKT Rest ",n.name," ",n.get("effect").resource_path if n.get("effect") != null else ""," laeuft=",n.call("is_playing") if n.has_method("is_playing") else "")
	_pruefe("aufgeraeumt",rest == 0,rest)


## Ungünstigster Fall: sechs Meter vor einer Explosion, daneben vier brennende Wagen.
func _messen() -> void:
	_blick(ORT+Vector3(0,1.7,6.0),ORT+Vector3(0,1.9,0))
	await _warte(3.0)
	await _zeiten("leer",3.0)
	for i in 4:
		var w = _wagen(ORT+Vector3(-6+i*4,0,-5))
		effekte.haenge(w,"Flammen","motorbrand",Vector3(1.45,0.62,0))
		einschuss.rauch(w,Vector3.RIGHT)
	await _warte(3.0)
	await _zeiten("vier_braende",3.0)
	for i in 3:
		effekte.explosion(self,ORT)
		await _zeiten("explosion_%d" % i,3.0)


func _zeiten(name: String, sek: float) -> void:
	var z: Array[float] = []
	var grafik: Array[float] = []
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var ende := Time.get_ticks_usec()+roundi(sek*1e6)
	var t := Time.get_ticks_usec()
	while t < ende:
		await process_frame
		var j := Time.get_ticks_usec()
		z.append((j-t)*0.001)
		t = j
		grafik.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	z.sort()
	grafik.sort()
	# Die Grafikzeit (Median) hängt kaum an anderen Programmen, die Bildzeit schon.
	print("EFFEKT ZEIT %s grafik=%.1f grafik_p90=%.1f mittel=%.1f p95=%.1f max=%.1f ms bilder=%d" % [name,grafik[grafik.size()/2],grafik[int(grafik.size()*0.9)],sek*1000.0/z.size(),z[int(z.size()*0.95)],z[-1],z.size()])
