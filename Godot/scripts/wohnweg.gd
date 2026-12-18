extends RefCounted
## Bgm.-Dr.-Hartmann-Straße. Koordinaten der äußeren Knickseiten in S_N4_N1.
## Mitte, beide Asphaltenden, beide Gehwegränder. Die Innenseiten überlappen bereits.
const KNICKE := [
	[Vector3(-1704.10,27.44,-19.10), Vector3(-1702.96,27.43,-16.43), Vector3(-1702.33,27.43,-16.80), Vector3(-1702.25,27.52,-14.78), Vector3(-1701.23,27.51,-15.38)],
	[Vector3(-1696.70,27.37,-24.80), Vector3(-1698.47,27.43,-27.10), Vector3(-1697.45,27.42,-27.60), Vector3(-1699.57,27.52,-28.52), Vector3(-1697.92,27.50,-29.34)],
	[Vector3(-1683.70,27.40,-28.30), Vector3(-1684.45,27.43,-31.10), Vector3(-1683.83,27.43,-31.20), Vector3(-1684.92,27.57,-32.84), Vector3(-1683.92,27.58,-32.99)],
	[Vector3(-1679.40,27.39,-28.50), Vector3(-1679.27,27.40,-25.60), Vector3(-1678.68,27.39,-25.69), Vector3(-1679.18,27.49,-23.81), Vector3(-1678.23,27.49,-23.95)],
	[Vector3(-1652.60,27.42,-35.40), Vector3(-1653.32,27.49,-38.21), Vector3(-1651.77,27.47,-38.18), Vector3(-1653.77,27.60,-39.95), Vector3(-1651.26,27.58,-39.90)],
	[Vector3(-1643.20,27.35,-32.60), Vector3(-1644.03,27.33,-29.82), Vector3(-1642.58,27.33,-29.77), Vector3(-1644.54,27.47,-28.10), Vector3(-1642.19,27.46,-28.01)]
]
const ACHSE := [Vector2(-1738.9,-8.9),Vector2(-1733.7,-10.2),Vector2(-1707.6,-17.6),
	Vector2(-1704.1,-19.1),Vector2(-1696.7,-24.8),Vector2(-1683.7,-28.3),Vector2(-1679.4,-28.5),
	Vector2(-1652.6,-35.4),Vector2(-1643.2,-32.6),Vector2(-1618.7,-38.0)]

static func befestigt(p: Vector2) -> bool:
	for i in range(1,ACHSE.size()):
		var a: Vector2 = ACHSE[i-1]
		var b: Vector2 = ACHSE[i]
		if p.x < a.x-4.76 or p.x > b.x+4.76:
			continue
		if Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p) < 4.76*4.76:
			return true
	return false


func baue(sektor: Node3D, asphalt: Material, gehweg: Material) -> void:
	var strasse := SurfaceTool.new()
	var weg := SurfaceTool.new()
	var kollision := PackedVector3Array()
	strasse.begin(Mesh.PRIMITIVE_TRIANGLES)
	weg.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in KNICKE:
		var a: Vector3 = e[1]
		var b: Vector3 = e[2]
		var links := a + Vector3.UP*0.10
		var rechts := b + Vector3.UP*0.10
		_dreieck(strasse,kollision,e[0],a,b,Vector3.UP)
		var innen := ((e[0] as Vector3)-(a+b)*0.5).slide(Vector3.UP).normalized()
		_dreieck(weg,kollision,a,b,rechts,innen)
		_dreieck(weg,kollision,a,rechts,links,innen)
		_dreieck(weg,kollision,links,rechts,e[4],Vector3.UP)
		_dreieck(weg,kollision,links,e[4],e[3],Vector3.UP)
		# Helle Granitkante, mit schmalen Stoßfugen zwischen den Steinen.
		var anzahl := maxi(1,roundi(a.distance_to(b)/0.65))
		for j in anzahl:
			var ort := links.lerp(rechts,(j+0.5)/anzahl)-innen*0.064-Vector3.UP*0.044
			var richtung := (b-a).normalized()
			var seite := richtung.cross(Vector3.UP).normalized()
			var basis := Basis(richtung,seite.cross(richtung),seite)
			_teil(Transform3D(basis,ort),Vector3.ZERO,Vector3(a.distance_to(b)/anzahl-0.008,0.134,0.16),"b5afa3")
	_flaeche(sektor,strasse,asphalt)
	_flaeche(sektor,weg,gehweg)
	var boden := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var netz := ConcavePolygonShape3D.new()
	netz.set_faces(kollision)
	form.shape = netz
	boden.add_child(form)
	sektor.add_child(boden)
	_garagen(sektor)


