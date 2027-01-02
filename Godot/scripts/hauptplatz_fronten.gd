class_name HauptplatzFronten
extends RefCounted
## Die Achsen und Außenkanten stammen aus LoD2, die Gestaltung aus den Ortsfotos.

const PUTZ := preload("res://shader/hauptplatz_putz.gdshader")
const RATHAUS_A := Vector2(-40.383, -21.144)
const RATHAUS_B := Vector2(-40.586, -33.355)
const HAUS151_A := Vector2(-40.614, -15.216)
const HAUS151_B := Vector2(-40.380, -21.150)
const TUER_Z := 0.39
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
var schaufenster: Array[Dictionary] = []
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
	var baubeginn := Time.get_ticks_usec()
	_rathaus(eltern, bodenhoehe)
	_haus151(eltern, bodenhoehe)
	_torturm(eltern, bodenhoehe)
	for v: Array in HauptplatzDaten.FRONTEN:
		if Time.get_ticks_usec()-baubeginn >= 2400:
			await eltern.get_tree().process_frame
			if not is_instance_valid(eltern) or not eltern.is_inside_tree():
				return 0
			baubeginn = Time.get_ticks_usec()
		var a := Vector2(v[1], v[2])
		var b := Vector2(v[3], v[4])
		_front(eltern, v[0], a, b, bodenhoehe)
		var breit := a.distance_to(b)
		var hoch := float(v[5]) - _haus.position.y
		var anschrift: String = v[11]
		_buergerhaus(breit, maxf(5.5, hoch), v[6], v[7], v[8], v[9], v[10], anschrift)
		_abschliessen()
	for farbe: String in _gesamt:
		if Time.get_ticks_usec()-baubeginn >= 2400:
			await eltern.get_tree().process_frame
			if not is_instance_valid(eltern) or not eltern.is_inside_tree():
				return 0
			baubeginn = Time.get_ticks_usec()
		_modell._sammelnetz(eltern, _gesamt[farbe], _fenstermaterial() if farbe == "Wohnfenster" else _ton(farbe))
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
	var erd := minf(3.20, h * 0.37)
	# Die Achsen der Häuser bleiben ortsfest. Die Holzfarben werden je
	# Haus gewählt und kehren in Klappläden, Sprossen und Portalen wieder.
	var sorte := posmod(hash(_haus.name),6)
	var lack: String = ["#ebe4d6","#c0cfc8","#977663","#ece1bf","#8a999b","#efeade"][sorte]
	var ladentiefe := art not in ["Wohnung", "Tor"]
	_wand(b, h, putz, erd - 0.76 if ladentiefe else -0.61)
	if ladentiefe:
		_ladenputz(b, erd, putz)
	var absatz := (h - erd - 0.25) / maxi(1, reihen)
	var abstand := (b - 0.36) / achsen
	var fenster_b := clampf(abstand * 0.62, 0.72, 1.43)
	var fenster_h := minf(1.86, absatz * 0.68)
	for k in reihen:
		var y := erd + absatz * (float(k) + 0.53)
		for i in achsen:
			var x := (float(i) - (achsen - 1) * 0.5) * abstand
			_fenster(x, y, fenster_b, fenster_h, rahmen, 3 if art in ["Bank", "Apotheke"] or sorte==2 else 2,lack)
			if sorte in [1,4] and abstand-fenster_b > 0.85 and k == 0:
				for s in [-1,1]:
					var bx: float = x + s*(fenster_b*0.5+0.23)
					_kasten(Vector3(bx,y,0.42),Vector3(0.34,fenster_h,0.064),"#456657")
					for j in 8:
						_kasten(Vector3(bx,y+(j-3.5)*fenster_h*0.105,0.462),Vector3(0.267,0.036,0.041),"#668974")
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


