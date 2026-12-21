extends Node3D
## Reiheneckhaus 102. Eingang auf +Z, Terrasse auf −Z. Alle Geschosse
## benutzen dasselbe Koordinatensystem und dieselbe Physikwelt.
const LAGE := preload("res://scripts/hausschnitt.gd").LAGE
const HOEHE := 2.88
const FUND := "haus102_kammer"
const SCHRANK_ZU := 1.43
const SCHRANK_AUF := 0.01
const ANTRITT := 3.58
const AUFTRITT := 0.26
const STUFEN := 16
const AUSTRITT := ANTRITT-AUFTRITT*STUFEN
var haus
var farben:Dictionary={}
var holz:=Shader.new()
var mineral:=ShaderMaterial.new()
var nah:=Node3D.new()
var fluegel:Array[Node3D]=[]
var sperren:Array[CollisionShape3D]=[]
var geheim:=false
var tiere:Array=[]
var aktiv:=false
var hauslicht:=SpotLight3D.new()

func bau(h) -> void:
	name="Reiheneckhaus102"
	transform=LAGE
	Wetter.regenschutz(self,Vector3(0,1.43,0),Vector3(5.36,9.05,11.44))
	haus=h
	nah.name="Einrichtung"
	add_child(nah)
	var vorher:Node3D=h.raum
	h.raum=self
	mineral.shader=preload("res://shader/reihenhausputz.gdshader")
	mineral.set_shader_parameter("anstrich",Color("f2e4c9"))
	mineral.set_shader_parameter("koernigkeit",1.3)
	mineral.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
	holz.code="""shader_type spatial;
	varying vec3 p;
	void vertex(){p=VERTEX;}
	void fragment(){
		vec2 uv=p.xz*vec2(5.5,0.57);
		uv.y+=fract(sin(floor(uv.x)*61.5)*133.7);
		float t=fract(sin(dot(floor(uv),vec2(113.4,73.4)))*938.44);
		float r=uv.x*33.+sin(p.z*3.+t)*0.82+sin(p.z*7.2)*0.23;
		vec2 f=min(fract(uv),1.-fract(uv));
		float seam=smoothstep(0.,0.008,f.x)*smoothstep(0.,0.002,f.y);
		float grain=0.07*sin(r)+0.04*sin(5.*r+sin(r));
		ALBEDO=vec3(0.39,0.202,0.096)*(0.71+0.38*t+grain)*(0.69+0.31*seam);
		ROUGHNESS=0.51+0.09*t;
	}"""
	# Beide Fassaden bleiben sichtbar, auch wenn die Einrichtung in der Ferne ruht.
	for seite in [1,-1]:
		_fassade(seite)
		h.raum=self
	_serien(self)
	# Abschluss über dem Bad und dem Schlafzimmer, unter dem Bestandsdach.
	box(0,5.63,0,5.35,0.22,11.38,"eee6d9",true)
	h.raum=nah
	for ebene in [-1,0,1]:
		var stock:=Node3D.new()
		stock.name=["Keller","Erdgeschoss","Obergeschoss"][ebene+1]
		stock.position.y=ebene*HOEHE
		nah.add_child(stock)
		h.raum=stock
		_geschoss(ebene)
		if ebene<1:_treppe()
		if ebene==0:
			wohnen()
			haus._zuhause(tiere)
		elif ebene==1:
			oben()
		else:
			_keller()
		_serien(stock)
	var katze:=get_parent().get_node_or_null("FriedaWeberWohnhof/Hauskatze102")
	if katze!=null:tiere.append(katze)
	h.raum=vorher
	nah.hide()
	nah.process_mode=Node.PROCESS_MODE_DISABLED

