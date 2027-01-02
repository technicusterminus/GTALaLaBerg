extends Sonderfahrzeug
## Der Zeppelin fährt mit neutralem Auftrieb. Ohne Steuereingabe klingt
## die Vertikalbewegung langsam ab, die Blickrichtung bleibt frei.
const MODELL := preload("res://scripts/luftschiff_modell.gd")
const LIEGEPLATZ := Vector3(-193,0.93,-10)
const HOEHE_MAX := 175.0
const SPITZE := 25.0
var _lenkung := 0.0
var _motor := 0.0
var _ansicht := false
var _armstart := 0


func _ready() -> void:
	art = Art.HUBSCHRAUBER
	sync_to_physics = false
	add_to_group("sonderfahrzeug")
	add_to_group("verletzbar")
	add_to_group("staffel")
	add_to_group("luftschiff")
	voll = 320.0
	leben = voll
	_feuer.visible = false
	for knoten: Node3D in [_koerper,_dreher,_heck,_feuer]:
		add_child(knoten)
	MODELL.new().montiere(_koerper,_dreher,_heck)
	for knoten: Node3D in [_koerper,_dreher,_heck]:
		for netz: MeshInstance3D in knoten.find_children("*","MeshInstance3D",true,false):
			_modelle.append(netz)
	# Die Hülle folgt den sichtbaren Spanten. Unter Bug und Heck bleibt
	# der Weg zur Gondel frei, auch solange das Schiff am Boden liegt.
	var punkte := PackedVector3Array()
	for spant: Vector2 in MODELL.SPANTEN:
		for i in 12:
			punkte.append(MODELL.punkt(spant,TAU*i/12.0))
	var form := ConvexPolygonShape3D.new()
	form.points = punkte
	var teil := CollisionShape3D.new()
	teil.shape = form
	add_child(teil)
	_box(Vector3(0,1.51,0),Vector3(9.4,2.50,2.42))
	_box(Vector3(-24.6,MODELL.ACHSE,0),Vector3(6.7,14.4,0.32))
	_box(Vector3(-24.6,MODELL.ACHSE,0),Vector3(6.7,0.32,11.50))
	for s: float in [-1,1]:
		_box(Vector3(-5.4,3.8,3.65*s),Vector3(2.84,1.12,1.09))
	_dauerton = Ton.schleife(self,"SFX_Motor",-8.0)
	if _dauerton!=null:
		_dauerton.unit_size = 34.0
		_dauerton.max_distance = 230.0


func _box(p: Vector3,m: Vector3) -> void:
	var form := BoxShape3D.new()
	form.size = m
	var teil := CollisionShape3D.new()
	teil.shape = form
	teil.position = p
	add_child(teil)


func _klang(faehrt: bool) -> void:
	if _dauerton==null: return
	if not faehrt:
		if _dauerton.playing: _dauerton.stop()
		return
	if not _dauerton.playing: _dauerton.play()
	_dauerton.pitch_scale = 0.58+0.41*_motor
	_dauerton.volume_db = -15.0+9.0*_motor


func _faerbe(farbe: Color) -> void:
	var stoff := StandardMaterial3D.new()
	stoff.albedo_color = farbe
	for teil: MeshInstance3D in _modelle:
		teil.material_override = stoff


func _kufenabstand() -> float:
	return 0.0


func bezeichnung() -> String:
	return "Luftschiff LLB"


func einstiegsabstand(p: Vector3) -> float:
	var tuer := _lage+vorwaerts()*MODELL.TUER
	return minf(p.distance_to(tuer+rechts()*2.2),p.distance_to(tuer-rechts()*2.2))


func ausstiegspunkt() -> Vector3:
	var tuer := _lage+vorwaerts()*MODELL.TUER
	var form := CapsuleShape3D.new()
	form.radius = 0.38
	form.height = 2.45
	var frage := PhysicsShapeQueryParameters3D.new()
	frage.shape = form
	frage.collision_mask = 17
	for s: float in [1,-1,1.55,-1.55]:
		var ort := tuer+rechts()*2.60*s
		var y := _boden_y(ort)
		if not is_finite(y) or absf(y-_lage.y)>1.25: continue
		ort.y = y
		frage.transform = Transform3D(Basis.IDENTITY,ort+Vector3.UP*1.30)
		if get_world_3d().direct_space_state.intersect_shape(frage,1).is_empty():
			return ort+Vector3.UP*0.8
	return tuer+rechts()*2.60+Vector3.UP*0.8


