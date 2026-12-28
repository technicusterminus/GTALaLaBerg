extends Node3D
## Öffentliche Halle hinter der Schiebetür. Die Portalbasis liefert die Höhe
## des fertigen Bodens. Der Blick von der Straße zur Anmeldung folgt +Z.
const KLINIK := Color("20627e")
const TINTE := Color("18384a")
const EIS := Color("e6f3f1")
const KALK := Color("eee9dd")
const EICHE := Color("c49b71")
const HONIG := Color("efad3b")
const ALU := Color("939fa3")
const GRAPHIT := Color("27343b")
const TUERKIS := Color("428788")

var _fest: StaticBody3D
var _teile := SurfaceTool.new()
var _licht := SurfaceTool.new()
var _wuerfel: PackedVector3Array


func baue() -> void:
	if _fest != null:
		return
	name = "Empfangshalle"
	_fest = StaticBody3D.new()
	_fest.name = "Kollision"
	add_child(_fest)
	_wuerfel = BoxMesh.new().get_faces()
	_beginne(_licht)
	_beginne(_teile)
	_raum()
	_netz("Innenausbau",_teile)
	_beginne(_teile)
	_tresen()
	_netz("Empfangstresen",_teile)
	_beginne(_teile)
	_warten()
	_netz("Wartebereich",_teile)
	_netz("Lichtleisten",_licht)
	_menschen()


func _beginne(st: SurfaceTool) -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)


func _netz(titel: String, st: SurfaceTool) -> void:
	st.generate_normals()
	st.index()
	var stoff := StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.vertex_color_is_srgb = true
	stoff.roughness = 0.66
	stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = st.commit()
	teil.material_override = stoff
	teil.visibility_range_end = 96.0 if titel=="Innenausbau" else 45.0
	teil.visibility_range_end_margin = 4.0
	if st == _licht:
		teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stoff.emission_enabled = true
		stoff.emission = Color("fff1d2")
		stoff.emission_energy_multiplier = 1.65
	add_child(teil)
	st.clear()


func _kiste(p: Vector3, mass: Vector3, ton: Color, basis := Basis.IDENTITY, leuchtet := false) -> void:
	var st := _licht if leuchtet else _teile
	st.set_color(ton)
	for v in _wuerfel:
		st.add_vertex(p+basis*(mass*v))


func _wand(titel: String, p: Vector3, mass: Vector3) -> void:
	var form := BoxShape3D.new()
	form.size = mass
	var f := CollisionShape3D.new()
	f.name = titel
	f.shape = form
	f.position = p
	_fest.add_child(f)


func _schild(titel: String, wort: String, p: Vector3, breite: float, ton: Color, winkel := PI) -> void:
	var schild := Label3D.new()
	schild.name = titel
	schild.text = wort
	schild.position = p
	schild.rotation.y = winkel
	schild.modulate = ton
	schild.font_size = 82
	schild.outline_size = 0
	schild.pixel_size = breite/maxf(1.0,ThemeDB.fallback_font.get_string_size(wort,HORIZONTAL_ALIGNMENT_LEFT,-1,82).x)
	schild.double_sided = false
	schild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	schild.visibility_range_end = 38.0
	add_child(schild)


func _stab(a: Vector3, b: Vector3, dicke: float, ton: Color) -> void:
	var v := b-a
	_kiste((a+b)*0.5,Vector3(dicke,v.length(),dicke),ton,Basis(Quaternion(Vector3.UP,v.normalized())))


func _dreieck(a: Vector3, b: Vector3, c: Vector3, ton: Color) -> void:
	_teile.set_color(ton)
	_teile.add_vertex(a)
	_teile.add_vertex(b)
	_teile.add_vertex(c)


## Rechteckige Profile mit gerundeten Ecken für Tresen und Sitzschalen.
func _rund(p: Vector3, mass: Vector3, radius: float, ton: Color, drehung := Basis.IDENTITY) -> void:
	var rand := PackedVector3Array()
	var halb := mass*0.5
	for ecke in 4:
		var winkel := ecke*PI*0.5
		var m := Vector3((halb.x-radius)*signf(cos(winkel+PI/4)),0,(halb.z-radius)*signf(sin(winkel+PI/4)))
		for i in 5:
			var a := winkel+i*PI/8
			rand.append(p+drehung*(m+Vector3(cos(a),0,sin(a))*radius))
	var h := drehung.y*halb.y
	for i in rand.size():
		var a := rand[i-1]
		var b := rand[i]
		_dreieck(p+h,a+h,b+h,ton)
		_dreieck(p-h,b-h,a-h,ton)
		_dreieck(a-h,b-h,b+h,ton)
		_dreieck(a-h,b+h,a+h,ton)