func _anschlag(koerper: StaticBody3D, links: float, rechts: float, tiefe: float, h: float) -> void:
	var form := BoxShape3D.new()
	form.size = Vector3(rechts-links,h+0.1,tiefe)
	var kollision := CollisionShape3D.new()
	kollision.shape = form
	kollision.position = Vector3((links+rechts)*0.5,h*0.5-0.25,tiefe*0.5)
	koerper.add_child(kollision)


func _schaufenster(b: float, hoehe: float, art: String, titel: String, rahmen: String) -> void:
	var holz: String = {
		"Baeckerei": "#654338", "Cafe": "#3f6a56", "Konditorei": "#774343",
		"Textil": "#283a46", "Apotheke": "#5d6952", "Eis": "#3b5550", "Buch": "#725840",
		"Bank": "#514d43", "Optik": "#354d58", "Hotel": "#674637", "Metzgerei": "#663e43",
	}.get(art, "#55736b")
	if art == "Wohnung" or art == "Tor":
		# Die Rohwand reicht nur bis z=0. Das Portal und die Fensterbank
		# stehen gut einen halben Meter vor und brauchen einen Anschlag.
		var front := StaticBody3D.new()
		front.name = "Erdgeschoss"
		_haus.add_child(front)
		_anschlag(front,-b*0.5+0.02,b*0.5-0.02,0.365,hoehe)
		var tuer_x := 0.0 if art == "Tor" else b * 0.23
		var halbe_tuer := minf(b * 0.345,1.05) if art == "Tor" else 0.67
		_anschlag(front,tuer_x-halbe_tuer,tuer_x+halbe_tuer,0.568,hoehe)
		if art == "Wohnung":
			_anschlag(front,-b*0.23-0.68,-b*0.23+0.68,0.565,hoehe)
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
	# Die beiden Vitrinenflanken reichen bis zum Gehweg, nur die Tuer liegt hinten.
	var mitte := (tueren - (felder - 1)*0.5)*feld
	var halbe := (feld - 0.42)*0.5
	var rand := b*0.5 - 0.08
	var koerper := StaticBody3D.new()
	koerper.name = "Ladenfront"
	_haus.add_child(koerper)
	for teil: Vector3 in [Vector3(-rand,mitte-halbe,0.85),Vector3(mitte-halbe,mitte+halbe,TUER_Z+0.04),Vector3(mitte+halbe,rand,0.85)]:
		_anschlag(koerper,teil.x,teil.y,teil.z,hoehe)
	for i in felder:
		var x := (float(i) - (felder - 1) * 0.5) * feld
		var w := feld - 0.19
		var tuer := i == tueren
		_vitrine(x, w, h + 0.16, minf(0.40, w * 0.23) if bogen else 0.0, holz, rahmen, art, i, tuer)
		if not tuer:
			_leiste(x, 0.31, w + 0.03, 0.10, 0.81, STEIN)
	var text_b := minf(b - 0.39, maxf(2.0, titel.length() * 0.20 + 0.44))
	var schild_y := hoehe - 0.24
	var schriftfarbe := ECRU if art != "Bank" else "#e8c187"
	if art=="Buch":
		_postkarten(-b*0.32)
	# Emaille mit Rand, vergoldete Holztafel oder erhabene Lettern auf Putz.
	var email := art in ["Eis","Apotheke","Baeckerei","Metzgerei"]
	var einzeln := art in ["Optik","Textil","Bank"]
	var grund := ECRU if email else holz
	if not einzeln:
		_leiste(0,schild_y,text_b,0.40,0.505,grund)
		for seite: float in [-1.0,1.0]:
			_kasten(Vector3(0,schild_y+seite*0.177,0.575),Vector3(text_b-0.045,0.017,0.022),holz if email else GOLD)
			_kasten(Vector3(seite*(text_b*0.5-0.047),schild_y,0.575),Vector3(0.018,0.36,0.024),holz if email else GOLD)
	var groesse := minf(0.0068,(text_b-0.19)/maxf(1,titel.length())/43.0)
	if einzeln:
		_schrift(titel,Vector3(0.012,schild_y-0.015,0.39),groesse,SCHATTEN)
	_schrift(titel,Vector3(0,schild_y,0.42 if einzeln else 0.595),groesse,holz if email else schriftfarbe)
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


