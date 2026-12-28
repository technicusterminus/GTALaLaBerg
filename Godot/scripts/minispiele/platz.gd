extends Node3D
## Streetball am Klinikum, S_N4_P0. Lokale Achsen X quer und Z längs.
## Umriss und Zugang © OpenStreetMap-Mitwirkende, siehe Docs/Streetballplatz.md.
const MITTE := Vector3(-1795.14908, 26.694, 143.68702)
const ZUGANG := Vector3(-1784.558, 26.7903, 151.459)
const RING_Z := 8.6
const HOEHE := 3.05
const BRETT_Z := 8.975
const RADIUS := 0.225
const BREITE := 10.753
const LAENGE := 20.277
const GIER := 0.35242

const STEIN := Color("958f83")
const METALL := Color("92a1a5")
const SCHIEFER := Color("253c49")
const POLSTER := Color("13556b")
const LEINEN := Color("f7f3e8")
const ORANGE := Color("f45f21")
const ZAUN := Color("386152")

var _bau: SurfaceTool
var _traeger: StaticBody3D
var _netze := {}
var _bewegungen := {}


static func lage() -> Transform3D:
	# Ausgleichsebene durch das Geländegitter. Einheitsachsen erhalten die
	# Ball- und Korbmaße auch am leicht geneigten Hang.
	var quer := Vector3(1.0, 0.002078, 0.0).normalized()
	var oben := Vector3(-0.002078, 1.0, -0.006092).normalized()
	var ausrichtung := Basis(Vector3.UP, GIER) * Basis(quer, oben, quer.cross(oben))
	return Transform3D(ausrichtung, MITTE)


func baue() -> void:
	if _traeger != null:
		return
	global_transform = lage()
	_traeger = StaticBody3D.new()
	_traeger.name = "Platzkoerper"
	_traeger.collision_mask = 0
	add_child(_traeger)
	_hartflaeche()
	_spielfeld()
	_beginn()
	# Unterbau und schmale, umlaufende Betonkante. Die Seitenflächen
	# reichen bis unter die alte Bodenhaut, auch an den vier Ecken.
	_kasten(Vector3(0, -0.078, 0), Vector3(BREITE, 0.126, LAENGE), STEIN)
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3((BREITE * 0.5 - 0.05)*s, -0.065, 0), Vector3(0.10, 0.13, LAENGE), STEIN)
		_kasten(Vector3(0, -0.065, (LAENGE * 0.5 - 0.05)*s), Vector3(BREITE - 0.2, 0.13, 0.10), STEIN)
		_korb(s)
	_zaun()
	_abschluss(self, "KoerbeUndEinfassung", 130.0)
	_beginn()
	_flechtwerk()
	_bau = null


## Wie die Gartenwege beim Sektorladen die echte Asphaltfläche anmelden.
## Außerhalb der Betonfassung gilt das unveränderte Wiesenraster des Sektors.
func _hartflaeche() -> void:
	var sektor := get_parent()
	if not sektor.has_meta(&"harte_bodenflaechen"):
		return
	var hart: Dictionary = sektor.get_meta(&"harte_bodenflaechen")
	var x := BREITE*0.5
	var z := LAENGE*0.5
	var a := to_global(Vector3(-x,0,-z))
	var b := to_global(Vector3(x,0,-z))
	var c := to_global(Vector3(x,0,z))
	var d := to_global(Vector3(-x,0,z))
	# Erst beim Sektoraufbau laden. Die Karte nutzt bereits vor dem
	# Konto-Autoload die Zugangslage und braucht keine Stadtabhängigkeiten.
	var rasen = load("res://scripts/gras.gd")
	rasen._eintragen(hart,a,b,c,Vector3.ZERO)
	rasen._eintragen(hart,a,c,d,Vector3.ZERO)


func _spielfeld() -> void:
	var eben := PlaneMesh.new()
	eben.size = Vector2(BREITE - 0.2, LAENGE - 0.2)
	var farbe := ShaderMaterial.new()
	farbe.shader = Shader.new()
	farbe.shader.code = BELAG
	eben.material = farbe
	var anstrich := MeshInstance3D.new()
	anstrich.mesh = eben
	anstrich.name = "Asphalt"
	anstrich.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(anstrich)
	_kollision("Belag", Vector3(0, -0.07, 0), Vector3(BREITE, 0.14, LAENGE))


func _kollision(titel: String, ort: Vector3, masse: Vector3, winkel := 0.0) -> void:
	var kasten := BoxShape3D.new()
	kasten.size = masse
	var form := CollisionShape3D.new()
	form.name = titel
	form.shape = kasten
	form.position = ort
	form.rotation.y = winkel
	_traeger.add_child(form)


