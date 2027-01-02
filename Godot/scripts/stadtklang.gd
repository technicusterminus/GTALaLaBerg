class_name Stadtklang
extends Node3D
## Die Stadt hoert man: Verkehr in der Ferne (lauter, je mehr Wagen fahren), die Motoren der
## naechsten Autos mit Drehzahl nach Tempo, Voegel und Wind im Gruenen, Stimmengewirr und
## Brunnen am Hauptplatz, die Glocke der Stadtpfarrkirche zur vollen Viertelstunde
## (Spielzeit = echte Uhr) und Schritte der Leute in der Naehe.
## Klänge: fahrklang.gd, Tools/erzeuge_stadtklang.py und Tools/erzeuge_sounds.py.

const Klang := preload("res://scripts/fahrklang.gd")
const MOTOREN := 6               ## so viele KI-Wagen hoert man einzeln
const HOERWEITE := 120.0
const SCHRITTE := 4              ## so viele Passanten hoert man gehen
const BRUNNEN := Vector3(0.3, 9.4, -5.2)
const PLATZ := Vector3(-5.0, 10.0, -20.0)
const KIRCHE := Vector3(12.0, 40.0, -160.0)   ## Turm von Maria Himmelfahrt
const ALTSTADT_MITTE := Vector2(110.0, -40.0)
const ALTSTADT_R := 330.0

var wetter: Wetter
var stadt: Stadt
var _hall := AudioEffectReverb.new()
var _bus_eigen := false
var _quellen: Array[AudioStreamPlayer3D] = []
var _akustik_uhr := 0.0
var _enge := 0.0
var _wand := PackedFloat32Array()
var _schall_index := 0
var _wasser: Array[AudioStreamPlayer3D] = []
var _verkehr: AudioStreamPlayer
var _voegel: AudioStreamPlayer
var _wind: AudioStreamPlayer
class Motorstimme extends AudioStreamPlayer3D:
	var ziel: Verkehrsauto
	var modell := ""
	var anteil := 0.0
	var abschirmung := 0.0
	var nebenpegel := 0.0
	var grundpegel := 0.0
	var stimmlage := 1.0

var _motoren: Array[Motorstimme] = []
var _motor_wagen: Array[Verkehrsauto] = []
var _ohr_vorher := Vector3.INF
var _ohr_tempo := Vector3.ZERO
var _schritt_takt := {}
var _takt := 0.0
var _letzte_viertel := -1
var _schritt_uhr := 0.0


func _ready() -> void:
	# Nur Weltgeräusche laufen über den Gassenhall. Musik, Radio und
	# Benutzeroberfläche bleiben direkt auf ihrer bisherigen Ausgabe.
	if AudioServer.get_bus_index(Ton.STRASSE)<0:
		var bus := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus,Ton.STRASSE)
		_hall.room_size=0.41
		_hall.damping=0.66
		_hall.predelay_msec=22.0
		_hall.wet=0.025
		_hall.dry=1.0
		AudioServer.add_bus_effect(bus,_hall)
		_bus_eigen=true
	_wehr()
	_verkehr = _flaeche("SFX_Verkehr", -14.0)
	_voegel = _flaeche("SFX_Voegel", -18.0)
	_wind = _flaeche("SFX_Wind", -22.0)
	for i in MOTOREN:
		var p := Motorstimme.new()
		p.bus = Ton.STRASSE
		_quellen.append(p)
		p.unit_size = 9.0
		p.max_distance = HOERWEITE
		p.max_db = -4.0
		p.volume_db = -80.0
		add_child(p)
		_motoren.append(p)
		_motor_wagen.append(null)
	var brunnen := _ort("SFX_Brunnen", BRUNNEN, -6.0, 6.0, 45.0)
	var platz := _ort("SFX_Platz", PLATZ, 0.0, 22.0, 140.0)
	if brunnen == null and platz == null:
		push_warning("Stadtklang: Klaenge fehlen (Tools/erzeuge_stadtklang.py, konvertiere_sektoren.py)")
	_letzte_viertel = _viertel()


func _exit_tree() -> void:
	var bus := AudioServer.get_bus_index(Ton.STRASSE)
	if _bus_eigen and bus>0:
		AudioServer.remove_bus(bus)


