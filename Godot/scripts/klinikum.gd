class_name Klinikum
extends RefCounted
## Außenbauteile am vorhandenen LoD2-Klinikum. Die Eingangsachse folgt der
## Nordfassade und dem Karl-Mohrenweis-Platz im Stadtmesh.

const SEKTOR := Vector2i(-4, 0)
const EINGANG := Vector3(-1613.6, 28.73, 122.0)
const ACHSE := 0.322
const VORPLATZ := Vector3(-1627.25, 28.66, 109.0)

var _metall := _material(Color("#627686"), 0.53, 0.35)
var _aluminium := _material(Color("#c4cbd0"), 0.49, 0.44)
var _glas := _material(Color("#315f72"), 0.23, 0.30)
var _glas_dunkel := _material(Color("#213941"), 0.31, 0.21)
var _sockel := _material(Color("#a4a8a7"), 0.85)
var _blau := _material(Color("#226480"), 0.52)
var _gelb := _material(Color("#dca82c"), 0.59)
var _spiegel := ShaderMaterial.new()
var _blech := _material(Color("#c2ced0"), 0.61, 0.16)


static func auf_vorplatz(ort: Vector3) -> bool:
	var p := (Vector2(ort.x, ort.z) - Vector2(EINGANG.x, EINGANG.z)).rotated(ACHSE)
	return Rect2(-17.0, -25.0, 32.0, 19.0).has_point(p)


static func in_ausfahrt(ort: Vector3) -> bool:
	var lokal := (ort-EINGANG).rotated(Vector3.UP,-ACHSE)
	return absf(lokal.x+15.79)<2.38 and lokal.z > -29.0 and lokal.z < -16.5


func baue(sektor: Node3D) -> void:
	var detail := Node3D.new()
	detail.name = "KlinikumHaupteingang"
	detail.position = EINGANG
	detail.rotation.y = ACHSE
	sektor.add_child(detail)
	_spiegel.shader = preload("res://shader/fassadenglas.gdshader")
	_spiegel.set_shader_parameter("gegenblick", preload("res://texturen/gegenblick_klinikum.jpg"))
	_spiegel.set_shader_parameter("aufnahme", detail.transform * Vector3(0, 5.3, -9.7))
	_spiegel.set_shader_parameter("entfernung", 39.0)
	_spiegel.set_shader_parameter("spiegelung", 0.125)
	_verbindung(detail)
	_eingang(detail)
	_oberbau(detail)
	_schriftzug(detail)
	_vorplatz(detail)
	preload("res://scripts/klinikvorfahrt.gd").baue(detail, detail.transform.affine_inverse() * VORPLATZ)
	var betrieb := preload("res://scripts/klinikleben.gd").new()
	betrieb.name = "Klinikleben"
	detail.add_child(betrieb)


func _verbindung(eltern: Node3D) -> void:
	# Glasgalerien links und rechts vom vorspringenden Atrium.
	var sockelfenster: Array[Transform3D] = []
	var profile: Array[Transform3D] = []
	for x in [-14.4, 14.4]:
		_quader(eltern, Vector3(x, 1.35, -2.65), Vector3(15.0, 2.75, 5.45), _sockel)
		_quader(eltern, Vector3(x, 4.11, -3.0), Vector3(15.0, 2.68, 5.68), _glas)
		_quader(eltern, Vector3(x, 5.52, -3.0), Vector3(15.25, 0.25, 6.00), _aluminium)
		_quader(eltern, Vector3(x, 2.79, -5.86), Vector3(15.2, 0.16, 0.14), _metall)
		_fensterglas(eltern, Vector3(x, 4.12, -5.845), Vector2(14.95, 2.55))
		for i in 10:
			var fenster_x := float(x) - 7.11 + i * 1.58
			_quader(eltern, Vector3(fenster_x, 4.13, -5.85), Vector3(0.073, 2.60, 0.13), _aluminium)
			if i < 9:
				var p := Vector3(fenster_x + 0.78, 1.48, -5.45)
				sockelfenster.append(Transform3D(Basis.from_scale(Vector3(1.23, 0.98, 0.07)), p))
				profile.append(Transform3D(Basis.from_scale(Vector3(1.34, 1.09, 0.08)), p + Vector3.BACK * 0.046))
				profile.append(Transform3D(Basis.from_scale(Vector3(0.044, 1.03, 0.05)), p + Vector3.FORWARD * 0.058))
				profile.append(Transform3D(Basis.from_scale(Vector3(1.38, 0.049, 0.22)), p + Vector3.DOWN * 0.52))
		_quader(eltern, Vector3(x, 4.52, -5.86), Vector3(15.0, 0.058, 0.13), _aluminium)
	var modell := Brueckenmodell.new()
	modell._sammelnetz(eltern, sockelfenster, _stationsglas())
	modell._sammelnetz(eltern, profile, _aluminium)


