extends Node3D
## Außenleiter rechts neben der Eingangsgalerie. Lokales +Z zeigt aufs Dach.
## Der Ursprung sitzt auf der Nordwand des LoD2-Baus, auf Höhe des Vorplatzes.
const FUSS := Vector3(-1589.3607, 28.318, 118.8197)
const WINKEL := 0.3197
const HOEHE := 33.1839 - FUSS.y
const STUFEN := 16
const TRITT := HOEHE / STUFEN
const RUECKEN := -0.687
const UNTEN := Vector3(0, 0.044, -1.32)
const OBEN := Vector3(0, HOEHE + 0.044, 1.10)
const HELI := Vector3(-1590, 33.1839, 156)
const TEMPO := 1.87
const STAHL := Color("b0bfc4")
const DUNKEL := Color("354957")
const WARNUNG := Color("f5b62a")
const WEISS := Color("f7fbf6")
var _teile := {}
var _weg := Curve3D.new()
var _laenge := 0.0
var _entfernung := 0.0
var _richtung := 0
var _einstieg := false
var _waffe := false
var _p: Spieler
var _welt
var _sk: Skeleton3D
var _glieder: Array[PackedInt32Array] = []
var _anim: AnimationPlayer
var _modus := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
var _letzter_tritt := 0


func _ready() -> void:
	name = "KlinikumDachleiter"
	_welt = get_parent().get_parent()
	global_transform = Transform3D(Basis(Vector3.UP, WINKEL), FUSS)
	_weg.bake_interval = 0.03
	_weg.add_point(UNTEN)
	_weg.add_point(Vector3(0, 0.074, RUECKEN))
	_weg.add_point(Vector3(0, HOEHE + 0.065, RUECKEN))
	_weg.add_point(Vector3(0, HOEHE + 0.065, 0.21))
	_weg.add_point(OBEN)
	_laenge = _weg.get_baked_length()
	_baue()
	_an(false)


func _an(an: bool) -> void:
	set_process(an)
	set_physics_process(an)
	set_process_unhandled_input(an)


func aktiv() -> bool:
	return is_instance_valid(_p)


func angebot(p: Vector3) -> String:
	if aktiv() or p.distance_squared_to(FUSS) > 40.0:
		return ""
	var q := to_local(p)
	if absf(q.x) > 1.08:
		return ""
	if q.z > -2.95 and q.z < -0.53 and absf(q.y) < 0.18:
		return "E  Dachleiter hoch · Hubschrauber"
	if q.z > 0.48 and q.z < 2.45 and absf(q.y-HOEHE) < 0.16:
		return "E  Dachleiter hinunter · Klinikum"
	return ""