func _postkarten(x: float) -> void:
	# Kartenständer unmittelbar am Ladenfenster, abseits der Eingangsachse.
	var z := 0.86
	_kasten(Vector3(x,0.045,z),Vector3(0.41,0.08,0.38),"#56564a")
	_stab(Vector3(x,0.08,z),Vector3(x,1.51,z),0.034,"#79776a")
	for seite: float in [-1.0,1.0]:
		for j in 4:
			var y := 0.51+0.235*j
			for spalte in 2:
				var dx := x+(spalte-0.5)*0.192
				var vorn := z+seite*0.145
				_kasten(Vector3(dx,y,vorn),Vector3(0.174,0.19,0.027),"#e2d8c2")
				var tinte: String = ["#708793","#8b9c81","#ac7c69","#758e8a"][(spalte+j)%4]
				_kasten(Vector3(dx,y+0.021,vorn+seite*0.021),Vector3(0.147,0.105,0.012),tinte)
			_stab(Vector3(x-0.202,y-0.062,z+seite*0.174),Vector3(x+0.202,y-0.062,z+seite*0.174),0.012,"#676d64")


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
	_wand(5.92, 12.01, "#c9c9c2", 2.08)
	_ladenputz(5.92, 2.98, "#c9c9c2")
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
	for i in 2:
		_vitrine(-1.08 + 2.16 * i, 2.12, 2.77, 0.27, "#795456", "#d7d1c6", "Metzgerei", i, false)
	_schrift("boneberger", Vector3(0, 3.11, 0.58), 0.0070, "#6b2929")
	_abschliessen()


func _torturm(eltern: Node3D, bodenhoehe: Callable) -> void:
	# Die nahe Platzfront darf das befahrbare Gewölbe beim Nachladen nicht
	# wieder mit einem Türblatt verschließen. Gleiche Achse und lichte Weite
	# wie beim Gewölbe, die Werksteine liegen außen am Profil.
	const Tor := preload("res://scripts/bayertor.gd")
	var vorn := Tor.SCHMALZTURM-Tor.PLATZACHSE*3.48
	var punkt := Vector2(vorn.x,vorn.z)
	var quer := Vector2(Tor.PLATZQUER.x,Tor.PLATZQUER.z)
	_front(eltern, "Schmalzturm Torlaibung", punkt-quer*2.35, punkt+quer*2.35, bodenhoehe)
	_haus.position.y = Tor.SCHMALZTURM.y-4.55*0.035*0.90
	for i in Tor.PROFIL.size()-1:
		var a: Vector2 = Tor.PROFIL[i]*Vector2(0.86,0.90)
		var b: Vector2 = Tor.PROFIL[i+1]*Vector2(0.86,0.90)
		var entlang := (b-a).normalized()
		var aussen := Vector2(-entlang.y,entlang.x)
		var anzahl := maxi(1,roundi(a.distance_to(b)/0.38))
		for j in anzahl:
			var mitte := a.lerp(b,(j+0.5)/anzahl)+aussen*0.17
			var farbe := "#c3aa8a" if (i+j)%3==0 else "#b29678"
			var keil := _modell._quader(_haus,Vector3(mitte.x,mitte.y,0.21),
					Vector3(a.distance_to(b)/anzahl-0.012,0.32,0.36),_ton(farbe))
			keil.rotation.z = entlang.angle()
	_laterne(Vector3(-2.27,2.67,0.41),true)
	_abschliessen()


func _wand(b: float, h: float, putz: String, unterkante := -0.61) -> void:
	_modell._quader(_haus, Vector3(0, (h + unterkante) * 0.5, 0.192),
			Vector3(b - 0.012, h - unterkante, 0.31), _putz(putz))
	_leiste(0, 0.09, b, 0.45, 0.37, "#a49883")


