extends Node3D
## Straßenfiguren der 102. Die acht Grundformen teilen ihre Netze.
## UV speichert Gelenk und Körperseite. So braucht eine Figur nur eine Oberfläche.

const SEITEN := [-1.0,1.0]
const TINTE := "302536"
const SAUM := "ffe1a4"
const KNOPF := "ffbf57"
const FELL := ["bd5e32","976445","788293","cb965d","ded4bb","89533a","95604d","655966"]
const BACKEN := ["ffe7c0","f1bb81","f8ecda","fff3d4","fff2d6","ebba79","f6ba8b","ded1bc"]
const JACKEN := ["146371","be472e","ba772a","376b52","803e5c","315481","d87242","60497b","377f85","8c4a34","548248"]
const SCHALS := ["ffad39","99cdc6","fef2c4","dc614e","8bdccf","dda450","57394e","f9c573","ffdd93","edaf7f","faeaca"]
static var _formen := {}
static var _netze := {}
static var _shader: Shader
var _stoff := ShaderMaterial.new()
var _figur: MeshInstance3D
var _punkte := PackedVector3Array()
var _normalen := PackedVector3Array()
var _farben := PackedColorArray()
var _gelenke := PackedVector2Array()
var _index := PackedInt32Array()
var _gelenk := Vector2.ZERO
var _versatz := 0.0
var _schritt := 0.0
var _zuletzt := -1.0
var _hoehe := 1.0
var _haltung := Vector3.ZERO
var _aufmerksamkeit := Vector2.ZERO

