extends Node3D
## Unterführung der B 17 unter Fuchstalbahn und Schongauer Straße. Netze und Kollision liegen fertig in
## strecke/unterfuehrung.bin (Tools/baue_unterfuehrung.py). Das Gelände dazu trägt bahnflur.gd.
const DATEI := "res://strecke/unterfuehrung.bin"
## Zwischen diesen Punkten der Achse liegt der Deckel: für das Dämmerlicht darunter.
const LICHT_VON := Vector3(-1151.6,29.3,2697.2)
const LICHT_BIS := Vector3(-1126.4,29.3,2750.4)


func _ready() -> void:
	name = "Unterfuehrung"
	var d := FileAccess.get_file_as_bytes(DATEI)
	if d.size()<32:
		push_error("unterfuehrung.bin fehlt. Bitte Tools/baue_bahnflur.py ausführen.")
		return
	var o := 0
	for stoff: Array in [["Beton",_stoff(BETON),1400.0,true],["Pflaster",_stoff(PFLASTER),700.0,false],
			["Gelaender",_lack(Color(0.035,0.115,0.33)),420.0,false],["Staebe",_stoff(STAEBE),240.0,false]]:
		var ecken := d.decode_s32(o)
		var nummern := d.decode_s32(o+4)
		o += 8
		if ecken==0:
			continue
		var daten := []
		daten.resize(Mesh.ARRAY_MAX)
		daten[Mesh.ARRAY_VERTEX] = d.slice(o,o+ecken*12).to_vector3_array()
		daten[Mesh.ARRAY_NORMAL] = d.slice(o+ecken*12,o+ecken*24).to_vector3_array()
		# Beton: Helligkeit im Durchlass. Pflaster: Abstand zum Rand. Stäbe: Länge am Geländer, beides in Metern.
		var wert := d.slice(o+ecken*24,o+ecken*28).to_float32_array()
		var uv := PackedVector2Array()
		for w in wert:
			uv.append(Vector2(w,0.0))
		daten[Mesh.ARRAY_TEX_UV] = uv
		o += ecken*28
		daten[Mesh.ARRAY_INDEX] = d.slice(o,o+nummern*4).to_int32_array()
		o += nummern*4
		var netz := ArrayMesh.new()
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
		var bild := MeshInstance3D.new()
		bild.name = stoff[0]
		bild.mesh = netz
		bild.material_override = stoff[1]
		bild.visibility_range_end = stoff[2]
		bild.visibility_range_end_margin = 20.0
		bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if stoff[3] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bild)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(d.slice(o+4,o+4+d.decode_s32(o)*12).to_vector3_array())
	var form := CollisionShape3D.new()
	form.shape = shape
	var traeger := StaticBody3D.new()
	traeger.name = "Unterfuehrung"
	traeger.add_child(form)
	add_child(traeger)
	_daemmerlicht()


## Unter dem Deckel fehlt das Himmelslicht. Die Sonde ersetzt es für alles darin, auch für Wagen und Figuren.
func _daemmerlicht() -> void:
	var sonde := ReflectionProbe.new()
	sonde.name = "Daemmerlicht"
	sonde.update_mode = ReflectionProbe.UPDATE_ONCE
	sonde.interior = true
	sonde.cull_mask = 0
	sonde.intensity = 0.0
	sonde.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	sonde.ambient_color = Color(0.62,0.68,0.76)
	sonde.ambient_color_energy = 0.42
	var laengs := LICHT_BIS-LICHT_VON
	sonde.size = Vector3(10.6,5.5,laengs.length())
	sonde.blend_distance = 1.0
	sonde.max_distance = 8.0
	add_child(sonde)
	sonde.look_at_from_position((LICHT_VON+LICHT_BIS)*0.5,LICHT_BIS)


func _stoff(code: String) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = Shader.new()
	s.shader.code = code
	s.set_shader_parameter("korn",preload("res://texturen/putz.jpg"))
	return s


func _lack(farbe: Color) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = farbe
	s.metallic = 0.15
	s.roughness = 0.42
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	return s