func _raum() -> void:
	var rueck := Vector3(0,1.32,-0.2)
	var mass := Vector3(7.10,2.64,0.08)
	_kiste(rueck,mass,KALK)
	_wand("Rueckwand",rueck,mass)
	_kiste(Vector3(0,2.65,-3.38),Vector3(7.10,0.02,6.44),KALK)
	_wand("Decke",Vector3(0,2.65,-3.38),Vector3(7.10,0.02,6.44))
	for seite in [-1.0,1.0]:
		var wand := Vector3(3.50*seite,1.32,-3.42)
		var breit := Vector3(0.10,2.64,6.36)
		_kiste(wand,breit,KALK)
		_wand("Links" if seite>0 else "Rechts",wand,breit)
		_kiste(Vector3(3.436*seite,0.54,-3.42),Vector3(0.028,1.08,6.36),Color("c9d6d3"))
		_kiste(Vector3(3.406*seite,0.09,-3.42),Vector3(0.039,0.18,6.36),TINTE)
		_kiste(Vector3(3.391*seite,1.06,-3.42),Vector3(0.071,0.066,6.36),EICHE)
		# Eingelassene Leuchtfelder und Akustikfugen der abgehängten Decke.
		for z in [-1.31,-3.51,-5.71]:
			var mitte := Vector3(seite*1.67,2.623,z)
			_kiste(mitte,Vector3(1.24,0.034,0.46),ALU)
			_kiste(mitte-Vector3.UP*0.022,Vector3(1.18,0.015,0.41),EIS,Basis.IDENTITY,true)
		for j in 3:
			_kiste(Vector3((0.55+j*1.1)*seite,2.638,-3.42),Vector3(0.008,0.005,6.36),ALU)
	for j in 5:
		_kiste(Vector3(0,2.637,-0.76-j*1.1),Vector3(6.88,0.005,0.008),ALU)
	# Die Leuchten bleiben im Raum. Keine dynamischen Schatten für die kleinen Lampen.
	for i in 2:
		var lampe := OmniLight3D.new()
		lampe.name = "Raumlicht" if i==0 else "Eingangslicht"
		lampe.position = Vector3(0,2.22,-1.98-i*2.16)
		lampe.light_color = Color("fff1dc")
		lampe.light_energy = 1.38 if i==0 else 1.05
		lampe.omni_range = 4.35 if i==0 else 3.32
		lampe.omni_attenuation = 0.69
		lampe.shadow_enabled = false
		lampe.distance_fade_enabled = true
		lampe.distance_fade_begin = 20.0
		lampe.distance_fade_length = 9.0
		add_child(lampe)
	_kiste(Vector3(0,2.448,-6.14),Vector3(1.42,0.276,0.065),Color("106c57"))
	_schild("Ausgang","Ausgang",Vector3(0,2.448,-6.10),0.79,EIS,0.0)
	for s in [-1.0,1.0]:
		_kiste(Vector3(s*0.56,2.603,-6.14),Vector3(0.017,0.073,0.017),ALU)
		_kiste(Vector3(s*0.555,2.45,-6.101),Vector3(0.019,0.14,0.012),EIS)
		for d in [-1.0,1.0]:
			_stab(Vector3(s*0.555,2.519,-6.101),Vector3(s*0.555+d*0.054,2.465,-6.101),0.017,EIS)


