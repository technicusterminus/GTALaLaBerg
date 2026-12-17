extends RefCounted
## Firstkanten mit zwei gleich geneigten Dachhälften aus den Sektor-Netzen.
## Jeweils Startpunkt, Endpunkt in XZ und Höhenverlust pro horizontalem Meter.
const FIRSTE := {
	Vector2i(-1,0): [
		[Vector3(-315.76,21.58,328.82),Vector2(-306.59,324.47),0.53],
		[Vector3(-318.16,15.12,384.88),Vector2(-304.26,379.31),0.676],
		[Vector3(-338.46,20.35,339.59),Vector2(-331.68,336.36),0.545],
		[Vector3(-331.68,20.35,336.36),Vector2(-324.85,333.12),0.545],
		[Vector3(-321.34,20.35,331.46),Vector2(-315.76,328.82),0.563],
		[Vector3(-276.64,24.06,270.77),Vector2(-266.31,265.78),1.245],
		[Vector3(-262.6,24.06,261.1),Vector2(-257.83,265.28),1.248],
		[Vector3(-275.57,21.36,242.56),Vector2(-263.81,251.83),0.749],
		[Vector3(-256.92,16.06,361.58),Vector2(-249.11,374.89),0.586],
		[Vector3(-377.07,17.45,361.88),Vector2(-372.88,369.66),1.178],
		[Vector3(-274.2,12.75,339.86),Vector2(-265.66,332.04),0.509],
		[Vector3(-306.58,20.15,324.49),Vector2(-292.3,317.65),0.551],
	],
	Vector2i(-2,2): [
		[Vector3(-706.01,34.63,1146.57),Vector2(-699.55,1146.75),0.744],
		[Vector3(-699.55,34.6,1146.75),Vector2(-693.09,1146.92),0.75],
		[Vector3(-707.78,40.66,1019.83),Vector2(-706.58,1030.79),0.952],
	],
	Vector2i(-3,0): [
		[Vector3(-1462.45,37.42,235.93),Vector2(-1448.74,232.9),0.662],
		[Vector3(-1448.74,38.19,232.9),Vector2(-1433.77,229.58),0.646],
		[Vector3(-1447.15,40.45,280.16),Vector2(-1433.23,272.49),0.682],
		[Vector3(-1433.23,39.86,272.49),Vector2(-1418.77,264.51),0.691],
		[Vector3(-1402.91,38.87,212.4),Vector2(-1399.35,229.04),0.687],
		[Vector3(-1290.27,31.6,102.18),Vector2(-1275.94,94.42),1.224],
		[Vector3(-1279.18,31.95,122.63),Vector2(-1270.02,117.56),1.254],
		[Vector3(-1305.16,31.99,75.5),Vector2(-1296.37,70.63),1.246],
		[Vector3(-1461.75,35.89,111.54),Vector2(-1441.94,107.27),0.677],
		[Vector3(-1441.95,36.55,107.24),Vector2(-1428.33,104.31),0.688],
		[Vector3(-1367.96,40.45,247.47),Vector2(-1353.62,243.3),0.673],
		[Vector3(-1276.05,35.39,270.46),Vector2(-1266.75,287.23),0.584],
		[Vector3(-1263.55,33.23,209.36),Vector2(-1254.44,204.33),0.654],
		[Vector3(-1289.51,33.76,195.49),Vector2(-1280.09,190.32),0.664],
		[Vector3(-1280.09,34.08,190.32),Vector2(-1266.35,182.75),0.684],
		[Vector3(-1348.46,36.11,145.88),Vector2(-1339.24,162.66),0.675],
		[Vector3(-1328.2,36.22,176.95),Vector2(-1314.09,164.46),0.681],
		[Vector3(-1289.6,33.8,151.03),Vector2(-1279.92,168.52),0.694],
		[Vector3(-1266.73,32.48,145.22),Vector2(-1250.52,136.24),1.223],
		[Vector3(-1369.44,35.75,108.33),Vector2(-1360.12,125.01),0.639],
		[Vector3(-1330.22,34.52,77.44),Vector2(-1320.52,95),0.674],
		[Vector3(-1389.78,35.41,71.93),Vector2(-1380.5,88.53),0.678],
		[Vector3(-1334.19,36.06,127.95),Vector2(-1320.22,115.29),0.675],
		[Vector3(-1309.86,35.29,114.29),Vector2(-1300.2,131.76),0.679],
		[Vector3(-1396.63,40.38,255.81),Vector2(-1382.27,251.62),0.668],
		[Vector3(-1382.26,40.46,251.64),Vector2(-1367.97,247.46),0.677],
		[Vector3(-1286.37,28.46,89.76),Vector2(-1279.57,86.03),0.733],
	],
	Vector2i(0,-1): [
		[Vector3(92.95,35.08,-33.33),Vector2(102.36,-30.86),1.278],
		[Vector3(95.7,35.24,-9.41),Vector2(101.37,-15.65),1.01],
		[Vector3(131.15,50.72,-29.15),Vector2(135.58,-41.79),1.05],
		[Vector3(67.31,30.72,-2.44),Vector2(72.59,2.45),1.356],
		[Vector3(128.42,56.37,-19.25),Vector2(131.44,-29.06),1.116],
	],
	Vector2i(0,0): [
		[Vector3(105.89,36.16,64.45),Vector2(116.48,54.28),1.312],
		[Vector3(80.71,35.49,21.46),Vector2(90.33,13.86),1.311],
		[Vector3(117.66,36.2,20.3),Vector2(124.1,24.84),1.032],
		[Vector3(95.67,34.47,38.92),Vector2(105.74,26.35),1.225],
		[Vector3(124.03,35.86,24.92),Vector2(129,28.82),0.927],
		[Vector3(148.9,40.56,67.85),Vector2(151.91,74.43),1.31],
		[Vector3(103.04,33.33,44.03),Vector2(111.55,30.99),0.959],
		[Vector3(111.22,34.51,45.38),Vector2(118.1,35.24),1.139],
		[Vector3(153.86,50.26,47.41),Vector2(160.68,57.1),0.849],
		[Vector3(139.1,41.15,35.5),Vector2(144.11,40.26),1.034],
		[Vector3(144.11,41.15,40.26),Vector2(151.97,35.88),0.867],
		[Vector3(119.76,34.46,47.87),Vector2(125.94,39.93),0.629],
	],
}

