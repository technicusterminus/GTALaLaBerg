extends Node3D
## Haus 102, im Erdgeschoss die alte Kantine, im dritten Stock Zentas Wohnküche.
## Alle Maße sind lokal. Der Tisch ist 78 cm hoch, die Arbeitsplatte 92 cm.
## Die Kulisse wird einmal gebaut. Uhrzeiger, Pfanne und Ei bewegen sich separat.

enum { MATT, MESSING, GLASUR, BRETT, PFOSTEN, PUTZ, BODEN, FLIESEN, KARO, LICHT, FERNE, HIMMEL, TISCH }
const TINTE := Color("292b31")
const WEISS := Color("fff0d6")
const BLAU := Color("34607a")
const GRUEN := Color("306056")
const WEIN := Color("a5352e")
const HONIG := Color("ebb053")
const EICHE := Color("b87645")
const NUSS := Color("70412e")
const BRONZE := Color("cf914b")
const STAHL := Color("a0aba8")
const WARM := Color("ffd989")
const SAND := Color("e2be86")

# Die Materialnummer liegt in UV.x. Die Muster bleiben beim Wechsel der
# Wohnung an ihrem Platz, auch wenn ein Stockwerk verschoben aufgebaut wird.
const OBERFLAECHE := """
shader_type spatial;
uniform bool privat = false;
varying vec3 ort;
varying vec3 achse;
void vertex() {
	ort = VERTEX;
	achse = NORMAL;
}

float korn(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float wolke(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(korn(i),korn(i+vec2(1,0)),f.x),
	           mix(korn(i+vec2(0,1)),korn(i+vec2(1,1)),f.x),f.y);
}
float leiste(float x, float b, float weich) {
	return 1.0-smoothstep(b-0.5*weich,b+0.5*weich,abs(x));
}
float maserung(vec2 p) {
	float f = p.y*69.0+wolke(p*vec2(1.7,7.0))*4.2;
	float linie = 1.0-abs(sin(f));
	return 0.93+wolke(p*vec2(3.0,66.0))*0.15-0.135*linie*linie*linie
			+0.1*(wolke(p*vec2(1.6,6.0))-0.5);
}
vec3 stein(vec2 p,float pixel) {
	// Achteckige Mettlacher Platten mit kleinen Einlegern aus grüner Keramik.
	vec2 q = p/0.44;
	vec2 r = abs(fract(q)-0.5);
	float ecke = r.x+r.y;
	float kante = max(r.x,r.y);
	float abstand = min(0.5-kante,abs(0.81-ecke)*0.707);
	float f = leiste(abstand,0.008,pixel*2.7);
	float brand = korn(floor(q))-0.5;
	vec3 ton = mix(vec3(0.82,0.687,0.525),vec3(0.94,0.835,0.66),0.48+brand*0.60);
	float rand = min(4.79-abs(p.x),3.29-abs(p.y));
	float fries = leiste(rand-0.369,0.089,pixel)+leiste(rand-0.51,0.014,pixel);
	ton = mix(ton,vec3(0.32,0.43,0.365),fries*0.88);
	vec3 einlage = mix(vec3(0.23,0.35,0.32),vec3(0.54,0.28,0.19),step(0.88,ecke));
	ton = mix(ton,einlage,smoothstep(0.807-pixel,0.813+pixel,ecke));
	return mix(ton,vec3(0.38,0.30,0.23),f*0.67);
}
vec3 diele(vec2 p,float pixel) {
	float bahn = floor(p.y*4.5);
	vec2 q = vec2(p.x*0.48+korn(vec2(bahn,2.0)),p.y*4.5);
	float ton = korn(floor(q));
	vec2 r = (0.5-abs(fract(q)-0.5))*vec2(2.08,0.222);
	float f = leiste(min(r.x,r.y),0.002,pixel);
	return mix(vec3(0.55,0.32,0.195),vec3(0.78,0.515,0.285),ton)
			*maserung(p+ton*12.0)*(1.0-f*0.52);
}
void fragment() {
	vec3 farbe = COLOR.rgb;
	float rau = 0.84;
	float aus = 0.0;
	int art = int(UV.x+0.5);
	vec2 p = abs(achse.y)>0.65 ? ort.xz : vec2(abs(achse.x)>0.65 ? ort.z : ort.x,ort.y);
	vec2 schritt = fwidth(p);
	float px = max(0.0001,max(schritt.x,schritt.y));
	float nah = 1.0-smoothstep(0.014,0.05,px);
	if (art == 1) {
		rau = 0.32;
		METALLIC = 0.32;
		farbe *= 1.0+0.16*achse.y;
	} else if (art == 2) {
		rau = 0.31;
	} else if (art == 3 || art == 4) {
		rau = 0.57;
		farbe *= mix(1.0,maserung(art == 4 ? p.yx : p),nah);
	} else if (art == 5) {
		farbe *= 0.91+wolke(p*3.0)*0.11+wolke(p*39.0)*0.065;
		if (privat) {
			vec2 muster = abs(fract(p*vec2(4.0,3.0))-0.5);
			farbe *= 1.0-0.12*leiste(muster.x+muster.y-0.205,0.024,px*3.0);
		}
		farbe *= 0.80+0.2*smoothstep(0.0,0.44,ort.y-1.08);
	} else if (art == 6) {
		rau = 0.68;
		farbe = privat ? diele(p,px) : stein(p,px);
		farbe *= 0.97+wolke(p*23.0)*0.07;
		// Kontaktschatten unter Zarge, Tischfüßen und dem Küchensockel.
		vec2 am_tisch = abs(p-vec2(0.0,0.10));
		float fuss = length(am_tisch-vec2(1.045,0.425));
		farbe *= 0.62+0.38*smoothstep(0.02,0.17,fuss);
		farbe *= 0.81+0.19*smoothstep(0.55,1.52,length(am_tisch*vec2(0.73,1.1)));
		float rand = min(p.y+2.67,4.81-abs(p.x));
		farbe *= 0.64+0.36*smoothstep(0.0,0.41,rand);
		// Das Morgenlicht fällt schräg durch beide Fensterflügel.
		vec2 sonne = vec2(p.x+0.27*(p.y+3.3)+0.27,(p.y+3.3)*0.51-2.025);
		float licht = leiste(sonne.x,1.20,0.27)*leiste(sonne.y,0.79,0.25);
		licht *= 1.0-0.56*leiste(sonne.x,0.052,0.17);
		licht *= 1.0-0.44*leiste(sonne.y-0.21,0.04,0.16);
		farbe += licht*vec3(0.12,0.078,0.024);
		aus = licht*0.12;
	} else if (art == 7) {
		vec2 q = p*5.0;
		vec2 r = abs(fract(q)-0.5);
		float f = leiste(0.5-max(r.x,r.y),0.016,px*4.3);
		farbe *= 0.93+0.12*korn(floor(q));
		if (floor(q.y) == 7.0) {
			vec3 b = privat ? vec3(0.32,0.39,0.61) : vec3(0.18,0.395,0.348);
			farbe = mix(farbe,b,leiste(r.x+r.y-0.26,0.065,px*4.3));
		}
		farbe *= 1.0-f*0.27;
		rau = 0.39;
	} else if (art == 8) {
		vec2 w = smoothstep(vec2(0.44),vec2(0.56),fract(p*9.0));
		farbe = mix(vec3(0.99,0.9,0.74),farbe,0.48*(w.x+w.y));
	} else if (art == 9) {
		aus = 1.24;
	} else if (art == 12) {
		farbe *= maserung(p);
		float breite = abs(p.x);
		if (breite < 0.351) {
			vec2 w = smoothstep(vec2(0.44),vec2(0.56),fract(p*9.0));
			vec3 garn = privat ? vec3(0.23,0.38,0.56) : vec3(0.647,0.208,0.18);
			farbe = mix(vec3(0.99,0.9,0.74),garn,0.48*(w.x+w.y));
			farbe = mix(farbe,vec3(0.99,0.9,0.74),leiste(breite-0.32,0.009,px));
		}
	} else if (art >= 10) {
		if (art == 11) {
			farbe = mix(vec3(1.0,0.782,0.542),vec3(0.41,0.718,0.83),smoothstep(1.81,2.93,ort.y));
			vec2 sonne = ort.xy-vec2(0.347,2.345);
			farbe += vec3(0.28,0.185,0.054)*exp(-4.3*length(sonne));
		}
		aus = 1.0;
	}
	if (!OUTPUT_IS_SRGB) { farbe = pow(farbe,vec3(2.2)); }
	ALBEDO = (art == 10 || art == 11) ? vec3(0.0) : farbe;
	EMISSION = farbe*aus;
	ROUGHNESS = rau;
}
"""

