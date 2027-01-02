extends "res://pruefung/fahren.gd"
## Messfahrt auf der ebenen Prüffläche. Der Ton bleibt auf dem stummen
## Testdesktop. Gemessen werden Abspielzustand, Pegel und die erzeugte Welle.

func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--testkonto" in args or not "--kein-mausfang" in args:
		quit(1)
		return
	var vorher := "--vorher" in args
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec()+120000
	while welt.auto == null and Time.get_ticks_msec()<frist:
		await physics_frame
	if welt.auto == null:
		_check("Wagen",false,"Ladefrist")
		quit(1)
		return
	welt.polizei.set_physics_process(false)
	_baue_flaeche()
	var a = welt.auto
	await _steige_ein(a)
	await _fahrt(a,"Geradeaus",60.0,"",0.0,65)
	await _pruefe_antrieb(a)
	await _fahrt(a,"Rangieren",13.0,"links",1.0,48)
	await _fahrt(a,"Stadtkurve",32.0,"rechts",0.65,60)
	await _fahrt(a,"Landstrasse",70.0,"links",0.23,66)
	await _versetze(a,Transform3D(Basis.IDENTITY,Vector3.UP*(HOEHE+20.0)))
	_tempo(a,60.0)
	Input.action_press("handbremse")
	await _takte(18)
	_check("Flug",not a._auf_boden() and not _spielt(a),str([a.linear_velocity,_spielt(a)]))
	_los()
	await _drift(a,false)
	await _drift(a,true)
	_welle()
	_check("Maus_frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,str(Input.mouse_mode))
	print("REIFENTON Ende vorher=",vorher," fehler=",fehler)
	quit(0 if vorher or fehler==0 else 1)


func _tempo(a, kmh: float) -> void:
	a.sleeping = false
	a.linear_velocity = Vector3.FORWARD*(kmh/3.6)
	PhysicsServer3D.body_set_state(a.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,a.linear_velocity)


func _spielt(a) -> bool:
	return is_instance_valid(a._quietschen) and a._quietschen.playing


func _fahrquellen(a) -> Array:
	var klang = a.get("_fahrklang")
	if klang == null:
		return []
	return [klang.grund, klang.lastton, klang.rollen, klang.wind]


## Nach der geraden Messstrecke rollt der Wagen frei. Von hier an wirken
## nur die Steuereingaben, der Test setzt weder Geschwindigkeit noch Ton.
func _pruefe_antrieb(a) -> void:
	var quellen := _fahrquellen(a)
	var bereit := quellen.size() == 4
	for quelle in quellen:
		if not is_instance_valid(quelle) or not quelle is AudioStreamPlayer3D or quelle.stream == null:
			bereit = false
	_check("Fahrquellen", bereit, "%d Quellen" % quellen.size())
	if not bereit:
		return
	var klang = a._fahrklang
	var grund: AudioStreamPlayer3D = klang.grund
	var lastton: AudioStreamPlayer3D = klang.lastton
	var rollen: AudioStreamPlayer3D = klang.rollen
	var bus := preload("res://scripts/ton.gd").STRASSE
	_check("Motorbus", grund.playing and grund.bus == bus and lastton.bus == bus,
			"Grundton %s, Lastton %s" % [grund.bus, lastton.bus])
	var start := _vor(a)
	_check("Rollgeräusch", start > 10.0 and a._auf_boden() and not _spielt(a)
			and rollen.playing and rollen.volume_db > -60.0,
			"%.1f km/h, %.1f dB, aktiv %s" % [start * 3.6, rollen.volume_db, rollen.playing])
	Input.action_press("vorwaerts", 1.0)
	await _takte(60)
	var tempo := _vor(a)
	var zug: float = klang.last
	var pegel: float = lastton.volume_db
	_check("Motorlast", tempo > start + 0.5 and zug > 0.35 and lastton.playing and pegel > -60.0,
			"%.1f → %.1f km/h, Gang %d, Last %.2f, %.1f dB" % [start * 3.6, tempo * 3.6, klang.gang, zug, pegel])
	Input.action_release("vorwaerts")
	Input.action_press("rueckwaerts", 1.0)
	await _takte(30)
	# Bei noch positiver Fahrt ist die Rückwärtstaste die Bremse.
	var nachher := _vor(a)
	_check("Bremsen_ohne_Gas", a.brake > 0.0 and nachher > 1.0 and nachher < tempo - 0.5
			and grund.playing and klang.last < zug - 0.2 and (not lastton.playing or lastton.volume_db < pegel - 1.0),
			"%.1f → %.1f km/h, Last %.2f → %.2f, %.1f → %.1f dB" % [
					tempo * 3.6, nachher * 3.6, zug, klang.last, pegel, lastton.volume_db])
	_los()


func _fahrt(a, titel: String, kmh: float, seite: String, lenken: float, dauer: int) -> void:
	await _setze(a)
	_tempo(a,kmh)
	if seite!="":
		Input.action_press(seite,lenken)
	var laut := 0
	var ausschlag := 0.0
	var start: Vector3 = a.global_position
	for i in dauer:
		await physics_frame
		ausschlag = maxf(ausschlag,absf(a.steering))
		if _spielt(a):
			laut += 1
	_los()
	var weg := start.distance_to(a.global_position)
	_check(titel,laut==0 and weg>1.0 and a._auf_boden() and (seite=="" or ausschlag>0.03),
			"%d/%d Takte hörbar, %.2f m, Lenkwinkel %.1f°" % [laut,dauer,weg,rad_to_deg(ausschlag)])


func _drift(a, ausstieg: bool) -> void:
	await _setze(a)
	_tempo(a,60.0)
	Input.action_press("links")
	await _takte(6)
	Input.action_press("handbremse")
	var pegel := -100.0
	var schlupf := 0.0
	var spuren := _spuren()
	for i in 60:
		await physics_frame
		schlupf = maxf(schlupf,_schlupf(a))
		if _spielt(a):
			pegel = maxf(pegel,a._quietschen.volume_db)
			if ausstieg:
				break
	_los()
	if ausstieg:
		var spielte := _spielt(a)
		var quellen := _fahrquellen(a)
		welt._aussteigen()
		await _takte(6)
		_check("Ausstieg",spielte and a.fahrer==null and not _spielt(a),str([spielte,_spielt(a)]))
		var aktiv := 0
		for quelle in quellen:
			if is_instance_valid(quelle) and quelle.playing:
				aktiv += 1
		_check("Fahrruhe", quellen.size() == 4 and aktiv == 0, "%d von %d Quellen laufen" % [aktiv, quellen.size()])
		return
	_check("Drift",pegel> -30.0 and pegel<= -14.9 and schlupf>=20.0 and _spuren()>spuren,
			"%.1f dB, Schlupfwinkel %.1f°, %d Spuren" % [pegel,schlupf,_spuren()-spuren])
	Input.action_press("vorwaerts",0.5)
	await _takte(150)
	_los()
	_check("Gefangen",_schlupf(a)<10.0 and not _spielt(a),str([_schlupf(a),_spielt(a)]))


## Energie der beiden früheren Pfeiftöne im Verhältnis zur Gesamtenergie.
func _welle() -> void:
	var ton: AudioStreamWAV = load("res://scripts/fahrtechnik.gd").quietschton()
	var daten := ton.data
	var n := daten.size()/2
	var energie := 0.0
	for i in n:
		var wert := daten.decode_s16(i*2)/32768.0
		energie += wert*wert
	var rms := sqrt(energie/maxi(n,1))
	_check("Reibung",rms>0.025 and rms<0.25 and ton.loop_end==n,"Effektivwert %.4f" % rms)
	for hz in [1040,1310]:
		var f := 2.0*cos(TAU*float(hz)/ton.mix_rate)
		var p := 0.0
		var q := 0.0
		for i in n:
			var neu := daten.decode_s16(i*2)/32768.0+f*p-q
			q = p
			p = neu
		var anteil := 2.0*(p*p+q*q-f*p*q)/maxf(n*energie,0.00001)
		_check("Kein_Pfeifen_%d_Hz"%hz,anteil<0.002,"%.5f %%"%(100.0*anteil))
