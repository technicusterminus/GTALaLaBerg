extends Node3D
## Einstiege an den Außenwänden der LoD2-Reihenhäuser. Endpunkte so geordnet,
## dass die positive lokale Z-Achse zum Vorgarten weist.
const FRONTEN := [
	Vector4(-1611.41,-46.83,-1609.73,-41.72), Vector4(-1609.73,-41.72,-1608.11,-36.77),
	Vector4(-1608.11,-36.77,-1606.49,-31.83), Vector4(-1606.49,-31.83,-1604.80,-26.72),
	Vector4(-1604.31,-26.85,-1602.75,-22.08), Vector4(-1602.75,-22.08,-1601.13,-17.13),
	Vector4(-1601.13,-17.13,-1599.45,-12.0),
	Vector4(-1658.80,-19.86,-1664.12,-18.12), Vector4(-1653.48,-21.61,-1658.80,-19.86),
	Vector4(-1647.97,-23.42,-1653.48,-21.61), Vector4(-1640.97,-19.42,-1646.07,-17.74),
	Vector4(-1635.63,-21.17,-1640.97,-19.42), Vector4(-1630.33,-22.90,-1633.86,-21.76),
	Vector4(-1625.00,-24.66,-1630.33,-22.91), Vector4(-1619.48,-26.47,-1625.00,-24.66),
	Vector4(-1610.20,9.92,-1612.62,2.68), Vector4(-1610.56,14.45,-1611.88,10.49),
	Vector4(-1605.54,24.05,-1607.90,16.93), Vector4(-1603.18,31.19,-1605.54,24.05),
	Vector4(-1642.87,21.18,-1645.07,14.50), Vector4(-1639.60,27.96,-1641.93,20.87),
	Vector4(-1637.24,35.10,-1639.60,27.96), Vector4(-1634.88,42.25,-1637.24,35.10)
]
const GEHOELZ := [Vector2(109,1341),Vector2(136,1354),Vector2(163,1351),Vector2(190,1372),
	Vector2(213,1352),Vector2(226,1387),Vector2(229,1338),Vector2(282,1371),Vector2(281,1409),
	Vector2(298,1432),Vector2(314,1455),Vector2(326,1483),Vector2(332,1513),Vector2(345,1535),
	Vector2(361,1556),Vector2(377,1581),Vector2(397,1604),Vector2(421,1618),Vector2(432,1641)]
var sektor: Vector2i
var fronten := 0
var _frames := 0
var _gruppen := {}
var _modell := Brueckenmodell.new()
var _strauch: Mesh
var _laub: Array[Transform3D] = []
var _beete := SurfaceTool.new()
var _stauden := SurfaceTool.new()
var _hat_beet := false
var _hat_stauden := false
var _hauslampen: Array[SpotLight3D] = []
var _milchglas := StandardMaterial3D.new()
var _lichttakt := 0.0
var _hauswege := {}
var _zaunpaar: Array[Passant] = []
var _thema := 0
var garagenzufahrten := 0
const ZAUNPLAUSCH := [
	["Sind das die Kräuter vom Wochenmarkt?", "Ja, riech mal! Der Thymian hat den Winter überstanden."],
	["Soll ich dir vom REWE was mitbringen?", "Eine Milch wär lieb. Ich bring dir später das Geld rüber."],
	["Deine Blumen sind früh dran dieses Jahr.", "Die Ecke hier kriegt schon morgens Sonne."],
	["Hast du die kleine Schaufel noch?", "Ja! Ich leg sie dir nachher ans Gartentürl."],
]


