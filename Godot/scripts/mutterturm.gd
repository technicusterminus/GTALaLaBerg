class_name Mutterturm
extends RefCounted
## Mutterturm (Herkomer, 1884-87): Der amtliche LoD2-Rundturm DEBY_LOD2_2412999 hat nur
## Schaft und spitzen Kegel. Darauf kommen, wie am echten Turm, der Bogenfries, die
## vorkragende Galerie mit Rundbogenfenstern, das gelb glasierte Kegeldach mit gruenen
## Baendern, das Ecktuermchen und die Schlitzfenster. Stadt baut ihn mit Sektor S_N1_N1.
const MUTTERTURM := Vector2(-439.6, -62.5)
const MUTTERTURM_R := 3.65
const MAUERKRONE := 26.89     # Oberkante des LoD2-Schafts (Kegel 26,89 bis 32,69)


static func baue(sektor: Node3D) -> void:
	var t := Node3D.new()
	t.name = "Mutterturm"
	sektor.add_child(t)
	t.position = Vector3(MUTTERTURM.x, MAUERKRONE, MUTTERTURM.y)
	var r := MUTTERTURM_R
	var tuff := _tuff()
	var dunkel := _stoff(Color(0.07, 0.07, 0.08), 0.6)
	# Bogenfries: Konsolen tragen die Galerie.
	for i in 20:
		var a := i * TAU / 20.0
		var k := _teil(t, _kasten(Vector3(0.32, 0.55, 0.5)), Vector3(sin(a), 0, cos(a)) * (r + 0.12) + Vector3(0, -3.9, 0), tuff)
		k.rotation.y = a
	_teil(t, _zylinder(r + 0.38, r + 0.38, 3.9, 28), Vector3(0, -1.65, 0), tuff)
	_teil(t, _zylinder(r + 0.55, r + 0.55, 0.28, 28), Vector3(0, 0.34, 0), tuff)
	_teil(t, _zylinder(r + 0.45, r + 0.45, 0.22, 28), Vector3(0, -3.55, 0), tuff)
	# Rundbogenfenster der Galerie.
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		var aussen := Vector3(sin(a), 0, cos(a)) * (r + 0.4)
		var f := _teil(t, _kasten(Vector3(0.85, 1.35, 0.06)), aussen + Vector3(0, -2.05, 0), dunkel)
		f.rotation.y = a
		var bogen := _teil(t, _zylinder(0.425, 0.425, 0.06, 12), aussen + Vector3(0, -1.38, 0), dunkel)
		bogen.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2.0)
	# Quadermantel um den glatten LoD2-Schaft, vom Boden bis unter den Bogenfries.
	_teil(t, _zylinder(r + 0.2, r + 0.2, 20.6, 32), Vector3(0, -14.0, 0), tuff)
	_teil(t, _zylinder(r + 0.3, r + 0.3, 0.3, 32), Vector3(0, -10.0, 0), tuff)
	# Schlitzfenster im Schaft.
	for y in [-7.5, -11.5, -15.5]:
		for i in 3:
			var a: float = i * TAU / 3.0 + y * 0.4
			var f := _teil(t, _kasten(Vector3(0.28, 1.1, 0.05)), Vector3(sin(a), 0, cos(a)) * (r + 0.23) + Vector3(0, y, 0), dunkel)
			f.rotation.y = a
	# Kegeldach, gelb glasiert mit gruenen Baendern, und goldene Spitze.
	var dach := CylinderMesh.new()
	dach.top_radius = 0.0
	dach.bottom_radius = r + 0.7
	dach.height = 7.8
	dach.radial_segments = 28
	dach.rings = 1
	_teil(t, dach, Vector3(0, 0.48 + 3.9, 0), _goldglasur())
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.66, 0.25)
	gold.metallic = 0.85
	gold.roughness = 0.3
	var knauf := SphereMesh.new()
	knauf.radius = 0.22
	knauf.height = 0.44
	_teil(t, knauf, Vector3(0, 8.4, 0), gold)
	_teil(t, _zylinder(0.035, 0.035, 1.6, 6), Vector3(0, 9.2, 0), gold)
	# Ecktuermchen zur Lechseite, auf eigener Konsole.
	var ecke := Vector3(0.93, 0, -0.37).normalized() * (r + 0.55)
	_teil(t, _zylinder(0.62, 0.62, 6.0, 14), ecke + Vector3(0, -2.0, 0), tuff)
	_teil(t, _zylinder(0.05, 0.62, 1.0, 14), ecke + Vector3(0, -5.5, 0), tuff)
	_teil(t, _zylinder(0.0, 0.75, 2.4, 14), ecke + Vector3(0, 2.2, 0), _stoff(Color(0.33, 0.35, 0.36), 0.5))
	for i in 3:
		var f := _teil(t, _kasten(Vector3(0.22, 0.7, 0.05)), ecke + Vector3(0.62, -0.4 - i * 1.6, 0).rotated(Vector3.UP, i * 0.9), dunkel)
		f.rotation.y = PI / 2.0 + i * 0.9
	for k in t.get_children():
		(k as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Grauer Tuffquader: Lagen von 45 cm, versetzte Stossfugen, jeder Stein etwas anders.
static func _tuff() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float u = atan(w.x + 439.6, w.z + 62.5) * 3.65;
	float lage = floor(w.y / 0.45);
	float x = u / 0.8 + lage * 0.5;
	vec2 stein = vec2(floor(x), lage);
	float t = h(stein);
	vec3 c = mix(vec3(0.50, 0.50, 0.47), vec3(0.66, 0.65, 0.60), t);
	c *= 0.9 + 0.1 * h(floor(w.xz * 7.0 + w.y * 5.0));
	float fx = abs(fract(x) - 0.5), fy = abs(fract(w.y / 0.45) - 0.5);
	float fuge = smoothstep(0.47, 0.5, max(fx, fy));
	ALBEDO = c * (1.0 - 0.35 * fuge);
	ROUGHNESS = 0.95;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Gelb glasierte Biberschwaenze mit zwei gruenen Baendern (Mutterturm).
static func _goldglasur() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 w;
void vertex() { w = VERTEX; }
void fragment() {
	float y = w.y + 3.9;
	vec2 uv = vec2(atan(w.x, w.z) * 9.0, y * 4.5);
	vec2 zelle = vec2(floor(uv.x + 0.5 * floor(uv.y)), floor(uv.y));
	vec3 c = vec3(0.86, 0.66, 0.16);
	float band = step(abs(y - 1.6), 0.3) + step(abs(y - 4.4), 0.22);
	c = mix(c, vec3(0.13, 0.38, 0.20), min(band, 1.0));
	c *= 0.85 + 0.15 * fract(sin(dot(zelle, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 f = fract(vec2(uv.x + 0.5 * floor(uv.y), uv.y));
	float fuge = smoothstep(0.0, 0.12, f.y) * smoothstep(0.0, 0.06, abs(f.x - 0.5) * 2.0 - 0.0 + 0.06);
	ALBEDO = c * (0.6 + 0.4 * fuge);
	ROUGHNESS = 0.25;
	SPECULAR = 0.8;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m



static func _stoff(farbe: Color, rau := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.roughness = rau
	return m


static func _teil(eltern: Node3D, netz: Mesh, ort: Vector3, stoff: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = netz
	mi.position = ort
	mi.material_override = stoff
	eltern.add_child(mi)
	return mi


static func _zylinder(r_unten: float, r_oben: float, h: float, seg := 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r_unten
	c.top_radius = r_oben
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _kasten(g: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = g
	return b