# Lokale Modellmaße in Zentimetern. Unterarm, Unterschenkel und Fuß
# drehen um eigene Gelenke. Die Standsohle bleibt parallel zum Pflaster.
const BEWEGUNG := """
shader_type spatial;
render_mode diffuse_burley;
uniform vec4 gang;
uniform vec3 geste;
uniform vec4 mimik;
uniform vec3 jacke;
uniform vec3 schal;

mat2 rad(float a){
	float c=cos(a), s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
	vec3 p=VERTEX*100.0;
	vec3 n=NORMAL;
	float s=UV.y;
	int teil=int(UV.x+.5);
	float t=gang.x;
	float schritt=gang.y;
	float hoch=gang.z;
	float kraft=gang.w;
	float atem=sin(t*2.03);
	float drehen=.105*schritt;
	float tiefe=sqrt(48.0*48.0-schritt*schritt*22.0*22.0);
	if(teil>=6){
		float hub=max(0.0,s*hoch);
		float y=tiefe-11.0*hub;
		float z=s*schritt*22.0;
		float knick=acos(clamp(length(vec2(y,z))/48.0,0.0,1.0));
		mat2 bein=rad(-atan(z,y)-knick);
		mat2 wade=rad(2.0*knick);
		vec2 knie=vec2(30.0,0.0);
		vec2 huefte=vec2(54.0,0.0);
		if(teil==8){
			vec2 fuss=vec2(6.0,0.0);
			p.yz=rad(.16*hub)*(p.yz-fuss)+vec2(54.0-y,z);
			n.yz=rad(.16*hub)*n.yz;
		}else{
			if(teil==7){
				p.yz=wade*(p.yz-knie)+knie;
				n.yz=wade*n.yz;
			}
			p.yz=bein*(p.yz-huefte)+huefte;
			n.yz=bein*n.yz;
		}
	}else{
		if(teil==1 || teil==2){
			if(teil==2){
				float lid=smoothstep(.02,.115,abs(mod(t,3.83)-2.4));
				p.y=119.0+(p.y-119.0)*mix(.06,1.0,lid);
			}else if(s < -1.5){
				p.y+=.82*mimik.x+.28*mimik.y;
			}else if(s < -.5){
				p.y+=(p.y-107.05)*1.22*mimik.x;
				p.z+=.24*mimik.x;
			}
			float nick=.025*atem+.34*geste.y+.074*sin(t*5.0)*geste.z+.117*mimik.y-.13*abs(mimik.w);
			float blick=.14*sin(t*.96)-.17*geste.y+.19*geste.x+mimik.w;
			if(abs(mimik.z)>.001){
				mat2 neigung=rad(mimik.z);
				p.xy=neigung*(p.xy-vec2(0.0,104.0))+vec2(0.0,104.0);
				n.xy=neigung*n.xy;
			}
			p.yz=rad(nick)*(p.yz-vec2(104.0,0.0))+vec2(104.0,0.0);
			p.xz=rad(blick)*p.xz;
			n.yz=rad(nick)*n.yz;
			n.xz=rad(blick)*n.xz;
		}else if(teil==3){
			mat2 r=rad(.21*sin(t*2.59)+.41*schritt);
			p.xz=r*(p.xz+vec2(0.0,12.0))-vec2(0.0,12.0);
			n.xz=r*n.xz;
		}else if(teil==4 || teil==5){
			float gruss=s<0.0 ? geste.x : 0.0;
			float uhr=s>0.0 ? geste.y : 0.0;
			float rede=geste.z*(.5+.5*sin(t*4.3+s*1.35));
			float arm=.10+.44*s*schritt-gruss*1.19-uhr*.87-rede*.49;
			float aussen=s*(.11+gruss*.74-uhr*.12+rede*.30);
			vec3 schulter=vec3(s*19.0,92.0,0.0);
			if(teil==5){
				vec3 ellbogen=schulter-vec3(0.0,19.0,0.0);
				mat2 beuge=rad(-.28-.23*kraft-gruss*1.65-uhr*1.15-rede*.99);
				mat2 seitlich=rad(gruss*.39*sin(t*8.0)+uhr*.88);
				p-=ellbogen;
				p.yz=beuge*p.yz;
				p.xz=seitlich*p.xz;
				n.yz=beuge*n.yz;
				n.xz=seitlich*n.xz;
				p+=ellbogen;
			}
			p-=schulter;
			p.yz=rad(arm)*p.yz;
			n.yz=rad(arm)*n.yz;
			p.xy=rad(aussen)*p.xy;
			n.xy=rad(aussen)*n.xy;
			p+=schulter;
		}
		p.xz=rad(drehen)*p.xz;
		n.xz=rad(drehen)*n.xz;
		p.y+=.42*atem*smoothstep(56.0,95.0,p.y);
	}
	p.y+=tiefe-48.0;
	VERTEX=p*.01;
	NORMAL=n;
	if(COLOR.a<.25) COLOR.rgb*=jacke;
	else if(COLOR.a<.75) COLOR.rgb*=schal;
}
void fragment(){
	ALBEDO=OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	ROUGHNESS=.82;
}
"""

func baue(nr: int) -> void:
	if not _shader:
		_shader=Shader.new()
		_shader.code=BEWEGUNG
		for typ in FELL.size(): _netze[typ]=_modell(typ)
	_stoff.shader=_shader
	_figur=MeshInstance3D.new()
	_figur.material_override=_stoff
	_figur.rotation.y=PI
	_figur.extra_cull_margin=.46
	add_child(_figur)
	zuweisen(nr)

# Identität und Gangart gehören zur Person, nicht zum freien Platz im Pool.
func zuweisen(nr: int) -> void:
	var typ:=posmod(nr,FELL.size())
	var farbe:=posmod(nr*7,JACKEN.size())
	_versatz=fposmod(nr*2.39996,TAU)
	_schritt=_versatz
	_hoehe=.89+.016*posmod(nr*3,13)
	_haltung=Vector3.ZERO
	_aufmerksamkeit=Vector2.ZERO
	_stoff.set_shader_parameter("geste",Vector3.ZERO)
	_stoff.set_shader_parameter("mimik",Vector4.ZERO)
	_stoff.set_shader_parameter("jacke",_ton(JACKEN[farbe]))
	_stoff.set_shader_parameter("schal",_ton(SCHALS[farbe]))
	_figur.mesh=_netze[typ]
	_figur.scale=Vector3(.88+.04*posmod(nr*2,7),_hoehe,.96+.03*(typ%4))
	belebe(0.0,0.0,0)
	_zuletzt=-1.0