func _korb(s: float) -> void:
	var ende := "Sued" if s > 0 else "Nord"
	var fuss := Vector3(0, 0.0, s*9.85)
	_kasten(fuss + Vector3.UP*0.025, Vector3(0.44, 0.05, 0.43), SCHIEFER)
	_kasten(fuss + Vector3.UP*1.82, Vector3(0.15, 3.60, 0.15), METALL)
	_kasten(fuss + Vector3.UP*3.64, Vector3(0.17, 0.044, 0.17), SCHIEFER)
	_kasten(fuss + Vector3.UP*1.02, Vector3(0.275, 1.95, 0.275), POLSTER)
	for y: float in [0.12, 0.49, 1.59, 1.93]:
		_kasten(fuss + Vector3.UP*y, Vector3(0.282, 0.041, 0.282), SCHIEFER)
	_kollision("Pfosten" + ende, fuss + Vector3.UP*1.82, Vector3(0.275, 3.64, 0.275))
	# Hinteres Tragwerk und Brettrahmen. Die Vorderseite liegt bei 8,975 m.
	for seite: float in [-1.0, 1.0]:
		_stab(fuss + Vector3.UP*2.35, Vector3(seite*0.49, 3.19, s*9.09), 0.036, METALL)
		_kasten(Vector3(seite*0.49, 3.415, s*9.08), Vector3(0.066, 0.94, 0.058), METALL)
	for y: float in [3.15, 3.62]:
		_kasten(Vector3(0, y, s*9.50), Vector3(0.081, 0.075, 0.81), METALL)
		_kasten(Vector3(0, y, s*9.125), Vector3(1.08, 0.075, 0.049), METALL)
	var brett := Vector3(0, 3.425, s*(BRETT_Z + 0.035))
	_kasten(brett, Vector3(1.8, 1.05, 0.07), LEINEN)
	_kollision("Brett" + ende, brett, Vector3(1.8, 1.05, 0.07))
	for seite: float in [-1.0, 1.0]:
		_kasten(Vector3(seite*0.853, 3.425, s*(BRETT_Z-0.003)), Vector3(0.043, 0.99, 0.006), SCHIEFER)
		_kasten(Vector3(0, 3.425+seite*0.475, s*(BRETT_Z-0.003)), Vector3(1.66, 0.04, 0.006), SCHIEFER)
		_kasten(Vector3(seite*0.272, 3.25, s*(BRETT_Z-0.004)), Vector3(0.042, 0.45, 0.008), ORANGE)
		_kasten(Vector3(0, 3.25+seite*0.204, s*(BRETT_Z-0.004)), Vector3(0.506, 0.042, 0.008), ORANGE)
		_stab(Vector3(0, 2.98, s*8.95), Vector3(seite*0.169, HOEHE, s*8.76), 0.011, ORANGE)
	_kasten(Vector3(0, 3.0, s*8.955), Vector3(0.17, 0.155, 0.04), ORANGE)
	_kasten(Vector3(0, 3.036, s*8.9), Vector3(0.114, 0.036, 0.142), ORANGE)
	var ort := Vector3(0, HOEHE, s*RING_Z)
	for i in 32:
		_stab(ort + _radial(TAU*i/32.0, RADIUS+0.011), ort + _radial(TAU*(i+1)/32.0, RADIUS+0.011), 0.011, ORANGE)
	var knoten := Node3D.new()
	knoten.name = "Netz" + ende
	knoten.position = ort
	add_child(knoten)
	_netze[int(s)] = knoten


func _radial(winkel: float, radius: float) -> Vector3:
	return Vector3(cos(winkel)*radius, 0, sin(winkel)*radius)


func _flechtwerk() -> void:
	# Die beiden Korbnetze teilen ein Mesh. Zwölf Schlaufen, vier versetzte
	# Rautenreihen und eine nach unten leicht ausgestellte Abschlusskante.
	var radien := [0.231, 0.202, 0.176, 0.144, 0.138, 0.155]
	for i in 12:
		for j in 5:
			var a := TAU*(i + 0.5*j)/12.0
			var von := _radial(a, radien[j]) - Vector3.UP*(0.092*j)
			for s: float in [-1.0, 1.0]:
				var nach := _radial(a + s*PI/12.0, radien[j+1]) - Vector3.UP*(0.092*(j+1))
				_stab(von, nach, 0.0045, LEINEN, 4)
	var teil := _abschluss(_netze[1], "Geflecht", 55.0)
	var kopie := teil.duplicate() as MeshInstance3D
	_netze[-1].add_child(kopie)


