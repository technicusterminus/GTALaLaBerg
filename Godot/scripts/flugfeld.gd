extends Node3D
## Geratshof. Die grasgrüne Markierung der Flurkarte reicht in Bahnkoordinaten
## von etwa -22 bis 978 m. Das Vorfeld und die Ausstattung sind Spielgestaltung.
const WEISS := Color("#fff9e8")
const ROT := Color("#dc3522")
const BLAU := Color("#153f60")
const HOLZ := Color("#b37e4b")
const ALU := Color("#889398")
const SCHIEFER := Color("#344352")
var _bau := SurfaceTool.new()


func baue(feld) -> void:
	var achsen := Basis(Vector3.UP,feld.GIER)
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bau.set_smooth_group(-1)
	# Die niedrigen, beidseitig geneigten Reiter bleiben neben der gemähten Bahn.
	for i in 21:
		for seite: float in [-1,1]:
			var p: Vector3 = feld.piste(-21.0+i*49.9,seite*13.15)
			var dx := achsen.x*0.34
			var dz := achsen.z*0.72
			var oben := Vector3.UP*0.39
			var grund := p - Vector3.UP*0.066
			for r: float in [-1,1]:
				_feld(grund+dx*r-dz,grund+dx*r+dz,p+oben+dz,p+oben-dz,WEISS)
				_feld(grund+dx+dz*r,grund-dx+dz*r,p+oben+dz*r,p+oben+dz*r,ROT if i%5==0 else WEISS)
	var stand: Vector3 = feld.piste(31,32)
	_infostand(stand,feld.GIER-2.23)
	_mast(feld.piste(28,-16.2),feld.GIER)
	_bau.generate_normals()
	_bau.index()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.79
	_zeige(_bau,mat,"Bahnausstattung",true)
	_mahd(feld,achsen)


func _feld(a: Vector3,b: Vector3,c: Vector3,d: Vector3,farbe: Color) -> void:
	_bau.set_color(farbe)
	_bau.add_vertex(a)
	_bau.add_vertex(b)
	_bau.add_vertex(c)
	if c!=d:
		_bau.add_vertex(a)
		_bau.add_vertex(c)
		_bau.add_vertex(d)


func _kasten(t: Transform3D,ort: Vector3,masse: Vector3,farbe: Color) -> void:
	var p := t*ort
	var kanten := [t.basis.x*masse.x*0.5,t.basis.y*masse.y*0.5,t.basis.z*masse.z*0.5]
	for i in 3:
		var x: Vector3 = kanten[i]
		var y: Vector3 = kanten[(i+1)%3]
		var z: Vector3 = kanten[(i+2)%3]
		for s: float in [-1,1]:
			var m := p+x*s
			_feld(m-y-z*s,m-y+z*s,m+y+z*s,m+y-z*s,farbe)


func _schrift(t: Transform3D,ort: Vector3,wort: String,groesse: float,farbe: Color) -> void:
	var schild := Label3D.new()
	schild.text = wort
	schild.pixel_size = groesse
	schild.font_size = 82
	schild.outline_size = 0
	schild.modulate = farbe
	schild.transform = t.translated_local(ort)
	schild.visibility_range_end = 145.0
	add_child(schild)


func _infostand(ort: Vector3,winkel: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,winkel),ort)
	for s: float in [-1,1]:
		_kasten(t,Vector3(1.59*s,1.34,0),Vector3(0.13,3.0,0.13),HOLZ)
		_kasten(t,Vector3(1.59*s,0.14,0),Vector3(0.16,0.40,0.16),ALU)
	_kasten(t,Vector3(0,1.62,0),Vector3(3.13,1.75,0.12),BLAU)
	_kasten(t,Vector3(0,2.52,0),Vector3(3.2,0.11,0.16),ROT)
	_kasten(t,Vector3(0,0.80,0.16),Vector3(3.14,0.10,0.56),HOLZ)
	_kasten(t.rotated_local(Vector3.RIGHT,0.10),Vector3(0,2.81,-0.10),Vector3(3.88,0.15,1.40),SCHIEFER)
	_schrift(t,Vector3(0,2.18,0.075),"FLUGSCHULE",0.0040,WEISS)
	_schrift(t,Vector3(0,1.84,0.075),"GERATSHOF  ·  FALKENROT",0.0022,Color("#f4be5c"))
	_schrift(t,Vector3(0,1.41,0.075),"01    Steigflug\n02    Lechbogen\n03    Ziellandung",0.00195,WEISS)
	_schrift(t,Vector3(0,0.985,0.075),"3 von 3  ·  Lechblau + Heli",0.00195,Color("#f4be5c"))
	# Holzbank vor der Tafel.
	for i in 4:
		_kasten(t,Vector3(-2.95,0.47,i*0.147),Vector3(2.06,0.07,0.135),HOLZ)
	for x: float in [-3.76,-2.14]:
		_kasten(t,Vector3(x,0.18,0.22),Vector3(0.15,0.55,0.48),SCHIEFER)