var _stoff := ShaderMaterial.new()
var _netz := SurfaceTool.new()
var _raum := Transform3D.IDENTITY
var _zufall := RandomNumberGenerator.new()
var _privat := false
var _lack := Color("47776a")
var _profil := Color("87a78e")
var _rahmen := Color("f6dcac")
var _tuch := WEIN
var _ei: MeshInstance3D
var _pfanne: MeshInstance3D
var _zeiger: Array[MeshInstance3D] = []


func baue(oben: bool) -> void:
	_privat = oben
	_zufall.seed = 1902 if oben else 1936
	if oben:
		_lack = Color("935633")
		_profil = Color("ce8c54")
		_rahmen = Color("985530")
		_tuch = Color("3b6090")
	var shader := Shader.new()
	shader.code = OBERFLAECHE
	_stoff.shader = shader
	_stoff.set_shader_parameter("privat", oben)
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_stube()
	_fenster()
	_abschluss("Haus")
	_zeile()
	_herd()
	_spuele()
	_geschirr()
	_abschluss("Kuechenzeile")
	_tisch()
	_abschluss("Esstisch")
	_uhr()
	_spiegelei()


func uhr(sekunden: float) -> void:
	# Sekunden ab 6 Uhr. Der Takt folgt der Spieluhr auch während der Einführung.
	if _zeiger.size() == 3:
		_zeiger[0].rotation.z = -PI - TAU * sekunden / 43200.0
		_zeiger[1].rotation.z = -TAU * sekunden / 3600.0
		_zeiger[2].rotation.z = -TAU * floorf(sekunden) / 60.0


func fruehstueck(vom_herd: bool, zeigen: bool) -> void:
	if _ei:
		_pfanne.position=Vector3(0.683,-0.048,0.016) if vom_herd else Vector3.ZERO
		_ei.position=_pfanne.position
		_ei.visible = zeigen


func _abschluss(titel: String) -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = _netz.commit()
	teil.material_override = _stoff
	add_child(teil)
	_netz = SurfaceTool.new()
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	return teil


func _licht(p: Vector3, farbe: Color, energie: float, reichweite: float) -> void:
	var lampe := OmniLight3D.new()
	lampe.position = p
	lampe.light_color = farbe
	lampe.light_energy = energie
	lampe.omni_range = reichweite
	lampe.shadow_enabled = false
	add_child(lampe)


func _flaeche(a: Vector3, b: Vector3, c: Vector3, d: Vector3, farbe: Color, art: int) -> void:
	_netz.set_color(farbe)
	_netz.set_uv(Vector2(art, 0))
	_netz.set_normal(_raum.basis * (b-a).cross(c-a).normalized())
	_netz.add_vertex(_raum*a)
	_netz.add_vertex(_raum*c)
	_netz.add_vertex(_raum*b)
	if c != d:
		_netz.add_vertex(_raum*a)
		_netz.add_vertex(_raum*d)
		_netz.add_vertex(_raum*c)


func _kasten(p: Vector3, mass: Vector3, farbe: Color, art := MATT, drehung := Basis.IDENTITY) -> void:
	var h := mass * 0.5
	for i in 3:
		var u: Vector3 = drehung[(i+1)%3] * h[(i+1)%3]
		var v: Vector3 = drehung[(i+2)%3] * h[(i+2)%3]
		for s: float in [-1.0, 1.0]:
			var a: Vector3 = p + drehung[i]*h[i]*s
			_flaeche(a-u-v*s, a+u-v*s, a+u+v*s, a-u+v*s, farbe, art)


func _brett(x: float, y: float, z: float, b: float, h: float, t: float, farbe: Color, art := BRETT) -> void:
	_kasten(Vector3(x,y,z), Vector3(b,h,t), farbe, art)