## Sichtbeton: Schaltafeln 2,5 x 1,25 m mit Ankerlöchern, Regenfahnen unter dem Gesims, dunkler Fuß.
const BETON := """
shader_type spatial;
global uniform float naesse;
uniform sampler2D korn : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 ort;
varying vec3 dreh;
void vertex() { ort = VERTEX; dreh = NORMAL; }
float fuge(float u, float je, float halb) {
	float w = fwidth(u);
	float a = abs(fract(u/je+0.5)-0.5)*je;
	return (1.0-smoothstep(halb,halb+w+0.004,a))*min(1.0,2.0*halb/max(w,0.0001));
}
void fragment() {
	bool wand = abs(dreh.y)<0.5;
	vec2 quer = normalize(vec2(-dreh.z,dreh.x)+vec2(0.00001,0.0));
	vec2 f = wand ? vec2(dot(ort.xz,quer),ort.y) : ort.xz;
	float k1 = texture(korn,f*0.55).r;
	float k2 = texture(korn,f*0.061+0.37).r;
	float fahne = texture(korn,vec2(f.x*0.42,f.y*0.018)).r;
	vec3 c = vec3(0.325,0.325,0.312)*(0.74+0.30*k1)*(0.72+0.52*k2);
	if (wand) {
		float n = max(fuge(f.x,2.5,0.006),fuge(f.y,1.25,0.006));
		c *= 1.0-0.34*n;
		vec2 anker = vec2(fract(f.x/1.25+0.25)-0.5,fract(f.y/1.25+0.5)-0.5)*1.25;
		c *= 1.0-0.45*(1.0-smoothstep(0.018,0.030+fwidth(f.x),length(anker)))*min(1.0,0.03/max(fwidth(f.x),0.0001));
		c *= mix(1.0,0.66,smoothstep(0.50,0.72,fahne)*0.8);
	} else {
		c *= 1.0-0.22*smoothstep(0.42,0.66,k2);
	}
	c *= mix(0.55,1.0,clamp(UV.x,0.0,1.1));
	ALBEDO = c*(1.0-0.28*naesse);
	ROUGHNESS = 0.92-0.35*naesse*(1.0-k1);
	AO = clamp(0.35+0.75*UV.x,0.0,1.0);
	SPECULAR = 0.3*clamp(UV.x,0.2,1.0);
}
"""


## Böschungspflaster aus Bruchsteinen in Mörtel, Gras in den Fugen und am Rand.
const PFLASTER := """
shader_type spatial;
global uniform float naesse;
uniform sampler2D korn : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 ort;
void vertex() { ort = VERTEX; }
vec2 wurf(vec2 p) { return fract(sin(vec2(dot(p,vec2(127.1,311.7)),dot(p,vec2(269.5,183.3))))*43758.5453); }
void fragment() {
	// Bruchstein im Verband: krumme Kanten, 20 bis 45 cm groß.
	vec2 krumm = vec2(texture(korn,ort.xz*0.83).r,texture(korn,ort.zx*0.83+0.5).r)-0.5;
	vec2 f = vec2(ort.x*3.1+ort.y*1.1,ort.z*4.0)+krumm*0.55;
	vec2 zelle = floor(f);
	float nah = 9.0;
	float zweit = 9.0;
	vec2 stein = vec2(0.0);
	for (int j=-1;j<=1;j++) for (int i=-1;i<=1;i++) {
		vec2 g = zelle+vec2(float(i),float(j));
		float d = length(g+0.14+0.72*wurf(g)-f);
		if (d<nah) { zweit = nah; nah = d; stein = g; } else if (d<zweit) { zweit = d; }
	}
	float k1 = texture(korn,ort.xz*1.9).r;
	float k2 = texture(korn,ort.xz*0.11).r;
	if (UV.x+(k2-0.5)*0.5+(k1-0.5)*0.2<0.06) discard;
	float w = fwidth(f.x)+fwidth(f.y);
	float kante = zweit-nah;
	float fuge = 1.0-smoothstep(0.03,0.15+w,kante);
	fuge *= clamp(0.5/max(w,0.5),0.0,1.0);
	vec2 t = wurf(stein+7.0);
	vec3 c = mix(vec3(0.118,0.116,0.110),vec3(0.245,0.232,0.205),t.x)*(0.45+1.0*k1)*(0.80+0.35*t.y);
	// Wölbung der Steine: zum Rand dunkler, sonst läge alles in einer Ebene.
	c *= mix(1.0,0.62+0.38*smoothstep(0.05,0.42,kante),clamp(0.6/max(w,0.6),0.0,1.0));
	float moos = smoothstep(0.52,0.68,k2);
	c = mix(c,mix(vec3(0.050,0.047,0.041),vec3(0.046,0.058,0.022),moos)*(0.6+0.8*k1),fuge);
	c = mix(c,vec3(0.062,0.072,0.030)*(0.6+0.8*k1),moos*0.35);
	ALBEDO = c*(1.0-0.30*naesse);
	ROUGHNESS = 0.94-0.30*naesse*(1.0-fuge);
	SPECULAR = 0.25;
}
"""


## Füllstäbe alle 12,5 cm. Aus der Ferne zählt ihr Anteil an der Fläche, so flimmert nichts.
const STAEBE := """
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
void fragment() {
	float w = fwidth(UV.x);
	float a = abs(fract(UV.x/0.125)-0.5)*0.125;
	float deckung = smoothstep(-0.5,0.5,(0.008-a)/max(w,0.0001));
	deckung = mix(deckung,0.128,smoothstep(0.02,0.06,w));
	ALBEDO = vec3(0.035,0.115,0.33);
	METALLIC = 0.15;
	ROUGHNESS = 0.42;
	ALPHA = deckung;
}
"""
