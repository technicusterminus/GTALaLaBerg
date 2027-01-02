extends RefCounted
## Lokale Achsen wie bei Wagenmesh. +X ist vorne, +Y oben und +Z rechts.
const LACK := 0
const ALU := 1
const GUSS := 2
const GUMMI := 3
const MESSING := 4
const SCHEIBE := 5
const LICHT := 6
const RUECKLICHT := 7
const STREIFEN := 10
const LEDER := 11

# Achsabstand, Reifenradius, Lenkerhöhe, Sitzhöhe, Sitzmitte und Lenkerachse.
const TYPEN := {
	"motorrad":[1.44,0.310,0.98,0.80,-0.19,0.415],
	"tourer":[1.59,0.335,1.10,0.825,-0.225,0.395],
	"roller":[1.29,0.226,1.09,0.745,-0.205,0.375],
}
var _st := SurfaceTool.new()
var _gruppe := 0
var _fern := false


static func profil(modell: String) -> Dictionary:
	var typ: Array = TYPEN[modell]
	var radius: float = typ[1]
	var achse: float = typ[0]*0.5
	var laenge := 2*(achse+radius+0.025)
	var halb := 0.41 if modell=="tourer" else 0.355
	return {"einspurig":true, "laenge":laenge, "halbe_breite":[halb], "dach":[typ[2]],
		"lenker":{"u":0.5-typ[5]/laenge,"hoehe":typ[2],"breite":2*halb},
		"sitz":{"u":0.5-typ[4]/laenge,"hoehe":typ[3]},
		"raeder":[{"u":0.5-achse/laenge,"r":radius},{"u":0.5+achse/laenge,"r":radius}]}


## Volle Rundungen in der Nähe. Beim Fernmodell entfallen Spiegelarme,
## Bremsleitungen, Nähte und Kühlrippen. Abmessungen und Radlage sind gleich.
func baue(modell: String, farbe: Color, instanz: bool, fern := false) -> ArrayMesh:
	_fern = fern
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var typ: Array = TYPEN[modell]
	_fahrgestell(modell,typ)
	match modell:
		"motorrad": _sport()
		"tourer": _reise()
		"roller": _roller()
	_st.generate_normals()
	_st.index()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/motorrad.gdshader")
	mat.set_shader_parameter("lack",Vector3(farbe.r,farbe.g,farbe.b))
	mat.set_shader_parameter("instanziert",instanz)
	_st.set_material(mat)
	return _st.commit()


func _dreieck(a: Vector3,b: Vector3,c: Vector3) -> void:
	_st.add_vertex(a)
	_st.add_vertex(b)
	_st.add_vertex(c)


func _verbinde(a: PackedVector3Array,b: PackedVector3Array) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		_dreieck(a[i],b[i],a[j])
		_dreieck(a[j],b[i],b[j])


func _abschluss(ring: PackedVector3Array,ort: Vector3,ende: bool) -> void:
	_st.set_smooth_group(-1)
	for i in ring.size():
		var j := (i+1)%ring.size()
		if ende: _dreieck(ort,ring[j],ring[i])
		else: _dreieck(ort,ring[i],ring[j])


func _stoff(teil: int) -> void:
	_gruppe += 1
	_st.set_smooth_group(_gruppe)
	_st.set_uv(Vector2(teil,0.0))


## Ein Querschnitt wird durch Längsposition, Höhe und beide Halbachsen beschrieben.
func _schale(teil: int, schnitte: Array, seitlich := 0.0, kantig := false) -> void:
	var n := 8 if _fern else 16
	var alt := PackedVector3Array()
	var mitte := Vector3.ZERO
	for q: Vector4 in schnitte:
		var ring := PackedVector3Array()
		mitte = Vector3(q.x,q.y,seitlich)
		for i in n:
			var w := TAU*(i+0.5)/n
			var h := cos(w)
			var b := sin(w)
			if kantig:
				h = signf(h)*sqrt(absf(h))
				b = signf(b)*sqrt(absf(b))
			ring.append(mitte+Vector3(0,h*q.z,b*q.w))
		if alt.is_empty():
			_st.set_uv(Vector2(teil,0.0))
			_abschluss(ring,mitte,false)
			_stoff(teil)
		else:
			_verbinde(alt,ring)
		alt = ring
	_abschluss(alt,mitte,true)


func _rohr(teil: int, a: Vector3, b: Vector3, r: float, segmente := 8) -> void:
	var achse := (b-a).normalized()
	var u := achse.cross(Vector3.UP if absf(achse.y)<0.9 else Vector3.RIGHT).normalized()*r
	var v := achse.cross(u)
	var n := 5 if _fern else segmente
	var anfang := PackedVector3Array()
	var ende := PackedVector3Array()
	for i in n:
		var w := TAU*i/n
		var d := u*cos(w)+v*sin(w)
		anfang.append(a+d)
		ende.append(b+d)
	_stoff(teil)
	_verbinde(anfang,ende)
	_abschluss(anfang,a,false)
	_abschluss(ende,b,true)


