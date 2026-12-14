extends RefCounted
## Wandanfang (UV Null), Wandende, Traufe, Fensterachsen, Etagen, Lack,
## optional die Mitte der Türschwelle in lokalen Wandkoordinaten.
## Die Unterkante der exportierten Wall-Flächen liegt bei UV.y = -3/16.
const ZEILEN := {
	Vector2i(-4,1): [
		[Vector3(-1571.0,28.68,514.4),Vector2(-1567.8,527.4),37.13,5,2,2,Vector2(-2.22,0.97)],
		[Vector3(-1546.8,28.72,568.6),Vector2(-1542.9,581.7),37.25,5,2,3,Vector2(-1.1,1.05)],
		[Vector3(-1519.9,28.71,578.4),Vector2(-1523.8,566.6),37.24,5,2,0,Vector2(2.71,1.05)],
		[Vector3(-1562.3,28.63,533.8),Vector2(-1559.1,546.8),37.12,5,2,1],
	],
	Vector2i(-4,0): [
		[Vector3(-1596.1,28.63,437.8),Vector2(-1591.1,452.1),37.04,6,2,2,Vector2(1.06,0.93)],
		[Vector3(-1611.6,27.99,379.7),Vector2(-1607.4,392.5),36.53,5,2,3,Vector2(2.66,1.06)],
		[Vector3(-1588.1,28.38,457.7),Vector2(-1583.1,471.9),36.95,6,2,0,Vector2(-3.12,1.09)],
		[Vector3(-1611.1,28.21,398.6),Vector2(-1605.9,412.3),36.7,6,2,1],
	],
	Vector2i(-3,0): [
		[Vector3(-1331.6,22.09,263.1),Vector2(-1325.7,274.1),30.58,5,2,0],
		[Vector3(-1352.6,21.98,234.8),Vector2(-1349.1,247.1),36.13,5,4,1],
		[Vector3(-1409.2,22.35,128.9),Vector2(-1404.6,149.4),36.75,8,4,0,Vector2(4.58,1.22)],
		[Vector3(-1404.6,22.55,149.4),Vector2(-1400,170),36.88,8,4,1,Vector2(-2.74,1.15)],
		[Vector3(-1400,22.51,170),Vector2(-1395.4,190.5),36.86,8,4,0,Vector2(-0.39,1.17)],
		[Vector3(-1397,22.39,194),Vector2(-1393.7,210.3),36.77,6,4,2],
		[Vector3(-1393.7,22.23,210.3),Vector2(-1390.3,226.6),36.59,6,4,2,Vector2(-3.93,1.18)],
		[Vector3(-1458.6,22.89,150.1),Vector2(-1440.9,146.2),34.53,7,3,3,Vector2(3.77,1.66)],
		[Vector3(-1456.9,24.31,189.6),Vector2(-1436.9,185),35.85,8,3,1,Vector2(1.33,1.56)],
		[Vector3(-1447.7,23.68,272.5),Vector2(-1433.3,264.2),35.2,6,3,3],
		[Vector3(-1433.3,22.97,264.2),Vector2(-1418.8,255.8),34.47,6,3,0,Vector2(-0.05,1.52)],
		[Vector3(-1484,27.23,400.4),Vector2(-1466.4,394.1),39,7,3,1],
	],
	Vector2i(-2,2): [
		[Vector3(-631.2,23.05,1026.3),Vector2(-632.8,1008.8),37.23,7,4,3],
		[Vector3(-627.9,22.78,1061.4),Vector2(-629.5,1043.8),37.01,7,4,0,Vector2(3,1.05)],
		[Vector3(-624.6,22.56,1090.5),Vector2(-626.3,1073),36.77,7,4,2],
		[Vector3(-621.1,22.45,1125.4),Vector2(-622.8,1107.9),36.62,7,4,1,Vector2(0.23,0.99)],
	],
}
const LACKE := ["#49746e","#a25839","#4a637b","#7c7545"]
const STAHL := "#41494a"
const KALK := "#e5dcca"
var teile: Array[Transform3D] = []
var farben: Array[Color] = []
var blueten: Array[Transform3D] = []
var bluetenfarben: Array[Color] = []
var front: Transform3D

func _brett(p: Vector3, masse: Vector3, ton: String, winkel := 0.0) -> void:
	teile.append(front * Transform3D(Basis(Vector3.RIGHT,winkel)*Basis.from_scale(masse),p))
	farben.append(Color(ton).srgb_to_linear())


