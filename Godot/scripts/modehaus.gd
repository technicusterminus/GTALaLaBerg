extends Node3D
## Marktstand auf dem Hauptplatz. Der Ursprung liegt in der offenen Schwelle,
## der Weg zur Kasse führt ohne Wechsel des Spielraums in Richtung −Z.
const EINGANG := Vector3(-13.0,8.69,-10.65)
const VORPLATZ := Vector3(-13.0,8.575,-8.80)
const KASSE := Vector3(-0.65,1.13,-5.48)
const RAHMEN := Color("244441")
const PETROL := Color("145a5b")
const EICHE := Color("ba9165")
const WALNUSS := Color("654934")
const MESSING := Color("cb9a50")
const LEINEN := Color("f6ead3")
const NACHT := Color("243340")
const ROST := Color("b66241")
const STEIN := Color("917f6d")
const GOLD := Color("ffda94")
var verkauf: Figur
var ladentheke := preload("res://scripts/kassenlade.gd").new()
var _fest: StaticBody3D
var _teile := SurfaceTool.new()
var _glas := SurfaceTool.new()
var _licht := SurfaceTool.new()
var _wuerfel: PackedVector3Array


func innen(p: Vector3) -> bool:
	var q := to_local(p)
	return q.z < -0.02 and q.z > -7.34 and absf(q.x)<3.09 and q.y > -0.19 and q.y<3.19


func baue() -> void:
	if _fest != null:
		return
	name = "LechUndLeinen"
	global_transform = Transform3D(Basis.IDENTITY,EINGANG)
	_fest = StaticBody3D.new()
	_fest.name = "Ladenbau"
	add_child(_fest)
	_wuerfel = BoxMesh.new().get_faces()
	for st: SurfaceTool in [_teile,_glas,_licht]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
	_haus()
	_front()
	_verkaeufe()
	add_child(ladentheke)
	ladentheke.position = KASSE
	ladentheke.baue(5)
	ladentheke.stelle(0,false)
	_schneiderei()
	_beleuchtung()
	var roh := StandardMaterial3D.new()
	roh.vertex_color_use_as_albedo = true
	roh.vertex_color_is_srgb = true
	roh.roughness = 0.67
	roh.cull_mode = BaseMaterial3D.CULL_DISABLED
	_netz(_teile,"Pavillon",roh)
	var fenster := ShaderMaterial.new()
	fenster.shader = Shader.new()
	fenster.shader.code = SCHEIBE
	_netz(_glas,"Schaufenster",fenster)
	var warm := StandardMaterial3D.new()
	warm.albedo_color = Color("fff0d6")
	warm.emission_enabled = true
	warm.emission = Color("ffdc9c")
	warm.emission_energy_multiplier = 1.95
	_netz(_licht,"Lichtleisten",warm)
	_personal()


func _netz(st: SurfaceTool, titel: String, stoff: Material) -> void:
	st.generate_normals()
	st.index()
	var objekt := MeshInstance3D.new()
	objekt.name = titel
	objekt.mesh = st.commit()
	objekt.material_override = stoff
	objekt.visibility_range_end = 145.0
	objekt.visibility_range_end_margin = 8.0
	if st!=_teile:
		objekt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(objekt)
	st.clear()


func _kiste(p: Vector3, mass: Vector3, farbe: Color, basis := Basis.IDENTITY, licht := false) -> void:
	var st := _licht if licht else _teile
	st.set_color(farbe)
	for v in _wuerfel:
		st.add_vertex(p+basis*(mass*v))


func _wand(p: Vector3, mass: Vector3, basis := Basis.IDENTITY) -> void:
	var k := BoxShape3D.new()
	k.size = mass
	var f := CollisionShape3D.new()
	f.shape = k
	f.transform = Transform3D(basis,p)
	_fest.add_child(f)


func _stab(a: Vector3, b: Vector3, dicke: float, ton: Color) -> void:
	var delta := b-a
	_kiste((a+b)*0.5,Vector3(dicke,delta.length(),dicke),ton,Basis(Quaternion(Vector3.UP,delta.normalized())))


