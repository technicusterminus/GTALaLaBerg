extends Sonderfahrzeug
## Die Staffel nutzt die Flugtasten des Hubschraubers. Auftrieb entsteht erst
## auf der Rollstrecke. Die kurzen Läufe sind auf die Spielflächen ausgelegt.
const JAEGER := preload("res://scripts/jaeger_modell.gd")
const MEHR := preload("res://scripts/mehrdecker.gd")
const GROSS := 6
var _pilot: Node3D
const GESCHOSS := preload("res://scripts/geschoss.gd")
const ABWURFPAUSE := 1.65
const EINSTIEG_BUG := Vector3(17.4,0,2.7)
# Spielwerte in der Reihenfolge von JAEGER.NAMEN, danach die B-52H.
# Abhebegeschwindigkeit, Beschleunigung, Reisetempo, Wendigkeit.
const FLUG := [
	Vector4(13,6.1,74,0.94),Vector4(14,6.0,82,0.79),Vector4(14.5,6.35,80,0.73),
	Vector4(12,5.25,67,0.89),Vector4(15,5.85,78,0.66),Vector4(13,5.35,71,0.81),
	Vector4(35,6.5,105,0.255),Vector4(10,4.4,49,1.05),Vector4(9,4.1,43,1.22)]
var typ := 0
var fliegt := false
var propeller: Node3D
var _fahrwerk: Node3D
var _zelle: Node3D
var _kamera_neu := false
var _arm_start := 0
var _abwurfvisier: Node2D
var _zielort := Vector3.INF
var _zielzeit := 0.0
var _einfahren := 0.0
var _leistung := 0.0
static var _spuren := {}


func _ready() -> void:
	art = Art.HUBSCHRAUBER
	sync_to_physics = false
	add_to_group("sonderfahrzeug")
	add_to_group("verletzbar")
	add_to_group("staffel")
	voll = 550.0 if typ==GROSS else 200.0
	leben = voll
	_feuer.visible = false
	_feuer.light_color = Color(1.0,0.64,0.21)
	_feuer.omni_range = 4.0
	_feuer.light_energy = 3.2
	_feuer.shadow_enabled = false
	for knoten: Node3D in [_koerper,_dreher,_heck,_feuer]:
		add_child(knoten)
	if typ==GROSS:
		var ebene := CanvasLayer.new()
		add_child(ebene)
		_abwurfvisier = Node2D.new()
		_abwurfvisier.visible = false
		ebene.add_child(_abwurfvisier)
		_abwurfvisier.draw.connect(_zeichne_abwurfvisier)
		_fahrwerk = preload("res://scripts/b52_modell.gd").baue(_koerper)
		# Drei Abschnitte je Halbflügel, damit der freie Raum vor der
		# gepfeilten Vorderkante am Boden begehbar bleibt.
		_form(Vector3(4,3.37,0),Vector3(36,3.73,3.08))
		_form(Vector3(-18,4.35,0),Vector3(10,1.88,1.9))
		_form(Vector3(-18.65,8.52,0),Vector3(3.7,7.15,0.4))
		for s: float in [-1,1]:
			for i in 3:
				var z := 5.65+i*9.0
				_form(Vector3(3.79-0.586*z,4.93-0.036*z-0.00185*z*z,z*s),
					Vector3(8.65-0.24*z,0.52,10.48),-0.53*s)
			for p: Vector3 in preload("res://scripts/b52_modell.gd").MOTORORTE:
				_form(Vector3(p.x,p.y,p.z*s),Vector3(4.5,1.35,2.77))
	else:
		var teile := JAEGER.baue(_koerper,typ) if typ<7 else MEHR.baue(_koerper,typ)
		if typ>=7: _pilot=teile.pilot
		_fahrwerk = teile.fahrwerk
		propeller = teile.propeller
		_zelle = teile.zelle
		var m: Vector4 = JAEGER.MASSE[typ] if typ<7 else MEHR.MASSE[typ-7]
		var f: Vector4 = JAEGER.FORM[typ] if typ<7 else MEHR.FORM[typ-7]
		if typ>=7: _form(Vector3(0.54,m.z+1.05,0),Vector3(1.35,0.18,m.y*0.94))
		_form(Vector3(0.45,m.z,0),Vector3(m.x*0.75,f.y*1.6,f.x*1.8))
		_form(Vector3(0.23,m.z-0.32,0),Vector3(1.38,0.20,m.y*0.95))
	for teil in _koerper.find_children("*","MeshInstance3D",true,false):
		_modelle.append(teil)
	_dauerton = AudioStreamPlayer3D.new()
	_dauerton.unit_size = 51.0 if typ==GROSS else 14.0
	_dauerton.max_distance = 390.0 if typ==GROSS else 200.0
	_dauerton.volume_db = -15.0
	add_child(_dauerton)
	var sorte := 2 if typ==GROSS else (1 if typ in [2,4] else 0)
	if not _spuren.has(sorte):
		_spuren[sorte] = _antrieb(sorte)
	_dauerton.stream = _spuren[sorte]


