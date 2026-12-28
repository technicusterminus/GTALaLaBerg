extends Node3D
## Kurze Aufprallgeräusche. Die Hülse meldet jeden Bodenkontakt selbst.
## Zahl und Abstand der Abpraller folgen so der Bewegung im Spiel.
const STIMMEN := 6
const RATE := 22050
static var _stein: AudioStreamWAV
static var _gras: AudioStreamWAV
var anzahl := 0
var _spieler: Array[AudioStreamPlayer3D] = []
var _zufall := RandomNumberGenerator.new()


func _ready() -> void:
	if _stein == null:
		_stein = _klang(false)
		_gras = _klang(true)
	for i in STIMMEN:
		var p := AudioStreamPlayer3D.new()
		p.top_level = true
		p.unit_size = 5.0
		p.max_distance = 22.0
		p.max_db = -9.0
		if AudioServer.get_bus_index(Ton.STRASSE) >= 0:
			p.bus = Ton.STRASSE
		add_child(p)
		_spieler.append(p)


func klirr(ort: Vector3, staerke: float, weich: bool, gross: bool) -> void:
	if staerke <= 0.0 or _spieler.is_empty():
		return
	var p := _spieler[anzahl % STIMMEN]
	anzahl += 1
	p.stop()
	p.global_position = ort
	p.stream = _gras if weich else _stein
	p.pitch_scale = (0.81 if gross else 1.06) * _zufall.randf_range(0.94, 1.06)
	p.volume_db = (-18.0 if weich else -11.0) + linear_to_db(clampf(staerke, 0.002, 1.0))
	p.play()


## Auf Stein regt ein trockener Impuls mehrere unharmonische Schwingungen an.
## Grashalme dämpfen den Schlag und rascheln beim Nachgeben kurz nach.
static func _klang(weich: bool) -> AudioStreamWAV:
	var daten := PackedByteArray()
	var n := roundi(RATE * (0.115 if weich else 0.155))
	daten.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 733
	var tief := 0.0
	for i in n:
		var t := float(i) / RATE
		var rauschen := rng.randf_range(-1.0, 1.0)
		tief = lerpf(tief, rauschen, 0.31)
		var wert: float
		if weich:
			var rascheln := exp(-absf(t - 0.027) * 62.0)
			wert = tief * (0.87 * exp(-48.0 * t) + 0.41 * rascheln)
			wert += rauschen * 0.13 * rascheln
		else:
			wert = (rauschen - tief) * 0.49 * exp(-510.0 * t)
			wert += sin(TAU * 2360.0 * t) * 0.26 * exp(-34.0 * t)
			wert += sin(TAU * 3893.0 * t) * 0.19 * exp(-48.0 * t)
			wert += sin(TAU * 6611.0 * t) * 0.12 * exp(-89.0 * t)
		wert *= smoothstep(0.0, 0.0004, t) * smoothstep(0.0, 0.01, float(n - i - 1) / RATE)
		daten.encode_s16(i * 2, roundi(clampf(wert, -1.0, 1.0) * 32767.0))
	var ton := AudioStreamWAV.new()
	ton.format = AudioStreamWAV.FORMAT_16_BITS
	ton.mix_rate = RATE
	ton.data = daten
	return ton