# Zylinder bzw. Kegelstumpf zwischen zwei beliebigen Punkten.
func _rohr(a: Vector3, b: Vector3, r: float, farbe: Color, art := MESSING, ende := -1.0, n := 12) -> void:
	var achse := (b-a).normalized()
	var u := achse.cross(Vector3.UP if absf(achse.y) < 0.96 else Vector3.BACK).normalized()
	var v := achse.cross(u)
	var radius := r if ende < 0 else ende
	var alt := u
	for i in n:
		var w := TAU*(i+1)/n
		var neu := u*cos(w) + v*sin(w)
		var a1 := a+alt*r
		var a2 := a+neu*r
		var b1 := b+alt*radius
		var b2 := b+neu*radius
		_flaeche(a1, a2, b2, b1, farbe, art)
		_flaeche(a, a2, a1, a1, farbe, art)
		_flaeche(b, b1, b2, b2, farbe, art)
		alt = neu


func _topf(p: Vector3, r: float, h: float, farbe: Color, art := GLASUR, ende := -1.0, n := 12) -> void:
	_rohr(p, p+Vector3.UP*h, r, farbe, art, ende, n)


func _bogen(p: Vector3, waagrecht: Vector3, senkrecht: Vector3, r: float, farbe: Color, art := MESSING) -> void:
	var a := p+waagrecht
	for i in 10:
		var w := PI*(i+1)/10
		var b := p + waagrecht*cos(w) + senkrecht*sin(w)
		_rohr(a,b,r,farbe,art,-1,7)
		a = b


func _knauf(p: Vector3, radius: float, farbe: Color) -> void:
	_rohr(p, p+Vector3.BACK*0.047, radius*0.52, BRONZE)
	_rohr(p+Vector3.BACK*0.036, p+Vector3.BACK*0.069, radius, farbe, GLASUR, radius*0.88)


func _stube() -> void:
	var kalk := Color("efd0af") if _privat else Color("f5d399")
	var holz := NUSS if _privat else GRUEN
	_brett(0,-0.085,0,9.60,0.16,6.6,NUSS)
	_flaeche(Vector3(-4.8,0,3.3),Vector3(4.8,0,3.3),Vector3(4.8,0,-3.3),Vector3(-4.8,0,-3.3),WEISS,BODEN)
	_brett(0,-0.085,3.295,9.65,0.17,0.025,holz)
	_brett(0,-0.036,3.314,9.65,0.018,0.012,BRONZE,MESSING)
	_brett(0,1.675,-3.38,9.84,3.35,0.16,kalk,PUTZ)
	_brett(0,3.263,-3.24,9.68,0.17,0.125,holz)
	_brett(0,3.167,-3.227,9.68,0.037,0.164,_profil)
	_brett(0,3.11,-3.272,9.68,0.03,0.067,BRONZE)
	for s: float in [-1.0,1.0]:
		_raum = Transform3D(Basis(Vector3.UP,-s*PI/2), Vector3(s*4.8,0,-1.75))
		_brett(0,1.675,-0.069,3.10,3.35,0.138,kalk,PUTZ)
		_brett(0,3.261,0.061,3.1,0.17,0.123,holz)
		_brett(0,3.163,0.075,3.1,0.035,0.16,_profil)
		_brett(0,0.532,0.013,3.1,1.064,0.026,holz)
		for i in 16:
			_brett((i-7.5)*0.191,0.57,0.036,0.184,0.898,0.027,_lack,PFOSTEN)
		_brett(0,1.064,0.046,3.1,0.094,0.093,holz)
		_brett(0,1.124,0.045,3.1,0.033,0.128,_profil)
		_brett(0,0.079,0.049,3.1,0.158,0.104,holz)
		_brett(1.495*s,1.675,0.015,0.11,3.35,0.208,holz,PFOSTEN)
		_brett(1.452*s,1.675,0.125,0.033,3.35,0.027,_profil,PFOSTEN)
		_brett(1.549*s,1.678,0.012,0.002,3.34,0.044,BRONZE,MESSING)
		_brett(4.225*s,0.075,0,1.65,0.15,0.132,holz)
		_brett(4.225*s,0.162,0,1.65,0.024,0.15,_profil)
		if s > 0 or _privat:
			_bild(-0.32*s,2.13,1.12,0.87)
			_bild(0.645*s,2.39,0.57,0.69)
			_bild(0.639*s,1.718,0.51,0.51)
		else:
			_hakenleiste()
		_raum = Transform3D.IDENTITY


func _bild(x: float, y: float, b: float, h: float) -> void:
	_brett(x,y,0.035,b,h,0.07,NUSS)
	_brett(x,y,0.077,b-0.061,h-0.061,0.028,BRONZE,MESSING)
	_brett(x,y,0.096,b-0.083,h-0.083,0.015,WEISS)
	_brett(x,y,0.11,b-0.162,h-0.162,0.018,Color("69979e"))
	_rohr(Vector3(x+b*0.18,y+h*0.137,0.121),Vector3(x+b*0.18,y+h*0.137,0.127),h*0.096,HONIG,MATT,-1,18)
	_berg(x-0.108*b,y-h*0.13,0.129,b*0.56,h*0.37,Color("495c6a"))
	_berg(x+0.144*b,y-h*0.19,0.131,b*0.43,h*0.255,GRUEN)
	_brett(x,y-h*0.212,0.135,b-0.171,h*0.19,0.01,Color("aa6940"))
	_brett(x-b*0.12,y-h*0.164,0.145,b*0.15,h*0.13,0.014,WEISS)
	_berg(x-b*0.12,y-h*0.111,0.154,b*0.215,h*0.077,WEIN)


func _hakenleiste() -> void:
	_brett(0,2.20,0.072,1.94,0.18,0.12,NUSS)
	_brett(0,2.324,0.152,2.02,0.08,0.314,EICHE)
	for i in 6:
		_knauf(Vector3((i-2.5)*0.31,2.214,0.139),0.046,BRONZE)
		if i == 1 or i == 4:
			_brett((i-2.5)*0.31,1.856,0.194,0.256,0.72,0.041,WEIN if i==1 else GRUEN,KARO)
	for i in 4:
		_vorrat(Vector3(0.29*i-0.73,2.364,0.16),0.32-i*0.034,WEIN if i%2==1 else GRUEN)
	_pflanze(Vector3(0.608,2.364,0.15),0.88,false)
	_bild(-0.03,1.69,0.55,0.57)


func _berg(x: float, y: float, z: float, b: float, h: float, farbe: Color, art := MATT) -> void:
	var spitze := Vector3(x,y+h,z)
	_flaeche(Vector3(x-b*0.5,y,z),Vector3(x+b*0.5,y,z),spitze,spitze,farbe,art)


