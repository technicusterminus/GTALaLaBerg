extends RefCounted
## Trainingsplatz. Alle Maße relativ zur Mitte des Anstoßkreises.
## Die durchgehende Platte des Hofes trägt auch Laufbahn und Rasen.
const MITTE := Vector3(-198.5,0.90,162.0)
const WEISS := Color("#edece4")
const SEIL := Color("#c7cbbd")
const HOLZ := Color("#b48150")
const ORANGE := Color("#ed7034")


static func baue(hof) -> void:
	# Ein Material für das gesamte Feld, damit Linien und Stadionkurven
	# auch aus der Luft ohne konkurrierende Dreiecke gezeichnet werden.
	var boden := MeshInstance3D.new()
	boden.name = "Sportplatz"
	var flaeche := PlaneMesh.new()
	flaeche.size = Vector2(75.0,104.0)
	boden.mesh = flaeche
	boden.position = MITTE+Vector3.UP*0.018
	boden.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stoff: ShaderMaterial = hof._shader(BELAG)
	stoff.set_shader_parameter("wiese",preload("res://texturen/wiese.jpg"))
	stoff.set_shader_parameter("korn",preload("res://texturen/hofbeton_albedo.png"))
	boden.material_override = stoff
	boden.visibility_range_end = 850.0
	hof.add_child(boden)
	for s: float in [-1,1]:
		_tor(hof,MITTE+Vector3(0,0.02,s*33.5),s)
		for seite: float in [-1,1]:
			var ecke := MITTE+Vector3(seite*21.0,0.02,s*33.5)
			hof._teil(ecke+Vector3.UP*0.77,Vector3(0.035,1.54,0.035),WEISS)
			hof._teil(ecke+Vector3(0.17,1.37,0.035),Vector3(0.36,0.25,0.014),ORANGE,hof.BAU,Basis(Vector3.UP,-0.23))
			_lichtmast(hof,MITTE+Vector3(seite*30.4,0,s*32.5),seite)
		# Zwischen den Blöcken bleibt der Durchgang vom Ostweg frei.
		for i in 3:
			_bank(hof,MITTE+Vector3(33.1+i*0.90,0.02,s*8.15),i)
		_bank(hof,MITTE+Vector3(-33.2,0.02,s*5.7),0,-1.0)
		# Sitzbänke an der Gegengeraden, daneben je ein Korb.
		var korb := MITTE+Vector3(-33.2,0.4,s*9.2)
		hof._wand(korb,Vector3(0.46,0.78,0.46),hof.GRUEN)
		hof._teil(korb+Vector3.UP*0.41,Vector3(0.52,0.07,0.52),hof.ALU)
		hof._teil(korb+Vector3.UP*0.45,Vector3(0.36,0.016,0.36),hof.TEER)


## Auf dem Aufstellbügel liegt das Netz oben knapp einen Meter tief.
## Die Rückwand läuft nach unten schräg aus. Das Tor bleibt vorn offen.
static func _tor(hof,ort: Vector3,s: float) -> void:
	var oben := Vector3.UP*2.50
	var hinten := Vector3.BACK*s
	var quer := Vector3(7.42,0.10,0.10)
	hof._teil(ort+oben,quer,WEISS)
	hof._box(ort+oben,quer,false)
	hof._teil(ort+hinten*1.78+Vector3.UP*0.04,Vector3(7.42,0.08,0.08),hof.ALU)
	hof._teil(ort+hinten*0.88+oben,Vector3(7.38,0.045,0.045),SEIL)
	hof._box(ort+hinten*1.55+Vector3.UP,Vector3(7.4,2.0,0.11))
	for seite: float in [-1,1]:
		var fuss := ort+Vector3.RIGHT*3.66*seite
		hof._teil(fuss+oben*0.5,Vector3(0.10,2.5,0.10),WEISS)
		hof._teil(fuss+oben+hinten*0.44,Vector3(0.055,0.055,0.88),WEISS)
		hof._teil(fuss+Vector3.UP*0.04+hinten*0.89,Vector3(0.08,0.08,1.78),hof.ALU)
		hof._box(fuss+hinten*0.80+Vector3.UP*1.12,Vector3(0.10,2.24,1.70))
		# Die Seitenmaschen folgen dem schrägen Rücken.
		for i in range(1,12):
			var tiefe := 1.78*i/12.0
			var h := minf(2.5,2.5*(1.78-tiefe)/0.90)
			hof._teil(fuss+hinten*tiefe+Vector3.UP*h*0.5,Vector3(0.012,h,0.012),SEIL,hof.NAH)
		for i in range(1,17):
			var tiefe := 1.78-0.90*i/17.0
			hof._teil(fuss+hinten*tiefe*0.5+oben*i/17.0,Vector3(0.012,0.012,tiefe),SEIL,hof.NAH)
	var winkel := Basis(Vector3.RIGHT,-s*atan(0.90/2.5))
	for i in 51:
		var fuss := ort+Vector3.RIGHT*((i-25)*7.32/50.0)
		hof._teil(fuss+oben+hinten*0.44,Vector3(0.012,0.012,0.88),SEIL,hof.NAH)
		hof._teil(fuss+oben*0.5+hinten*1.33,Vector3(0.012,2.657,0.012),SEIL,hof.NAH,winkel)
	for i in range(1,17):
		hof._teil(ort+oben*i/17.0+hinten*(1.78-0.90*i/17.0),Vector3(7.32,0.012,0.012),SEIL,hof.NAH)
	for i in range(1,6):
		hof._teil(ort+oben+hinten*(0.88*i/6.0),Vector3(7.32,0.012,0.012),SEIL,hof.NAH)