func _process(delta: float) -> void:
	_lichttakt -= delta
	if _lichttakt > 0.0 or _hauslampen.is_empty():
		return
	_lichttakt = 0.25
	_zaunplausch()
	var licht := smoothstep(0.30,0.88,Wetter.nachtwert)
	_milchglas.emission_energy_multiplier = licht * 0.85
	for lampe in _hauslampen:
		lampe.visible = licht > 0.015
		lampe.light_energy = licht * 1.8


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _frames < 3:
		return
	set_physics_process(false)
	_strauch = Moebel.modell("Strauch")
	_beete.begin(Mesh.PRIMITIVE_TRIANGLES)
	_stauden.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in FRONTEN.size():
		_eingang(FRONTEN[i], i)
	_wegsaum()
	for i in GEHOELZ.size():
		var p := _dop(GEHOELZ[i])
		if _hier(p):
			var y := _boden(p)
			if is_finite(y):
				_busche(Vector3(p.x, y, p.y), 1.5 + i % 3 * 0.35, 1.4 + i % 4 * 0.28, i)
	_dachmodule()
	for farbe: String in _gruppen:
		if farbe in ["Fensterglas","Tuerglas"]:
			var glas := ShaderMaterial.new()
			glas.shader = preload("res://shader/wohnfenster.gdshader")
			glas.set_shader_parameter("strukturglas",farbe == "Tuerglas")
			_modell._sammelnetz(self, _gruppen[farbe], glas)
		elif farbe.begins_with("Putz"):
			var mineral := ShaderMaterial.new()
			mineral.shader = preload("res://shader/reihenhausputz.gdshader")
			mineral.set_shader_parameter("anstrich",Color(farbe.trim_prefix("Putz")))
			mineral.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
			_modell._sammelnetz(self,_gruppen[farbe],mineral)
		elif farbe == "Hauslicht":
			_milchglas.albedo_color = Color("#ded5b8")
			_milchglas.emission_enabled = true
			_milchglas.emission = Color("#ffd398")
			_milchglas.emission_energy_multiplier = 0.0
			_modell._sammelnetz(self,_gruppen[farbe],_milchglas)
		else:
			_modell._sammelnetz(self, _gruppen[farbe], Brueckenmodell._material(farbe))
	if _hat_beet:
		var erde := ShaderMaterial.new()
		erde.shader = preload("res://shader/vorgartenboden.gdshader")
		_gartennetz(_beete, erde)
	if _hat_stauden:
		var blueten := StandardMaterial3D.new()
		blueten.vertex_color_use_as_albedo = true
		blueten.cull_mode = BaseMaterial3D.CULL_DISABLED
		_gartennetz(_stauden, blueten)
	if _strauch != null and not _laub.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _strauch
		mm.instance_count = _laub.size()
		for i in _laub.size():
			mm.set_instance_transform(i, _laub[i])
		var busch := MultiMeshInstance3D.new()
		busch.multimesh = mm
		busch.visibility_range_end = 220.0
		add_child(busch)
	for haus: int in _hauswege:
		var person := Passant.new()
		person.name = "NachbarHaus%d" % haus
		person.farbe = 162 + haus * 3
		person.tempo_ms = 0.98 + 0.08*(haus%4)
		person.halt_am_ziel = Vector2(6.5+haus%4,12.0 if haus<2 else 5.0)
		person.weg.setze(_hauswege[haus],false)
		person.weg.bewege(0.25 if haus<2 else 1.5)
		person.add_to_group("wohnhof_nachbarn")
		add_child(person)
		if haus in [0,1]:
			_zaunpaar.append(person)
	print("LALABERG_FRIEDA sektor=", sektor, " Eingaenge=", fronten," Hauswege=",_hauswege.size())


func _zaunplausch() -> void:
	if _zaunpaar.size()!=2:
		return
	var a := _zaunpaar[_thema%2]
	var b := _zaunpaar[1-_thema%2]
	var kamera := get_viewport().get_camera_3d()
	if kamera == null or kamera.global_position.distance_squared_to(a.global_position)>55.0**2:
		return
	for p in _zaunpaar:
		if p.im_gespraech() or not p.ist_gespraechsbereit() or p.global_position.distance_to(p.weg.route[-1])>0.38:
			return
	if a.global_position.distance_to(b.global_position)>1.95:
		return
	var satz: Array = ZAUNPLAUSCH[_thema]
	_thema = (_thema+1)%ZAUNPLAUSCH.size()
	a.begegne(b,satz[0],6.0,"Reden")
	b.begegne(a,"",6.0,"Idle")
	get_tree().create_timer(2.45,false).timeout.connect(_zaunantwort.bind(a,b,satz[1]))


func _zaunantwort(a: Passant,b: Passant,text: String) -> void:
	if is_instance_valid(a) and is_instance_valid(b) and a.redet_mit(b) and b.redet_mit(a):
		a.begegne(b,"",3.2,"Idle")
		b.begegne(a,text,3.2,"Reden")


func _dop(p: Vector2) -> Vector2:
	return Vector2(-1669.35 + 0.29109 * p.x, -461.45 + 0.29078 * p.y)


func _hier(p: Vector2) -> bool:
	return Vector2i(floori(p.x / 500.0), floori(p.y / 500.0)) == sektor


func _boden(p: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 51, p.y), Vector3(p.x, 10, p.y), 1)
	var t := get_world_3d().direct_space_state.intersect_ray(q)
	if t.is_empty() or t["normal"].y < 0.65:
		return NAN
	return t["position"].y


