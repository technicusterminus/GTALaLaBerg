extends Node3D
## Vorne ist -Z, der Boden liegt bei Y=0. Je Fahrer ein Netz und eine Oberfläche.
## UV.x trägt das Gelenk, UV.y die Seite. Alle Varianten teilen sich den Shader.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const ACHSE := Vector3(0,0.345,0.535)
const LAGER := Vector3(0,0.31,0.045)
const HUEFTE := Vector3(0,0.94,0.205)
const LAENGE := 0.369
const SOHLE := Vector3(0,0.084,0.06)
const KURBEL := 0.155
const SCHWARZ := "262933"
const ALU := "b3bec2"
const CREME := "ffe9be"
const NUSS := "704232"
const FARBEN := [
	# Rahmen, Jacke, Besatz, Fell, Schnauze
	["d74832","176c78","e9ad39","a74b29","fff0cc"],
	["14695f","c64b37","fbc96c","586379","ffefe0"],
	["f2b74e","4c5885","8ed1cd","864831","dfad78"],
	["395371","e0a13b","285969","78503c","ffcf91"],
	["91425e","4c7761","f1bb70","c3b9ab","ffefe0"],
	["3e9190","833553","f8b793","60402e","db9858"],
	["224d58","be6137","ffe1b3","9e897c","f9d1ab"],
	["e7964c","4176a1","ffe6b4","3b3844","ebcbaa"]
]
static var _formen := {}
static var _raeder := {}
static var _shader: Shader
var _stoff := ShaderMaterial.new()
var _phase := 0.0
var _punkte := PackedVector3Array()
var _normalen := PackedVector3Array()
var _farben := PackedColorArray()
var _index := PackedInt32Array()
var _uv := PackedVector2Array()
var _teil := Vector2.ZERO


func baue(nr: int) -> void:
	var typ:=posmod(nr,FARBEN.size())
	_phase=nr*1.784
	if not _shader:
		_shader=Shader.new()
		_shader.code="""
shader_type spatial;
uniform vec4 antrieb;
uniform vec4 links;
uniform vec4 rechts;
uniform vec2 lager;
uniform vec2 huefte;
uniform vec2 achse;
uniform vec2 sohle;
uniform float kurbel;

void vertex() {
	int teil=int(UV.x+0.5);
	if(teil>0){
		vec2 pol=vec2(0.0);
		vec2 d=vec2(1.0,0.0);
		if(teil==1){
			pol=achse*vec2(1.0,UV.y);
			d=antrieb.zw;
		} else if(teil==2){
			pol=lager;
			d=antrieb.xy;
		} else {
			vec4 bein=UV.y<0.0 ? links : rechts;
			if(teil==3){
				pol=huefte;
				d=bein.xy;
			} else {
				pol=lager+sohle+antrieb.xy*kurbel*UV.y;
				if(teil==4){ d=bein.zw; }
			}
		}
		mat2 kreis=mat2(d,vec2(-d.y,d.x));
		VERTEX.yz=pol+kreis*VERTEX.yz;
		NORMAL.yz=kreis*NORMAL.yz;
	}
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=0.72;
}
"""
	_stoff.shader=_shader
	_stoff.set_shader_parameter("lager",Vector2(LAGER.y,LAGER.z))
	_stoff.set_shader_parameter("huefte",Vector2(HUEFTE.y,HUEFTE.z))
	_stoff.set_shader_parameter("achse",Vector2(ACHSE.y,ACHSE.z))
	_stoff.set_shader_parameter("sohle",Vector2(SOHLE.y,SOHLE.z))
	_stoff.set_shader_parameter("kurbel",KURBEL)
	if not _raeder.has(typ):
		var farben: Array=FARBEN[typ]
		_rahmen(typ,farben[0])
		_fahrer(typ,farben[1],farben[2],farben[3],farben[4])
		for s: float in [-1,1]:
			_laufrad(s)
			_bein(s,farben[2])
		var daten:=[]
		daten.resize(Mesh.ARRAY_MAX)
		daten[Mesh.ARRAY_VERTEX]=_punkte
		daten[Mesh.ARRAY_NORMAL]=_normalen
		daten[Mesh.ARRAY_COLOR]=_farben
		daten[Mesh.ARRAY_TEX_UV]=_uv
		daten[Mesh.ARRAY_INDEX]=_index
		var netz:=ArrayMesh.new()
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
		_raeder[typ]=netz
		_punkte=PackedVector3Array()
		_normalen=PackedVector3Array()
		_farben=PackedColorArray()
		_uv=PackedVector2Array()
		_index=PackedInt32Array()
	var modell:=MeshInstance3D.new()
	modell.mesh=_raeder[typ]
	modell.material_override=_stoff
	modell.custom_aabb=AABB(Vector3(-0.4,0,-0.92),Vector3(0.8,2.1,1.84))
	add_child(modell)
	belebe(0.0)