func _aussicht() -> void:
	# Kulissen aus gestaffelten Silhouetten hinter dem tiefen Fensterstock.
	_brett(-0.27,2,-3.285,2.67,1.81,0.012,WEISS,HIMMEL)
	_rohr(Vector3(0.347,2.345,-3.274),Vector3(0.347,2.345,-3.271),0.155,Color("fff9d1"),FERNE,-1,28)
	for i in 5:
		var x := -0.27+(i-2)*0.44
		var h := 0.465 + 0.157*sin(i*3.7+0.23)
		var z := -3.266+i*0.003
		_berg(x,1.87,z,0.86,h,Color("9694a3"),FERNE)
		_berg(x,1.87+h*0.682,z+0.001,0.274,h*0.32,Color("ffe7d2"),FERNE)
	_brett(-0.27,1.475,-3.256,2.61,0.79,0.01,Color("9694a3"),FERNE)
	for i in 7:
		var x := -0.27+(i-3)*0.316
		_berg(x,1.531,-3.243+i*0.002,0.708,0.422+0.127*cos(i*2.7),Color("74949e"),FERNE)
	_brett(-0.27,1.312,-3.237,2.61,0.48,0.012,Color("74949e"),FERNE)
	# Die Kirche, drei Häuser und ein kleiner Wald am Hang.
	var fuss := 1.28 if _privat else 1.442
	for i in 4:
		var x := -0.27+(i-1.5)*0.506
		var y := fuss + 0.108*sin(i*2.4)
		_brett(x,y,-3.215,0.442,0.34,0.009,Color("edc298"),FERNE)
		_berg(x,y+0.17,-3.207,0.506,0.177,Color("b26a57"),FERNE)
		for s: float in [-0.11,0.11]:
			_brett(x+s,y+0.073,-3.201,0.051,0.101,0.008,Color("6b6d74"),FERNE)
	_brett(-0.821,fuss+0.288,-3.192,0.165,0.638,0.007,Color("f7ce9e"),FERNE)
	_brett(-0.821,fuss+0.465,-3.181,0.044,0.116,0.01,Color("616678"),FERNE)
	_berg(-0.821,fuss+0.604,-3.18,0.226,0.261,Color("6b5160"),FERNE)
	_brett(-0.821,fuss+0.886,-3.18,0.015,0.093,0.01,Color("6b5160"),FERNE)
	for i in 17:
		var x := -0.27+(i-8)*0.142
		var h := 0.345 + 0.31*absf(x+0.27) + _zufall.randf()*0.18
		_berg(x,1.119,-3.174+i*0.001,0.261,h,Color("365762").lightened(_zufall.randf()*0.116),FERNE)


func _fenster() -> void:
	_aussicht()
	_brett(-0.27,2.882,-3.171,2.87,0.136,0.234,_rahmen)
	_brett(-0.27,1.127,-3.106,2.95,0.091,0.365,_rahmen)
	_brett(-0.27,1.077,-3.135,2.836,0.046,0.265,NUSS)
	for i in 3:
		var x := -0.27+(i-1)*1.31
		_brett(x,1.997,-3.132,0.112,1.732,0.212,_rahmen,PFOSTEN)
		_brett(x,1.997,-3.018,0.044,1.732,0.024,WEISS,PFOSTEN)
		if i != 1:
			_brett((x-0.27)/2,1.997,-3.11,0.042,1.732,0.112,_rahmen,PFOSTEN)
	_brett(-0.27,2.262,-3.097,2.63,0.068,0.107,_rahmen)
	_knauf(Vector3(-0.27,1.903,-3.003),0.032,BRONZE)
	_brett(-0.27,1.826,-2.945,0.035,0.178,0.028,BRONZE,MESSING)
	_rohr(Vector3(-1.874,2.994,-2.959),Vector3(1.334,2.994,-2.959),0.025,BRONZE)
	for s: float in [-1.0,1.0]:
		var rand := -0.27+s*1.35
		for i in 5:
			_rohr(Vector3(rand-s*i*0.112,2.946,-2.959),Vector3(rand-s*i*0.112,3.034,-2.959),0.021,_tuch,MATT)
		for i in 24:
			var a := i/24.0
			var b := (i+1)/24.0
			for j in 3:
				var p := _falte(a,j,s)
				var q := _falte(b,j,s)
				var r := _falte(b,j+1,s)
				var t := _falte(a,j+1,s)
				var farbe := _tuch if j<2 else WEISS
				if s < 0:
					_flaeche(p,t,r,q,farbe,KARO if j<2 else MATT)
				else:
					_flaeche(p,q,r,t,farbe,KARO if j<2 else MATT)
		_brett(rand-s*0.028,1.712,-2.953,0.227,0.073,0.105,HONIG)
	_pflanze(Vector3(-1.205,1.173,-3.024),0.71,true)
	_pflanze(Vector3(0.611,1.173,-3.027),0.68,_privat)
	_licht(Vector3(-0.56,2.03,-2.63),Color("ffedd7"),0.47,2.76)


func _falte(t: float, i: int, s: float) -> Vector3:
	var breite: float = [0.583,0.173,0.353,0.36][i]
	var y: float = [2.993,1.711,1.328,1.283][i]
	var welle := cos(t*TAU*4)
	return Vector3(-0.27+s*(1.459-t*breite),y+0.019*welle,-2.975+welle*0.041)


func _zeile() -> void:
	_brett(-1.2,0.068,-3.016,6.936,0.136,0.454,NUSS)
	_brett(-1.2,0.482,-2.996,7.0,0.718,0.555,_lack.darkened(0.44))
	var fliese := Color("eeddbb") if _privat else WEISS
	_brett(-3.144,1.251,-3.268,3.112,0.796,0.061,fliese,FLIESEN)
	_brett(-3.144,1.662,-3.256,3.112,0.048,0.095,_lack)
	_brett(1.675,1.251,-3.268,1.25,0.796,0.061,fliese,FLIESEN)
	_brett(1.675,1.662,-3.256,1.25,0.048,0.095,_lack)
	_brett(-1.2,0.949,-3.23,7.0,0.067,0.067,_profil)
	var platte := Color("bd8250") if _privat else Color("daaa72")
	_brett(-3.95,0.882,-2.975,1.5,0.076,0.65,platte)
	# In der Arbeitsplatte bleibt die Aussparung für das Keramikbecken.
	_brett(-1.623,0.882,-2.975,1.154,0.076,0.65,platte)
	_brett(0.939,0.882,-2.975,2.722,0.076,0.65,platte)
	_brett(-0.734,0.882,-3.228,0.624,0.076,0.144,platte)
	for i in 8:
		var x := -4.325+0.75*i+(1.0 if i>1 else 0.0)
		if i == 0 or i == 6:
			for j in 3:
				_tuer(x,0.25+j*0.233,-2.699,0.733,0.219,0.0)
		else:
			_tuer(x,0.485,-2.699,0.733,0.687,1.0 if i%2==0 else -1.0)
	# Das karierte Geschirrtuch hängt vor der mittleren Schranktür.
	_brett(0.378,0.788,-2.577,0.373,0.031,0.034,BRONZE,MESSING)
	for x: float in [0.216,0.54]:
		_brett(x,0.788,-2.625,0.028,0.031,0.096,BRONZE,MESSING)
	_brett(0.37,0.545,-2.558,0.254,0.537,0.027,_tuch,KARO)
	for y: float in [0.317,0.343]:
		_brett(0.37,y,-2.542,0.254,0.012,0.007,WEISS,MATT)