# Gleiche Beschläge, Geländerstäbe, Stufen und Pflanzen pro Geschoss als
# Instanzen zeichnen. Türen, bewegliche Teile und alle Kollisionen bleiben einzeln.
func _serien(ebene:Node3D) -> void:
	var gruppen:Dictionary={}
	for teil in ebene.get_children():
		if not teil is MeshInstance3D or teil.get_child_count()!=0:continue
		var m:=teil as MeshInstance3D
		if m.material_override!=null or not (m.mesh is BoxMesh or m.mesh is SphereMesh):continue
		var stoff:Material=(m.mesh as PrimitiveMesh).material
		if stoff==null:continue
		var schluessel:=str(stoff.get_instance_id())+m.mesh.get_class()
		if not gruppen.has(schluessel):gruppen[schluessel]=[]
		gruppen[schluessel].append(m)
	for teile:Array in gruppen.values():
		if teile.size()<3:continue
		var kugel:bool=teile[0].mesh is SphereMesh
		var material:Material=teile[0].mesh.material
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=teile[0].mesh if kugel else BoxMesh.new()
		mm.instance_count=teile.size()
		for i in teile.size():
			var m:MeshInstance3D=teile[i]
			var ort:=m.transform
			if not kugel:ort=ort.scaled_local((m.mesh as BoxMesh).size)
			mm.set_instance_transform(i,ort)
			m.free()
		var gruppe:=MultiMeshInstance3D.new()
		gruppe.multimesh=mm
		gruppe.material_override=material
		ebene.add_child(gruppe)

func _geschoss(ebene:int) -> void:
	if ebene<0:
		box(0,-0.10,0,5.38,0.2,11.46,"69615b",true)
		for s in [-1,1]:box(0,1.34,5.61*s,4.92,2.7,0.24,"b3b5ad",true)
	else:
		# Durchgehende Decke mit einer echten Aussparung für den Treppenlauf.
		for teil in [Vector4(-2.69,1.18,-5.73,5.73),Vector4(1.18,2.69,-5.73,AUSTRITT),Vector4(1.18,2.69,ANTRITT,5.73)]:
			var boden:=box((teil.x+teil.y)/2,-0.105,(teil.z+teil.w)/2,teil.y-teil.x,0.21,teil.w-teil.z,"ede5d7",true)
			var mat:=ShaderMaterial.new()
			mat.shader=holz
			boden.material_override=mat
			box(boden.position.x,-0.216,boden.position.z,teil.y-teil.x,0.015,teil.w-teil.z,"f5efdf")
	for s in [-1,1]:
		box(s*2.57,1.34,0,0.24,2.68,11.45,"b3b5ad" if ebene<0 else ("687e79" if s<0 else "ede4cf"),true)
		box(s*2.436,0.054,0,0.03,0.108,11,"68513f")
		var licht:=OmniLight3D.new()
		licht.position=Vector3(-0.54,2.31,s*2.87)
		if ebene<0:
			licht.position=Vector3(0.15,2.29,-4.18 if s<0 else 0.62)
			box(0.15,2.59,licht.position.z,1.58,0.11,0.35,"6e7879")
			box(0.15,2.524,licht.position.z,1.48,0.038,0.29,"fff6df")
		licht.light_color=Color("ffdfb8" if ebene>=0 else "e5efff")
		licht.light_energy=2.1 if ebene<0 else 1.42
		licht.omni_range=4.75
		licht.distance_fade_enabled=true
		licht.distance_fade_begin=12
		licht.distance_fade_length=6
		haus.raum.add_child(licht)
		if ebene>=0:rund(Vector3(-0.54,2.61,s*2.87),Vector3(0.19,0.04,0.19),"fff7dd")
	# Die offene Brüstung sichert den gesamten Deckenausschnitt.
	if ebene>=0:
		box(1.14,0.46,1.50,0.09,0.92,4.16,"f1eadb",true)
		box(1.14,0.94,1.50,0.14,0.06,4.20,"916646")
	if ebene>0:
		box(1.81,0.46,ANTRITT,1.32,0.92,0.10,"f1eadb",true)
		box(1.81,0.94,ANTRITT,1.38,0.06,0.14,"916646")

