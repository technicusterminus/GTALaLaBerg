extends RefCounted
## Alte Bergstraße. Unterkanten der Ladenflächen aus S_P0_P0.msh (LoD2_Laden).
## Die Namen sind fiktive Nutzungen, keine Erhebung aktueller Geschäfte.
const ZEILEN := [
	[Vector3(113.60,21.74,23.64),Vector3(108.44,21.74,20.28), "Buchbinderei", 1],
	[Vector3(108.43,21.11,20.28),Vector3(104.95,21.11,16.58), "", 4],
	[Vector3(104.95,20.57,16.58),Vector3(101.20,20.57,12.75), "Kaffee & Kuchen", 2],
	[Vector3(100.72,18.27,9.98),Vector3(94.02,18.27,3.63), "Papierwaren", 3],
	[Vector3(81.33,17.13,2.53),Vector3(85.47,17.13,6.04), "Galerie", 2],
	[Vector3(85.40,17.66,6.19),Vector3(89.09,17.66,10.29), "", 1],
	[Vector3(89.22,18.30,10.43),Vector3(93.55,18.30,14.83), "Blumen", 3],
	[Vector3(93.73,19.11,14.99),Vector3(98.46,19.11,19.32), "Atelier", 4],
	[Vector3(99.62,19.86,20.66),Vector3(103.20,19.86,24.08), "", 0],
	[Vector3(103.30,20.60,24.16),Vector3(108.78,20.60,29.00), "Teestube", 1],
	[Vector3(108.78,21.12,29.00),Vector3(114.87,21.12,33.29), "Werkstatt", 2],
	[Vector3(114.87,21.37,33.29),Vector3(120.96,21.37,36.90), "", 4],
	[Vector3(120.91,22.57,28.80),Vector3(113.60,22.57,23.64), "Optik", 0],
	[Vector3(125.88,24.03,31.95),Vector3(120.91,24.03,28.80), "", 1],
	[Vector3(130.32,24.75,34.85),Vector3(125.88,24.75,31.95), "Lechgold", 3],
	[Vector3(122.94,22.78,37.51),Vector3(128.71,22.78,42.10), "Feinkost", 2],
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