func _ton(hex: String) -> Vector3:
	var f:=Color(hex)
	return Vector3(f.r,f.g,f.b)

func belebe(zeit: float, tempo: float, geste: int) -> void:
	var dt:=clampf(zeit-_zuletzt,0,.4)
	_zuletzt=zeit
	var gang:=clampf(tempo/(1.36*_hoehe),0.0,1.0)
	_schritt=fposmod(_schritt+dt*TAU*minf(1.48,tempo/(_hoehe*1.38*maxf(gang,.01))),TAU)
	var ziel:=Vector3.ZERO
	if geste>=1 and geste<=3: ziel[geste-1]=1.0
	var blick:=Vector2.ZERO
	if geste==4 or geste==5: blick[geste-4]=1.0
	var ausdruck:=_haltung.z>0 or _aufmerksamkeit!=Vector2.ZERO
	if _haltung!=ziel:
		_haltung=_haltung.move_toward(ziel,dt*4.5)
		_stoff.set_shader_parameter("geste",_haltung)
	if ausdruck or geste>=3:
		_aufmerksamkeit=_aufmerksamkeit.move_toward(blick,dt*3.4)
		# Sprechpausen, einzelnes Nicken und prüfender Blick werden nur
		# für Beteiligte berechnet. Die letzte Überblendung löscht die Mimik.
		var t:=zeit+_versatz
		var mund:=_haltung.z*maxf(0.0,.36+.46*sin(t*18.6)+.18*sin(t*29.0))
		var nicken:=_aufmerksamkeit.x*smoothstep(.32,1.0,sin(t*3.65))
		var schraeg:=_aufmerksamkeit.x*(.082+.025*sin(t*1.35))
		var suche:=_aufmerksamkeit.y*(.38*sin(t*1.52)-.12)
		_stoff.set_shader_parameter("mimik",Vector4(mund,nicken,schraeg,suche))
	_stoff.set_shader_parameter("gang",Vector4(zeit+_versatz,sin(_schritt)*gang,cos(_schritt)*gang,gang))

# Zwei Farbkanäle für Stoff und Besatz. Die anderen Teile tragen ihre
# eigentliche Farbe. Alle Varianten verwenden dieselben Kugelvorlagen.
func _oval(f: String,x: float,y: float,z: float,a: float,b: float,c: float,neigung:=0.0) -> void:
	var n:=12 if maxf(a,b)>13 else (8 if maxf(a,b)>3 else 6)
	if not _formen.has(n):
		var form:=SphereMesh.new()
		form.radius=1.0
		form.height=2.0
		form.radial_segments=n
		form.rings=(n>>1)-1
		_formen[n]=form.get_mesh_arrays()
	var daten: Array=_formen[n]
	var mitte:=Vector3(x,y,z)
	var achsen:=Basis(Vector3.BACK,neigung)
	var r:=Vector3(a,b,c)
	var start:=_punkte.size()
	var farbe:=Color.WHITE
	if f=="Stoff": farbe.a=0.0
	elif f=="Besatz": farbe.a=.5
	else: farbe=Color(f)
	for p: Vector3 in daten[Mesh.ARRAY_VERTEX]:
		_punkte.append((mitte+achsen*(p*r))*.01)
		_normalen.append(achsen*(p/r).normalized())
		_farben.append(farbe.darkened(.13*maxf(0.0,-p.y)))
		_gelenke.append(_gelenk)
	for i: int in daten[Mesh.ARRAY_INDEX]:
		_index.append(start+i)

func _modell(typ: int) -> ArrayMesh:
	_kleidung(typ)
	_gesicht(typ)
	for s: float in SEITEN: _glieder(typ,s)
	var daten:=[]
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX]=_punkte
	daten[Mesh.ARRAY_NORMAL]=_normalen
	daten[Mesh.ARRAY_COLOR]=_farben
	daten[Mesh.ARRAY_TEX_UV]=_gelenke
	daten[Mesh.ARRAY_INDEX]=_index
	var netz:=ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
	_punkte=PackedVector3Array()
	_normalen=PackedVector3Array()
	_farben=PackedColorArray()
	_gelenke=PackedVector2Array()
	_index=PackedInt32Array()
	return netz

