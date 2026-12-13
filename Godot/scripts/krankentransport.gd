extends AnimatableBody3D
## Krankentransport mit fahrbarem Aufbau und Rollstuhllift. Lokale X-Achse zeigt vom Kühler zum Heck.
const WEISS := "#f1f2e9"
const ROT := "#e44325"
const GELB := "#ede454"
const GUMMI := "#242931"
const GLAS := "#244357"
const ALU := "#909ca1"
const BLAU := "#146ad1"

const LICHT := "#f5fbff"
const POLSTER := "#226b78"
const ANTHRAZIT := "#363f49"
const BODEN := 0.755
const HUB_X := 3.74
var _glas := ShaderMaterial.new()
var _raeder: Array[MeshInstance3D] = []
var _hub := Node3D.new()
var _arme: Array[Node3D] = []
var _licht := OmniLight3D.new()
var _fahrer: Figur
var _teile := {}
var _tuer: Array[Node3D] = []
var oeffnung := 0.0
var offen := false


func _teil(x: float, y: float, z: float, l: float, h: float, b: float, farbe: String, neigung := 0.0) -> void:
	if not _teile.has(farbe):
		var liste: Array[Transform3D] = []
		_teile[farbe] = liste
	var form := Basis(Vector3.BACK, neigung) * Basis.from_scale(Vector3(l,h,b))
	_teile[farbe].append(Transform3D(form,Vector3(x,y,z)))


func _abschliessen(eltern: Node3D) -> void:
	var modell := Brueckenmodell.new()
	for farbe: String in _teile:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(farbe)
		m.roughness = 0.68 if farbe == GUMMI else 0.35
		if farbe == BLAU:
			m.roughness = 0.16
			m.metallic = 0.37
		if farbe in [WEISS,ROT]:
			m.roughness = 0.27
			m.clearcoat_enabled = true
			m.clearcoat = 0.43
		elif farbe == ALU:
			m.metallic = 0.65
		elif farbe == LICHT:
			m.emission_enabled = true
			m.emission = Color("#b5d5e8")
		modell._sammelnetz(eltern, _teile[farbe], _glas if farbe == GLAS else m)
	_teile.clear()


