extends RefCounted
## Durchgehende Plattenbahn vom Schulportal zum Rundbau. Das Querprofil
## folgt dem Hang. Am alten Wegende liegt die Pflasterung auf Bordhöhe.

# x, Höhe über der Schwelle, z, Quergefälle aus dem Sektorgelände.
const ACHSE: Array[Vector4] = [
	Vector4(5.10, 0.000, 0, 0.000),
	Vector4(5.11, -0.020, 0.70, 0.005),
	Vector4(5.15, -0.108, 2, 0.018),
	Vector4(5.27, -0.106, 4, 0.021),
	Vector4(5.73, -0.100, 6, 0.021),
	Vector4(7, -0.112, 8, 0.019),
	Vector4(10, -0.158, 10, 0.016),
	Vector4(14, -0.231, 12, 0.017),
	Vector4(18, -0.302, 15, 0.017),
	Vector4(21, -0.355, 19, 0.029),
	Vector4(22.19, -0.286, 21.60, 0.038),
	Vector4(23, -0.299, 24, 0.038),
	Vector4(23.62, -0.345, 27.1, 0.043),
	Vector4(24, -0.512, 30, 0.047),
	Vector4(24, -0.531, 35, 0.047),
	Vector4(24, -0.571, 38, 0.047)
]
const HALB := 1.275
var _punkte := PackedVector3Array()
var _uv := PackedVector2Array()
var _boden := PackedVector3Array()

static func befestigt(welt:Vector3) -> bool:
	var lage:Transform3D=preload("res://scripts/schulwand.gd").LAGE
	var p:=lage.inverse()*welt
	if p.z<0.24 and p.z> -28.15 and p.x> -0.15 and p.x<16.13:return true
	var punkt:=Vector2(p.x,p.z)
	# Die Splinekurve weicht in engen Biegungen um wenige Zentimeter
	# vom Polygonzug ab. Der Abstand hält auch breite Büschel vom Rand fern.
	for i in ACHSE.size()-1:
		if p.z<ACHSE[i].z-1.6:break
		if p.z>ACHSE[i+1].z+1.6:continue
		var anfang:=Vector2(ACHSE[i].x,ACHSE[i].z)
		var ende:=Vector2(ACHSE[i+1].x,ACHSE[i+1].z)
		if punkt.distance_squared_to(Geometry2D.get_closest_point_to_segment(punkt,anfang,ende))<2.50:return true
	return false

func baue(h) -> void:
	var laenge := 0.0
	var vorher := Vector3.ZERO
	var links := Vector3.ZERO
	var rechts := Vector3.ZERO
	for i in ACHSE.size()-1:
		var a := ACHSE[i]
		var b := ACHSE[i+1]
		var vor := ACHSE[maxi(0, i-1)]
		var nach := ACHSE[mini(i+2, ACHSE.size()-1)]
		var start := Vector3(a.x, 0, a.z)
		var ende := Vector3(b.x, 0, b.z)
		var d := start.distance_to(ende)
		var ta := Vector3(b.x-vor.x, 0, b.z-vor.z).normalized()*d
		var tb := Vector3(nach.x-a.x, 0, nach.z-a.z).normalized()*d
		if i == 0: ta = Vector3.BACK*d
		var anzahl := ceili(d/0.55)
		for j in range(0 if i==0 else 1, anzahl+1):
			var t := float(j)/anzahl
			var p := start.bezier_interpolate(start+ta/3, ende-tb/3, ende, t)
			var tangente := start.bezier_derivative(start+ta/3, ende-tb/3, ende, t)
			var quer := Vector3.UP.cross(tangente).normalized()
			quer.y = -lerpf(a.w,b.w,t)
			p.y = lerpf(a.y,b.y,t)
			var l := p-quer*HALB
			var r := p+quer*HALB
			if i+j>0:
				var neu := laenge+vorher.distance_to(p)
				_streifen(links,rechts,l,r,laenge,neu)
				laenge = neu
			links=l
			rechts=r
			vorher=p
	_netz(h)
	_bank(h)

