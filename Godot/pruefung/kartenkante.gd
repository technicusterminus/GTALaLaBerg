extends "res://pruefung/alltagstest.gd"
## Mit --spielbeginn=frei --bild=<Präfix>. --vorher fotografiert dieselben
## Standorte auch im alten Spiel. --kurz beschränkt die Fotos auf Tageslicht.
## Messpunkte am tatsächlichen Ende der Dreiecke, unabhängig von der Sperre.
const PUNKTE := [
	["Sued","S_P0_P4",Vector3(360,45.1,2180),Vector3.BACK],
	["Ost","S_P1_P2",Vector3(965,65.3,1210),Vector3.RIGHT],
	["Nord","S_P0_N3",Vector3(100,0.05,-1160),Vector3.FORWARD],
	["West","S_N5_P0",Vector3(-2165,28.06,200),Vector3.LEFT],
]
const LICHT := [["Tag",14.0,0.0],["Abend",19.8,0.0],["Nacht",23.0,0.0],["Regen",13.5,1.0]]
var kamera: Camera3D
var fotos := 0


func _licht(stunde: float, regen: float) -> void:
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.stunde = stunde
	welt.wetter.naesse = regen
	welt.wetter.regen = regen
	welt.wetter._regen_ziel = regen
	welt.wetter._regen_uhr = INF
	welt.wetter._stelle()


func _ansicht(titel: String, von: Vector3, nach: Vector3) -> void:
	kamera.global_position = von
	kamera.look_at(nach)
	kamera.make_current()
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var ok := root.get_texture().get_image().save_png(bild + titel + ".png") == OK
	if ok:
		fotos += 1
	else:
		_pruefe(titel,false,"Bild konnte nicht gespeichert werden")


func _bilder(seite: String, rand: Vector3, vor: Vector3) -> void:
	if bild.is_empty():
		return
	var quer := vor.cross(Vector3.UP)
	for licht: Array in LICHT:
		_licht(licht[1],licht[2])
		var titel: String = seite + licht[0]
		await _ansicht(titel+"Nah",rand-vor*9.0+quer*6.0+Vector3.UP*2.35,rand+vor*3.0)
		await _ansicht(titel+"Fern",rand-vor*68.0-quer*42.0+Vector3.UP*52.0,rand+vor*26.0)
		if "--kurz" in OS.get_cmdline_user_args():
			break
	_licht(14.0,0.0)


func _bereit(id: String, rand: Vector3, vor: Vector3) -> bool:
	welt.spieler.aktiv(false)
	welt.stadt.fokus = kamera
	kamera.global_position = rand-vor*12.0+Vector3.UP*3.0
	kamera.look_at(rand)
	var frist := Time.get_ticks_msec()+30000
	while not welt.stadt.ist_geladen(id) and Time.get_ticks_msec()<frist:
		await process_frame
	await _warte(30)
	var start := rand-vor*4.0
	var nass := id == "S_P0_N3"
	var kontakt: bool = is_finite(welt.spieler.wasser.pegel(start)) if nass else not welt.spieler._boden_unter(start).is_empty()
	var bereit: bool = welt.stadt.ist_geladen(id) and kontakt
	_pruefe(id,bereit,["Wasser" if nass else "Boden",start])
	return bereit