func _text(wort: String, p: Vector3, breite: float, farbe: Color, winkel := 0.0) -> void:
	var schild := Label3D.new()
	schild.text = wort
	schild.position = p
	schild.rotation.y = winkel
	schild.modulate = farbe
	schild.font_size = 82
	schild.outline_size = 0
	schild.pixel_size = breite/maxf(1.0,ThemeDB.fallback_font.get_string_size(wort,HORIZONTAL_ALIGNMENT_LEFT,-1,82).x)
	schild.double_sided = false
	schild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	schild.visibility_range_end = 53.0
	add_child(schild)


func _glasfeld(a: Vector3, b: Vector3) -> void:
	var u := Vector3.UP*2.35
	for p: Vector3 in [a,b,a+u, a+u,b,b+u]:
		_glas.add_vertex(p)


func _haus() -> void:
	# Die geneigte Rampe taucht am Fuß in das bestehende Pflaster ein.
	var neigung := Basis(Vector3.RIGHT,atan2(0.172,1.16))
	var rampe := Vector3(0,-0.086,0.58)-neigung.y*0.044
	var mass := Vector3(2.22,0.088,Vector2(1.16,0.172).length())
	_kiste(rampe,mass,EICHE,neigung)
	_wand(rampe,mass,neigung)
	for i in 10:
		_kiste(rampe+neigung.y*0.045+neigung.z*(-0.55+i*0.111),Vector3(2.19,0.003,0.009),WALNUSS,neigung)
	_kiste(Vector3(0,-0.206,-3.70),Vector3(6.30,0.38,7.40),STEIN)
	_wand(Vector3(0,-0.19,-3.70),Vector3(6.30,0.38,7.40))
	for i in 30:
		var holz := EICHE.lerp(WALNUSS,0.13+0.22*fposmod(i*0.624,1.0))
		_kiste(Vector3(-3.045+i*0.21,-0.013,-3.7),Vector3(0.208,0.026,7.4),holz)
	_kiste(Vector3(0,0.004,-0.59),Vector3(1.94,0.008,1.05),RAHMEN)
	_kiste(Vector3(0,0.009,-0.12),Vector3(1.93,0.004,0.015),MESSING)
	_kiste(Vector3(0,1.57,-7.33),Vector3(6.30,3.14,0.14),RAHMEN)
	_wand(Vector3(0,1.57,-7.33),Vector3(6.30,3.14,0.14))
	for s: float in [-1,1]:
		var x := 3.08*s
		_wand(Vector3(x,1.57,-3.7),Vector3(0.14,3.14,7.4))
		_kiste(Vector3(x,0.145,-3.7),Vector3(0.14,0.29,7.36),RAHMEN)
		_kiste(Vector3(x,2.88,-3.7),Vector3(0.14,0.54,7.36),RAHMEN)
		_kiste(Vector3(x,1.38,-5.98),Vector3(0.13,2.58,2.56),EICHE)
		_glasfeld(Vector3(x,0.27,-0.11),Vector3(x,0.27,-4.76))
		for i in 4:
			_kiste(Vector3(x,1.53,-0.082-i*1.555),Vector3(0.15,3.06,0.095),RAHMEN)
		for y: float in [0.29,2.22,2.61]:
			_kiste(Vector3(x,y,-2.36),Vector3(0.15,0.064,4.7),RAHMEN)
		for i in 17:
			_kiste(Vector3(s*3.153,1.51,-4.88-i*0.145),Vector3(0.042,2.43,0.098),WALNUSS)
		_text("LECH  &  LEINEN",Vector3(3.162*s,2.88,-2.34),2.72,LEINEN,PI*0.5*s)
	# Zweifach gefalztes Blechdach mit sichtbaren Sparren und First.
	_kiste(Vector3(0,3.16,-3.69),Vector3(6.54,0.15,7.78),LEINEN)
	_wand(Vector3(0,3.29,-3.69),Vector3(6.54,0.41,7.78))
	for s: float in [-1,1]:
		var b := Basis(Vector3.BACK,-s*0.114)
		var dach := Vector3(s*1.66,3.399,-3.69)
		_kiste(dach,Vector3(3.38,0.107,7.9),NACHT,b)
		for i in 7:
			_kiste(dach+b.x*(i-3)*0.49+b.y*0.061,Vector3(0.023,0.034,7.86),RAHMEN,b)
		_kiste(Vector3(3.26*s,3.145,-3.69),Vector3(0.13,0.17,7.91),MESSING)
	_kiste(Vector3(0,3.615,-3.69),Vector3(0.132,0.094,7.96),RAHMEN)
	for i in 5:
		_kiste(Vector3(0,3.04,-0.49-1.6*i),Vector3(6.11,0.111,0.093),WALNUSS)