func _stationsglas() -> ShaderMaterial:
	var glas := ShaderMaterial.new()
	glas.shader = preload("res://shader/stationsfenster.gdshader")
	glas.set_shader_parameter("umfeld", preload("res://texturen/gegenblick_klinikum.jpg"))
	return glas


func _eingang(eltern: Node3D) -> void:
	# Zurückliegende Türzone und auskragende, zum Vorplatz geneigte Glasfront.
	_quader(eltern, Vector3(0, 1.45, -5.23), Vector3(7.2, 2.90, 2.80), _glas_dunkel)
	_quader(eltern, Vector3(0, 2.95, -6.13), Vector3(8.1, 0.24, 1.67), _metall)
	_quader(eltern, Vector3(0, 2.84, -6.94), Vector3(5.3, 0.14, 0.07), _gelb)
	for x in [-2.62, -1.31, 0.0, 1.31, 2.62]:
		_quader(eltern, Vector3(x, 1.48, -6.66), Vector3(0.078, 2.65, 0.08), _aluminium)
	_quader(eltern, Vector3(0, 2.58, -6.67), Vector3(5.3, 0.065, 0.08), _aluminium)
	_quader(eltern, Vector3(0, 3.20, -4.7), Vector3(13.15, 0.66, 8.24), _aluminium)
	_quader(eltern, Vector3(0, 5.35, -3.20), Vector3(12.96, 3.58, 5.70), _blech)
	_quader(eltern, Vector3(0, 7.37, -4.95), Vector3(13.55, 0.25, 9.0), _aluminium)

	var glasfront := Node3D.new()
	glasfront.position = Vector3(0, 5.33, -8.82)
	glasfront.rotation.x = -0.14
	eltern.add_child(glasfront)
	_fensterglas(glasfront, Vector3.ZERO, Vector2(13.12, 3.76))
	_quader(glasfront, Vector3(0, 1.41, -0.09), Vector3(13.07, 0.81, 0.10), _gelb)
	_quader(glasfront, Vector3(0, -1.49, -0.10), Vector3(13.10, 0.69, 0.10), _material(Color("#6895a0"), 0.48))
	for x in [-6.57, -2.17, 2.17, 6.57]:
		_quader(glasfront, Vector3(x, 0.0, -0.17), Vector3(0.075, 3.82, 0.12), _aluminium)
	for y in [-1.87, -1.08, 0.74, 0.99, 1.88]:
		_quader(glasfront, Vector3(0, y, -0.16), Vector3(13.22, 0.075, 0.12), _aluminium)
	for x in [-6.52, 6.52]:
		_quader(eltern, Vector3(x, 6.83, -6.49), Vector3(0.11, 0.76, 4.49), _gelb)
		_quader(eltern, Vector3(x, 2.91, -7.73), Vector3(0.16, 0.85, 0.19), _metall)
	_foyer(eltern)


