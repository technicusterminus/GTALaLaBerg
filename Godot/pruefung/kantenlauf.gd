extends "res://pruefung/alltagstest.gd"
## Am Klinikum und auf einem isolierten Prüfstand mit der echten Spielfigur.
## Nur der Ausgangsort wird gesetzt. Jede Strecke läuft über die Eingaben.
var s
var blick: Camera3D


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--testkonto" in args or not "--kein-mausfang" in args:
		quit(1)
		return
	var vorher := "--vorher" in args
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	if vorher:
		welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec()+120000
	while welt.auto==null and Time.get_ticks_msec()<frist:
		await process_frame
	if welt.auto==null:
		quit(1)
		return
	s = welt.spieler
	await _warte(45)
	var klinikum: Vector3 = s.global_position
	Input.action_press("vorwaerts")
	await _warte(40)
	Input.action_release("vorwaerts")
	await _warte(18)
	_pruefe("Klinikweg",s.global_position.distance_to(klinikum)>1.4 and s.is_on_floor(),s.global_position)
	await _foto("Klinikweg")
	welt.hud.hide()
	welt.karte.hide()
	blick = Camera3D.new()
	welt.add_child(blick)
	blick.make_current()
	blick.fov = 49
	# Reale Bordkante am Klinikweg. Hier ragte ein Lattenzaun auf den Weg.
	s.setze_auf_boden(Vector3(-1683.525,28.545,117.114))
	welt.kamera.yaw = -2.81581
	welt.kamera.folge_yaw = NAN
	blick.global_position = Vector3(-1679.5,30.6,117.0)
	blick.look_at(Vector3(-1683,29.3,118.5))
	await _warte(30)
	var unten: Vector3 = s.global_position
	Input.action_press("vorwaerts")
	await _warte(36)
	Input.action_release("vorwaerts")
	await _warte(22)
	var oben: Vector3 = s.global_position
	_pruefe("Klinikbord",s.is_on_floor() and oben.z>118.95 and oben.y-unten.y>0.045 and oben.y-unten.y<0.24,[unten,oben])
	await _foto("Klinikbord")
	var ort := Vector3(-1672,105,145)
	# Der Stoß zwischen beiden Platten ist 15 mm breit.
	_kasten(ort+Vector3(0,-0.5,4),Vector3(14,1,8))
	_kasten(ort+Vector3(0,-0.5,-6.015),Vector3(14,1,12))
	_kasten(ort+Vector3(-4,0.10,-4),Vector3(3.0,0.20,8))
	_kasten(ort+Vector3(-1,0.10,-4),Vector3(2.0,0.20,8))
	_kasten(ort+Vector3(-1,2.0,-1),Vector3(2.0,0.24,4))
	_kasten(ort+Vector3(4.5,1.7,-2),Vector3(0.4,3.4,16))
	# Eine zweite, freistehende Platte endet genau an der Hauswand.
	var rand := ort+Vector3(20,0,0)
	_kasten(rand+Vector3(-0.85,-0.5,-2),Vector3(10.3,1,16))
	_kasten(rand+Vector3(4.5,1.7,-2),Vector3(0.4,3.4,16))
	await _warte(5)
	if not vorher:
		var raum := s.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
		_pruefe("Auto_Fuge",welt.auto._fahrboden(raum,ort+Vector3(1,0.49,-0.0075),Vector3.FORWARD),0.015)
		_pruefe("Auto_Abgrund",not welt.auto._fahrboden(raum,rand+Vector3(-6.07,0.49,1),Vector3.LEFT),-6.07)
	await _stelle(ort+Vector3(1,0,0.7125),0)
	Input.action_press("vorwaerts")
	await _warte(52)
	Input.action_release("vorwaerts")
	_pruefe("Anlauf_in_Fuge",s.is_on_floor() and s.global_position.z<ort.z-1.0,s.global_position-ort)
	await _gerade("Naht",ort+Vector3(1,0,2),false)
	await _gerade("Bord",ort+Vector3(-4,0,2),false)
	await _gerade("Bord_Sprint",ort+Vector3(-4,0,2),true)
	await _gerade("Decke",ort+Vector3(-1,0,2),false)
	for winkel in [25,45,65,90]:
		await _wand(ort+Vector3(3.25,0,3),winkel)
	await _wand(rand+Vector3(3.94,0,3),65,"Rand")
	await _stelle(rand+Vector3(-4,0,0),-90)
	Input.action_press("vorwaerts")
	await _warte(80)
	Input.action_release("vorwaerts")
	var dx: float = s.global_position.x-rand.x
	_pruefe("Abgrund",dx> -5.95 and dx< -5.2 and s.is_on_floor(),dx)
	_pruefe("Maus_frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,Input.mouse_mode)
	print("KANTENLAUF Ende vorher=",vorher," fehler=",fehler)
	quit(0 if vorher or fehler==0 else 1)


func _kasten(mitte: Vector3, masse: Vector3) -> void:
	var teil := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	form.shape = box
	teil.add_child(form)
	var netz := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = masse
	var stoff := StandardMaterial3D.new()
	stoff.albedo_color = Color("beb9ad") if masse.y<0.7 else Color("626d75")
	m.material = stoff
	netz.mesh = m
	teil.add_child(netz)
	welt.add_child(teil)
	teil.global_position = mitte


func _stelle(ort: Vector3, winkel: int) -> void:
	s.setze_auf_boden(ort)
	welt.kamera.yaw = -deg_to_rad(float(winkel))
	welt.kamera.folge_yaw = NAN
	blick.global_position = ort+Vector3(-3.4,2.2,2.9)
	blick.look_at(ort+Vector3(0,0.8,-1.7))
	await _warte(22)
	_pruefe("Stand",s.is_on_floor() and absf(s.global_position.y-ort.y)<0.02,s.global_position)


func _gerade(titel: String, ort: Vector3, sprint: bool) -> void:
	await _stelle(ort,0)
	if sprint:
		Input.action_press("rennen")
	Input.action_press("vorwaerts")
	var schritt := 0.0
	var hub := 0.0
	var hoechste := 0.0
	for i in (67 if sprint else 81):
		var vor: Vector3 = s.global_position
		await physics_frame
		var delta: Vector3 = s.global_position-vor
		schritt = maxf(schritt,delta.slide(Vector3.UP).length())
		hub = maxf(hub,delta.y)
		hoechste = maxf(hoechste,s.global_position.y-ort.y)
		if i==36:
			_foto(titel)
	Input.action_release("rennen")
	Input.action_release("vorwaerts")
	await _warte(26)
	var weg: Vector3 = s.global_position-ort
	var frei := weg.z< -3.2 and absf(weg.y-(0.0 if titel=="Naht" else 0.2))<0.025
	if titel=="Decke":
		frei = weg.z> -2.0 and hoechste<0.091
	_pruefe(titel,frei and s.is_on_floor(),[weg,hoechste])
	var grenze := (8.5 if sprint else 4.5)/Engine.physics_ticks_per_second
	_pruefe(titel+"_Schritt",schritt<=grenze+0.006 and hub<0.205,[schritt,hub])


func _wand(ort: Vector3, winkel: int, ortsname := "") -> void:
	await _stelle(ort,winkel)
	Input.action_press("vorwaerts")
	var rand := 0.0
	for i in 95:
		await physics_frame
		rand = maxf(rand,s.global_position.x-ort.x)
	Input.action_release("vorwaerts")
	await _warte(18)
	var weg: Vector3 = s.global_position-ort
	var gleiten := weg.z< -1.6 if winkel<90 else absf(weg.z)<0.05
	var abstand_ok := rand<=0.014 if ortsname=="Rand" else (rand<=0.71 and rand>=0.65)
	_pruefe(ortsname+"Wand_%d"%winkel,gleiten and abstand_ok and s.is_on_floor(),[weg,rand])
	if winkel==45:
		await _foto("Wand")
	Input.action_press("rueckwaerts")
	await _warte(38)
	Input.action_release("rueckwaerts")
	await _warte(18)
	var rueckweg: Vector3 = s.global_position-ort-weg
	_pruefe(ortsname+"Wenden_%d"%winkel,rueckweg.x< -0.5 and rueckweg.length()>1.0,rueckweg)
