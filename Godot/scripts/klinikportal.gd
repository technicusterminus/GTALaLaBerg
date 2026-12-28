extends Node3D
## Öffentlicher Empfang im bestehenden Nordportal. Der Vorplatz liegt an -Z.
const SCHWELLE := -6.66
const HUB := 1.24
const PROFIL := Color("bdc9ce")
const DICHTUNG := Color("324752")
const BLENDE := Color("1b5066")
const FUSS := 0.20
var fuss := FUSS
var breite := 0.0
var _haltezeit := 0.0
var _fluegel: Array[AnimatableBody3D] = []
var _fest := StaticBody3D.new()
var _rahmen: Array[Transform3D] = []
var _tinte: Array[Color] = []
var _glas := StandardMaterial3D.new()
var _stein := ShaderMaterial.new()
var _empfang: Node3D


func baue() -> void:
	name = "Klinikportal"
	transform = Transform3D(Basis(Vector3.UP,Klinikum.ACHSE),Klinikum.EINGANG)
	add_child(_fest)
	_fest.name = "Eingang"
	_glas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glas.albedo_color = Color(0.39,0.64,0.73,0.20)
	_glas.roughness = 0.18
	_glas.metallic = 0.22
	_stein.shader = Shader.new()
	_stein.shader.code = BELAG
	_stein.set_shader_parameter("korn",preload("res://texturen/putz.jpg"))
	# Die alte Vorfahrtschleife liegt in der Mitte 4,6 cm unter der neuen
	# Schwelle. Ihre Querneigung bleibt außerhalb der kurzen Rampe erhalten.
	_belag(Vector3(0,FUSS,-3.33),7.20,6.66,0.0)
	_belag(Vector3(0,0.181,-7.63),4.58,1.94,0.038)
	_front()
	# Unter dem Kragdach die kurze Rampe und die Gesichter beleuchten.
	var licht := SpotLight3D.new()
	licht.name = "Licht am Vordach"
	licht.position = Vector3(0,2.77,-7.42)
	licht.rotation.x = deg_to_rad(-64)
	licht.light_color = Color("fff1d9")
	licht.light_energy = 2.15
	licht.spot_range = 5.2
	licht.spot_attenuation = 0.79
	licht.spot_angle = 61.0
	licht.distance_fade_enabled = true
	licht.distance_fade_begin = 24.0
	licht.distance_fade_length = 9.0
	add_child(licht)
	_empfang = load("res://scripts/klinikempfang.gd").new()
	_empfang.position.y = FUSS
	add_child(_empfang)
	_empfang.call("baue")
	Wetter.regenschutz(self,Vector3(0,1.64,-3.43),Vector3(7.14,3.10,6.87))


func innen(ort: Vector3) -> bool:
	var p := to_local(ort)
	return p.y > -0.3 and p.y < 2.82 and p.z < -0.14 and (
		(p.z > SCHWELLE and absf(p.x) < 3.56) or (p.z > SCHWELLE-1.6 and absf(p.x) < 1.48))


func annaeherung(ort: Vector3) -> float:
	if ort.distance_squared_to(global_position)>15.0*15.0:
		return 0.0
	var p := to_local(ort)
	if p.y < -0.5 or p.y > 2.82:
		return 0.0
	var aussen := maxf(SCHWELLE-1.6-p.z,absf(p.x)-1.48)
	if p.z > SCHWELLE:
		aussen = maxf(p.z+0.14,absf(p.x)-3.56)
	return 1.0-smoothstep(0.0,3.27,aussen)


