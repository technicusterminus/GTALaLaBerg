extends HauptplatzFronten
## Katharinenstraße 21–25: Fassaden nach den dokumentierten Ortsaufnahmen.
## Die ursprüngliche Beschriftung von Nr. 25 zeigt den fotografierten Zustand.
const HAEUSER := [
	[Vector2(-404.96,399.45), Vector2(-407.37,404.22), "#d4ded0", 21],
	[Vector2(-407.37,404.22), Vector2(-409.19,407.81), "#eee0a5", 23],
	[Vector2(-409.19,407.81), Vector2(-412.28,414.55), "#b95d3b", 25],
]

func stelle(eltern: Node3D) -> void:
	var gruppe := Node3D.new()
	gruppe.name = "Katharinenstraße 21 bis 25"
	eltern.add_child(gruppe)
	for daten: Array in HAEUSER:
		var a: Vector2 = daten[0]
		var b: Vector2 = daten[1]
		_front(gruppe, "Katharinenstraße %d" % daten[3], a, b, func(_p): return 9.75)
		var breite := a.distance_to(b)
		var nummer: int = daten[3]
		_wand(breite, 4.55, daten[2])
		_leiste(0.0, 0.17, breite, 0.38, 0.42, "#5f6057")
		if nummer == 25:
			eltern.set_meta(&"ladenfront_25", _haus.global_transform.affine_inverse())
			_laden(breite)
			_zwerchgiebel()
		else:
			_wohnhaus(breite, nummer)
			_fries(breite)
		_dach(breite)
		_leiste(0.0, 4.49, breite, 0.16, 0.43, "#e7dfcd" if nummer != 25 else "#e3b198")
		_rohr(breite * 0.47, 4.5)
		_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], _material_front(farbe))
	_gesamt.clear()

func _wohnhaus(b: float, nummer: int) -> void:
	_leiste(0.0, 2.40, b, 0.11, 0.42, "#eee9dc")
	for x: float in [-b * 0.24, b * 0.20]:
		_fenster(x, 3.43, 1.08, 1.45, "#f0ede3", 3, "#f1eee5")
	var tuer := b * 0.29
	_portal(tuer, 2.15, 1.04, 0.30 if nummer == 21 else 0.04, "#634231", "#ede6d6", true)
	_schrift(str(nummer), Vector3(tuer - 0.74, 2.10, 0.49), 0.004, "#383a35")
	var fenster_x := -b * 0.23
	_fenster(fenster_x, 1.32, 1.14, 1.31, "#eae7d9", 2)
	if nummer == 21:
		for s: float in [-1.0, 1.0]:
			_kasten(Vector3(fenster_x + s * 0.285, 1.32, 0.55), Vector3(0.55, 1.30, 0.06), "#71503d")
			for i in 4:
				_kasten(Vector3(fenster_x + s * 0.285, 0.84 + i * 0.31, 0.59), Vector3(0.49, 0.025, 0.025), "#583e31")
	else:
		_kasten(Vector3(fenster_x - 0.68, 1.32, 0.53), Vector3(0.29, 1.31, 0.05), "#64745a")
		for i in 7:
			_kasten(Vector3(fenster_x - 0.68, 0.78 + i * 0.18, 0.56), Vector3(0.29, 0.018, 0.02), "#485e49")
	if nummer == 21:
		_kasten(Vector3(tuer - 0.72, 0.95, 0.50), Vector3(0.29, 0.38, 0.10), "#d7d8d2")
		_kasten(Vector3(tuer - 0.72, 1.07, 0.56), Vector3(0.21, 0.025, 0.01), "#4b4d4a")

func _fries(b: float) -> void:
	# Flache Dreiecksornamente unmittelbar unter der Traufe.
	var anzahl := floori((b - 0.2) / 0.36)
	for i in anzahl:
		var x := -b * 0.5 + 0.20 + i * 0.36
		_stab(Vector3(x, 4.41, 0.43), Vector3(x + 0.18, 4.25, 0.43), 0.018, "#b5b4a3")
		_stab(Vector3(x + 0.18, 4.25, 0.43), Vector3(x + 0.36, 4.41, 0.43), 0.018, "#b5b4a3")

