extends Node3D
## Fiktiver Fliegerhorst nördlich von Ellighofen. +X führt zur Dorfstraße.
## Nur Hindernisse in Fußhöhe gehen als lokale Kisten in die Wegplanung ein.
const ORT := Vector3(-3136,47.448,4780)
const HOF := Rect2(-50.0,-15.0,66.0,34.0)
const HALLEN := Rect2(-136,-15,86,46)
const SUED := Rect2(-50,19,66,12)
const STAFFEL := Rect2(-158,-51,108,36)
const PISTE := Rect2(-76,31,68,198)
const LUFTSCHIFF := Rect2(-240,-51,82,36)
const WOHNHOF := Rect2(-240,-15,104,46)
const KASERNE := Rect2(-240,31,164,194)
const FELDER := [HOF,HALLEN,SUED,STAFFEL,PISTE,LUFTSCHIFF,WOHNHOF,KASERNE]
const EINFAHRT := Rect2(16.0,-2.0,12.0,8.0)
const RASENRAND := 0.26
const STAHL := Color("364348")
const FIRN := Color("ecede1")
const SCHILF := Color("778779")
const GRUEN := Color("34554d")
const GOLD := Color("f5ac37")
const ALU := Color("a1aaa6")
const STEIN := Color("89897f")
const TEER := Color("262f33")
const GLAS := Color("506e7b")
const ROST := Color("b6402a")
const LICHT := Color("fff1cb")
enum { BAU, NAH, BODEN, GLASFELD, LICHTER, DRAHT }
var sperren: Array[AABB] = []
var _teile: Array[SurfaceTool] = []
var _fest := StaticBody3D.new()


static func befestigt(p: Vector3) -> bool:
	var ort := Vector2(p.x-ORT.x,p.z-ORT.z)
	for feld: Rect2 in FELDER:
		if feld.grow(RASENRAND).has_point(ort): return true
	return EINFAHRT.grow(RASENRAND).has_point(ort)


func baue() -> void:
	if _fest.is_inside_tree() or _fest.get_parent() != null:
		return
	_fest.name = "WesthofBaukoerper"
	add_child(_fest)
	for i in 6:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_teile.append(st)
	_hof()
	_halle()
	_wache()
	_tor()
	preload("res://scripts/vorfeld.gd").baue(self)
	preload("res://scripts/fliegerhorst.gd").baue(self)
	preload("res://scripts/waffenlager.gd").baue(self)
	preload("res://scripts/kasernenring.gd").baue(self)
	_zaun(Vector3(-49.82,0,-14.82),Vector3(15.82,0,-14.82))
	_zaun(Vector3(15.82,0,-14.82),Vector3(15.82,0,-2.46))
	_zaun(Vector3(15.82,0,6.46),Vector3(15.82,0,30.82))
	_zeige(BAU,"HalleUndPforte",_stoff(0.66,0.12),440.0)
	_zeige(NAH,"RahmenUndBeschlaege",_stoff(0.46,0.28),115.0)
	_zeige(BODEN,"Rollfeld",_belag(),600.0,false)
	_zeige(GLASFELD,"Fenster",_stoff(0.15,0.38),440.0,false)
	_zeige(LICHTER,"Positionslichter",_shader(LEUCHTEN),210.0,false)
	_zeige(DRAHT,"Maschendraht",_shader(GEFLECHT),100.0,false)
	_teile.clear()