func _form(ort: Vector3, masse: Vector3, winkel := 0.0) -> void:
	var teil := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	teil.shape = box
	teil.position = ort
	teil.rotation.y = winkel
	add_child(teil)


## Drei synthetische Geräusche. Ein geglätteter Luftstrom überlagert
## die kurzen Zündimpulse der Kolbenmotoren oder das Turbinengeräusch.
static func _antrieb(sorte: int) -> AudioStreamWAV:
	const RATE := 16000
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 812+sorte
	var daten := PackedByteArray()
	daten.resize(RATE*2)
	var tief := 0.0
	var mittel := 0.0
	for i in RATE:
		var w := i*TAU/RATE
		var strom := zufall.randf_range(-1,1)
		tief += 0.046*(strom-tief)
		mittel += 0.20*(strom-mittel)
		var wert: float
		if sorte==2:
			wert = tief*3.0+mittel*0.74+strom*0.09+0.12*sin(78*w)+0.04*sin(83*w)+0.03*sin(733*w+sin(w*4))
		else:
			var a := w*(21 if sorte==1 else 28)
			var takt := a*(9 if sorte==1 else 6)+0.39*sin(a)
			var fluegel := sin(a*(3 if sorte==1 else 2))
			wert = 0.17*sin(a)+0.24*fluegel+0.22*sin(takt)+0.065*sin(takt*2.0)
			wert += (0.50*tief+0.39*mittel)*(1.0+0.39*fluegel)+0.033*strom
		daten.encode_s16(i*2,roundi(tanh(wert)*30200.0))
	var spur := AudioStreamWAV.new()
	spur.format = AudioStreamWAV.FORMAT_16_BITS
	spur.mix_rate = RATE
	spur.loop_mode = AudioStreamWAV.LOOP_FORWARD
	spur.loop_end = RATE
	spur.data = daten
	return spur


func _klang(faehrt: bool) -> void:
	if not faehrt:
		if _dauerton.playing: _dauerton.stop()
		return
	if not _dauerton.playing: _dauerton.play()
	_dauerton.pitch_scale = (0.71+0.63*_leistung)*(1.0+0.022*(typ%3))
	_dauerton.volume_db = -13.0+9.0*_leistung


func _faerbe(farbe: Color) -> void:
	var stoff := StandardMaterial3D.new()
	stoff.albedo_color = farbe
	for teil: MeshInstance3D in _modelle:
		teil.material_override = stoff


func _kufenabstand() -> float:
	return 0.0


func setze_fahrer(figur: Node3D) -> void:
	super.setze_fahrer(figur)
	if _pilot: _pilot.visible = figur!=null
	_kamera_neu = figur != null


func bezeichnung() -> String:
	if typ>=7: return MEHR.NAMEN[typ-7]
	return "B-52H" if typ==GROSS else JAEGER.NAMEN[typ]


func einstiegsabstand(p: Vector3) -> float:
	var distanz := p.distance_to(_lage)
	if typ==GROSS:
		var bug := _lage+vorwaerts()*EINSTIEG_BUG.x
		var seitlich := rechts()*EINSTIEG_BUG.z
		distanz = minf(distanz,minf(p.distance_to(bug+seitlich),p.distance_to(bug-seitlich)))
	return distanz


