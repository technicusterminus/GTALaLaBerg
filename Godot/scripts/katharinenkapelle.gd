extends HauptplatzFronten
## Katharinenstraße 15. LoD2-Baukörper mit Details nach Ortsfotos.
const GIEBEL_A := Vector2(-391.02,373.14)
const GIEBEL_B := Vector2(-396.54,377.17)
const MAUER_A := Vector2(-395.7,371.18)
const MAUER_B := Vector2(-379.0,363.10)

func stelle(sektor: Node3D) -> void:
	var gruppe := Node3D.new()
	gruppe.name = "Kriegergedächtniskapelle"
	sektor.add_child(gruppe)
	sektor.set_meta("kapellenvorplatz", Rect2(-401.0, 360.0, 24.0, 18.0))
	_front(gruppe, "Nordgiebel", GIEBEL_A, GIEBEL_B, func(_p: Vector2) -> float: return 9.15)
	_spitze(0.73, 0.02, 1.36, 2.48, 0.26, "#392f27")
	for i in 7:
		var x := 0.19 + 0.18 * i
		var hoehe := 1.46 + 0.60 * (1.0 - absf(x - 0.73) / 0.65)
		_kasten(Vector3(x, 0.08 + hoehe * 0.5, 0.292), Vector3(0.173, hoehe, 0.022),
				"#544432" if i % 2 == 0 else "#493b2e")
	_kasten(Vector3(0.64, 1.02, 0.323), Vector3(0.045, 0.17, 0.05), "#91734e")
	_spitze(-0.50, 2.64, 1.13, 1.63, 0.23, "#394145")
	_spitze(0.0, 4.62, 2.62, 4.72, 0.105, "#bdb4a0")
	for seite: float in [-1.0, 1.0]:
		_spitze(seite * 1.83, 4.62, 0.64, 0.86, 0.105, "#bdb4a0")
	_kasten(Vector3(0.73, 2.86, 0.29), Vector3(0.075, 0.51, 0.07), "#574c3c")
	_kasten(Vector3(0.73, 2.96, 0.29), Vector3(0.30, 0.064, 0.07), "#574c3c")
	_abschliessen()
	_front(gruppe, "Chorfenster", Vector2(-383.54,373.50), Vector2(-386.49,373.84),
			func(_p: Vector2) -> float: return 9.0)
	_spitze(0.0, 0.63, 1.21, 2.52, 0.21, "#394145")
	for i in 6:
		_kasten(Vector3(0, 0.86 + i * 0.27, 0.249), Vector3(0.95, 0.024, 0.025), "#666c68")
	_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], _ton(farbe))
	_gesamt.clear()
	_glockenturm(gruppe)
	_mauer(gruppe)
	_pflaster(gruppe)

func _bogen(x: float, unten: float, breite: float, hoehe: float) -> PackedVector2Array:
	var halb := breite * 0.5
	var punkte := PackedVector2Array([Vector2(x - halb, unten), Vector2(x + halb, unten)])
	for i in 17:
		var t := float(i) / 8.0 - 1.0
		punkte.append(Vector2(x - t * halb, unten + hoehe * (1.0 - 0.32 * pow(absf(t), 1.6))))
	return punkte

func _spitze(x: float, unten: float, breite: float, hoehe: float, tiefe: float, fuellung: String) -> void:
	_polygon(_bogen(x, unten, breite + 0.24, hoehe + 0.12), tiefe, _ton("#a89b87"))
	_polygon(_bogen(x, unten + 0.04, breite, hoehe - 0.04), tiefe + 0.014, _ton(fuellung))
	_leiste(x, unten + 0.02, breite + 0.22, 0.083, tiefe + 0.06, "#a29580")

func _glockenturm(gruppe: Node3D) -> void:
	_front(gruppe, "Schallöffnung", Vector2(-380.54,373.91), Vector2(-382.08,373.61),
			func(_p: Vector2) -> float: return 16.9)
	_spitze(0.0, 0.66, 0.66, 1.95, 0.12, "#302a25")
	for i in 8:
		_kasten(Vector3(0.0, 0.79 + i * 0.15, 0.15), Vector3(0.61, 0.044, 0.055), "#54473a")
	var kranz := _ton("#c1b49c")
	for y: float in [16.25, 20.12]:
		var gesims := _modell._quader(gruppe, Vector3(-381.44, y, 374.50), Vector3(1.92, 0.14, 1.91), kranz)
		gesims.rotation.y = -0.19
	_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], _ton(farbe))
	_gesamt.clear()

func _mauer(gruppe: Node3D) -> void:
	var achse := MAUER_A.direction_to(MAUER_B)
	var laenge := MAUER_A.distance_to(MAUER_B)
	var wand := StaticBody3D.new()
	wand.name = "Backsteinmauer mit Ziegelkrone"
	wand.position = Vector3(MAUER_A.x, 9.0, MAUER_A.y)
	wand.rotation.y = -achse.angle()
	gruppe.add_child(wand)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shader/kapellenmauer.gdshader")
	var masse := Vector3(laenge, 1.60, 0.43)
	var mitte := Vector3(laenge * 0.5, 0.58, 0)
	_modell._quader(wand, mitte, masse, material)
	var form := BoxShape3D.new()
	form.size = masse
	var koll := CollisionShape3D.new()
	koll.shape = form
	koll.position = mitte
	wand.add_child(koll)
	var ziegel: Array[Transform3D] = []
	for i in floori(laenge / 0.20):
		var x := (i + 0.5) * 0.20
		for seite: float in [-1.0, 1.0]:
			ziegel.append(_modell._stab(Vector3(x, 1.51, 0), Vector3(x, 1.34, seite * 0.31), 0.19, 0.06))
	_modell._sammelnetz(wand, ziegel, _ton("#9b573d"))
	var garten := preload("res://scripts/katharinengarten.gd").new()
	garten.baum(wand,4.35,-0.76,5.45,"Baum_Ahorn")
	garten.beet(wand,0.45,4.34,-0.56,0.59,"#ede4bf")
	garten.beet(wand,4.42,8.76,-0.57,0.88,"#bf4251")
	garten.stelle(gruppe.get_parent())

func _pflaster(gruppe: Node3D) -> void:
	var start := Vector3(-394.59, 9.19, 375.30)
	var ende := Vector3(-395.77, 9.16, 373.91)
	var achse := start.direction_to(ende)
	var quer := achse.cross(Vector3.UP).normalized()
	var steine: Array[Transform3D] = []
	for reihe in 7:
		for spalte in 6:
			var mitte := start.lerp(ende, (reihe + 0.5) / 7.0) + quer * (spalte - 2.5) * 0.31
			mitte += achse * (0.027 if spalte % 2 == 0 else -0.027)
			steine.append(_modell._stab(mitte - achse * 0.132, mitte + achse * 0.132, 0.297, 0.035))
	_modell._sammelnetz(gruppe, steine, _ton("#a69c89"))