func stelle(sektor: Node3D, k: Vector2i) -> void:
	if not ZEILEN.has(k):
		return
	var garten := preload("res://scripts/katharinengarten.gd").new()
	var zufall := RandomNumberGenerator.new()
	# Sichtweite bezieht sich auf die Mitte der gemeinsamen Bounding Box.
	# Entfernte Höfe separat bündeln, damit die nächste Zeile sichtbar bleibt.
	var anfang: Vector3 = ZEILEN[k][0][0]
	for zeile: Array in ZEILEN[k]:
		var a: Vector3 = zeile[0]
		if a.distance_to(anfang)>108.0:
			_gruppe(sektor)
			anfang = a
		var ende: Vector2 = zeile[1]
		var b := Vector3(ende.x,a.y,ende.y)
		var rechts := b.direction_to(a)
		front = Transform3D(Basis(rechts,Vector3.UP,rechts.cross(Vector3.UP)),a.lerp(b,0.5))
		var haus := Node3D.new()
		haus.transform = front
		sektor.add_child(haus)
		var breite := a.distance_to(b)
		var achsen: int = zeile[3]
		var etagen: int = zeile[4]
		var typ: int = zeile[5]
		var h: float = (zeile[2]-a.y)/(etagen+0.1875)
		zufall.seed = hash(a)
		var seitlich := breite*0.5-0.24
		_brett(Vector3(seitlich,(zeile[2]-a.y)*0.5,0.08),Vector3(0.105,zeile[2]-a.y,0.11),"#828887")
		var tuer: Vector2 = zeile[6] if zeile.size()>6 else Vector2.INF
		if tuer.is_finite():
			_eingang(tuer.x,tuer.y,LACKE[typ])
		for seite in [-1,1]:
			var x: float = seite*(achsen*0.5-1.5)*breite/achsen
			var w := 3.85 if typ==1 else 3.23
			for stock in range(1,etagen):
				_balkon(x,(stock+0.29)*h,w,typ,zufall)
			var links := x-w*0.6
			var rechts_beet := x+w*0.6
			if tuer.x<x:
				links = maxf(links,tuer.x+1.55)
			else:
				rechts_beet = minf(rechts_beet,tuer.x-1.55)
			if rechts_beet-links>0.55:
				garten.beet(haus,links,rechts_beet,1.95,zufall.randf_range(0.58,1.14),["#efdacf","","#e4967e","#f1df99"][typ])
		var pos := zufall.randf_range(-2.4,2.4)
		if absf(pos-tuer.x)<3.1:
			pos = tuer.x+3.1 if tuer.x<0 else tuer.x-3.1
		garten.baum(haus,pos,5.6,zufall.randf_range(5.2,8.3),["Baum_Birke","Baum_Ahorn","Baum_Linde","Baum_Birke"][typ])
		garten.beet(haus,pos-1.6,pos+0.7,5.2,0.62,"")
		if k == Vector2i(-3,0) and a.x > -1410 and a.z < 191:
			garten.beet(haus,-seitlich,-seitlich+3.7,7.4,0.86,"")
			garten.beet(haus,-seitlich+0.6,-seitlich+2.3,6.7,0.57,"#ecd7ba")
			garten.baum(haus,-seitlich+0.9,6.1,3.9,"Baum_Ahorn")
		# Auf der breiter werdenden Wiese hinter dem Gehweg bleiben die
		# Sichtachsen zu den drei Haustüren und die Zufahrt im Süden frei.
		if a.is_equal_approx(Vector3(-1404.6,22.55,149.4)):
			garten.beet(haus,3.1,7.6,10.7,0.82,"")
			garten.beet(haus,4.8,6.7,11.3,0.47,"#f0dcaf")
			garten.beet(haus,2.6,5.3,10.0,0.65,"#bf93b9")
		elif a.is_equal_approx(Vector3(-1400,22.51,170)):
			garten.baum(haus,-4.7,13.4,7.1,"Baum_Birke")
			garten.baum(haus,-6.8,12.7,5.2,"Baum_Birke")
			garten.beet(haus,-8.2,-4.3,13.1,0.92,"")
			garten.beet(haus,-5.7,-2.6,13.7,0.52,"#ddcd91")
			garten.beet(haus,4.1,6.3,15.9,0.68,"#eac6ba")
	garten.stelle(sektor)
	_gruppe(sektor)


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
	gruppe.visibility_range_end = 191
	gruppe.visibility_range_end_margin = 12
	sektor.add_child(gruppe)
	teile.clear()
	farben.clear()
	_blattwerk(sektor)


func _polster(p: Vector3, masse: Vector3, ton: String, winkel: float) -> void:
	blueten.append(front * Transform3D(Basis(Vector3.RIGHT,winkel)*Basis.from_scale(masse),p))
	bluetenfarben.append(Color(ton).srgb_to_linear())


func _blattwerk(sektor: Node3D) -> void:
	if blueten.is_empty():
		return
	var kugel := SphereMesh.new()
	kugel.height = 1.0
	kugel.radius = 0.5
	kugel.radial_segments = 7
	kugel.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = kugel
	mm.instance_count = blueten.size()
	for i in blueten.size():
		mm.set_instance_transform(i,blueten[i])
		mm.set_instance_color(i,bluetenfarben[i])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	var blattwerk := MultiMeshInstance3D.new()
	blattwerk.multimesh = mm
	blattwerk.material_override = mat
	blattwerk.visibility_range_end = 158
	blattwerk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sektor.add_child(blattwerk)
	blueten.clear()
	bluetenfarben.clear()