func _dach(b: float) -> void:
	# Durchlaufende Dachfläche; die Dachziegel erzeugt der vorhandene Stadtshader.
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_modell._viereck(netz, Vector3(-b * 0.5, 4.53, 0.38), Vector3(b * 0.5, 4.53, 0.38), Vector3(b * 0.5, 6.95, -3.55), Vector3(-b * 0.5, 6.95, -3.55))
	netz.generate_normals()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shader/stadt.gdshader")
	material.set_shader_parameter("stil", 4)
	material.set_shader_parameter("farbe", Vector3(0.54, 0.27, 0.18))
	_modell._modell(_haus, netz.commit(), material)
	_kasten(Vector3(0, 4.56, 0.43), Vector3(b, 0.10, 0.13), "#4c4741")

func _zwerchgiebel() -> void:
	var putz := _putz("#b95d3b")
	_polygon(PackedVector2Array([Vector2(-1.45, 4.48), Vector2(1.45, 4.48), Vector2(1.45, 6.25), Vector2(0, 7.40), Vector2(-1.45, 6.25)]), 0.40, putz)
	for x: float in [-0.68, 0.68]:
		_fenster(x, 5.30, 0.88, 1.25, "#eee6d9", 3, "#ddd9d0")
		_kasten(Vector3(x, 5.85, 0.54), Vector3(0.89, 0.18, 0.06), "#46413c")
	for s: float in [-1.0, 1.0]:
		_stab(Vector3(s * 1.45, 6.25, 0.44), Vector3(0, 7.40, 0.44), 0.09, "#49443e")
		_kasten(Vector3(s * 1.45, 5.36, 0.43), Vector3(0.12, 1.80, 0.10), "#eee5d6")
	# Rundes Dachfenster: dezente polygonale Einfassung und dunkle Scheibe.
	var ring := PackedVector2Array()
	var glas := PackedVector2Array()
	for i in 20:
		var winkel := TAU * i / 20.0
		ring.append(Vector2(cos(winkel) * 0.30, 6.44 + sin(winkel) * 0.30))
		glas.append(Vector2(cos(winkel) * 0.20, 6.44 + sin(winkel) * 0.20))
	_polygon(ring, 0.46, _ton("#eee5d6"))
	_polygon(glas, 0.48, _ton("#4b5956"))


# Druckmotive nach der Ortsaufnahme Katharinenstr._25_Landsberg-1.jpg.
# Die kleinen Illustrationen sind eigene Entwürfe. Alle Drucke teilen ein Netz.
const AUFSTELLER := Rect2(2, 2, 320, 770)
const DOPPELPLAKAT := Rect2(335, 3, 686, 528)
const BERGPLAKAT := Rect2(334, 542, 326, 476)
const HOLZ := "#714530"
const BLAU := "#204593"
const ALU := "#a5a59c"
# Lokale Gehweghöhe am Aufsteller, gemessen gegen die Bodenform der Straße.
const GEHWEG := 0.217


var _vitrinenglas := ShaderMaterial.new()


func _material_front(farbe: String) -> Material:
	if farbe == "Wohnfenster":
		return _fenstermaterial()
	if farbe == HOLZ or farbe == "#96643d":
		var holz := ShaderMaterial.new()
		holz.shader = preload("res://shader/ladenholz.gdshader")
		holz.set_shader_parameter("lasur", Color(farbe))
		return holz
	if farbe == ALU:
		return Brueckenmodell._material(ALU, 0.37, 0.54)
	return _ton(farbe)


