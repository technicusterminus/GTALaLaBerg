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


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _frames < 3:
		return
	set_physics_process(false)
	_strauch = Moebel.modell("Strauch")
	for i in FRONTEN.size():
		_eingang(FRONTEN[i], i)
	for i in GEHOELZ.size():
		var p := _dop(GEHOELZ[i])
		if _hier(p):
			var y := _boden(p)
			if is_finite(y):
				_busche(Vector3(p.x, y, p.y), 1.5 + i % 3 * 0.35, 1.4 + i % 4 * 0.28, i)
	_dachmodule()
	for farbe: String in _gruppen:
		_modell._sammelnetz(self, _gruppen[farbe], Brueckenmodell._material(farbe))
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
	print("LALABERG_FRIEDA sektor=", sektor, " Eingaenge=", fronten)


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
	var putz: String = ["#ddd2bd","#dbd3be","#d2c0a6","#e0d9c8","#c9c7b9"][i % 5]
	var tuer := -breite * (0.22 if i % 3 else -0.21)
	var fenster := -tuer * 0.84
	_teil(ort,Vector3(0,1.33,0.065),Vector3(breite-0.07,3.03,0.14),putz)
	_teil(ort,Vector3(0,0.20,0.13),Vector3(breite-0.07,0.42,0.14),"#a69d8c")
	_teil(ort,Vector3(tuer,1.05,0.18),Vector3(1.04,2.13,0.17),"#625e54")
	_teil(ort,Vector3(tuer,1.04,0.275),Vector3(0.89,2.04,0.05),farbe)
	_teil(ort,Vector3(tuer-0.13,1.44,0.31),Vector3(0.30,0.65,0.03),"#687c79")
	_teil(ort,Vector3(tuer+0.31,1.04,0.326),Vector3(0.03,0.22,0.045),"#c8ba97")
	_teil(ort,Vector3(tuer,2.27,0.46),Vector3(1.45+i%2*0.21,0.11,0.89),farbe)
	var fw := clampf(breite * 0.30, 0.91, 1.80)
	_teil(ort,Vector3(fenster,1.59,0.18),Vector3(fw,1.24,0.12),"#ede4cf")
	_teil(ort,Vector3(fenster,1.59,0.257),Vector3(fw-0.13,1.10,0.05),"#667b7b")
	_teil(ort,Vector3(fenster+fw*0.12,1.59,0.301),Vector3(0.052,1.14,0.045),"#dbd7c7")
	_teil(ort,Vector3(fenster,0.94,0.31),Vector3(fw+0.14,0.08,0.35),"#bcb4a4")
	if i % 3 == 0:
		_teil(ort,Vector3(fenster,1.99,0.30),Vector3(fw-0.10,0.26,0.063),"#c3b59c")
	_teil(ort,Vector3(tuer+0.68,1.12,0.26),Vector3(0.24,0.27,0.13),"#565e5b")
	for j in 3:
		var pf := ort * Vector3(tuer, 0, 0.67 + j * 0.40)
		var py := _boden(Vector2(pf.x,pf.z))
		if is_finite(py) and absf(py-fuss) < 0.45:
			_teil(Transform3D(achse,Vector3(pf.x,py,pf.z)),Vector3(0,0.012,0),
					Vector3(1.05,0.024,0.392),"#b8ac95")
	for j in 3:
		var p := ort * Vector3(fenster+(j-1)*0.48,0,0.86 + 0.08*(j%2))
		var py := _boden(Vector2(p.x,p.z))
		if is_finite(py) and absf(py-fuss) < 0.65:
			_busche(Vector3(p.x,py,p.z),0.56+j*0.08,0.54+0.11*((i+j)%4),i+j)
	if i % 3 != 0:
		var zaun := ort * Transform3D(Basis.IDENTITY,Vector3(fenster,0,1.62))
		var y := _boden(Vector2(zaun.origin.x,zaun.origin.z))
		if is_finite(y) and absf(y-fuss) < 0.45:
			zaun.origin.y = y
			for j in 7:
				_teil(zaun,Vector3((j-3)*0.18,0.29,0),Vector3(0.077,0.54,0.048),"#886c50")
			_teil(zaun,Vector3(0,0.36,0.034),Vector3(1.19,0.07,0.055),"#77624f")
	_obergeschoss(ort,breite,putz,i)
	fronten += 1


func _obergeschoss(ort: Transform3D, breite: float, putz: String, i: int) -> void:
	var innen := ort * Vector3(0,0,-0.42)
	var dach := _boden(Vector2(innen.x,innen.z))
	if not is_finite(dach):
		return
	var hoehe := clampf(dach - ort.origin.y - 0.43, 3.0, 6.18)
	if hoehe < 4.75:
		return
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
		_teil(ort,Vector3(x,y,0.229),Vector3(fw,fh,0.055),"#66797e" if (i+j)%3 else "#536a70")
		if (i+j)%3 == 1:
			_teil(ort,Vector3(x-fw*0.33,y,0.264),Vector3(fw*0.28,fh-0.04,0.009),"#aca997")
		_teil(ort,Vector3(x+fw*0.07,y,0.286),Vector3(0.045,fh,0.045),"#dfdbca")
		_teil(ort,Vector3(x,y-fh*0.5-0.07,0.240),Vector3(fw+0.24,0.07,0.24),"#b8afa0")
		if (i+2*j)%5 == 0:
			_teil(ort,Vector3(x,y-fh*0.5-0.01,0.40),Vector3(fw*0.81,0.15,0.16),"#916951")
			for k in 3:
				_busche(ort*Vector3(x+(k-1)*fw*0.22,y-fh*0.5+0.055,0.41),fw*0.28,0.16+0.035*k,i+k)
		elif (i+j)%4 == 2:
			_teil(ort,Vector3(x,y+fh*0.33,0.288),Vector3(fw,fh*0.29,0.047),"#c1b6a0")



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