static func _bank(hof,p: Vector3,stufe: int,seite := 1.0) -> void:
	var h := 0.19*stufe
	if stufe>0:
		hof._wand(p+Vector3.UP*h*0.5,Vector3(0.90,h,6.12),hof.STEIN)
	var sitz := p+Vector3.UP*(0.45+h)
	for i in 4:
		hof._teil(sitz+Vector3.RIGHT*(0.13*i-0.195),Vector3(0.117,0.063,6.0),HOLZ.lightened(0.032*i))
	for i in 5:
		var fuss := p+Vector3(0,h,1.42*(i-2))
		hof._teil(fuss+Vector3.UP*0.21,Vector3(0.10,0.42,0.085),hof.GRUEN)
		hof._teil(fuss+Vector3.UP*0.39,Vector3(0.52,0.063,0.095),hof.STAHL)
		hof._teil(fuss+Vector3.UP*0.023,Vector3(0.49,0.046,0.11),hof.STAHL)
	hof._box(sitz-Vector3.UP*0.22,Vector3(0.54,0.48,6.0))
	if stufe==1 or (stufe==0 and seite>0): return
	for z: float in [-2.84,0.0,2.84]:
		hof._teil(sitz+Vector3(seite*0.26,0.03,z),Vector3(0.071,0.88,0.071),hof.GRUEN)
	for i in 2:
		hof._teil(sitz+Vector3(seite*0.219,0.23+0.152*i,0),Vector3(0.053,0.132,6.0),HOLZ)
	hof._box(sitz+Vector3(seite*0.24,0.23,0),Vector3(0.09,0.45,6.0),false)


static func _lichtmast(hof,p: Vector3,seite: float) -> void:
	hof._teil(p+Vector3.UP*0.32,Vector3(0.48,0.64,0.48),hof.STEIN)
	hof._wand(p+Vector3.UP*5.15,Vector3(0.18,10.3,0.18),hof.ALU)
	hof._teil(p+Vector3.UP*10.15,Vector3(0.15,0.12,2.6),hof.STAHL)
	var dreh := Basis(Vector3.BACK,seite*0.47)
	for i in 3:
		var mitte := p+Vector3(-seite*0.18,10.32,(i-1)*0.82)
		hof._teil(mitte,Vector3(0.27,0.57,0.75),hof.STAHL,hof.BAU,dreh)
		hof._teil(mitte-dreh.x*seite*0.14,Vector3(0.03,0.46,0.64),hof.LICHT,hof.LICHTER,dreh)