func aktualisieren(ort: Vector3, blick: Vector3, dt: float) -> void:
	# Die Möbel und ihre Kollisionen gehören zur Halle. Nur ihre Darstellung
	# und Animationen müssen beim Blick aus größerer Entfernung pausieren.
	var so_nah := ort.distance_squared_to(global_position) < 18.0*18.0 or blick.distance_squared_to(global_position) < 62.0*62.0
	if _empfang.visible != so_nah:
		_empfang.visible = so_nah
		# Nur die Darsteller pausieren. Die Hülle samt Kollision ist Teil
		# des Sektors und soll auch aus der Entfernung fest bleiben.
		for kind in _empfang.get_children():
			if kind is Figur:
				kind.process_mode = Node.PROCESS_MODE_INHERIT if so_nah else Node.PROCESS_MODE_DISABLED
	if not so_nah and breite <= 0.0:
		return
	var p := to_local(ort)
	var abstand := absf(p.z-SCHWELLE)
	var anwesend := p.y > -0.32 and p.y < 2.65 and (
		(absf(p.x)<1.86 and abstand<3.12) or (absf(p.x)<2.78 and abstand<0.86))
	_haltezeit = 0.5 if anwesend else maxf(0.0,_haltezeit-dt)
	var auf := _haltezeit > 0.0
	var neu := move_toward(breite,2.0*HUB if auf else 0.0,(7.9 if auf else 3.2)*dt)
	if neu == breite:
		return
	breite = neu
	for i in 2:
		_fluegel[i].position.x = (2*i-1)*(0.645+breite*0.5)