func _ladenputz(b: float, erd: float, farbe: String) -> void:
	var putz := _putz(farbe)
	_modell._quader(_haus, Vector3(0, erd * 0.5 - 0.28, 0.021),
			Vector3(b - 0.015, erd + 0.56, 0.085), putz)
	for s: float in [-1.0, 1.0]:
		_modell._quader(_haus, Vector3(s * (b * 0.5 - 0.142), erd * 0.5 - 0.18, 0.41),
				Vector3(0.284, erd + 0.36, 0.80), putz)

func _fenster(x: float, y: float, w: float, h: float, fasche: String, zeilen: int,
		holz := "#dad3c3") -> void:
	_kasten(Vector3(x, y, 0.387), Vector3(w + 0.19, h + 0.23, 0.11), fasche)
	_kasten(Vector3(x, y, 0.450), Vector3(w, h, 0.044), "#463e35")
	_scheibe(Vector3(x, y, 0.476), Vector3(w - 0.096, h - 0.095, 0.027))
	_kasten(Vector3(x, y, 0.501), Vector3(0.056, h - 0.028, 0.056), holz)
	for i in range(1, zeilen):
		var fy := y + (float(i) / zeilen - 0.5) * h
		_kasten(Vector3(x, fy, 0.499), Vector3(w - 0.07, 0.038, 0.047), holz)
	_leiste(x, y - h * 0.5 - 0.075, w + 0.28, 0.083, 0.485, fasche)


func _scheibe(p: Vector3, groesse: Vector3) -> void:
	_kasten(p, groesse, "Wohnfenster")


func _fenstermaterial() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shader/wohnfenster.gdshader")
	return material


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