func _fensterglas(eltern: Node3D, ort: Vector3, masse: Vector2) -> void:
	var scheibe := QuadMesh.new()
	scheibe.size = masse
	var fenster := _modell(eltern, scheibe, ort, _spiegel)
	fenster.rotation.y = PI
	fenster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _foyer(eltern: Node3D) -> void:
	# Hinter dem Glas liegen die Galerie und der Handlauf, davor bleibt der Eingang frei.
	var licht := _material(Color("#fff3dd"), 0.45)
	licht.emission_enabled = true
	licht.emission = Color("#fff1d8")
	licht.emission_energy_multiplier = 0.83
	var wand := _material(Color("#d3c6aa"), 0.8)
	_quader(eltern, Vector3(0, 5.24, -6.09), Vector3(12.94, 3.37, 0.06), wand)
	_quader(eltern, Vector3(0, 6.93, -7.44), Vector3(13, 0.10, 2.83), _blech)
	for s: float in [-1.0, 1.0]:
		_quader(eltern, Vector3(s * 6.48, 5.27, -7.45), Vector3(0.13, 3.5, 2.85), _blech)
		_quader(eltern, Vector3(s * 4.32, 5.21, -6.9), Vector3(0.19, 3.45, 0.22), _blech)
		_quader(eltern, Vector3(s * 5.23, 1.40, -5.6), Vector3(3.27, 2.8, 0.55), _sockel)
		_quader(eltern, Vector3(s * 5.23, 1.52, -5.91), Vector3(2.85, 1.19, 0.08), _aluminium)
		_quader(eltern, Vector3(s * 5.23, 1.52, -5.96), Vector3(2.76, 1.10, 0.055), _glas_dunkel)
		_fensterglas(eltern, Vector3(s * 5.23, 1.52, -5.995), Vector2(2.76,1.10))
		_quader(eltern, Vector3(s * 5.23, 0.95, -6.01), Vector3(2.91, 0.061, 0.23), _metall)
		for steg: float in [-0.46, 0.46]:
			_quader(eltern, Vector3(s * 5.23 + steg, 1.52, -6.02), Vector3(0.045, 1.14, 0.06), _aluminium)
	for i in 5:
		var x := (i - 2) * 2.52
		_quader(eltern, Vector3(x, 5.24, -6.14), Vector3(1.74, 1.83, 0.08), _metall)
		_quader(eltern, Vector3(x, 5.24, -6.20), Vector3(1.60, 1.68, 0.06), _glas_dunkel)
		_quader(eltern, Vector3(x, 5.24, -6.24), Vector3(0.06, 1.68, 0.06), _blech)
		_quader(eltern, Vector3(x, 6.75, -7.22), Vector3(1.70, 0.075, 0.25), licht)
		_quader(eltern, Vector3(x, 4.21, -8.0), Vector3(0.05, 1.30, 0.05), _aluminium)
	_quader(eltern, Vector3(0, 4.85, -8.0), Vector3(12.96, 0.06, 0.06), _aluminium)
	_fensterglas(eltern, Vector3(0, 1.37, -6.64), Vector2(5.21, 2.42))
	for s: float in [-1.0, 1.0]:
		_quader(eltern, Vector3(s * 1.97, 1.44, -6.70), Vector3(0.54, 0.75, 0.025), _blech)
		_quader(eltern, Vector3(s * 1.97, 1.64, -6.72), Vector3(0.54, 0.19, 0.025), _blau)
		_quader(eltern, Vector3(s * 2.68, 1.59, -6.77), Vector3(0.074, 1.78, 0.06), licht)
		_quader(eltern, Vector3(s * 0.65, 1.13, -6.68), Vector3(1.23, 0.052, 0.022), _blech)
	_quader(eltern, Vector3(0, 2.69, -6.79), Vector3(2.68, 0.23, 0.05), _blech)
	_text(eltern, "Haupteingang", Vector3(0, 2.69, -6.83), 48, 0.0038)