func _treppe() -> void:
	var laenge:=STUFEN*AUFTRITT
	var h:=HOEHE/STUFEN
	var mitte:=(ANTRITT+AUSTRITT)*0.5
	var winkel:=atan2(HOEHE,laenge)
	var lauf:=Vector2(laenge,HOEHE).length()
	# Eine geneigte Laufplatte sorgt auch beim Abwärtsgehen für Bodenkontakt.
	# Stirnbretter und Trittflächen bleiben einzelne geometrische Stufen.
	var platte:=box(1.81,HOEHE*0.5-0.09,mitte,1.28,0.15,lauf,"c6b7a0",true)
	platte.rotation.x=winkel
	for i in STUFEN:
		var z:=ANTRITT-(i+0.5)*AUFTRITT
		var y:float=(i+1)*h
		box(1.81,y-h*0.5,z,1.28,h,AUFTRITT,"9a6446")
		box(1.81,y-0.019,z+0.013,1.28,0.038,AUFTRITT+0.026,"c48a57")
		if i%4==0:
			box(2.36,y+0.75,z,0.18,0.045,0.05,"66635c")
	box(2.31,HOEHE/2+0.92,mitte,0.06,0.07,lauf,"785038").rotation.x=winkel
	box(1.21,HOEHE/2,mitte,0.08,0.31,lauf,"795138").rotation.x=winkel
	# Seitlich kann man weder unter die Stufen geraten noch durch das Geländer.
	box(1.14,1.79,mitte,0.09,1.75,laenge,"f1eadb",true)

func _keller() -> void:
	haus._fitness()
	haus._kammer()
	box(-0.84,1.33,-2.14,3.22,2.66,0.16,"b5b2a5",true)
	box(2.27,1.33,-2.14,0.36,2.66,0.16,"b5b2a5",true)
	box(1.43,2.45,-2.14,1.32,0.42,0.16,"b5b2a5",true)
	# Das Regal endet neben der Schiebetasche. Die Front läuft vor dem Putz.
	box(-1.53,1.16,-2.015,1.61,2.27,0.08,"384344")
	for j in [-1,1]:box(-1.53+j*0.78,1.15,-1.89,0.064,2.30,0.34,"805c42",true)
	for i in 6:
		var y:=0.08+i*0.437
		box(-1.53,y,-1.89,1.54,0.048,0.34,"b3845c")
		if i>=5:continue
		for j in 3:
			if (i+j*2)%4==0:continue
			var x:=-2.01+0.48*j
			var hoch:=0.23+0.04*((i+j)%3)
			box(x,y+0.024+hoch/2,-1.87,0.425,hoch,0.256,["646f63","977154","9eaaac"][(i+j)%3])
			box(x,y+0.024+hoch,-1.87,0.442,0.032,0.271,"c1af92")
			box(x,y+0.15,-1.737,0.14,0.054,0.016,"e9dfcf")
	box(0.72,2.31,-1.96,2.91,0.112,0.17,"414647")
	box(0.72,0.009,-1.96,2.91,0.018,0.067,"908779")
	var schrank:=_blatt(SCHRANK_ZU,-1.97,1.32,2.24,"63442e")
	var alt:Node3D=haus.raum
	haus.raum=schrank
	for j in [-1,1]:
		var x:float=j*0.326
		box(x,0,0.059,0.64,2.18,0.048,"92623f")
		for r in [-1,1]:
			box(x,r*0.49,0.086,0.51,0.86,0.025,"785037")
			box(x,r*0.49,0.10,0.457,0.81,0.022,"a8744c")
		box(j*0.078,0,0.15,0.025,0.31,0.032,"d1b073")
		for r in [-1,1]:box(j*0.078,0.135*r,0.12,0.046,0.036,0.064,"997142")
	haus.raum=alt
	geheim=Konto.hole_flag(FUND,false)==true
	if geheim:
		schrank.position.x=SCHRANK_AUF
		sperren[2].disabled=true

func entdecke_kammer() -> void:
	if geheim:return
	geheim=true
	Konto.setze_flag(FUND,true)

func _blatt(x:float,z:float,b:float,h:float,ton:String) -> Node3D:
	var blatt:=box(x,h*0.5,z,b,h,0.078,ton,true)
	fluegel.append(blatt)
	sperren.append(blatt.get_child(0).get_child(0))
	return blatt

