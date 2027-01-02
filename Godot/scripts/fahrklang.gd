extends RefCounted
## Getrennte Antriebs- und Fahrgeräusche. Die beiden Motorlagen laufen
## phasengleich durch. Der Gasfuß mischt den Ansaugklang dazu.
const Technik := preload("res://scripts/fahrtechnik.gd")
const GRENZEN := [1.0,1.67,2.4,3.18,3.95,4.90]
# Drehzahlverhältnis zum jeweiligen Motorklang im Leerlauf und am Begrenzer.
const BEREICHE := {
	"city":Vector2(.39,2.50), "klein":Vector2(.35,2.58), "limousine":Vector2(.31,2.64),
	"kombi":Vector2(.35,2.20), "bus":Vector2(.47,1.63), "stadtbus":Vector2(.46,1.65),
	"transporter":Vector2(.44,2.33), "lkw":Vector2(.50,1.68), "sport":Vector2(.31,2.46),
	"super":Vector2(.29,2.52), "renn":Vector2(.36,2.72), "motorrad":Vector2(.32,2.78),
	"tourer":Vector2(.26,2.05), "roller":Vector2(.44,1.90)
}
static var _spuren := {}
var grund: AudioStreamPlayer3D
var lastton: AudioStreamPlayer3D
var rollen: AudioStreamPlayer3D
var wind: AudioStreamPlayer3D
var gang := 1
var last := 0.0
var _wechsel := 0.0
var _typ := ""
var _hoehe := 0.0
var _anlauf := 0.0
var _nass := 0.0


static func _laden() -> void:
	var datei := FileAccess.open("res://strecke/fahrklang.bin",FileAccess.READ)
	if not datei or datei.get_buffer(4).get_string_from_ascii() != "FHR1":
		push_error("Das Klangpaket fehlt. Bitte Tools/baue_fahrklang.py ausführen.")
		return
	var rate := datei.get_32()
	var n := datei.get_32()
	var zahl := datei.get_32()
	if rate != 24000 or n != 48000 or zahl != 26 or datei.get_length() != 16+zahl*(20+n*2):
		push_error("Unvollständige Fahrgeräusche")
		return
	for i in zahl:
		var name := datei.get_buffer(20)
		var tonspur := AudioStreamWAV.new()
		tonspur.mix_rate = rate
		tonspur.format = AudioStreamWAV.FORMAT_16_BITS
		tonspur.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tonspur.loop_end = n
		tonspur.data = datei.get_buffer(n*2)
		_spuren[name.slice(0,name.find(0)).get_string_from_ascii()] = tonspur


static func motor(modell: String, unter_last := false) -> AudioStreamWAV:
	if modell == "fahrrad": return null
	if _spuren.is_empty(): _laden()
	var typ := modell if BEREICHE.has(modell) else "klein"
	if typ in ["tourer","roller"]: typ = "motorrad"
	return _spuren.get(typ+("_last" if unter_last else ""))


static func pegel(modell: String) -> float:
	return float(Technik.profil(modell)[4])-1.5


static func _drehzahl(modell: String, v: float, lastwert: float, stufe: int) -> float:
	var band: Vector2 = BEREICHE.get(modell,BEREICHE.klein)
	if modell=="roller":
		# Fliehkraftkupplung und Variomatik halten unter Last die Drehzahl.
		var gebunden := smoothstep(0.0,4.0,absf(v))
		var lauf := maxf(lastwert*0.81,smoothstep(1.0,25.0,absf(v))*0.88)
		return lerpf(band.x,band.y,lauf*lerpf(0.64,1.0,gebunden))
	var grenze: float = Technik.profil(modell)[3]*(0.85 if stufe < 0 else GRENZEN[stufe-1])
	var kupplung := (0.25+0.20*lastwert)*lastwert
	var welle := maxf(band.x+kupplung,absf(v)/grenze*band.y)
	return minf(band.y,welle+0.07*lastwert)


