extends Brueckenmodell
## Holzhauser Straße 12. LoD2-Front 26,50 m einschließlich Windfang.
## Proportionen nach den beiden Filialaufnahmen vom Juni 2026 (Google Maps,
## EUROMASTER Landsberg/Lech). Hof und Stellplätze nach DOP40, Bayern.
const BLAU := "#073484"
const GRUEN := "#007749"
const GELB := "#ffda17"
const WEISS := "#ecece8"
const GRAU := "#bdbdb8"
const ALU := "#969796"
const STAHL := "#52565a"
const SCHWARZ := "#272723"

var _halle := Node3D.new()
var _profile: Array[Transform3D] = []
var _farben: Array[Color] = []
var _scheiben: Array[Transform3D] = []
var _schriftart := SystemFont.new()


func stelle(sektor: Node3D) -> void:
	_halle.name = "Euromaster Holzhauser Straße 12"
	_halle.transform = Transform3D(Basis(Vector3.UP,Stadt.HOF_WINKEL),
			Vector3(Stadt.HOF_ECKE.x,20.642,Stadt.HOF_ECKE.y))
	sektor.add_child(_halle)
	_schriftart.font_names = PackedStringArray(["Arial","Liberation Sans","sans-serif"])
	_schriftart.font_weight = 700
	_halle.add_child(preload("res://scripts/servicehalle.gd").new())
	_fassade()
	_annahme()
	_schilder()
	_ausstattung()
	_reifenstapel(25.98,0.96,4)
	_reifenstapel(0.41,0.94,3)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _schiene
	mm.instance_count = _profile.size()
	for i in _profile.size():
		mm.set_instance_transform(i,_profile[i])
		mm.set_instance_color(i,_farben[i])
	var mat := _material("#ffffff",0.80)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var teile := MultiMeshInstance3D.new()
	teile.name = "Profile"
	teile.material_override = mat
	teile.multimesh = mm
	_halle.add_child(teile)
	var glas := ShaderMaterial.new()
	glas.shader = preload("res://shader/werkstattglas.gdshader")
	glas.set_shader_parameter("hof",preload("res://texturen/gegenblick_holzhauser.jpg"))
	_sammelnetz(_halle,_scheiben,glas)
	for teil in _halle.get_children():
		if teil is MultiMeshInstance3D:
			teil.visibility_range_end = 208
			teil.visibility_range_end_margin = 12


func _profil(t: Transform3D,ton: String) -> void:
	_profile.append(t)
	_farben.append(Color(ton).srgb_to_linear())


func _platte(x: float,y: float,z: float,b: float,h: float,t: float,ton: String) -> void:
	_profil(Transform3D(Basis.from_scale(Vector3(b,h,t)),Vector3(x,y,z)),ton)


func _stange(a: Vector3,b: Vector3,d: float,ton: String) -> void:
	_profil(_stab(a,b,d,d),ton)


func _glas(x: float,y: float,z: float,b: float,h: float) -> void:
	_scheiben.append(Transform3D(Basis.from_scale(Vector3(b,h,0.022)),Vector3(x,y,z)))


func _text(wort: String,x: float,y: float,z: float,breite: float,ton: String) -> void:
	var tafel := Label3D.new()
	tafel.font = _schriftart
	tafel.font_size = 80
	tafel.text = wort
	tafel.pixel_size = breite/_schriftart.get_string_size(wort,HORIZONTAL_ALIGNMENT_LEFT,-1,80).x
	tafel.modulate = Color(ton)
	tafel.outline_size = 0
	tafel.double_sided = false
	tafel.position = Vector3(x,y,z)
	tafel.visibility_range_end = clampf(breite*80,32,185)
	_halle.add_child(tafel)


func _fassade() -> void:
	# Einteiliges Fassadenbrett würde den Durchgang hinter der Tür schließen.
	_platte(2.81,2.53,0.05,5.62,5.39,0.16,"#cecdc6")
	_platte(17.39,2.53,0.05,18.22,5.39,0.16,"#cecdc6")
	_platte(6.95,3.92,0.05,2.66,2.61,0.16,"#cecdc6")
	# Das abgesetzte Volumen der Annahme hat bereits Kollision im LoD2.
	_platte(6.97,3.92,1.395,2.74,2.92,0.143,"#d4d1ca")
	for x: float in [5.61,8.33]:
		_platte(x,2.52,0.80,0.115,5.11,1.47,GRAU)
	for s: float in [-1.0,1.0]:
		var x := 13.25+s*13.31
		_platte(x,2.41,-10.69,0.15,5.34,21.59,"#c4c4bc")
		_platte(x+s*0.047,0.41,-10.69,0.14,1.27,21.64,BLAU)
		_platte(x,4.94,-10.69,0.27,0.37,21.67,BLAU)
		_platte(x,4.59,-10.69,0.27,0.32,21.67,GRUEN)
		_platte(x,4.769,-10.69,0.292,0.072,21.68,GELB)
		for i in 7:
			var z := -1.7-3.01*i
			if s<0 and absf(z+8.52)<3.0:
				continue
			_platte(x+s*0.09,3.8,z,0.06,1.01,2.91,"#4b5a62")
			for j in 3:
				_platte(x+s*0.14,3.8,z+(j-1)*0.95,0.065,1.02,0.058,GRAU)
		_platte(x+s*0.11,2.15,-20.95,0.13,4.69,0.14,STAHL)
	_platte(-0.23,1.84,-8.54,0.13,4.53,4.29,STAHL)
	for i in 8:
		_platte(-0.316,0.12+i*0.522,-8.54,0.065,0.5,4.08,ALU)
	# Blaue Sockel und getrennte, etwas vorspringende Betonpfeiler.
	for x: float in [8.36,12.23,16.14,20.08,26.2]:
		_platte(x,2.29,0.275,0.442,4.78,0.32,"#d9d9d4")
		_platte(x,0.555,0.309,0.454,1.101,0.34,BLAU)
		_platte(x,1.72,0.45,0.23,0.29,0.046,"#e7e5d9")
		_platte(x,1.81,0.481,0.21,0.053,0.026,BLAU)
		_platte(x,1.68,0.481,0.13,0.066,0.026,"#b54a30")
	for i in 3:
		_tor(10.30+i*3.915,3.43,i+1)
	_tor(23.14,5.64,4)