func _front() -> void:
	for s: float in [-1,1]:
		var x := 2.115*s
		_wand(Vector3(x,1.56,-0.085),Vector3(2.07,3.12,0.17))
		_kiste(Vector3(x,0.141,-0.085),Vector3(1.95,0.282,0.171),RAHMEN)
		_glasfeld(Vector3(x-0.965,0.27,-0.072),Vector3(x+0.965,0.27,-0.072))
		for y: float in [0.272,2.284]:
			_kiste(Vector3(x,y,-0.085),Vector3(2.035,0.053,0.18),MESSING)
		_kiste(Vector3(s*1.14,1.415,-0.09),Vector3(0.134,2.83,0.18),RAHMEN)
		_kiste(Vector3(s*1.063,1.40,-0.081),Vector3(0.026,2.80,0.18),MESSING)
		# Ausgestellte Stoffmarkise mit kurzem, gestreiftem Volant.
		for i in 11:
			var ton := LEINEN if i%2 else PETROL
			var u := x+(i-5)*0.188
			_kiste(Vector3(u,2.459,0.336),Vector3(0.188,0.032,0.867),ton,Basis(Vector3.RIGHT,0.382))
			_kiste(Vector3(u,2.23,0.725),Vector3(0.188,0.147,0.033),ton)
		_stab(Vector3(s*3.037,1.97,-0.015),Vector3(s*3.037,2.29,0.725),0.032,MESSING)
		_stab(Vector3(s*1.159,1.97,-0.015),Vector3(s*1.159,2.29,0.725),0.032,MESSING)
	_kiste(Vector3(0,2.913,-0.041),Vector3(6.32,0.605,0.226),RAHMEN)
	_wand(Vector3(0,2.91,-0.071),Vector3(2.22,0.60,0.18))
	for y: float in [2.651,3.168]:
		_kiste(Vector3(0,y,0.082),Vector3(6.3,0.022,0.021),MESSING)
	for x: float in [-2.57,2.57]:
		_kiste(Vector3(x,2.912,0.083),Vector3(0.84,0.018,0.022),MESSING)
		_kiste(Vector3(x,2.912,0.105),Vector3(0.137,0.137,0.019),GOLD,Basis(Vector3.BACK,PI/4))
	_text("LECH   &   LEINEN",Vector3(0,2.912,0.097),3.29,LEINEN)
	# Die gläsernen Türflügel stehen hinter den beiden Schaufensterseiten.
	for s: float in [-1,1]:
		var x := 1.172*s
		_glasfeld(Vector3(x,0.049,-0.19),Vector3(x,0.049,-1.15))
		_kiste(Vector3(x,1.24,-1.14),Vector3(0.056,2.48,0.063),RAHMEN)
		for y: float in [0.104,2.397]:
			_kiste(Vector3(x,y,-0.66),Vector3(0.055,0.074,0.967),RAHMEN)
		_kiste(Vector3(1.113*s,1.05,-1.03),Vector3(0.034,0.46,0.035),MESSING)
		_wand(Vector3(x,1.24,-0.663),Vector3(0.061,2.48,0.956))