func setze_fahrer(figur: Node3D) -> void:
	super.setze_fahrer(figur)
	_ansicht = figur!=null


func steuerungstext() -> String:
	return "Luftschiff LLB · Leertaste steigen · Strg sinken · W/S Schub · A/D drehen"


func flughinweis() -> String:
	if kaputt: return "Luftschiff LLB · Notlandung"
	if not is_finite(_flughoehe) or _flughoehe<0.08:
		return "Luftschiff LLB   {springen} abheben   {einsteigen} aussteigen"
	return "LLB   %d m   {bewegen} fahren und drehen   {springen} steigen   {heli_sinken} landen" % roundi(_flughoehe)


func _flugansicht() -> void:
	if kamera==null: return
	if _ansicht:
		kamera.hoehe = 10.1
		kamera.abstand_setzen(54.0)
		kamera.yaw = _gier-PI*0.5+0.83
		kamera.pitch = -0.37
		kamera.global_position = _lage+Vector3.UP*kamera.hoehe
		_armstart = 3
		_ansicht = false
	if _armstart>0:
		Kamerafuehrung.laenge = -1.0
		_armstart -= 1
	kamera.folge_yaw = _gier-PI*0.5 if absf(tempo)>1.0 else NAN


func _hubschrauber(dt: float,pilot: bool) -> void:
	if not pilot and tempo==0.0 and _motor==0.0 and is_zero_approx(_flughoehe): return
	if pilot: _flugansicht()
	var hoch := clampf(_steigen,-1,1) if pilot else -1.0
	var gas := clampf(_schub,-1,1) if pilot else 0.0
	var kurve := clampf(_drehen,-1,1) if pilot else 0.0
	var frei := smoothstep(0.10,3.7,_flughoehe) if is_finite(_flughoehe) else 0.0
	_motor = move_toward(_motor,(0.18+0.82*maxf(absf(gas),absf(hoch)*0.58)) if pilot else 0.0,dt*0.55)
	_drehphase = fposmod(_drehphase+dt*_motor*36.0,TAU)
	_dreher.rotation.x = _drehphase
	_heck.rotation.x = -_drehphase
	_lenkung = lerpf(_lenkung,kurve*0.29*frei,1.0-exp(-1.32*dt))
	var drehung := _lenkung*dt
	var soll := gas*(SPITZE if gas>=0.0 else 6.0)*frei
	var bremsen := 4.8 if gas*tempo<0.0 or frei<0.85 else 1.65
	tempo = move_toward(tempo,soll,(bremsen if absf(soll)<absf(tempo) else 2.65)*dt)
	var ort := _weiter(dt,31.0,1.65)
	var lage := global_transform
	lage.basis = Basis(Vector3.UP,drehung)*lage.basis
	if test_move(lage,ort-_lage,null,0.006,true):
		ort = _lage
		tempo = 0.0
		_lenkung = 0.0
	else:
		_gier += drehung
	var boden := _boden_y(ort)
	if not is_finite(boden):
		tempo = 0.0
		_sinkflug = 0.0
		return
	var h := maxf(0.0,ort.y-boden)
	var hub := hoch*(6.4 if hoch>0 else 5.1) if pilot else -7.5
	hub = minf(hub,maxf(0.0,HOEHE_MAX-h))
	_sinkflug = lerpf(_sinkflug,hub,1.0-exp(-1.85*dt))
	_sinkflug = clampf(_sinkflug,-0.52-h*1.2,maxf(0.0,(HOEHE_MAX-h)*1.1))
	if absf(_sinkflug)<0.008: _sinkflug = 0.0
	lage.origin = ort
	if _sinkflug!=0 and test_move(lage,Vector3.UP*_sinkflug*dt,null,0.005):
		_sinkflug = 0.0
	ort.y = maxf(boden,ort.y+_sinkflug*dt)
	_flughoehe = ort.y-boden
	if _flughoehe<0.038 and _sinkflug<=0:
		ort.y = boden
		_flughoehe = 0.0
		_sinkflug = 0.0
		tempo = 0.0
	var weich := 1.0-exp(-1.20*dt)
	_nick = lerpf(_nick,_sinkflug*0.011,weich)*frei
	_roll = lerpf(_roll,-_lenkung*0.32,weich)*frei
	_setze_position(ort)