func _vitrine(x: float, w: float, h: float, bogen: float, holz: String, rand: String,
		art: String, i: int, tuer: bool) -> void:
	var glas_z := TUER_Z if tuer else 0.85
	const RUECKWAND := 0.10
	var mitte := (glas_z + RUECKWAND) * 0.5
	var licht := h - 0.24
	var sokkel := 0.12 if tuer else 0.39
	var oe := w - 0.23
	var shop := Node3D.new()
	shop.name = "Schaufenster_%d" % i if not tuer else "Ladeneingang_%d" % i
	shop.position = Vector3(x, 0.0, glas_z)
	shop.set_meta("tiefe", glas_z - RUECKWAND)
	_haus.add_child(shop)
	if not tuer:
		schaufenster.append({"ort": shop.global_position, "vorne": _haus.global_basis.z, "art": art})

	var innen: String = {"Apotheke": "#b6b7a3", "Optik": "#a4aa9e", "Eis": "#e4c5a6",
		"Buch": "#a39075", "Baeckerei": "#b29477", "Textil": "#ae9c94", "Cafe": "#ab936f",
		"Metzgerei": "#b49a8c", "Konditorei": "#bb977b"}.get(art, "#b3a799")
	_kasten(Vector3(x, licht * 0.5, RUECKWAND), Vector3(oe, licht, 0.05), "#3d4140" if tuer else innen)
	_kasten(Vector3(x, sokkel - 0.04, mitte), Vector3(w, 0.09, glas_z - RUECKWAND), "#827261")
	_kasten(Vector3(x, licht + 0.01, mitte), Vector3(w, 0.105, glas_z - RUECKWAND), innen)
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x + s * (w * 0.5 - 0.052), licht * 0.5, mitte),
				Vector3(0.105, licht, glas_z - RUECKWAND), rand)
		_kasten(Vector3(x + s * (oe * 0.5 + 0.013), licht * 0.5, glas_z),
				Vector3(0.066, licht, 0.095), holz)
	_kasten(Vector3(x, sokkel, glas_z), Vector3(w, 0.085, 0.10), holz)
	if bogen > 0.0:
		var aussen := _bogenform(x, w, h, bogen, sokkel)
		var innenform := _bogenform(x, oe, licht, maxf(bogen - 0.04, 0.06), sokkel)
		for j in range(2, aussen.size() - 1):
			_viereck(Vector3(aussen[j].x, aussen[j].y, glas_z),
					Vector3(aussen[j + 1].x, aussen[j + 1].y, glas_z),
					Vector3(innenform[j + 1].x, innenform[j + 1].y, glas_z),
					Vector3(innenform[j].x, innenform[j].y, glas_z), rand)
		_polygon(innenform, glas_z - 0.012, _glas())
	else:
		_kasten(Vector3(x, licht + 0.075, glas_z), Vector3(w, 0.16, 0.10), holz)
		_polygon(PackedVector2Array([Vector2(x - oe * 0.5, sokkel), Vector2(x + oe * 0.5, sokkel),
				Vector2(x + oe * 0.5, licht), Vector2(x - oe * 0.5, licht)]), glas_z - 0.012, _glas())
	if oe > 1.25 or tuer:
		_kasten(Vector3(x, (sokkel + licht) * 0.5, glas_z),
				Vector3(0.052, licht - sokkel, 0.065), holz)
	if tuer:
		# Steinlaibung und Eingangsnische mit Messingschwelle und Kokosmatte.
		var tiefe := 0.85 - glas_z
		var z := glas_z + tiefe*0.5
		_kasten(Vector3(x,0.049,z),Vector3(w,0.116,tiefe),STEIN)
		_kasten(Vector3(x,0.115,z),Vector3(oe*0.78,0.015,0.31),"#594535")
		_kasten(Vector3(x,0.132,glas_z+0.065),Vector3(oe,0.018,0.035),GOLD)
		_kasten(Vector3(x,licht+0.046,z),Vector3(w,0.10,tiefe),rand)
		_kasten(Vector3(x,licht+0.14,0.79),Vector3(w,0.19,0.15),holz)
		for seite: float in [-1.0,1.0]:
			var pf := x+seite*(w*0.5-0.052)
			_kasten(Vector3(pf,licht*0.5,z),Vector3(0.105,licht,tiefe),rand)
			_kasten(Vector3(pf,licht*0.5,0.838),Vector3(0.134,licht,0.067),holz)
			_kasten(Vector3(pf,0.18,0.84),Vector3(0.16,0.36,0.105),STEIN)
		# Hinter dem Glas ein warmer Lichtstreifen und ein zweites, dunkleres Türblatt.
		for seite: float in [-1.0,1.0]:
			_kasten(Vector3(x+seite*oe*0.25,licht*0.49,0.15),Vector3(oe*0.43,licht*0.68,0.028),"#252e30")
			_kasten(Vector3(x+seite*oe*0.25,licht*0.884,0.15),Vector3(oe*0.43,licht*0.096,0.027),"#c99863")
		if oe>0.96:
			_kasten(Vector3(x+oe*0.25,1.43,glas_z-0.019),Vector3(0.37,0.148,0.024),holz)
			_schrift("Willkommen",Vector3(x+oe*0.25,1.43,glas_z+0.002),0.00103,ECRU)
		_kasten(Vector3(x,0.27,glas_z+0.018),Vector3(oe,0.26,0.056),holz)
		_kasten(Vector3(x,licht*0.81,glas_z+0.014),Vector3(oe,0.056,0.053),holz)
		_kasten(Vector3(x - 0.11, 1.00, glas_z + 0.044), Vector3(0.025, 0.24, 0.040), GOLD)
		_kasten(Vector3(x + 0.11, 1.00, glas_z + 0.044), Vector3(0.025, 0.24, 0.040), GOLD)
	else:
		_auslage(x, oe, licht, art, i)