func _laden(b: float) -> void:
	_vitrinenglas.shader = preload("res://shader/fassadenglas.gdshader")
	_vitrinenglas.set_shader_parameter("gegenblick", preload("res://texturen/gegenblick_katharinenstrasse.jpg"))
	_vitrinenglas.set_shader_parameter("spiegelung", 0.115)
	_vitrinenglas.set_shader_parameter("aufnahme", _haus.to_global(Vector3(-0.23, 1.45, 2.2)))
	for x: float in [-b * 0.29, 0.0, b * 0.29]:
		_fenster(x, 3.62, 0.84, 1.12, "#f3e5d5", 3, HOLZ)
		for s: float in [-1.0, 1.0]:
			var mitte := x + s * 0.63
			_kasten(Vector3(mitte, 3.62, 0.49), Vector3(0.36, 1.14, 0.07), "#96643d")
			for y: float in [3.17, 4.07]:
				_kasten(Vector3(mitte, y, 0.54), Vector3(0.34, 0.053, 0.034), HOLZ)

	var druck := SurfaceTool.new()
	druck.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Breite Putzfläche mit Hausnummer rechts, links nur ein schmaler Rand.
	const MITTE := -0.23
	const BREITE := 5.38
	const TUER := 1.35
	var feld := (BREITE - TUER) * 0.5
	_kasten(Vector3(MITTE, 1.28, 0.38), Vector3(BREITE, 2.08, 0.05), "#312c27")
	for s: float in [-1.0, 1.0]:
		_ladenfenster(druck, MITTE + s * (TUER + feld) * 0.5, feld, s > 0)
	_eingang(MITTE, TUER)
	_vorplatz(MITTE, BREITE)
	_markisendach(MITTE, BREITE)
	_werbetafel(druck)
	var licht := OmniLight3D.new()
	licht.position = Vector3(MITTE, 2.04, 1.23)
	licht.light_color = Color("#ffdfa9")
	licht.light_energy = 0.42
	licht.omni_range = 2.78
	licht.distance_fade_enabled = true
	licht.distance_fade_begin = 25.0
	licht.distance_fade_length = 12.0
	_haus.add_child(licht)

	var papier := StandardMaterial3D.new()
	papier.albedo_texture = preload("res://texturen/lechfinanz.png")
	papier.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	papier.roughness = 0.65
	druck.generate_normals()
	var motive := _modell._modell(_haus, druck.commit(), papier)
	motive.name = "Werbetafel, Plakate und Prospekte"
	motive.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var schrift := _schrift("Lech-Finanz", Vector3(0, 2.70, 0.384), 0.0072, "#fffaf1")
	var schriftart := SystemFont.new()
	schriftart.font_names = PackedStringArray(["Georgia", "Liberation Serif", "serif"])
	schriftart.font_weight = 700
	schriftart.font_italic = true
	schrift.font = schriftart
	_kasten(Vector3(2.97, 1.94, 0.40), Vector3(0.20, 0.15, 0.03), "#23344c")
	_schrift("25", Vector3(2.97, 1.94, 0.422), 0.0024, "#f9ede0")
	_kasten(Vector3(2.67, 1.04, 0.44), Vector3(0.24, 0.33, 0.12), ALU)
	_kasten(Vector3(2.67, 1.13, 0.51), Vector3(0.19, 0.025, 0.015), "#414847")
	_kasten(Vector3(3.06, 1.26, 0.38), Vector3(0.41, 0.29, 0.035), "#e4e2d8")
	_schrift("Lech-Finanz", Vector3(3.06, 1.30, 0.402), 0.00112, "#43342c")
	_kasten(Vector3(3.06, 1.22, 0.403), Vector3(0.26, 0.01, 0.005), ALU)


func _vorplatz(x: float, b: float) -> void:
	# Die schmale Pflasterergänzung schließt die Lücke bis zum Gehweg.
	_kasten(Vector3(x, GEHWEG - 0.052, 1.03), Vector3(b, 0.10, 1.12), "#635c54")
	for reihe in 3:
		for i in 14:
			var p := Vector3(x + (i - 6.5) * b / 14, GEHWEG, 0.66 + reihe * 0.37)
			_kasten(p, Vector3(b / 14 - 0.008, 0.023, 0.363), "#b9b1a1" if (i + reihe * 3) % 5 else "#afa798")
	var strauch := Moebel.modell("Strauch")
	if strauch == null:
		return
	var box := strauch.get_aabb()
	for ort: Vector3 in [Vector3(-3.36, 0.10, 0.98), Vector3(3.09, 0.10, 0.95)]:
		var busch := _modell._modell(_haus, strauch, null)
		var mass := Vector3(1.06, 1.38, 0.91) if ort.x < 0.0 else Vector3(1.12, 0.83, 0.89)
		busch.scale = mass / box.size
		busch.position = ort - Vector3(box.get_center().x, box.position.y, box.get_center().z) * busch.scale


