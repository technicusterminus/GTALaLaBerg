class_name HauptplatzFronten
extends RefCounted
## Die Achsen und Außenkanten stammen aus LoD2, die Gestaltung aus den Ortsfotos.

const PUTZ := preload("res://shader/hauptplatz_putz.gdshader")
const RATHAUS_A := Vector2(-40.383, -21.144)
const RATHAUS_B := Vector2(-40.586, -33.355)
const HAUS151_A := Vector2(-40.614, -15.216)
const HAUS151_B := Vector2(-40.380, -21.150)
const STEIN := "#c6baa4"
const ECRU := "#eee4cc"
const GOLD := "#c29354"
const SCHATTEN := "#252a28"
const FARBBRONZE := "#47756b"

var _modell := Brueckenmodell.new()
var _teile := {}
var _gesamt := {}
var _materialien := {}
var _fronten := []
var _haus: Node3D
var _oval := SphereMesh.new()


static func freigestellte_front(pos: PackedVector3Array, idx: PackedInt32Array, art: String) -> PackedInt32Array:
	if art not in ["Wall", "WandModern", "Laden", "Sockel", "Gesims", "Giebel", "Lichtband"]:
		return idx
	var sauber := PackedInt32Array()
	var geaendert := false
	sauber.resize(idx.size())
	var anzahl := 0
	for i in range(0, idx.size(), 3):
		var p := pos[idx[i]]
		if p.x > -41.18 and p.x < -39.72 and p.z > -33.48 and p.z < -15.09:
			var q := pos[idx[i + 1]]
			var r := pos[idx[i + 2]]
			if _auf_front(p, q, r, RATHAUS_A, RATHAUS_B) or _auf_front(p, q, r, HAUS151_A, HAUS151_B):
				geaendert = true
				continue
		for j in 3:
			sauber[anzahl] = idx[i + j]
			anzahl += 1
	if not geaendert:
		return idx
	sauber.resize(anzahl)
	return sauber


static func _auf_front(p: Vector3, q: Vector3, r: Vector3, a: Vector2, b: Vector2) -> bool:
	var achse := (b - a).normalized()
	var vorne := Vector2(-achse.y, achse.x)
	var laenge := a.distance_to(b)
	for punkt: Vector3 in [p, q, r]:
		var delta := Vector2(punkt.x, punkt.z) - a
		if absf(delta.dot(vorne)) > 0.32 or delta.dot(achse) < -0.06 or delta.dot(achse) > laenge + 0.06:
			return false
	return true


func baue(eltern: Node3D, bodenhoehe: Callable) -> int:
	_oval.radius = 0.5
	_oval.height = 1.0
	_oval.radial_segments = 9
	_oval.rings = 5
	_rathaus(eltern, bodenhoehe)
	_haus151(eltern, bodenhoehe)
	_torturm(eltern, bodenhoehe)
	for v: Array in HauptplatzDaten.FRONTEN:
		var a := Vector2(v[1], v[2])
		var b := Vector2(v[3], v[4])
		_front(eltern, v[0], a, b, bodenhoehe)
		var breit := a.distance_to(b)
		var hoch := float(v[5]) - _haus.position.y
		var anschrift: String = v[11]
		_buergerhaus(breit, maxf(5.5, hoch), v[6], v[7], v[8], v[9], v[10], anschrift)
		_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(eltern, _gesamt[farbe], _ton(farbe))
	_gesamt.clear()
	return _fronten.size()


func _front(eltern: Node3D, titel: String, a: Vector2, b: Vector2, bodenhoehe: Callable) -> void:
	var richtung := (b - a).normalized()
	var vorne := Vector2(-richtung.y, richtung.x)
	var mitte := (a + b) * 0.5
	var h: float = bodenhoehe.call(mitte + vorne * 0.92)
	if is_nan(h):
		h = float(bodenhoehe.call(mitte + vorne * 2.05))
	_haus = Node3D.new()
	_haus.name = titel.validate_node_name()
	_haus.position = Vector3(mitte.x, h if not is_nan(h) else 8.2, mitte.y)
	_haus.rotation.y = -richtung.angle()
	eltern.add_child(_haus)
	_fronten.append(_haus)


func _buergerhaus(b: float, h: float, putz: String, rahmen: String, reihen: int, achsen: int,
		art: String, titel: String) -> void:
	_wand(b, h, putz)
	var erd := minf(3.20, h * 0.37)
	var absatz := (h - erd - 0.25) / maxi(1, reihen)
	var abstand := (b - 0.36) / achsen
	var fenster_b := clampf(abstand * 0.62, 0.72, 1.43)
	var fenster_h := minf(1.86, absatz * 0.68)
	for k in reihen:
		var y := erd + absatz * (float(k) + 0.53)
		for i in achsen:
			var x := (float(i) - (achsen - 1) * 0.5) * abstand
			_fenster(x, y, fenster_b, fenster_h, rahmen, 2 if art not in ["Bank", "Apotheke"] else 3)
			if art in ["Eis", "Hotel", "Buch"] and (k == 0 or art == "Hotel" and k == 1):
				_verdachung(x, y + fenster_h * 0.5 + 0.15, fenster_b + 0.14, rahmen, k == 1)
			if art in ["Wohnung", "Cafe"] and k == 0 and i % 2 == 0:
				_blumenkasten(Vector3(x, y - fenster_h * 0.5 - 0.09, 0.54),
						minf(fenster_b, 1.19), "#7b5643", int(absf(x) * 97.0))
	if art in ["Eis", "Hotel", "Bank", "Konditorei", "Buch"]:
		_leiste(0, erd + 0.10, b, 0.11, 0.43, rahmen)
	_leiste(0, h - 0.035, b + 0.08, 0.12, 0.46, rahmen)
	_schaufenster(b, erd, art, titel, rahmen)
	_rohr(b * (0.45 if art in ["Wohnung", "Cafe"] else -0.47), h)