## Diagonal bis zum Rand, unter weiterem Druck seitwärts gleiten, dann umkehren.
## Nur die Startposition ist vorgegeben. Jeder Messpunkt danach wird erspielt.
func _anlauf(seite: String, rand: Vector3, vor: Vector3) -> void:
	var s = welt.spieler
	var nass := seite == "Nord"
	var start := rand-vor*(4.0 if nass else 8.0)
	welt.kamera.yaw = atan2(-vor.x,-vor.z)
	welt.kamera.folge_yaw = NAN
	s.aktiv(true)
	if nass:
		s.global_position = start
	else:
		s.setze_auf_boden(start)
	await _warte(45)
	var sicher: bool = s.schwimmt if nass else s.is_on_floor()
	var vorher: Vector3 = s.global_position
	var rest := INF
	var sprung := 0.0
	var entlang := 0.0
	var quer := vor.cross(Vector3.UP)
	Input.action_press("rennen")
	Input.action_press("vorwaerts")
	Input.action_press("rechts")
	for i in 200:
		await physics_frame
		var p: Vector3 = s.global_position
		var abstand := (rand-p).dot(vor)
		rest = minf(rest,abstand)
		sprung = maxf(sprung,p.distance_to(vorher))
		if abstand < 1.6:
			entlang += (p-vorher).dot(quer)
		sicher = sicher and (s.schwimmt if nass else not s._boden_unter(p).is_empty())
		vorher = p
	Input.action_release("rechts")
	Input.action_release("vorwaerts")
	Input.action_press("rueckwaerts")
	await _warte(70)
	Input.action_release("rueckwaerts")
	Input.action_release("rennen")
	var zurueck: float = (vorher-s.global_position).dot(vor)
	_pruefe(seite+"_Rand",sicher and rest>0.25 and rest<1.6 and sprung<0.5,[rest,sprung])
	_pruefe(seite+"_Gleiten",entlang>1.0,entlang)
	_pruefe(seite+"_Rueckweg",zurueck>2.0 and (s.schwimmt if nass else s.is_on_floor()),zurueck)


func _fahrt(rand: Vector3, vor: Vector3) -> void:
	var a = welt.auto
	var start := rand-vor*34.0
	var hit: Dictionary = welt.spieler._boden_unter(start)
	if hit.is_empty():
		_pruefe("Auto_Start",false,start)
		return
	var t := Transform3D(Basis.looking_at(vor),hit.position+Vector3.UP*0.8)
	a.freeze = true
	a.global_transform = t
	PhysicsServer3D.body_set_state(a.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,t)
	a.linear_velocity = Vector3.ZERO
	a.angular_velocity = Vector3.ZERO
	await physics_frame
	welt._steige_ein(a)
	a.freeze = false
	a.sleeping = false
	await _warte(65)
	var kontakt := 0
	for rad: VehicleWheel3D in a._raeder:
		if rad.is_in_contact():
			kontakt += 1
	_pruefe("Auto_Boden",kontakt>=3 and a.global_position.distance_to(t.origin)<2.0,kontakt)
	var spitze := 0.0
	var rest := INF
	var sprung := 0.0
	var vorher: Vector3 = a.global_position
	Input.action_press("vorwaerts")
	for i in 360:
		await physics_frame
		var p: Vector3 = a.global_position
		spitze = maxf(spitze,a.linear_velocity.dot(vor))
		rest = minf(rest,(rand-p).dot(vor)-a.halbe_huelle.z)
		sprung = maxf(sprung,p.distance_to(vorher))
		vorher = p
	Input.action_release("vorwaerts")
	_pruefe("Auto_Rand",spitze>8.0 and rest>0.1 and rest<3.0 and sprung<0.8 and absf(a.linear_velocity.dot(vor))<1.0,[spitze,rest,sprung,a.linear_velocity])
	Input.action_press("rueckwaerts")
	await _warte(150)
	Input.action_release("rueckwaerts")
	var zurueck: float = (vorher-a.global_position).dot(vor)
	_pruefe("Auto_Rueckweg",zurueck>3.0 and absf(a.global_position.y-rand.y)<2.0,zurueck)


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec()+120000
	while welt.auto == null and Time.get_ticks_msec()<frist:
		await process_frame
	if welt.auto == null:
		_pruefe("Start",false,"Zeit überschritten")
		quit(1)
		return
	welt.hud.hide()
	welt.karte.hide()
	kamera = Camera3D.new()
	kamera.fov = 63.0
	welt.add_child(kamera)
	kamera.make_current()
	_licht(14.0,0.0)
	for punkt: Array in PUNKTE:
		if not await _bereit(punkt[1],punkt[2],punkt[3]):
			continue
		await _bilder(punkt[0],punkt[2],punkt[3])
		if "--vorher" not in args:
			await _anlauf(punkt[0],punkt[2],punkt[3])
			if punkt[0] == "West":
				await _fahrt(punkt[2],punkt[3])
	_pruefe("Maus_frei",Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("KARTENKANTE Ende fotos=",fotos," fehler=",fehler)
	quit(0 if fehler == 0 else 1)