func _mast(ort: Vector3,winkel: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,winkel),ort)
	_kasten(t,Vector3(0,0.05,0),Vector3(0.62,0.20,0.62),ALU)
	_kasten(t,Vector3(0,3.09,0),Vector3(0.105,6.18,0.105),WEISS)
	for i in 3:
		_kasten(t,Vector3(0,0.53+i*1.04,0),Vector3(0.11,0.52,0.11),ROT)
	_kasten(t,Vector3(0,6.17,0),Vector3(0.16,0.16,0.16),ROT)
	# Kegelstumpf, fünf Stoffbahnen und längs versetzte Falten im Wind.
	var stoff := SurfaceTool.new()
	stoff.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 25:
		for j in 18:
			for e: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ZERO,Vector2i.ONE,Vector2i.DOWN]:
				var f := float(i+e.x)/25.0
				var a := TAU*((j+e.y)%18)/18.0
				var r := lerpf(0.445,0.185,f)
				stoff.set_color(ROT.srgb_to_linear() if floori(i/5.0)%2==0 else WEISS.srgb_to_linear())
				stoff.add_vertex(Vector3(f*3.86,cos(a)*r-f*f*0.86,sin(a)*r))
	stoff.generate_normals()
	stoff.index()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float t = VERTEX.x / 3.86;
	VERTEX.z += t * (0.32*sin(TIME*1.65-3.0*t)+0.13*sin(TIME*4.3-7.5*t));
	VERTEX.y += t * (0.21*sin(TIME*1.33-2.4*t)+0.055*cos(TIME*6.3-14.0*t));
}
void fragment(){
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.91;
}
"""
	var sack := _zeige(stoff,mat,"Windsack",true)
	sack.transform = Transform3D(Basis(Vector3.UP,winkel-0.64),ort+Vector3.UP*5.63)
	sack.extra_cull_margin = 0.7


func _zeige(st: SurfaceTool,mat: Material,titel: String,schatten: bool) -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = st.commit()
	teil.visibility_range_end = 1450.0
	teil.material_override = mat
	if not schatten:
		teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(teil)
	return teil


func _mahd(feld,achsen: Basis) -> void:
	# Dasselbe Dreiecksraster wie im Gelände, damit das Schnittbild am Hang haftet.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 127:
		for j in 8:
			var x := -2955.0+8.0*i
			var z := 6180.0+8.0*(floorf((6402.0-6180.0-(x+2929.0)*tan(feld.GIER))/8.0)-3+j)
			var p := Vector3(x,0,z)
			p.y = feld.grund(p)+0.036
			var delta := p-Vector3(-2929,0,6402)
			st.set_uv(Vector2(delta.dot(achsen.x),delta.dot(achsen.z)))
			st.add_vertex(p)
	for i in 126:
		for j in 7:
			var k := i*8+j
			var knick := floorf((222.0-(8.0*i-26)*tan(feld.GIER))/8.0) - floorf((222.0-(8.0*i-18)*tan(feld.GIER))/8.0)
			var nach := k+8+int(knick)
			if nach>=i*8+15:continue
			for idx: int in [k,nach,k+1,nach,nach+1,k+1]:
				st.add_index(idx)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	float rand = min(UV.x+22.0,978.0-UV.x);
	float breite = abs(UV.y);
	float deckung = smoothstep(0.0,0.24,rand)*(1.0-smoothstep(12.04,12.42,breite));
	float mahd = smoothstep(-0.2,0.2,sin(UV.y*1.31+sin(UV.x*0.06)*0.07));
	float schwelle = (1.0-smoothstep(0.18,0.29,abs(rand-1.6)))*(1.0-smoothstep(10.3,10.48,breite));
	float balken = smoothstep(7.7,7.88,breite)*(1.0-smoothstep(8.67,8.85,breite));
	schwelle=max(schwelle,balken*(1.0-smoothstep(4.5,4.7,abs(rand-6.0))));
	ALBEDO=mix(mix(vec3(0.045,0.073,0.014),vec3(0.39,0.48,0.17),mahd),vec3(0.88,0.89,0.73),schwelle);
	ALPHA=deckung*mix(0.10,0.87,schwelle);
}
"""
	_zeige(st,mat,"Grasschnitt und Schwellen",false)
