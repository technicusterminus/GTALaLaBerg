extends Node3D
## Fünf eigene Geräusche aus kurzen Impulsen, Reibung und Resonanzen.
## Diesen Knoten ohne zusätzlichen Versatz unter den Platz hängen.
const RATE := 22050
const STIMMEN := 8
const LAENGE := {"ball":0.19, "schuh":0.154, "brett":0.205, "ring":0.44, "netz":0.208}
const PEGEL := {"ball":-6.0, "schuh":-13.0, "brett":-7.5, "ring":-8.5, "netz":-6.5}

static var _toene := {}
var _stimmen: Array[AudioStreamPlayer3D] = []
var _zufall := RandomNumberGenerator.new()
var anzahl := 0


func _ready() -> void:
	# Während des Matches ruht die Stadt. Das Spielgeschehen selbst
	# entscheidet, an welchen Stellen ein Klang ausgelöst wird.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _toene.is_empty():
		for art: String in LAENGE:
			_toene[art] = _geraeusch(art)
	for i in STIMMEN:
		var stimme := AudioStreamPlayer3D.new()
		stimme.unit_size = 14.0
		stimme.max_distance = 55.0
		stimme.max_db = -6.0
		add_child(stimme)
		_stimmen.append(stimme)


func spiele(art: String, ort: Vector3) -> void:
	if not _toene.has(art) or _stimmen.is_empty() or not ort.is_finite():
		return
	var stimme := _stimmen[anzahl % STIMMEN]
	anzahl += 1
	stimme.stop()
	stimme.position = ort
	stimme.stream = _toene[art]
	stimme.volume_db = PEGEL[art] + _zufall.randf_range(-1.0, 0.6)
	var streuung := 0.13 if art == "schuh" else 0.035
	stimme.pitch_scale = _zufall.randf_range(1.0 - streuung, 1.0 + streuung)
	stimme.play()


static func _geraeusch(art: String) -> AudioStreamWAV:
	var daten := PackedByteArray()
	var anzahl_werte := roundi(RATE * float(LAENGE[art]))
	daten.resize(anzahl_werte * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 692 + art.hash()
	var tief := 0.0
	var mitte := 0.0
	var phase := 0.0
	for i in anzahl_werte:
		var t := float(i) / RATE
		var weiss := rng.randf_range(-1.0, 1.0)
		tief = lerpf(tief, weiss, 0.10)
		mitte = lerpf(mitte, weiss, 0.53)
		var reibung := mitte - tief
		var druck := 0.0
		match art:
			"ball":
				# Kurzer Kontakt der Hülle, die Spannung lässt sofort nach.
				phase += TAU * (112.0 + 92.0 * exp(-108.0*t)) / RATE
				druck = 0.68 * sin(phase) * exp(-26.0*t)
				druck += 0.235 * sin(TAU*273.0*t) * exp(-34.0*t)
				druck += 0.46 * reibung * exp(-136.0*t)
			"schuh":
				# Die Sohle greift in zwei ungleich langen Schüben.
				var zug := exp(-absf(t-0.032)*55.0) + 0.72*exp(-absf(t-0.098)*69.0)
				phase += TAU*(1920.0 - 4800.0*t + 149.0*sin(101.0*t) + 280.0*tief)/RATE
				druck = zug * (0.32*sin(phase) + 0.13*sin(2.0*phase) + 0.54*reibung)
			"brett":
				druck = 0.42 * sin(TAU*156.0*t) * exp(-27.0*t)
				druck += 0.34 * sin(TAU*394.0*t) * exp(-31.0*t)
				druck += 0.185 * sin(TAU*739.0*t) * exp(-45.0*t)
				druck += 0.53 * reibung * exp(-96.0*t)
			"ring":
				# Metall schwingt länger und in unharmonischen Teilschwingungen.
				druck = 0.44 * sin(TAU*627.0*t) * exp(-12.0*t)
				druck += 0.28 * sin(TAU*1543.0*t) * exp(-17.0*t)
				druck += 0.19 * sin(TAU*3161.0*t) * exp(-27.0*t)
				druck += 0.30 * weiss * exp(-159.0*t)
			"netz":
				var zug := exp(-absf(t-0.055)*28.0)
				var auslauf := exp(-absf(t-0.131)*47.0)
				druck = 0.89*reibung*zug + 0.52*(weiss-mitte)*auslauf
				druck += 0.31*tief*exp(-absf(t-0.036)*60.0)
		druck *= smoothstep(0.0, 0.0007, t) * smoothstep(0.0, 0.015, float(anzahl_werte-i-1)/RATE)
		daten.encode_s16(i*2, roundi(clampf(druck, -1.0, 1.0)*32767.0))
	var ton := AudioStreamWAV.new()
	ton.format = AudioStreamWAV.FORMAT_16_BITS
	ton.mix_rate = RATE
	ton.data = daten
	return ton
