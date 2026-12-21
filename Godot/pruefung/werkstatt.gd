extends SceneTree
## Die normale Welt am Eingang und im Kundenraum. Kein Teleport während des Rundgangs.
var welt
var bild:=""
var fehler:=0
var k:=Camera3D.new()
const LAGE:=Transform3D(Basis(Vector3.UP,0.104),Vector3(-1476.55,20.642,-136.97))

func _initialize():
	_lauf.call_deferred()

func foto(titel:String,ort:Vector3,ziel:Vector3):
	k.global_position=LAGE*ort
	k.look_at(LAGE*ziel)
	k.make_current()
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(bild+titel+".png")!=OK:fehler+=1
	print("WERKSTATT Foto ",titel)

func _test(titel:String,ok:bool,wert):
	print("WERKSTATT ",titel," ok=",ok," ",wert)
	if not ok:fehler+=1

func _lauf():
	var args:=OS.get_cmdline_user_args()
	if not "--testkonto" in args:
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="):bild=a.trim_prefix("--bild=")
	for skript in ["servicehalle","welt","welt_rauchtest"]:
		if not load("res://scripts/"+skript+".gd").can_instantiate():
			quit(1)
			return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt=current_scene
	if not "drehbuch" in welt:
		quit(1)
		return
	welt.drehbuch.automatisch=false
	while welt.auto==null:await physics_frame
	welt.hud.hide()
	welt.karte.hide()
	welt.add_child(k)
	k.fov=68
	k.far=2400
	k.near=0.055
	k.global_position=LAGE*Vector3(7,1.66,6)
	k.make_current()
	welt.stadt.fokus=k
	welt.wetter.stunde=14
	welt.wetter.minuten_je_sekunde=0
	welt.wetter.regen=0
	welt.wetter._regen_ziel=0
	welt.wetter._stelle()
	for i in 850:
		await physics_frame
		if i>220 and welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty():break
	await foto("Hof",Vector3(3.88,1.74,9),Vector3(7.5,2.1,0))
	await foto("Windfang",Vector3(6.11,1.61,4.7),Vector3(7.12,1.24,0))
	for x in [6.8,7.44]:
		for z in [-6,-4,-1,0,1.34,2,2.4,3.8,4.6]:
			var p:=LAGE*Vector3(x,0,z)
			var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.8,p-Vector3.UP*1.5,1)
			var boden:=k.get_world_3d().direct_space_state.intersect_ray(q)
			if not boden.is_empty():print("WERKSTATT Boden ",x," ",z," ",boden.position.y-20.642)
	if not "--vorher" in args:await innen()
	for i in 60:await physics_frame
	print("WERKSTATT Ende Fehler=",fehler)
	quit(0 if fehler==0 else 1)