func _wehr() -> void:
	if stadt==null:
		return
	var sektor := stadt.eintrag_fuer(Vector3(-170,0,130))
	var bogen: Array = sektor.get("karolinenbruecke",{}).get("wehr",[])
	if bogen.size()<2:
		return
	var lauf := Curve3D.new()
	for punkt: Array in bogen:
		lauf.add_point(Vector3(punkt[0],3.1,punkt[1]))
	# Drei getrennte Abstrahlorte bewegen das Rauschen beim Gang über
	# die Brücke vom linken zum rechten Ufer. Versatz gegen Kammfilter.
	for i in 3:
		var ort := lauf.sample_baked(lauf.get_baked_length()*(i+0.5)/3.0)
		var p := _ort("SFX_Lechwehr",ort,-7.5,23.0,161.0)
		if p!=null:
			p.name="Lechwehr"+str(i)
			p.pitch_scale=0.92+0.063*i
			_wasser.append(p)


# Pro Takt eine gegenüberliegende Wandpaarung und maximal drei
# direkte Schallwege. Die Wände müssen auf beiden Seiten nah sein.
func _physics_process(delta: float) -> void:
	_akustik_uhr-=delta
	if _akustik_uhr>0.0:
		return
	_akustik_uhr=0.075
	var kamera := get_viewport().get_camera_3d()
	if kamera==null:
		return
	var raum := get_world_3d().direct_space_state
	var hier := kamera.global_position
	var achse := _schall_index%4
	var d := Vector3.RIGHT.rotated(Vector3.UP,achse*PI*0.25)
	var ohr := hier+Vector3.UP*0.52
	if _wand.is_empty():
		_wand.resize(4)
	var eng := 1.0
	for seite: float in [-1.0,1.0]:
		var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(ohr,ohr+d*seite*21.0,1))
		if hit.is_empty() or absf(hit.normal.y)>0.6:
			eng=0.0
			break
		eng*=1.0-smoothstep(4.0,21.0,ohr.distance_to(hit.position))
	_wand[achse]=eng
	_enge=lerpf(_enge,maxf(maxf(_wand[0],_wand[1]),maxf(_wand[2],_wand[3])),0.25)
	_hall.wet=0.018+0.245*_enge
	_hall.room_size=0.32+0.29*_enge
	_hall.predelay_msec=34.0-21.0*_enge
	_schall_index+=1
	for i in range(_schall_index%4,_quellen.size(),4):
		var p := _quellen[i]
		var ziel := p.global_position+Vector3.UP*0.48
		if not p.playing or hier.distance_squared_to(ziel)>p.max_distance*p.max_distance:
			continue
		var treffer := raum.intersect_ray(PhysicsRayQueryParameters3D.create(hier,ziel,1))
		var verdeckt := not treffer.is_empty() and ziel.distance_squared_to(treffer.position)>1.0
		if p is Motorstimme:
			# Die Einblendung läuft unabhängig von der Prüfung des Schallwegs.
			p.abschirmung = 10.0 if verdeckt else 0.0
		else:
			var laut: float = p.get_meta("direkt",-6.0)
			p.volume_db=lerpf(p.volume_db,laut-(10.0 if verdeckt else 0.0),0.59)
		p.attenuation_filter_cutoff_hz=lerpf(p.attenuation_filter_cutoff_hz,1250.0 if verdeckt else 11000.0,0.64)
		p.attenuation_filter_db=-19.0 if verdeckt else -6.0


func _flaeche(name: String, db: float) -> AudioStreamPlayer:
	var s := Ton.strom(name, true)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.play(randf() * s.get_length())
	return p


func _ort(name: String, ort: Vector3, db: float, einheit: float, weit: float) -> AudioStreamPlayer3D:
	var s := Ton.strom(name, true)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.unit_size = einheit
	p.max_distance = weit
	p.bus = Ton.STRASSE
	p.set_meta("direkt",db)
	_quellen.append(p)
	add_child(p)
	p.global_position = ort
	if name!="SFX_Lechwehr":
		p.play()
	return p


func _viertel() -> int:
	var z := Time.get_time_dict_from_system()
	return int(z["hour"]) * 4 + int(z["minute"]) / 15