func _fassade(s:int) -> void:
	var vorn:=s>0
	var z:=s*5.61
	var x:=s*1.13
	var ton:="e5cda9"
	# Leibungen, Brüstung und Sturz um die zwei verglasten Achsen.
	for j in [0,1]:
		var unten:float=j*HOEHE
		var a:float=0.88 if j==0 else 0.97
		var b:float=0.0 if j==0 else 0.97
		var kopf:=2.24
		var hoch:=2.88 if j==0 else 3.18
		for feld in [[-2.69,-1.95],[ -0.08,0.46],[1.80,2.69]]:
			box(s*(feld[0]+feld[1])*0.5,unten+hoch*0.5,z,feld[1]-feld[0],hoch,0.24,ton,true)
		box(0,unten+(hoch+kopf)/2,z,5.38,hoch-kopf,0.24,ton,true)
		box(-s*1.015,unten+a*0.5,z,1.87,a,0.24,ton,true)
		_fenster(-s*1.015,z,1.87,unten+a,kopf-a,s)
		if j==1:
			box(x,unten+b*0.5,z,1.34,b,0.24,ton,true)
			_fenster(x,z,1.34,unten+b,kopf-b,s)
	for pos in [[-2.69,0.46],[1.80,2.69]]:
		box(s*(pos[0]+pos[1])*0.5,-0.02,z+s*0.055,pos[1]-pos[0],0.56,0.26,"998d7c",true)
	for r in [-1,1]:
		box(x+r*0.638,1.12,z,0.064,2.24,0.32,"544438",true)
	box(x,2.205,z,1.28,0.07,0.32,"544438",true)
	box(0,2.77,z+s*0.208,5.37,0.21,0.174,"efe3cd")
	# Französisches Geländer und Blumenkasten vor dem großen Fenster.
	var mitte:=-s*1.015
	box(mitte,3.83,s*5.89,2.04,0.075,0.48,"9d9990")
	for j in 14:box(mitte+(j-6.5)*0.141,4.07,s*6.10,0.023,0.46,0.023,"434c4c")
	box(mitte,4.31,s*6.10,2.03,0.041,0.042,"424847")
	box(mitte,3.98,s*5.94,1.68,0.24,0.21,"aa664b")
	for j in 12:
		var pflanze:=Vector3(mitte+(j-5.5)*0.134,4.11+0.03*sin(j*3.1),s*5.97)
		rund(pflanze,Vector3(0.14,0.105,0.12),"4a6531" if j%2 else "628143")
		rund(pflanze+Vector3(0.04,0.062,s*0.08),Vector3(0.055,0.052,0.06),"c54536" if j%3 else "ebe1a4")
	var blatt:=_blatt(x,z,1.20,2.17,"41605b" if vorn else "745941")
	var angel:=Node3D.new()
	add_child(angel)
	angel.position=Vector3(x+0.60*s,0,z)
	blatt.reparent(angel)
	fluegel[-1]=angel
	var alt:Node3D=haus.raum
	haus.raum=blatt
	if not vorn:
		var glas:=StandardMaterial3D.new()
		glas.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		glas.albedo_color=Color(0.55,0.74,0.75,0.18)
		glas.roughness=0.13
		blatt.material_override=glas
		blatt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in [-1,1]:
			box(0.55*k,0,0,0.10,2.18,0.10,"54473e")
			box(0,1.03*k,0,1.17,0.12,0.10,"54473e")

	for r in [-1,1]:
		if vorn:
			for j in 8:box(0,-0.94+j*0.265,0.04*r,1.16,0.25,0.02,"38584f")
			box(0.13,0.32,r*0.053,0.36,0.85,0.025,"c0ad7f")
			box(0.13,0.32,r*0.07,0.29,0.78,0.02,"5b757b")
		box(-0.46*s,0,0.09*r,0.04,0.36,0.08,"d2b579")
	haus.raum=alt
	if vorn:
		box(x,2.41,6.12,1.85,0.10,1.11,"57473e")
		# Das Vordach schirmt die Straßenlaterne ab. Die Leuchte sitzt
		# über der Stufe, damit auch die Klinke und die Hausnummer Licht bekommen.
		box(x,2.337,6.31,0.36,0.048,0.19,"423e35")
		box(x,2.303,6.31,0.30,0.025,0.15,"ffeed0")
		hauslicht.position=Vector3(x,2.26,6.31)
		hauslicht.rotation_degrees.x=-78
		hauslicht.spot_range=3.62
		hauslicht.spot_angle=53.0
		hauslicht.spot_attenuation=0.81
		hauslicht.light_color=Color("ffcd91")
		hauslicht.distance_fade_enabled=true
		hauslicht.distance_fade_begin=16.0
		hauslicht.distance_fade_length=6.0
		hauslicht.hide()
		nah.add_child(hauslicht)
		for r in [-1,1]:box(x+r*0.72,2.29,5.97,0.044,0.08,0.54,"3c4b50").rotation.x=0.33
		box(1.99,1.12,5.83,0.32,0.30,0.15,"394847")
		box(1.99,1.17,5.915,0.25,0.03,0.02,"181f21")
	# Schwellen liegen bündig. Der Bürgersteig ist höher als der Gartenweg.
	var diff:=0.14 if vorn else -0.16
	var tief:=1.52 if vorn else 1.58
	var winkel:=-s*atan2(diff,tief)
	var rampe:=box(x,diff/2-0.052,s*(5.72+tief/2),1.48,0.10,Vector2(diff,tief).length(),"c2b49e" if vorn else "b18a69",true)
	rampe.rotation.x=winkel
	for j in 6:
		var t:float=(j+0.5)/6
		box(x,diff*t+0.004,s*(5.72+tief*t),1.46,0.011,tief/6-0.009,"968376" if j%2 else "ab9481").rotation.x=winkel