func _kleidung(typ: int) -> void:
	var fell: String=FELL[typ]
	_gelenk=Vector2.ZERO
	_oval("334459",0,55,0,18,10,14)
	_oval("Stoff",0,76,0,21,24,16)
	_oval("Stoff",0,62,0,21.5,12,16)
	_oval("Besatz",0,54,0,20,3.8,14)
	_oval(fell,0,102,0,11,14,11)
	_oval("Besatz",0,97,0,18,5,16)
	_oval("Besatz",-10,89,13,4,12,2,-.26)
	for j in 3:
		_oval(KNOPF,0,85-j*10,15.9 if j!=0 else 15,1.5,1.5,.9)
	match typ:
		0,3,7:
			# Rucksack mit Riemen, Deckel und aufgenähter Tasche.
			var leder: String=["76382b","647e62","884a30"][0 if typ==0 else (1 if typ==3 else 2)]
			_oval(leder,0,75,-18,16,19,10)
			_oval("Besatz",0,83,-24,14,9,5)
			_oval("b76b3c",0,67,-25,11,6,4)
			for s: float in SEITEN:
				_oval(leder,14*s,83,10,2.4,14,2.2,s*.10)
				_oval(leder,14*s,94,0,2.5,3.9,12)
				_oval(KNOPF,8*s,78,-28,1.2,1.7,.8)
		1,5:
			# Quer getragene Ledertasche mit Messingschließe.
			for s: float in SEITEN:
				_oval("714132",0,78,15*s,2.1,26,2,.66)
			_oval("a95831",13,58,12,12,11,6,.22)
			_oval("d47c3e",13,61,15,12,6,4,.22)
			_oval(KNOPF,13,58,19,1.6,2,1)
		2,6:
			_oval("Stoff",0,88,-12,18,12,9)
			_oval("Besatz",0,92,-14,18,5,9)
			for s: float in SEITEN:
				_oval(SAUM,s*6,88,14,1,7,1,.05*s)
		4:
			_oval("f8dca8",0,86,-7,22,4,11)
			_oval("f8dca8",0,68,-7,22,4,11)
			_oval(SAUM,10,85,13,5,3,1)
			_oval(TINTE,10,85,14,3,.6,.4)
	_gelenk=Vector2(3,0)
	if typ in [0,2,5,6]:
		var dick:=8.0 if typ==0 else 4.0
		_oval(fell,0,49,-18,dick,dick+3,10)
		_oval(fell,5,46,-28,dick,6,8,-.25)
		_oval(BACKEN[typ],10,49,-34,dick*.82,7,5,-.4)
	else:
		_oval(fell,0,51,-15,6,7,7)