func _process(delta: float) -> void:
	_takt -= delta
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var hier := kam.global_position
	_pruefe_glocke()
	_schritt_uhr -= delta
	if _schritt_uhr <= 0.0:
		_schritt_uhr = 0.08
		_schritte(hier, delta)
	if _takt > 0.0:
		_motoren_pitch(hier,delta)
		return
	_takt = 0.35
	# Die Strömung nur am Fluss mischen. Außerhalb der Hörweite
	# vorstarten und erst mit Abstand stoppen, damit am Rand nichts springt.
	for i in _wasser.size():
		var p := _wasser[i]
		var abstand := hier.distance_squared_to(p.global_position)
		if abstand<175.0*175.0 and not p.playing:
			p.play(i*2.97)
		elif abstand>195.0*195.0 and p.playing:
			p.stop()
	# Wie belebt ist es hier? Fahrende Wagen im Umkreis bestimmen den Verkehr in der Ferne.
	var anzahl := 0
	var wagen: Array = []
	for a: Verkehrsauto in get_tree().get_nodes_in_group("verkehrsauto"):
		var ort := a.position_jetzt()
		if ort.distance_squared_to(hier) >= 220.0*220.0 or not _laeuft(a):
			continue
		var v := a.geschwindigkeit_ms()
		var rollt := v.length_squared() > 1.0
		if rollt: anzahl += 1
		var d := ort.distance_to(hier)
		if d >= HOERWEITE: continue
		# Herannahende Wagen schon vor der Begegnung einblenden. Bei
		# ähnlichem Abstand behält der bisherige Wagen seine Stimme.
		var rang := minf(d,hier.distance_to(ort+v*0.45))
		if not rollt: rang += 12.0
		if a in _motor_wagen: rang *= 0.82
		wagen.append([rang,a])
	if _verkehr != null:
		var dichte := clampf(anzahl / 12.0, 0.0, 1.0)
		_verkehr.volume_db = lerpf(_verkehr.volume_db, lerpf(-26.0, -10.0, dichte) - 4.5*_enge, 0.3)
	var regen := wetter.regen if wetter else 0.0
	var boee := wetter.boee if wetter else 0.0
	# Im Gruenen (ausserhalb der dichten Altstadt) mehr Voegel und Wind.
	var gruen := smoothstep(ALTSTADT_R * 0.6, ALTSTADT_R * 1.2, Vector2(hier.x, hier.z).distance_to(ALTSTADT_MITTE))
	if _voegel != null:
		_voegel.volume_db = lerpf(-24.0, -12.0, gruen) - 23.0*Wetter.nachtwert - 12.0*regen - clampf((hier.y - 40.0) / 4.0, 0.0, 20.0)
	if _wind != null:
		_wind.volume_db = lerpf(-28.0, -19.0, gruen) - 5.0*_enge + 4.0*boee + 2.5*regen + clampf((hier.y - 30.0) / 10.0, 0.0, 8.0)
	_verteile_motoren(wagen)
	_motoren_pitch(hier,delta)


static func _laeuft(a: Verkehrsauto) -> bool:
	return a.is_visible_in_tree() and a.modell != "fahrrad" and not a.geparkt \
			and not a.am_strassenrand and not a.gesperrt and not a.gestuerzt and not a.ist_ausgeschaltet() \
			and a.motorzustand > 0.0 and a.weg.gueltig() and not a.weg.am_ende


func _verteile_motoren(wagen: Array) -> void:
	# Derselbe Klang würde bei zwei fast gleichen Drehzahlen hörbar
	# pulsieren. Weitere Wagen bleiben hörbar, treten aber sanft zurück.
	wagen.sort_custom(func(x, y): return x[0] < y[0])
	var auswahl := {}
	var stimmen := {}
	for eintrag: Array in wagen:
		var a: Verkehrsauto = eintrag[1]
		var vorher: int = stimmen.get(a.modell,0)
		auswahl[a] = minf(12.0,vorher*6.0)
		stimmen[a.modell] = vorher+1
		if auswahl.size() == MOTOREN: break
	# Beim Reihenfolgenwechsel keine Schleifen neu starten.
	for i in MOTOREN:
		var p := _motoren[i]
		var a := _motor_wagen[i]
		p.ziel = null
		if is_instance_valid(a) and auswahl.has(a):
			p.ziel = a
			p.nebenpegel = auswahl[a]
			auswahl.erase(a)
	for a: Verkehrsauto in auswahl:
		for p in _motoren:
			if p.ziel == null:
				p.ziel = a
				p.nebenpegel = auswahl[a]
				break


