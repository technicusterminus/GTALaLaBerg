extends Node3D
## Krankentransport am Halteplatz. Lokale X-Achse zeigt vom Kühler zum Heck.
const WEISS := "#f1f2e9"
const ROT := "#e44325"
const GELB := "#ede454"
const GUMMI := "#242931"
const GLAS := "#244357"
const ALU := "#909ca1"
const BLAU := "#146ad1"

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
		if farbe == GLAS or farbe == BLAU:
			m.roughness = 0.16
			m.metallic = 0.37
		modell._sammelnetz(eltern, _teile[farbe], m)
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


func _ready() -> void:
	# Chassis, geneigte Frontscheibe, Motorhaube und Kabinendach.
	_teil(0,0.43,0,5.74,0.24,1.70,GUMMI)
	_teil(-1.80,0.99,0,2.14,0.56,1.94,WEISS)
	_teil(-2.59,1.25,0,0.65,0.13,1.93,WEISS,0.16)
	_teil(-1.97,1.70,0,0.11,1.10,1.87,GLAS,-0.61)
	# Seitliche Trapezscheiben schließen bündig am schrägen A-Holm ab.
	var fenster := SurfaceTool.new()
	fenster.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0,1.0]:
		var z := 0.944*s
		var ecken := [Vector3(-2.254,1.259,z), Vector3(-1.674,2.113,z),
				Vector3(-0.861,2.113,z),Vector3(-0.861,1.259,z)]
		for i in [0,1,2,0,2,3]:
			fenster.set_normal(Vector3.BACK*s)
			fenster.add_vertex(ecken[i])
	var scheiben := MeshInstance3D.new()
	scheiben.mesh = fenster.commit()
	var glas := StandardMaterial3D.new()
	glas.cull_mode = BaseMaterial3D.CULL_DISABLED
	glas.roughness = 0.16
	glas.albedo_color = Color(GLAS)
	scheiben.material_override = glas
	add_child(scheiben)
	_teil(-1.23,2.16,0,0.97,0.18,1.95,WEISS)
	_teil(-1.17,2.33,0,1.04,0.28,1.94,WEISS,0.20)
	_teil(-1.24,2.55,0,0.27,0.13,1.68,BLAU)
	_teil(-2.90,0.97,0,0.07,0.39,1.17,GUMMI)
	for j in 4:
		_teil(-2.94,0.83+j*0.083,0,0.025,0.018,1.09,ALU)
	_teil(-2.87,0.58,0,0.22,0.26,1.97,GUMMI)
	_teil(-2.99,0.62,0,0.025,0.122,0.53,WEISS)
	_schrift("LL  KT 69",Vector3(-3.007,0.62,0),-PI/2,0.00145,GUMMI)
	# Kofferaufbau mit offenem Innenraum, Liege und Schränken.
	_teil(-0.78,1.58,0,0.15,2.15,2.07,WEISS)
	_teil(1.01,0.66,0,3.64,0.19,2.03,ALU)
	_teil(1.03,2.61,0,3.79,0.16,2.11,WEISS)
	_teil(2.91,0.47,0,0.38,0.10,1.91,GUMMI)
	_teil(0.95,0.99,0.29,2.11,0.43,0.58,ALU)
	_teil(0.95,1.26,0.29,2.16,0.13,0.68,"#3898a9")
	_teil(0.14,1.38,0.29,0.47,0.12,0.59,WEISS, -0.12)
	for i in 4:
		_teil(0.33,0.92+i*0.308,-0.73,1.74,0.285,0.41,"#d7e4df")
		_teil(1.22,1.01+i*0.308,-0.73,0.055,0.044,0.17,GUMMI)
	var radien := Wagenmesh.radlagen("kombi")
	for s: float in [-1.0,1.0]:
		_teil(-2.89,1.045,0.768*s,0.071,0.21,0.34,"#dcecf2")
		_teil(-2.91,0.923,0.85*s,0.065,0.042,0.174,"#ffab38")
		_teil(-1.97,1.70,0.936*s,0.10,1.10,0.088,WEISS,-0.61)
		_teil(-1.59,1.68,0.955*s,0.036,0.83,0.035,GUMMI)
		_teil(-0.91,1.003,0.981*s,0.018,0.566,0.027,GUMMI)
		_teil(0.86,1.535,1.067*s,0.014,1.68,0.019,ALU)
		_teil(0.68,1.326,1.084*s,0.164,0.044,0.032,GUMMI)
		_teil(0.045,0.461,1.01*s,1.42,0.075,0.19,GUMMI)
		_teil(0.045,0.50,1.063*s,1.42,0.031,0.127,ALU)
		_teil(-1.81,1.57,1.065*s,0.095,0.064,0.30,GUMMI)
		_teil(-1.84,1.64,1.21*s,0.15,0.29,0.12,GUMMI)
		_teil(-1.05,1.19,0.978*s,0.18,0.045,0.03,GUMMI)
		_teil(-1.22,0.54,0.89*s,0.81,0.29,0.16,WEISS)
		_teil(1.03,1.59,0.994*s,3.74,2.02,0.115,WEISS)
		_teil(1.03,2.47,1.06*s,3.75,0.10,0.021,ROT)
		_teil(1.03,1.01,1.06*s,3.75,0.38,0.025,ROT)
		_teil(-1.88,1.01,0.98*s,2.01,0.38,0.027,ROT)
		_teil(1.03,0.73,1.06*s,3.75,0.073,0.025,GELB)
		_teil(0.09,1.74,1.06*s,1.42,0.71,0.036,GUMMI)
		_teil(0.09,1.74,1.083*s,1.32,0.60,0.022,GLAS)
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
				var z := 1.08 if i == 1 else 1.007
				_teil(achse+cos(bogenwinkel)*0.411,0.369+sin(bogenwinkel)*0.411,z*s,
						0.072,0.119,0.047,GUMMI,bogenwinkel)
			var rad := MeshInstance3D.new()
			rad.mesh = Wagenmesh.rad_netz("kombi",i,s<0.0)
			rad.position = Vector3(achse,0.369,s*0.931)
			rad.scale = Vector3.ONE * (0.369 / radien[i*2].w)
			add_child(rad)
	_abschliessen(self)
	for s: float in [-1.0,1.0]:
		var tuer := Node3D.new()
		tuer.position = Vector3(2.88,0,0.90*s)
		add_child(tuer)
		_tuer.append(tuer)
		_teil(0,1.61,-0.45*s,0.085,1.91,0.89,WEISS)
		_teil(-0.052,1.85,-0.45*s,0.029,0.66,0.69,GLAS)
		_teil(-0.074,1.16,-0.45*s,0.051,0.065,0.64,ALU)
		_teil(-0.053,0.825,-0.45*s,0.032,0.07,0.88,GELB)
		_teil(0.052,1.85,-0.45*s,0.03,0.66,0.69,GLAS)
		_teil(0.05,1.01,-0.45*s,0.028,0.38,0.89,ROT)
		_teil(0.05,0.73,-0.45*s,0.028,0.073,0.89,GELB)
		_teil(0.077,1.36,-0.75*s,0.058,0.18,0.039,GUMMI)
		_abschliessen(tuer)
	var koerper := StaticBody3D.new()
	var form := BoxShape3D.new()
	form.size = Vector3(5.9,2.38,2.04)
	var cs := CollisionShape3D.new()
	cs.shape = form
	cs.position.y = 1.34
	koerper.add_child(cs)
	add_child(koerper)


func _physics_process(delta: float) -> void:
	var ziel := 1.0 if offen else 0.0
	if oeffnung == ziel:
		return
	oeffnung = move_toward(oeffnung,ziel,delta*0.73)
	for i in 2:
		_tuer[i].rotation.y = (1.0 if i == 0 else -1.0) * 1.85 * smoothstep(0.0,1.0,oeffnung)
