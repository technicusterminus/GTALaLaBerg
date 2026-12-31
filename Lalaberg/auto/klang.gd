extends AudioStreamPlayer
## Riedl 26. Ein Arbeitszyklus umfasst zwei Kurbelwellenumdrehungen.
## Die Zündfolge läuft auch über Gangwechsel hinweg ohne Phasensprung.

const RATE := 22050.0
const LAENGE := 4096
const SCHRITT := LAENGE / (120.0 * RATE)

var erzeugt: int = 0
var spitze: float = 0.0

var _ausgabe: AudioStreamGeneratorPlayback
var _block := PackedVector2Array()
var _auspuff := PackedFloat32Array()
var _ansaugung := PackedFloat32Array()
var _zufall := RandomNumberGenerator.new()
var _soll_drehzahl := 760.0
var _soll_last := 0.0
var _soll_wind := 0.0
var _soll_reibung := 0.0
var _drehzahl := 760.0
var _last := 0.0
var _wind := 0.0
var _reibung := 0.0
var _phase := 0.0
var _laut := 0.0
var _schwankung := 0.0
var _rohr := 0.0
var _daempfer := 0.0
var _tief := 0.0
var _luft_l := 0.0
var _luft_r := 0.0
var _rollen := 0.0


func _ready() -> void:
	_zufall.seed = 26061989
	_zyklus()
	var quelle := AudioStreamGenerator.new()
	quelle.mix_rate = RATE
	quelle.buffer_length = 0.09
	stream = quelle
	play()
	_ausgabe = get_stream_playback() as AudioStreamGeneratorPlayback
	_fuellen()


func _zyklus() -> void:
	# Grundton bei drei Zündungen je Umdrehung. Kleine Unterschiede der
	# sechs Zylinder und die halben Ordnungen bleiben im Leerlauf hörbar.
	_auspuff.resize(LAENGE + 1)
	_ansaugung.resize(LAENGE + 1)
	for i in LAENGE + 1:
		var w := TAU * i / LAENGE
		var z := 6.0 * w + 0.035 * sin(w) - 0.023 * sin(3.0 * w)
		var fuellung := 1.0 + 0.11 * sin(w + 0.2) + 0.07 * sin(2.0 * w)
		_auspuff[i] = fuellung * (sin(z) + 0.48 * sin(2.0*z - 0.67) + 0.18 * sin(3.0*z - 1.4)) \
				+ 0.23 * sin(3.0*w + 0.2) + 0.13 * sin(2.0*w - 0.5)
		_ansaugung[i] = 0.49 * sin(z - 0.5) + 0.32 * sin(2.0*z + 0.27) \
				+ 0.29 * sin(3.0*z - 0.8) + 0.18 * sin(4.0*z - 1.6) + 0.09 * sin(5.0*z - 2.4)


func fahren(drehzahl: float, last: float, tempo_ms: float, schlupf: float) -> void:
	_soll_drehzahl = clampf(drehzahl, 500.0, 7800.0)
	_soll_last = clampf(last, 0.0, 1.0)
	_soll_wind = smoothstep(0.0, 46.0, tempo_ms)
	# Nur der vom Wagen gemeldete Handbremsdrift erzeugt Gummireibung.
	_soll_reibung = smoothstep(0.12, 0.86, schlupf) * smoothstep(2.0, 11.0, tempo_ms)


func _process(_delta: float) -> void:
	_fuellen()


func _fuellen() -> void:
	if not playing or stream_paused or _ausgabe == null:
		return
	var n := _ausgabe.get_frames_available()
	if n <= 0:
		return
	_block.resize(n)
	var maximum := 0.0
	for i in n:
		# Zeitkonstanten in Audiotakten, unabhängig von der Bildrate.
		_drehzahl += (_soll_drehzahl - _drehzahl) * 0.00135
		_last += (_soll_last - _last) * 0.00094
		_wind += (_soll_wind - _wind) * 0.00046
		_reibung += (_soll_reibung - _reibung) * 0.0012
		_laut += (1.0 - _laut) * 0.002
		var a := _zufall.randf() * 2.0 - 1.0
		var b := _zufall.randf() * 2.0 - 1.0
		_schwankung += (a - _schwankung) * 0.0021
		var hoch := _drehzahl / 7800.0
		_phase += SCHRITT * _drehzahl * (1.0 + _schwankung * (0.25 - 0.22 * hoch))
		if _phase >= LAENGE:
			_phase -= LAENGE
		var k := int(_phase)
		var t := _phase - k
		var gas := lerpf(_auspuff[k], _auspuff[k+1], t)
		var sog := lerpf(_ansaugung[k], _ansaugung[k+1], t)
		# Unter Last öffnet der Ansaugtrakt. Rohr und Schalldämpfer
		# nehmen den oberen Ordnungen die Schärfe, auch bei hoher Drehzahl.
		var puls := gas * (0.105 + 0.085 * _last + 0.032 * hoch) + sog * _last * 0.117
		var offen := 0.108 + 0.069 * _last + 0.037 * hoch
		_rohr += (puls + b * (0.019 + 0.066 * _last) - _rohr) * offen
		_daempfer += (_rohr - _daempfer) * offen
		_tief += (_daempfer - _tief) * 0.0055
		# Fahrtwind und Reifen haben ein breites, gedämpftes Spektrum.
		# Seitenanteile entstehen nur aus Luft und Fahrbahn.
		_luft_l += (a - _luft_l) * 0.31
		_luft_r += (b - _luft_r) * 0.31
		_rollen += (_luft_l + _luft_r - _rollen) * 0.045
		var mitte := _daempfer - _tief + _rollen * _wind * 0.093
		var rand := _wind * 0.038 + _reibung * 0.172
		var links := (mitte + _luft_l * rand) * _laut
		var rechts := (mitte + _luft_r * rand) * _laut
		_block[i] = Vector2(links, rechts)
		maximum = maxf(maximum, maxf(absf(links), absf(rechts)))
	if _ausgabe.push_buffer(_block):
		erzeugt += n
		spitze = maxf(spitze, maximum)