func _tor(x: float,b: float,nr: int) -> void:
	var y := 0.0064*x+0.018
	var hoch := nr==4
	var h := 4.37-y if hoch else 3.05-y
	var reihen := 6 if hoch else 4
	var spalten := 6 if hoch else 4
	_platte(x,y+h/2,0.166,b+0.086,h+0.08,0.061,SCHWARZ)
	_platte(x,y+0.31,0.232,b,0.58,0.064,"#a19f95")
	for i in 5:
		_platte(x,y+0.063+i*0.114,0.27,b,0.018,0.024,"#76756f")
	_glas(x,y+(h+0.6)/2,0.244,b,h-0.60)
	for j in reihen+1:
		_platte(x,y+0.60+j*(h-0.60)/reihen,0.294,b,0.057,0.072,GRAU)
	for i in spalten+1:
		_platte(x-b/2+b*i/spalten,y+(h+0.6)/2,0.282,0.039,h-0.59,0.055,ALU)
	_platte(x+b*0.38,y+0.366,0.31,0.285,0.123,0.071,SCHWARZ)
	_platte(x,y+0.016,0.228,b,0.054,0.286,STAHL)
	if not hoch:
		_platte(x,3.199,0.26,b,0.304,0.204,"#a4a49f")
		_text(str(nr),x,3.20,0.39,0.154,SCHWARZ)
		_glas(x,3.862,0.218,b,0.975)
		for i in 5:
			_platte(x-b/2+i*b/4,3.864,0.292,0.079,1.05,0.162,WEISS)
		_platte(x,3.363,0.306,b,0.11,0.209,WEISS)


func _annahme() -> void:
	_glas(2.95,1.41,0.198,5.08,2.56)
	_glas(6.27,1.43,1.482,1.17,2.52)
	for x: float in [0.26,5.55,8.33]:
		_platte(x,2.24,0.33,0.354,4.59,0.47,WEISS)
	for x: float in [0.49,1.87,3.29,4.74,5.46]:
		_platte(x,1.45,0.257,0.091,2.76,0.12,WEISS)
	for y: float in [0.13,0.92,2.39,2.70]:
		_platte(2.93,y,0.274,5.11,0.083,0.111,WEISS)
	for x: float in [5.68,6.88,8.23]:
		_platte(x,1.453,1.542,0.104,2.72,0.14,WEISS)
	for y: float in [0.156,2.39,2.78]:
		_platte(6.94,y,1.555,2.66,0.086,0.145,WEISS)
	_platte(6.27,0.93,1.54,1.19,0.086,0.115,WEISS)
	_platte(7.47,0.201,1.90,1.22,0.019,0.53,STAHL)
	_platte(6.27,1.31,1.593,1.06,0.47,0.043,WEISS)
	_text("MICHELIN",6.27,1.39,1.63,0.97,BLAU)
	_text("QUALITÄTSPARTNER",6.27,1.20,1.63,0.85,STAHL)
	# Gestuftes Holzvordach mit Blechabdeckung und Leisten.
	for i in 2:
		var x := 2.83 if i==0 else 7.04
		var b := 5.74 if i==0 else 2.91
		var z := 1.36 if i==0 else 1.99
		_platte(x,2.91,z/2,b,0.176,z,"#58432f")
		for j in 4:
			_platte(x,2.813+j*0.071,z,b,0.061,0.092,"#96633a" if j%2 else "#795136")
		_platte(x,3.116,z/2,b+0.105,0.091,z+0.22,STAHL)
	_platte(0.77,2.925,1.428,0.978,0.224,0.038,SCHWARZ)
	_text("Herzlich willkommen",0.77,2.927,1.46,0.87,WEISS)
	_platte(6.96,3.88,1.536,2.32,0.44,0.086,BLAU)
	_text("Willkommen",6.96,3.887,1.60,1.69,WEISS)
	for s: float in [-1,1]:
		for d: float in [-1,1]:
			_stange(Vector3(6.96+s*1.067,3.88+d*0.107,1.61),Vector3(6.96+s*0.947,3.88,1.61),0.05,GELB)