func _fahrgestell(modell: String, typ: Array) -> void:
	var roller := modell=="roller"
	var sport := modell=="motorrad"
	var r: float = typ[1]
	var x: float = typ[0]*0.5
	var lenker := Vector3(typ[5],typ[2],0)
	var breite := 0.41 if modell=="tourer" else 0.355
	var gabel := lenker+Vector3(0.055,-0.095,0)
	_rohr(GUSS,lenker+Vector3.BACK*breite,lenker-Vector3.BACK*breite,0.017)
	_rohr(ALU,gabel,lenker,0.038)
	_rohr(GUSS,gabel-Vector3.BACK*0.114,gabel+Vector3.BACK*0.114,0.028)
	for s: float in [-1.0,1.0]:
		var seit := Vector3.BACK*s
		var achse := Vector3(x,r,0)+seit*0.111
		var oben := gabel+seit*0.111
		var mitte := achse.lerp(oben,0.48)
		_rohr(ALU,achse,mitte,0.024)
		_rohr(MESSING if sport else GUSS,mitte,oben,0.032)
		_rohr(GUSS,Vector3(-x,r,0)+seit*0.103,Vector3(-0.15,r+0.068,0)+seit*0.112,0.041)
		var griff := lenker+seit*breite
		_rohr(GUMMI,griff,griff-seit*0.116,0.023)
		if _fern: continue
		var spiegel := griff+Vector3(0.092,0.145,0)
		_rohr(GUSS,griff-seit*0.118,spiegel,0.009)
		_schale(GUSS,[Vector4(spiegel.x-0.017,spiegel.y,0.044,0.073),
			Vector4(spiegel.x+0.021,spiegel.y,0.034,0.062)],spiegel.z)
		_rohr(ALU,griff-seit*0.12,griff+Vector3(0.063,-0.025,0),0.008)
		_rohr(8 if s<0 else 9,gabel+seit*0.185,gabel+seit*0.23,0.023)
		_rohr(8 if s<0 else 9,Vector3(-x,typ[3]-0.041,s*0.116),Vector3(-x,typ[3]-0.041,s*0.19),0.023)
		if not roller:
			_rohr(GUSS,Vector3(-0.16,0.315,s*0.145),Vector3(-0.16,0.315,s*0.247),0.02)
			_rohr(ALU,Vector3(-x+0.095,r,s*0.133),Vector3(-0.415,0.65,s*0.132),0.027)
	# Das gewölbte Schutzblech liegt oberhalb der Reifenflanke.
	_schale(LACK,[Vector4(x-r*0.82,r*1.72,0.02,0.090),Vector4(x-r*0.44,r*2.00,0.036,0.104),
		Vector4(x,r*2.11,0.028,0.106),Vector4(x+r*0.54,r*1.96,0.017,0.091)])
	if not roller:
		_rohr(GUSS,Vector3(-0.035,0.425,-0.16),Vector3(-0.035,0.425,0.16),0.185,16)
		for s: float in [-1.0,1.0]:
			_rohr(ALU,Vector3(-0.035,0.425,0.159*s),Vector3(-0.035,0.425,0.175*s),0.102,16)
			if _fern: continue
			for i in 5:
				_rohr(GUSS,Vector3(0.078,0.459+0.031*i,0.147*s),Vector3(0.235,0.467+0.031*i,0.147*s),0.009)
		var knick := Vector3(-0.24,0.266,0.205)
		_rohr(ALU,Vector3(0.158,0.342,0.145),knick,0.033)
		var topf := Vector3(-x-0.025,0.486,0.217)
		_rohr(GUSS,knick,topf,0.062,12)
		_rohr(ALU,topf,topf+Vector3(-0.055,0.021,0),0.051)
		_rohr(GUMMI,topf,topf+Vector3(-0.059,0.023,0),0.032)

## Tiefer Stummellenker, geschlossene Seitenverkleidung und ansteigendes Heck.
func _sport() -> void:
	_schale(LACK,[Vector4(-0.96,0.927,0.025,0.087),Vector4(-0.57,0.812,0.085,0.163),
		Vector4(-0.2,0.668,0.096,0.153),Vector4(0.19,0.593,0.19,0.158)])
	_schale(RUECKLICHT,[Vector4(-0.97,0.927,0.022,0.080),Vector4(-0.954,0.927,0.023,0.080)])
	_schale(GUMMI,[Vector4(-0.61,0.906,0.026,0.115),Vector4(-0.326,0.79,0.052,0.159),
		Vector4(-0.092,0.763,0.039,0.130),Vector4(0.056,0.790,0.015,0.091)])
	_schale(LACK,[Vector4(-0.082,0.735,0.048,0.119),Vector4(0.083,0.812,0.142,0.21),
		Vector4(0.294,0.842,0.138,0.207),Vector4(0.441,0.813,0.079,0.132)])
	for s: float in [-1,1]:
		_schale(LACK,[Vector4(-0.32,0.236,0.029,0.067),Vector4(0.12,0.40,0.21,0.064),
			Vector4(0.315,0.55,0.287,0.068),Vector4(0.495,0.806,0.092,0.057)],s*0.153,true)
		_schale(STREIFEN,[Vector4(0.092,0.413,0.01,0.012),Vector4(0.302,0.709,0.045,0.014),
			Vector4(0.42,0.755,0.018,0.009)],s*0.214)
	_schale(LACK,[Vector4(0.389,0.849,0.109,0.166),Vector4(0.604,0.907,0.146,0.233),
		Vector4(0.846,0.863,0.043,0.132)])
	_schale(SCHEIBE,[Vector4(0.343,1.138,0.018,0.118),Vector4(0.575,1.036,0.052,0.151),
		Vector4(0.767,0.908,0.027,0.119)])
	for s: float in [-1,1]:
		_schale(LICHT,[Vector4(0.74,0.918,0.043,0.092),Vector4(0.855,0.863,0.021,0.060)],s*0.083)