func _eingang(koordinaten: Vector4, i: int) -> void:
	var a := Vector2(koordinaten.x, koordinaten.y)
	var b := Vector2(koordinaten.z, koordinaten.w)
	var m := (a + b) * 0.5
	if not _hier(m):
		return
	var r := a.direction_to(b)
	var n := Vector2(-r.y, r.x)
	var fuss := _boden(m + n * 0.94)
	if not is_finite(fuss):
		return
	var achse := Basis(Vector3.UP, -r.angle())
	var ort := Transform3D(achse, Vector3(m.x, fuss, m.y))
	var breite := a.distance_to(b)
	var farbe: String = ["#88715f","#54716c","#905f53","#928675","#4d6069","#706346"][i % 6]
	var putz: String = "Putz" + ["#e4d1b7","#e5dcc6","#c8b4a0","#e8ded1","#b7c6bb","#d8c2ae","#d4d6ca"][i % 7]
	var tuer := -breite * (0.22 if i % 3 else -0.21)
	var fenster := -tuer * 0.84
	_teil(ort,Vector3(0,1.33,0.065),Vector3(breite-0.07,3.03,0.14),putz)
	_teil(ort,Vector3(0,0.20,0.13),Vector3(breite-0.07,0.42,0.14),"#a69d8c")
	_teil(ort,Vector3(tuer,1.05,0.18),Vector3(1.04,2.13,0.17),"#625e54")
	_teil(ort,Vector3(tuer,1.04,0.275),Vector3(0.89,2.04,0.05),farbe)
	_teil(ort,Vector3(tuer-0.13,1.44,0.31),Vector3(0.30,0.65,0.03),"Tuerglas")
	_teil(ort,Vector3(tuer+0.31,1.04,0.326),Vector3(0.03,0.22,0.045),"#c8ba97")
	if i % 4 == 1 or i % 4 == 2:
		var neigung := ort * Transform3D(Basis(Vector3.RIGHT,0.14),Vector3(tuer,2.34,0.45))
		_teil(neigung,Vector3.ZERO,Vector3(1.62,0.09,0.88),"#74675d")
		for seite: float in [-0.56,0.56]:
			_teil(ort,Vector3(tuer+seite,2.18,0.32),Vector3(0.06,0.12,0.46),"#846f55")
	elif i % 4 == 3:
		for seite: float in [-0.52,0.52]:
			_teil(ort,Vector3(tuer+seite,1.09,0.26),Vector3(0.10,2.18,0.19),"#c6af92")
		_teil(ort,Vector3(tuer,2.20,0.26),Vector3(1.14,0.13,0.19),"#c6af92")
	else:
		_teil(ort,Vector3(tuer,2.27,0.46),Vector3(1.55,0.11,0.89),farbe)
	var fw := clampf(breite * 0.30, 0.91, 1.80)
	_teil(ort,Vector3(fenster,1.59,0.18),Vector3(fw,1.24,0.12),"#ede4cf")
	_teil(ort,Vector3(fenster,1.59,0.257),Vector3(fw-0.13,1.10,0.05),"Fensterglas")
	_teil(ort,Vector3(fenster+fw*0.12,1.59,0.301),Vector3(0.052,1.14,0.045),"#dbd7c7")
	_teil(ort,Vector3(fenster,0.94,0.31),Vector3(fw+0.14,0.08,0.35),"#bcb4a4")
	if i % 3 == 0:
		_teil(ort,Vector3(fenster,1.99,0.30),Vector3(fw-0.10,0.26,0.063),"#c3b59c")
	_teil(ort,Vector3(tuer+0.68,1.12,0.26),Vector3(0.24,0.27,0.13),"#565e5b")
	_vorgarten(ort,breite,tuer,i)
	_obergeschoss(ort,breite,putz,i)
	_hausalltag(ort,tuer,fenster,i)
	fronten += 1


func _hausalltag(ort: Transform3D, tuer: float, fenster: float, i: int) -> void:
	if i % 3 == 2:
		var x := tuer - signf(tuer)*0.66
		_teil(ort,Vector3(x,1.88,0.23),Vector3(0.18,0.29,0.16),"#62635c")
		_teil(ort,Vector3(x,1.88,0.32),Vector3(0.135,0.20,0.07),"Hauslicht")
		var lampe := SpotLight3D.new()
		lampe.position = ort * Vector3(x,1.81,0.40)
		lampe.basis = ort.basis * Basis(Vector3.RIGHT,deg_to_rad(-105.0))
		lampe.light_color = Color("#ffd09a")
		lampe.spot_range = 4.0
		lampe.spot_angle = 62.0
		lampe.distance_fade_enabled = true
		lampe.distance_fade_begin = 27.0
		lampe.distance_fade_length = 12.0
		lampe.visible = false
		add_child(lampe)
		_hauslampen.append(lampe)
	if i in [1,5,10,16,19] and Wagenmesh.hat_modell("fahrrad"):
		var p := _gartenpunkt(ort,fenster,0.42)
		if is_finite(p.y):
			var rad := MeshInstance3D.new()
			rad.name = "Gartenrad%d" % i
			rad.mesh = Wagenmesh.netz(Color("#507671") if i%2 else Color("#944f41"),false,"fahrrad")
			rad.transform = Transform3D(ort.basis*Basis(Vector3.RIGHT,-0.10),p+Vector3.UP*0.01)
			rad.visibility_range_end = 95.0
			add_child(rad)
	if i == 13:
		_garagenhof(ort,tuer)
	if i in [0,1,2,13,20]:
		var endpunkt := 13.5 if i==2 else -7.0 if i==13 else 9.0
		# Der Zugang im mittleren Hof führt erst zwischen den Garagen hindurch.
		var abstand := 8.9 if i==13 else 5.55
		var ecken := PackedVector2Array([Vector2(tuer,0.70),Vector2(tuer,abstand-0.45),
			Vector2(tuer+signf(endpunkt)*0.45,abstand),Vector2(tuer+endpunkt,abstand)])
		if i in [0,1]:
			var v := FRONTEN[i] as Vector4
			var grenze := Vector2(v.x,v.y).distance_to(Vector2(v.z,v.w))*0.5
			var seite := 1.0 if i==0 else -1.0
			ecken = PackedVector2Array([Vector2(tuer,0.72),Vector2(tuer,3.28),
				Vector2(seite*(grenze-0.69),3.40)])
			if i==0:
				_nachbarzaun(ort,grenze)
		var weg := PackedVector3Array()
		for j in range(1,ecken.size()):
			var schritte := ceili(ecken[j-1].distance_to(ecken[j]))
			for k in range(0 if j==1 else 1,schritte+1):
				var f := ecken[j-1].lerp(ecken[j],float(k)/schritte)
				var p := _gartenpunkt(ort,f.x,f.y)
				if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.75 or (not weg.is_empty() and absf(weg[-1].y-p.y)>0.24):
					return
				weg.append(p+Vector3.UP*0.025)
		_hauswege[i] = weg