func _tuer(x: float, y: float, z: float, b: float, h: float, seite: float) -> void:
	_brett(x,y,z,b,h,0.058,_lack,PFOSTEN)
	_brett(x,y,z+0.035,b-0.105,h-0.081,0.024,_profil,PFOSTEN)
	_brett(x,y,z+0.052,b-0.147,h-0.117,0.019,_lack.lightened(0.064),PFOSTEN)
	if seite == 0.0:
		_brett(x,y,z+0.09,0.213,0.035,0.041,BRONZE,MESSING)
		for s: float in [-1.0,1.0]:
			_brett(x+s*0.092,y,z+0.07,0.027,0.039,0.043,BRONZE,MESSING)
	else:
		_knauf(Vector3(x+seite*(b*0.5-0.093),y+h*0.262,z+0.061),0.035,BRONZE)
		for s: float in [-1.0,1.0]:
			_brett(x-seite*(b*0.5-0.016),y+s*h*0.331,z+0.036,0.031,0.088,0.027,BRONZE,MESSING)


func _herd() -> void:
	var email := Color("f6e5bb") if _privat else Color("a34736")
	_brett(-2.70,0.47,-2.962,1.0,0.84,0.584,email,GLASUR)
	_brett(-2.70,0.394,-2.636,0.90,0.497,0.067,TINTE,MESSING)
	_brett(-2.70,0.382,-2.594,0.802,0.375,0.029,Color("514039"),GLASUR)
	for i in 3:
		_brett(-2.70,0.302+0.059*i,-2.577,0.746,0.011,0.007,Color("91634a"),MESSING)
	_brett(-2.70,0.613,-2.535,0.824,0.05,0.058,STAHL,MESSING)
	for s: float in [-1.0,1.0]:
		_brett(-2.70+0.368*s,0.612,-2.575,0.045,0.043,0.09,STAHL,MESSING)
	for i in 5:
		var p := Vector3(-3.075+i*0.184,0.767,-2.663)
		_rohr(p,p+Vector3.BACK*0.057,0.062,TINTE)
		_rohr(p+Vector3.BACK*0.055,p+Vector3.BACK*0.077,0.049,WEISS)
		_brett(p.x,0.785,-2.582,0.009,0.038,0.014,WEIN)
	_brett(-2.7,0.902,-2.975,1.0,0.04,0.65,STAHL,MESSING)
	for x: float in [-3.046,-2.354]:
		for z: float in [-3.112,-2.809]:
			_topf(Vector3(x,0.922,z),0.107,0.023,TINTE,MESSING)
			_topf(Vector3(x,0.945,z),0.076,0.007,Color("534c46"),MESSING)
	var mitte := Vector3(-2.7,0.922,-2.94)
	_topf(mitte,0.211,0.024,TINTE,MESSING,-1,24)
	_topf(mitte+Vector3.UP*0.024,0.181,0.019,Color("db612e") if not _privat else TINTE,GLASUR,-1,24)
	_abschluss("Herd")
	_topf(mitte+Vector3.UP*0.043,0.187,0.067,Color("37343a"),MESSING,0.228,28)
	_topf(mitte+Vector3.UP*0.11,0.23,0.012,STAHL,MESSING,-1,28)
	_topf(mitte+Vector3.UP*0.122,0.215,0.004,TINTE,MATT,-1,28)
	_rohr(mitte+Vector3(-0.174,0.097,0.097),mitte+Vector3(-0.312,0.137,0.2),0.027,STAHL)
	_rohr(mitte+Vector3(-0.279,0.122,0.18),mitte+Vector3(-0.519,0.147,0.359),0.041,NUSS,BRETT,0.048)
	_pfanne = _abschluss("Pfanne")
	# Abzugshaube aus verkanteten Blechen mit Messingrand und Arbeitslicht.
	_brett(-2.70,2.608,-3.127,0.534,0.989,0.34,email,GLASUR)
	_brett(-2.70,1.956,-2.997,1.238,0.146,0.592,email,GLASUR)
	_brett(-2.70,1.894,-2.991,1.257,0.038,0.614,BRONZE,MESSING)
	var a := Vector3(-3.318,2.019,-2.701)
	var b := Vector3(-2.082,2.019,-2.701)
	var c := Vector3(-2.433,2.467,-2.957)
	var d := Vector3(-2.967,2.467,-2.957)
	_flaeche(a,b,c,d,email,GLASUR)
	_flaeche(a,d,Vector3(d.x,d.y,-3.295),Vector3(a.x,a.y,-3.295),email,GLASUR)
	_flaeche(c,b,Vector3(b.x,b.y,-3.295),Vector3(c.x,c.y,-3.295),email,GLASUR)
	_brett(-2.7,1.871,-2.876,0.912,0.023,0.174,WARM,LICHT)
	_licht(Vector3(-2.7,1.73,-2.811),WARM,0.74,1.64)


func _spiegelei() -> void:
	if _privat:
		return
	var mitte := Vector3(-2.7,1.049,-2.94)
	for i in 6:
		_topf(mitte+Vector3(0.059*cos(i),i*0.00045,0.055*sin(i)),0.084,0.014,WEISS,GLASUR)
	_topf(mitte+Vector3.UP*0.013,0.061,0.031,Color("ffa311"),GLASUR,0.048,18)
	_topf(mitte+Vector3.UP*0.044,0.048,0.009,HONIG,GLASUR,0.031,18)
	_ei = _abschluss("Fruehstuecksei")