## Vor der Tragfläche statt unter ihr. Wenn rechts etwas im Weg steht,
## auf der anderen Seite aussteigen. Die Position enthält die Starthöhe.
func ausstiegspunkt() -> Vector3:
	var bug := _lage+vorwaerts()*(EINSTIEG_BUG.x if typ==GROSS else 2.6)
	var seite := rechts()*(3.25 if typ==GROSS else 2.8)
	var form := CapsuleShape3D.new()
	form.radius = 0.4
	form.height = 2.45
	var frage := PhysicsShapeQueryParameters3D.new()
	frage.shape = form
	frage.collision_mask = 17
	for ort: Vector3 in [bug+seite,bug-seite,_lage+seite,_lage-seite]:
		var y := _boden_y(ort)
		if not is_finite(y) or absf(y-_lage.y)>1.2: continue
		ort.y = y
		frage.transform = Transform3D(Basis.IDENTITY,ort+Vector3.UP*1.32)
		if get_world_3d().direct_space_state.intersect_shape(frage,1).is_empty():
			return ort+Vector3.UP*0.8
	return bug+seite+Vector3.UP*0.8


func steuerungstext() -> String:
	return bezeichnung()+" · W + Leertaste starten · A/D Kurve · Strg sinken · S bremsen"


func flughinweis() -> String:
	if kaputt: return bezeichnung()+" · Antrieb ausgefallen"
	if not fliegt:
		return bezeichnung()+"   {bewegen} vor + {springen} abheben   {einsteigen} aussteigen"
	var waffe := "{feuer} Bordwaffen"
	if not _flugbereit():
		waffe = "Zum Feuern höher steigen"
	elif typ==GROSS:
		var rest := ABWURFPAUSE-(Time.get_ticks_msec()*0.001-_letzter_schuss)
		waffe = "Nachladen %.1f s" % rest if rest>0 else "{feuer} Abwurf"
	elif not im_schussfeld():
		waffe = "Zum Feuern nach vorn schauen"
	return "%s   %d m   {springen} steigen   {heli_sinken} sinken   %s" % [bezeichnung(),roundi(_flughoehe),waffe]


func _flugbereit() -> bool:
	return fliegt and fahrer!=null and not kaputt and not gesperrt and is_finite(_flughoehe) \
			and _flughoehe>=(4.0 if typ==GROSS else 1.5)


## Das Fadenkreuz in der Bildschirmmitte gilt nur für die Jäger.
## Der Abwurf hat eine eigene, von der Blickrichtung unabhängige Anzeige.
func im_schussfeld() -> bool:
	if typ==GROSS or not _flugbereit(): return false
	return kamera==null or (vorwaerts().dot(kamera.vorwaerts())>0.72 and absf(kamera.pitch)<0.67)


func _abwurfstart() -> Vector3:
	return to_global(Vector3(0,0.85,0))


func _abwurftempo() -> Vector3:
	return vorwaerts()*tempo+Vector3.DOWN*4.0


func feuern() -> bool:
	var gross := typ==GROSS
	if not _flugbereit() or (not gross and not im_schussfeld()): return false
	var jetzt := Time.get_ticks_msec()*0.001
	if jetzt-_letzter_schuss < (ABWURFPAUSE if gross else 0.12): return false
	# Beim Abwurf löst erst ein neuer Tastendruck die nächste Ladung.
	if gross and Input.is_action_pressed("feuer") and not Input.is_action_just_pressed("feuer"):
		return false
	var start := _abwurfstart()
	var v := _abwurftempo()
	if not gross:
		_feuer.position = Vector3(1.95,(JAEGER.MASSE[typ] if typ<7 else MEHR.MASSE[typ-7]).z-0.27,2.4 if schuesse%2==0 else -2.4)
		start = _feuer.global_position
		var richtung := global_basis.x
		if kamera!=null:
			var strahl := kamera.blick_strahl()
			var ziel: Vector3 = strahl.von+strahl.richtung*440.0
			var aus: Array[RID] = [get_rid()]
			if fahrer is CollisionObject3D: aus.append(fahrer.get_rid())
			var frage := PhysicsRayQueryParameters3D.create(strahl.von,ziel,17,aus)
			var treffer := get_world_3d().direct_space_state.intersect_ray(frage)
			if not treffer.is_empty(): ziel = treffer.position
			richtung = start.direction_to(ziel)
			if richtung.dot(vorwaerts())<0.44: return false
		v = richtung*(270.0+tempo)
	var kugel := GESCHOSS.new()
	kugel.halter = self
	if fahrer is CollisionObject3D: kugel.ignoriere(fahrer)
	kugel.radius = 0.32 if gross else 0.079
	kugel.schwerkraft = 1.0 if gross else 0.0
	kugel.wucht = 155.0 if gross else 48.0
	kugel.wucht_radius = 14.0 if gross else 2.8
	kugel.add_to_group("abwurf" if gross else "bordgeschoss")
	var szene := get_tree().current_scene
	if szene==null: szene = get_parent()
	szene.add_child(kugel)
	kugel.global_position = start
	kugel.geschwindigkeit = v
	if gross:
		kugel.rotation.y = _gier
		kugel.scale.x = 2.6
		Ton.einmal(get_tree(),"SFX_Schuss_Rakete",start,0.0,0.69)
	else:
		_feuer.visible = true
		Ton.einmal(get_tree(),"SFX_Schuss_Maschine",start,-2.0)
	_letzter_schuss = jetzt
	schuesse += 1
	return true