func _boden_frei(ort: Vector3, s: Spieler) -> bool:
	var p := to_global(ort)
	var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.35, p-Vector3.UP*0.35, 1, [s.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and absf(float(hit.position.y)-p.y+0.044)<0.05


func wechsle(s: Spieler) -> bool:
	if aktiv():
		if s != _p:
			return false
		_richtung *= -1
		return true
	if angebot(s.global_position).is_empty():
		return false
	# Angebot verbrauchen, auch wenn gerade der Sektor ausgeladen wird.
	if not s.kann_interagieren() or not s.is_on_floor() or not s.is_physics_processing() or _welt.kamera.ziel != s:
		return true
	if not _boden_frei(UNTEN,s) or not _boden_frei(OBEN,s):
		Schaden.rueckmeldung(get_tree(), "Dachleiter · Zugang blockiert")
		return true
	if not s.ducke(false):
		return true
	_p = s
	_richtung = 1 if to_local(s.global_position).y < 1.0 else -1
	_entfernung = 0.0 if _richtung == 1 else _laenge
	_einstieg = true
	_letzter_tritt = roundi(to_local(s.global_position).y / TRITT)
	s.gesperrt = true
	s.set_physics_process(false)
	s.velocity = Vector3.ZERO
	s.wird_versetzt.connect(_ende)
	_waffe = s.waffe.visible
	s.waffe.hide()
	s._zielt_bis = 0.0
	_rig(s._figur)
	_an(true)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not aktiv() or _welt.karte.voll or _welt.karte.menue_offen:
		return
	if event.is_action_pressed("ansprechen"):
		wechsle(_p)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not aktiv() or _welt.karte.voll or _welt.karte.menue_offen:
		return
	_welt.hud.hinweis = "E  Umkehren · " + ("zum Hubschrauber" if _richtung > 0 else "zum Vorplatz")
	var kamera := _p.kamera
	var anteil := 1.0 - exp(-7.0*delta)
	kamera.yaw = lerp_angle(kamera.yaw, WINKEL+PI-0.18, anteil)
	kamera.pitch = lerpf(kamera.pitch, -0.16 if _richtung > 0 else -0.36, anteil)


func _physics_process(delta: float) -> void:
	if not aktiv():
		_ende()
		return
	if not _p._aktiv or _p.ist_ausgeschaltet() or (_p._figur != null and _p._figur.liegt()) or _welt.kamera.ziel != _p or _welt.drehbuch.kino.nimmt_eingaben():
		_ende()
		return
	if _welt.karte.voll or _welt.karte.menue_offen:
		return
	if Input.is_action_just_pressed("vorwaerts"):
		_richtung = 1
	elif Input.is_action_just_pressed("rueckwaerts"):
		_richtung = -1
	var schritt := minf(0.10, TEMPO*delta)
	var wo := _p.global_position
	if not _einstieg:
		_entfernung = clampf(_entfernung + _richtung*schritt, 0.0, _laenge)
	var soll := to_global(_weg.sample_baked(_entfernung))
	# Mit der bestehenden Kapsel bewegen. Fremde Hindernisse durchqueren
	# wir auch dann nicht, wenn sich während des Abstiegs etwas davorstellt.
	var stoss := _p.move_and_collide(wo.move_toward(soll, schritt)-wo)
	if stoss != null and _p.global_position.distance_to(soll) > 0.012:
		Schaden.rueckmeldung(get_tree(), "Dachleiter · Weg versperrt")
		_ende()
		return
	_p._koerper.rotation.y = lerp_angle(_p._koerper.rotation.y, WINKEL+PI, 1.0-exp(-15.0*delta))
	var q := to_local(_p.global_position)
	var tritt := clampi(roundi(q.y/TRITT), 0, STUFEN)
	if tritt != _letzter_tritt:
		preload("res://scripts/klaenge.gd").spiele(get_tree(),"Sprosse",_p.global_position,-12.0,6.0,40.0)
		_letzter_tritt = tritt
	_pose(q,delta)
	if _p.global_position.distance_to(soll) > 0.006:
		return
	_einstieg = false
	if (_entfernung >= _laenge and _richtung > 0) or (_entfernung <= 0.0 and _richtung < 0):
		if _richtung > 0:
			var heli = _welt.hubschrauber
			if is_instance_valid(heli) and not heli.kaputt and heli.position_jetzt().distance_to(HELI) < 7.0:
				# Auf dem Dach ist die Figur noch zu Fuß. Im Heli steigt sie mit dem rechten Trigger.
				var pad = get_node("/root/Gamepad")
				var einsteigen: String = pad.zeichen("einsteigen").replace("ps_dreieck","Dreieck")
				var steigen: String = pad.zeichen("gas" if pad.aktiv else "springen")
				Schaden.rueckmeldung(get_tree(), "Rettungsheli frei · %s einsteigen · %s steigen · %s sinken" % [
						einsteigen, steigen, pad.zeichen("heli_sinken")])
		_ende()


func _ende() -> void:
	_an(false)
	if is_instance_valid(_anim):
		_anim.callback_mode_process = _modus
	_anim = null
	_sk = null
	_glieder.clear()
	if aktiv():
		_p.wird_versetzt.disconnect(_ende)
		_p.gesperrt = _welt.drehbuch.kino.nimmt_eingaben()
		_p.set_physics_process(_p._aktiv)
		_p.waffe.visible = _waffe and not _p._weggesteckt
		if _p._figur != null and not _p._figur.liegt():
			_p._figur.spiele("Idle")
	_p = null


func _exit_tree() -> void:
	if aktiv() and is_instance_valid(_welt):
		_ende()

## Pro Arm und Bein zwei Gelenke. Je zwei aufeinanderfolgende Tritte
## bleiben während der Stützphase ortsfest, auch beim Richtungswechsel.
func _rig(f: Figur) -> void:
	if f == null or f._anim == null:
		return
	_anim = f._anim
	_modus = _anim.callback_mode_process
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	f.ziele_im_gehen(false)
	f.spiele("Walk")
	if not f.echt:
		return
	var skelette := f.find_children("*", "Skeleton3D", true, false)
	if skelette.is_empty():
		return
	_sk = skelette[0] as Skeleton3D
	for seite: String in ["_l","_r"]:
		for namen in [["upperarm","lowerarm","hand"],["thigh","calf","foot"]]:
			var k := PackedInt32Array()
			for teil: String in namen:
				k.append(_sk.find_bone(teil+seite))
			_glieder.append(k)


func _pose(q: Vector3, delta: float) -> void:
	if not is_instance_valid(_anim):
		return
	_anim.advance(delta)
	if _sk == null:
		return
	var rig := _sk.global_transform.affine_inverse() * global_transform
	var gewicht := 1.0 - smoothstep(0.10, 0.57, absf(q.z-RUECKEN))
	if gewicht < 0.002:
		return
	for i in 4:
		var hand := i%2 == 0
		var seite := 1.0 if i < 2 else -1.0
		var offset := 0.0 if i in [0,3] else 1.0
		var phase := (q.y/TRITT-offset)*0.5
		var wechsel := smoothstep(0.18,0.73, fposmod(phase,1.0))
		var stufe := (floorf(phase)+wechsel)*2.0+offset
		var heben := sin(PI*wechsel)
		var ziel := Vector3(seite*0.15, maxf(0.0,stufe*TRITT)+0.097, -0.432-0.09*heben)
		if hand:
			ziel = Vector3(seite*0.244, stufe*TRITT + 5.0*TRITT, -0.312-0.08*heben)
			var griff := smoothstep(HOEHE,HOEHE+0.29,ziel.y)
			ziel.x += 0.157*seite*griff
			ziel.y = minf(ziel.y,HOEHE+1.15)
		var pol := Vector3(seite*0.55,-0.87,-0.52) if hand else Vector3(seite*0.26,0.18,1.0)
		_beuge(_glieder[i], rig*ziel, rig.basis*pol, gewicht)


func _beuge(k: PackedInt32Array, ziel: Vector3, pol: Vector3, gewicht: float) -> void:
	if k.has(-1):
		return
	var oben := _sk.get_bone_global_pose(k[0])
	var mitte := _sk.get_bone_global_pose(k[1])
	var ende := _sk.get_bone_global_pose(k[2])
	var a := oben.origin.distance_to(mitte.origin)
	var b := mitte.origin.distance_to(ende.origin)
	var richtung := oben.origin.direction_to(ziel)
	if minf(a,b)<0.008 or richtung.length_squared()<0.001:
		return
	var d := clampf(oben.origin.distance_to(ziel),absf(a-b)+0.008,a+b-0.002)
	var x := (a*a+d*d-b*b)/(2.0*d)
	var gelenk := richtung*x + pol.slide(richtung).normalized()*sqrt(maxf(0.0,a*a-x*x))
	var drehen := Quaternion(oben.origin.direction_to(mitte.origin),gelenk.normalized())
	_drehe_gelenk(k[0],Quaternion.IDENTITY.slerp(drehen,gewicht))
	mitte = _sk.get_bone_global_pose(k[1])
	ende = _sk.get_bone_global_pose(k[2])
	drehen = Quaternion(mitte.origin.direction_to(ende.origin),(richtung*d-gelenk).normalized())
	_drehe_gelenk(k[1],Quaternion.IDENTITY.slerp(drehen,gewicht))


## Nur die Rotation ändern. Das Rückrechnen ganzer globaler Posen kann
## bei jedem Tritt Rundungsfehler auf die Längen der Gliedmaßen addieren.
func _drehe_gelenk(index: int, drehung: Quaternion) -> void:
	var eltern := _sk.get_bone_parent(index)
	var basis := _sk.get_bone_global_pose(eltern).basis.get_rotation_quaternion() if eltern>=0 else Quaternion.IDENTITY
	var lokal := basis.inverse()*drehung*basis
	_sk.set_bone_pose_rotation(index,(lokal*_sk.get_bone_pose_rotation(index)).normalized())


func _profil(p: Vector3, groesse: Vector3, farbe: Color, drehung := 0.0) -> void:
	if not _teile.has(farbe):
		_teile[farbe] = []
	_teile[farbe].append(Transform3D(Basis(Vector3.UP,drehung).scaled_local(groesse),p))


func _sperre(traeger: StaticBody3D, p: Vector3, groesse: Vector3) -> void:
	var form := CollisionShape3D.new()
	form.position = p
	var kiste := BoxShape3D.new()
	kiste.size = groesse
	form.shape = kiste
	traeger.add_child(form)


func _baue() -> void:
	var traeger := StaticBody3D.new()
	traeger.name = "Verankerung"
	add_child(traeger)
	_sperre(traeger,Vector3(0,HOEHE*0.5,-0.158),Vector3(0.88,HOEHE,0.316))
	for seite in [-1.0,1.0]:
		var x := float(seite)*0.412
		_profil(Vector3(x,HOEHE*0.5+0.51,-0.265),Vector3(0.052,HOEHE+1.30,0.078),STAHL)
		_profil(Vector3(x,0.12,-0.265),Vector3(0.072,0.37,0.093),DUNKEL)
		for y in [0.39,1.74,3.21,HOEHE-0.24]:
			_profil(Vector3(x,y,-0.01),Vector3(0.17,0.216,0.06),DUNKEL)
			_profil(Vector3(x,y,-0.129),Vector3(0.059,0.075,0.255),STAHL)
			_profil(Vector3(x,y,-0.312),Vector3(0.030,0.030,0.02),DUNKEL)
		# Gelbe Handläufe fassen die Dachkante beidseitig ein.
		_profil(Vector3(x,HOEHE+0.67,-0.265),Vector3(0.063,1.04,0.09),WARNUNG)
		_profil(Vector3(x,HOEHE+1.16,0.22),Vector3(0.064,0.065,1.036),WARNUNG)
		_profil(Vector3(x,HOEHE+0.58,0.70),Vector3(0.061,1.17,0.071),STAHL)
		_profil(Vector3(x,HOEHE+0.018,0.70),Vector3(0.136,0.042,0.155),DUNKEL)
		_sperre(traeger,Vector3(x,HOEHE+0.590,0.22),Vector3(0.062,1.18,1.036))
	for i in range(1,STUFEN+1):
		var y := TRITT*i-0.022
		_profil(Vector3(0,y,-0.26),Vector3(0.812,0.042,0.089),WARNUNG if i==1 or i==STUFEN else STAHL)
		_profil(Vector3(0,y+0.022,-0.259),Vector3(0.728,0.008,0.052),DUNKEL)
	_profil(Vector3(0,HOEHE-0.021,-0.105),Vector3(0.76,0.044,0.246),STAHL)
	# Ein H-Schild am Fuß und gemalte Richtungspfeile als Wegweiser
	# am Ausstieg. Keine Leuchtsäule oder Markierung im Kamerabild.
	_profil(Vector3(0.84,1.68,-0.054),Vector3(0.53,0.55,0.121),DUNKEL)
	for x in [0.745,0.935]:
		_profil(Vector3(x,1.68,-0.119),Vector3(0.053,0.312,0.018),WEISS)
	_profil(Vector3(0.84,1.68,-0.119),Vector3(0.19,0.051,0.018),WEISS)
	var nach := to_local(HELI) - OBEN
	nach.y = 0
	nach = nach.normalized()
	var rechts := Vector3.UP.cross(nach)
	var gier := atan2(nach.x,nach.z)
	for i in 5:
		var p := Vector3(0,HOEHE+0.009,1.10)+nach*(2.5+6.6*i)
		_profil(p,Vector3(0.087,0.016,0.98),WARNUNG,gier)
		for seite in [-1.0,1.0]:
			_profil(p+nach*0.35+rechts*float(seite)*0.136,Vector3(0.087,0.016,0.45),WARNUNG,gier-float(seite)*0.75)
	for farbe: Color in _teile:
		var instanzen := MultiMesh.new()
		instanzen.transform_format = MultiMesh.TRANSFORM_3D
		var profil := BoxMesh.new()
		var stoff := StandardMaterial3D.new()
		stoff.albedo_color = farbe
		stoff.roughness = 0.38 if farbe == STAHL else 0.69
		stoff.metallic = 0.62 if farbe == STAHL else 0.18
		profil.material = stoff
		instanzen.mesh = profil
		instanzen.instance_count = _teile[farbe].size()
		for i in instanzen.instance_count:
			instanzen.set_instance_transform(i,_teile[farbe][i])
		var gruppe := MultiMeshInstance3D.new()
		gruppe.multimesh = instanzen
		gruppe.visibility_range_end = 145.0
		gruppe.visibility_range_end_margin = 8.0
		add_child(gruppe)
	_teile.clear()