func _schaufenster(b: float, hoehe: float, art: String, titel: String, rahmen: String) -> void:
	var holz: String = {
		"Baeckerei": "#654338", "Cafe": "#3f6a56", "Konditorei": "#774343",
		"Textil": "#283a46", "Apotheke": "#5d6952", "Eis": "#3b5550", "Buch": "#725840",
		"Bank": "#514d43", "Optik": "#354d58", "Hotel": "#674637", "Metzgerei": "#663e43",
	}.get(art, "#55736b")
	if art == "Wohnung" or art == "Tor":
		_portal(0.0 if art == "Tor" else b * 0.23, hoehe - 0.20,
				minf(b * 0.69, 2.1) if art == "Tor" else 1.34, 0.52, holz, rahmen, false)
		if art == "Wohnung":
			_fenster(-b * 0.23, 1.61, 1.16, 1.35, rahmen, 2)
			_laterne(Vector3(b * 0.23 - 0.98, 2.24, 0.50), false)
		return
	var felder := 2 if b < 5.5 else (3 if b < 9.5 else 4)
	var feld := (b - 0.46) / felder
	var h := hoehe - 0.73
	var bogen: bool = art in ["Eis", "Hotel", "Baeckerei", "Bank", "Konditorei"]
	var tueren := felder - 1 if art in ["Buch", "Apotheke"] else floori(felder * 0.5)
	for i in felder:
		var x := (float(i) - (felder - 1) * 0.5) * feld
		var w := feld - 0.19
		var tuer := i == tueren
		if bogen:
			_portal(x, h + 0.16, w, minf(0.40, w * 0.24), holz, rahmen, true)
		else:
			_kasten(Vector3(x, h * 0.5 + 0.17, 0.395), Vector3(w, h + 0.07, 0.16), holz)
			_scheibe(Vector3(x, h * 0.5 + 0.17, 0.49), Vector3(w - 0.15, h - 0.15, 0.032), i)
		_kasten(Vector3(x, h * 0.76, 0.53), Vector3(w - 0.08, 0.045, 0.068), holz)
		if tuer:
			var tw := minf(w - 0.16, 1.17)
			for seite: float in [-1.0, 1.0]:
				_kasten(Vector3(x + seite * tw * 0.5, h * 0.44, 0.52),
						Vector3(0.052, h * 0.89, 0.068), holz)
			_kasten(Vector3(x + tw * 0.30, 1.02, 0.61), Vector3(0.032, 0.28, 0.045), GOLD)
			_kasten(Vector3(x, 0.36, 0.535), Vector3(tw, 0.43, 0.07), holz)
		else:
			_auslage(x, w, h, art, i)
			_leiste(x, 0.34, w + 0.04, 0.12, 0.54, STEIN)
	var text_b := minf(b - 0.39, maxf(2.0, titel.length() * 0.20 + 0.44))
	var schild_y := hoehe - 0.24
	var schriftfarbe := ECRU if art != "Bank" else "#e8c187"
	_leiste(0, schild_y, text_b, 0.41, 0.49, holz)
	_schrift(titel, Vector3(0, schild_y, 0.57), minf(0.0069, (text_b - 0.20) / maxf(1, titel.length()) / 40.0), schriftfarbe)
	if art in ["Cafe", "Eis", "Baeckerei", "Optik", "Metzgerei", "Textil"]:
		var stoff: String = {"Cafe":"#51735c", "Eis":"#ba6950", "Baeckerei":"#b19060",
				"Optik":"#5e7081", "Metzgerei":"#a88371", "Textil":"#776b74"}.get(art, holz)
		var aw := minf(b - 0.7, 4.4 if art != "Cafe" else 5.7)
		_markise(0, hoehe - 0.54, aw, stoff, art in ["Cafe", "Baeckerei", "Eis"])
	if art in ["Cafe", "Eis", "Buch", "Konditorei", "Baeckerei"]:
		_tafel(Vector3(b * 0.38, 0.0, 0.78), art)
	if art in ["Apotheke", "Buch", "Hotel", "Konditorei"]:
		_nasenschild(-b * 0.36, hoehe + 0.32, art, holz)
	_abendlicht(Vector3(0, 2.30, 0.82), minf(b, 4.3), 0.82)