func _nachbarzaun(ort: Transform3D,x: float) -> void:
	# Niedriger Lattenzaun entlang der gemeinsamen Grenze; beide Wege enden davor.
	for j in 16:
		var p := _gartenpunkt(ort,x,2.10+j*0.145)
		if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.45:
			continue
		var t := Transform3D(ort.basis,p)
		var pfosten := j in [0,8,15]
		var h := 0.86 if pfosten else 0.70+0.024*cos(j*0.71)
		_teil(t,Vector3(0,h/2,0),Vector3(0.083 if pfosten else 0.046,h,0.082), "#79674f" if pfosten else "#a38d6f")
		if j<15:
			for y: float in [0.23,0.54]:
				_teil(t,Vector3(0.035,y,0.073),Vector3(0.047,0.059,0.15),"#877357")
	var mitte := _gartenpunkt(ort,x,3.1875)
	if is_finite(mitte.y) and absf(mitte.y-ort.origin.y)<0.45:
		var zaun := StaticBody3D.new()
		zaun.name = "Nachbarzaun"
		zaun.transform = Transform3D(ort.basis,mitte+Vector3.UP*0.36)
		var form := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.10,0.72,2.26)
		form.shape = box
		zaun.add_child(form)
		add_child(zaun)


func _garagenhof(ort: Transform3D,tuer: float) -> void:
	# Außenkante jeder Garage am LoD2-Baukörper abtasten. Das Gefälle
	# bleibt im ursprünglichen befahrbaren Boden und setzt sich im Belag fort.
	var achsen := [-5.0,7.0,12.2]
	# Außenkante des Gehwegs, in lokalen Metern an der Stufe zur Fahrbahn gemessen.
	var bord := [8.30,9.74,10.08]
	for stil in achsen.size():
		var x: float = tuer+achsen[stil]
		var strahl := PhysicsRayQueryParameters3D.create(ort*Vector3(x,1.2,13),ort*Vector3(x,1.2,4.0),1)
		var hit := get_world_3d().direct_space_state.intersect_ray(strahl)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if normal.dot(ort.basis.z)<0.88:
			continue
		var start: Vector3 = ort.affine_inverse()*Vector3(hit["position"])
		var anfang := start.z + 0.03
		var ende: float = bord[stil]
		var tor := Transform3D(Basis(Vector3.UP.cross(normal).normalized(),Vector3.UP,normal),hit["position"])
		var fuss := _gartenpunkt(ort,x,anfang+0.04)
		if not is_finite(fuss.y) or absf(fuss.y-ort.origin.y)>0.5:
			continue
		tor.origin.y = fuss.y
		_garagentor(tor,stil)
		var reihen := maxi(1,ceili((ende-anfang)/0.35))
		var gesetzt := false
		for j in reihen:
			for k in 5:
				var punkte := PackedVector3Array()
				var uv := PackedVector2Array()
				for e: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
					var a := lerpf(-1.15,1.15,(k+e.x)/5.0)
					var wand := anfang - a * ort.basis.x.dot(normal)/ort.basis.z.dot(normal)
					var kante := ende+a*0.12
					if kante<=wand:
						break
					var b := lerpf(wand,kante,(j+e.y)/reihen)
					var p := _gartenpunkt(ort,x+a,b)
					if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.52:
						break
					punkte.append(p+Vector3.UP*0.032)
					uv.append(Vector2(a,b-anfang))
				if punkte.size()!=4:
					continue
				for n: int in [0,1,2,1,3,2]:
					_beete.set_normal(Vector3.UP)
					_beete.set_color(Color(0,0.4+0.23*stil,0))
					_beete.set_uv(uv[n])
					_beete.add_vertex(punkte[n])
				_hat_beet = true
				gesetzt = true
		if gesetzt:
			garagenzufahrten += 1