func _fenster(x:float,z:float,b:float,y:float,h:float,s:int) -> void:
	var glas:=box(x,y+h/2,z,b,h,0.03,"a6c8d8",true)
	var lack:=StandardMaterial3D.new()
	lack.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	lack.albedo_color=Color(0.58,0.78,0.82,0.19)
	lack.roughness=0.12
	glas.material_override=lack
	glas.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in [-1,1]:
		box(x,y+h*(k+1)/2,z,b+0.05,0.09,0.14,"f2eadc")
		box(x+k*b/2,y+h/2,z,0.08,h,0.14,"e9dfce")
		box(x+k*(b/2-0.12),y+h/2,z-0.11*s,0.17,h,0.057,"e5d4bd")
	box(x+0.12,y+h/2,z,0.064,h,0.14,"e8e0d1")
	box(x,y-0.052,z+0.046*s,b+0.17,0.07,0.41,"dfd6bf")

func box(x:float,y:float,z:float,a:float,b:float,c:float,ton:String,fest:=false) -> MeshInstance3D:
	haus._box(Vector3(x,y,z),Vector3(a,b,c),ton,fest)
	var objekt:MeshInstance3D=haus.raum.get_child(-1)
	if ton=="e5cda9":objekt.material_override=mineral
	return objekt

func rund(p:Vector3,r:Vector3,c:String) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	var kugel:=SphereMesh.new()
	kugel.radius=1
	kugel.height=2
	kugel.radial_segments=24
	kugel.rings=12
	if not farben.has(c):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(c)
		farben[c]=mat
	kugel.material=farben[c]
	m.mesh=kugel
	m.scale=r
	m.position=p
	haus.raum.add_child(m)
	return m

func palme(p:Vector3) -> void:
	rund(p+Vector3.UP*0.22,Vector3(0.21,0.27,0.21),"ad573c")
	for i in 15:
		var a:=i*2.4
		var r:=rund(p+Vector3(sin(a)*0.13,0.56+i*0.034,cos(a)*0.13),Vector3(0.075,0.37,0.045),"52713b" if i%3 else "779654")
		r.rotation=Vector3(0.8-0.03*i,a,0)