func _rathaus(eltern: Node3D, bodenhoehe: Callable) -> void:
	_front(eltern, "Historisches Rathaus 152", RATHAUS_A, RATHAUS_B, bodenhoehe)
	var ornament := "#ba816c"
	var rahmen := "#e9d4ae"
	var flaeche := PackedVector2Array([Vector2(-6.11, -0.53), Vector2(6.11, -0.53),
		Vector2(6.11, 16.39), Vector2(5.08, 16.49), Vector2(5.08, 19.50),
		Vector2(4.60, 19.49), Vector2(3.96, 19.66), Vector2(3.34, 20.14),
		Vector2(2.97, 20.76), Vector2(2.79, 21.50), Vector2(3.35, 21.76),
		Vector2(3.20, 22.08), Vector2(2.68, 21.92), Vector2(2.18, 22.24),
		Vector2(1.92, 23.07), Vector2(2.14, 23.38), Vector2(1.85, 24.05),
		Vector2(1.35, 24.56), Vector2(0.53, 24.76), Vector2(0.0, 24.87),
		Vector2(-0.53, 24.76), Vector2(-1.35, 24.56), Vector2(-1.85, 24.05),
		Vector2(-2.14, 23.38), Vector2(-1.92, 23.07), Vector2(-2.18, 22.24),
		Vector2(-2.68, 21.92), Vector2(-3.2, 22.08), Vector2(-3.35, 21.76),
		Vector2(-2.79, 21.50), Vector2(-2.97, 20.76), Vector2(-3.34, 20.14),
		Vector2(-3.96, 19.66), Vector2(-4.60, 19.49), Vector2(-5.08, 19.50),
		Vector2(-5.08, 16.49), Vector2(-6.11, 16.39)])
	_polygon(flaeche, 0.25, _putz("#dfcdb3"))
	for i in range(3, flaeche.size() - 1):
		_stab(Vector3(flaeche[i].x, flaeche[i].y, 0.41),
				Vector3(flaeche[i + 1].x, flaeche[i + 1].y, 0.41), 0.15, ornament)
	for y: float in [8.38, 12.01, 16.02, 16.42]:
		_leiste(0, y, 12.43, 0.10 if y < 15.0 else 0.17, 0.52, ornament)
		_leiste(0, y + 0.11, 12.51, 0.055, 0.59, rahmen)
	for i in 6:
		var x := (i - 2.5) * 2.35
		_pilaster(x, 3.98, 15.79, 0.23, rahmen, ornament)
		for y: float in [5.0, 8.64, 12.25, 15.52]:
			_rocaillen(x, y, 0.23, ornament, rahmen)
		for y: float in [5.72, 6.23, 9.31, 9.87, 10.36, 13.08, 13.72, 14.26]:
			_rocaillen(x, y, 0.17, "#c1a590", "#ede0c6")
	for i in 5:
		var x := (i - 2) * 2.20
		for y: float in [5.65, 9.58, 13.68]:
			var h := 1.88 if y < 8.0 else (2.30 if y < 12.0 else 2.91)
			_fenster(x, y, 1.34, h, "#b39364", 3, "#564735")
			_verdachung(x, y + h * 0.5 + 0.17, 1.50, ornament, y > 12.0)
			_rocaillen(x, y - h * 0.5 - 0.37, 0.44, ornament, rahmen)
		_medaille(Vector3(x, 11.50, 0.54), 0.43, ornament, "#849082", rahmen)
		_medaille(Vector3(x, 7.62, 0.54), 0.34, ornament, "#897d68", rahmen)
	for i in 3:
		var x := (i - 1) * 3.94
		_portal(x, 3.40 if i == 1 else 2.91, 2.26 if i == 1 else 1.88,
				0.77 if i == 1 else 0.56, "#254953", ornament, true)
		_leiste(x, 0.03, 2.26 if i == 1 else 1.96, 0.12, 0.55, STEIN)
		_rocaillen(x, 3.78 if i == 1 else 3.18, 0.31, ornament, rahmen)
	for x: float in [-5.16, -2.92, 2.92, 5.16]:
		_pilaster(x, 16.50, 19.55 if absf(x) > 4.0 else 21.75, 0.23, rahmen, ornament)
	for x: float in [-5.03, 5.03]:
		_finial(Vector3(x, 19.41, 0.53), 0.87)
	for x: float in [-3.67, 3.67]:
		_medaille(Vector3(x, 17.79, 0.49), 0.28, ornament, "#494b44", rahmen)
		for y: float in [18.26, 18.79, 19.28]:
			_rocaillen(x, y, 0.31, ornament, rahmen)
		for y: float in [17.07, 17.45, 18.06, 18.57, 19.03]:
			_rocaillen(x * 1.24, y, 0.23, "#bca693", "#e7d9bf")
	for x: float in [-1.27, 1.27]:
		for y: float in [17.11, 17.71, 18.32, 20.49, 21.07]:
			_rocaillen(x, y, 0.39, "#b49b80", "#e5d5b6")
	_leiste(0, 21.77, 6.21, 0.14, 0.50, ornament)
	_leiste(0, 23.41, 4.50, 0.13, 0.50, rahmen)
	_wappen(0.0, 19.60, rahmen, ornament)
	_medaille(Vector3(0, 22.58, 0.60), 0.53, ornament, "#a6886e", rahmen)
	_kasten(Vector3(0, 25.20, 0.45), Vector3(0.065, 1.44, 0.065), "#796c58")
	_kasten(Vector3(0, 25.62, 0.45), Vector3(0.51, 0.06, 0.07), "#e2c38b")
	_laterne(Vector3(-2.27, 2.18, 0.68), true)
	_schrift("TOURIST-INFORMATION", Vector3(3.94, 0.76, 0.61), 0.0048, "#dcc69e")
	_abschliessen()