var teile: Array[Transform3D] = []
var farben: Array[Color] = []
var front: Transform3D

func _brett(p: Vector3, masse: Vector3, ton: String, winkel := 0.0) -> void:
	teile.append(front * Transform3D(Basis(Vector3.RIGHT,winkel)*Basis.from_scale(masse),p))
	farben.append(Color(ton).srgb_to_linear())


func stelle(sektor: Node3D, k: Vector2i) -> void:
	if not FIRSTE.has(k):
		return
	var zufall := RandomNumberGenerator.new()
	for first: Array in FIRSTE[k]:
		var a: Vector3 = first[0]
		var ende: Vector2 = first[1]
		var b := Vector3(ende.x,a.y,ende.y)
		var x := a.direction_to(b)
		front = Transform3D(Basis(x,Vector3.UP,x.cross(Vector3.UP)),a.lerp(b,0.5))
		var lang := a.distance_to(b)
		var steigung: float = first[2]
		zufall.seed = hash(a)
		var ziegel: String = ["#96452e","#a75839","#914533"][zufall.randi_range(0,2)]
		_brett(Vector3.ZERO,Vector3(lang,0.15,0.19),ziegel)
		var seite := 1.0 if zufall.randf()<0.5 else -1.0
		if zufall.randf()<0.54:
			var ort := Vector3(lang*0.22,0.0,seite*0.64)
			var putz: String = ["#c8b79c","#ad755c","#857c70"][zufall.randi_range(0,2)]
			_brett(ort-Vector3.UP*0.34,Vector3(0.66,2.26,0.56),putz)
			_brett(ort+Vector3.UP*0.81,Vector3(0.78,0.11,0.68),"#554b45")
			for i in 2:
				_brett(ort+Vector3((i-0.5)*0.33,0.96,0),Vector3(0.23,0.23,0.26),ziegel)
		var anzahl := 2 if lang>10 else 1
		for j in anzahl:
			var mitte := Vector3((j-(anzahl-1)*0.5)*1.25-0.12*lang,-steigung*1.58,-seite*1.58)
			var winkel := -seite*atan(steigung)
			var normal := Vector3.UP.rotated(Vector3.RIGHT,winkel)
			_brett(mitte+normal*0.025,Vector3(1.04,0.15,1.49),"#584c47",winkel)
			_brett(mitte+normal*0.106,Vector3(0.87,0.035,1.32),"#648196",winkel)
			_brett(mitte+normal*0.135,Vector3(0.92,0.03,0.05),"#b9bbb4",winkel)
	if k == Vector2i(-3,0):
		_giebel(sektor)
	_gruppe(sektor)