func _garagentor(t: Transform3D,stil: int) -> void:
	_teil(t,Vector3(0,1.09,0.034),Vector3(2.40,2.18,0.06),"#59584f")
	var farbe: String = ["#aaa596","#798a85","#a28167"][stil]
	if stil==2:
		for j in 17:
			_teil(t,Vector3((j-8)*0.134,1.04,0.078),Vector3(0.128,2.04,0.04),farbe)
	else:
		for j in 8:
			_teil(t,Vector3(0,0.143+j*0.254,0.078),Vector3(2.26,0.245,0.04),farbe)
	_teil(t,Vector3(0,0.84,0.113),Vector3(0.20,0.036,0.055),"#545650")
	_teil(t,Vector3(0,2.21,0.09),Vector3(2.49,0.066,0.19),"#898478")


func _obergeschoss(ort: Transform3D, breite: float, putz: String, i: int) -> void:
	var innen := ort * Vector3(0,0,-0.42)
	var dach := _boden(Vector2(innen.x,innen.z))
	if not is_finite(dach):
		return
	var hoehe := clampf(dach - ort.origin.y - 0.43, 3.0, 6.18)
	if hoehe < 4.75:
		return
	_teil(ort,Vector3(0,hoehe+0.045,0.155),Vector3(breite,0.097,0.15),"#817c6e")
	if i % 3 == 0:
		var rohr := breite * 0.5 - 0.12
		_teil(ort,Vector3(rohr,hoehe*0.5,0.214),Vector3(0.082,hoehe,0.086),"#88877b")
		for anteil: float in [0.18,0.51,0.87]:
			_teil(ort,Vector3(rohr,hoehe*anteil,0.217),Vector3(0.103,0.038,0.11),"#696c64")
	var basis := 2.84
	_teil(ort,Vector3(0,(basis+hoehe)*0.5,0.062),Vector3(breite-0.068,hoehe-basis,0.145),putz)
	var anzahl := 3 if breite > 6.4 else 2
	var spannweite := breite * 0.83
	for j in anzahl:
		var x := ((j+0.5)/anzahl-0.5)*spannweite
		var y := basis + (hoehe-basis)*0.52
		var fw := minf(1.42,spannweite/anzahl*0.67)
		var fh := minf(1.48,(hoehe-basis)*0.65)
		_teil(ort,Vector3(x,y,0.165),Vector3(fw+0.17,fh+0.13,0.10),"#ede5d8")
		_teil(ort,Vector3(x,y,0.229),Vector3(fw,fh,0.055),"Fensterglas")
		_teil(ort,Vector3(x+fw*0.07,y,0.286),Vector3(0.045,fh,0.045),"#dfdbca")
		_teil(ort,Vector3(x,y-fh*0.5-0.07,0.240),Vector3(fw+0.24,0.07,0.24),"#b8afa0")
		if i % 6 in [1,5] and spannweite/anzahl-fw > 0.53:
			var ladenfarbe := "#71807a" if i%6 == 1 else "#927664"
			for seite: float in [-1.0,1.0]:
				var lx := x + seite*(fw*0.5+0.195)
				_teil(ort,Vector3(lx,y,0.186),Vector3(0.26,fh+0.11,0.056),ladenfarbe)
				for k in 6:
					_teil(ort,Vector3(lx,y+fh*(k-2.5)/6.6,0.225),Vector3(0.21,0.026,0.027),ladenfarbe)
		if (i+2*j)%5 == 0:
			_teil(ort,Vector3(x,y-fh*0.5-0.01,0.40),Vector3(fw*0.81,0.15,0.16),"#916951")
			for k in 3:
				_busche(ort*Vector3(x+(k-1)*fw*0.22,y-fh*0.5+0.055,0.41),fw*0.28,0.16+0.035*k,i+k)
		elif (i+j)%4 == 2:
			_teil(ort,Vector3(x,y+fh*0.33,0.288),Vector3(fw,fh*0.29,0.047),"#c1b6a0")



func _gartennetz(flaeche: SurfaceTool, material: Material) -> void:
	flaeche.set_material(material)
	var instanz := MeshInstance3D.new()
	instanz.mesh = flaeche.commit()
	instanz.visibility_range_end = 140.0
	add_child(instanz)


func _gartenpunkt(ort: Transform3D, x: float, z: float) -> Vector3:
	var p := ort * Vector3(x,0,z)
	p.y = _boden(Vector2(p.x,p.z))
	return p


