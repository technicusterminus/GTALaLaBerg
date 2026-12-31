class_name Lechbruecken
extends Brueckenmodell
## Die Querprofile kommen aus dem Stadtkonverter. Überbau und Geländer folgen ihnen.

const SEILNETZ := preload("res://shader/brueckennetz.gdshader")

var _beton := _material("#a6a49a")
var _stein := _material("#969283")
var _sichtbeton := _schalbeton()
var _sandauer_blau := _material("#294676", 0.49, 0.36)
var _stahl := _material("#858e91", 0.48, 0.48)
var _corten := _material("#854628", 0.76, 0.15)
var _dunkel := _material("#333738", 0.53, 0.45)
var _holz := _material("#b0946a")
## Offene Stellen im Geländer: [Seite, von, bis] in Metern entlang der Achse.
var _luecken: Array = []
var _halbe_fahrbahn := 3.53


func baue(sektor: Node3D, profil: Dictionary) -> void:
	var bruecke := Node3D.new()
	bruecke.name = profil.name
	sektor.add_child(bruecke)
	var stationen: Array = profil.stationen
	var bauart: String = profil.bauart
	_luecken = profil.get("luecken", [])
	_halbe_fahrbahn = profil.get("fahrbahn", 3.53)
	for treppe: Dictionary in profil.get("treppen", []):
		_treppe(bruecke, treppe)
	_massiv(bruecke, profil.get("bloecke", []), profil.get("gitter", []))
	if stationen.is_empty():
		return
	_gelaender_kollision(bruecke, stationen)
	if bauart=="corten":
		_sitzkollision(bruecke,stationen,profil.laenge)
		_spaziergaenger(bruecke,stationen,profil.laenge)
	if DisplayServer.get_name() == "headless":
		return
	_tragwerk(bruecke, stationen, bauart, profil.laenge)
	_gelaender(bruecke, stationen, bauart)
	if bauart=="corten":
		_aussichtssteg(bruecke,stationen,profil.laenge)
	elif profil.name=="BahnbrueckeFruehlingsweg":
		_stahlboegen(bruecke,stationen,profil.laenge)
	for anteil: float in profil.pfeiler:
		_aufleger(bruecke, _station_beim(stationen, profil.laenge * anteil), bauart, false)
	for i in [0, stationen.size() - 1]:
		_aufleger(bruecke, stationen[i], bauart, true)