# Aufriss nach dem Titelbild der Umwelterklärung 2025 des Klinikums Landsberg.
# Der zurückversetzte obere Gebäuderiegel trägt Schriftzug und Blechdach.
func _oberbau(eltern: Node3D) -> void:
	_quader(eltern, Vector3(0, 8.61, -1.17), Vector3(43.74, 6.12, 8.8), _blech)
	_quader(eltern, Vector3(0, 11.72, -1.17), Vector3(43.94, 0.16, 8.98), _metall)
	var rahmen: Array[Transform3D] = []
	var glas: Array[Transform3D] = []
	var fuge: Array[Transform3D] = []
	var ocker: Array[Transform3D] = []
	var rollos: Array[Transform3D] = []
	var simse: Array[Transform3D] = []
	var laibungen: Array[Transform3D] = []
	for i in 26:
		var x := (i - 12.5) * 1.65
		for reihe in 3:
			if absf(x) < 3.6 or (reihe == 0 and absf(x) < 6.7):
				continue
			var y := 6.5 + reihe * 2.02
			var b := 1.05 if reihe == 2 else 1.51
			var h := 1.48 if reihe == 2 else 1.04
			rahmen.append(Transform3D(Basis.from_scale(Vector3(b + 0.11, h + 0.12, 0.08)), Vector3(x,y,-5.59)))
			glas.append(Transform3D(Basis.from_scale(Vector3(b, h, 0.07)), Vector3(x,y,-5.65)))
			var unten := y - h * 0.5
			simse.append(Transform3D(Basis.from_scale(Vector3(b + 0.13, 0.045, 0.22)), Vector3(x, unten, -5.67)))
			for seite in [-1, 1]:
				laibungen.append(Transform3D(Basis.from_scale(Vector3(0.041, h, 0.105)),
						Vector3(x + seite * b * 0.5, y, -5.69)))
			# Teilweise heruntergelassene Raffstores mit sichtbarer Endschiene.
			var anteil: float = [0.0, 0.21, 0.0, 0.46, 0.0, 0.0, 0.72, 0.32, 0.0][(i * 5 + reihe * 7) % 9]
			if anteil > 0.0:
				var hoch := anteil * h
				rollos.append(Transform3D(Basis.from_scale(Vector3(b - 0.06, hoch, 0.032)),
						Vector3(x, unten + h - hoch * 0.5, -5.718)))
				simse.append(Transform3D(Basis.from_scale(Vector3(b - 0.04, 0.033, 0.055)),
						Vector3(x, unten + h - hoch, -5.73)))
			if reihe == 2:
				rahmen.append(Transform3D(Basis.from_scale(Vector3(b,0.047,0.046)),Vector3(x,y+0.30,-5.69)))
			elif i % 3 == 1:
				ocker.append(Transform3D(Basis.from_scale(Vector3(0.22,h,0.05)),Vector3(x+0.62,y,-5.69)))
	for i in 17:
		fuge.append(Transform3D(Basis.from_scale(Vector3(43.72,0.015,0.022)),Vector3(0,5.73+i*0.36,-5.572)))
	var modell := Brueckenmodell.new()
	modell._sammelnetz(eltern, rahmen, _material(Color("#eef0ea"),0.49))
	modell._sammelnetz(eltern, glas, _stationsglas())
	modell._sammelnetz(eltern, simse, _metall)
	modell._sammelnetz(eltern, laibungen, _aluminium)
	modell._sammelnetz(eltern, rollos, _material(Color("#a3afb1"), 0.52, 0.26))
	modell._sammelnetz(eltern, fuge, _sockel)
	modell._sammelnetz(eltern, ocker, _gelb)
	# Vier ebene, an der Fassade ausgerichtete Dachflächen mit durchgehender Traufe.
	var dach := SurfaceTool.new()
	dach.begin(Mesh.PRIMITIVE_TRIANGLES)
	dach.set_smooth_group(-1)
	var traufe := PackedVector3Array()
	var first := PackedVector3Array()
	for ecke: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		traufe.append(Vector3(ecke.x * 6.70, 11.78, ecke.y * 4.36))
		first.append(Vector3(ecke.x * 5.47, 13.78, ecke.y * 3.54))
	for i in 4:
		var j := (i + 1) % 4
		for punkt in [traufe[i], traufe[j], first[j], traufe[i], first[j], first[i]]:
			dach.add_vertex(punkt)
	for i in [0, 1, 2, 0, 2, 3]:
		dach.add_vertex(first[i])
	dach.generate_normals()
	_modell(eltern, dach.commit(), Vector3(0, 0, -1.17), _metall)