## Näherung der Bildschirmposition auf der Spielkarte. Die Vorschau
## tastet dieselbe Flugkurve wie das Geschoss in kurzen Abschnitten ab.
func _abwurfvorschau(dt: float) -> void:
	_abwurfvisier.visible = _flugbereit() and kamera!=null and kamera._kamera.current
	if not _abwurfvisier.visible:
		_zielzeit = 0.0
		return
	_zielzeit -= dt
	if _zielzeit<=0.0:
		_zielzeit = 0.075
		_zielort = Vector3.INF
		var start := _abwurfstart()
		var v := _abwurftempo()
		var frage := PhysicsRayQueryParameters3D.create(start,start,17,[get_rid()])
		if fahrer is CollisionObject3D: frage.exclude = [get_rid(),fahrer.get_rid()]
		for i in 16:
			var t := GESCHOSS.LEBENSDAUER*float(i+1)/16.0
			frage.from = frage.to
			frage.to = start+v*t+Vector3.DOWN*(0.5*GESCHOSS.SCHWERKRAFT*t*(t+dt))
			var treffer := get_world_3d().direct_space_state.intersect_ray(frage)
			if not treffer.is_empty():
				_zielort = treffer.position
				break
	_abwurfvisier.queue_redraw()


func _zeichne_abwurfvisier() -> void:
	if not _zielort.is_finite() or kamera==null or kamera._kamera.is_position_behind(_zielort):
		return
	var punkt := kamera._kamera.unproject_position(_zielort)
	var farbe := Color("#ffc165") if Time.get_ticks_msec()*0.001-_letzter_schuss<ABWURFPAUSE else Color("#bcffdb")
	_abwurfvisier.draw_arc(punkt,13.0,0,TAU,36,Color(0,0,0,0.68),4.0,true)
	_abwurfvisier.draw_arc(punkt,13.0,0,TAU,36,farbe,1.8,true)
	_abwurfvisier.draw_circle(punkt,2.3,farbe)


func _flugansicht() -> void:
	if kamera == null: return
	if _kamera_neu:
		kamera.hoehe = 9.2 if typ==GROSS else 3.45
		kamera.abstand_setzen(57.0 if typ==GROSS else 16.8)
		kamera.yaw = _gier-PI*0.5
		kamera.pitch = -0.38 if typ==GROSS else -0.19
		kamera.global_position = _lage+Vector3.UP*kamera.hoehe
		_kamera_neu = false
		_arm_start = 3
	# Der Federarm braucht ein Physikbild zum Prüfen der neuen Länge.
	# Seine normale Ausfahrgrenze von 6 m/s würde das Heck lange verdecken.
	if _arm_start>0:
		Kamerafuehrung.laenge = -1.0
		_arm_start -= 1
	kamera.folge_yaw = _gier-PI*0.5 if tempo>1.0 else NAN