func _eingang(x: float, b: float) -> void:
	_kasten(Vector3(x, 1.14, 0.45), Vector3(b, 2.26, 0.08), HOLZ)
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x + s * 0.30, 1.15, 0.5), Vector3(0.52, 1.98, 0.035), "#445251")
		_glastafel(Vector3(x + s * 0.30, 1.18, 0.52), Vector2(0.52, 1.91))
	_leiste(x, 1.76, b - 0.1, 0.08, 0.53, HOLZ)
	_kasten(Vector3(x - 0.11, 1.04, 0.58), Vector3(0.03, 0.22, 0.04), "#b69b71")
	_kasten(Vector3(x, GEHWEG + 0.016, 0.64), Vector3(b, 0.045, 0.44), ALU)
	_kasten(Vector3(x + 0.28, 1.48, 0.53), Vector3(0.24, 0.33, 0.018), ECRU)
	_schrift("Bürozeiten", Vector3(x + 0.28, 1.56, 0.544), 0.00078, HOLZ)
	for i in 4:
		_kasten(Vector3(x + 0.28, 1.49 - i * 0.032, 0.544), Vector3(0.146, 0.007, 0.004), ALU)


func _ladenfenster(druck: SurfaceTool, x: float, b: float, rechts: bool) -> void:
	var rand := b * 0.5
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x + s * rand, 1.32, 0.61), Vector3(0.085, 1.88, 0.43), HOLZ)
	_kasten(Vector3(x, 0.23, 0.58), Vector3(b, 0.46, 0.40), "#777971")
	for y: float in [0.46, 2.23]:
		_kasten(Vector3(x, y, 0.61), Vector3(b + 0.08, 0.085, 0.46), HOLZ)
	var mitte := Vector3(x + (-0.08 if rechts else 0.21), 1.54, 0.45)
	var format := Vector2(1.47, 1.13) if rechts else Vector2(0.82, 1.16)
	_kasten(mitte, Vector3(format.x + 0.04, format.y + 0.04, 0.045), ALU)
	_druck(druck, DOPPELPLAKAT if rechts else BERGPLAKAT, format, mitte + Vector3.BACK * 0.026)
	if rechts:
		_prospekte(druck, Vector3(x - 0.15, 0.51, 0.72), [4, 0, 2], 0.29)
	else:
		_kasten(Vector3(x, 0.65, 0.54), Vector3(1.76, 0.30, 0.17), HOLZ)
		_prospekte(druck, Vector3(x - 0.03, 0.80, 0.55), [1, 2, 4, 3, 0, 5], 0.265)
		_prospekte(druck, Vector3(x + 0.08, 0.51, 0.735), [3, 0, 5, 1, 2], 0.28)
	_glastafel(Vector3(x, 1.345, 0.802), Vector2(b - 0.082, 1.69))
	# Gummidichtungen und schmale Metallprofile unter den Holzrahmen.
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x + s * (rand - 0.05), 1.345, 0.808), Vector3(0.018, 1.69, 0.018), "#292822")
	_kasten(Vector3(x, 0.48, 0.855), Vector3(b, 0.022, 0.055), ALU)
	_schaufensterlicht(x, b)


func _glastafel(ort: Vector3, masse: Vector2) -> void:
	var scheibe := QuadMesh.new()
	scheibe.size = masse
	var glas := _modell._modell(_haus, scheibe, _vitrinenglas)
	glas.position = ort
	glas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _schaufensterlicht(x: float, b: float) -> void:
	# Indirektes Licht unter dem Sturz, auf die Drucksachen gerichtet.
	var band := _ton("#fff0cf")
	band.emission_enabled = true
	band.emission = Color("#ffe3a8")
	band.emission_energy_multiplier = 1.45
	_modell._quader(_haus, Vector3(x, 2.165, 0.675), Vector3(b - 0.18, 0.022, 0.065), band)
	var spot := SpotLight3D.new()
	spot.position = Vector3(x, 2.12, 0.925)
	spot.rotation.x = -1.26
	spot.light_color = Color("#ffdea7")
	spot.light_energy = 0.93
	spot.spot_angle = 68.0
	spot.spot_angle_attenuation = 1.25
	spot.spot_range = 2.45
	spot.spot_attenuation = 0.68
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 25.0
	spot.distance_fade_length = 12.0
	_haus.add_child(spot)