func _haus151(eltern: Node3D, bodenhoehe: Callable) -> void:
	_front(eltern, "Hauptplatz 151", HAUS151_A, HAUS151_B, bodenhoehe)
	var weiss := "#efe7d8"
	_wand(5.92, 12.01, "#c9c9c2")
	var saum := PackedVector2Array([Vector2(-2.97, 11.93), Vector2(-2.97, 13.21),
		Vector2(-2.54, 14.26), Vector2(-2.25, 14.26), Vector2(-1.97, 15.52),
		Vector2(-1.44, 15.48), Vector2(-1.32, 17.02), Vector2(-1.72, 17.52), Vector2(0, 18.56),
		Vector2(1.72, 17.52), Vector2(1.32, 17.02), Vector2(1.44, 15.48),
		Vector2(1.97, 15.52), Vector2(2.25, 14.26), Vector2(2.54, 14.26),
		Vector2(2.97, 13.21), Vector2(2.97, 11.93)])
	_polygon(saum, 0.354, _putz("#cdcdc5"))
	for i in range(1, saum.size() - 2):
		_stab(Vector3(saum[i].x, saum[i].y, 0.411), Vector3(saum[i + 1].x, saum[i + 1].y, 0.411), 0.11, weiss)
	for x: float in [-1.83, 0.0, 1.83]:
		for y: float in [3.91, 6.89, 9.91, 12.69]:
			_fenster(x, y, 0.92, 1.46 if y < 12.0 else 1.04, weiss, 3)
	for y: float in [5.42, 11.97, 12.13]:
		_leiste(0, y, 5.96, 0.11, 0.46, weiss)
	_fenster(0, 14.76, 1.10, 1.32, weiss, 3)
	_medaille(Vector3(0, 16.62, 0.50), 0.24, weiss, "#565447", weiss)
	_verdachung(0, 17.42, 3.18, weiss, true)
	_portal(0, 2.79, 4.31, 0.54, "#795456", "#d7d1c6", true)
	for x: float in [-1.39, -0.45, 0.48, 1.39]:
		_kasten(Vector3(x, 1.28, 0.55), Vector3(0.052, 2.52, 0.06), "#8b786e")
	_auslage(-1.25, 1.42, 2.45, "Metzgerei", 0)
	_auslage(1.25, 1.42, 2.45, "Metzgerei", 1)
	_schrift("boneberger", Vector3(0, 3.11, 0.58), 0.0070, "#6b2929")
	_abschliessen()


func _torturm(eltern: Node3D, bodenhoehe: Callable) -> void:
	_front(eltern, "Schmalzturm Torlaibung", Vector2(46.822, -21.907), Vector2(45.482, -17.756), bodenhoehe)
	var mauer := "#a48369"
	var sandstein := "#c3aa8a"
	_portal(0.0, 4.83, 3.18, 1.55, "#363938", mauer, false)
	_polygon(_bogenform(0, 2.67, 4.55, 1.29, -0.14), 0.583, _ton("#272d2a"))
	for i in 15:
		var a := PI * (float(i) + 0.5) / 15.0
		var punkt := Vector3(cos(a) * 1.56, 3.26 + sin(a) * 1.52, 0.599)
		var keil := _modell._quader(_haus, punkt, Vector3(0.21, 0.31, 0.19),
				_ton(sandstein if i % 3 == 0 else "#ac8e73"))
		keil.rotation.z = a - PI * 0.5
	for seite: float in [-1.0, 1.0]:
		for i in 5:
			_kasten(Vector3(seite * 1.51, 0.32 + i * 0.65, 0.587),
					Vector3(0.18, 0.62, 0.16), sandstein if i % 3 == 0 else "#ad9176")
	_laterne(Vector3(-1.80, 2.74, 0.63), true)
	_abschliessen()


func _wand(b: float, h: float, putz: String) -> void:
	_modell._quader(_haus, Vector3(0, (h - 0.61) * 0.5, 0.192),
			Vector3(b - 0.012, h + 0.61, 0.31), _putz(putz))
	_leiste(0, 0.09, b, 0.45, 0.37, "#a49883")


func _fenster(x: float, y: float, w: float, h: float, fasche: String, zeilen: int,
		holz := "#dad3c3") -> void:
	_kasten(Vector3(x, y, 0.387), Vector3(w + 0.19, h + 0.23, 0.11), fasche)
	_kasten(Vector3(x, y, 0.450), Vector3(w, h, 0.044), "#463e35")
	_scheibe(Vector3(x, y, 0.476), Vector3(w - 0.096, h - 0.095, 0.027), roundi(x * 31 + y * 19))
	_kasten(Vector3(x, y, 0.501), Vector3(0.056, h - 0.028, 0.056), holz)
	for i in range(1, zeilen):
		var fy := y + (float(i) / zeilen - 0.5) * h
		_kasten(Vector3(x, fy, 0.499), Vector3(w - 0.07, 0.038, 0.047), holz)
	_leiste(x, y - h * 0.5 - 0.075, w + 0.28, 0.083, 0.485, fasche)


