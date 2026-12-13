extends SceneTree
## Vollständiger Transport ohne Stadtstreaming. Der Patient bleibt dieselbe Figur
## von der Klinik bis zum Haltepunkt. Ein Hindernis sperrt kurz die Ausfahrt.
const Betrieb := preload("res://scripts/klinikleben.gd")


func _initialize() -> void:
	seed(4713)
	_pruefe.call_deferred()


func _pruefe() -> void:
	var portal := Node3D.new()
	portal.transform = Transform3D(Basis(Vector3.UP,Klinikum.ACHSE),Klinikum.EINGANG)
	root.add_child(portal)
	var kamera := Camera3D.new()
	kamera.position = Vector3(-2,2,-18)
	portal.add_child(kamera)
	kamera.look_at(portal.to_global(Vector3(-4,1,-10)))
	preload("res://scripts/klinikvorfahrt.gd").baue(portal,portal.to_local(Klinikum.VORPLATZ))
	var betrieb := Betrieb.new()
	portal.add_child(betrieb)
	var wagen := betrieb._wagen
	var sperre := StaticBody3D.new()
	portal.add_child(sperre)
	sperre.add_to_group("verletzbar")
	sperre.global_position = wagen.to_global(Vector3(-3.8,0,0))
	var ablauf := []
	var gebremst := false
	var patient: Passant
	var ok := true
	var frist := Time.get_ticks_msec()+75000
	while Time.get_ticks_msec()<frist:
		await physics_frame
		if betrieb._leute.is_empty():
			continue
		if patient == null:
			patient = betrieb._leute[0]
		var phase := betrieb.phase
		var ort := wagen.to_local(patient.global_position)
		if ablauf.is_empty() or ablauf.back()!=phase:
			ablauf.append(phase)
			print("KTW ",Betrieb.Phase.keys()[phase]," Sitz=",ort," Strecke=",betrieb.strecke)
		if phase == Betrieb.Phase.HEBEN:
			ok = ok and wagen._hub.visible and wagen.oeffnung == 1.0
			ok = ok and ort.distance_to(wagen._hub.position)<0.005
		if phase >= Betrieb.Phase.VERSTAUEN:
			ok = ok and patient.hat_figur() and ort.distance_to(Vector3(1.04,wagen.BODEN,0))<0.005
		if phase >= Betrieb.Phase.FAHRT:
			ok = ok and wagen.oeffnung == 0.0 and not wagen._hub.visible
			if not gebremst and betrieb.zeit>0.65:
				ok = ok and betrieb.strecke == 0
				sperre.queue_free()
				gebremst = true
		if phase == Betrieb.Phase.ZIEL or not ok:
			break
	ok = ok and gebremst and ablauf == Betrieb.Phase.values() and betrieb.strecke>60.0
	print("KTWTEST Phasen=",ablauf," Hindernis=",gebremst," bestanden=",ok)
	portal.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)