func netz(seite: int) -> void:
	if not _netze.has(seite):
		return
	if _bewegungen.has(seite) and _bewegungen[seite].is_valid():
		_bewegungen[seite].kill()
	var n: Node3D = _netze[seite]
	var impuls := create_tween().set_trans(Tween.TRANS_SINE)
	_bewegungen[seite] = impuls
	impuls.tween_property(n, "scale:y", 1.27, 0.095)
	impuls.tween_property(n, "scale:y", 0.84, 0.13)
	impuls.tween_property(n, "scale:y", 1.06, 0.135)
	impuls.tween_property(n, "scale:y", 1.0, 0.15)


func _zaun() -> void:
	# Südöstliches Ende des OSM-Zauns 305753033. Der zweite Zaun liegt am
	# Rand des Weges 305753046, der hier als breiteres Straßenmesh vorliegt.
	# Die Zufahrt vom Parkplatz und die Seite zum Bolzplatz bleiben offen.
	var ecke := Vector3(8.445, 0, -12.627)
	_zaunreihe(Vector3(-8.1, 0, -12.813), ecke, 7, "Nord")
	_zaunreihe(ecke, Vector3(8.243, 0, 9.05), 9, "Ost")


func _zaunreihe(a: Vector3, b: Vector3, felder: int, titel: String) -> void:
	var laenge := a.distance_to(b)
	var mitte := (a+b)*0.5
	var winkel := atan2(a.z-b.z, b.x-a.x)
	_kollision("Ballfang" + titel, mitte + Vector3.UP*1.27, Vector3(laenge, 2.64, 0.075), winkel)
	for i in felder+1:
		var fuss := a.lerp(b, float(i)/felder)
		_kasten(fuss + Vector3.UP*1.24, Vector3(0.073, 2.74, 0.071), ZAUN)
		_kasten(fuss + Vector3.UP*2.613, Vector3(0.082, 0.023, 0.08), SCHIEFER)
	# Zugdrähte bleiben räumlich. Die feineren Maschen nutzen die
	# Pixelabdeckung im Kamerabild, damit kein zerrissenes Muster entsteht.
	for h: float in [0.09,1.33,2.57]:
		_stab(a+Vector3.UP*h, b+Vector3.UP*h, 0.013, ZAUN, 6)
	var draht := ShaderMaterial.new()
	draht.shader = Shader.new()
	draht.shader.code = DRAHT
	draht.set_shader_parameter("maschen",Vector2(felder*14,16))
	var flaeche := QuadMesh.new()
	flaeche.size = Vector2(laenge,2.48)
	flaeche.material = draht
	var gitter := MeshInstance3D.new()
	gitter.name = "Drahtgitter" + titel
	gitter.mesh = flaeche
	gitter.rotation.y = winkel
	gitter.position = mitte+Vector3.UP*1.33
	gitter.visibility_range_end = 130.0
	gitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gitter)


const DRAHT := """
shader_type spatial;
render_mode cull_disabled, blend_mix;
uniform vec2 maschen;
void fragment() {
	vec2 g = UV*maschen;
	vec2 pixel = max(fwidth(g),vec2(0.0001));
	vec2 breite = vec2(0.029,0.030);
	vec2 d = abs(fract(g+0.5)-0.5);
	vec2 halb = 0.5*pixel;
	vec2 anteil = clamp((min(d+halb,breite)-max(d-halb,-breite))/pixel,vec2(0.0),vec2(1.0));
	anteil = mix(anteil,2.0*breite,smoothstep(vec2(0.22),vec2(0.78),pixel));
	ALBEDO = vec3(0.042,0.118,0.085);
	METALLIC = 0.26;
	ROUGHNESS = 0.62;
	ALPHA = 1.0-(1.0-anteil.x)*(1.0-anteil.y);
}
"""


func _beginn() -> void:
	_bau = SurfaceTool.new()
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bau.set_smooth_group(-1)


func _abschluss(eltern: Node3D, titel: String, ferne: float) -> MeshInstance3D:
	_bau.generate_normals()
	_bau.index()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.68
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = _bau.commit()
	teil.material_override = material
	teil.visibility_range_end = ferne
	eltern.add_child(teil)
	return teil