# Zwei gleich lange Knochensegmente. Das Knie liegt vor der Verbindung
# Hüfte–Knöchel. Die Sohle folgt der Kurbel, ohne sich mitzudrehen.
func _winkel(fuss: Vector3) -> Vector4:
	var d:=Vector2(HUEFTE.y-fuss.y,HUEFTE.z-fuss.z)/(2.0*LAENGE)
	var v:=Vector2(-d.y,d.x).normalized()*sqrt(maxf(0.0,1.0-d.length_squared()))
	var oben:=d+v
	var unten:=d-v
	return Vector4(oben.x,oben.y,unten.x,unten.y)


func belebe(meter: float) -> void:
	var rad:=-meter/ACHSE.y
	var tritt:=Vector2.from_angle(rad/2.3+_phase)
	var mitte:=LAGER+SOHLE
	var hub:=Vector3(0,tritt.x,tritt.y)*KURBEL
	_stoff.set_shader_parameter("antrieb",Vector4(tritt.x,tritt.y,cos(rad),sin(rad)))
	_stoff.set_shader_parameter("links",_winkel(mitte-hub))
	_stoff.set_shader_parameter("rechts",_winkel(mitte+hub))


# Gekapselte Grundformen werden nur einmal trianguliert.
func _form(art: String,p: Vector3,r: Vector3,f: String,b:=Basis.IDENTITY) -> void:
	if not _formen.has(art):
		var grund: PrimitiveMesh
		match art:
			"Rohr":
				var rohr:=CylinderMesh.new()
				rohr.radial_segments=7
				rohr.height=1.0
				rohr.top_radius=1.0
				rohr.bottom_radius=1.0
				grund=rohr
			"Kiste": grund=BoxMesh.new()
			"Reifen","Felge":
				var ring:=TorusMesh.new()
				ring.rings=32
				ring.ring_segments=7
				ring.inner_radius=0.292 if art=="Reifen" else 0.278
				ring.outer_radius=ACHSE.y if art=="Reifen" else 0.303
				grund=ring
			_:
				var kugel:=SphereMesh.new()
				kugel.radius=1.0
				kugel.height=2.0
				kugel.radial_segments=14 if art=="Kopf" else 9
				kugel.rings=7 if art=="Kopf" else 4
				grund=kugel
		_formen[art]=grund.get_mesh_arrays()
	var daten: Array=_formen[art]
	var basis:=_punkte.size()
	var farbe:=Color(f)
	for ort: Vector3 in daten[Mesh.ARRAY_VERTEX]:
		_punkte.append(p+b*(ort*r))
		_farben.append(farbe)
		_uv.append(_teil)
	for n: Vector3 in daten[Mesh.ARRAY_NORMAL]:
		_normalen.append(b*(n/r).normalized())
	for i: int in daten[Mesh.ARRAY_INDEX]:
		_index.append(basis+i)


func _rohr(a: Vector3,b: Vector3,r: float,f: String) -> void:
	var y:=(b-a).normalized()
	var x:=y.cross(Z if absf(y.z)<0.91 else Y).normalized()
	_form("Rohr",(a+b)*0.5,Vector3(r,a.distance_to(b),r),f,Basis(x,y,x.cross(y)))


func _oval(p: Vector3,r: Vector3,f: String,b:=Basis.IDENTITY) -> void:
	_form("Oval",p,r,f,b)


func _laufrad(s: float) -> void:
	_teil=Vector2(1,s)
	for typ: String in ["Reifen","Felge"]:
		_form(typ,Vector3.ZERO,Vector3.ONE,SCHWARZ if typ=="Reifen" else ALU,Basis(Z,PI/2))
	_rohr(-X*0.074,X*0.074,0.037,ALU)
	for i in 14:
		var richtung:=Y.rotated(X,i*TAU/14)
		_rohr(X*(0.031 if i%2 else -0.031),richtung*0.283,0.0038,"93a5ae")
		if i%7==0:
			_form("Kiste",richtung*0.224,Vector3(0.016,0.072,0.037),"ffaf34",Basis(X,i*TAU/14))