func _schriftzug(eltern: Node3D) -> void:
	_text(eltern, "Klinikum", Vector3(0.47, 9.51, -5.64), 76, 0.014)
	_text(eltern, "Landsberg am Lech", Vector3(0.47, 8.84, -5.64), 56, 0.0086)
	var emblem := CylinderMesh.new()
	emblem.top_radius = 0.33
	emblem.bottom_radius = 0.33
	emblem.height = 0.094
	emblem.radial_segments = 28
	var punkt := _modell(eltern, emblem, Vector3(1.62, 10.74, -5.67), _gelb)
	punkt.rotation.x = PI * 0.5
	var bogen: Array[Transform3D] = []
	for i in 10:
		var winkel := 0.08 + 0.128 * i
		var radial := Vector3(cos(winkel), sin(winkel), 0)
		var form := Basis(Vector3.BACK, winkel) * Basis.from_scale(Vector3(0.22, 0.13, 0.09))
		bogen.append(Transform3D(form, punkt.position + radial * 0.77))
	Brueckenmodell.new()._sammelnetz(eltern, bogen, _blau)


func _vorplatz(eltern: Node3D) -> void:
	var mitte := eltern.transform.affine_inverse() * VORPLATZ
	var modell := Brueckenmodell.new()
	var granit := SurfaceTool.new()
	granit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var holz: Array[Transform3D] = []
	var stahl: Array[Transform3D] = []
	# Segmentierte Granitstufen um den vorhandenen Baum, innen ein Pflanzbeet.
	for j in 3:
		var radius := 1.63 + j * 0.52
		var n := 28 + 8 * j
		var h := 0.38 - 0.105 * j
		for i in n:
			var winkel := TAU * i / n + j * 0.05
			var basis := Basis(Vector3.UP, winkel)
			var pos := mitte + basis.z * radius + Vector3.UP * (h * 0.5 - 0.056)
			var links := Basis(Vector3.UP, winkel - PI/n + 0.002).z
			var rechts := Basis(Vector3.UP, winkel + PI/n - 0.002).z
			var oben := mitte + Vector3.UP * (h + 0.004)
			var a := oben + links * (radius - 0.26)
			var b := oben + rechts * (radius - 0.26)
			var c := oben + rechts * (radius + 0.26)
			var d := oben + links * (radius + 0.26)
			var tiefe := Vector3.DOWN * (h + 0.14)
			var farbe := Color("#777974") if j == 1 else Color("#aba69a")
			granit.set_color(farbe.srgb_to_linear() * (0.94 + 0.065 * sin(i * 2.7)))
			modell._viereck(granit,a,b,c,d)
			modell._viereck(granit,d,c,c+tiefe,d+tiefe)
			modell._viereck(granit,b,a,a+tiefe,b+tiefe)
			modell._viereck(granit,a,d,d+tiefe,a+tiefe)
			modell._viereck(granit,c,b,b+tiefe,c+tiefe)
			if j == 0 and i % 14 < 8:
				for latte in 3:
					var ort := pos + Vector3.UP * (h * 0.5 + 0.096) + basis.z * ((latte-1) * 0.134)
					holz.append(Transform3D(basis * Basis.from_scale(Vector3(0.345, 0.066, 0.121)), ort))
	var erde := CylinderMesh.new()
	erde.top_radius = 1.39
	erde.bottom_radius = 1.39
	erde.height = 0.41
	_modell(eltern, erde, mitte + Vector3.UP * 0.11, _material(Color("#423729"), 0.97))
	var insel := StaticBody3D.new()
	insel.name = "Bauminsel"
	var form := CylinderShape3D.new()
	form.radius = 1.86
	form.height = 0.54
	var kollision := CollisionShape3D.new()
	kollision.shape = form
	insel.add_child(kollision)
	insel.position = mitte + Vector3.UP * 0.19
	eltern.add_child(insel)
	var liguster := preload("res://scripts/liguster.gd")
	liguster.pflanze(eltern, Vector3(3.12,-0.14,-18.8), Vector3(11.32,-0.11,-18.8), 1.03, 1.04, Color("#618243"))
	liguster.pflanze(eltern, Vector3(3.60,-0.15,-18.82), Vector3(3.60,-0.19,-13.5), 0.87, 0.92, Color("#50763d"))
	liguster.pflanze(eltern, Vector3(-20.3,-0.14,-18.86), Vector3(-19.12,-0.15,-18.86), 0.84, 0.95, Color("#5b783c"))
	# Edelstahlhandlauf entlang der linken Rampe, frei von der Türöffnung.
	for i in 6:
		var pos := Vector3(2.52, 0.35, -7.18 - 1.13 * i)
		stahl.append(Transform3D(Basis.from_scale(Vector3(0.047, 1.23, 0.047)), pos))
	for y: float in [0.35, 0.61, 0.93]:
		stahl.append(Transform3D(Basis.from_scale(Vector3(0.058, 0.046, 5.72)), Vector3(2.52, y, -10.0)))
	granit.generate_normals()
	var stein := _material(Color.WHITE, 0.93)
	stein.vertex_color_use_as_albedo = true
	_modell(eltern, granit.commit(), Vector3.ZERO, stein)
	modell._sammelnetz(eltern, holz, _material(Color("#896040"), 0.68))
	modell._sammelnetz(eltern, stahl, _aluminium)
	var handlauf := StaticBody3D.new()
	handlauf.name = "Handlauf"
	var stab := BoxShape3D.new()
	stab.size = Vector3(0.065, 0.96, 5.72)
	var kontakt := CollisionShape3D.new()
	kontakt.shape = stab
	handlauf.add_child(kontakt)
	handlauf.position = Vector3(2.52, 0.48, -10.0)
	eltern.add_child(handlauf)
	_richtungsschild(eltern, mitte + Vector3(1.24, -0.02, -3.00))