func _tresen() -> void:
	# Blauband und Lamellen greifen die Materialfarben der Klinik auf.
	_kiste(Vector3(0,1.32,-0.26),Vector3(4.40,2.64,0.04),TINTE)
	for i in 45:
		var holz := EICHE.lerp(Color("926641"),0.17+0.12*sin(i*1.72))
		_kiste(Vector3((i-22)*0.097,1.32,-0.30),Vector3(0.081,2.64,0.04),holz)
	_kiste(Vector3(0,2.126,-0.353),Vector3(4.01,0.504,0.066),KLINIK)
	_kiste(Vector3(0,1.892,-0.393),Vector3(4.01,0.038,0.019),HONIG)
	_schild("Anmeldung","Anmeldung",Vector3(-0.15,2.145,-0.395),2.10,EIS)
	_kiste(Vector3(1.34,2.149,-0.397),Vector3(0.29,0.10,0.022),EIS)
	_kiste(Vector3(1.34,2.149,-0.396),Vector3(0.10,0.29,0.022),EIS)
	# Die Arbeitsfläche sitzt hinter der erhöhten Vorderkante, die linke
	# Hälfte schließt mit einer niedrigeren Schreibfläche für Sitzende ab.
	_rund(Vector3(0,0.072,-1.23),Vector3(3.66,0.144,0.53),0.14,TINTE)
	_rund(Vector3(0,0.451,-1.24),Vector3(3.78,0.626,0.64),0.18,EICHE)
	_rund(Vector3(0,0.792,-1.25),Vector3(3.86,0.056,0.70),0.195,EIS)
	_rund(Vector3(-0.54,0.924,-1.465),Vector3(2.74,0.209,0.22),0.09,KLINIK)
	_rund(Vector3(-0.54,1.058,-1.43),Vector3(2.78,0.060,0.34),0.10,EIS)
	_wand("Tresen",Vector3(-0.54,0.544,-1.25),Vector3(2.78,1.088,0.70))
	_wand("Schreibplatz",Vector3(1.39,0.41,-1.25),Vector3(1.08,0.82,0.70))
	_kiste(Vector3(-0.54,0.767,-1.567),Vector3(2.54,0.014,0.017),KALK,Basis.IDENTITY,true)
	_schild("Information","Information",Vector3(-0.54,0.944,-1.581),0.81,EIS)
	# Bildschirm, beleuchtete Statuszeile, Tasten, Ablagen und Anmeldeblätter.
	_kiste(Vector3(-0.71,0.838,-1.22),Vector3(0.24,0.036,0.18),GRAPHIT)
	_kiste(Vector3(-0.71,1.02,-1.22),Vector3(0.056,0.34,0.047),ALU)
	var dreh := Basis(Vector3.UP,0.24)
	var pc := Vector3(-0.71,1.234,-1.238)
	_kiste(pc,Vector3(0.56,0.354,0.046),GRAPHIT,dreh)
	_kiste(pc+dreh.z*0.025,Vector3(0.535,0.319,0.008),KLINIK,dreh)
	_kiste(pc-dreh.z*0.029,Vector3(0.095,0.024,0.014),ALU,dreh)
	_kiste(Vector3(-0.61,0.84,-1.004),Vector3(0.398,0.035,0.13),GRAPHIT,dreh)
	for i in 3:
		_kiste(Vector3(-1.43,0.846+i*0.066,-1.19),Vector3(0.344,0.042,0.25),TINTE)
		_kiste(Vector3(-1.43,0.882+i*0.066,-1.19),Vector3(0.297,0.03,0.21),KALK)
	var blatt := Vector3(1.399,0.834,-1.34)
	_kiste(blatt,Vector3(0.24,0.028,0.31),KALK)
	_kiste(blatt+Vector3(0,0.015,0.111),Vector3(0.20,0.003,0.024),KLINIK)
	for i in 5:
		_kiste(blatt+Vector3(0,0.015,0.069-i*0.034),Vector3(0.19,0.002,0.005),ALU)
	_kiste(blatt+Vector3(0.175,-0.005,0),Vector3(0.014,0.018,0.147),KLINIK,dreh)


