extends Node3D
## Johann-Arnold-Straße. Unterkanten des LoD2-Bestands, auf das tatsächlich
## gerenderte Gelände verlängert. Keine Flächen quer durch den Hof.
func _ready() -> void:
	var daten = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/arnoldsockel.json"))
	if not daten is Array:
		push_error("Sockeldaten Johann-Arnold-Straße fehlen")
		return
	var bau := SurfaceTool.new()
	bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in daten:
		var a := Vector3(s[0],s[1],s[2])
		var b := Vector3(s[3],s[4],s[5])
		var c := Vector3(a.x,s[6],a.z)
		var d := Vector3(b.x,s[6],b.z)
		var achse := (b-a).slide(Vector3.UP).normalized()
		if achse.is_zero_approx():
			continue
		bau.set_normal(achse.cross(Vector3.UP))
		for p: Vector3 in [a,b,c,c,b,d]:
			bau.set_uv(Vector2(p.dot(achse),p.y))
			bau.set_uv2(Vector2(a.y-p.y,p.y-c.y))
			bau.add_vertex(p)
	var netz := bau.commit()
	var stoff := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D kalk : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment(){
	vec2 p=UV*vec2(1.47,3.8);
	p.x+=mod(floor(p.y),2.0)*0.5;
	vec2 kante=min(fract(p),1.0-fract(p));
	vec2 weich=smoothstep(vec2(0.004),vec2(0.018)+fwidth(p),kante);
	float ton=fract(sin(dot(floor(p),vec2(13.13,71.9)))*157.27);
	float stein=texture(kalk,UV*0.41).r;
	float korn=texture(kalk,UV*2.52).r;
	float fuss=1.0-smoothstep(0.27,0.84,UV2.y);
	vec3 wand=mix(vec3(0.32,0.296,0.25),vec3(0.21,0.203,0.18),smoothstep(0.08,0.13,UV2.x));
	float muster=1.0-smoothstep(6.0,41.0,length(VERTEX));
	ALBEDO=wand*(0.62+0.39*stein+0.25*korn)*(1.0-0.31*fuss)*(1.0+muster*(0.17*(ton-0.5)-0.25*(1.0-weich.x*weich.y)));
	// Unter dem oberen Abschluss läuft Wasser in schmalen Bahnen ab.
	float rinne = texture(kalk,UV*vec2(0.92,0.075)).r;
	float saum = 1.0-smoothstep(0.11,0.45,UV2.x);
	ALBEDO *= 1.0-0.28*saum-0.16*(1.0-smoothstep(0.68,0.91,rinne));
	ALBEDO = mix(ALBEDO,vec3(0.105,0.116,0.049),0.38*fuss*stein);
	ROUGHNESS=0.88;
}
"""
	stoff.shader=shader
	stoff.set_shader_parameter("kalk",preload("res://texturen/putz.jpg"))
	var modell := MeshInstance3D.new()
	modell.mesh=netz
	modell.material_override=stoff
	add_child(modell)
	var koerper := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var flaechen := netz.create_trimesh_shape()
	flaechen.backface_collision=true
	form.shape=flaechen
	koerper.add_child(form)
	add_child(koerper)