func _festes_teil(ort: Node3D, p: Vector3, masse: Vector3, achsen := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = masse
	var teil := CollisionShape3D.new()
	teil.shape = box
	teil.transform = Transform3D(achsen,p)
	ort.add_child(teil)


func _belag(oben: Vector3, b: float, tiefe: float, anstieg: float) -> void:
	var achsen := Basis(Vector3.RIGHT,-atan2(anstieg,tiefe))
	var d := Vector3(b,0.29,Vector2(tiefe,anstieg).length())
	var p := oben - achsen.y * d.y * 0.5
	var stein := _quader(self,p,d,_stein)
	stein.basis = achsen
	stein.set_instance_shader_parameter("bodenmitte",oben.z)
	_festes_teil(_fest,p,d,achsen)


func _quader(eltern: Node3D, p: Vector3, d: Vector3, stoff: Material) -> MeshInstance3D:
	var netz := BoxMesh.new()
	netz.size = d
	var instanz := MeshInstance3D.new()
	instanz.mesh = netz
	instanz.material_override = stoff
	instanz.position = p
	eltern.add_child(instanz)
	return instanz


func _steg(p: Vector3, groesse: Vector3, farbe: Color) -> void:
	_rahmen.append(Transform3D(Basis.from_scale(groesse),p))
	_tinte.append(farbe.srgb_to_linear())


func _fertig(eltern: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = _rahmen.size()
	for i in _rahmen.size():
		mm.set_instance_transform(i,_rahmen[i])
		mm.set_instance_color(i,_tinte[i])
	var stoff := StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.metallic = 0.19
	stoff.roughness = 0.42
	var teile := MultiMeshInstance3D.new()
	teile.multimesh = mm
	teile.material_override = stoff
	eltern.add_child(teile)
	_rahmen.clear()
	_tinte.clear()


func _scheibe(eltern: Node3D, x: float, z: float, b: float) -> void:
	var glas := _quader(eltern, Vector3(x,1.38,z),Vector3(b-0.045,2.30,0.018),_glas)
	glas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in [-1.0,1.0]:
		_steg(Vector3(x+s*(b/2-0.021),1.38,z),Vector3(0.042,2.34,0.059),PROFIL)
		_steg(Vector3(x+s*(b/2-0.047),1.38,z),Vector3(0.010,2.19,0.027),DICHTUNG)
	_steg(Vector3(x,0.27,z),Vector3(b,0.10,0.055),PROFIL)
	_steg(Vector3(x,2.50,z),Vector3(b,0.071,0.055),PROFIL)
	# Die beiden Höhen der Sichtmarkierung bleiben auch bei offener Tür
	# auf den Scheiben. Alle Streifen fahren mit dem jeweiligen Flügel.
	_steg(Vector3(x,1.10,z),Vector3(b-0.08,0.049,0.021),BLENDE)
	for j in 10:
		_steg(Vector3(x+(j-4.5)*(b-0.10)/10.0,1.66,z),Vector3(0.073,0.026,0.022),Color("f1eee0"))


func _front() -> void:
	for s in [-1.0,1.0]:
		var rand := Vector3(s*3.13,1.41,SCHWELLE)
		_steg(rand,Vector3(0.94,2.90,0.17),DICHTUNG)
		_steg(Vector3(s*3.55,1.41,-5.90),Vector3(0.13,2.90,1.48),BLENDE)
		_steg(Vector3(s*2.675,1.38,SCHWELLE),Vector3(0.081,2.39,0.125),PROFIL)
		_scheibe(self,s*1.963,SCHWELLE,1.335)
		_festes_teil(_fest,Vector3(s*2.445,1.42,SCHWELLE),Vector3(2.31,2.84,0.11))
	_steg(Vector3(0,2.693,SCHWELLE),Vector3(5.33,0.31,0.14),DICHTUNG)
	_steg(Vector3(0,2.553,SCHWELLE),Vector3(5.36,0.048,0.18),PROFIL)
	_steg(Vector3(0,0.203,SCHWELLE),Vector3(2.63,0.006,0.14),PROFIL)
	_fertig(self)
	for s in [-1,1]:
		var tuer := AnimatableBody3D.new()
		tuer.name = "Ostflügel" if s>0 else "Westflügel"
		tuer.sync_to_physics = false
		tuer.position = Vector3(s*0.645,0,SCHWELLE+0.091)
		add_child(tuer)
		_scheibe(tuer,0,0,1.29)
		_festes_teil(tuer,Vector3(0,1.38,0),Vector3(1.29,2.35,0.055))
		_fertig(tuer)
		_fluegel.append(tuer)

# Zementgebundener Werkstein mit eingelassener Eingangsmatte. Das Raster
# bleibt beim Übergang von der geneigten Platte auf den Hallenboden gleich.
const BELAG := """
shader_type spatial;
instance uniform float bodenmitte = 0.0;
uniform sampler2D korn : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 ort;
void vertex() {
	ort = VERTEX.xz + vec2(0.0, bodenmitte);
}
void fragment() {
	vec2 raster = (ort + vec2(0.30,0.06)) / 0.60;
	vec2 rand = abs(fract(raster)-vec2(0.5));
	vec2 weich = min(vec2(0.42),max(fwidth(raster)*0.55,vec2(0.001)));
	vec2 fuge = smoothstep(vec2(0.496)-weich,vec2(0.496)+weich,rand);
	float muster = texture(korn,ort*0.68).g;
	float varianz = fract(sin(dot(floor(raster),vec2(81.11,47.73)))*471.112);
	vec3 farbe = vec3(0.61,0.55,0.45)*(0.72+0.12*varianz+0.38*muster);
	farbe *= 1.0-0.42*max(fuge.x,fuge.y);
	vec2 matte = abs(ort - vec2(0.0,-5.80)) - vec2(1.45,0.75);
	float dist = max(matte.x,matte.y);
	float weichheit = max(fwidth(dist)*0.6,0.002);
	float rillen = (0.5 + 0.5*cos(ort.y*300.0))*(1.0-smoothstep(0.003,0.014,fwidth(ort.y)));
	farbe = mix(vec3(0.38,0.40,0.41),farbe,smoothstep(0.015-weichheit,0.015+weichheit,dist));
	farbe = mix(vec3(0.032,0.048,0.056)*(0.84+0.57*rillen+0.45*muster),farbe,smoothstep(-weichheit,weichheit,dist));
	ALBEDO = farbe;
	ROUGHNESS = mix(0.86,0.49+0.21*muster,smoothstep(0.0,0.05,dist));
	SPECULAR = 0.27;
}
"""