func _richtungsschild(eltern: Node3D, fuss: Vector3) -> void:
	var mast := CylinderMesh.new()
	mast.top_radius = 0.032
	mast.bottom_radius = 0.032
	mast.height = 1.49
	_modell(eltern, mast, fuss + Vector3.UP * 0.67, _metall)
	var weiss := _material(Color("#f6f6ec"), 0.58)
	var zentrum := fuss + Vector3.UP * 1.33
	for i in 2:
		var tafel := CylinderMesh.new()
		tafel.top_radius = 0.315 - 0.018 * i
		tafel.bottom_radius = tafel.top_radius
		tafel.height = 0.042
		var scheibe := _modell(eltern, tafel, zentrum + Vector3.FORWARD * i * 0.012,
				weiss if i == 0 else _material(Color("#1361ab"), 0.39))
		scheibe.rotation.x = PI * 0.5
	var pfeil := Node3D.new()
	pfeil.position = zentrum + Vector3.FORWARD * 0.04
	pfeil.rotation.z = -0.78
	eltern.add_child(pfeil)
	_quader(pfeil, Vector3.ZERO, Vector3(0.39,0.074,0.014), weiss)
	for s in [-1,1]:
		var spitze := _quader(pfeil, Vector3(0.12, s * 0.066, 0), Vector3(0.21,0.067,0.014), weiss)
		spitze.rotation.z = -s * PI/4.0


func _text(eltern: Node3D, text: String, ort: Vector3, groesse: int, pixel: float) -> void:
	var schild := Label3D.new()
	schild.text = text
	schild.font_size = groesse
	schild.pixel_size = pixel
	schild.outline_size = 0
	schild.modulate = Color("#234c62")
	schild.position = ort
	schild.rotation.y = PI
	eltern.add_child(schild)


func _quader(eltern: Node3D, ort: Vector3, groesse: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = groesse
	return _modell(eltern, box, ort, material)


func _modell(eltern: Node3D, mesh: Mesh, ort: Vector3, material: Material) -> MeshInstance3D:
	var instanz := MeshInstance3D.new()
	instanz.mesh = mesh
	instanz.material_override = material
	instanz.position = ort
	eltern.add_child(instanz)
	return instanz


static func _material(farbe: Color, rauheit: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.roughness = rauheit
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