func wohnen() -> void:
	box(1.15,0.009,4.81,1.22,0.018,0.68,"685546")
	box(0.26,1.325,4.98,0.13,2.65,1.04,"f3eee1",true)
	box(0.26,2.4,3.54,0.13,0.5,1.84,"f3eee1")
	# Küche und Essplatz
	for i in 5:
		var z:=2.65+i*0.56
		box(-2.11,0.45,z,0.63,0.9,0.55,"718885",true)
		box(-1.78,0.76,z,0.04,0.035,0.28,"d7ad71")
		box(-2.23,1.93,z,0.43,0.69,0.55,"f0ebdd")
		box(-1.99,1.64,z,0.03,0.04,0.24,"93846e")
	box(-2.11,0.93,3.76,0.69,0.064,2.89,"b48254")
	box(-2.08,0.97,3.17,0.52,0.021,0.66,"1e2425")
	box(-2.08,0.97,4.48,0.46,0.021,0.64,"888e8c")
	box(-2.32,1.13,4.49,0.042,0.34,0.042,"cccfd0")
	box(-2.22,1.28,4.49,0.21,0.04,0.04,"cccfd0")
	box(-1.54,0.75,0.73,1.25,0.081,0.82,"bf8c54",true)
	for j in [-1,1]:
		for i in [-1,1]:box(-1.54+i*0.53,0.37,0.73+0.32*j,0.064,0.74,0.064,"543f2b")
		box(-1.54,0.42,0.73+j*0.68,0.51,0.07,0.5,"81583a",true)
		box(-1.54,0.49,0.73+j*0.9,0.51,0.98,0.055,"916844")
		for i in [-1,1]:box(-1.54+i*0.2,0.21,0.73+j*0.5,0.04,0.42,0.04,"523723")
	rund(Vector3(-1.5,0.81,0.73),Vector3(0.23,0.061,0.21),"e2dbbc")
	for j in 6:rund(Vector3(-1.5+cos(j)*0.118,0.89,0.73+sin(j)*0.118),Vector3.ONE*0.075,"c35225" if j%2 else "a4ac4d")
	# Wohnzimmer
	box(0,0.012,-2.96,2.72,0.023,3.16,"9e513c")
	for i in 4:
		for j in [-1,1]:
			box((1.31-i*0.044)*j,0.026,-2.96,0.018,0.004,3.08,"daaf77")
			box(0,0.026,-2.96+(1.54-i*0.044)*j,2.61,0.004,0.018,"daaf77")
	box(-1.86,0.235,-2.71,1.02,0.39,2.82,"294947",true)
	box(-2.27,0.65,-2.71,0.22,0.81,2.84,"2e5354",true)
	for i in 3:
		var z:=-3.58+i*0.87
		rund(Vector3(-1.82,0.445,z),Vector3(0.53,0.141,0.56),"507678")
		rund(Vector3(-2.11,0.79,z),Vector3(0.19,0.43,0.53),"476d6f").rotation.z=0.18
		rund(Vector3(-1.87,0.73,z+0.15),Vector3(0.146,0.269,0.31),"d8a044" if i%2 else "e1d6b7").rotation.z=0.2
	for s in [-1,1]:
		box(-1.88,0.51,-2.71+s*1.41,1.05,0.49,0.17,"3a5e60")
		box(2.12,0.27,-2.96+s*0.45,0.52,0.54,0.89,"94613e",true)
	box(2.378,1.34,-2.76,0.086,1,1.77,"22282b")
	box(2.32,1.34,-2.76,0.04,0.91,1.69,"303a40")
	palme(Vector3(-2.07,0,-4.87))
	# Leselampe
	box(-2.1,0.84,-0.95,0.035,1.68,0.035,"413626")
	rund(Vector3(-2.1,1.65,-0.95),Vector3(0.284,0.22,0.284),"ffcb82")
	var licht:=OmniLight3D.new()
	licht.position=Vector3(-1.89,1.43,-0.99)
	licht.light_color=Color("ffb456")
	licht.omni_range=2.4
	licht.light_energy=1.62
	haus.raum.add_child(licht)