const BELAG := """
shader_type spatial;
#include "res://shader/naesse.gdshaderinc"
uniform sampler2D wiese : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D korn : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 ort;
varying vec3 welt;
void vertex(){
	ort = VERTEX.xz;
	welt = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

float deckung(float d, float breite, float aa){
	return (1.0-smoothstep(breite-aa,breite+aa,d))*min(1.0,breite/aa);
}

void fragment(){
	vec2 p = abs(ort);
	float aa = clamp(0.33*length(fwidth(ort)),0.003,0.5);
	float grob = _n_wert(ort*0.32);
	float fein = texture(korn,ort*1.35).r;
	vec3 halme = texture(wiese,ort*0.32).rgb;
	vec3 wechsel = texture(wiese,vec2(ort.x+ort.y,ort.x-ort.y)*0.065).rgb;
	float stufe = smoothstep(-0.15,0.15,cos(ort.y*0.75));
	vec3 gras = mix(halme,wechsel,0.26)*vec3(0.78,1.05,0.82);
	gras = mix(gras,vec3(0.074,0.184,0.051),0.34)*(0.81+0.19*grob+0.12*stufe);
	// Abgetretenes Gras im Torraum und am Anstoßpunkt.
	float tor = length(vec2(p.x*0.53,p.y-32.9));
	float kahl = 1.0-smoothstep(0.48,2.4,min(tor,length(p)*1.8)+0.70*grob-0.25*fein);
	gras = mix(gras,vec3(0.32,0.20,0.098)*(0.72+fein),0.69*kahl);
	// Zwei identische Hälften mit Strafraum, Torraum und Anstoßkreis.
	float rand = max(p.x-21.0,p.y-33.5);
	float linie = min(abs(rand),max(p.y,p.x-21.0));
	linie = min(linie,abs(length(p)-7.50));
	linie = min(linie,max(abs(max(p.x-15.5,20.5-p.y)),p.y-33.5));
	linie = min(linie,max(abs(max(p.x-7.5,28.5-p.y)),p.y-33.5));
	float punkt = length(vec2(p.x,p.y-24.5));
	linie = min(linie,max(abs(punkt-7.5),p.y-20.5));
	linie = min(linie,min(punkt,length(p))-0.09);
	linie = min(linie,max(abs(length(p-vec2(21.0,33.5))-1.0),rand));
	vec3 kreide = vec3(0.91,0.90,0.78)*(0.77+0.16*grob+0.13*fein);
	vec3 c = mix(gras,kreide,deckung(linie,0.061,aa));
	// Drei 1,22 m breite Bahnen mit versetzten Startmarken und Ziellinie.
	float r = length(vec2(p.x,max(p.y-19.0,0.0)))-27.80;
	float bahn = 1.0-smoothstep(1.83-aa,1.83+aa,abs(r-1.83));
	float spur = mod(r,1.22);
	float nummer = floor(clamp(r,0.0,3.65)/1.22);
	float abrieb = (1.0-smoothstep(0.12,0.45,abs(spur-0.61)))*(1.0-0.28*nummer);
	vec3 rot = vec3(0.36,0.081,0.044)*(0.65+0.20*grob+0.68*fein-0.15*abrieb);
	float strich = min(spur,1.22-spur);
	if(ort.x>0.0){
		strich = min(strich,min(abs(ort.y-15.0),abs(ort.y+17.0-nummer*3.83)));
	}
	c = mix(c,mix(rot,kreide,deckung(strich,0.038,aa)),bahn);
	float bord = min(abs(r),abs(r-3.66));
	c = mix(c,vec3(0.40,0.39,0.34)*(0.72+fein),deckung(bord,0.095,aa));
	// Seitenwege und der gepflasterte Anschluss an der Ostseite.
	float weg = max(abs(p.x-34.25)-2.15,p.y-13.0);
	weg = min(weg,max(32.10-ort.x,p.y-1.80));
	vec2 fugen = abs(fract(ort/vec2(0.60,0.40)+0.5)-0.5)*vec2(0.60,0.40);
	float fuge = deckung(min(fugen.x,fugen.y),0.005,aa);
	vec3 stein = vec3(0.32,0.31,0.275)*(0.70+fein+0.13*grob-0.43*fuge);
	float pflaster = 1.0-smoothstep(-aa,aa,weg);
	c = mix(c,stein,pflaster);
	float hart = max(pflaster,bahn);
	float rau = mix(0.96,0.81,hart);
	float spek = 0.21;
	if(hart>0.5){
		nass(c,rau,spek,welt,vec3(0.0,1.0,0.0));
	}else{
		c *= 1.0-0.24*naesse;
	}
	ALBEDO = c;
	ROUGHNESS = rau;
	SPECULAR = spek;
}
"""