func _bein(s: float,farbe: String) -> void:
	var x:=X*s*0.14
	var h:=Y*LAENGE
	_teil=Vector2(2,s)
	var achse:=X*0.081*s
	_rohr(achse,achse+Y*KURBEL*s,0.016,ALU)
	_rohr(achse+Y*KURBEL*s,x+Y*KURBEL*s,0.012,ALU)
	_teil=Vector2(3,s)
	_oval(x-h*0.47,Vector3(0.081,0.248,0.089),"354059")
	_oval(x-h,Vector3.ONE*0.071,"354059")
	_teil=Vector2(4,s)
	_oval(x+h*0.56,Vector3(0.061,0.205,0.069),"303953")
	_rohr(x+h*0.08,x+h*0.24,0.054,"535b6c")
	_rohr(x+h*0.14,x+h*0.19,0.055,CREME)
	_teil=Vector2(5,s)
	_form("Kiste",x-SOHLE,Vector3(0.12,0.024,0.08),SCHWARZ)
	_oval(x-SOHLE+Y*0.03,Vector3(0.069,0.024,0.135),CREME)
	_oval(x-SOHLE+Y*0.068,Vector3(0.066,0.054,0.126),farbe)
	_oval(x+Y*0.01,Vector3(0.06,0.054,0.062),farbe)

func _rahmen(typ: int,lack: String) -> void:
	var lenk:=Vector3(0,0.82,-0.397)
	var sattel:=Vector3(0,0.838,0.207)
	var sitz:=LAGER.lerp(sattel,0.77)
	var gabel:=Vector3(0,ACHSE.y,-ACHSE.z)
	_rohr(LAGER,sattel,0.026,lack)
	_rohr(LAGER,lenk-Y*0.114,0.031,lack)
	_rohr(lenk-Y*0.16,lenk+Y*0.23+Z*0.05,0.025,lack)
	_rohr(sitz-Y*(0.212 if typ%2 else 0.0),lenk,0.021,lack)
	_rohr(sitz,sattel,0.017,ALU)
	_oval(sattel,Vector3(0.113,0.037,0.145),NUSS)
	_rohr(-X*0.089+LAGER,X*0.089+LAGER,0.041,ALU)
	_rohr(X*0.047+LAGER,X*0.065+LAGER,0.097,SCHWARZ)
	_rohr(X*0.065+LAGER,X*0.069+LAGER,0.08,lack)
	_rohr(Vector3(0.05,0.27,0.54),Vector3(0.05,0.216,0.045),0.008,SCHWARZ)
	_rohr(Vector3(0.05,0.405,0.54),Vector3(0.05,0.40,0.045),0.014,lack)
	var vorbau:=lenk+Vector3(0,0.215,0.046)
	for s: float in [-1,1]:
		var rand:=X*0.056*s
		_rohr(gabel+rand,lenk-Y*0.125+rand*0.52,0.018,lack)
		_rohr(ACHSE+rand,sitz+rand*0.6,0.016,lack)
		_rohr(ACHSE+rand,LAGER+rand,0.018,lack)
		_rohr(vorbau,vorbau+X*0.33*s,0.016,ALU)
		_rohr(vorbau+X*0.21*s,vorbau+X*0.339*s,0.025,NUSS)
		_rohr(vorbau+X*0.191*s,vorbau+X*0.29*s-Z*0.049,0.008,SCHWARZ)
		_rohr(ACHSE+rand,ACHSE+Y*0.386+Z*0.158+rand,0.011,ALU)
	_form("Kiste",ACHSE+Y*0.384,Vector3(0.156,0.021,0.41),ALU)
	_form("Kiste",ACHSE+Y*0.367+Z*0.211,Vector3(0.081,0.046,0.025),"ed382e")
	_oval(lenk-Z*0.076,Vector3.ONE*0.064,SCHWARZ)
	_oval(lenk-Z*0.11,Vector3(0.061,0.06,0.044),"fff1a7")
	_oval(vorbau+Vector3(-0.15,0.026,0),Vector3(0.036,0.03,0.036),"e1b550")
	if typ%3==0:
		# Geflochtener Einkaufskorb mit einem Laib Brot und grünen Lauchstangen.
		var korb:=Vector3(0,0.92,-0.624)
		_form("Kiste",korb,Vector3(0.375,0.231,0.289),"af7039")
		for i in 5:
			_form("Kiste",korb+Y*(i-2)*0.051,Vector3(0.39,0.017,0.303),"e6ae65")
		_oval(korb+Y*0.16+X*0.07,Vector3(0.062,0.185,0.059),"edb969",Basis(Z,-0.35))
		for i in 4:
			_rohr(korb-X*0.052,korb+Vector3(-0.16+0.03*i,0.23+0.034*(i%3),i*0.056-0.09),0.016,"609043" if i%2 else "8cad4c")
	elif typ%3==1:
		for s: float in [-1,1]:
			var tasche:=ACHSE+Y*0.208+X*0.146*s+Z*0.052
			_form("Kiste",tasche,Vector3(0.15,0.301,0.33),"314852")
			_form("Kiste",tasche+Y*0.097,Vector3(0.164,0.125,0.343),lack)
			_form("Kiste",tasche+Vector3(0,-0.067,0.166),Vector3(0.122,0.041,0.011),CREME)