func _spuele() -> void:
	_brett(-0.045,0.929,-2.95,0.745,0.028,0.51,STAHL,MESSING)
	_brett(-0.734,0.846,-2.926,0.643,0.021,0.474,Color("b1b1a3"),GLASUR)
	_brett(-0.734,0.906,-3.142,0.643,0.134,0.043,WEISS,GLASUR)
	for s: float in [-1.0,1.0]:
		_brett(-0.734+s*0.298,0.906,-2.915,0.047,0.134,0.429,WEISS,GLASUR)
	_brett(-0.734,0.822,-2.66,0.643,0.302,0.09,WEISS,GLASUR)
	_brett(-0.734,0.675,-2.654,0.629,0.023,0.073,STAHL,MESSING)
	_topf(Vector3(-0.651,0.857,-2.897),0.047,0.005,TINTE,MESSING)
	for i in 10:
		_brett(-0.303+i*0.06,0.95,-2.95,0.02,0.018,0.411,WEISS,MESSING)
	_topf(Vector3(-0.436,0.973,-2.866),0.023,0.312,BRONZE,MESSING)
	_bogen(Vector3(-0.563,1.285,-2.866),Vector3.RIGHT*0.127,Vector3.UP*0.123,0.023,BRONZE)
	_topf(Vector3(-0.69,1.217,-2.866),0.026,0.071,BRONZE,MESSING)
	for s: float in [-1.0,1.0]:
		_topf(Vector3(-0.436,0.973,-2.866+s*0.106),0.034,0.095,BRONZE,MESSING)
		_brett(-0.436,1.068,-2.866+s*0.106,0.102,0.024,0.027,WEISS,GLASUR)
	if _privat:
		_tasse(Vector3(-0.154,0.961,-2.986),BLAU)
		_tasse(Vector3(0.092,0.961,-2.85),WEIN)
	else:
		_stapel(Vector3(-0.026,0.961,-2.93),4)


func _stapel(p: Vector3, anzahl: int) -> void:
	for i in anzahl:
		var boden := p+Vector3.UP*i*0.037
		_topf(boden,0.098,0.033,WEISS,GLASUR,0.161,18)
		_topf(boden+Vector3.UP*0.032,0.161,0.006,BLAU if _privat else GRUEN,GLASUR,-1,18)
		_topf(boden+Vector3.UP*0.038,0.148,0.002,WEISS,GLASUR,-1,18)


func _tasse(p: Vector3, farbe: Color) -> void:
	_topf(p,0.058,0.149,farbe,GLASUR,0.087)
	_topf(p+Vector3.UP*0.146,0.089,0.009,WEISS,GLASUR)
	_topf(p+Vector3.UP*0.155,0.074,0.002,NUSS,MATT)
	_bogen(p+Vector3(0.069,0.084,0),Vector3.UP*0.055,Vector3.RIGHT*0.064,0.014,farbe,GLASUR)


func _vorrat(p: Vector3, h: float, farbe: Color) -> void:
	_topf(p,0.096,h,WEISS,GLASUR)
	_topf(p+Vector3.UP*(0.33*h),0.097,h*0.223,farbe,GLASUR)
	_topf(p+Vector3.UP*h,0.106,0.024,farbe,GLASUR)
	_topf(p+Vector3.UP*(h+0.024),0.023,0.031,BRONZE,MESSING,0.033)


func _pflanze(p: Vector3, g: float, blueten: bool) -> void:
	var ton := Color("bd6041")
	_topf(p,0.122*g,0.246*g,ton,MATT,0.159*g)
	_topf(p+Vector3.UP*0.198*g,0.169*g,0.064*g,ton.lightened(0.16),MATT)
	_topf(p+Vector3.UP*0.262*g,0.141*g,0.004*g,NUSS,MATT)
	var wurzel := p+Vector3.UP*0.258*g
	for i in 12:
		var a := i*2.39
		var r := Vector3(cos(a),0,sin(a)*0.56)
		var breit := Vector3(-sin(a),0,cos(a))*0.073*g
		var hoch := (0.14+0.098*(i%3))*g
		var spitze := wurzel+Vector3.UP*hoch+r*(0.29-0.049*(i%3))*g
		var mitte := wurzel.lerp(spitze,0.52)+Vector3.UP*0.069*g
		var f := Color("407743").lightened(_zufall.randf()*0.21)
		_flaeche(wurzel,mitte+breit,spitze,mitte-breit,f,MATT)
		_flaeche(wurzel,mitte-breit,spitze,mitte+breit,f.darkened(0.11),MATT)
	if blueten:
		for i in 4:
			var blume := wurzel+Vector3(0.157*cos(i*2),0.462-0.069*(i%3),0.084*sin(i*2))*g
			_rohr(wurzel,blume,0.009*g,GRUEN,MATT,-1,5)
			for j in 5:
				var p1 := blume + Vector3(0.048*cos(j*1.257),0.048*sin(j*1.257),0)*g
				_rohr(p1,p1+Vector3.BACK*0.041*g,0.042*g,Color("d64034") if i%2==1 else WEIN,MATT,-1,7)
			_rohr(blume,blume+Vector3.BACK*0.053*g,0.021*g,HONIG,MATT,-1,7)


func _buecher(x: float, y: float, z: float, anzahl: int) -> void:
	var einband: Array[Color] = [WEIN,GRUEN,HONIG,BLAU,NUSS]
	for i in anzahl:
		var h := 0.33-0.087*absf(sin(i*2.32))
		_brett(x+0.078*i,y+h*0.5,z,0.074,h,0.203,einband[i%5],MATT)
		for s: float in [0.19,0.76]:
			_brett(x+0.078*i,y+h*s,z+0.105,0.073,0.014,0.009,BRONZE,MESSING)


func _kanne(p: Vector3, farbe: Color) -> void:
	_topf(p,0.142,0.16,farbe,GLASUR,0.176,18)
	_topf(p+Vector3.UP*0.16,0.176,0.145,farbe,GLASUR,0.104,18)
	_topf(p+Vector3.UP*0.306,0.119,0.039,BRONZE,MESSING,0.085)
	_topf(p+Vector3.UP*0.345,0.03,0.044,TINTE,MATT,0.037)
	_rohr(p+Vector3(-0.097,0.097,0),p+Vector3(-0.29,0.306,0),0.081,farbe,GLASUR,0.041)
	_rohr(p+Vector3(-0.29,0.294,0),p+Vector3(-0.29,0.334,0),0.043,BRONZE)
	_bogen(p+Vector3(0.129,0.166,0),Vector3.UP*0.115,Vector3.RIGHT*0.141,0.026,TINTE,MATT)


