extends Node3D
## Ortsgebundene Wege. Figuren, Animationen und Begegnungen nutzen denselben
## Wegfolger und dieselbe Sichtweitenbegrenzung wie im übrigen Stadtverkehr.
const DIALOGE := [
	["Hast du meine Tasche?", "Ja, alles dabei."],
	["Wie schön, dass du da bist!", "Ich hab dir die Zeitung mitgebracht."],
	["Gehen wir noch ein paar Schritte?", "Ja, bis zur Linde und zurück."],
	["Fahren wir gleich los?", "Ja, ich komme mit."],
	["Weißt du, wo der Aufzug ist?", "Links hinter dem Empfang."],
	["Möchtest du eine Pause?", "Setzen wir uns kurz."],
]
var _wagen := preload("res://scripts/krankentransport.gd").new()
var _leute: Array[Passant] = []
var _takt := 0.0
var _runde := [0, 0, 0]
var _sprechpause := 0.0


func _ready() -> void:
	_wagen.name = "Krankentransport"
	_wagen.position = Vector3(-7.34,0.154,-9.88)
	_wagen.rotation.y = 0.218
	add_child(_wagen)
	# Erst nach Anmeldung des neuen Bodenmeshs die Sohlenhöhe abfragen.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var wege := [
		[Vector2(-0.71,-7.27),Vector2(-1.76,-8.64),Vector2(-2.80,-10.86)],
		[Vector2(-1.74,-7.22),Vector2(-2.62,-8.32),Vector2(-3.0,-9.42)],
		[Vector2(1.68,-20.9),Vector2(1.68,-14.1),Vector2(1.70,-10.7),Vector2(1.15,-7.43)],
		[Vector2(0.51,-7.4),Vector2(0.78,-10.9),Vector2(0.88,-15.3),Vector2(1.0,-22.8)],
		[Vector2(-5.19,-21.9),Vector2(-5.17,-17.9),Vector2(-5.68,-15.88),Vector2(-6.68,-14.28)],
		[Vector2(-7.62,-13.29),Vector2(-5.42,-14.92),Vector2(-4.65,-18.9),Vector2(-4.49,-22.7)],
	]
	var routen: Array[PackedVector3Array] = []
	for linie: Array in wege:
		var route := PackedVector3Array()
		for i in range(1,linie.size()):
			var a: Vector2 = linie[i-1]
			var b: Vector2 = linie[i]
			var n := ceili(a.distance_to(b)/0.36)
			for j in range(0 if i == 1 else 1,n+1):
				var p := a.lerp(b,float(j)/n)
				var ort := to_global(Vector3(p.x,0,p.y))
				var frage := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*0.34,ort-Vector3.UP*0.55,1)
				var boden := get_world_3d().direct_space_state.intersect_ray(frage)
				if not boden.is_empty():
					ort.y = boden.position.y
				route.append(ort)
		routen.append(route)
	var rollen := ["Rollstuhlpatient","Begleitung","Besucher","Besucherin","Patient","Angehoerige"]
	var menschen := ["Rollstuhlfahrer","Frau_mittel","Mann_mittel","Frau_jung","Senior","Seniorin"]
	for i in routen.size():
		var gast := Passant.new()
		gast.name = rollen[i]
		gast.farbe = 216 + i
		gast.modellwunsch = Figur.MENSCHEN.find(menschen[i])
		gast.tempo_ms = [0.90,0.85,1.21,1.39,0.95,1.07][i]
		gast.weg.setze(routen[i],false)
		gast.weg.bewege([0.32,0.09,2.44,1.05,3.45,0.61][i])
		gast.halt_am_ziel = Vector2(4.0 + i, 7.0 if i < 2 else 2.2 + i)
		add_child(gast)
		_leute.append(gast)


func _physics_process(delta: float) -> void:
	_takt -= delta
	if _takt > 0.0 or _leute.size() < 6:
		return
	_takt = 0.23
	var kamera := get_viewport().get_camera_3d()
	if not kamera or kamera.global_position.distance_squared_to(global_position) > 110.0*110.0:
		return
	var heck := _wagen.to_global(Vector3(3.0,0,0))
	var abstand := minf(heck.distance_to(_leute[0].global_position),heck.distance_to(_leute[1].global_position))
	_wagen.offen = abstand < (3.12 if _wagen.offen else 2.48)
	_sprechpause -= 0.23
	if _sprechpause > 0.0:
		return
	for i in 3:
		var a := _leute[2*i]
		var b := _leute[2*i+1]
		if i == 0 and (abstand > 2.05 or a.weg.richtung < 0):
			continue
		if i == 2 and a.weg.wenden == 0:
			continue
		if not a.hat_figur() or not b.hat_figur() or not a.ist_gespraechsbereit() or not b.ist_gespraechsbereit():
			continue
		if a.global_position.distance_squared_to(b.global_position) > 1.64*1.64:
			continue
		var satz: Array = DIALOGE[i + 3 * (_runde[i] % 2)]
		_sprechpause = 6.4
		_runde[i] += 1
		a.begegne(b,satz[0],5.6,"Reden")
		b.begegne(a,"",5.6,"Idle")
		get_tree().create_timer(2.5,false).timeout.connect(_antwort.bind(a,b,satz[1]))
		break


func _antwort(a: Passant, b: Passant, text: String) -> void:
	if is_instance_valid(a) and is_instance_valid(b) and a.redet_mit(b) and b.redet_mit(a):
		a.begegne(b,"",3.0,"Idle")
		b.begegne(a,text,3.0,"Reden")