## Rauer Beton für Treppen und Rampen, Körnung aus der Putztextur in Weltmaß.
static func _schalbeton() -> StandardMaterial3D:
	var m := _material("#a1a4ac", 0.92)
	m.albedo_texture = preload("res://texturen/putz.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.42
	return m


func _x_y_z(station: Array, quer: float = 0, dy: float = 0) -> Vector3:
	# Station 8 und 9: Höhe des linken und rechten Rands gegenüber der Achse.
	if station.size() > 9:
		dy += station[8] * -quer / station[5] if quer < 0.0 else station[9] * quer / station[6]
	return Vector3(station[0] + station[3] * quer, station[1] + dy, station[2] + station[4] * quer)


func _ist_offen(a: Array, b: Array, seite: int) -> bool:
	var s: float = (a[7] + b[7]) * 0.5
	return _luecken.any(func(l: Array) -> bool: return int(l[0]) == seite and s > l[1] and s < l[2])


## Stufen quer zur Brücke. Darunter liegt eine schiefe Ebene als Trittfläche.
func _treppe(bruecke: Node3D, t: Dictionary) -> void:
	var hoch: float = t.oben - t.unten
	var stufen := maxi(2, ceili(hoch / 0.17))
	var weg := Vector3(t.dx, 0, t.dz)
	var kante := Vector3(t.x, t.oben, t.z)
	var quer := Vector3(-t.dz, 0, t.dx) * float(t.breite)
	var fuss := kante + weg * stufen * 0.30 + Vector3.DOWN * hoch
	var form := ConvexPolygonShape3D.new()
	var ecken := PackedVector3Array()
	for v: float in [-0.5, 0.5]:
		ecken.append_array([kante + quer * v, fuss + quer * v,
				kante + quer * v + Vector3.DOWN * (hoch + 0.4), fuss + quer * v + Vector3.DOWN * 0.4])
	form.points = ecken
	var koll := CollisionShape3D.new()
	koll.shape = form
	var koerper := StaticBody3D.new()
	koerper.name = "Ufertreppe"
	koerper.add_child(koll)
	bruecke.add_child(koerper)
	if DisplayServer.get_name() == "headless":
		return
	var bloecke: Array[Transform3D] = []
	for i in stufen:
		var oben := hoch * (1.0 - i / float(stufen))
		var mitte := kante + weg * (i + 0.5) * 0.30 + Vector3.DOWN * (hoch - oben + (oben + 0.4) * 0.5)
		bloecke.append(Transform3D(Basis(weg * 0.31, Vector3.UP * (oben + 0.4), quer), mitte))
	_sammelnetz(bruecke, bloecke, _sichtbeton)
	var holme: Array[Transform3D] = []
	for v: float in [-0.5, 0.5]:
		var o := kante + quer * v + weg * 0.1
		var u := fuss + quer * v - weg * 0.1
		holme.append(_stab(o + Vector3.UP * 0.95, u + Vector3.UP * 0.95, 0.05, 0.05))
		for p: Vector3 in [o, o.lerp(u, 0.5), u]:
			holme.append(_stab(p, p + Vector3.UP * 0.95, 0.045, 0.045))
	_sammelnetz(bruecke, holme, _stahl)


## Rampen und Podeste ohne Brückenträger. bloecke: Oberkante von, bis, Breite, Dicke.
## gitter: Füße eines geraden Geländers von, bis.
func _massiv(bruecke: Node3D, bloecke: Array, gitter: Array) -> void:
	if bloecke.is_empty():
		return
	var koerper := StaticBody3D.new()
	koerper.name = "Podest"
	bruecke.add_child(koerper)
	var teile: Array[Transform3D] = []
	for b: Array in bloecke:
		var a := Vector3(b[0], b[1], b[2])
		var z := Vector3(b[3], b[4], b[5])
		var lage := _stab(a, z, b[6], b[7])
		lage.origin -= lage.basis.y * 0.5
		teile.append(lage)
		_kasten(koerper, lage)
	var holme: Array[Transform3D] = []
	for g: Array in gitter:
		var a := Vector3(g[0], g[1], g[2])
		var z := Vector3(g[3], g[4], g[5])
		var felder := maxi(1, roundi(a.distance_to(z) / 1.4))
		for h: float in [0.5, 1.0]:
			holme.append(_stab(a + Vector3.UP * h, z + Vector3.UP * h, 0.05, 0.05))
		for i in felder + 1:
			var p := a.lerp(z, i / float(felder))
			holme.append(_stab(p, p + Vector3.UP, 0.05, 0.05))
		_kasten(koerper, _stab(a + Vector3.UP * 0.5, z + Vector3.UP * 0.5, 0.08, 1.0))
	if DisplayServer.get_name() == "headless":
		return
	_sammelnetz(bruecke, teile, _sichtbeton)
	if not holme.is_empty():
		_sammelnetz(bruecke, holme, _stahl)


func _kasten(koerper: StaticBody3D, lage: Transform3D) -> void:
	var ecken := PackedVector3Array()
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				ecken.append(lage * Vector3(x, y, z))
	var form := ConvexPolygonShape3D.new()
	form.points = ecken
	var koll := CollisionShape3D.new()
	koll.shape = form
	koerper.add_child(koll)


func _station_beim(stationen: Array, s: float) -> Array:
	for i in range(1, stationen.size()):
		var b: Array = stationen[i]
		if b[7] < s:
			continue
		var a: Array = stationen[i - 1]
		var anteil: float = (s - a[7]) / (b[7] - a[7])
		var punkt := []
		for j in a.size():
			punkt.append(lerpf(a[j], b[j], anteil))
		return punkt
	return stationen.back()


func _tiefe(station: Array, laenge: float, bauart: String) -> float:
	if bauart == "corten":
		return 0.70 + 0.76 * pow(absf(cos(TAU * station[7] / laenge)), 3.4)
	if bauart == "holz":
		return 0.24
	return 0.48 if bauart in ["verbund", "bahnstrasse"] else 0.39


func _tragwerk(bruecke: Node3D, stationen: Array, bauart: String, laenge: float) -> void:
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var traeger: Array[Transform3D] = []
	var flansche: Array[Transform3D] = []
	var markierung: Array[Transform3D] = []
	for i in range(stationen.size() - 1):
		var a: Array = stationen[i]
		var b: Array = stationen[i + 1]
		var ta := _tiefe(a, laenge, bauart)
		var tb := _tiefe(b, laenge, bauart)
		var faktor := 0.58 if bauart == "corten" else 0.86
		var ay := 0.10 if bauart == "verbund" else -0.02
		var la := _x_y_z(a, -a[5] * faktor, -ta)
		var lb := _x_y_z(b, -b[5] * faktor, -tb)
		var ra := _x_y_z(a, a[6] * faktor, -ta)
		var rb := _x_y_z(b, b[6] * faktor, -tb)
		_viereck(netz, _x_y_z(a, -a[5], ay), _x_y_z(b, -b[5], ay), lb, la)
		_viereck(netz, _x_y_z(b, b[6], ay), _x_y_z(a, a[6], ay), ra, rb)
		_viereck(netz, la, lb, rb, ra)
		if bauart == "verbund":
			for q in [-4.45, -1.47, 1.47, 4.45]:
				traeger.append(_stab(_x_y_z(a, q, -0.86), _x_y_z(b, q, -0.86), 0.26, 0.83))
				flansche.append(_stab(_x_y_z(a, q, -1.28), _x_y_z(b, q, -1.28), 0.56, 0.095))
			for q in [-_halbe_fahrbahn, _halbe_fahrbahn]:
				markierung.append(_stab(_x_y_z(a, q, 0.015), _x_y_z(b, q, 0.015), 0.10, 0.015))
	netz.generate_normals()
	var stoff := _corten if bauart == "corten" else (_holz if bauart == "holz" else _beton)
	_modell(bruecke, netz.commit(), stoff)
	if bauart == "verbund":
		for x in range(4, int(laenge) - 4, 8):
			var a := _station_beim(stationen, x)
			var b := _station_beim(stationen, x + 2.9)
			markierung.append(_stab(_x_y_z(a, 0, 0.014), _x_y_z(b, 0, 0.014), 0.13, 0.012))
		_sammelnetz(bruecke, traeger, _sandauer_blau)
		_sammelnetz(bruecke, flansche, _sandauer_blau)
		_sammelnetz(bruecke, markierung, _material("#ccc8b8"))
	elif bauart == "holz":
		var raster: Array[Transform3D] = []
		for s in range(1, ceili(laenge / 0.17)):
			var p := _station_beim(stationen, s * 0.17)
			raster.append(_stab(_x_y_z(p, -p[5], 0.005), _x_y_z(p, p[6], 0.005), 0.019, 0.010))
		_sammelnetz(bruecke, raster, _material("#75644b"))


func _stahlboegen(bruecke: Node3D,stationen: Array,laenge: float) -> void:
	var rippen: Array[Transform3D]=[]
	for q: float in [-1.18,1.18]:
		for spannfeld: Vector2 in [Vector2(0,0.25),Vector2(0.25,1)]:
			var a := spannfeld.x*laenge
			var b := spannfeld.y*laenge
			for j in 18:
				var t0 := j/18.0
				var t1 := (j+1)/18.0
				var s := _station_beim(stationen,lerpf(a,b,t0))
				var ziel := _station_beim(stationen,lerpf(a,b,t1))
				var h0 := -0.25-2.72*pow(2*t0-1,2)
				var h1 := -0.25-2.72*pow(2*t1-1,2)
				rippen.append(_stab(_x_y_z(s,q,h0),_x_y_z(ziel,q,h1),0.155,0.19))
				if j in [2,5,13,16]:
					rippen.append(_stab(_x_y_z(s,q,h0),_x_y_z(s,q,-0.20),0.10,0.085))
	_sammelnetz(bruecke,rippen,_material("#a4acaa",0.57,0.38))


func _spaziergaenger(bruecke: Node3D,stationen: Array,laenge: float) -> void:
	for i in 3:
		var punkte := PackedVector3Array()
		for s: Array in stationen:
			punkte.append(_x_y_z(s,[-1.23,0.54,1.37][i],0.05))
		if i==1:
			punkte.reverse()
		var gast := Passant.new()
		gast.name="Steggast%d"%i
		gast.farbe=154+i*5
		gast.tempo_ms=0.93+i*0.19
		gast.halt_am_ziel=Vector2(3,5)
		gast.weg.setze(punkte,false)
		gast.weg.bewege(laenge*[0.43,0.35,0.79][i])
		bruecke.add_child(gast)


func _sitzkollision(bruecke: Node3D,stationen: Array,laenge: float) -> void:
	var body := StaticBody3D.new()
	body.name="Aussichtsbank"
	bruecke.add_child(body)
	for s in range(9):
		var a := _station_beim(stationen,laenge*0.395+s*3.1)
		var b := _station_beim(stationen,laenge*0.395+(s+1)*3.1)
		var profil := _stab(_x_y_z(a,a[6]-0.70,0.25),_x_y_z(b,b[6]-0.70,0.25),0.68,0.49)
		var koll := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size=profil.basis.get_scale()
		koll.shape=box
		koll.transform=Transform3D(profil.basis.orthonormalized(),profil.origin)
		body.add_child(koll)


func _aussichtssteg(bruecke: Node3D,stationen: Array,laenge: float) -> void:
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var licht: Array[Transform3D]=[]
	var stahl: Array[Transform3D]=[]
	var bretter: Array[Transform3D]=[]
	for i in range(1,stationen.size()):
		var a: Array=stationen[i-1]
		var b: Array=stationen[i]
		_viereck(deck,_x_y_z(a,-a[5],0.018),_x_y_z(b,-b[5],0.018),_x_y_z(b,b[6],0.018),_x_y_z(a,a[6],0.018))
		for seite: int in [-1,1]:
			var k := 5 if seite<0 else 6
			licht.append(_stab(_x_y_z(a,seite*(a[k]-0.17),1.165),_x_y_z(b,seite*(b[k]-0.17),1.165),0.026,0.024))
	for j in 9:
		var start := laenge*0.395+j*3.1
		for k in 7:
			var kappe := 0.045*pow(absf(k-3.0),2.0)
			var a := _station_beim(stationen,start+(kappe if j==0 else 0.018))
			var b := _station_beim(stationen,start+3.1-(kappe if j==8 else 0.018))
			var q := 0.37+k*0.107
			bretter.append(_stab(_x_y_z(a,a[6]-q,0.50),_x_y_z(b,b[6]-q,0.50),0.102,0.070))
		var fuss := _station_beim(stationen,start+1.47)
		for offset: float in [0.40,0.93]:
			stahl.append(_stab(_x_y_z(fuss,fuss[6]-0.66,0.06),_x_y_z(fuss,fuss[6]-offset,0.46),0.072,0.068))
	for s: float in [0.35,laenge-0.35]:
		var p := _station_beim(stationen,s)
		stahl.append(_stab(_x_y_z(p,-p[5],0.026),_x_y_z(p,p[6],0.026),0.063,0.014))
	var belag := ShaderMaterial.new()
	belag.shader=preload("res://shader/stegbelag.gdshader")
	deck.generate_normals()
	_modell(bruecke,deck.commit(),belag)
	var band := belag.duplicate() as ShaderMaterial
	band.set_shader_parameter("handlauf",true)
	_sammelnetz(bruecke,licht,band)
	_sammelnetz(bruecke,bretter,_holz)
	_sammelnetz(bruecke,stahl,_dunkel)


func _aufleger(bruecke: Node3D, station: Array, bauart: String, widerlager: bool) -> void:
	var ort := _x_y_z(station)
	var oben := ort.y - (0.46 if widerlager else (1.26 if bauart == "verbund" else 1.05))
	var unten := -0.35 if bauart == "verbund" else 0.75
	if bauart in ["bahnsteg", "bahnstrasse"]:
		unten = ort.y - 3.8
	elif bauart in ["kanalstrasse", "kleinsteg", "holz"]:
		unten = ort.y - (1.32 if bauart == "kanalstrasse" else 0.78)
	var breite: float = (station[5] + station[6]) * (0.88 if widerlager else 0.72)
	var winkel := atan2(-float(station[3]), float(station[4]))
	ort.y = (oben + unten) / 2.0
	if widerlager or bauart == "verbund":
		var staerke := 1.68 if widerlager else 1.92
		var auflager := _quader(bruecke, ort, Vector3(staerke, oben - unten, breite), _stein)
		auflager.rotation.y = -winkel
		if not widerlager:
			for dy in [0.41, 0.83, 1.24]:
				var fuge := _quader(bruecke, Vector3(ort.x, unten + dy, ort.z),
						Vector3(staerke + 0.015, 0.025, breite + 0.02), _beton)
				fuge.rotation.y = -winkel
		return
	var schaft := CylinderMesh.new()
	schaft.top_radius = 0.64 if bauart == "corten" else 0.53
	schaft.bottom_radius = 0.49 if bauart == "corten" else 0.69
	schaft.height = oben - unten
	schaft.radial_segments = 8
	var pfeiler := _modell(bruecke, schaft, _beton)
	pfeiler.position = ort
	pfeiler.rotation.y = -winkel
	pfeiler.scale.z = 1.4 if bauart == "corten" else 1.8


func _gelaender(bruecke: Node3D, stationen: Array, bauart: String) -> void:
	var stangen: Array[Transform3D] = []
	var bruestungen: Array[Transform3D] = []
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ist_seilnetz := bauart == "corten"
	for seite: int in [-1, 1]:
		for i in range(stationen.size() - 1):
			var a: Array = stationen[i]
			var b: Array = stationen[i + 1]
			if _ist_offen(a, b, seite):
				continue
			var unten := 0.16 if bauart == "steg" else 0.19
			var oben := 1.08 if bauart == "steg" else 1.20
			if bauart == "holz":
				unten = 0.53
				oben = 1.00
			elif bauart == "kanalstrasse":
				unten = 0.45
				oben = 1.03
			var q := 5 if seite < 0 else 6
			var p := _x_y_z(a, seite * (a[q] - 0.11))
			var ende := _x_y_z(b, seite * (b[q] - 0.11))
			if bauart == "kanalstrasse":
				bruestungen.append(_stab(p + Vector3.UP * 0.22, ende + Vector3.UP * 0.22, 0.30, 0.42))
			for y in [unten, oben]:
				stangen.append(_stab(p + Vector3.UP * y, ende + Vector3.UP * y,
						0.074 if y == oben else 0.034, 0.048 if y == oben else 0.025))
			stangen.append(_stab(p, p + Vector3.UP * oben, 0.067, 0.056))
			if ist_seilnetz:
				var r := Vector3.UP * unten
				var o := Vector3.UP * oben
				var guertel := [p + r, ende + r, ende + o, p + o]
				for j in [0, 1, 2, 0, 2, 3]:
					netz.set_uv(Vector2(a[7] if j in [0, 3] else b[7], unten if j < 2 else oben))
					netz.add_vertex(guertel[j])
			elif bauart != "holz":
				var staebe := maxi(1, floori(p.distance_to(ende) / 0.20))
				for j in range(1, staebe):
					var d := p.lerp(ende, j / float(staebe))
					stangen.append(_stab(d + Vector3.UP * unten, d + Vector3.UP * oben, 0.026, 0.022))
	_sammelnetz(bruecke, stangen, _dunkel if ist_seilnetz else (_holz if bauart == "holz" else _stahl))
	if not bruestungen.is_empty():
		_sammelnetz(bruecke, bruestungen, _stein)
	if ist_seilnetz:
		netz.generate_normals()
		var material := ShaderMaterial.new()
		material.shader = SEILNETZ
		var gitter := _modell(bruecke, netz.commit(), material)
		gitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _gelaender_kollision(bruecke: Node3D, stationen: Array) -> void:
	var koerper := StaticBody3D.new()
	koerper.name = "Seitenschutz"
	bruecke.add_child(koerper)
	for seite: int in [-1, 1]:
		for i in range(stationen.size() - 1):
			var a: Array = stationen[i]
			var b: Array = stationen[i + 1]
			if _ist_offen(a, b, seite):
				continue
			var q := 5 if seite < 0 else 6
			var p := _x_y_z(a, seite * (a[q] - 0.10), 0.60)
			var ende := _x_y_z(b, seite * (b[q] - 0.10), 0.60)
			var form := BoxShape3D.new()
			form.size = Vector3(p.distance_to(ende) + 0.02, 1.10, 0.12)
			var kollision := CollisionShape3D.new()
			kollision.shape = form
			kollision.position = (p + ende) / 2.0
			kollision.rotation.y = atan2(p.z - ende.z, ende.x - p.x)
			koerper.add_child(kollision)