func _radio(p: Vector3) -> void:
	_kasten(p+Vector3.UP*0.172,Vector3(0.645,0.344,0.244),NUSS,BRETT)
	_kasten(p+Vector3(0,0.179,0.124),Vector3(0.593,0.278,0.032),SAND,MATT)
	_kasten(p+Vector3(0.009,0.226,0.143),Vector3(0.546,0.079,0.012),TINTE,MATT)
	for i in 19:
		_kasten(p+Vector3(-0.223+0.026*i,0.226,0.154),Vector3(0.007,0.036,0.006),WARM,LICHT)
	for i in 5:
		_kasten(p+Vector3(0,0.065+i*0.023,0.146),Vector3(0.312,0.009,0.018),NUSS,BRETT)
	for s: float in [-1.0,1.0]:
		_knauf(p+Vector3(s*0.23,0.119,0.14),0.049,BRONZE)
	_rohr(p+Vector3(-0.225,0.341,-0.056),p+Vector3(-0.309,0.611,-0.041),0.008,STAHL)


func _geschirr() -> void:
	# Links neben der Haube ein alter Schrank mit offenem Tellerfach.
	_brett(-4.042,2.214,-3.24,1.235,1.327,0.098,NUSS,PFOSTEN)
	for x: float in [-4.629,-3.455]:
		_brett(x,2.205,-3.092,0.078,1.328,0.381,_lack,PFOSTEN)
	for y: float in [1.579,2.041,2.855]:
		_brett(-4.042,y,-3.1,1.275,0.076,0.404,_lack)
		_brett(-4.042,y-0.013,-2.886,1.293,0.031,0.034,_profil)
	_brett(-4.042,2.914,-3.095,1.327,0.056,0.457,_profil)
	if _privat:
		_brett(-4.042,2.465,-3.1,1.236,0.051,0.382,_lack)
		_buecher(-4.523,2.079,-3.011,6)
		_kanne(Vector3(-3.738,2.079,-3.063),BLAU)
		_pflanze(Vector3(-4.364,2.491,-3.03),0.572,false)
		_stapel(Vector3(-3.892,2.491,-3.066),6)
		_vorrat(Vector3(-3.604,2.491,-3.039),0.186,WEIN)
	else:
		_tuer(-4.346,2.449,-2.911,0.591,0.749,1.0)
		_tuer(-3.738,2.449,-2.911,0.591,0.749,-1.0)
		_pflanze(Vector3(-4.384,2.942,-3.091),0.51,false)
	for i in 4:
		if i<2:
			_stapel(Vector3(-4.4+i*0.357,1.617,-3.069),5-i*2)
		else:
			_tasse(Vector3(-3.774,1.617+(i-2)*0.145,-3.082),WEIN if i==2 else WEISS)
	_kanne(Vector3(-3.707,0.92,-2.946),_tuch)
	_vorrat(Vector3(-4.21,0.92,-3.068),0.351,GRUEN)
	_vorrat(Vector3(-4.463,0.92,-3.068),0.273,WEIN)
	_tasse(Vector3(-4.29,0.92,-2.799),HONIG)
	# Holzbrett und verschiedene Werkzeuge im Steingutkrug.
	_brett(-1.924,1.168,-3.109,0.364,0.481,0.064,EICHE,PFOSTEN)
	_brett(-1.924,1.472,-3.109,0.119,0.209,0.061,EICHE,PFOSTEN)
	_rohr(Vector3(-1.924,1.506,-3.084),Vector3(-1.924,1.506,-3.067),0.031,NUSS)
	_topf(Vector3(-1.521,0.92,-2.85),0.101,0.246,_lack,GLASUR,0.12)
	for i in 4:
		var a := Vector3(-1.521,1.023,-2.857)
		var b := a+Vector3((i-1.5)*0.117,0.423+0.063*sin(i),0.047*cos(i*3))
		_rohr(a,b,0.015,EICHE,BRETT)
		_rohr(b,b+Vector3.BACK*0.025,0.053,EICHE if i!=1 else STAHL)
	# Unter dem Zifferblatt haben die Kaffeedosen ihren Platz.
	_brett(1.777,1.788,-3.117,1.106,0.084,0.368,_lack)
	_brett(1.777,1.784,-2.922,1.139,0.027,0.039,_profil)
	for i in 4:
		_vorrat(Vector3(1.398+i*0.241,1.83,-3.109),0.237-0.024*i,_tuch if i%2==1 else GRUEN)
	for x: float in [1.393,2.164]:
		_brett(x,1.682,-3.174,0.057,0.168,0.117,_lack)
		_topf(Vector3(x,1.708,-3.015),0.052,0.042,WARM,LICHT)
	_licht(Vector3(1.76,1.609,-2.81),WARM,0.47,1.34)
	if _privat:
		_radio(Vector3(1.694,0.92,-3.066))
		_pflanze(Vector3(0.839,0.92,-2.871),0.837,true)
		_vitrine()
	else:
		# Eine alte Kaffeemühle mit Kurbel, Auffangschublade und Trichter.
		_brett(1.847,1.044,-3.026,0.344,0.248,0.347,NUSS)
		_brett(1.847,1.046,-2.838,0.279,0.163,0.049,EICHE)
		_knauf(Vector3(1.847,1.046,-2.813),0.026,BRONZE)
		_topf(Vector3(1.847,1.168,-3.026),0.089,0.154,BRONZE,MESSING,0.18)
		_topf(Vector3(1.847,1.322,-3.026),0.148,0.008,NUSS)
		_topf(Vector3(1.847,1.327,-3.026),0.025,0.107,STAHL,MESSING)
		_brett(1.758,1.436,-3.026,0.212,0.021,0.036,STAHL,MESSING)
		_topf(Vector3(1.668,1.436,-3.026),0.031,0.066,NUSS,PFOSTEN)
		_pflanze(Vector3(0.762,0.92,-2.909),0.76,false)
		_tasse(Vector3(1.253,0.92,-2.812),WEISS)