func oben() -> void:
	for z in [-1.87,3.66]:
		box(-1.41,1.33,z,2.08,2.66,0.13,"e6d6c3",true)
		if z<0:box(1.69,1.33,z,1.52,2.66,0.13,"e6d6c3",true)
		box(0.28,2.4,z,1.32,0.5,0.13,"e6d6c3")
	box(-1.4,0.23,-3.55,1.87,0.46,2.13,"775038",true)
	box(-1.4,0.51,-3.55,1.86,0.17,2.11,"f9ecd9")
	box(-1.4,0.65,-3.45,1.92,0.2,1.69,"557687")
	for i in [-1,1]:rund(Vector3(-1.4+i*0.441,0.69,-2.74),Vector3(0.43,0.102,0.245),"fff3e1")
	box(2.12,1.14,-3.09,0.58,2.28,2.4,"85644f",true)
	box(-1.33,0.28,4.74,1.85,0.56,0.86,"faf3de",true)
	rund(Vector3(-1.33,0.55,4.74),Vector3(0.81,0.06,0.33),"b5c9ca")
	box(2.11,0.45,4.48,0.61,0.9,1.28,"886549",true)
	rund(Vector3(2.11,0.92,4.48),Vector3(0.33,0.11,0.42),"f9f4e4")
	box(2.39,1.59,4.48,0.06,0.99,1.17,"93a5ac")
	box(-1.53,0.77,0.84,1.67,0.08,0.82,"95673f",true)
	for s in [-1,1]:box(-1.53+s*0.73,0.39,0.84,0.058,0.78,0.75,"453734")
	box(-1.55,1.08,1.07,0.71,0.45,0.04,"26292d")
	box(-1.55,0.82,0.94,0.49,0.03,0.21,"414345")

func aktualisieren(ort:Vector3, kamera:Vector3, dt:float) -> void:
	var p:=to_local(ort)
	var zeigen:=p.length_squared()<26*26 or kamera.distance_squared_to(global_position)<26*26
	if zeigen!=aktiv:
		aktiv=zeigen
		nah.visible=aktiv
		nah.process_mode=Node.PROCESS_MODE_INHERIT if aktiv else Node.PROCESS_MODE_DISABLED
		# Bei Versetzung ins Klinikum oder zur Inspektion endet die Animation
		# sofort. Die äußeren Flügel bleiben auch ohne Einrichtung sichtbar.
		if not aktiv:
			for i in 2:
				fluegel[i].rotation.y=0.0
				sperren[i].set_deferred("disabled",false)
			if geheim:
				fluegel[2].position.x=SCHRANK_AUF
				sperren[2].set_deferred("disabled",true)
	if not aktiv:return
	var hell:=smoothstep(0.06,0.72,Wetter.nachtwert)
	hauslicht.visible=hell>0.001
	if hauslicht.visible:hauslicht.light_energy=3.4*hell
	for i in fluegel.size():
		var tor:=fluegel[i]
		var s:=1 if i==0 else -1
		var grund:=SCHRANK_ZU if i==2 else s*1.13
		var offen:=geheim if i==2 else absf(p.y)<2.0 and absf(p.z-tor.position.z)<2.35 and absf(p.x-grund)<1.72
		if i==2:
			tor.position.x=move_toward(tor.position.x,SCHRANK_AUF if offen else grund,2.4*dt)
		else:
			tor.rotation.y=move_toward(tor.rotation.y,PI*0.52 if offen else 0.0,5.1*dt)
		# Beim Schließen erst im Rahmen sperren, damit das Blatt die Figur nicht versetzt.
		var frei:=tor.position.x<=SCHRANK_AUF+0.001 if i==2 else offen or tor.rotation.y>0.02
		if sperren[i].disabled!=frei:sperren[i].set_deferred("disabled",frei)

func angebot(p:Vector3) -> String:
	var v:=to_local(p)
	if absf(v.x)>2.43 or absf(v.z)>5.49:return ""
	if absf(v.y)<0.48 and v.z< -1.42:return "E  Tiere begrüßen und ausruhen"
	if absf(v.y+HOEHE)<0.48:
		if v.z< -2.50:return "E  Magazine auffüllen"
		if v.z< -0.86 and v.x>0.42 and not geheim:return "E  Schrank untersuchen"
		if v.x<0.92 and v.z> -1.25 and v.z<3.6:return "E  Krafttraining"
	return ""