func _scheibe(p: Vector3, groesse: Vector3, variation: int) -> void:
	var ton: String = ["#4c5b5f", "#68777a", "#51676b", "#657067", "#49585b"][posmod(variation, 5)]
	_kasten(p, groesse, ton)
	# Weich getönte obere Scheibe und ein heller Store in einzelnen Fenstern.
	_kasten(p + Vector3(0, groesse.y * 0.28, 0.017),
			Vector3(groesse.x - 0.019, groesse.y * 0.37, 0.009), "#6c7776")
	if posmod(variation, 6) == 1:
		_kasten(p + Vector3(-groesse.x * 0.31, 0, 0.020),
				Vector3(groesse.x * 0.31, groesse.y - 0.035, 0.008), "#aaa192")


func _portal(x: float, h: float, w: float, bogen: float, holz: String, rand: String, glas: bool) -> void:
	var form := _bogenform(x, w, h, bogen, -0.10)
	_polygon(form, 0.41, _ton(rand))
	var innen := _bogenform(x, w - 0.17, h - 0.13, bogen - 0.07, -0.072)
	_polygon(innen, 0.468, _ton(holz))
	var y := (h - bogen) * 0.52
	if glas:
		_polygon(_bogenform(x, w - 0.31, h - 0.22, bogen - 0.12, 0.43), 0.499, _ton("#445251"))
		_kasten(Vector3(x, h - bogen - 0.13, 0.523), Vector3(w - 0.18, 0.059, 0.051), holz)
	_kasten(Vector3(x, y, 0.524), Vector3(0.055, h - bogen, 0.069), holz)
	for s: float in [-1.0, 1.0]:
		_leiste(x + w * s * 0.21, 0.36, w * 0.34, 0.30, 0.49, holz)
		_kasten(Vector3(x + s * 0.11, 1.03, 0.568), Vector3(0.031, 0.12, 0.036), GOLD)


func _bogenform(x: float, w: float, h: float, bogen: float, unten: float) -> PackedVector2Array:
	var form := PackedVector2Array([Vector2(x - w * 0.5, unten), Vector2(x + w * 0.5, unten)])
	for i in 17:
		var theta := PI * i / 16.0
		form.append(Vector2(x + cos(theta) * w * 0.5, h - bogen + sin(theta) * bogen))
	return form


func _auslage(x: float, w: float, h: float, art: String, i: int) -> void:
	var farben: Array = {
		"Apotheke": ["#dedcc8", "#839d87", "#bb966b"], "Baeckerei": ["#c19b69", "#9d6c4d", "#dfad64"],
		"Eis": ["#cf9a86", "#d1ba83", "#9bab85"], "Buch": ["#934e40", "#9b9677", "#5a7580"],
		"Textil": ["#7f9c96", "#ab8779", "#a6a187"], "Metzgerei": ["#b48575", "#d4ae90", "#95565b"],
		"Optik": ["#b7b1a0", "#697674", "#ded4bb"], "Konditorei": ["#c29774", "#a8786a", "#d9c7a1"],
	}.get(art, ["#93826d", "#aeb2a4", "#c9b69a"])
	var inhalt := mini(6, maxi(3, floori(w * 2.55)))
	var ebene := 0.82
	if art in ["Bank", "Hotel"]:
		_kasten(Vector3(x - w * 0.19, 1.34, 0.528), Vector3(w * 0.28, 0.63, 0.016), "#b8af95")
		return
	if art in ["Buch", "Apotheke", "Optik"]:
		ebene = 1.15
	for v in inhalt:
		var u := (float(v) / (inhalt - 1) - 0.5) * (w - 0.38)
		var y := 0.19 + (v + i) % 3 * 0.11
		var farbe: String = farben[(v + i) % farben.size()]
		var breit := minf(0.25, w / inhalt * 0.82)
		match art:
			"Baeckerei", "Konditorei":
				var pos := Vector3(x + u, ebene + 0.070, 0.538)
				_rund(pos, Vector3(breit * 1.11, 0.14 if v % 2 == 0 else 0.21, 0.079), farbe)
				_stab(pos + Vector3(-breit * 0.24, 0.032, 0.051),
						pos + Vector3(breit * 0.16, 0.067, 0.05), 0.014, "#764e37")
			"Eis":
				_kasten(Vector3(x + u, ebene + 0.055, 0.538), Vector3(breit, 0.11, 0.071), "#a19b8c")
				_rund(Vector3(x + u, ebene + 0.109, 0.549), Vector3(breit * 0.83, 0.093, 0.055), farbe)
			"Textil":
				if v % 2 == 0:
					_hemd(x + u, ebene + 0.18, minf(0.42, w / inhalt * 1.58), farbe)
			"Optik":
				_brille(x + u, ebene + 0.065, breit, farbe)
			_:
				var breite := breit * (0.73 + 0.10 * float((i + v) % 3))
				_kasten(Vector3(x + u, ebene + y * 0.48, 0.532),
						Vector3(breite, minf(y, h * 0.33), 0.041), farbe)
				if art == "Apotheke":
					_kasten(Vector3(x + u, ebene + y * 0.52, 0.571), Vector3(breite * 0.64, 0.055, 0.012), ECRU)
				if art == "Buch":
					_kasten(Vector3(x + u, ebene + 0.69 + y * 0.40, 0.540),
							Vector3(breite * 0.73, y * 0.79, 0.040), farben[(v + 1) % farben.size()])
	_leiste(x, ebene - 0.035, w - 0.29, 0.048, 0.49, "#8f7558")
	if art in ["Buch", "Apotheke"]:
		_leiste(x, ebene + 0.62, w - 0.31, 0.047, 0.49, "#9e8e73")