func innen():
	await foto("Annahme",Vector3(7.23,1.72,0.30),Vector3(3.63,1.54,-4.75))
	await foto("Tresen",Vector3(1.87,1.68,-1.05),Vector3(4.14,1.37,-5.24))

	var h=welt.innen.werkstatt
	if not is_instance_valid(h):
		_test("Aufbau",false,"Windfang fehlt")
		return
	# Vom Hof aus die tatsächliche feste Rückwand und den Tresen prüfen.
	var raum:=k.get_world_3d().direct_space_state
	for probe in [[Vector3(3.84,0.85,-3.0),Vector3(3.84,0.85,-5.5),-4.37,"Tresen dicht"],[Vector3(6.6,1.2,-6.8),Vector3(6.6,1.2,-7.8),-7.30,"Rückwand dicht"]]:
		var treffen:=raum.intersect_ray(PhysicsRayQueryParameters3D.create(LAGE*probe[0],LAGE*probe[1],1))
		var z:float=h.to_local(treffen.position).z if not treffen.is_empty() else INF
		_test(probe[3],absf(z-probe[2])<0.035,z)
	k.clear_current()
	welt.kamera.aktivieren()
	welt.stadt.fokus=welt.spieler
	welt.kamera.yaw=0.104
	welt.kamera.folge_yaw=NAN
	var s=welt.spieler
	s.global_position=LAGE*Vector3(7.5,0.28,4.22)
	s.velocity=Vector3.ZERO
	for i in 35:await physics_frame
	var start:Vector3=s.global_position
	var lauf=load("res://pruefung/hauslauf.gd").new()
	lauf.h=h
	lauf.w=welt
	lauf.figur=s
	var weg:=[Vector2(7.5,0.24),Vector2(6.78,-1.03),Vector2(4.5,-2.36),Vector2(4.4,-3.69)]
	var kunde:bool=await lauf._folge(weg)
	_test("Eintreten",kunde,h.to_local(s.global_position))
	_test("Theke",welt.innen.angebot(s.global_position).contains("Reifenservice"),welt.innen.angebot(s.global_position))
	_test("Beratung",h.beratung!=null and h.willkommen,h.beratung)
	_test("Kamera",welt.kamera._kamera.near<0.1,welt.kamera._kamera.near)
	var auto=welt.auto
	var alt:=Transform3D(auto.global_transform)
	var motor:float=auto.motorzustand
	auto.loch.fill(true)
	auto._luft(1.0)
	_test("Fremder Ort",h.repariere(auto).contains("Hof") and auto.loch[1],auto.reifen)
	auto.global_transform=LAGE*Transform3D(Basis.IDENTITY,Vector3(13.2,0.95,6.6))
	auto.linear_velocity=Vector3.RIGHT*2.0
	_test("In Bewegung",h.repariere(auto).contains("stillstehen") and auto.loch[1],auto.reifen)
	auto.linear_velocity=Vector3.ZERO
	welt.innen.letzter_wagen=auto
	welt.innen.wechsle(s)
	_test("Reifen",not auto.loch.has(true) and auto.reifen.count(1.0)==4 and is_equal_approx(auto._raeder[1].wheel_radius,auto._radius) and auto._raeder[1].get_child(0).scale.is_equal_approx(Vector3.ONE) and motor==auto.motorzustand,auto.reifen)
	_test("Seitenzug",is_zero_approx(auto._widerstand) and is_zero_approx(auto._zug),auto._zug)
	_test("Intakt",h.repariere(auto).contains("Ordnung"),auto.loch)
	auto.global_transform=alt
	PhysicsServer3D.body_set_state(auto.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,alt)
	weg.reverse()
	weg.pop_front()
	weg.append(Vector2(7.5,4.22))
	var raus:bool=await lauf._folge(weg)
	for i in 32:await physics_frame
	_test("Hinaus",raus and start.distance_to(s.global_position)<0.20 and welt.kamera._kamera.near>0.4,start.distance_to(s.global_position))
	_test("Tür geschlossen",h.zu and not h.schloss.disabled,h.tuer.position.x)
	_test("Durchgehend",lauf.groesster_schritt<0.25 and not lauf.sprung,lauf.groesster_schritt)
	for licht in [["Abend",19.8,0.0],["Nacht",23.0,0.0],["Regen",13.5,1.0]]:
		welt.wetter.stunde=licht[1]
		welt.wetter.naesse=licht[2]
		welt.wetter.regen=licht[2]
		welt.wetter._regen_ziel=licht[2]
		welt.wetter._stelle()
		await foto(licht[0]+"Hof",Vector3(3.88,1.74,9),Vector3(7.5,2.1,0))
		await foto(licht[0]+"Annahme",Vector3(7.23,1.72,0.30),Vector3(3.63,1.54,-4.75))
	# Mit unverändertem Regen die nahe 102 und den Außenweg kontrollieren.
	var haus=welt.innen.zuhause
	if not is_instance_valid(haus):
		_test("Haus im Regen",false,"102 nicht geladen")
		return
	for ort in [["WohnenRegen",Vector3(0.69,1.55,0.06),Vector3(-0.38,1.06,-3.6)],["TerrasseRegen",Vector3(1.63,1.53,-9.41),Vector3(-0.15,1.31,-5.45)]]:
		var blick:Transform3D=LAGE.affine_inverse()*haus.global_transform
		k.global_position=haus.to_global(ort[1])
		for i in 52:await process_frame
		await foto(ort[0],blick*ort[1],blick*ort[2])
	_test("Regen draußen",welt.wetter._tropfen.emitting and welt.wetter.regen>0.95,welt.wetter.regen)
