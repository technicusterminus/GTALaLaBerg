extends Sonderfahrzeug
## Der Senkrechtstarter nutzt dieselbe Eingabebelegung wie der Hubschrauber.
## Das schwenkende Düsenpaar übernimmt beim Abbremsen wieder den Auftrieb.
const Modell := preload("res://scripts/duese_modell.gd")
const SPITZE := 94.0
const SCHUB := 19.0
const BREMSEN := 27.0
const HOEHE_MAX := 185.0
var _fahrwerk := Node3D.new()
var _blick_setzen := false
static var _strahlton: AudioStreamWAV


func _ready() -> void:
	art = Art.HUBSCHRAUBER
	sync_to_physics = false
	add_to_group("sonderfahrzeug")
	add_to_group("verletzbar")
	add_to_group("duesenjet")
	voll = 245.0
	leben = voll
	_feuer.visible = false
	for knoten: Node3D in [_koerper,_dreher,_heck,_fahrwerk,_feuer]:
		add_child(knoten)
	Modell.new().montiere(_koerper,_dreher,_heck,_fahrwerk,_modelle)
	_dreher.rotation.z = PI*0.5
	_heck.rotation.z = PI*0.5
	# Beim Einstieg seitlich vor dem Flügel bleibt Platz für die Figur.
	_form(Vector3(0.10,1.30,0),Vector3(7.5,1.38,1.53))
	_form(Vector3(-0.88,1.32,0),Vector3(3.92,0.86,2.51))
	_form(Vector3(-1.54,1.37,0),Vector3(1.6,0.20,7.56))
	_form(Vector3(1.23,1.99,0),Vector3(1.87,0.73,0.86))
	_dauerton = AudioStreamPlayer3D.new()
	_dauerton.unit_size = 12.0
	_dauerton.max_distance = 185.0
	_dauerton.volume_db = -12.0
	add_child(_dauerton)
	if _strahlton == null:
		_strahlton = _triebwerk()
	_dauerton.stream = _strahlton


func _form(ort: Vector3, masse: Vector3) -> void:
	var teil := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	teil.shape = box
	teil.position = ort
	add_child(teil)


## Tiefes Ansaugrauschen, Schubstrahl und leises Turbinenlager.
## Ganzzahlige Umdrehungszahlen halten die Schleife am Übergang ruhig.
static func _triebwerk() -> AudioStreamWAV:
	const RATE := 22050
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 177
	var daten := PackedByteArray()
	daten.resize(RATE*2)
	var tief := 0.0
	var mittel := 0.0
	for i in RATE:
		var w := i*TAU/RATE
		var strom := zufall.randf_range(-1,1)
		tief += 0.035*(strom-tief)
		mittel += 0.18*(strom-mittel)
		var rauschen := (tief*2.7 + mittel*0.63 + strom*0.09)*(0.86 + 0.08*sin(w*7) + 0.05*sin(w*3))
		var wert := rauschen + 0.095*sin(w*92) + 0.044*sin(w*183) + 0.025*sin(w*837 + sin(w*2))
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
	var last := clampf(absf(tempo)/SPITZE*0.65+maxf(_steigen*0.5,_schub*0.35),0,1)
	_dauerton.pitch_scale = lerpf(_dauerton.pitch_scale,0.75+0.69*last,0.055)
	_dauerton.volume_db = lerpf(_dauerton.volume_db,-13.0+10.0*last,0.044)


func _faerbe(farbe: Color) -> void:
	var stoff := StandardMaterial3D.new()
	stoff.albedo_color = farbe
	for teil: MeshInstance3D in _modelle:
		teil.material_override = stoff


func _kufenabstand() -> float:
	return 0.0


func setze_fahrer(figur: Node3D) -> void:
	super.setze_fahrer(figur)
	_blick_setzen = figur != null


func steuerungstext() -> String:
	return "Weihe · Leertaste starten · W Schub · S bremsen · A/D Kurve · Strg landen"


func flughinweis() -> String:
	if kaputt: return "Weihe · Triebwerksausfall"
	var stand := "Startbereit"
	if is_finite(_flughoehe) and _flughoehe > 0.1:
		stand = "%d m · %s" % [roundi(_flughoehe), "Reiseflug" if tempo > 32.0 else "Schwebeflug"]
	return "Weihe   " + stand + "   {springen} steigen   {heli_sinken} sinken   {einsteigen} aussteigen"


func _hubschrauber(delta: float, faehrt: bool) -> void:
	if not faehrt and tempo == 0.0 and is_zero_approx(_flughoehe):
		return
	if faehrt and kamera != null:
		if _blick_setzen:
			kamera.hoehe = 3.8
			kamera.abstand_setzen(15.8)
			kamera.yaw = _gier-PI*0.5
			kamera.pitch = -0.18
			_blick_setzen = false
		kamera.folge_yaw = _gier-PI*0.5 if absf(tempo)>2.0 else NAN
	var hoch := clampf(_steigen,-1,1) if faehrt else -1.0
	var frei := smoothstep(0.4,6.0,_flughoehe) if is_finite(_flughoehe) else 0.0
	var kurve := clampf(_drehen,-1,1) if faehrt else 0.0
	var soll := maxf(_schub,0.0)*lerpf(7.5,SPITZE,frei) if faehrt else 0.0
	var kraft := SCHUB if soll>tempo else (BREMSEN if _schub<0 or not faehrt else 14.0)
	tempo = move_toward(tempo,soll,kraft*delta)
	var reise := smoothstep(7.0,45.0,tempo)*frei
	_gier += kurve*lerpf(1.10,0.54,reise)*delta
	var ort := _weiter(delta,8.0,BREMSEN)
	if test_move(global_transform,ort-_lage, null,0.005):
		ort = _lage
		tempo = 0.0
	var boden := _boden_y(ort)
	if not is_finite(boden):
		# Auf die Kollision des nächsten Sektors warten.
		tempo = 0.0
		_sinkflug = 0.0
		return
	var h := maxf(0.0,ort.y-boden)
	var vz := hoch*(15.0 if hoch>0 else 11.0) if faehrt else -13.0
	vz = minf(vz,maxf(0.0,(HOEHE_MAX-h)*1.6))
	_sinkflug = lerpf(_sinkflug,vz,1.0-exp(-4.4*delta))
	if faehrt:
		_sinkflug = maxf(_sinkflug,-0.5-h*1.25)
	var hub := _sinkflug*delta
	if hub>0.0 and test_move(global_transform,Vector3.UP*hub):
		hub = 0.0
		_sinkflug = 0.0
	ort.y = maxf(boden,ort.y+hub)
	_flughoehe = ort.y-boden
	if _flughoehe < 0.025 and _sinkflug<=0:
		_flughoehe = 0.0
		ort.y = boden
		_sinkflug = 0.0
	var schraeg := smoothstep(0.2,3.8,_flughoehe)
	var weich := 1.0-exp(-3.7*delta)
	_roll = lerpf(_roll,-kurve*lerpf(0.08,0.70,reise),weich)*schraeg
	_nick = lerpf(_nick,_sinkflug*0.012+reise*0.027,weich)*schraeg
	_setze_position(ort)
	_dreher.rotation.z = lerpf(_dreher.rotation.z,(1.0-reise)*PI*0.5,weich)
	_heck.rotation.z = _dreher.rotation.z
	_fahrwerk.position.y = smoothstep(3.0,8.0,_flughoehe)*0.82
	_fahrwerk.visible = _flughoehe<8.0