func _vitrine() -> void:
	_brett(3.35,1.546,-3.241,1.795,3.019,0.096,NUSS,PFOSTEN)
	for s: float in [-1.0,1.0]:
		_brett(3.35+s*0.828,1.558,-2.986,0.129,3.07,0.569,_lack,PFOSTEN)
		_brett(3.35+s*0.828,1.521,-2.693,0.053,2.946,0.042,_profil,PFOSTEN)
		_tuer(3.35+s*0.375,0.50,-2.742,0.739,0.725,-s)
	for y: float in [0.090,0.918,1.89,2.439,3.036]:
		_brett(3.35,y,-2.97,1.794,0.085,0.607,_lack)
		_brett(3.35,y,-2.65,1.823,0.043,0.039,_profil)
	_brett(3.35,3.108,-2.97,1.913,0.066,0.661,_rahmen)
	_brett(3.35,1.419,-3.104,1.452,0.86,0.216,TINTE,MESSING)
	_brett(3.35,1.42,-2.978,1.328,0.76,0.049,GRUEN,PFOSTEN)
	for i in 9:
		_brett(2.786+0.141*i,1.419,-2.947,0.009,0.719,0.013,Color("203d39"))
	_brett(3.35,1.164,-2.931,0.32,0.052,0.082,BRONZE,MESSING)
	_buecher(2.74,1.933,-2.945,6)
	_kanne(Vector3(3.546,1.933,-2.927),WEISS)
	_tasse(Vector3(3.909,1.933,-2.881),BLAU)
	for i in 3:
		var p := Vector3(2.897+i*0.452,2.729,-3.062)
		_rohr(p,p+Vector3.BACK*0.049,0.209,BLAU,GLASUR,-1,24)
		_rohr(p+Vector3.BACK*0.049,p+Vector3.BACK*0.067,0.181,WEISS,GLASUR,-1,24)
		for j in 6:
			var q := p+Vector3(0.066*cos(j*PI/3),0.066*sin(j*PI/3),0.067)
			_rohr(q,q+Vector3.BACK*0.009,0.038,WEIN if i==1 else BLAU,GLASUR)
		_rohr(p+Vector3.BACK*0.067,p+Vector3.BACK*0.078,0.033,BRONZE)
		_brett(p.x,2.521,-3.032,0.176,0.081,0.099,EICHE)


func _uhr() -> void:
	var p := Vector3(1.819,2.598,-3.3)
	var farbe := BLAU if _privat else WEIN
	_rohr(p,p+Vector3.BACK*0.133,0.446,farbe,GLASUR,0.431,44)
	_rohr(p+Vector3.BACK*0.132,p+Vector3.BACK*0.159,0.404,BRONZE,MESSING,-1,44)
	_rohr(p+Vector3.BACK*0.157,p+Vector3.BACK*0.171,0.383,WEISS,MATT,-1,44)
	_rohr(p+Vector3.BACK*0.172,p+Vector3.BACK*0.231,0.03,BRONZE)
	for i in 60:
		var r := Basis(Vector3.BACK,TAU*i/60)
		var gross := i%5==0
		_kasten(p+r*Vector3(0,0.334,0.178),Vector3(0.028 if gross else 0.009,0.069 if gross else 0.024,0.011),TINTE,MATT,r)
	_abschluss("Kuechenuhr")
	for i in 3:
		var laenge: float = [0.207,0.286,0.319][i]
		var breite: float = [0.038,0.026,0.014][i]
		_brett(0,(laenge-0.067)*0.5,0,breite,laenge+0.067,0.009,WEIN if i==2 else TINTE,MATT)
		var zeiger := _abschluss(["Stunde","Minute","Sekunde"][i])
		zeiger.position = p+Vector3.BACK*(0.193+0.013*i)
		_zeiger.append(zeiger)
	uhr(720.0)


func _tisch() -> void:
	var holz := NUSS if _privat else EICHE
	for s: float in [-1.0,1.0]:
		_brett(0,0.632,0.10+s*0.425,2.139,0.136,0.096,holz)
		_brett(0,0.57,0.10+s*0.425,2.118,0.029,0.11,_profil)
		_brett(s*1.045,0.632,0.10,0.09,0.135,0.834,holz)
		for t: float in [-1.0,1.0]:
			var p := Vector3(s*1.045,0,0.1+t*0.425)
			_topf(p,0.084,0.057,NUSS,PFOSTEN,0.073)
			_topf(p+Vector3.UP*0.057,0.058,0.282,holz,PFOSTEN,0.078)
			_topf(p+Vector3.UP*0.339,0.087,0.047,NUSS,PFOSTEN)
			_topf(p+Vector3.UP*0.386,0.076,0.073,holz,PFOSTEN,0.088)
			_topf(p+Vector3.UP*0.459,0.088,0.071,holz,PFOSTEN,0.057)
			_kasten(p+Vector3.UP*0.62,Vector3(0.138,0.18,0.138),holz,PFOSTEN)
	# Die Tischkante ist gerundet. Der Läufer sitzt bündig auf Höhe des Gedecks.
	var mitte := Vector3(0,0.78,0.10)
	var ecken: Array[Vector3] = []
	for i in 4:
		var mitte_ecke := Vector3(1.14 if i==0 or i==3 else -1.14,0,0.505 if i<2 else -0.505)
		for j in 5:
			var a := PI*0.5*(i+j*0.25)
			ecken.append(mitte+mitte_ecke+Vector3(0.085*cos(a),0,0.085*sin(a)))
	for i in ecken.size():
		var a := ecken[i]
		var b := ecken[(i+1)%ecken.size()]
		var unten := Vector3.DOWN*0.087
		var ka := a+Vector3.DOWN*0.014
		var kb := b+Vector3.DOWN*0.014
		var da := a.lerp(mitte,0.014)
		var db := b.lerp(mitte,0.014)
		_flaeche(mitte,db,da,da,Color("d89b60") if _privat else Color("deaa6e"),TISCH)
		_flaeche(ka,da,db,kb,Color("e6b77d"),BRETT)
		_flaeche(a+unten,ka,kb,b+unten,holz,BRETT)
		_flaeche(mitte+unten,a+unten,b+unten,b+unten,holz,BRETT)
	for s: float in [-1.0,1.0]:
		_brett(0,0.697,0.1+s*0.592,0.702,0.164,0.013,_tuch,KARO)
		_brett(0,0.621,0.1+s*0.593,0.708,0.015,0.018,WEISS,MATT)
		for i in 18:
			_brett(-0.323+i*0.038,0.597,0.1+s*0.594,0.014,0.042,0.011,WEISS,MATT)