func _verkaeufe() -> void:
	# Die Kassenschublade wird genau einmal vom vorhandenen Ladensystem gesetzt.
	_kiste(Vector3(0,0.542,-5.48),Vector3(3.30,1.084,0.802),RAHMEN)
	_kiste(Vector3(0,1.098,-5.48),Vector3(3.40,0.064,0.92),LEINEN)
	_wand(Vector3(0,0.565,-5.48),Vector3(3.40,1.13,0.92))
	for i in 33:
		_kiste(Vector3((i-16)*0.1,0.51,-5.066),Vector3(0.046,0.859,0.025),EICHE)
	_kiste(Vector3(0,0.566,-5.036),Vector3(1.159,0.35,0.037),PETROL)
	_text("KASSE",Vector3(0,0.566,-5.01),0.71,LEINEN)
	_kiste(Vector3(0,1.59,-7.203),Vector3(3.85,2.852,0.045),PETROL)
	_text("Lech  &  Leinen",Vector3(0,2.45,-7.169),2.73,LEINEN)
	_text("M O D E    A M    H A U P T P L A T Z",Vector3(0,2.11,-7.169),2.02,GOLD)
	for i in 3:
		_tasche(Vector3(0.42+i*0.39,1.13,-5.56),EICHE if i==1 else RAHMEN,0.87)
	for s: float in [-1,1]:
		var x := s*2.445
		_wand(Vector3(x,1.132,-6.966),Vector3(0.94,2.264,0.53))
		for i in 5:
			var y := 0.21+i*0.493
			_kiste(Vector3(x,y,-6.96),Vector3(1.054,0.055,0.53),WALNUSS)
			for k in 2:
				_stapel(Vector3(x+0.216*(2*k-1),y+0.028,-6.91),i*2+k)
		for u: float in [-0.487,0.487]:
			_kiste(Vector3(x+u,1.18,-6.97),Vector3(0.053,2.32,0.53),EICHE)


func _personal() -> void:
	for i in 2:
		var person := Figur.mensch(3 if i==0 else 0)
		if person == null:
			continue
		person.name = "Verkauf" if i==0 else "Beratung"
		add_child(person)
		person.position = Vector3(-0.74 if i==0 else 0.83,0,-6.466)
		person.rotation.y = PI+(0.19 if i==0 else -0.31)
		person.strassenanimation = true
		person.passe_an()
		person.faerbe({"Human.male_casualsuit01":PETROL,"LightBrown":PETROL,"LightBlue":RAHMEN})
		person.spiele("Idle",0.9 if i==0 else 1.13)
		_wand(person.position+Vector3.UP*0.78,Vector3(0.53,1.56,0.43))
		if i==0:
			verkauf = person


## Elliptische Schnitte statt eckiger Schaufensterpuppen. Die Falten
## laufen vom Taillenband bis zum Saum und werden nach unten breiter.
func _schnitt(p: Vector3, profil: Array, stoff: Color, falte := 0.0, gier := 0.0) -> void:
	var basis := Basis(Vector3.UP,gier)
	var letztes := PackedVector3Array()
	var punkte := 20
	for e: Vector3 in profil:
		var ring := PackedVector3Array()
		for i in punkte:
			var alpha := TAU*i/punkte
			var breite := 1.0+falte*e.x*cos(alpha*7.0)
			ring.append(p+basis*Vector3(e.x*cos(alpha)*breite,e.y,e.z*sin(alpha)*breite))
		if not letztes.is_empty():
			for i in punkte:
				var k := (i+1)%punkte
				_teile.set_color(stoff.darkened(absf(falte)*0.42*fposmod(i*0.623,1.0)))
				for v: Vector3 in [letztes[i],ring[i],ring[k], letztes[i],ring[k],letztes[k]]:
					_teile.add_vertex(v)
		letztes = ring


func _tasche(p: Vector3, ton: Color, mass: float) -> void:
	_kiste(p+Vector3(0,0.132,0)*mass,Vector3(0.295,0.264,0.123)*mass,ton)
	_kiste(p+Vector3(0,0.202,0.064)*mass,Vector3(0.27,0.086,0.011)*mass,ton.lightened(0.15))
	_kiste(p+Vector3(0,0.156,0.071)*mass,Vector3(0.038,0.041,0.011)*mass,MESSING)
	for i in 8:
		var a := PI*i/8.0
		var b := PI*(i+1)/8.0
		_stab(p+Vector3(cos(a)*0.10,0.26+sin(a)*0.115,0)*mass,
			p+Vector3(cos(b)*0.10,0.26+sin(b)*0.115,0)*mass,0.014*mass,WALNUSS)