func _glas() -> StandardMaterial3D:
	if not _materialien.has("Schaufensterglas"):
		var glas := StandardMaterial3D.new()
		glas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glas.cull_mode = BaseMaterial3D.CULL_DISABLED
		glas.albedo_color = Color(0.54, 0.68, 0.69, 0.105)
		glas.roughness = 0.18
		glas.metallic_specular = 0.71
		_materialien["Schaufensterglas"] = glas
	return _materialien["Schaufensterglas"]


func _auslage(x: float, w: float, h: float, art: String, i: int) -> void:
	var paletten := {
		"Apotheke": ["#eee6ce", "#839d87", "#bca268"], "Baeckerei": ["#bd7c45", "#875735", "#dda663"],
		"Eis": ["#bd766a", "#e1bf77", "#9bac77"], "Buch": ["#823f37", "#af8d55", "#5c7981"],
		"Textil": ["#496963", "#8b5d63", "#aa8d64"], "Metzgerei": ["#a25954", "#d4ae90", "#724047"],
		"Optik": ["#8f604b", "#343d43", "#b88c55"], "Konditorei": ["#a45c53", "#bd8e6a", "#f0d2a2"],
	}
	var farben: Array = paletten.get(art, ["#c5a16d", "#738579", "#d1c79c"])
	var variante := absi(hash(String(_haus.name))) + i
	var regal := 0.91
	var tiefe := 0.38
	var zeilen := 1
	if art in ["Buch", "Apotheke", "Optik"]:
		zeilen = 3
		regal = 0.75
		tiefe = 0.29
	if art == "Textil":
		_kasten(Vector3(x, 0.58, 0.46), Vector3(w * 0.70, 0.25, 0.43), "#775e4a")
		_stab(Vector3(x - w * 0.43, 1.73, 0.31), Vector3(x + w * 0.43, 1.73, 0.31), 0.032, "#a4845c")
		for n in 3:
			var u := x + (n - 1) * w * 0.29
			_hemd(u, 1.20 - n % 2 * 0.12, minf(w * 0.27, 0.46), farben[(n + variante) % 3],
					0.33 + n * 0.095)
		for n in 4:
			_kasten(Vector3(x + (n % 2 - 0.5) * w * 0.34, 0.73 + floori(n / 2.0) * 0.047, 0.61),
					Vector3(w * 0.25, 0.046, 0.21), farben[(n + variante) % 3])
		return
	if art in ["Cafe", "Hotel", "Bank"]:
		var moebel := "#73533e" if art != "Bank" else "#a19b88"
		_kasten(Vector3(x, 0.81, 0.37), Vector3(w * 0.72, 0.08, 0.49), moebel)
		_kasten(Vector3(x, 0.53, 0.34), Vector3(w * 0.60, 0.52, 0.35), moebel)
		_kasten(Vector3(x - w * 0.22, 1.03, 0.34), Vector3(w * 0.26, 0.28, 0.24), "#524b43")
		for n in 3:
			_rund(Vector3(x + w * (0.05 + 0.12 * n), 0.90, 0.61 - n * 0.075),
					Vector3(0.105, 0.11, 0.105), farben[(n + variante) % 3])
		_kasten(Vector3(x - w * 0.18, minf(h - 0.39, 1.64), 0.162),
				Vector3(w * 0.36, 0.48, 0.035), farben[variante % 3])
		return
	for j in zeilen:
		var y := regal + j * 0.39
		if y > h - 0.26:
			break
		var z := tiefe + (0.057 * j if art == "Optik" else 0.0)
		_kasten(Vector3(x, y - 0.025, z + 0.055), Vector3(w * 0.93, 0.055, 0.46), "#86654b")
		var anzahl := clampi(roundi(w * (7.0 if art == "Buch" else 4.3)), 3, 11)
		for n in anzahl:
			var u := x + (float(n) / (anzahl - 1) - 0.5) * w * 0.80
			var farbe: String = farben[(n + j + variante) % farben.size()]
			var d := z + 0.12 + 0.08 * ((n + variante) % 2)
			match art:
				"Baeckerei", "Konditorei":
					var form := Vector3(clampf(w / anzahl * 0.94, 0.105, 0.28), 0.11 + n % 3 * 0.036, 0.21)
					_rund(Vector3(u, y + form.y * 0.48, d), form, farbe)
					if art == "Baeckerei":
						for r in 2:
							_stab(Vector3(u - 0.035 + r * 0.046, y + form.y * 0.88, d + 0.047),
									Vector3(u - 0.008 + r * 0.046, y + form.y * 0.94, d - 0.035), 0.013, "#e6be83")
					else:
						_rund(Vector3(u, y + form.y, d), Vector3(0.035, 0.03, 0.034), "#952b39")
				"Eis":
					_kasten(Vector3(u, y + 0.053, d), Vector3(w / anzahl * 0.83, 0.11, 0.26), "#b4ac9b")
					_rund(Vector3(u, y + 0.112, d), Vector3(w / anzahl * 0.76, 0.135, 0.20), farbe)
				"Optik":
					_brille(u, y + 0.070, clampf(w / anzahl * 0.89, 0.11, 0.22), farbe, d + 0.06)
					_kasten(Vector3(u, y + 0.028, d), Vector3(0.073, 0.056, 0.14), "#d3c1a5")
				"Metzgerei":
					var breite := clampf(w / anzahl * 0.83, 0.1, 0.23)
					_kasten(Vector3(u, y + 0.016, d), Vector3(breite, 0.029, 0.26), "#d1bd93")
					_rund(Vector3(u, y + 0.080, d + 0.023), Vector3(breite * 0.80, 0.085, 0.19), farbe)
				_:
					var breite := clampf(w / anzahl * (0.68 + 0.07 * (n % 3)), 0.06, 0.21)
					var hoehe := 0.12 + (n + variante) % 4 * 0.044
					_kasten(Vector3(u, y + hoehe * 0.5, d), Vector3(breite, hoehe, 0.13), farbe)
					_kasten(Vector3(u, y + hoehe * 0.72, d + 0.069),
							Vector3(breite * 0.73, 0.018, 0.008), ECRU)
	if art in ["Eis", "Konditorei", "Baeckerei"]:
		var schild := "Zitrone · Pistazie" if art == "Eis" else ("Pralinen" if art == "Konditorei" else "Aus dem Ofen")
		_kasten(Vector3(x - w*0.18, h*0.75, 0.18), Vector3(w*0.54,0.31,0.045), "#564d40")
		_schrift(schild, Vector3(x-w*0.18,h*0.75,0.211), minf(0.0028,w*0.54/(schild.length()*42.0)), "#f3dfba")
		for n in 3:
			var glas := Vector3(x+w*(0.08+n*0.10),1.44,0.25)
			_kasten(glas,Vector3(0.085,0.23+n%2*0.048,0.09),farben[(n+variante)%3])
			_kasten(glas+Vector3.UP*(0.13+n%2*0.024),Vector3(0.095,0.029,0.10),"#cdaf82")
	if art in ["Eis", "Baeckerei", "Konditorei", "Metzgerei"]:
		_kasten(Vector3(x, 0.62, 0.41), Vector3(w * 0.91, 0.47, 0.42), "#826450")
		_kasten(Vector3(x, 1.28, 0.204), Vector3(w * 0.82, 0.055, 0.17), "#9f805d")