func _flaeche(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_bau.add_vertex(a)
	_bau.add_vertex(b)
	_bau.add_vertex(c)
	_bau.add_vertex(a)
	_bau.add_vertex(c)
	_bau.add_vertex(d)


func _kasten(mitte: Vector3, masse: Vector3, farbe: Color) -> void:
	_bau.set_color(farbe)
	var kanten := [Vector3.RIGHT*masse.x*0.5, Vector3.UP*masse.y*0.5, Vector3.BACK*masse.z*0.5]
	for i in 3:
		var x: Vector3 = kanten[i]
		var y: Vector3 = kanten[(i+1)%3]
		var z: Vector3 = kanten[(i+2)%3]
		for s: float in [-1.0, 1.0]:
			var p := mitte+x*s
			_flaeche(p-y-z*s, p-y+z*s, p+y+z*s, p+y-z*s)


func _stab(a: Vector3, b: Vector3, radius: float, farbe: Color, segmente := 8) -> void:
	var achse := (b-a).normalized()
	var x := achse.cross(Vector3.UP if absf(achse.y) < 0.99 else Vector3.RIGHT).normalized()*radius
	var z := x.cross(achse)
	var von := x
	_bau.set_color(farbe)
	for i in segmente:
		var winkel := TAU*(i+1)/segmente
		var bis := x*cos(winkel) + z*sin(winkel)
		_flaeche(a+von, a+bis, b+bis, b+von)
		von = bis


# Linien, Ausläufe, Farbfelder und Verschleiß werden auf derselben Ebene
# berechnet. So liegen auch bei flachen Kamerawinkeln keine Flächen übereinander.
const BELAG := """
shader_type spatial;
render_mode cull_back;
global uniform float naesse;
varying vec2 ort;

void vertex() {
	ort = VERTEX.xz;
}

float korn(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(0.1031,0.11369,0.13787));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}

float fleck(vec2 p) {
	vec2 g = floor(p);
	vec2 r = fract(p);
	r = r*r*(3.0-2.0*r);
	return mix(mix(korn(g),korn(g+vec2(1.0,0.0)),r.x),
		mix(korn(g+vec2(0.0,1.0)),korn(g+vec2(1.0)),r.x),r.y);
}

float streifen(float s, float halb, float breite) {
	return 1.0-smoothstep(halb-breite,halb+breite,abs(s));
}

void fragment() {
	vec2 p = abs(ort);
	float aa = clamp(0.5*length(fwidth(ort)),0.001,0.19);
	float grob = fleck(ort*0.71);
	float fein = mix(korn(floor(ort*145.0)),0.5,smoothstep(0.004,0.026,aa));
	float schliff = fleck(ort*9.1 + grob*0.61);
	float mitte = length(p);
	float wurf = length(p-vec2(0.0,5.25));
	float bogen = length(p-vec2(0.0,8.60));
	float rand = max(p.x-4.97,p.y-9.47);
	float zone = max(p.x-1.94,5.25-p.y);
	vec3 asphalt = vec3(0.104,0.127,0.142);
	vec3 blau = vec3(0.036,0.129,0.173);
	vec3 ziegel = vec3(0.364,0.105,0.047);
	vec3 kreide = vec3(0.86,0.839,0.714);
	vec3 ton = mix(asphalt,blau,0.68*(1.0-smoothstep(-aa,aa,rand)));
	ton = mix(ton,ziegel,0.82*(1.0-smoothstep(-aa,aa,max(rand,zone))));
	ton = mix(ton,ziegel,0.90*(1.0-smoothstep(1.27-aa,1.27+aa,mitte)));
	float linie = min(abs(rand),abs(p.y));
	linie = min(linie,abs(mitte-1.27));
	linie = min(linie,abs(zone));
	float halbkreis = abs(wurf-1.46);
	if (p.y > 5.25 && sin(atan(p.y-5.25,p.x+0.001)*28.0)<0.0) {
		halbkreis = 1.0;
	}
	linie = min(linie,halbkreis);
	linie = min(linie,abs(bogen-4.43));
	linie = min(linie,abs(bogen-1.16));
	if (p.x > 1.94 && p.x < 2.13) {
		linie = min(linie,min(abs(p.y-6.35),min(abs(p.y-7.35),abs(p.y-8.35))));
	}
	float strich = streifen(linie,0.028,aa)*(1.0-smoothstep(0.02,0.04+aa,rand));
	float spuren = smoothstep(0.12,0.47,schliff+0.22*grob);
	ton = mix(ton,kreide,strich*(0.6+0.36*spuren));
	ton *= 0.81 + 0.18*grob + 0.20*schliff;
	ton += (fein-0.5)*0.079;
	float nass = naesse * (0.65 + 0.35*grob);
	ALBEDO = max(ton,vec3(0.002)) * (1.0 - 0.32*nass);
	ROUGHNESS = mix(0.78+0.18*fein, 0.28+0.14*schliff, nass);
}
"""