func _warten() -> void:
	# Dreiersitz mit durchgehendem Tragholm, zurückgeneigten Rückenlehnen
	# und Armstützen an den Enden. Sitzhöhe passend zum Sitzclip der Figuren.
	_kiste(Vector3(-3.01,0.27,-3.87),Vector3(0.096,0.102,2.29),GRAPHIT)
	for s in [-1.0,1.0]:
		var z: float = -3.87+0.93*s
		_kiste(Vector3(-3.01,0.024,z),Vector3(0.64,0.048,0.079),ALU)
		_kiste(Vector3(-3.01,0.153,z),Vector3(0.078,0.266,0.066),ALU)
	for i in 3:
		var z := -3.87+0.763*(i-1)
		var stoff := TUERKIS if i!=1 else KLINIK
		_kiste(Vector3(-3.01,0.371,z),Vector3(0.19,0.182,0.174),GRAPHIT)
		_rund(Vector3(-3.01,0.42,z),Vector3(0.59,0.096,0.68),0.079,stoff)
		_rund(Vector3(-3.311,0.714,z),Vector3(0.536,0.091,0.68),0.075,stoff,Basis(Vector3.BACK,1.72))
	for i in 4:
		var z := -3.87+0.763*(i-1.5)
		_stab(Vector3(-3.01,0.27,z),Vector3(-2.87,0.64,z),0.045,ALU)
		_rund(Vector3(-3.01,0.652,z),Vector3(0.431,0.054,0.064),0.027,EICHE)
	_wand("Wartebank",Vector3(-3.05,0.246,-3.87),Vector3(0.69,0.492,2.37))
	_wand("Lehne",Vector3(-3.316,0.72,-3.87),Vector3(0.147,0.54,2.24))
	_kiste(Vector3(-3.421,1.927,-3.87),Vector3(0.056,0.345,2.24),KLINIK)
	_schild("Warten","Wartebereich",Vector3(-3.386,1.927,-3.87),1.51,EIS,PI/2)
	# Gegenüber der Wartebank ein Panorama des Lechs in der Voralpenlandschaft.
	_kiste(Vector3(3.417,1.802,-3.976),Vector3(0.066,1.16,3.54),EICHE)
	_kiste(Vector3(3.380,1.802,-3.976),Vector3(0.011,1.064,3.444),Color("c4d9d7"))
	# Vier lückenlose Silhouetten mit versetzten Tiefen statt überlappender
	# Dreiecke. Das Flussmotiv bleibt auch beim Vorbeigehen flimmerfrei.
	for j in 4:
		var farbe: Color = [Color("8caeac"),Color("608989"),Color("35716e"),Color("65a3b2")][j]
		var x := 3.369-0.007*j
		var vorige := Vector3.ZERO
		for i in 45:
			var z := -5.69+i*3.43/44.0
			var y := 2.025-0.159*j+0.12*sin(0.39*i+j*1.6)+0.048*sin(0.815*i+j)+0.025*cos(1.71*i)
			if j==3:
				y = 1.516+0.026*sin(0.375*i)
			var spitze := Vector3(x,y,z)
			if i>0:
				var links := Vector3(x,1.278,vorige.z)
				var rechts := Vector3(x,1.278,z)
				_dreieck(links,vorige,spitze,farbe)
				_dreieck(links,spitze,rechts,farbe)
			vorige = spitze
	for i in 19:
		var mitte := Vector3(3.341,1.39+0.076*sin(1.22*i),-5.481+0.162*i)
		_kiste(mitte,Vector3(0.006,0.011,0.15+0.087*cos(i)),EIS)
	_pflanze(Vector3(2.94,0,-1.23),"Ficus")
	_pflanze(Vector3(-2.915,0,-5.802),"Grünlilie")


func _pflanze(p: Vector3, titel: String) -> void:
	_rund(p+Vector3.UP*0.26,Vector3(0.46,0.52,0.46),0.202,KALK)
	_rund(p+Vector3.UP*0.506,Vector3(0.483,0.054,0.483),0.217,ALU)
	_rund(p+Vector3.UP*0.526,Vector3(0.414,0.018,0.414),0.201,Color("584333"))
	_wand(titel,p+Vector3.UP*0.266,Vector3(0.461,0.532,0.461))
	for i in 19:
		var u := Vector3(cos(i*2.4),0,sin(i*2.4))
		var v := u.cross(Vector3.UP)
		var a := p+Vector3.UP*0.53+u*0.09
		var b := a+Vector3.UP*(0.66-i*0.029)+u*0.109
		var c := b+u*0.105+Vector3.UP*0.152
		var d := c+u*0.119+Vector3.UP*(0.093-0.017*i)
		var gruen := Color("255741").lerp(Color("99b54e"),0.4+0.26*sin(i*1.63))
		_stab(a,b,0.012,gruen)
		for s in [-1.0,1.0]:
			var e: Vector3 = c+v*s*0.083-Vector3.UP*0.04
			_dreieck(b,e,c,gruen)
			_dreieck(c,e,d,gruen.lightened(0.063))


func _menschen() -> void:
	var kraft := Figur.mensch(1)
	if kraft != null:
		kraft.name = "Empfangskraft"
		add_child(kraft)
		kraft.position = Vector3(0.61,0,-0.596)
		kraft.rotation.y = 0.21
		kraft.strassenanimation = true
		kraft.passe_an()
		kraft.faerbe({"Human.female_casualsuit01":TUERKIS,"LightBrown":KLINIK,"LightBlue":EIS})
		kraft.spiele("Idle",0.9)
		_wand("Personal",kraft.position+Vector3.UP*0.785,Vector3(0.518,1.57,0.418))
	var gast := Figur.mensch(4)
	if gast == null:
		return
	if not gast.kann_bank_nutzen():
		gast.free()
		return
	gast.name = "Besucher"
	add_child(gast)
	gast.position = Vector3(-3.036,0,-3.87)
	gast.rotation.y = -PI/2
	gast.strassenanimation = true
	gast.passe_an()
	# Beim Einblenden der Ruhepose senkt sich das Becken noch mehrere
	# Bilder lang ab. Wie beim Rollstuhl nach der Animation ausrichten.
	gast._anim.mixer_applied.connect(gast._sitz_ausrichten.bind(0.468))
	gast.spiele("Sitzen")
	gast._anim.advance(0.43)
	_wand("Besucher",Vector3(-2.876,0.591,-3.87),Vector3(0.865,1.182,0.559))
