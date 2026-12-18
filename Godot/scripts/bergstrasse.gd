extends RefCounted
## Alte Bergstraße. ZEILEN schreibt Tools/bergstrasse_schilder.py aus den Ladenbändern.
## Die Namen sind fiktive Nutzungen, keine Erhebung aktueller Geschäfte.
const ZEILEN := [
	[Vector3(113.60,21.69,23.64),Vector3(111.47,21.69,22.25), "", 1],
	[Vector3(111.47,21.39,22.25),Vector3(108.62,21.39,20.40), "Buchbinderei", 1],
	[Vector3(107.92,20.94,19.74),Vector3(105.59,20.94,17.26), "", 4],
	[Vector3(104.82,20.59,16.45),Vector3(102.44,20.59,14.02), "Kaffee & Kuchen", 2],
	[Vector3(99.62,19.89,8.93),Vector3(97.15,19.89,6.59), "Papierwaren", 3],
	[Vector3(97.15,19.25,6.59),Vector3(94.68,19.25,4.26), "", 3],
	[Vector3(82.02,18.15,3.12),Vector3(84.61,18.15,5.32), "Galerie", 2],
	[Vector3(85.40,18.43,6.19),Vector3(87.17,18.43,8.16), "", 1],
	[Vector3(87.17,18.71,8.16),Vector3(89.09,18.71,10.29), "", 1],
	[Vector3(90.08,19.22,11.30),Vector3(92.46,19.22,13.73), "Blumen", 3],
	[Vector3(93.73,19.62,14.99),Vector3(95.32,19.62,16.45), "", 4],
	[Vector3(95.32,20.08,16.45),Vector3(97.83,20.08,18.75), "Atelier", 4],
	[Vector3(100.86,20.81,21.84),Vector3(103.20,20.81,24.08), "", 0],
	[Vector3(104.51,21.39,25.23),Vector3(107.06,21.39,27.48), "Teestube", 1],
	[Vector3(107.06,21.65,27.48),Vector3(108.78,21.65,29.00), "", 1],
	[Vector3(108.78,21.96,29.00),Vector3(111.12,21.96,30.64), "", 2],
	[Vector3(111.12,22.35,30.64),Vector3(113.90,22.35,32.60), "Werkstatt", 2],
	[Vector3(114.87,22.80,33.29),Vector3(117.39,22.80,34.78), "", 4],
	[Vector3(117.39,23.25,34.78),Vector3(120.31,23.25,36.51), "", 4],
	[Vector3(120.91,22.75,28.80),Vector3(118.33,22.75,26.98), "", 0],
	[Vector3(118.33,22.38,26.98),Vector3(115.55,22.38,25.02), "Optik", 0],
	[Vector3(115.55,21.96,25.02),Vector3(113.60,21.96,23.64), "", 0],
	[Vector3(125.27,23.48,31.56),Vector3(122.39,23.48,29.74), "", 1],
	[Vector3(130.32,24.85,34.85),Vector3(128.42,24.85,33.61), "", 3],
	[Vector3(128.42,24.26,33.61),Vector3(125.88,24.26,31.95), "Lechgold", 3],
	[Vector3(122.94,23.87,37.51),Vector3(125.00,23.87,39.15), "", 2],
	[Vector3(125.00,24.68,39.15),Vector3(127.66,24.68,41.26), "Feinkost", 2],
]
const LACKE := ["#743e33","#24534b","#284964","#9b592e","#53554b"]
var teile: Array[Transform3D] = []
var farben: Array[Color] = []
var front: Transform3D

func _brett(p: Vector3, masse: Vector3, ton: String, winkel := 0.0) -> void:
	teile.append(front * Transform3D(Basis(Vector3.RIGHT,winkel)*Basis.from_scale(masse),p))
	farben.append(Color(ton).srgb_to_linear())


