extends RefCounted

# Ortskoordinaten, +Z Haustür, -Z Terrasse. Außenmaß 5,38 m x 11,46 m.
var haus
var farben:Dictionary={}
var holz:=Shader.new()


func bau(h,etage:int) -> void:
	haus=h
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
	var k:=etage in [8,9]
	var z:= -3.88 if etage==9 else (1.84 if etage==8 else 0.0)
	var d:=3.7 if etage==9 else (7.78 if etage==8 else 11.46)
	var boden=box(0,-0.1,z,5.38,0.2,d,"40464b",true)
	if not k:
		var mat:=ShaderMaterial.new()
		mat.shader=holz
		boden.material_override=mat
	box(0,2.77,z,5.38,0.24,d,"ede9dc",true)
	for s in [-1,1]:
		box(s*2.57,1.33,z,0.24,2.66,d,"b3b5ad" if k else ("627975" if s<0 else "ede4cf"),true)
		box(0,1.33,z+s*(d/2-0.12),4.9,2.66,0.24,"b3b5ad" if k else "f4ecd8",true)
		box(s*2.436,0.066,z,0.03,0.132,d,"544337")
		box(0,0.066,z+s*(d/2-0.26),4.86,0.132,0.05,"544337")
		var m:=OmniLight3D.new()
		m.position=Vector3(-s*0.52,2.31,z+s*d*0.255)
		m.light_color=Color("ffdbab" if not k else "e5efff")
		m.light_energy=0.97
		m.omni_range=5.1
		m.shadow_enabled=true
		haus.raum.add_child(m)
		rund(Vector3(-s*0.52,2.62,m.position.z),Vector3(0.19,0.04,0.19),"fff7dd")
	if etage in [6,10]:
		fenster(-0.88,5.45,1.68,0.98)
		fenster(-0.35,-5.45,3.55,0.14)
		palme(Vector3(1.98,0,-4.97))
	if etage!=9:
		var kern:=box(1.85,1.32,1.65,1.14,2.64,2.65,"e2d9c6",true)
		if etage==10:
			tuer(1.8,3.02)
		else:
			kern.visible=false
			box(1.85,1.32,0.36,1.14,2.64,0.08,"e2d9c6")
			for i in 12:
				box(1.85,0.1065*(i+1),3.16-i*0.239,1.15,0.213*(i+1),0.239,"92603e")
				box(1.85,0.213*(i+1),3.16-i*0.239,1.16,0.023,0.262,"bb905d")
			box(1.24,1.32,1.68,0.09,2.64,2.98,"f6edd8",true)
			tuer(1.83,0.28)
	if etage==6:wohnen()
	elif etage==10:oben()
	elif etage==8:
		for i in 11:
			box(1.58+(i-5)*0.136,1.14,-1.69,0.127,2.28,0.21,"665340" if i%2 else "80613f")
		box(1.13,1.1,-1.56,0.033,0.41,0.05,"be904b")
		box(-0.62,1.37,-1.72,2.11,1.43,0.04,"4b565f")
		for i in 5:box(-0.62,0.85+i*0.246,-1.66,1.95,0.052,0.12,"be9058")
	else:
		tuer(1.61,-2.31)
		box(0,1.36,-5.43,4.52,1.95,0.1,"293331")
		for i in 18:box(0,0.4+i*0.103,-5.365,4.5,0.012,0.025,"566360")

func box(x:float,y:float,z:float,a:float,b:float,c:float,ton:String,fest:=false) -> MeshInstance3D:
	haus._box(Vector3(x,y,z),Vector3(a,b,c),ton,fest)
	return haus.raum.get_child(-1)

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

func tuer(x:float,z:float) -> void:
	var v:=1 if z>0.3 else -1
	if z>4 or z<0:v=-1
	box(x,1.05,z,1.01,2.1,0.06,"70533d")
	for i in [-1,1]:box(x+i*0.53,1.08,z,0.066,2.16,0.11,"503b2e")
	box(x,2.15,z,1.12,0.071,0.12,"503b2e")
	box(x+0.34,1.01,z+v*0.072,0.18,0.036,0.055,"c7a263")

func fenster(x:float,z:float,b:float,unten:float) -> void:
	var s:=signf(-z)
	var h:=2.34-unten
	var y:=unten+h/2
	var bild:=box(x,y,z,b,h,0.04,"c6d6d5")
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://texturen/gegenblick_wohn.jpg")
	mat.emission_enabled=true
	mat.emission_texture=mat.albedo_texture
	mat.emission=Color.WHITE
	mat.emission_energy_multiplier=1.1
	bild.material_override=mat
	for i in 4:box(x+(i/3.0-0.5)*b,y,z+s*0.055,0.062,h,0.088,"fffaef")
	for i in [unten,2.34,1.91]:box(x,i,z+s*0.06,b+0.11,0.048,0.092,"fffaf2")
	box(x,unten,z+s*0.11,b+0.21,0.068,0.23,"b19572")
	if s>0:
		box(x,2.5,z+0.24,b+0.67,0.04,0.039,"483b2d")
		for j in [-1,1]:
			for i in 7:
				box(x+j*(b/2-0.26+i*0.081),1.27,z+0.22+i%2*0.05,0.096,2.4,0.09,"cdbc9c" if i%2 else "f2e7cf")

func wohnen() -> void:
	tuer(1.13,5.42)
	box(1.15,0.009,4.81,1.22,0.018,0.68,"685546")
	box(0.26,1.325,4.52,0.13,2.65,1.97,"f3eee1",true)
	box(0.26,2.4,2.91,0.13,0.5,1.25,"f3eee1")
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
		box(2.12,0.27,-2.76+s*0.58,0.52,0.54,1.15,"94613e",true)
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
	for z in [-1.34,3.32]:
		box(-1.41,1.33,z,2.08,2.66,0.13,"e6d6c3",true)
		if z<0:box(1.69,1.33,z,1.52,2.66,0.13,"e6d6c3",true)
		box(0.28,2.4,z,1.32,0.5,0.13,"e6d6c3")
	box(-1.4,0.23,-3.22,1.87,0.46,2.13,"775038",true)
	box(-1.4,0.51,-3.22,1.86,0.17,2.11,"f9ecd9")
	box(-1.4,0.65,-3.45,1.92,0.2,1.69,"557687")
	for i in [-1,1]:rund(Vector3(-1.4+i*0.441,0.69,-2.41),Vector3(0.43,0.102,0.245),"fff3e1")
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