## Hohe Scheibe, sichtbarer Rahmen und zwei abschließbare Seitenkoffer.
func _reise() -> void:
	_schale(GUSS,[Vector4(-0.935,0.804,0.056,0.16),Vector4(-0.35,0.673,0.088,0.145),
		Vector4(0.029,0.648,0.102,0.154),Vector4(0.39,0.779,0.174,0.167)])
	_schale(LACK,[Vector4(-0.05,0.75,0.077,0.107),Vector4(0.133,0.813,0.173,0.211),
		Vector4(0.344,0.853,0.161,0.207),Vector4(0.474,0.897,0.085,0.131)])
	_schale(LEDER,[Vector4(-0.836,0.896,0.057,0.142),Vector4(-0.46,0.861,0.067,0.182),
		Vector4(-0.3,0.786,0.062,0.173),Vector4(-0.034,0.782,0.06,0.148)])
	_schale(RUECKLICHT,[Vector4(-0.962,0.803,0.044,0.106),Vector4(-0.906,0.803,0.042,0.10)])
	for s: float in [-1,1]:
		_rohr(MESSING,Vector3(-0.44,0.747,0.149*s),Vector3(0.297,0.498,0.17*s),0.024)
		_schale(GUSS,[Vector4(-1.005,0.695,0.121,0.071),Vector4(-0.955,0.699,0.168,0.112),
			Vector4(-0.517,0.677,0.161,0.112),Vector4(-0.462,0.694,0.115,0.077)],s*0.248,true)
		_schale(LACK,[Vector4(-0.975,0.827,0.03,0.104),Vector4(-0.514,0.819,0.029,0.102)],s*0.25,true)
		_rohr(ALU,Vector3(-0.966,0.738,0.361*s),Vector3(-0.522,0.73,0.361*s),0.014)
	_schale(SCHEIBE,[Vector4(0.37,1.368,0.022,0.186),Vector4(0.568,1.116,0.052,0.201),
		Vector4(0.623,0.958,0.022,0.137)])
	_rohr(GUSS,Vector3(0.487,0.932,0),Vector3(0.688,0.932,0),0.129,18)
	_rohr(LICHT,Vector3(0.684,0.932,0),Vector3(0.699,0.932,0),0.109,18)


## Tiefer Durchstieg, breite Trittfläche, Motorschwinge und runder Lampentopf.
func _roller() -> void:
	_schale(GUSS,[Vector4(-0.744,0.247,0.076,0.147),Vector4(-0.096,0.224,0.065,0.217),
		Vector4(0.399,0.228,0.062,0.205)],0,true)
	_schale(LACK,[Vector4(-0.856,0.566,0.053,0.128),Vector4(-0.627,0.514,0.167,0.243),
		Vector4(-0.324,0.502,0.198,0.238),Vector4(-0.094,0.447,0.218,0.175),
		Vector4(-0.036,0.303,0.053,0.155)])
	_schale(LEDER,[Vector4(-0.751,0.694,0.04,0.145),Vector4(-0.495,0.719,0.069,0.206),
		Vector4(-0.197,0.690,0.058,0.189),Vector4(-0.071,0.679,0.038,0.145)])
	_schale(RUECKLICHT,[Vector4(-0.874,0.575,0.043,0.078),Vector4(-0.841,0.575,0.044,0.081)])
	_schale(LACK,[Vector4(0.25,0.273,0.09,0.197),Vector4(0.338,0.52,0.349,0.25),
		Vector4(0.429,0.62,0.351,0.26),Vector4(0.493,0.737,0.192,0.179)],0,true)
	_schale(LACK,[Vector4(0.309,1.058,0.058,0.139),Vector4(0.456,1.058,0.103,0.167),
		Vector4(0.53,1.058,0.093,0.101)])
	_rohr(ALU,Vector3(0.518,1.057,0),Vector3(0.551,1.057,0),0.1,18)
	_rohr(LICHT,Vector3(0.55,1.057,0),Vector3(0.563,1.057,0),0.083,18)
	_rohr(ALU,Vector3(-0.74,0.25,0.185),Vector3(-0.31,0.195,0.182),0.062)
	if _fern: return
	for s: float in [-1,1]:
		_rohr(ALU,Vector3(-0.73,0.557,0.243*s),Vector3(-0.359,0.545,0.244*s),0.012)
		_rohr(GUMMI,Vector3(-0.087,0.294,0.161*s),Vector3(0.292,0.294,0.161*s),0.019)