func _streifen(a:Vector3,b:Vector3,c:Vector3,d:Vector3,u:float,v:float) -> void:
	# Die Deckfläche ist zugleich der begehbare Teil. Schürzen reichen
	# ins Erdreich, ohne dass man an einer senkrechten Kante hängenbleibt.
	var oben := PackedVector3Array([a,b,c, c,b,d])
	_boden.append_array(oben)
	_punkte.append_array(oben)
	var l := Vector2(-HALB,u)
	var r := Vector2(HALB,u)
	var ll := Vector2(-HALB,v)
	var rr := Vector2(HALB,v)
	_uv.append_array(PackedVector2Array([l,r,ll, ll,r,rr]))
	var tief := Vector3.DOWN*0.26
	_punkte.append_array(PackedVector3Array([a,c,a+tief, c,c+tief,a+tief, b,b+tief,d, d,b+tief,d+tief]))
	_uv.append_array(PackedVector2Array([l,ll,l, ll,ll,l, r,r,rr, rr,r,rr]))

func _netz(h) -> void:
	var flaechen := SurfaceTool.new()
	flaechen.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _punkte.size():
		flaechen.set_uv(_uv[i])
		flaechen.add_vertex(_punkte[i])
	flaechen.generate_normals()
	var belag := MeshInstance3D.new()
	belag.name="Schulhofweg"
	belag.mesh=flaechen.commit()
	var material := ShaderMaterial.new()
	material.shader=Shader.new()
	material.shader.code="""
shader_type spatial;
uniform sampler2D stein : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	bool rand=abs(UV.x)>1.16;
	vec2 raster=rand ? vec2(0.5,UV.y/0.76) : vec2((UV.x+1.16)/0.58,UV.y/0.386);
	vec2 feld=floor(raster);
	vec2 abstand=abs(fract(raster)-0.5);
	float breite=clamp(fwidth(raster.y),0.002,0.12);
	float naht=smoothstep(0.490-breite,0.500,max(abstand.x,abstand.y));
	float korn=texture(stein,UV*0.67).g;
	float ton=fract(sin(dot(feld,vec2(12.81,31.54)))*813.59);
	vec3 farbe=rand ? vec3(0.183,0.180,0.166) : vec3(0.43,0.404,0.366);
	ALBEDO=farbe*(0.745+0.67*korn+0.122*ton)*(1.0-naht*0.42);
	ROUGHNESS=0.86;
}"""
	material.set_shader_parameter("stein",preload("res://texturen/pflaster.jpg"))
	belag.material_override=material
	h.add_child(belag)
	var koerper := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var dreiecke := ConcavePolygonShape3D.new()
	dreiecke.set_faces(_boden)
	form.shape=dreiecke
	koerper.add_child(form)
	belag.add_child(koerper)

func _bank(h) -> void:
	# Rücken zum Spielfeld, Sitzfläche zum Weg. Auflagen auf zwei Betonkufen.
	var lage := Basis(Vector3.UP,-0.51)
	var mitte := Vector3(12.17,-0.235,8.94)
	for seite in [-1,1]:
		var fuss := mitte + lage*Vector3(0.68*seite,0,0)
		h.teil(fuss+Vector3.UP*0.135,Vector3(0.145,0.52,0.56),"a49e90",true,lage)
		h.teil(fuss+lage*Vector3(0,0.64,-0.225),Vector3(0.051,0.57,0.045),"384746",false,lage)
	for i in 5:
		h.teil(mitte+lage*Vector3(0,0.426,0.205-i*0.096),Vector3(1.86,0.068,0.084),"a16d41" if i%2==0 else "93613b",i==2,lage)
	for i in 3:
		h.teil(mitte+lage*Vector3(0,0.65+0.111*i,-0.18),Vector3(1.86,0.095,0.048),"925d36" if i==1 else "a16d41",i==1,lage)