func _stapel(p: Vector3, nr: int) -> void:
	for k in range(3+nr%2):
		var stoff := Color(Spieler.STOFFE[(nr+k)%Spieler.STOFFE.size()][1])
		var q := p+Vector3(sin(nr+k*12.7)*0.012,k*0.068+0.031,0.0)
		_kiste(q,Vector3(0.379,0.062,0.30),stoff)
		_kiste(q+Vector3(0,0,0.151),Vector3(0.31,0.038,0.009),stoff.darkened(0.076))
		_kiste(q+Vector3(0,0.032,0.0),Vector3(0.068,0.004,0.313),LEINEN)

func _puppe(p: Vector3, nr: int, gier: float) -> void:
	var stoff := Color(Spieler.STOFFE[nr][1])
	var basis := Basis(Vector3.UP,gier)
	_kiste(p+Vector3.UP*0.022,Vector3(0.39,0.044,0.32),WALNUSS,basis)
	_kiste(p+Vector3.UP*0.68,Vector3(0.048,1.34,0.048),MESSING)
	_schnitt(p,[Vector3(0.155,1.38,0.108),Vector3(0.073,1.47,0.067),
		Vector3(0.072,1.58,0.066),Vector3(0.006,1.60,0.005)],EICHE,0.0,gier)
	if nr==1:
		_schnitt(p,[Vector3(0.339,0.37,0.258),Vector3(0.279,0.678,0.203),
			Vector3(0.19,0.891,0.142),Vector3(0.151,1.03,0.122)],stoff,0.37,gier)
	else:
		for x: float in [-0.108,0.108]:
			_schnitt(p+basis.x*x,[Vector3(0.088,0.156,0.077),Vector3(0.081,0.527,0.09),
				Vector3(0.114,0.878,0.142),Vector3(0.106,1.01,0.094)],NACHT,0.17,gier)
	_schnitt(p,[Vector3(0.211,0.884,0.156),Vector3(0.163,1.037,0.131),
		Vector3(0.218,1.30,0.163),Vector3(0.251,1.408,0.124),Vector3(0.08,1.468,0.082)],
		stoff,0.108,gier)
	_schnitt(p,[Vector3(0.175,0.999,0.144),Vector3(0.167,1.043,0.140)],WALNUSS,0,gier)
	for s: float in [-1,1]:
		var schulter := p+basis*Vector3(0.222*s,1.402,0.0)
		var arm := schulter+basis*Vector3(0.049*s,-0.233,0.007)
		_stab(schulter,arm,0.116,stoff)
		_stab(p+basis*Vector3(0.111*s,1.451,0.092),p+basis*Vector3(0,1.301,0.169),0.041,LEINEN)
	for i in 4:
		_kiste(p+basis*Vector3(0,1.26-i*0.061,0.165-i*0.007),Vector3.ONE*0.016,MESSING)
	if nr==1:
		_schnitt(p,[Vector3(0.169,1.565,0.147),Vector3(0.17,1.581,0.148),
			Vector3(0.109,1.591,0.10),Vector3(0.09,1.692,0.081),Vector3(0.005,1.693,0.004)],LEINEN,0,gier)