func _balkon(x: float, y: float, w: float, typ: int, rng: RandomNumberGenerator, gelaender := -1, sonnenschutz := false) -> void:
	var ton: String = LACKE[typ]
	var d := 1.42
	_brett(Vector3(x,y,d*0.49),Vector3(w,0.17,d+0.04),KALK)
	_brett(Vector3(x,y+1.10,d),Vector3(w,0.05,0.055),STAHL)
	for seite in [-1,1]:
		var rand: float = x+seite*(w*0.5-0.04)
		_brett(Vector3(rand,y+0.58,d),Vector3(0.055,1,0.055),STAHL)
		_brett(Vector3(rand,y+1.10,d*0.5),Vector3(0.05,0.05,d),STAHL)
		_brett(Vector3(rand,y+0.58,d*0.5),Vector3(0.04,0.79,d-0.08),KALK if typ==0 else ton)
	# Das Geländer gehört zum Haus, die Nutzung variiert pro Wohnung.
	var bauart := posmod(hash(front.origin),4) if gelaender<0 else gelaender
	if bauart==0:
		var staebe := ceili(w/0.14)
		for i in range(1,staebe):
			_brett(Vector3(x+w*(float(i)/staebe-0.5),y+0.60,d),Vector3(0.024,0.96,0.03),STAHL)
		_brett(Vector3(x,y+0.14,d),Vector3(w,0.048,0.048),STAHL)
	elif bauart==1:
		for i in 6:
			_brett(Vector3(x,y+0.23+i*0.145,d+0.03),Vector3(w,0.116,0.045),"#996741" if i%3 else "#85583b")
		for dx in [-0.24,0.24]:
			_brett(Vector3(x+dx*w,y+0.59,d-0.04),Vector3(0.05,0.96,0.06),STAHL)
	else:
		for i in 3:
			_brett(Vector3(x+(i-1)*w/3,y+0.58,d),Vector3(w/3-0.055,0.79,0.048),ton if i!=1 or typ!=2 else KALK)
	if rng.randf()<0.51:
		var ort := x+rng.randf_range(-0.84,0.84)
		_brett(Vector3(ort,y+0.96,d+0.13),Vector3(1.12,0.21,0.24),"#995538")
		var sorte: String = ["#c74343","#ffdda3","#b35583","#f1eee4"][posmod(hash(Vector2(ort,y)),4)]
		for i in 7:
			var kopf := Vector3(ort+(i-3)*0.16,y+rng.randf_range(1.14,1.23),d+0.21)
			_polster(kopf-Vector3(0,0.085,0.055),Vector3(0.26,0.24,0.35),"#497033" if i%2 else "#65813a",i*0.83)
			_polster(kopf,Vector3(0.12,0.11,0.145),sorte,i*0.63)
			_polster(kopf+Vector3(0.051,-0.058,0.067),Vector3(0.096,0.09,0.11),sorte,i)
	elif bauart==0 or bauart==1:
		# Ein Klappstuhl hinter der Brüstung. Die Balkontür bleibt frei.
		var sitz := Vector3(x+w*0.31,y+0.52,0.66)
		for dx in [-0.205,0.205]:
			for neigung in [-0.57,0.57]:
				_brett(sitz+Vector3(dx,-0.22,0),Vector3(0.034,0.52,0.034),STAHL,neigung)
		_brett(sitz,Vector3(0.47,0.045,0.45),ton)
		_brett(sitz+Vector3(0,0.26,-0.245),Vector3(0.47,0.5,0.044),ton,-0.15)
	if rng.randf()<0.26 or sonnenschutz:
		for i in 9:
			_brett(Vector3(x+(i-4)*w/9,y+2.39,0.76),Vector3(w/9,0.045,1.66),ton if i%2==0 else KALK,0.35)
		_brett(Vector3(x,y+2.03,1.53),Vector3(w,0.15,0.045),ton)
		for dx in [-0.42,0.42]:
			_brett(Vector3(x+w*dx,y+2.21,0.75),Vector3(0.035,0.045,1.53),STAHL,0.18)


func _eingang(x: float, y: float, lack: String) -> void:
	_brett(Vector3(x,y+1.17,0.102),Vector3(1.23,2.34,0.075),lack)
	_brett(Vector3(x,y+1.39,0.146),Vector3(0.91,1.54,0.025),"#708485")
	_brett(Vector3(x,y+1.76,0.17),Vector3(0.94,0.065,0.035),STAHL)
	_brett(Vector3(x+0.49,y+1.08,0.21),Vector3(0.05,0.61,0.07),"#dfd4ba")
	_brett(Vector3(x,y+2.46,0.62),Vector3(2.36,0.12,1.32),STAHL)
	_brett(Vector3(x,y+2.39,0.62),Vector3(2.25,0.04,1.24),KALK)
	for seite in [-1,1]:
		_brett(Vector3(x+seite*0.98,y+2.14,0.46),Vector3(0.058,0.072,1.10),STAHL,-0.51)
	for fach in 4:
		_brett(Vector3(x-1.01,y+0.89+fach*0.19,0.11),Vector3(0.49,0.17,0.19),"#959b95")
		_brett(Vector3(x-1.01,y+0.93+fach*0.19,0.21),Vector3(0.36,0.028,0.02),STAHL)
	_brett(Vector3(x,y-0.13,0.52),Vector3(1.96,0.26,1.08),"#b4ad9d")