func _stoff(rau: float,metall: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rau
	m.metallic = metall
	return m


func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


func _zeige(nr: int,titel: String,stoff: Material,weite: float,schatten := true) -> void:
	var teil := MeshInstance3D.new()
	teil.name = titel
	_teile[nr].index()
	teil.mesh = _teile[nr].commit()
	teil.material_override = stoff
	teil.visibility_range_end = weite
	if not schatten:
		teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(teil)


func _flaeche(nr: int,p: Vector3,u: Vector3,v: Vector3,ton: Color) -> void:
	var st := _teile[nr]
	st.set_color(ton)
	st.set_normal(u.cross(v).normalized())
	st.add_vertex(p-u-v)
	st.add_vertex(p-u+v)
	st.add_vertex(p+u+v)
	st.add_vertex(p-u-v)
	st.add_vertex(p+u+v)
	st.add_vertex(p+u-v)


func _teil(p: Vector3,m: Vector3,ton: Color,nr := BAU,dreh := Basis.IDENTITY) -> void:
	var x := dreh.x*(m.x*0.5)
	var y := dreh.y*(m.y*0.5)
	var z := dreh.z*(m.z*0.5)
	_flaeche(nr,p+x,y,z,ton)
	_flaeche(nr,p-x,y,-z,ton)
	_flaeche(nr,p+y,z,x,ton)
	_flaeche(nr,p-y,z,-x,ton)
	_flaeche(nr,p+z,x,y,ton)
	_flaeche(nr,p-z,x,-y,ton)


func _box(p: Vector3,m: Vector3,weg := true,dreh := Basis.IDENTITY) -> void:
	var k := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = m
	k.shape = form
	k.transform = Transform3D(dreh,p)
	_fest.add_child(k)
	if weg:
		sperren.append(AABB(p-m*0.5,m))


func _wand(p: Vector3,m: Vector3,ton: Color) -> void:
	_teil(p,m,ton)
	_box(p,m)


func _schrift(wort: String,p: Vector3,groesse: float) -> void:
	var text := Label3D.new()
	text.text = wort
	text.font_size = 100
	text.pixel_size = groesse
	text.outline_size = 0
	text.modulate = FIRN
	text.double_sided = false
	text.transform = Transform3D(Basis(Vector3.UP,PI*0.5),p)
	text.visibility_range_end = 145.0
	add_child(text)


## Gemessene Höhen der Fuchstal-Dreiecke an der Straße im 1-m-Raster.
const RAND := [0.4433,0.4498,0.4563,0.4584,0.4601,0.4618,0.4634,0.4651,0.4668]


func _rampe() -> void:
	var oben := PackedVector3Array()
	var st := _teile[BODEN]
	st.set_color(STEIN)
	for i in 8:
		var a := Vector3(16,0,i-2)
		var b := Vector3(28,RAND[i]+0.006,i-2)
		var c := Vector3(28,RAND[i+1]+0.006,i-1)
		var d := Vector3(16,0,i-1)
		for dreieck: Array in [[a,b,c],[a,c,d]]:
			var u: Vector3 = dreieck[1]-a
			var v: Vector3 = dreieck[2]-a
			st.set_normal(v.cross(u).normalized())
			for punkt: Vector3 in dreieck:
				st.add_vertex(punkt)
				oben.append(punkt)
		if i == 0 or i == 7:
			var start := a if i == 0 else d
			var ende := b if i == 0 else c
			var lang := (ende-start)*0.5
			_flaeche(BODEN,(start+ende)*0.5-Vector3.UP*0.22,lang,Vector3.UP*(-0.22 if i==0 else 0.22),STEIN)
	var rampe := CollisionShape3D.new()
	var netz := ConcavePolygonShape3D.new()
	netz.set_faces(oben)
	rampe.shape = netz
	_fest.add_child(rampe)


func _hof() -> void:
	# Die Unterkante reicht auch an der tiefsten Stelle ins Gelände.
	var p := Vector3(-17,-0.46,2)
	var m := Vector3(HOF.size.x,0.92,HOF.size.y)
	_teil(p,m,STEIN,BODEN)
	_box(p,m,false)
	_rampe()
	for i in 12:
		var a := i*TAU/12.0
		var licht := Vector3(cos(a),0,sin(a))*9.85
		_teil(licht+Vector3.UP*0.018,Vector3(0.30,0.042,0.22),STAHL,NAH)
		_teil(licht+Vector3.UP*0.057,Vector3(0.21,0.037,0.12),Color("84efcf"),LICHTER)
	# Entwässerung vor der Halle mit beidseitigen Winkelprofilen.
	_teil(Vector3(-24.6,0.005,2),Vector3(0.26,0.014,20),TEER,NAH)
	for i in 80:
		_teil(Vector3(-24.6,0.017,-7.9+0.25*i),Vector3(0.24,0.014,0.075),STEIN,NAH)


func _halle() -> void:
	# Schiebetore stehen in den Taschen beiderseits der 16 m breiten Öffnung.
	_wand(Vector3(-46.84,3.35,2),Vector3(0.32,6.7,28),SCHILF)
	for s: float in [-1,1]:
		var z := 2+13.84*s
		_wand(Vector3(-36.5,3.35,z),Vector3(20.36,6.7,0.32),SCHILF)
		_wand(Vector3(-26.16,3.35,2+11*s),Vector3(0.32,6.7,6),GRUEN)
		_teil(Vector3(-36.5,0.42,z),Vector3(20.42,0.84,0.39),STEIN)
		_teil(Vector3(-25.93,2.95,2+11*s),Vector3(0.15,5.9,5.94),SCHILF)
		for i in 14:
			_teil(Vector3(-25.84,2.95,2+s*(8.18+0.43*i)),Vector3(0.064,5.82,0.06),ALU,NAH)
		_teil(Vector3(-25.79,1.08,2+11*s),Vector3(0.05,0.29,5.93),GOLD)
		_teil(Vector3(-25.76,3.01,2+8.08*s),Vector3(0.12,6.02,0.16),TEER)
		# Geschosshohes Rhythmusfeld aus Stahlstützen, Oberlichtern und Stegen.
		for i in 6:
			var x := -46.6+4.04*i
			_teil(Vector3(x,3.35,z),Vector3(0.20,6.70,0.50),STAHL)
			if i == 5: continue
			for seite: float in [-1,1]:
				var fenster := Vector3(x+2.02,4.87,z+0.178*seite)
				_teil(fenster,Vector3(3.66,1.49,0.05),STAHL)
				for k in 4:
					_teil(fenster+Vector3(-1.35+0.90*k,0,0.042*seite),Vector3(0.84,1.34,0.05),GLAS,GLASFELD)
		# Satteldach mit Stehfalzen, Traufrinne und Ortgang.
		var b := Basis(Vector3.RIGHT,s*atan(2.4/14.0))
		var dach := Vector3(-36.5,7.88,2+7.20*s)
		var mass := Vector3(22.5,0.24,14.68)
		_teil(dach,mass,STAHL,BAU,b)
		_box(dach,mass,false,b)
		for i in 23:
			_teil(dach+b.y*0.15+Vector3.RIGHT*(i-11),Vector3(0.05,0.088,14.55),ALU,NAH,b)
		_teil(dach+Vector3.RIGHT*11.26,Vector3(0.10,0.38,14.64),FIRN,BAU,b)
		_teil(Vector3(-36.5,6.53,2+14.5*s),Vector3(22.6,0.19,0.23),STAHL)
		for x: float in [-46.38,-26.62]:
			_teil(Vector3(x,3.3,2+14.17*s),Vector3(0.16,6.6,0.19),ALU,NAH)
	# Giebelscheiben und sichtbare Fachwerkträger unter dem Dach.
	for s: float in [-1,1]:
		var x := -36.5+s*10.48
		for seite: float in [-1,1]:
			var st := _teile[BAU]
			st.set_color(SCHILF)
			st.set_normal(Vector3.RIGHT*seite)
			st.add_vertex(Vector3(x,6.64,2-14*seite))
			st.add_vertex(Vector3(x,6.64,2+14*seite))
			st.add_vertex(Vector3(x,9.12,2))
		_box(Vector3(x,7.32,2),Vector3(0.12,1.32,14),false)
	for x: float in [-45.9,-41.3,-36.5,-31.7,-27.1]:
		_teil(Vector3(x,6.49,2),Vector3(0.29,0.30,27.5),STAHL)
		for s: float in [-1,1]:
			_teil(Vector3(x,7.63,2+6.85*s),Vector3(0.21,0.27,13.95),STAHL,BAU,Basis(Vector3.RIGHT,s*0.17))
			for i in 4:
				var h := 2.04-0.52*i
				_teil(Vector3(x,6.52+h*0.5,2+s*(0.6+3*i)),Vector3(0.15,h,0.15),ALU,NAH)
			_teil(Vector3(x,6.32,2+6*s),Vector3(0.35,0.10,3.5),LICHT,LICHTER)
	_teil(Vector3(-26.0,6.28,2),Vector3(0.65,0.84,28.16),GRUEN)
	_box(Vector3(-26.0,6.28,2),Vector3(0.65,0.84,28.16),false)
	_teil(Vector3(-25.65,6.60,2),Vector3(0.06,0.095,28.20),GOLD)
	_schrift("HANGAR   01",Vector3(-25.63,6.20,2),0.0061)
	Wetter.regenschutz(self,Vector3(-36.5,6.75,2),Vector3(21.4,0.6,28))


func _wache() -> void:
	_box(Vector3(12.8,1.58,11.75),Vector3(5.6,3.16,6.5))
	_teil(Vector3(12.8,0.59,11.75),Vector3(5.6,1.18,6.5),STEIN)
	_teil(Vector3(12.8,1.19,11.75),Vector3(5.73,0.14,6.62),FIRN)
	_teil(Vector3(12.8,2.91,11.75),Vector3(5.62,0.67,6.51),GRUEN)
	_teil(Vector3(12.8,3.24,11.58),Vector3(6.39,0.19,7.74),STAHL)
	_teil(Vector3(12.8,3.14,7.78),Vector3(6.34,0.08,0.10),GOLD)
	for s: float in [-1,1]:
		_teil(Vector3(12.8,1.91,11.75+s*3.18),Vector3(5.56,1.38,0.07),GLAS,GLASFELD)
		_teil(Vector3(12.8+2.73*s,1.91,11.75),Vector3(0.07,1.38,6.42),GLAS,GLASFELD)
		for i in 5:
			_teil(Vector3(10.08+1.36*i,1.91,11.75+3.19*s),Vector3(0.13,1.4,0.12),STAHL)
			_teil(Vector3(12.8+2.74*s,1.91,8.59+1.58*i),Vector3(0.14,1.4,0.13),STAHL)
		_teil(Vector3(12.8+s*1.65,3.13,8.05),Vector3(1.0,0.10,0.23),LICHT,LICHTER)
	_teil(Vector3(10,1.28,13.9),Vector3(0.17,2.56,1.32),GRUEN)
	_teil(Vector3(9.90,1.87,13.9),Vector3(0.05,1.02,0.99),GLAS,GLASFELD)
	_teil(Vector3(9.88,1.09,13.50),Vector3(0.11,0.05,0.23),ALU,NAH)
	_schrift("WACHE",Vector3(15.66,2.88,11.75),0.0040)


func _tor() -> void:
	for s: float in [-1,1]:
		var z := 2+s*4.25
		_wand(Vector3(15.74,2.4,z),Vector3(0.52,4.8,0.50),STAHL)
		_teil(Vector3(15.74,0.4,z),Vector3(0.66,0.80,0.50),STEIN)
		for i in 3:
			_teil(Vector3(16.02,1.12+0.42*i,z),Vector3(0.06,0.20,0.49),GOLD if i!=1 else FIRN,NAH)
		_teil(Vector3(15.74,5.94,z),Vector3(0.23,0.20,0.23),ROST,LICHTER)
	_teil(Vector3(15.74,5.29,2),Vector3(0.84,1.08,9.42),GRUEN)
	_box(Vector3(15.74,5.29,2),Vector3(0.84,1.08,9.42),false)
	_teil(Vector3(15.74,5.85,2),Vector3(1.12,0.10,9.62),ALU)
	_teil(Vector3(16.19,4.82,2),Vector3(0.08,0.10,9.47),GOLD)
	_schrift("WESTHOF",Vector3(16.205,5.34,2),0.0105)
	for s: float in [-1,1]:
		for i in 3:
			_teil(Vector3(16.19,5.34,2+s*(2.98+i*0.40)),Vector3(0.055,0.55,0.17),FIRN if i==0 else GOLD,BAU,Basis(Vector3.RIGHT,s*0.43))
		_teil(Vector3(15.74,4.70,2+2.4*s),Vector3(0.34,0.10,1.8),LICHT,LICHTER)


func _zaun(a: Vector3,b: Vector3) -> void:
	var m := (a+b)*0.5
	var laenge := a.distance_to(b)
	var n := ceili(laenge/2.95)
	var u := (b-a).normalized()
	var dreh := Basis(u,Vector3.UP,u.cross(Vector3.UP))
	_box(m+Vector3.UP*1.03,u.abs()*laenge+Vector3.UP*2.06+dreh.z.abs()*0.16)
	_teil(m+Vector3.UP*0.09,Vector3(laenge,0.23,0.26),STEIN,BAU,dreh)
	_teil(m+Vector3.UP*2.03,Vector3(laenge,0.07,0.07),GRUEN,BAU,dreh)
	_flaeche(DRAHT,m+Vector3.UP*1.11,(b-a)*0.5,Vector3.UP*0.92,GRUEN)
	for i in n+1:
		_teil(a.lerp(b,float(i)/n)+Vector3.UP*1.12,Vector3(0.086,2.06,0.086),GRUEN)


func _belag() -> Material:
	var stoff := _shader(BETON)
	stoff.set_shader_parameter("korn",preload("res://texturen/hofbeton_albedo.png"))
	stoff.set_shader_parameter("relief",preload("res://texturen/hofbeton_normal.png"))
	stoff.set_shader_parameter("poren",preload("res://texturen/hofbeton_orm.png"))
	return stoff


const LEUCHTEN := """
shader_type spatial;
global uniform float nacht;
void fragment(){
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb*(0.14+2.0*nacht);
}
"""

const GEFLECHT := """
shader_type spatial;
render_mode cull_disabled;
varying vec2 ort;
void vertex(){
	ort = vec2(abs(NORMAL.x)>0.5?VERTEX.z:VERTEX.x,VERTEX.y);
}
void fragment(){
	vec2 p = vec2(ort.x+ort.y,ort.x-ort.y)/0.146;
	vec2 g = abs(fract(p+0.5)-0.5);
	float px = max(fwidth(p.x),fwidth(p.y));
	ALPHA = (1.0-smoothstep(0.02,0.04+0.42*px,min(g.x,g.y)))*(1.0-smoothstep(0.34,0.82,px));
	ALPHA_SCISSOR_THRESHOLD = 0.52;
	ALBEDO = vec3(0.046,0.077,0.06);
	ROUGHNESS = 0.54;
}
"""

const BETON := """
shader_type spatial;
#include "res://shader/naesse.gdshaderinc"
uniform sampler2D korn : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D poren : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 ort;
varying vec3 welt;
varying vec3 n;
void vertex(){
	ort = VERTEX;
	welt = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	n = NORMAL;
}
void fragment(){
	vec2 p = ort.xz;
	float px = max(0.001,length(fwidth(p))*0.56);
	vec2 uv = p/2.8;
	vec3 zement = texture(korn,uv).rgb;
	float k = zement.r;
	vec2 rauheit = texture(poren,uv).rg;
	vec2 gefuege = texture(relief,uv).xy*2.0-1.0;
	float fleck = _n_wert(p*0.4);
	vec2 zelle = (p+vec2(2.0,3.0))/vec2(5.5,4.25);
	vec2 rand = abs(fract(zelle+0.5)-0.5)*vec2(5.5,4.25);
	float fuge = (1.0-smoothstep(0.006,0.011+px,min(rand.x,rand.y)))*min(1.0,0.018/px);
	// Lange Felder und individuelle Plattenfarben brechen das kleine Korn auf.
	vec3 grob = texture(korn,vec2(p.x*0.063+p.y*0.038,p.y*0.063-p.x*0.038)).rgb;
	float platte = _n_hash(floor(zelle));
	vec3 c = mix(zement,grob,0.42)*(0.72+0.21*fleck+0.18*platte);
	if(n.y > 0.9){
		float radius = length(p);
		float ring = abs(radius-9.2)-0.22;
		float h = min(max(abs(abs(p.x)-1.95)-0.46,abs(p.y)-3.4),max(abs(p.x)-1.98,abs(p.y)-0.46));
		float linie = 1.0-smoothstep(-px,px,min(ring,h));
		float streifen = max(abs(abs(p.y-2.0)-6.8)-0.082,max(p.x+10.0,-42.0-p.x));
		float randspur = max(16.0-p.x,abs(abs(p.y-2.0)-3.7)-0.07);
		float gelb = 1.0-smoothstep(-px,px,min(streifen,randspur));
		float abrieb = clamp(0.61+0.53*k+fleck*0.16,0.55,1.0);
		float reifen = (1.0-smoothstep(0.06,0.30,abs(abs(p.y-2.0)-0.81)))*smoothstep(8.0,19.0,p.x);
		c *= 1.0-0.19*reifen;
		if(p.y>=49.0){
			// Reparierte Asphaltdecke mit versetzten Bahnen und ausgefransten Bremsspuren.
			float x = abs(p.x+42.0);
			float asphalt = 1.0-smoothstep(23.95,24.06,x+0.14*fleck);
			float naht = abs(fract(x/6.0+0.5)-0.5)*6.0;
			float bahn = _n_hash(vec2(floor((p.x+42.0)/6.0),5.0));
			vec3 schwarz = vec3(0.076,0.086,0.095)*(0.8+0.20*bahn+0.19*fleck)+vec3(0.21,0.215,0.22)*grob.r+vec3(0.12*k);
			schwarz *= 1.0-0.18*(1.0-smoothstep(0.02,0.05+px,naht));
			float spuren = abs(x-2.85-0.17*sin(p.y*0.09)-0.12*fleck);
			float belag = smoothstep(56.0,86.0,p.y)*(1.0-smoothstep(190.0,224.0,p.y));
			float gummi = (1.0-smoothstep(0.06,0.62+px,abs(spuren-0.42)))*belag;
			schwarz *= 1.0-(0.22+0.31*fleck)*gummi;
			c = mix(c,schwarz,asphalt);
			fuge *= 1.0-asphalt;
		}
		if(p.y < -15.0 && p.x < -50.0){
			// Gebrauchsspuren an den Abstellplätzen.
			float x = min(abs(p.x+62.0),min(abs(p.x+78.0),min(abs(p.x+92.0),abs(mod(p.x+117.5,17.0)-8.5))));
			float oel = 1.0-smoothstep(0.18,1.35,length(vec2(x,p.y+31.0))+(fleck-0.5)*0.86);
			c *= 1.0-0.59*oel;
		}
		c = mix(c,vec3(0.88,0.52,0.07),gelb*abrieb);
		c = mix(c,vec3(0.96,0.95,0.89),linie*abrieb);
		c *= 1.0-0.60*fuge;
	}else{
		c *= 0.64;
	}
	float rau = rauheit.g;
	AO = rauheit.r;
	if(n.y > 0.9){
		vec3 struktur = (VIEW_MATRIX*vec4(gefuege.x,0.0,-gefuege.y,0.0)).xyz;
		NORMAL = normalize(NORMAL + struktur * 0.57);
	}
	float spek = 0.32;
	bool dach = (abs(p.x+36.5)<10.3 && abs(p.y-2.0)<14.0)
		|| (abs(p.x+119.5)<14.5 && abs(p.y-7.0)<20.0)
		|| (abs(p.x+66.0)<11.1 && abs(p.y+6.0)<7.0);
	if(!dach) nass(c,rau,spek,welt,n);
	ALBEDO = c;
	ROUGHNESS = rau;
	SPECULAR = spek;
}
"""