func _hubschrauber(dt: float, pilot: bool) -> void:
	if _feuer.visible and Time.get_ticks_msec()*0.001-_letzter_schuss>0.055:
		_feuer.visible = false
	if typ==GROSS and (pilot or _abwurfvisier.visible):
		_abwurfvorschau(dt)
	if not pilot and not fliegt and tempo==0.0 and is_zero_approx(_flughoehe) and _leistung==0.0:
		return
	if pilot:
		_flugansicht()
	var daten: Vector4 = FLUG[typ]
	var gross := typ==GROSS
	var gas := clampf(_schub,-1,1) if pilot else -1.0
	var ziehen := clampf(_steigen,-1,1) if pilot else -1.0
	var lenken := clampf(_drehen,-1,1) if pilot else 0.0
	var last := maxf(gas,tempo/daten.z)*0.82+0.18 if pilot else 0.0
	_leistung = move_toward(_leistung,last,dt*(0.68 if gross else 1.65))
	if propeller != null:
		_drehphase = fposmod(_drehphase+dt*_leistung*(83.0+typ*1.75),TAU)
		propeller.rotation.x = _drehphase
	var bremsen := 10.5 if gross else 13.5
	var ziel := maxf(gas,0.0)*(daten.z if fliegt else daten.x+2.0)
	var kraft := daten.y
	if fliegt:
		# Im Landeanflug auf der Tragfläche bleiben, erst am Boden ausrollen.
		ziel = maxf(ziel,daten.x*(0.69 if gas<0 else 0.89))
		kraft = daten.y*(1.0 if gross else 1.6)
	if gas<0: kraft = bremsen
	tempo = move_toward(tempo,ziel,kraft*dt)
	var lenkrate := (0.24 if gross else 0.88)*smoothstep(0.0,3.5,tempo)
	if fliegt:
		lenkrate = daten.w*lerpf(1.0,0.62,tempo/daten.z)
	_gier += lenken*lenkrate*dt
	var ort := _weiter(dt,29.0 if gross else 6.5,bremsen)
	if tempo>0.0 and test_move(global_transform,ort-_lage,null,0.005):
		ort = _lage
		tempo = 0.0
	var boden := _boden_y(ort)
	if not is_finite(boden):
		# Durch die Ladelücke horizontal weiterfliegen, nie ins Leere sinken.
		if fliegt:
			_setze_position(ort)
		else:
			tempo = 0.0
		_sinkflug = 0.0
		return
	var h := maxf(0.0,ort.y-boden)
	if not fliegt and ziehen>0.05 and tempo>=daten.x:
		fliegt = true
		_sinkflug = 2.45
	if not fliegt and h>0.6:
		fliegt = true
	if fliegt:
		var auftrieb := smoothstep(daten.x*0.63,daten.x,tempo)
		var vz := ziehen*(12.0 if gross else 16.0) if ziehen>0 else ziehen*10.0
		vz = lerpf(-9.0,vz,auftrieb)
		if not pilot: vz = -13.0
		vz = minf(vz,maxf(0.0,(210.0-h)*1.5))
		_sinkflug = lerpf(_sinkflug,vz,1.0-exp(-(2.15 if gross else 3.1)*dt))
		if pilot and _sinkflug<0.0:
			_sinkflug = maxf(_sinkflug,-0.78-1.6*h)
		ort.y += _sinkflug*dt
	if not fliegt or (ort.y<=boden+0.012 and _sinkflug<=0.0):
		fliegt = false
		ort.y = boden
		_sinkflug = 0.0
	_flughoehe = maxf(0.0,ort.y-boden)
	var frei := smoothstep(0.2,12.0 if gross else 4.0,_flughoehe)
	var weich := 1.0-exp(-(1.91 if gross else 3.55)*dt)
	_roll = lerpf(_roll,-lenken*(0.32 if gross else 0.76),weich)*frei
	_nick = lerpf(_nick,clampf(atan2(_sinkflug,maxf(tempo,1.0)),-0.28,0.31),weich)*frei
	if _zelle != null:
		_zelle.rotation.z = JAEGER.NEIGUNG*(1.0-smoothstep(0.05,1.4,_flughoehe))
	var einziehen := smoothstep(3.0,8.0,_flughoehe)
	_einfahren = move_toward(_einfahren,einziehen,dt*(0.95 if gross else 1.5))
	if _flughoehe < 3.0:
		_einfahren = minf(_einfahren,_flughoehe/3.0)
	if typ<7:
		_fahrwerk.position.y = _einfahren*(1.95 if gross else 1.09)
		_fahrwerk.visible = _einfahren<0.999
	_setze_position(ort)