func _rund(pos: Vector3, groesse: Vector3, farbe: String) -> void:
	var instanz := _modell._modell(_haus, _oval, _ton(farbe))
	instanz.position = pos
	instanz.scale = groesse


func _hemd(x: float, y: float, w: float, farbe: String) -> void:
	var punkte := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.27, 0), Vector2(0.27, 0), Vector2(0.25, 0.47),
			Vector2(0.42, 0.35), Vector2(0.52, 0.57), Vector2(0.25, 0.80), Vector2(0.14, 0.79),
			Vector2(0.09, 0.69), Vector2(-0.09, 0.69), Vector2(-0.14, 0.79), Vector2(-0.25, 0.80),
			Vector2(-0.52, 0.57), Vector2(-0.42, 0.35), Vector2(-0.25, 0.47)]:
		punkte.append(Vector2(x + p.x * w, y + p.y * w * 1.70))
	_polygon(punkte, 0.551, _ton(farbe))
	_stab(Vector3(x, y + w * 1.32, 0.550), Vector3(x, y + w * 1.54, 0.55), 0.013, "#9b8d72")


func _brille(x: float, y: float, w: float, farbe: String) -> void:
	for seite: float in [-1.0, 1.0]:
		var mitte := Vector3(x + seite * w * 0.24, y, 0.55)
		var vorher := mitte + Vector3(w * 0.21, 0, 0)
		for i in range(1, 9):
			var q := Vector2.from_angle(TAU * i / 8.0)
			var naechst := mitte + Vector3(q.x * w * 0.21, q.y * w * 0.15, 0.0)
			_stab(vorher, naechst, 0.011, farbe)
			vorher = naechst
	_stab(Vector3(x - w * 0.065, y + 0.008, 0.55), Vector3(x + w * 0.065, y + 0.008, 0.55), 0.010, farbe)


func _verdachung(x: float, y: float, w: float, farbe: String, spitz: bool) -> void:
	_leiste(x, y - 0.041, w, 0.095, 0.53, farbe)
	var punkte := PackedVector2Array([Vector2(x - w * 0.5, y)])
	if spitz:
		punkte.append(Vector2(x, y + w * 0.23))
	else:
		for i in range(1, 9):
			var u := i / 9.0
			punkte.append(Vector2(x + (u - 0.5) * w, y + sin(u * PI) * w * 0.142))
	punkte.append(Vector2(x + w * 0.5, y))
	for i in range(punkte.size() - 1):
		_stab(Vector3(punkte[i].x, punkte[i].y, 0.55),
				Vector3(punkte[i + 1].x, punkte[i + 1].y, 0.55), 0.074, farbe)


func _pilaster(x: float, unten: float, oben: float, w: float, ton: String, linie: String) -> void:
	_kasten(Vector3(x, (unten + oben) * 0.5, 0.463), Vector3(w, oben - unten, 0.23), ton)
	_leiste(x, unten + 0.12, w + 0.18, 0.22, 0.56, linie)
	_leiste(x, oben - 0.10, w + 0.24, 0.22, 0.57, linie)
	for teile: float in [-0.34, 0.34]:
		_kasten(Vector3(x + teile * w, (unten + oben) * 0.5, 0.592),
				Vector3(0.026, oben - unten - 0.32, 0.027), "#b4a590")


func _rocaillen(x: float, y: float, r: float, linie: String, licht: String) -> void:
	for s: float in [-1.0, 1.0]:
		var vorher := Vector3(x, y - r * 0.43, 0.57)
		for i in range(1, 12):
			var t := float(i) / 11.0
			var a := TAU * t * 1.19
			var rad := r * (0.76 - t * 0.60)
			var naechst := Vector3(x + s * (r * 0.47 + rad * sin(a)),
					y + rad * cos(a) * 0.78 + r * (t - 0.27), 0.57 + t * 0.029)
			_stab(vorher, naechst, 0.027 + (1.0 - t) * r * 0.114, linie)
			vorher = naechst
		_stab(Vector3(x, y - r * 0.70, 0.585), Vector3(x + s * r * 0.63, y - r * 0.94, 0.583), r * 0.083, licht)
	_kasten(Vector3(x, y - r * 0.23, 0.585), Vector3(r * 0.22, r * 0.24, 0.082), licht)