func _motoren_pitch(hier: Vector3, delta: float) -> void:
	# Die relative Geschwindigkeit auf der Sichtlinie wechselt beim
	# Vorbeifahren das Vorzeichen. Kamerasprünge bleiben unhörbar.
	var gleiten := 1.0-exp(-delta*9.0)
	var v := (hier-_ohr_vorher)/maxf(delta,0.0001)
	_ohr_vorher = hier
	_ohr_tempo = _ohr_tempo.lerp(v,gleiten) if v.length_squared() < 65.0*65.0 else Vector3.ZERO
	for i in MOTOREN:
		var p := _motoren[i]
		var w := _motor_wagen[i]
		if not is_instance_valid(p.ziel) or not _laeuft(p.ziel): p.ziel = null
		if p.playing and (p.ziel == null or not is_instance_valid(w) or w != p.ziel or p.modell != p.ziel.modell):
			p.anteil = move_toward(p.anteil,0.0,delta/0.12)
			p.volume_db = p.grundpegel + linear_to_db(maxf(p.anteil,0.0001))
			if p.anteil > 0.0: continue
			p.stop()
			_motor_wagen[i] = null
		if p.ziel == null:
			continue
		w = p.ziel
		var bewegung: Vector3 = w.geschwindigkeit_ms()
		var tempo := bewegung.length()
		var last := clampf(0.35*smoothstep(0.0,7.0,tempo)+0.15*w._beschl,0.0,1.0)
		p.global_position = w.position_jetzt()+Vector3.UP*0.55
		var radial := (_ohr_tempo-bewegung).dot(hier.direction_to(p.global_position))
		var doppler := 343.0/(343.0-clampf(radial,-35.0,35.0))
		var ton := Klang.ton(w.modell,tempo,last)*doppler
		var pegel := Klang.pegel(w.modell)-5.0-8.0*(1.0-smoothstep(0.0,5.0,tempo))+3.0*last-p.nebenpegel
		if not p.playing:
			p.stream = Klang.motor(w.modell)
			if p.stream == null:
				p.ziel = null
				continue
			_motor_wagen[i] = w
			p.modell = w.modell
			p.abschirmung = 0.0
			p.grundpegel = pegel
			p.anteil = 0.0
			p.attenuation_filter_cutoff_hz = 11000.0
			p.attenuation_filter_db = -6.0
			# Eigene Leerlaufdrehzahl je Fahrzeug. Für jeden Kanal einen
			# anderen Teil der Schleife als zufälligen Startpunkt nutzen.
			var kennung := absi(hash(w.get_instance_id()))
			p.stimmlage = 0.975 + (kennung%101)*0.0005
			p.pitch_scale = ton*p.stimmlage
			p.volume_db = -80.0
			p.play((i+randf())/MOTOREN*p.stream.get_length())
		p.pitch_scale = lerpf(p.pitch_scale,ton*p.stimmlage,gleiten)
		p.grundpegel = lerpf(p.grundpegel,pegel-p.abschirmung,gleiten)
		p.anteil = move_toward(p.anteil,1.0,delta/0.20)
		p.volume_db = p.grundpegel + linear_to_db(maxf(p.anteil,0.0001))


func _pruefe_glocke() -> void:
	var v := _viertel()
	if v == _letzte_viertel:
		return
	_letzte_viertel = v
	# Viertelstunden: so viele Schlaege wie Viertel, zur vollen Stunde die Stunde dazu.
	var viertel := v % 4
	var schlaege := viertel if viertel > 0 else (int(v / 4) % 12 if int(v / 4) % 12 > 0 else 12)
	_laeute(schlaege)


func _laeute(schlaege: int) -> void:
	for k in schlaege:
		get_tree().create_timer(k * 2.2).timeout.connect(
				func(): Ton.einmal(get_tree(), "SFX_Glocke", KIRCHE, 6.0))


## Schritte der naechsten Passanten im Takt ihres Gehens.
func _schritte(hier: Vector3, delta: float) -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	var naechste: Array = []
	for p: Node3D in get_tree().get_nodes_in_group("passanten"):
		var d := p.global_position.distance_squared_to(hier)
		if d < 30.0 * 30.0:
			naechste.append([d, p])
	naechste.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(SCHRITTE, naechste.size()):
		var p: Node3D = naechste[i][1]
		var id := p.get_instance_id()
		var tempo := 0.0
		if p.has_method("tempo_jetzt"):
			tempo = p.call("tempo_jetzt")
		if tempo < 0.4:
			continue
		var naechster: float = _schritt_takt.get(id, 0.0)
		if jetzt >= naechster:
			_schritt_takt[id] = jetzt + clampf(0.62 / maxf(tempo, 0.5) * 1.1, 0.28, 0.7)
			Ton.einmal(get_tree(), "SFX_Schritt", p.global_position, -16.0, randf_range(0.92, 1.1))