func _giebel(sektor: Node3D) -> void:
	# Vorderkanten der sechs Zwerchgiebel (Sockel_333 und Sockel_433).
	var haut := MultiMesh.new()
	haut.transform_format = MultiMesh.TRANSFORM_3D
	haut.mesh = BoxMesh.new()
	haut.instance_count = 12
	var hoehen := [39.53,39.57,39.23,39.93,39.83,39.60]
	for i in 6:
		var zeile: Array = preload("res://scripts/wohnzeilen.gd").ZEILEN[Vector2i(-3,0)][i >> 1]
		var a: Vector3 = zeile[0]
		var ende: Vector2 = zeile[1]
		var b := Vector3(ende.x,a.y,ende.y)
		var x := b.direction_to(a)
		var ort := a.lerp(b,0.25 if i%2==0 else 0.75)
		ort.y = zeile[2]
		front = Transform3D(Basis(x,Vector3.UP,x.cross(Vector3.UP)),ort)
		var h: float = hoehen[i]-ort.y
		var halb := a.distance_to(b)*0.25+0.31
		for seite in [-1,1]:
			var winkel: float = -seite*atan(h/halb)
			var mitte := Vector3(seite*halb*0.5,h*0.5+0.09,-3.87)
			var laenge := Vector2(halb,h).length()+0.09
			var drehung := Basis(Vector3.BACK,winkel)
			# Dachhaut und Ortgang verlaufen bis in die Hauptdachfläche.
			haut.set_instance_transform(i*2+(1 if seite>0 else 0),front*Transform3D(
				drehung*Basis.from_scale(Vector3(laenge,0.16,8.9)),mitte))
			teile.append(front*Transform3D(drehung*Basis.from_scale(Vector3(laenge,0.22,0.12)),mitte+Vector3.BACK*4.47))
			farben.append(Color("#ddd4be").srgb_to_linear())
			var fenster := Vector3(seite*0.72,0.94,0.36)
			_brett(fenster,Vector3(1.00,1.25,0.14),"#eee6d6")
			_brett(fenster+Vector3.BACK*0.08,Vector3(0.84,1.09,0.06),"#536674")
			_brett(fenster+Vector3.BACK*0.12,Vector3(0.05,1.1,0.04),"#e6dbbf")
			_brett(fenster+Vector3(0,-0.61,0.12),Vector3(1.16,0.09,0.26),"#b5ada0")
		_brett(Vector3(0,h+0.17,-3.84),Vector3(0.19,0.15,8.99),"#af5f44")
	var ziegel := StandardMaterial3D.new()
	ziegel.albedo_texture = preload("res://daten/texturen/T_Ziegel_D.png")
	ziegel.normal_enabled = true
	ziegel.normal_texture = preload("res://daten/texturen/T_Ziegel_N.png")
	ziegel.normal_scale = 0.45
	ziegel.albedo_color = Color(1.23,0.85,0.74)
	ziegel.uv1_scale = Vector3(4.1,5.4,1.0)
	ziegel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ziegel.roughness = 0.84
	var dach := MultiMeshInstance3D.new()
	dach.multimesh = haut
	dach.material_override = ziegel
	dach.visibility_range_end = 287
	sektor.add_child(dach)


func _gruppe(sektor: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = teile.size()
	for j in teile.size():
		mm.set_instance_transform(j,teile[j])
		mm.set_instance_color(j,farben[j])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.76
	var gruppe := MultiMeshInstance3D.new()
	gruppe.multimesh = mm
	gruppe.material_override = mat
	gruppe.visibility_range_end = 287
	gruppe.visibility_range_end_margin = 12
	sektor.add_child(gruppe)
	teile.clear()
	farben.clear()