func _dreieck(st: SurfaceTool, punkte: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var n := (c-a).cross(b-a).normalized()
	var drehen := n.dot(normal)<0
	st.set_normal(-n if drehen else n)
	for p: Vector3 in ([a,c,b] if drehen else [a,b,c]):
		st.add_vertex(p)
		punkte.append(p)


func _flaeche(sektor: Node3D, st: SurfaceTool, material: Material) -> void:
	var teil := MeshInstance3D.new()
	teil.mesh = st.commit()
	teil.material_override = material
	teil.set_instance_shader_parameter("garagenhof",true)
	teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sektor.add_child(teil)


var _lagen: Array[Transform3D] = []
var _farben: Array[Color] = []

func _teil(t: Transform3D, p: Vector3, masse: Vector3, ton: String) -> void:
	_lagen.append(t*Transform3D(Basis.from_scale(masse),p))
	_farben.append(Color(ton).srgb_to_linear())


# Nur freie Stirn- und Seitenwände der LoD2-Garagen. Lokale +Z zeigt nach außen.
func _garagen(sektor: Node3D) -> void:
	_wand(Vector2(-1729.063,-21.528),Vector2(-1727.528,-15.799),27.52,30.14,"dad9d0",true)
	_wand(Vector2(-1677.688,-23.127),Vector2(-1675.876,-17.625),27.38,29.97,"d7c9b4",false)
	_wand(Vector2(-1664.451,-27.391),Vector2(-1662.720,-21.988),27.34,30.01,"cccac0",true)
	_wand(Vector2(-1656.075,-29.715),Vector2(-1654.283,-24.212),27.36,29.92,"e2ded1",false)
	_wand(Vector2(-1643.745,-27.889),Vector2(-1642.226,-23.241),27.29,29.93,"c4b7a5",false)
	_wand(Vector2(-1627.529,-32.441),Vector2(-1625.739,-26.938),27.22,29.99,"d8d9cf",true)
	# Bleche und Putzlaibungen auf der gegenüberliegenden Torreihe.
	_torrahmen(Vector2(-1638.388,-29.548),Vector2(-1643.745,-27.889),27.38,29.93)
	_torrahmen(Vector2(-1633.031,-31.173),Vector2(-1638.325,-29.450),27.35,30.41)
	_torrahmen(Vector2(-1621.918,-34.285),Vector2(-1627.529,-32.441),27.28,29.99)
	# Sockel am Übergang zur ersten Torschwelle.
	var r := Vector2(0.96815,-0.25039)
	var ecke := Transform3D(Basis(Vector3.UP,-r.angle()),Vector3(-1645.58,27.48,-36.98))
	_teil(ecke,Vector3(-0.16,0.014,-2.7),Vector3(0.095,0.24,5.48),"9d9d92")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = _lagen.size()
	for i in _lagen.size():
		mm.set_instance_transform(i,_lagen[i])
		mm.set_instance_color(i,_farben[i])
	var details := MultiMeshInstance3D.new()
	details.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/garagenputz.gdshader")
	mat.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
	details.material_override = mat
	details.visibility_range_end = 210.0
	sektor.add_child(details)


func _wand(a: Vector2,b: Vector2,unten: float,oben: float,ton: String,holz: bool) -> void:
	var t := Transform3D(Basis(Vector3.UP,-a.direction_to(b).angle()),Vector3(a.x,unten,a.y))
	var h := oben-unten
	var l := a.distance_to(b)
	_teil(t,Vector3(l/2,h/2,0.013),Vector3(l,h,0.04),ton)
	_teil(t,Vector3(l/2,0.115,0.038),Vector3(l,0.37,0.043),"88877e")
	_teil(t,Vector3(l/2,h-0.025,0.01),Vector3(l+0.05,0.092,0.20),"838783")
	_teil(t,Vector3(l/2,h-0.075,0.102),Vector3(l+0.05,0.014,0.032),"545753")
	if holz:
		var n := roundi(l/0.145)
		for j in n:
			var lack := "ecebe2" if j%7!=3 else "e2e2da"
			_teil(t,Vector3((j+0.5)*l/n,(h+0.23)/2,0.046),Vector3(l/n-0.006,h-0.39,0.036),lack)
	else:
		_teil(t,Vector3(l/2,0.315,0.047),Vector3(l,0.032,0.035),"aea695")
	# Lüftungsgitter mit Wetterschenkeln und eingefasstes Regenfallrohr.
	var x := l-0.78 if holz else 0.95
	_teil(t,Vector3(x,h-0.49,0.071),Vector3(0.49,0.24,0.035),"434641")
	for j in 6:
		_teil(t,Vector3(x,h-0.58+j*0.036,0.096),Vector3(0.5,0.016,0.05),"9b9e94")
	var rohr := 0.21 if holz else l-0.22
	_teil(t,Vector3(rohr,h/2,0.108),Vector3(0.079,h-0.04,0.083),"929792")
	for y: float in [0.39,h-0.32]:
		_teil(t,Vector3(rohr,y,0.099),Vector3(0.10,0.033,0.125),"5b635f")


func _torrahmen(a: Vector2,b: Vector2,unten: float,oben: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,-a.direction_to(b).angle()),Vector3(a.x,unten,a.y))
	var h := oben-unten
	var l := a.distance_to(b)
	_teil(t,Vector3(l/2,h-0.02,0.03),Vector3(l+0.03,0.105,0.19),"a2a7a5")
	_teil(t,Vector3(l/2,h-0.09,0.08),Vector3(l,0.036,0.084),"60645f")
	for x: float in [0.12,l-0.12]:
		_teil(t,Vector3(x,h*0.5,0.027),Vector3(0.21,h-0.14,0.067),"d6d2c7")
		_teil(t,Vector3(x,0.103,0.04),Vector3(0.22,0.32,0.075),"82827a")