func _medaille(pos: Vector3, r: float, rand: String, innen: String, ornament: String) -> void:
	for i in 2:
		var ring := PackedVector2Array()
		for j in 20:
			var p := Vector2.from_angle(TAU * j / 20.0)
			ring.append(Vector2(pos.x, pos.y) + Vector2(p.x, p.y * 1.22) * r * (1.0 - 0.27 * i))
		_polygon(ring, pos.z + i * 0.039, _ton(rand if i == 0 else innen))
	_rocaillen(pos.x, pos.y - 0.80 * r, r * 0.77, rand, ornament)


func _wappen(x: float, y: float, licht: String, rand: String) -> void:
	_medaille(Vector3(x, y, 0.49), 0.79, rand, "#8a7453", licht)
	var schild := PackedVector2Array([Vector2(x - 0.43, y + 0.47), Vector2(x + 0.43, y + 0.47),
		Vector2(x + 0.32, y - 0.29), Vector2(x, y - 0.57), Vector2(x - 0.32, y - 0.29)])
	_polygon(schild, 0.572, _ton("#ae936c"))
	for s: float in [-1.0, 1.0]:
		for i in 6:
			_stab(Vector3(x + s * 0.13, y - i * 0.086, 0.612),
				Vector3(x + s * (0.76 - i * 0.10), y + 0.44 - i * 0.16, 0.609), 0.082, licht)
		_rocaillen(x + s * 0.82, y - 0.19, 0.48, rand, licht)
	for i in 5:
		var p := Vector3(x + (i - 2) * 0.14, y + 0.98 - absf(i - 2) * 0.055, 0.58)
		_kasten(p, Vector3(0.075, 0.18, 0.09), GOLD)
	_leiste(x, y + 0.88, 0.78, 0.11, 0.57, GOLD)


func _finial(pos: Vector3, h: float) -> void:
	var vase := CylinderMesh.new()
	vase.top_radius = h * 0.15
	vase.bottom_radius = h * 0.21
	vase.height = h * 0.22
	vase.radial_segments = 11
	_modell._modell(_haus, vase, _ton(FARBBRONZE)).position = pos + Vector3.UP * h * 0.36
	_kasten(pos + Vector3.UP * h * 0.19, Vector3(h * 0.31, h * 0.17, h * 0.31), "#a28658")
	_stab(pos + Vector3.UP * h * 0.37, pos + Vector3.UP * h, h * 0.093, FARBBRONZE)
	_kasten(pos + Vector3.UP * h * 0.78, Vector3(h * 0.19, h * 0.083, h * 0.13), GOLD)


func _markise(x: float, y: float, w: float, farbe: String, streifen: bool) -> void:
	var tiefe := 1.23 if streifen else 0.73
	var teilen := maxi(2, roundi(w / 0.34))
	var segment := w / teilen
	var neigung := -0.30 * tiefe
	for i in teilen:
		var k := x - w * 0.5 + segment * (i + 0.5)
		var stoff := ECRU if streifen and i % 2 == 1 else farbe
		var a := Vector3(k - segment * 0.5, y, 0.40)
		var b := Vector3(k + segment * 0.5, y, 0.40)
		_viereck(a, b, b + Vector3(0, neigung, tiefe), a + Vector3(0, neigung, tiefe), stoff)
		_kasten(Vector3(k, y + neigung - 0.092, 0.41 + tiefe), Vector3(segment + 0.002, 0.18, 0.042), stoff)
	for s: float in [-1.0, 1.0]:
		var m := x + s * w * 0.46
		_stab(Vector3(m, y - 0.49, 0.42), Vector3(m, y + neigung, 0.41 + tiefe), 0.053, "#55534a")


func _tafelfuss(pos: Vector3, winkel: float) -> void:
	var a := pos + Vector3(0, 0.23, winkel)
	var b := pos + Vector3(0, 0.68, 0.12)
	for x: float in [-0.25, 0.25]:
		_stab(a + Vector3(x, -0.23, 0), b + Vector3(x, 0.19, 0), 0.047, "#a08666")


func _tafel(pos: Vector3, art: String) -> void:
	_tafelfuss(pos, 0.27)
	_tafelfuss(pos, -0.17)
	var f := _modell._quader(_haus, pos + Vector3(0, 0.52, 0.192),
			Vector3(0.57, 0.63, 0.054), _ton("#33362e"))
	f.rotation.x = -0.15
	var text := "Heute" if art != "Cafe" else "Kaffee"
	_schrift(text, pos + Vector3(0, 0.62, 0.234), 0.0024, "#ded0b5")
	for i in 3:
		_kasten(pos + Vector3(0, 0.50 - i * 0.052, 0.238 + i * 0.006),
				Vector3(0.29 - i * 0.035, 0.014, 0.012), "#acac90")


func _nasenschild(x: float, y: float, art: String, farbe: String) -> void:
	_stab(Vector3(x, y + 0.28, 0.41), Vector3(x, y + 0.28, 1.12), 0.054, "#413e36")
	_stab(Vector3(x, y + 0.48, 0.43), Vector3(x, y + 0.29, 1.01), 0.036, "#413e36")
	_kasten(Vector3(x, y - 0.02, 0.90), Vector3(0.068, 0.40, 0.44), farbe)
	var schild := _schrift({"Buch":"B", "Apotheke":"A", "Konditorei":"C", "Hotel":"H"}.get(art, "·"),
			Vector3(x + 0.041, y, 0.90), 0.0065, ECRU)
	schild.rotation.y = PI * 0.5