func _rund(pos: Vector3, groesse: Vector3, farbe: String) -> void:
	var instanz := _modell._modell(_haus, _oval, _ton(farbe))
	instanz.position = pos
	instanz.scale = groesse


func _hemd(x: float, y: float, w: float, farbe: String, tiefe: float) -> void:
	# Die Bügel hängen an der durchgehenden Stange. Vorder- und Rückenteil
	# wölben sich um dieselbe Schulterlinie, der Saum fällt locker aus.
	var oben := 1.616
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for seite: float in [1.0,-1.0]:
		var vorige := PackedVector3Array()
		for zeile in 9:
			var t := zeile/8.0
			var reihe := PackedVector3Array()
			for i in 17:
				var u := i/8.0-1.0
				var a := absf(u)
				var breite := w*(0.324-0.058*sin(t*PI)+0.167*smoothstep(0.52,0.64,t))
				var hals := (1.0-smoothstep(0.13,0.37,a))*(0.072 if seite>0 else 0.024)
				var fall := lerpf(y-0.22+0.009*sin(u*8.0),oben-0.126*a*a-hals,t)
				var falte := (0.009*sin(u*12.0+x)+0.006*sin(u*17.0+t))*(1.0-t*0.68)
				var z := tiefe+seite*(0.014+0.045*(1.0-a*a))+falte
				reihe.append(Vector3(x+u*breite,fall,z))
			if zeile:
				for i in 16:
					var links := i if seite>0 else i+1
					var rechts := i+1 if seite>0 else i
					for punkt in [vorige[links],reihe[links],reihe[rechts],vorige[links],reihe[rechts],vorige[rechts]]:
						st.add_vertex(punkt)
			vorige = reihe
	st.generate_normals()
	st.index()
	_modell._modell(_haus,st.commit(),_ton(farbe))
	var haken := Vector3(x,oben+0.015,tiefe)
	_stab(haken,Vector3(x,1.738,0.31),0.012,"#a4845c")
	for s: float in [-1.0,1.0]:
		_stab(haken,Vector3(x+s*w*0.35,oben-0.079,tiefe),0.013,"#a4845c")
		_stab(Vector3(x,oben-0.071,tiefe+0.062),Vector3(x+s*w*0.143,oben-0.02,tiefe+0.049),0.014,ECRU)
	if tiefe>0.38:
		_stab(Vector3(x,y-0.17,tiefe+0.067),Vector3(x,oben-0.08,tiefe+0.067),0.012,farbe)
		for i in 4:
			_kasten(Vector3(x,oben-0.13-i*0.095,tiefe+0.075),Vector3(0.014,0.014,0.006),ECRU)