func _gesicht(typ: int) -> void:
	# Fuchs, Bär, Katze, Hase, Dachs, Otter, Hund und Maus.
	var fell: String=FELL[typ]
	var hell: String=BACKEN[typ]
	var laenge:=6.0 if typ in [0,6] else 3.0
	_gelenk=Vector2(1,0)
	_oval(fell,0,117,0,22,19,18)
	_oval(hell,0,109,14,13,8,6+laenge)
	_oval("d16f69" if typ in [2,3,7] else TINTE,0,113,19+laenge,4,2.9,3)
	_oval("ffe3bc",-1,114,21.7+laenge,1,.6,.3)
	for s: float in SEITEN:
		_oval(fell,14*s,111,3,9,7,11)
		# Negative Seitenwerte am Kopf markieren Mund und Brauen.
		_gelenk=Vector2(1,-1)
		_oval("59323b",s*2.7,106.4,19.5+laenge,3,.58,.64,.19*s)
		_gelenk=Vector2(1,0)
		_oval(hell,s*6,110,16.3,6.8,4.7,laenge+3.1)
		match typ:
			0,2:
				_oval(TINTE,14*s,132,0,6.4,14,6,-s*.34)
				_oval("e58c78",14*s,132,3,4.4,10,4,-s*.34)
				for i in 2:
					_oval(SAUM,15*s,110-i*2.4,18,8,.35,.45,s*(.12-i*.18))
			3:
				_oval(fell,s*10,143,-2,6,18,5,-s*.19)
				_oval("f0a08d",s*10,143,1,4,14,3,-s*.19)
			4:
				_oval("3d3945",9*s,121,13,7,14,5,-s*.41)
				_oval("3d3945",16*s,131,0,6,7,4)
			6:
				_oval("5b342b",21*s,116,1,6.2,15,7,s*.18)
			_:
				var r:=10.0 if typ==7 else (5.0 if typ==5 else 7.0)
				_oval(fell,17*s,131,0,r,r+1,5)
				_oval("dc927e",17*s,131,3,r*.72,r*.74,3)
		_gelenk=Vector2(1,-2)
		_oval(TINTE,s*8,126,16,4.4,1.1,1,-s*.15)
		_gelenk=Vector2(2,s)
		_oval(TINTE,8*s,119,16.8,5.1,5.8,2.9)
		_oval("fff4df",8*s,119,17.4,4.7,5.35,2.7)
		_oval("774633",7.6*s,119,19.4,3.5,4.2,1.4)
		_oval("211f2a",7.6*s,119,20.2,2.4,3.2,1.1)
		_oval("ffffff",7.6*s-1.1,120.4,21.1,.93,1,.5)
		_gelenk=Vector2(1,0)
	if typ in [1,5,6]:
		_oval("Stoff",0,133,-1,20,9,17)
		_oval("Besatz",0,131,9,21,2.1,12)
		_oval("Stoff",0,130,16,17,1.4,9)
		_oval(KNOPF,0,141,0,2,1.4,2)
	elif typ==4:
		_oval("f1ac35",0,135,0,21,9,19)
		_oval("f4c656",0,131,4,23,2,20)
		_oval("ffd475",0,139,3,3,6,16)
	elif typ==2:
		for s: float in SEITEN:
			_oval(TINTE,s*20,120,-1,5,9,9)
			_oval("Besatz",s*23,120,-1,4,8,7)
			_oval(TINTE,s*16,129,-6,2,11,3,s*.63)
		_oval(TINTE,0,135,-6,14,2.3,3)

func _glieder(typ: int,s: float) -> void:
	var fell: String=FELL[typ]
	_gelenk=Vector2(4,s)
	_oval("Stoff",19*s,84,0,7.1,14,7.7)
	_gelenk=Vector2(5,s)
	_oval("Stoff",19*s,65,0,6.2,12,6.5)
	_oval("Besatz",19*s,57,0,6,3,6)
	_oval(fell,19*s,52,0,5.8,6.6,5.7)
	_oval(fell,16*s,52,4,3.1,4.4,3.3,s*.53)
	if s>0:
		_oval(TINTE,19,59,0,6.2,2.1,6.3)
		_oval(KNOPF,19,59,5.8,3.1,3.1,1.1)
		_oval(SAUM,19,59,6.3,2.5,2.5,1.2)
	var hose: String=["364058","58434b","34485b","314544"][typ%4]
	_gelenk=Vector2(6,s)
	_oval(hose,s*9,44,0,8.5,19,9)
	_gelenk=Vector2(7,s)
	_oval(hose,s*9,21,0,7.6,15,8.1)
	_oval("546177",s*9,11,0,7.7,3,8.2)
	_gelenk=Vector2(8,s)
	_oval(TINTE,s*9,2,3,8.6,2,13)
	_oval("ca9765",s*9,3.3,3,8.5,2,13.2)
	_oval("643b33" if typ%2 else "Stoff",s*9,6.1,3,8.3,4.8,12.7)
	for j in 2:
		_oval(SAUM,s*9,10-j*.7,6+j*2.4,4.2,.65,.78)