func _rohr(x: float, h: float) -> void:
	_stab(Vector3(x, 0.42, 0.43), Vector3(x, h - 0.25, 0.43), 0.077, "#766a59")
	_stab(Vector3(x, h - 0.26, 0.43), Vector3(x, h - 0.06, 0.55), 0.077, "#766a59")
	for portion: float in [0.2, 0.56, 0.83]:
		_kasten(Vector3(x, h * portion, 0.44), Vector3(0.12, 0.065, 0.12), "#8e7d67")


func _laterne(pos: Vector3, hell: bool) -> void:
	_stab(pos + Vector3(0, 0.14, -0.22), pos + Vector3(0, 0.14, 0.18), 0.038, SCHATTEN)
	_kasten(pos, Vector3(0.15, 0.23, 0.16), "#d5bb84")
	for y: float in [-0.14, 0.14]:
		_kasten(pos + Vector3.UP * y, Vector3(0.21, 0.06, 0.21), SCHATTEN)
	if hell:
		_abendlicht(pos + Vector3(0, -0.16, 0.39), 4.0, 1.12)


func _abendlicht(pos: Vector3, reichweite: float, staerke: float) -> void:
	var licht := OmniLight3D.new()
	licht.position = pos
	licht.light_color = Color("#ffd2a1")
	licht.light_energy = 0.0
	licht.omni_range = reichweite
	licht.omni_attenuation = 1.18
	licht.set_meta("nachtstaerke", staerke)
	_haus.add_child(licht)


func _blumenkasten(pos: Vector3, b: float, farbe: String, seed_wert: int) -> void:
	_kasten(pos, Vector3(b, 0.19, 0.29), farbe)
	_flaechenlaub(pos + Vector3(0, 0.14, 0), b, seed_wert)


func _flaechenlaub(pos: Vector3, b: float, seed_wert: int) -> void:
	for i in 15:
		var x := (float(i) / 14.0 - 0.5) * b * 0.97
		var z := sin(i * 2.39 + seed_wert) * 0.13
		var y := cos(i * 4.25 + seed_wert) * 0.067
		_stab(pos + Vector3(x, -0.04, z), pos + Vector3(x + z, 0.16 + y, z * 1.76), 0.055, "#587151")
		if i % 4 == 0:
			_kasten(pos + Vector3(x + z, 0.14 + y, z * 1.76),
					Vector3(0.08, 0.062, 0.075), "#9c5061" if seed_wert % 3 == 0 else "#dfc5ac")


func _polygon(p: PackedVector2Array, z: float, mat: Material) -> void:
	var indizes := Geometry2D.triangulate_polygon(p)
	if indizes.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indizes.size(), 3):
		for j in [0, 2, 1]:
			var v := p[indizes[i + j]]
			st.add_vertex(Vector3(v.x, v.y, z))
	st.generate_normals()
	_modell._modell(_haus, st.commit(), mat)


func _viereck(a: Vector3, b: Vector3, c: Vector3, d: Vector3, farbe: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_modell._viereck(st, a, b, c, d)
	st.generate_normals()
	_modell._modell(_haus, st.commit(), _ton(farbe))


func _schrift(text: String, pos: Vector3, groesse: float, farbe: String) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.text = text
	label.pixel_size = groesse
	label.font_size = 54
	label.outline_size = 0
	label.modulate = Color(farbe)
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.visibility_range_end = 60.0
	_haus.add_child(label)
	return label


func _leiste(x: float, y: float, breit: float, hoch: float, z: float, farbe: String) -> void:
	_kasten(Vector3(x, y, z), Vector3(breit, hoch, 0.13), farbe)


func _kasten(pos: Vector3, groesse: Vector3, farbe: String) -> void:
	if groesse.x > 0 and groesse.y > 0 and groesse.z > 0:
		_sammle(Transform3D(Basis.from_scale(groesse), pos), farbe)


func _stab(a: Vector3, b: Vector3, dicke: float, farbe: String) -> void:
	if a.distance_squared_to(b) > 0.000001:
		_sammle(_modell._stab(a, b, dicke, dicke), farbe)


func _sammle(teil: Transform3D, farbe: String) -> void:
	if not _teile.has(farbe):
		var liste: Array[Transform3D] = []
		_teile[farbe] = liste
	_teile[farbe].append(teil)


func _abschliessen() -> void:
	for farbe: String in _teile:
		if not _gesamt.has(farbe):
			var liste: Array[Transform3D] = []
			_gesamt[farbe] = liste
		for teil: Transform3D in _teile[farbe]:
			_gesamt[farbe].append(_haus.transform * teil)
	_teile.clear()


func _ton(farbe: String) -> StandardMaterial3D:
	if not _materialien.has(farbe):
		var glas := farbe in ["#4c5b5f", "#68777a", "#51676b", "#657067", "#49585b", "#6c7776", "#445251"]
		_materialien[farbe] = Brueckenmodell._material(farbe, 0.34 if glas else 0.83, 0.14 if glas else 0.0)
	return _materialien[farbe]


func _putz(farbe: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PUTZ
	mat.set_shader_parameter("farbe", Color(farbe))
	return mat