func _schilder() -> void:
	# Durchgehende Blende vor dem vorspringenden Windfang. Die gelbe
	# Trennlinie läuft wie auf dem Foto zwischen den einzelnen Wörtern.
	_platte(13.25,5.207,0.803,26.84,0.488,1.61,BLAU)
	_platte(13.25,4.72,0.803,26.84,0.471,1.61,GRUEN)
	_platte(13.25,4.96,0.803,26.85,0.079,1.642,GELB)
	_platte(13.25,4.45,0.803,26.86,0.07,1.67,ALU)
	_platte(13.25,5.48,0.803,26.86,0.052,1.67,ALU)
	_platte(3.76,4.97,1.67,4.64,1.245,0.187,BLAU)
	_platte(3.76,4.97,1.778,4.54,1.154,0.061,WEISS)
	_text("EUROMASTER",4.21,4.966,1.834,3.41,BLAU)
	# Kompass aus Farbfeldern, Ring und Nabe.
	_platte(1.99,4.969,1.842,0.854,0.854,0.033,GRUEN)
	for s: float in [-1,1]:
		_platte(1.99+0.211*s,4.969-0.211*s,1.866,0.424,0.424,0.022,GELB)
	for i in 32:
		var winkel := TAU*i/32
		var p := Vector3(1.99,4.969,1.91)
		var a := p+Vector3(cos(winkel),sin(winkel),0)*0.286
		var b := p+Vector3(cos(winkel+TAU/32),sin(winkel+TAU/32),0)*0.286
		_stange(a,b,0.101,GELB if i<8 or (i>=16 and i<24) else GRUEN)
	_platte(1.99,4.969,1.925,0.216,0.216,0.07,BLAU)
	for feld: Array in [["Reifen",9.02,1.56],["Räder",11.03,1.52],["Bremsen",13.34,2.20],
			["Ölwechsel",16.22,2.59],["Stoßdämpfer",19.62,3.23]]:
		_platte(feld[1],5.054,1.644,feld[2]+0.065,0.294,0.041,BLAU)
		_text(feld[0],feld[1],5.068,1.684,feld[2],WEISS)


func _ausstattung() -> void:
	# Sitzgruppe vor dem Büro, daneben der freistehende Serviceaufsteller.
	for x: float in [1.75,2.49,4.09]:
		_platte(x,0.519,1.01,0.45,0.061,0.439,STAHL)
		for s: float in [-1,1]:
			_stange(Vector3(x+s*0.221,0.04,1.24),Vector3(x+s*0.21,0.52,1.19),0.027,SCHWARZ)
			_stange(Vector3(x+s*0.221,0.04,0.781),Vector3(x+s*0.21,0.979,0.76),0.029,SCHWARZ)
		for j in 7:
			_platte(x,0.615+j*0.057,0.76,0.435,0.039,0.038,"#74685a")
	_platte(3.32,0.80,1.16,0.66,0.05,0.57,"#c1b5a0")
	_platte(3.32,0.431,1.16,0.064,0.77,0.064,STAHL)
	_platte(3.32,0.087,1.16,0.39,0.045,0.33,STAHL)
	_platte(4.966,0.51,1.01,0.866,0.933,0.453,STAHL)
	_platte(4.966,0.52,1.248,0.77,0.80,0.027,WEISS)
	_platte(4.966,0.384,1.27,0.73,0.491,0.025,BLAU)
	_text("BOSCH",4.966,0.792,1.281,0.574,"#c73724")
	_text("Service",4.966,0.477,1.291,0.495,WEISS)
	# Entwässerung und Metallkanten am Boden.
	for x: float in [5.8,18.1,25.47]:
		var y := 0.0064*x+0.0218*8.56
		_platte(x,y+0.008,8.56,0.48,0.021,0.35,SCHWARZ)
		for j in 10:
			_platte(x-0.207+0.046*j,y+0.026,8.56,0.022,0.011,0.341,STAHL)


func _reifenstapel(x: float,z: float,anzahl: int) -> void:
	var gummi := _material("#242528",0.83)
	var reifen := TorusMesh.new()
	reifen.inner_radius = 0.193
	reifen.outer_radius = 0.341
	reifen.rings = 28
	reifen.ring_segments = 12
	var stapel := MeshInstance3D.new()
	# Ein kleiner Stapel pro Seite, außerhalb der Toröffnungen.
	var st := SurfaceTool.new()
	var boden := x*0.0064+z*0.0218
	for j in anzahl:
		var p := Vector3(x+0.014*sin(j*2.3),boden+0.105+0.201*j,z)
		st.append_from(reifen,0,Transform3D(Basis.from_scale(Vector3(1,1.42,1)),p))
		if j==1:
			_platte(x,p.y,z+0.338,0.125,0.095,0.013,"#e4d9ad")
	stapel.mesh = st.commit()
	stapel.material_override = gummi
	stapel.visibility_range_end = 62
	_halle.add_child(stapel)