func _wegsaum() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 75421
	for linie: Vector4 in [Vector4(191,1443,224,1551),Vector4(203,1620,228,1707),Vector4(53,1637,79,1720)]:
		var a := _dop(Vector2(linie.x,linie.y))
		var b := _dop(Vector2(linie.z,linie.w))
		var richtung := a.direction_to(b)
		var quer := Vector2(-richtung.y,richtung.x)
		for seite: float in [-1.0,1.0]:
			var s := rng.randf_range(0.4,1.0)
			while s < a.distance_to(b)-0.4:
				var ort := a + richtung*s + quer*seite*rng.randf_range(1.04,1.17)
				s += rng.randf_range(0.52,1.65)
				if not _hier(ort):
					continue
				var y := _boden(ort)
				if not is_finite(y):
					continue
				var mitte := Vector3(ort.x,y+0.007,ort.y)
				for j in 17:
					var winkel := rng.randf_range(0.0,TAU)
					var achse := Vector3(cos(winkel),0,sin(winkel))
					var fuss := mitte + achse*rng.randf_range(0.0,0.11)
					var blatt := Vector3(-achse.z,0,achse.x)*0.009
					var spitze := fuss + achse*rng.randf_range(0.015,0.057) + Vector3.UP*rng.randf_range(0.033,0.085)
					_dreieck(fuss-blatt,fuss+blatt,spitze,Color("#819456").lerp(Color("#afac6e"),rng.randf()))