func stelle(sektor: Node3D) -> void:
	var gasse := Node3D.new()
	gasse.name = "Bergstrasse"
	sektor.add_child(gasse)
	for i in ZEILEN.size():
		var eintrag: Array = ZEILEN[i]
		var a: Vector3 = eintrag[0]
		var b: Vector3 = eintrag[1]
		var rechts := b.direction_to(a)
		front = Transform3D(Basis(rechts,Vector3.UP,rechts.cross(Vector3.UP)),a.lerp(b,0.5))
		var breite := a.distance_to(b)-0.12
		var ton: String = LACKE[eintrag[3]]
		_brett(Vector3(0,2.36,0.078),Vector3(breite,0.16,0.22),"#e5d8bd")
		_brett(Vector3(0,2.46,0.12),Vector3(breite,0.043,0.26),"#76634f")
		for seite: float in [-1.0,1.0]:
			_brett(Vector3(seite*(breite*0.5-0.07),1.15,0.061), Vector3(0.14,2.29,0.13),ton)
		var name: String = eintrag[2]
		if name.is_empty():
			continue
		var bogen := minf(4.4,breite-0.52)
		var hell := name in ["Blumen","Teestube","Buchbinderei","Optik"]
		var grund := "#f4e2bd" if hell else ton
		if name in ["Galerie","Atelier","Lechgold"]:
			bogen = minf(bogen,2.55)
		_brett(Vector3(0,2.075,0.109),Vector3(bogen,0.40,0.17),grund)
		for ende: float in [-1.0,1.0]:
			_brett(Vector3(ende*(bogen*0.5-0.072),2.075,0.208),Vector3(0.044,0.35,0.031),ton if hell else "#cc9c55")
		for y: float in [1.903,2.246]:
			_brett(Vector3(0,y,0.204),Vector3(bogen-0.08,0.017,0.023),"#d4b780")
		var titel := Label3D.new()
		titel.text = name if hell or name=="Kaffee & Kuchen" else name.to_upper()
		titel.font_size = 72
		titel.outline_size = 0
		titel.pixel_size = minf(0.0034,(bogen-0.3)/(name.length()*57.0))
		titel.modulate = Color(ton if hell else "#fff2ce")
		titel.transform = front.translated_local(Vector3(0,2.078,0.217))
		titel.visibility_range_end = 58
		titel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gasse.add_child(titel)
		# Doppelseitige Ausleger rechts neben der Markise. Unterkante über Kopfhöhe.
		if name in ["Blumen","Buchbinderei","Optik","Teestube","Lechgold","Galerie"]:
			var arm := breite*0.5-0.38
			_brett(Vector3(arm,2.86,0.57),Vector3(0.044,0.051,1.14),"#383933")
			for z: float in [0.46,0.98]:
				_brett(Vector3(arm,2.77,z),Vector3(0.021,0.182,0.021),"#383933")
			_brett(Vector3(arm,2.5,0.72),Vector3(0.073,0.388,0.79),"#c49b59")
			_brett(Vector3(arm,2.5,0.72),Vector3(0.081,0.34,0.74),grund)
			for seite: float in [-1.0,1.0]:
				var zeichen := Label3D.new()
				zeichen.text = "BUCH" if name=="Buchbinderei" else name.to_upper()
				zeichen.font_size = 54
				zeichen.pixel_size = minf(0.0031,0.65/(zeichen.text.length()*42.0))
				zeichen.modulate = titel.modulate
				zeichen.outline_size = 0
				zeichen.double_sided = false
				zeichen.transform = front*Transform3D(Basis(Vector3.UP,seite*PI*0.5),Vector3(arm+seite*0.046,2.5,0.72))
				zeichen.visibility_range_end = 46
				gasse.add_child(zeichen)
		if i % 3 == 0 or name in ["Blumen","Teestube"]:
			# Seitliche Stoffmarkise neben dem Schild, nur über dem Schaufenster.
			var breite_stoff := minf(breite*0.36,2.65)
			var seite := -breite*0.5+breite_stoff*0.5+0.18
			for j in 11:
				var x := seite+breite_stoff*(j-5)/11.0
				var stoff: String = ton if j%2==0 else "#eee2c5"
				_brett(Vector3(x,2.73,0.49),Vector3(breite_stoff/11.0,0.045,1.06),stoff,0.32)
				_brett(Vector3(x,2.50,0.98),Vector3(breite_stoff/11.0,0.15,0.035),stoff)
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
	gruppe.visibility_range_end = 148
	gasse.add_child(gruppe)