func _brille(x: float, y: float, w: float, farbe: String, tiefe: float) -> void:
	for seite: float in [-1.0, 1.0]:
		var mitte := Vector3(x + seite * w * 0.24, y, tiefe)
		var vorher := mitte + Vector3(w * 0.21, 0, 0)
		for i in range(1, 9):
			var q := Vector2.from_angle(TAU * i / 8.0)
			var naechst := mitte + Vector3(q.x * w * 0.21, q.y * w * 0.15, 0.0)
			_stab(vorher, naechst, 0.011, farbe)
			vorher = naechst
	_stab(Vector3(x - w * 0.065, y + 0.008, tiefe), Vector3(x + w * 0.065, y + 0.008, tiefe), 0.010, farbe)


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
	var h := 0.55 if art=="Hotel" else 0.42
	for z: float in [0.73,1.07]:
		_stab(Vector3(x,y+0.28,z),Vector3(x,y+0.13,z),0.022,GOLD)
	_kasten(Vector3(x,y-0.09,0.9),Vector3(0.069,h,0.49),GOLD)
	_kasten(Vector3(x,y-0.09,0.9),Vector3(0.079,h-0.038,0.45),farbe)
	for seite: float in [-1.0,1.0]:
		var text: String = {"Hotel":"H","Buch":"BUCH","Konditorei":"Café","Apotheke":"A"}[art]
		var schild := _schrift(text,Vector3(x+seite*0.045,y-0.09,0.9),0.007 if text.length()==1 else 0.0026,ECRU)
		schild.rotation.y = seite*PI*0.5
		schild.double_sided = false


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
	mat.set_shader_parameter("sockel", _haus.global_position.y)
	return mat