static func ton(modell: String, tempo: float, lastwert: float) -> float:
	var stufe := 1
	var schritt: float = Technik.profil(modell)[3]
	while stufe < GRENZEN.size() and tempo > schritt*GRENZEN[stufe-1]*(.67+.29*lastwert):
		stufe += 1
	return _drehzahl(modell,tempo,lastwert,stufe)


func _quelle(auto: Node3D, name: String, spur: AudioStreamWAV) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = name
	p.stream = spur
	p.unit_size = 12.0
	p.max_distance = 195.0
	p.volume_db = -80
	if AudioServer.get_bus_index(Ton.STRASSE) >= 0:
		p.bus = Ton.STRASSE
	auto.add_child(p)
	return p


func _einrichten(auto: Node3D, modell: String) -> void:
	_typ = modell
	if _spuren.is_empty(): _laden()
	if modell != "fahrrad":
		grund = _quelle(auto,"Auspuff",motor(modell))
		lastton = _quelle(auto,"Ansaugung",motor(modell,true))
	rollen = _quelle(auto,"Abrollen",_spuren.asphalt)
	wind = _quelle(auto,"Fahrtwind",_spuren.wind)


func stoppen() -> void:
	if _anlauf == 0: return
	for p in [grund,lastton,rollen,wind]:
		if p != null: p.stop()
	_wechsel = 0
	_anlauf = 0
	_hoehe = 0
	gang = 1
	last = 0


func _schalten(v: float, gas: float, dt: float) -> void:
	_wechsel = maxf(0.0,_wechsel-dt)
	if _wechsel > 0.0: return
	if _typ=="roller":
		gang = -1 if v< -0.75 else 1
		return
	var bisher := gang
	if v < -0.75 or (gas < 0.0 and v < .5):
		gang = -1
	elif gang < 0:
		gang = 1
	else:
		var schritt: float = Technik.profil(_typ)[3]
		while gang < GRENZEN.size() and v > schritt*GRENZEN[gang-1]*(.67+.29*last):
			gang += 1
		while gang > 1 and v < schritt*GRENZEN[gang-2]*(.49+.26*last):
			gang -= 1
	if bisher != gang:
		_wechsel = .18 if _typ in ["sport","super","renn","motorrad"] else .29


func _spiele(p: AudioStreamPlayer3D, laut: float, hoehe: float) -> void:
	p.volume_db = linear_to_db(maxf(.0001,laut*_anlauf))
	p.pitch_scale = hoehe
	if not p.playing: p.play()


func fahre(auto: Node3D, modell: String, v: float, gas: float, boden: bool, dt: float) -> void:
	if rollen == null: _einrichten(auto,modell)
	_anlauf = minf(1.0,_anlauf+dt*9.0)
	var tempo := absf(v)
	var fahrrad := grund == null
	if not fahrrad:
		var zug := absf(gas) if gas*v >= 0 or tempo < .5 else 0.0
		last = lerpf(last,zug,1.0-exp(-dt*(9.0 if zug>last else 14.0)))
		_schalten(v,gas,dt)
		var ein := 1.0-smoothstep(0,.14,_wechsel)
		var ziel := _drehzahl(modell,v,last,gang)
		_hoehe = ziel if _hoehe <= 0.0 else lerpf(_hoehe,ziel,1.0-exp(-dt*11.0))
		var laut := db_to_linear(pegel(modell))
		_spiele(grund,laut*(.53+.17*smoothstep(0,12,tempo)+.13*last),_hoehe)
		_spiele(lastton,laut*(.018+.84*last)*(.18+.82*ein),_hoehe)
	var welt := auto.get_tree().current_scene
	if welt and "wetter" in welt and welt.wetter: _nass = welt.wetter.naesse
	var reifen := smoothstep(.5,24.0,tempo)*(.19+.11*_nass) if boden else 0.0
	if fahrrad: reifen = .074*smoothstep(.2,8,tempo) if boden else 0.0
	_spiele(rollen,reifen,clampf(.67+.018*tempo+.18*_nass,.65,1.65))
	_spiele(wind,.21*smoothstep(6,48,tempo),clampf(.76+.007*tempo,.76,1.29))