func _prospekte(druck: SurfaceTool, fuss: Vector3, folge: Array, abstand: float) -> void:
	for i in folge.size():
		var nr: int = folge[i]
		var bild := Rect2(675 + 116 * (nr % 3), 549 if nr < 3 else 784, 106, 159)
		var groesse := Vector2(0.215, 0.32) * (0.94 + (nr % 3) * 0.045)
		var neigung := Basis(Vector3.RIGHT, -0.20 - 0.035 * (i % 3))
		var ort := fuss + Vector3.RIGHT * (i - (folge.size() - 1) * 0.5) * abstand
		ort += neigung.y * groesse.y * 0.5
		_sammle(Transform3D(neigung.scaled_local(Vector3(groesse.x, groesse.y, 0.018)), ort), ECRU)
		_druck(druck, bild, groesse, ort + neigung.z * 0.012, neigung)


func _druck(netz: SurfaceTool, motiv: Rect2, masse: Vector2, ort: Vector3, basis := Basis.IDENTITY) -> void:
	for ecke: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		netz.set_uv((motiv.position + ecke * motiv.size) / 1024.0)
		netz.add_vertex(ort + basis.x * (ecke.x - 0.5) * masse.x + basis.y * (0.5 - ecke.y) * masse.y)


func _werbetafel(druck: SurfaceTool) -> void:
	const MASSE := Vector3(0.56, 1.32, 0.32)
	var mitte := Vector3(-1.075, MASSE.y * 0.5 + GEHWEG + 0.009, 1.64)
	var drehung := Basis(Vector3.UP, 0.24)
	_sammle(Transform3D(drehung.scaled_local(MASSE), mitte), BLAU)
	for seite: float in [-1.0, 1.0]:
		var front := drehung.rotated(Vector3.UP, PI if seite < 0 else 0.0)
		_druck(druck, AUFSTELLER, Vector2(0.55, 1.30), mitte + front.z * 0.163, front)
		var flanke := drehung.rotated(Vector3.UP, seite * PI * 0.5)
		_druck(druck, AUFSTELLER, Vector2(0.31, 1.30), mitte + flanke.z * 0.283, flanke)
		var kante := mitte + Vector3.UP * seite * MASSE.y * 0.5
		_sammle(Transform3D(drehung.scaled_local(Vector3(0.57, 0.018, 0.33)), kante), ALU)
	var koerper := StaticBody3D.new()
	koerper.name = "Werbeaufsteller"
	var form := BoxShape3D.new()
	form.size = MASSE
	var kollision := CollisionShape3D.new()
	kollision.shape = form
	koerper.add_child(kollision)
	koerper.transform = Transform3D(drehung, mitte)
	_haus.add_child(koerper)


func _markisendach(x: float, b: float) -> void:
	var links := Vector3(x - 0.5 * b, 2.44, 0.45)
	var rechts := Vector3(x + 0.5 * b, 2.44, 0.45)
	var auszug := Vector3(0, -0.39, 1.06)
	_viereck(links, rechts, rechts + auszug, links + auszug, "#f2ce78")
	_kasten(Vector3(x, 2.45, 0.44), Vector3(b + 0.18, 0.107, 0.15), "#773d36")
	_kasten(Vector3(x, 2.05, 1.51), Vector3(b, 0.043, 0.055), "#773d36")
	for seite: float in [-1.0, 1.0]:
		var arm := Vector3(x + seite * b * 0.49, 1.87, 0.42)
		_stab(arm, arm + Vector3(0, 0.18, 1.09), 0.035, ALU)
