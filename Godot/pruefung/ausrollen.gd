extends "res://pruefung/fahren.gd"
## Echte Fahrzeugphysik mit wiederholbarer Anfangsgeschwindigkeit und
## normalem Ausstieg, jeweils auf ebener Fahrbahn und 6 % Gefälle.
const TEMPO := 50.0 / 3.6
var vorher := false


func _lauf() -> void:
	vorher = "--vorher" in OS.get_cmdline_user_args()
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null:
		await physics_frame
	welt.polizei.set_physics_process(false)
	_baue_flaeche()
	var a = welt.auto
	welt._steige_ein(a)
	var eben := await _versuch(a,0.0,TEMPO)
	var bergauf := await _versuch(a,0.06,TEMPO)
	var bergab := await _versuch(a,-0.06,TEMPO)
	_check("Gefaelle",bergauf+1 < eben and eben+1 < bergab,"%.2f < %.2f < %.2f m" % [bergauf,eben,bergab])
	await _versuch(a,0.0,-7.0)
	await _wechsel(a)
	_check("Maus_frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,str(Input.mouse_mode))
	print("AUSROLLEN Ende vorher=",vorher," fehler=",fehler)
	quit(0 if vorher or fehler==0 else 1)


func _versuch(a, steigung: float, tempo: float) -> float:
	var name := "Fahrt_%d_%d" % [roundi(steigung*100),roundi(tempo*3.6)]
	var lage := Basis(Vector3.RIGHT,atan(steigung))
	flaeche.global_transform = Transform3D(lage,Vector3.UP*HOEHE-lage.y)
	_los()
	await _versetze(a,Transform3D(lage,Vector3.UP*(HOEHE+0.52)))
	await _takte(55)
	_check(name+"_Boden",a._auf_boden(),str(a.global_position))
	var fahrt := -lage.z*signf(tempo)
	a.sleeping = false
	a.linear_velocity = fahrt*absf(tempo)
	PhysicsServer3D.body_set_state(a.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,a.linear_velocity)
	Input.action_press("vorwaerts" if tempo>0 else "rueckwaerts")
	welt._aussteigen()
	var start: Vector3 = a.global_position
	var messung := PackedFloat32Array()
	var ruecklauf := 0.0
	var antrieb := 0.0
	var takt := Engine.physics_ticks_per_second
	var zeit := 0
	var dauer := 0
	for i in 15*takt:
		await physics_frame
		zeit += 1
		var v: float = a.linear_velocity.dot(fahrt)
		if zeit==1 or zeit==takt or zeit==3*takt:
			messung.append(v)
		if zeit==takt:
			_los()
		antrieb = maxf(antrieb,absf(a.engine_force))
		ruecklauf = minf(ruecklauf,v)
		dauer = dauer+1 if absf(v)<0.075 else 0
		if dauer>=takt/4 and zeit>=3*takt:
			break
	var ende: Vector3 = a.global_position
	var weg := (ende-start).dot(fahrt)
	await _takte(2*takt)
	var drift: float = a.global_position.distance_to(ende)
	_check(name+"_Schwung",messung[0]>absf(tempo)*0.95 and antrieb==0 and a.fahrer==null,str([messung,antrieb]))
	_check(name+"_Auslauf",absf(tempo)>messung[1] and messung[1]>messung[2] and ruecklauf> -0.15,str([messung,ruecklauf]))
	var passend := steigung!=0 or (weg>3.0 and weg<65.0)
	_check(name+"_Stillstand",dauer>=takt/4 and drift<0.1 and passend,"%.2f m nach %.2f s, Drift %.3f m" % [weg,float(zeit)/takt,drift])
	welt._steige_ein(a)
	return weg


func _wechsel(a) -> void:
	await _setze(a,Vector3.UP*(HOEHE+0.6))
	Input.action_press("links")
	Input.action_press("handbremse")
	await _takte(14)
	welt._aussteigen()
	_los()
	await _takte(40)
	_check("Handbremse_geloest",not a._hand_an and is_zero_approx(a._lenkung),str([a._hand_an,a._lenkung]))
	welt._steige_ein(a)
	# Die Eingabebelegung wechselt im folgenden Prozessbild zurück zum Wagen.
	await _takte(10)
	Input.action_press("vorwaerts")
	await _takte(70)
	var tempo := _vor(a)
	print("AUSROLLEN Gas ",[Input.get_axis("rueckwaerts","vorwaerts"),a.engine_force,a.brake,a.sleeping,a.gesperrt,a.leben,a._auf_boden()])
	_los()
	Input.action_press("rueckwaerts")
	await _takte(15)
	_check("Wiedereinstieg",tempo>3 and _vor(a)<tempo-0.8 and absf(a.steering)<0.01,str([tempo,_vor(a),a.steering]))
	_los()
	await _versetze(a,Transform3D(Basis.IDENTITY, Vector3.UP*(HOEHE+12)))
	a.linear_velocity = Vector3.FORWARD*TEMPO
	welt._aussteigen()
	await _takte(12)
	_check("In_der_Luft",not a._auf_boden() and a.linear_velocity.y < -1.0 and _vor(a)>TEMPO-0.08,str(a.linear_velocity))