func _fahrer(typ: int,jacke: String,besatz: String,fell: String,haut: String) -> void:
	var breite:=0.22 if typ in [2,5] else 0.17
	var b:=Basis(X,-0.39)
	var brust:=HUEFTE+b*Y*0.225
	var kopf:=Vector3(0,1.56,-0.057)
	var ohr:=typ%4
	_oval(HUEFTE,Vector3(0.19,0.115,0.145),"303953")
	_form("Kopf",brust,Vector3(breite,0.286,0.158),jacke,b)
	_oval(brust-b*Y*0.162,Vector3(breite*0.94,0.044,0.151),besatz,b)
	_oval(kopf+Vector3(0,-0.184,0.069),Vector3(0.14,0.071,0.107),besatz,b)
	_form("Kopf",kopf,Vector3(0.205,0.183,0.185),fell)
	for s: float in [-1,1]:
		var schulter:=Vector3(s*(breite-0.029),1.32,0.048)
		var ellbogen:=Vector3(s*0.263,1.081,-0.091)
		var griff:=Vector3(s*0.272,1.042,-0.351)
		_oval(schulter,Vector3(0.089,0.095,0.088),jacke)
		_rohr(schulter,ellbogen,0.079,jacke)
		_oval(ellbogen,Vector3.ONE*0.078,jacke)
		_rohr(ellbogen,griff,0.065,jacke)
		_rohr(ellbogen.lerp(griff,0.67),ellbogen.lerp(griff,0.81),0.069,besatz)
		_oval(griff,Vector3(0.059,0.058,0.063),fell)
		_oval(griff-Vector3(s*0.045,0.021,0.02),Vector3.ONE*0.027,haut)
		# Hasen, Katzen, Bären und Schlappohren haben verschiedene Silhouetten.
		var hoehe: float=[0.209,0.126,0.113,-0.04][ohr]
		var mass: Vector3=[Vector3(0.058,0.174,0.047),Vector3(0.066,0.106,0.049),Vector3(0.087,0.089,0.051),Vector3(0.054,0.15,0.083)][ohr]
		var p:=kopf+Vector3(s*(0.199 if ohr==3 else 0.122),hoehe,0.02)
		var dreh:=Basis(X,0.28)*Basis(Z,-s*0.26)
		_oval(p,mass,fell,dreh)
		_oval(p-Z*0.024,mass*0.68,"cc8567",dreh)
		var auge:=kopf+Vector3(s*0.078,0.01,-0.166)
		_oval(auge,Vector3(0.044,0.052,0.025),"fffbe3")
		_oval(auge-Z*0.02,Vector3(0.029,0.034,0.015),"332532")
		_oval(auge+Vector3(-0.009,0.012,-0.014)-Z*0.02,Vector3.ONE*0.009,"ffffff")
		_oval(auge+Vector3(0,0.064,0.017),Vector3(0.032,0.012,0.014),"593331",Basis(Z,s*-0.21))
	var schnauze:=kopf+Vector3(0,-0.067,-0.158)
	_oval(schnauze,Vector3(0.114,0.071,0.084),haut)
	_oval(schnauze+Vector3(0,0.031,-0.071),Vector3(0.039,0.025,0.027),"342130")
	for s: float in [-1,1]:
		_rohr(schnauze+Vector3(0,-0.021,-0.081),schnauze+Vector3(0.044*s,-0.012,-0.077),0.005,"743a32")
	_oval(kopf+Y*0.139,Vector3(0.211,0.101,0.211),besatz)
	_oval(kopf+Y*0.116,Vector3(0.213,0.035,0.231),SCHWARZ)
	for i in range(-1,2):
		_oval(kopf+Vector3(i*0.067,0.232-abs(i)*0.009,0),Vector3(0.017,0.009,0.094),SCHWARZ)
	if typ%2==1:
		var sack:=brust+b*Z*0.178
		_oval(sack,Vector3(0.141,0.204,0.094),besatz,b)
		_oval(sack+b*(Z*0.065-Y*0.058),Vector3(0.123,0.091,0.042),NUSS,b)
		_form("Kiste",sack+b*Z*0.098,Vector3(0.176,0.025,0.015),CREME,b)
		for s: float in [-1,1]:
			_rohr(sack+X*0.089*s+b*Y*0.16,brust+b*Y*0.214+X*0.121*s,0.021,NUSS)