func _schneiderei() -> void:
	for s: float in [-1,1]:
		var x := 2.118*s
		var schau := Vector3(x,0.152,-0.678)
		_kiste(schau,Vector3(1.74,0.304,0.969),RAHMEN)
		_kiste(schau+Vector3.UP*0.15,Vector3(1.768,0.034,0.993),EICHE)
		_wand(Vector3(x,0.871,-0.676),Vector3(1.76,1.742,0.985))
		_puppe(Vector3(x-s*0.247,0.32,-0.736),1 if s<0.0 else 5,-0.24*s)
		var podest := Vector3(x+0.497*s,0.45,-0.543)
		_kiste(podest,Vector3(0.452,0.259,0.432),WALNUSS)
		_tasche(podest+Vector3.UP*0.13,ROST if s>0 else PETROL,1.15)
		_stapel(Vector3(x+0.151*s,0.32,-0.383),1 if s>0 else 3)
		# Seitliche Kleiderständer mit gebogenen Haken und Holzkleiderbügeln.
		var stange := x+s*0.35
		_kiste(Vector3(stange,0.086,-3.16),Vector3(0.941,0.172,2.77),WALNUSS)
		_wand(Vector3(stange,0.973,-3.16),Vector3(0.941,1.946,2.77))
		for z: float in [-1.84,-4.48]:
			_stab(Vector3(stange,0.12,z),Vector3(stange,2.013,z),0.038,MESSING)
		_kiste(Vector3(stange,1.986,-3.16),Vector3(0.048,0.041,2.71),MESSING)
		for i in 9:
			var p := Vector3(stange,1.84,-2.085-0.266*i)
			var f := Color(Spieler.STOFFE[(i+(3 if s>0 else 0))%6][1])
			_stab(p,p+Vector3(0,0.176,0),0.012,MESSING)
			var b := Basis(Vector3.UP,0.228*s)
			_schnitt(p,[Vector3(0.256,-1.082+0.11*(i%3),0.077),Vector3(0.226,-0.575,0.073),
				Vector3(0.293,-0.20,0.079),Vector3(0.075,-0.053,0.063)],f,0.17,0.228*s)
			for k: float in [-1,1]:
				var u := p+b*Vector3(k*0.311,-0.18,0)
				_stab(p,u,0.034,EICHE)
				_stab(u,u+b*Vector3(k*0.048,-0.304,0),0.093,f)
	# Seitliche Rücksprünge neben der Kasse bilden zwei Beratungsplätze.
	for s: float in [-1,1]:
		_kiste(Vector3(2.963*s,1.536,-5.75),Vector3(0.082,1.812,1.361),RAHMEN)
		_kiste(Vector3(2.903*s,1.536,-5.75),Vector3(0.041,1.68,1.215),LEINEN)
		for i in 5:
			var q := Vector3(2.856*s,1.474,-5.236-i*0.253)
			_kiste(q,Vector3(0.042,0.717+(i%3)*0.18,0.211),Color(Spieler.STOFFE[i+1][1]))


func _beleuchtung() -> void:
	for z: float in [-1.310,-3.738,-5.75]:
		_kiste(Vector3(0,3.027,z),Vector3(3.76,0.061,0.119),RAHMEN)
		_kiste(Vector3(0,2.992,z),Vector3(3.65,0.028,0.083),GOLD,Basis.IDENTITY,true)
	for s: float in [-1,1]:
		_kiste(Vector3(2.109*s,2.798,-0.567),Vector3(1.54,0.065,0.10),GOLD,Basis.IDENTITY,true)
		var h := Vector3(1.264*s,2.619,-5.371)
		_stab(h,h+Vector3.UP*0.48,0.017,WALNUSS)
		_schnitt(h,[Vector3(0.191,-0.096,0.191),Vector3(0.082,0.063,0.082),
			Vector3(0.036,0.096,0.036)],MESSING)
		_kiste(h-Vector3.UP*0.095,Vector3(0.20,0.057,0.20),GOLD,Basis.IDENTITY,true)
	for z: float in [-1.32,-5.26]:
		var lampe := OmniLight3D.new()
		lampe.position = Vector3(0,2.62,z)
		lampe.light_color = Color("ffe1b5")
		lampe.light_energy = 1.53
		lampe.omni_range = 4.12
		lampe.shadow_enabled = false
		lampe.distance_fade_enabled = true
		lampe.distance_fade_begin = 31.0
		lampe.distance_fade_length = 9.0
		add_child(lampe)


const SCHEIBE := """
shader_type spatial;
render_mode cull_disabled,blend_mix;
global uniform float nacht;
global uniform float naesse;
void fragment() {
	float fresnel = pow(clamp(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),3.5);
	ALBEDO = mix(vec3(0.17,0.26,0.28),vec3(0.038,0.093,0.115),nacht);
	ALPHA = 0.102+0.39*fresnel+0.042*naesse;
	METALLIC = 0.18;
	ROUGHNESS = 0.132-0.037*naesse;
	SPECULAR = 0.73;
}
"""