func _schrift(text: String, p: Vector3, winkel: float, groesse: float, ton: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = groesse
	label.outline_size = 0
	label.shaded = true
	label.modulate = Color(ton)
	label.position = p
	label.rotation.y = winkel
	label.visibility_range_end = 70.0
	add_child(label)



# Abgerundete Querschnitte entlang der Fahrzeugachse. Jeder Spant beschreibt
# x, Unterkante, Oberkante, halbe Breite und den Radius der vier Kanten.
func _haut(spanten: Array, farbe: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alt := PackedVector3Array()
	for daten: Array in spanten:
		var ring := PackedVector3Array()
		var r: float = daten[4]
		for j in 4:
			var cy: float = daten[2]-r if j < 2 else daten[1]+r
			var cz: float = (daten[3]-r) * (1 if j in [0,3] else -1)
			for segment in 5:
				var w := (j+segment/4.0)*PI/2.0
				ring.append(Vector3(daten[0], cy+r*sin(w), cz+r*cos(w)))
		for i in ring.size():
			var n := (i+1)%ring.size()
			if not alt.is_empty():
				# Explizite Randnormalen vermeiden dunkle Dreiecke auf langen Blechen.
				for e in [0,3,1,0,2,3]:
					var index := i if e<2 else n
					var w := (floori(index/5.0) + (index%5)/4.0)*PI/2.0
					var achse := ring[index]-alt[index]
					var ny := sin(w)
					var nz := cos(w)
					st.set_normal(Vector3(-(ny*achse.y+nz*achse.z)/achse.x,ny,nz).normalized())
					st.add_vertex(alt[index] if e%2==0 else ring[index])
			if alt.is_empty() or daten == spanten.back():
				st.set_normal(Vector3.LEFT if alt.is_empty() else Vector3.RIGHT)
				st.add_vertex(Vector3(daten[0],(daten[1]+daten[2])*0.5,0))
				st.add_vertex(ring[n] if alt.is_empty() else ring[i])
				st.add_vertex(ring[i] if alt.is_empty() else ring[n])
		alt = ring
	st.index()
	var haut := MeshInstance3D.new()
	haut.mesh = st.commit()
	var lack := StandardMaterial3D.new()
	lack.albedo_color = Color(farbe)
	lack.roughness = 0.28 if farbe == WEISS else 0.58
	lack.cull_mode = BaseMaterial3D.CULL_DISABLED
	haut.material_override = lack
	add_child(haut)


func _scheibe(punkte: Array, normal: Vector3) -> void:
	var fenster := SurfaceTool.new()
	fenster.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0,1,2,0,2,3]:
		fenster.set_normal(normal)
		fenster.add_vertex(punkte[i])
	var scheibe := MeshInstance3D.new()
	scheibe.mesh = fenster.commit()
	scheibe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scheibe.material_override = _glas
	add_child(scheibe)


func _ready() -> void:
	sync_to_physics = false
	_glas.shader = preload("res://shader/ktwglas.gdshader")
	_glas.set_shader_parameter("panorama",preload("res://texturen/gegenblick_klinikum.jpg"))
	_teil(0,0.43,0,5.64,0.22,1.60,GUMMI)
	_kabine()
	_koffer()
	_innenraum()
	_abschliessen(self)
	_heck()
	_buehne()
	var form := BoxShape3D.new()
	form.size = Vector3(5.9,2.38,2.04)
	var cs := CollisionShape3D.new()
	cs.shape = form
	cs.position.y = 1.34
	add_child(cs)


func _kabine() -> void:
	_haut([[-2.96,0.61,1.13,0.73,0.09],[-2.89,0.54,1.18,0.88,0.10],
		[-2.67,0.53,1.235,0.959,0.08],[-2.28,0.52,1.303,0.981,0.06],
		[-0.80,0.51,1.303,0.981,0.06]],WEISS)
	_haut([[-3.035,0.36,0.72,0.76,0.065],[-2.96,0.33,0.75,0.93,0.09],
		[-2.73,0.33,0.74,0.988,0.06],[-2.47,0.37,0.72,0.99,0.05]],GUMMI)
	_haut([[-1.735,2.11,2.18,0.865,0.03],[-1.58,2.11,2.32,0.946,0.089],
		[-1.12,2.11,2.56,0.99,0.15],[-0.68,2.11,2.66,1.033,0.15]],WEISS)
	_scheibe([Vector3(-2.315,1.291,-0.93),Vector3(-1.69,2.14,-0.869),
		Vector3(-1.69,2.14,0.869),Vector3(-2.315,1.291,0.93)],Vector3(-0.81,0.59,0))
	_teil(-2.31,1.317,0,0.047,0.055,1.81,GUMMI,-0.63)
	_teil(-1.706,2.112,0,0.041,0.059,1.77,GUMMI,-0.63)
	_teil(-2.06,1.295,0,0.46,0.19,1.79,ANTHRAZIT)
	_teil(-1.94,1.407,0.46,0.25,0.098,0.47,GUMMI)
	# Lenkrad und Nabe.
	for j in 20:
		var a := TAU*j/20.0
		_teil(-1.78+cos(a)*0.129,1.46+cos(a)*0.118,0.46+sin(a)*0.177,0.049,0.046,0.06,GUMMI)
	_teil(-1.78,1.46,0.46,0.119,0.10,0.31,GUMMI,0.71)
	_teil(-1.252,2.545,0,0.27,0.068,1.73,ANTHRAZIT)
	_teil(-1.25,2.625,0,0.243,0.114,1.695,BLAU)
	_teil(-1.25,2.691,0,0.254,0.023,1.70,ALU)
	_teil(-1.377,2.623,0,0.016,0.097,0.73,WEISS)
	_teil(-2.967,0.953,0,0.042,0.41,1.13,GUMMI)
	for j in 5:
		_teil(-2.997,0.797+j*0.079,0,0.025,0.016,0.97+j*0.043,ALU)
	for j in 13:
		_teil(-3.045,0.431,-0.48+j*0.08,0.03,0.103,0.021,ANTHRAZIT)
	_teil(-3.053,0.607,0,0.032,0.134,0.561,WEISS)
	_teil(-3.075,0.607,0.254,0.016,0.131,0.046,BLAU)
	_schrift("LL  KT 69",Vector3(-3.078,0.61,0),-PI/2,0.00145,GUMMI)
	for s: float in [-1.0,1.0]:
		_scheibe([Vector3(-2.28,1.286,0.945*s),Vector3(-1.68,2.132,0.89*s),
			Vector3(-0.85,2.132,0.89*s),Vector3(-0.85,1.286,0.945*s)],Vector3(0,0.065,s).normalized())
		_teil(-2.0,1.70,0.906*s,0.137,1.064,0.121,GUMMI,-0.636)
		_teil(-2.0,1.70,0.923*s,0.077,1.086,0.11,WEISS,-0.636)
		_teil(-1.61,1.712,0.921*s,0.035,0.842,0.067,GUMMI)
		_teil(-0.897,1.706,0.91*s,0.11,0.852,0.12,GUMMI)
		_teil(-1.57,1.307,0.953*s,1.41,0.056,0.053,GUMMI)
		_teil(-1.27,2.103,0.897*s,0.84,0.045,0.052,GUMMI)
		_teil(-2.266,1.402,s*0.444,0.029,0.028,0.671,GUMMI)
		_teil(-2.297,1.369,s*0.622,0.031,0.071,0.034,GUMMI,-0.63)
		_teil(-1.288,1.386,s*0.458,0.136,0.699,0.496,ANTHRAZIT,-0.11)
		_teil(-1.23,1.817,s*0.458,0.131,0.211,0.296,GUMMI)
		_teil(-2.893,1.013,0.753*s,0.146,0.243,0.373,ANTHRAZIT)
		_teil(-2.949,1.053,0.757*s,0.061,0.131,0.32,ALU)
		for j in 2:
			var z := (0.685+j*0.136)*s
			_teil(-2.985,1.062,z,0.016,0.101,0.102,LICHT)
		for j in 5:
			_teil(-1.378,2.625,(0.426+j*0.089)*s,0.02,0.069,0.052,"#528adc")
		_teil(-1.25,2.474,0.674*s,0.129,0.167,0.081,ANTHRAZIT)
		_teil(-1.24,2.402,0.752*s,0.468,0.031,0.069,ALU,0.403)
		_teil(-1.217,2.344,0.968*s,0.48,0.048,0.053,ROT,0.385)
		_teil(-2.949,0.942,0.812*s,0.079,0.043,0.186,"#ffab38")
		_teil(-3.014,0.482,0.727*s,0.055,0.075,0.125,LICHT)
		_teil(-1.86,1.553,1.071*s,0.116,0.07,0.325,GUMMI)
		_teil(-1.86,1.71,1.215*s,0.163,0.364,0.153,GUMMI)
		_teil(-1.775,1.73,1.215*s,0.016,0.282,0.133,ALU)
		_teil(-1.86,1.602,1.298*s,0.129,0.031,0.018,"#ffa32e")
		_teil(-1.205,0.561,0.901*s,0.82,0.28,0.169,WEISS)
		_teil(-1.766,1.02,0.988*s,1.843,0.359,0.013,ROT)
		_teil(-1.327,0.736,0.988*s,0.9,0.069,0.012,GELB)
		_teil(-1.117,1.224,0.995*s,0.198,0.051,0.04,GUMMI)
		_teil(-0.911,0.91,0.998*s,0.014,0.73,0.012,GUMMI)
		_teil(-1.719,1.10,0.998*s,0.012,0.352,0.012,GUMMI)
		_teil(-1.32,0.44,0.999*s,0.81,0.057,0.125,GUMMI)
		_schrift("KT 69",Vector3(-1.293,1.029,1.002*s),PI if s<0 else 0.0,0.0024,WEISS)

func _koffer() -> void:
	_teil(-0.78,1.58,0,0.15,2.15,2.07,WEISS)
	_teil(1.01,0.66,0,3.64,0.19,2.03,ALU)
	_haut([[-0.89,2.48,2.65,1.032,0.077],[-0.72,2.47,2.72,1.066,0.112],
		[2.79,2.47,2.72,1.066,0.112],[2.92,2.47,2.658,1.025,0.08]],WEISS)
	_teil(2.87,0.47,0,0.22,0.099,1.91,GUMMI)
	var radien := Wagenmesh.radlagen("kombi")
	for s: float in [-1.0,1.0]:
		# Geteilte Seitenwand mit durchbrochener Fensterlaibung.
		_teil(1.03,0.978,0.994*s,3.74,0.796,0.115,WEISS)
		_teil(1.03,2.305,0.994*s,3.74,0.426,0.115,WEISS)
		_teil(-0.733,1.734,0.994*s,0.214,0.716,0.115,WEISS)
		_teil(1.855,1.734,0.994*s,2.09,0.716,0.115,WEISS)
		for x in [-0.63,0.09,0.81]:
			_teil(x,1.734,1.043*s,0.056,0.73,0.082,GUMMI)
		for y in [1.38,2.084]:
			_teil(0.09,y,1.043*s,1.475,0.052,0.082,GUMMI)
		_scheibe([Vector3(-0.63,1.38,1.045*s),Vector3(-0.63,2.084,1.045*s),
			Vector3(0.81,2.084,1.045*s),Vector3(0.81,1.38,1.045*s)],Vector3.BACK*s)
		for x in [-0.773,0.934,2.838]:
			_teil(x,1.512,1.077*s,0.017,1.814,0.022,ALU)
		for y in [0.653,2.364]:
			_teil(1.024,y,1.06*s,3.748,0.029,0.021,ALU)
		for x in [-0.48,0.39,1.5,2.54]:
			_teil(x,2.36,1.081*s,0.125,0.046,0.025,LICHT)
		_teil(0.68,1.304,1.084*s,0.182,0.052,0.032,GUMMI)
		_teil(0.045,0.461,1.01*s,1.42,0.075,0.19,GUMMI)
		_teil(0.045,0.50,1.063*s,1.42,0.031,0.127,ALU)
		for i in 4:
			_teil(2.51,1.308+0.04*i,1.067*s,0.342,0.017,0.025,ANTHRAZIT)
		_teil(1.03,2.47,1.06*s,3.75,0.10,0.021,ROT)
		_teil(1.03,1.01,1.06*s,3.75,0.38,0.025,ROT)
		_teil(1.03,0.73,1.06*s,3.75,0.073,0.025,GELB)
		_teil(2.64,2.59,1.065*s,0.38,0.17,0.046,BLAU)
		_teil(2.905,1.04,0.975*s,0.09,0.43,0.136,"#a81718")
		_teil(2.915,1.17,0.975*s,0.095,0.09,0.141,"#ffa32e")
		_teil(0.09,0.51,0.94*s,1.86,0.25,0.18,WEISS)
		_teil(2.56,0.51,0.94*s,0.65,0.25,0.18,WEISS)
		var winkel := PI if s < 0 else 0.0
		_schrift("KRANKENTRANSPORT",Vector3(1.03,1.01,1.08*s),winkel,0.00425,WEISS)
		_schrift("LaLaBerg", Vector3(1.84,1.85,1.061*s),winkel,0.0047,"#244563")
		_schrift("Patientenfahrdienst", Vector3(1.84,1.56,1.061*s),winkel,0.00265,ROT)
		for i in 2:
			# Dunkle Radhauskante.
			var achse := -2.055 if i == 0 else 1.66
			for j in 12:
				var bogenwinkel := (j+0.5)*PI/12.0
				var z := 1.09 if i == 1 else 1.048
				_teil(achse+cos(bogenwinkel)*0.411,0.369+sin(bogenwinkel)*0.411,z*s,
						0.074,0.119,0.047,GUMMI,bogenwinkel)
			var rad := MeshInstance3D.new()
			rad.mesh = Wagenmesh.rad_netz("kombi",i,s<0.0)
			rad.position = Vector3(achse,0.369,s*0.99)
			rad.scale = Vector3.ONE * (0.369 / radien[i*2].w)
			add_child(rad)
			_raeder.append(rad)


func _innenraum() -> void:
	# Freier Mittelgang, eingelassene Rollstuhlschienen und klappbarer Begleitsitz.
	_teil(1.064,0.751,0,3.522,0.009,1.889,ANTHRAZIT)
	for s: float in [-1.0,1.0]:
		_teil(1.35,0.758,0.314*s,2.98,0.006,0.051,ALU)
		for i in 23:
			_teil(2.78-i*0.126,0.762,0.314*s,0.039,0.004,0.019,GUMMI)
		_teil(1.045,2.452,0.533*s,3.27,0.042,0.14,ALU)
		_teil(1.045,2.424,0.533*s,3.18,0.016,0.103,LICHT)
		_teil(1.12,2.274,0.786*s,3.56,0.318,0.311,"#c8d7d6")
		for i in 5:
			var x := -0.322+i*0.709
			_teil(x,2.273,0.617*s,0.678,0.294,0.023,WEISS)
			_teil(x,2.193,0.589*s,0.162,0.036,0.034,ANTHRAZIT)
		_teil(2.611,1.67,0.811*s,0.043,0.806,0.045,GELB)
		for y in [1.274,2.062]:
			_teil(2.611,y,0.893*s,0.058,0.052,0.18,GUMMI)
	_teil(0.574,1.034,-0.745,2.431,0.556,0.362,"#cddbdd")
	_teil(0.574,1.327,-0.74,2.46,0.038,0.391,POLSTER)
	for i in 4:
		for j in 3:
			var x := -0.31+i*0.59
			_teil(x,0.85+j*0.18,-0.556,0.562,0.165,0.038,WEISS)
			_teil(x,0.864+j*0.18,-0.525,0.196,0.033,0.037,POLSTER)
	_teil(1.385,1.68,-0.823,0.552,0.384,0.181,ANTHRAZIT)
	_teil(1.385,1.68,-0.721,0.45,0.279,0.025,"#132c3b")
	for i in 9:
		_teil(1.22+i*0.041,1.67,-0.703,0.021,0.04+0.126*absf(sin(i)),0.014,"#51e6ca")
	_teil(-0.596,1.56,0,0.23,1.58,1.83,"#c4d1d5")
	_teil(-0.457,1.777,0,0.066,0.581,0.81,ANTHRAZIT)
	_teil(-0.416,1.777,0,0.036,0.49,0.732,"#4d7789")
	# Sockel, Griffe und Gurtschloss des Klappsitzes.
	_teil(1.642,1.402,0.909,0.594,1.16,0.078,ANTHRAZIT)
	_teil(1.562,1.372,0.618,0.097,0.124,0.044,GUMMI)
	_teil(1.562,1.412,0.593,0.08,0.039,0.022,ROT)
	for x in [1.32,1.97]:
		_teil(x,1.48,0.726,0.032,0.615,0.042,ALU)
		for y in [1.19,1.764]:
			_teil(x,y,0.818,0.043,0.061,0.213,ANTHRAZIT)
	for i in 6:
		_teil(0.1+0.081*i,2.461,0.0,0.047,0.014,0.341,ANTHRAZIT)
	_teil(1.16,2.466,0,0.592,0.014,0.297,ALU)
	_teil(1.16,2.451,0,0.532,0.019,0.223,LICHT)
	_teil(2.12,1.80,-0.89,0.433,0.22,0.142,GUMMI)
	for i in 5:
		_teil(1.982+0.07*i,1.802,-0.808,0.044,0.062,0.024,[ROT,GELB,LICHT,LICHT,POLSTER][i])
	_teil(1.642,1.562,0.81,0.542,0.906,0.162,POLSTER)
	_teil(1.642,1.21,0.672,0.546,0.325,0.103,POLSTER)
	_teil(1.642,1.596,0.716,0.061,0.831,0.027,GUMMI)
	_licht.position = Vector3(1.414,2.232,0.0)
	_licht.light_color = Color("#e2f6ff")
	_licht.omni_range = 2.65
	_licht.light_energy = 0.91
	add_child(_licht)


func _heck() -> void:
	_teil(2.93,2.579,0,0.065,0.156,1.864,WEISS)
	_teil(2.97,2.61,0,0.032,0.054,0.483,"#a11717")
	_teil(2.97,2.511,0,0.058,0.051,0.088,GUMMI)
	for s: float in [-1.0,1.0]:
		_teil(2.909,1.667,0.967*s,0.043,1.627,0.115,ALU)
		for j in 4:
			_teil(2.967,0.892+j*0.101,0.968*s,0.047,0.081,0.119,
				["#a81718",LICHT,"#a81718","#ffa32e"][j])
	_abschliessen(self)
	for s: float in [-1.0,1.0]:
		var tuer := Node3D.new()
		tuer.position = Vector3(2.92,0,0.90*s)
		add_child(tuer)
		_tuer.append(tuer)
		_teil(0,1.05,-0.45*s,0.085,0.802,0.885,WEISS)
		_teil(0,2.336,-0.45*s,0.085,0.315,0.885,WEISS)
		for z in [-0.83,-0.072]:
			_teil(0,1.815,z*s,0.086,0.728,0.126,WEISS)
			_teil(0,1.815,(z+0.062 if z< -0.5 else z-0.062)*s,0.103,0.779,0.058,GUMMI)
		for y in [1.451,2.179]:
			_teil(0,y,-0.45*s,0.101,0.058,0.683,GUMMI)
		_teil(0,1.815,-0.45*s,0.008,0.721,0.641,GLAS)
		_teil(-0.055,1.027,-0.45*s,0.031,0.571,0.736,"#b9c9d0")
		_teil(-0.092,1.208,-0.45*s,0.048,0.055,0.52,GUMMI)
		_teil(0.05,1.018,-0.45*s,0.03,0.353,0.88,ROT)
		_teil(0.05,0.73,-0.45*s,0.028,0.073,0.887,GELB)
		_teil(0.046,1.56,-0.892*s,0.017,1.828,0.014,ANTHRAZIT)
		for j in 4:
			_teil(0.074,1.018,(-0.151-0.181*j)*s,0.014,0.348,0.068,GELB)
			_teile[GELB][-1].basis = Basis(Vector3.RIGHT,0.441*s) * _teile[GELB][-1].basis
		_teil(0.077,1.352,-0.788*s,0.058,0.151,0.047,GUMMI)
		for y in [0.869,1.306,2.31]:
			_teil(0.057,y,0,0.057,0.14,0.152,ALU)
		_abschliessen(tuer)
	_teil(3.012,0.542,0,0.029,0.145,0.591,WEISS)
	_abschliessen(self)
	_schrift("LL  KT 69",Vector3(3.037,0.542,0),PI/2,0.00146,GUMMI)

func _buehne() -> void:
	_hub.name = "Hublift"
	add_child(_hub)
	_teil(0,-0.045,0,1.788,0.085,1.084,ANTHRAZIT)
	for j in 21:
		_teil(-0.849+0.084*j,-0.008,0,0.066,0.016,1.028,ALU)
	for s: float in [-1.0,1.0]:
		_teil(0,0.015,0.525*s,1.793,0.066,0.041,GELB)
		_teil(0.599,0.239,0.544*s,0.074,0.478,0.051,GUMMI)
		_teil(0.33,0.473,0.544*s,0.604,0.046,0.045,GELB)
	_teil(0.933,-0.016,0,0.165,0.022,1.012,GELB,-0.15)
	_abschliessen(_hub)
	for s: float in [-1.0,1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(2.82,0.52,0.585*s)
		add_child(arm)
		_arme.append(arm)
		_teil(0.5,0,0,1.0,0.079,0.062,ALU)
		_abschliessen(arm)
	lift(0,0)
	_licht.visible = false


func lift(auszug: float, hub: float) -> void:
	_hub.visible = auszug > 0
	_hub.position = Vector3(HUB_X,lerpf(0.041,BODEN,hub),0)
	_hub.scale.x = maxf(0.001,auszug)
	_hub.position.x -= (1.0-auszug)*0.89
	for arm in _arme:
		arm.visible = _hub.visible
		var d := Vector2(1.515*auszug,_hub.position.y-0.53)
		arm.rotation.z = d.angle()
		arm.scale.x = d.length()


func rollen(strecke: float, lenkung: float) -> void:
	for i in _raeder.size():
		var rad := _raeder[i]
		rad.rotation.y = lenkung if i%2 == 0 else 0.0
		rad.rotation.z += strecke/0.369


func _physics_process(delta: float) -> void:
	if _fahrer == null and Figur.mensch_verfuegbar() and Engine.get_physics_frames()%12 == 0:
		var kamera := get_viewport().get_camera_3d()
		if kamera and kamera.global_position.distance_squared_to(global_position)<2500 and Figur.mensch_bereit(2):
			_fahrer = Figur.mensch(2)
			if _fahrer:
				add_child(_fahrer)
				_fahrer.position = Vector3(-1.451,0.68,0.458)
				_fahrer.rotation.y = PI/2
				_fahrer.strassenanimation = true
				_fahrer.bankhaltung(true)
				if _fahrer.echt:
					_fahrer._anim.mixer_applied.connect(_fahrer._sitz_ausrichten.bind(0.468))
					_fahrer._anim.advance(0.3)
	var ziel := 1.0 if offen else 0.0
	if oeffnung == ziel:
		return
	oeffnung = move_toward(oeffnung,ziel,delta*0.73)
	_licht.visible = oeffnung > 0.0
	for i in 2:
		_tuer[i].rotation.y = (1.0 if i == 0 else -1.0) * 1.93 * smoothstep(0.0,1.0,oeffnung)