func _vorgarten(ort: Transform3D, breite: float, tuer: float, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8831 + i * 379
	var stil := [0,2,1,4,3,1,0,3,4,2,3,0,1,2,4,1,3,0,2,1,4,2,0][i] as int
	var seite := -signf(tuer)
	var l := minf(tuer + seite * 0.72, seite * (breite * 0.5 - 0.16))
	var r := maxf(tuer + seite * 0.72, seite * (breite * 0.5 - 0.16))
	var tiefe := rng.randf_range(1.75,2.52)
	var mitte := (l + r) * 0.5
	# Bodengleiche Einzelplatten, wahlweise zweireihig oder mit größeren Grasfugen.
	var stein: String = ["#b4a892","#ab9582","#beb9a7","#a6a399","#b59a86"][stil]
	for j in (8 if i in [0,1,6,14,21] else 6):
		var p := _gartenpunkt(ort,tuer,0.63+j*0.41)
		if not is_finite(p.y) or absf(p.y-ort.origin.y) > 0.46:
			continue
		var boden := Transform3D(ort.basis,p)
		if i in [0,9,16]:
			# Kleinformatige Ziegel in versetzten Reihen, zum Gehweg leicht aufgeweitet.
			var w := 0.96+j*0.045
			for zeile in 2:
				var x := -w/2
				for k in 5:
					var feld := minf(w/4*(0.5 if k==0 and zeile==1 else 1.0),w/2-x)
					if feld>0.02:
						_teil(boden,Vector3(x+feld/2,0.017,(zeile-0.5)*0.203),Vector3(feld-0.009,0.030,0.193),"#ac8269" if (j+k)%3 else "#997c68")
					x += feld
		elif stil in [1,3]:
			for k: float in [-0.249,0.249]:
				_teil(boden,Vector3(k,0.017,0),Vector3(0.485,0.030,0.396),stein)
		else:
			_teil(boden,Vector3(0,0.017,0),Vector3(0.95,0.030,0.33 if stil==0 else 0.39),stein)
	# Das Beet folgt dem tatsächlichen Boden. Eine leicht geschwungene Vorderkante
	# lässt im Stauden- und Rosengarten kleine Rasenzungen zwischen den Gruppen.
	var links: Array[Vector3] = []
	for j in 7:
		var f := j / 6.0
		var x := lerpf(l,r,f)
		var rand := tiefe
		if stil in [0,4]:
			rand -= 0.38 * sin(f*PI) ** 2 + 0.13 * sin(f*TAU)
		var rechts: Array[Vector3] = []
		for k in 4:
			var p := _gartenpunkt(ort,x,lerpf(0.49,rand,k/3.0))
			p.y += 0.029
			rechts.append(p)
		if not links.is_empty():
			for k in 3:
				var ecken := [links[k],rechts[k],links[k+1],rechts[k+1]]
				if ecken.all(func(p: Vector3) -> bool: return is_finite(p.y) and absf(p.y-ort.origin.y)<0.6):
					for index: int in [0,1,2,1,3,2]:
						_beete.set_normal(Vector3.UP)
						_beete.set_color(Color.WHITE if stil==2 else Color.BLACK)
						_beete.set_uv(Vector2.ZERO)
						_beete.add_vertex(ecken[index])
					_hat_beet = true
		links = rechts
	var akzent: Color = [Color("#aa81c7"),Color("#b6c77a"),Color("#faf0ce"),Color("#d5e3bb"),Color("#dd8590")][stil]
	_gartendetails(ort,l,r,tiefe,i,rng)
	var gruppen := 6 if stil in [0,4] else 4
	for j in gruppen:
		var p := _gartenpunkt(ort,lerpf(l+0.20,r-0.20,(j+0.5)/gruppen),rng.randf_range(0.75,tiefe-0.54))
		if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.58:
			continue
		if stil == 3 or (stil == 2 and j % 2 == 0):
			var radius := rng.randf_range(0.56,0.83)
			_busche(p,radius,radius*(1.16 if stil==2 else 0.78),i+j)
		else:
			_staude(p, rng, akzent, rng.randf_range(0.26,0.45) * (1.35 if stil==4 else 1.0))
	if stil in [1,4]:
		var p := _gartenpunkt(ort,mitte,0.60 if stil==4 else tiefe)
		if is_finite(p.y) and absf(p.y-ort.origin.y)<0.55:
			var t := Transform3D(ort.basis,p)
			var h := 1.65 if stil==4 else 0.42
			for j in 7:
				_teil(t,Vector3((j-3)*(r-l)*0.13,h*0.50,0),Vector3(0.046,h,0.047),"#947654")
			for j in (5 if stil==4 else 2):
				_teil(t,Vector3(0,0.15+j*h*0.19,0.03),Vector3((r-l)*0.89,0.045,0.044),"#947654")
			if stil == 4:
				for ast in 3:
					var trieb := t * Vector3((ast-1)*(r-l)*0.18,0.07,0.075)
					for k in 9:
						var neben := t.basis.x * (rng.randf_range(-0.09,0.09)+(ast-1)*0.036)
						var oben := trieb + neben + Vector3.UP*rng.randf_range(0.14,0.20)
						_gruener_trieb(trieb,oben,t.basis.x,rng)
						if k%3 == 2:
							_bluete(oben,rng,akzent,0.065)
						trieb = oben


func _gartendetails(ort: Transform3D,l: float,r: float,tiefe: float,i: int,rng: RandomNumberGenerator) -> void:
	var mitte := (l+r)/2.0
	var p := _gartenpunkt(ort,mitte,tiefe+0.25)
	if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.46:
		return
	var t := Transform3D(ort.basis,p)
	var breite := minf(1.55,r-l-0.18)
	if i in [0,6,15,22]:
		# Kiesbett mit niedriger, zweilagiger Natursteinfassung.
		for lage in 2:
			var x := -breite*0.5
			while x<breite*0.5-0.03:
				var stein := minf(rng.randf_range(0.28,0.52),breite*0.5-x)
				_teil(t,Vector3(x+stein/2,0.085+0.15*lage,0),Vector3(stein-0.012,0.15,0.26-0.025*lage),"#a99981" if rng.randf()>0.45 else "#b8ab93")
				x += stein
	elif i in [2,8,11,17]:
		# Bohlen und Eckpfosten um einen gefüllten Kräuterkasten.
		for lage in 3:
			for z: float in [-0.23,0.23]:
				_teil(t,Vector3(0,0.07+lage*0.125,z),Vector3(breite,0.118,0.055),"#987354")
			for x: float in [-0.5,0.5]:
				_teil(t,Vector3(x*breite,0.07+lage*0.125,0),Vector3(0.056,0.118,0.51),"#856549")
		_teil(t,Vector3(0,0.32,0),Vector3(breite-0.05,0.065,0.40),"#66513a")
		for k in 4:
			_staude(t*Vector3((k-1.5)*breite/4.3,0.35,0),rng,Color("#aa99af"),0.20+k%2*0.055)
	elif i in [1,3,10,14,19]:
		for k in 2:
			var f := 0.78 if k==0 else 1.0
			var topf := t*Vector3((k-0.5)*0.60,0,k*0.07)
			var ton := Color("#b17c5c") if k==0 else Color("#956e53")
			for seg in 12:
				var a := Vector3(cos(seg*TAU/12),0,sin(seg*TAU/12))
				var b := Vector3(cos((seg+1)*TAU/12),0,sin((seg+1)*TAU/12))
				var oben := topf+Vector3.UP*0.37*f
				var boden_a := topf+a*0.155*f
				var boden_b := topf+b*0.155*f
				_dreieck(boden_a,boden_b,oben+a*0.24*f,ton)
				_dreieck(boden_b,oben+b*0.24*f,oben+a*0.24*f,ton)
				_dreieck(oben,oben+a*0.24*f,oben+b*0.24*f,Color("#544737"))
			_staude(topf+Vector3.UP*0.365*f,rng,Color("#df9996") if k==0 else Color("#d4c5e1"),0.31*f)
	elif i in [4,12,18,21]:
		# Sitzbank aus Latten mit zwei gemauerten Füßen, zum Hof gewandt.
		for x: float in [-0.39,0.39]:
			_teil(t,Vector3(x*breite,0.195,0),Vector3(0.21,0.39,0.38),"#9b9487")
		for k in 4:
			_teil(t,Vector3(0,0.418,(k-1.5)*0.108),Vector3(breite,0.06,0.098),"#9b795b")


func _gruener_trieb(a: Vector3,b: Vector3,rechts: Vector3,rng: RandomNumberGenerator) -> void:
	_dreieck(a-rechts*0.012,a+rechts*0.012,b,Color("#6b7947"))
	for seite: float in [-1.0,1.0]:
		var blatt := b + rechts*seite*rng.randf_range(0.07,0.12)
		_dreieck(b,blatt+Vector3.DOWN*0.038,blatt+rechts*seite*0.055+Vector3.UP*0.015,Color("#79915c"))
		_dreieck(b,blatt+rechts*seite*0.055+Vector3.UP*0.015,blatt+Vector3.UP*0.03,Color("#92a46b"))


func _bluete(p: Vector3,rng: RandomNumberGenerator,farbe: Color,radius: float) -> void:
	var phi := rng.randf_range(0.0,TAU)
	for j in 5:
		var dir := Vector3(cos(phi+j*TAU/5),0,sin(phi+j*TAU/5))
		var a := p + dir*radius + Vector3.UP*radius*0.26
		var seite := Vector3(-dir.z,0,dir.x)*radius*0.38
		_dreieck(p,a+seite,a-seite,farbe.lightened(0.08*(j%3)))
	_dreieck(p+Vector3.RIGHT*radius*0.24,p+Vector3.BACK*radius*0.20,p+Vector3.UP*radius*0.34,Color("#d7ae58"))


func _staude(p: Vector3, rng: RandomNumberGenerator, farbe: Color, hoehe: float) -> void:
	# Spitz zulaufende Blätter und Blütenrispen in versetztem Wuchs.
	for j in 22:
		var phi := rng.randf_range(0.0,TAU)
		var achse := Vector3(cos(phi),0,sin(phi))
		var quer := Vector3(-achse.z,0,achse.x)
		var fuss := p + achse * rng.randf_range(0.01,0.12)
		var knick := fuss + achse * 0.075 + Vector3.UP * hoehe * 0.45
		var spitze := fuss + achse * rng.randf_range(0.14,0.28) + Vector3.UP * hoehe * rng.randf_range(0.34,0.79)
		var gruen := Color("#63804b").lerp(Color("#96a86a"),rng.randf())
		_dreieck(fuss,knick-quer*0.029,spitze,gruen)
		_dreieck(fuss,spitze,knick+quer*0.029,gruen.darkened(0.13))
		if j%3 == 0:
			var kopf := spitze + Vector3.UP * hoehe * rng.randf_range(0.32,0.75)
			_gruener_trieb(knick,kopf,quer,rng)
			_bluete(kopf,rng,farbe,rng.randf_range(0.035,0.057))


func _dreieck(a: Vector3,b: Vector3,c: Vector3,farbe: Color) -> void:
	for p: Vector3 in [a,b,c]:
		_stauden.set_color(farbe.srgb_to_linear())
		_stauden.set_normal(Vector3.UP)
		_stauden.add_vertex(p)
	_hat_stauden = true


func _dachmodule() -> void:
	# Dunkle Felder im Luftbild. Nur auf getroffenen Dachschrägen aufsetzen.
	for raster: Vector2 in [Vector2(227,1454),Vector2(251,1496),Vector2(267,1519),
			Vector2(183,1631),Vector2(196,1656),Vector2(89,1686),Vector2(317,1602)]:
		var punkt := _dop(raster)
		if not _hier(punkt):
			continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(punkt.x, 53, punkt.y), Vector3(punkt.x, 32, punkt.y), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if normal.y < 0.55 or normal.y > 0.96:
			continue
		var traufe := Vector3.UP.cross(normal).normalized()
		var t := Transform3D(Basis(traufe,normal,traufe.cross(normal)),hit["position"]+normal*0.11)
		for j in 3:
			var x := (j-1)*0.94
			_teil(t,Vector3(x,0.0,0.0),Vector3(0.93,0.047,1.59),"#777e7d")
			_teil(t,Vector3(x,0.031,0.0),Vector3(0.89,0.024,1.54),"#334654")
			_teil(t,Vector3(x,0.046,0.0),Vector3(0.88,0.006,0.016),"#71787a")



func _busche(pos: Vector3, breit: float, hoch: float, i: int) -> void:
	if _strauch == null:
		return
	var box := _strauch.get_aabb()
	var skal := Vector3(breit / box.size.x, hoch / box.size.y, breit / box.size.z)
	var basis := Basis(Vector3.UP, i * 1.73).scaled_local(skal)
	var bodenmitte := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	_laub.append(Transform3D(basis, pos - basis * bodenmitte))


func _teil(t: Transform3D, p: Vector3, groesse: Vector3, farbe: String) -> void:
	if not _gruppen.has(farbe):
		var teile: Array[Transform3D] = []
		_gruppen[farbe] = teile
	_gruppen[farbe].append(t * Transform3D(Basis.from_scale(groesse), p))
