extends Node3D
## Hofseite des Altbaus. Positive Z-Achse zum Sportplatz, Ursprung auf
## dem fertigen Boden. Hinter dem Eingang schließt der Lernraum an.
const Lernraum := preload("res://scripts/katharinenraum.gd")
const SCHWELLE := 0.18
const HUB := 1.20
const TINTE := "1c4548"
const STEIN := "c5b099"
const PUTZ := "f3e7d0"
const EICHE := "b77843"
const MESSING := "dca959"

var breite := 0.0
var _halten := 0.0
var _fest := StaticBody3D.new()
var _fluegel: Array[AnimatableBody3D] = []
var _glas := StandardMaterial3D.new()
var _lampen := StandardMaterial3D.new()
var _teile: Array[Transform3D] = []
var _toene: Array[Color] = []
var _nah := Node3D.new()


func baue() -> void:
	name = "Katharinenflur"
	transform = Katharinenschule.PORTAL
	add_child(_fest)
	_fest.name = "Baukörper"
	add_child(_nah)
	_nah.name = "Garderobe"
	_glas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glas.albedo_color = Color(0.30,0.51,0.56,0.22)
	_glas.roughness = 0.14
	_glas.metallic = 0.22
	_lampen.emission_enabled = true
	_lampen.emission = Color("fff0cc")
	_lampen.emission_energy_multiplier = 1.9
	_boden()
	_huelle()
	_buendeln(self,"Erdgeschoss")
	_hof()
	_buendeln(self,"Vordach und Stützen")
	_eingang()
	_ausbau()
	_buendeln(_nah,"Garderoben und Aushänge")
	var klasse := Lernraum.new()
	add_child(klasse)
	klasse.baue()
	Wetter.regenschutz(self,Vector3(0,1.66,-5.84),Vector3(11.98,3.7,12.06))
	Wetter.regenschutz(self,Vector3(0,1.31,1.24),Vector3(8.66,2.77,2.35))


func innen(ort: Vector3) -> bool:
	var p := to_local(ort)
	return p.y > -0.5 and p.y < 3.40 and p.z > -11.85 and (
			(p.z < SCHWELLE and absf(p.x) < 5.85) or (p.z < 1.67 and absf(p.x) < 1.49))


func annaeherung(ort: Vector3) -> float:
	if ort.distance_squared_to(global_position) > 18.0*18.0:
		return 0.0
	var p := to_local(ort)
	if p.y < -0.5 or p.y > 3.4 or p.z < -11.85:
		return 0.0
	if p.z < SCHWELLE:
		return 1.0 if absf(p.x) < 5.85 else 0.0
	return 1.0-smoothstep(0.0,3.8,maxf(p.z-1.67,absf(p.x)-1.49))


func aktualisieren(ort: Vector3, blick: Vector3, dt: float) -> void:
	var nah := ort.distance_squared_to(global_position) < 20.0*20.0
	var zeigen := nah or blick.distance_squared_to(global_position) < 65.0*65.0
	if zeigen != _nah.visible:
		_nah.visible = zeigen
		$Lernraum.visible = zeigen
	if not nah and breite == 0.0:
		return
	var p := to_local(ort)
	var abstand := absf(p.z-SCHWELLE)
	var anwesend := p.y > -0.45 and p.y < 2.5 and (
			(absf(p.x) < 1.72 and abstand < 3.08) or (absf(p.x) < 2.62 and abstand < 0.72))
	_halten = 0.48 if anwesend else maxf(0.0,_halten-dt)
	var neu := move_toward(breite,2.0*HUB if _halten>0.0 else 0.0,(7.7 if _halten>0.0 else 3.6)*dt)
	if neu == breite:
		return
	breite = neu
	for i in 2:
		_fluegel[i].position.x = (2*i-1)*(0.60+breite*0.5)


func _form(p: Vector3, d: Vector3, basis := Basis.IDENTITY, eltern: Node3D = _fest) -> void:
	var k := BoxShape3D.new()
	k.size = d
	var f := CollisionShape3D.new()
	f.shape = k
	f.transform = Transform3D(basis,p)
	eltern.add_child(f)


func _q(x: float, y: float, z: float, b: float, h: float, t: float, farbe: String, fest := false, achsen := Basis.IDENTITY) -> void:
	var p := Vector3(x,y,z)
	var d := Vector3(b,h,t)
	_teile.append(Transform3D(achsen*Basis.from_scale(d),p))
	_toene.append(Color(farbe).srgb_to_linear())
	if fest:
		_form(p,d,achsen)


func _buendeln(ort: Node3D, titel: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = _teile.size()
	for i in _teile.size():
		mm.set_instance_transform(i,_teile[i])
		mm.set_instance_color(i,_toene[i])
	var stoff := ShaderMaterial.new()
	stoff.shader = preload("res://shader/schulmaterial.gdshader")
	stoff.set_shader_parameter("koernung",preload("res://texturen/putz.jpg"))
	var teil := MultiMeshInstance3D.new()
	teil.name = titel
	teil.multimesh = mm
	teil.material_override = stoff
	if ort == _nah:
		teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ort.add_child(teil)
	_teile.clear()
	_toene.clear()


func _netz(ort: Node3D, p: Vector3, d: Vector3, stoff: Material) -> MeshInstance3D:
	var quader := BoxMesh.new()
	quader.size = d
	var teil := MeshInstance3D.new()
	teil.mesh = quader
	teil.material_override = stoff
	teil.position = p
	if stoff == _lampen or stoff == _glas:
		teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ort.add_child(teil)
	return teil


func _schrift(text: String, p: Vector3, groesse: float, innenblick := false) -> void:
	var tafel := Label3D.new()
	tafel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tafel.text = text
	tafel.name = text
	tafel.font_size = 82
	tafel.pixel_size = groesse/82.0
	tafel.outline_size = 0
	tafel.modulate = Color("fff2d6")
	tafel.double_sided = false
	tafel.position = p
	tafel.rotation.y = PI if innenblick else 0.0
	tafel.visibility_range_end = 48.0
	add_child(tafel)


func _boden() -> void:
	var stein := ShaderMaterial.new()
	stein.shader = Shader.new()
	stein.shader.code = BELAG
	stein.set_shader_parameter("korn",preload("res://texturen/putz.jpg"))
	_platte(stein,11.98,-12.0,-0.16,0.0,0.0)
	_platte(stein,5.62,-0.16,0.30,0.0,0.0)
	_platte(stein,5.62,0.30,3.54,0.0,-0.09)
	# Die Hoffahrt liegt zwischen zwei bis 12 cm hohen Borden. Auf dem
	# Schulweg überquert sie ein Pflasterband mit seitlichen Anrampungen.
	_platte(stein,2.88,3.54,7.24,-0.09,-0.112)
	for s: float in [-1,1]:
		var basis := Basis(Vector3.RIGHT,atan2(0.022,3.70))*Basis(Vector3.BACK,-s*atan2(0.166,1.10))
		var d := Vector3(Vector2(1.10,0.166).length(),0.20,2.16)
		var p := Vector3(s*1.99,-0.185,5.61)-basis.y*0.10
		var rampe := _netz(self,p,d,stein)
		rampe.basis = basis
		rampe.set_instance_shader_parameter("mitte",p.z)
		rampe.set_instance_shader_parameter("seite",s*1.99)
		_form(p,d,basis)


func _platte(stoff: Material, b: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var achsen := Basis(Vector3.RIGHT,-atan2(y1-y0,z1-z0))
	var d := Vector3(b,0.46,Vector2(z1-z0,y1-y0).length())
	var p := Vector3(0,(y0+y1)/2,(z0+z1)/2)-achsen.y*d.y*0.5
	var stein := _netz(self,p,d,stoff)
	stein.basis = achsen
	stein.set_instance_shader_parameter("mitte",p.z)
	_form(p,d,achsen)


# Nur feste Wände verdecken die Stadt hinter dem Schulhaus. Beide
# Türöffnungen und alle Glasflächen bleiben aus jeder Richtung frei.
func _sichtwand(p: Vector3, d: Vector3) -> void:
	var kasten := BoxOccluder3D.new()
	kasten.size = d
	var wand := OccluderInstance3D.new()
	wand.position = p
	wand.occluder = kasten
	add_child(wand)


func _huelle() -> void:
	_sichtwand(Vector3(0,1.70,-11.93),Vector3(11.9,3.38,0.10))
	_sichtwand(Vector3(0,3.49,-5.95),Vector3(11.9,0.10,11.98))
	_q(0,3.49,-5.95,12,0.18,12.1,PUTZ,true)
	_q(0,1.70,-11.93,12,3.40,0.16,PUTZ,true)
	for s in [-1,1]:
		_sichtwand(Vector3(s*5.93,1.70,-5.93),Vector3(0.10,3.38,11.8))
		_sichtwand(Vector3(s*3.545,1.70,-4.40),Vector3(4.59,3.38,0.14))
		_q(s*5.93,1.70,-5.93,0.16,3.40,11.86,PUTZ,true)
		_q(s*4.32,1.70,-0.18,3.06,3.4,0.19,PUTZ,true)
		_q(s*3.545,1.70,-4.40,4.61,3.40,0.20,PUTZ,true)
		_q(s*3.57,0.59,-4.278,4.55,1.18,0.044,"69968c")
		_q(s*3.57,1.18,-4.23,4.55,0.07,0.095,EICHE)
		_q(s*3.57,0.08,-4.23,4.55,0.16,0.08,TINTE)
		_q(s*5.81,0.60,-2.27,0.08,1.20,4.0,"69968c")
		_q(s*5.77,1.18,-2.27,0.10,0.07,4.0,EICHE)
		_q(s*1.25,1.24,-4.4,0.13,2.48,0.36,"885127",true)
		_q(s*1.28,1.27,-4.21,0.033,2.54,0.023,MESSING)
		_q(s*2.83,1.41,-0.05,0.22,2.82,0.69,STEIN,true)
	_q(0,2.93,-4.4,2.48,0.94,0.20,PUTZ,true)
	_q(0,2.50,-4.4,2.63,0.13,0.36,"885127")
	_q(0,2.84,-4.24,2.58,0.38,0.13,TINTE)
	_schrift("Lernwerkstatt",Vector3(0,2.84,-4.163),0.23)
	_q(0,3.045,-0.065,5.70,0.71,0.42,PUTZ,true)
	_q(0,2.90,-0.24,1.64,0.35,0.12,TINTE)
	_schrift("Ausgang",Vector3(0,2.90,-0.308),0.21,true)
	# Die Leuchten hängen unter den Holzträgern. Im Flur sitzen sie
	# dagegen bündig an der Putzdecke.
	for z: float in [-2.20]+Lernraum.TRAEGER_Z:
		var oben := 3.40 if z > -4.5 else Lernraum.TRAEGER_UNTEN
		for s in [-1,1]:
			_q(s*2.66,oben-0.048,z,1.93,0.096,0.41,"697770")
			_netz(_nah,Vector3(s*2.66,oben-0.109,z),Vector3(1.86,0.026,0.34),_lampen)
	_licht("Flurlicht",Vector3(0,2.91,-2.11),6.30,1.34)
	_licht("Westlicht",Vector3(-2.31,2.84,-8.22),6.79,1.12)
	_licht("Ostlicht",Vector3(2.31,2.84,-8.22),6.79,1.12)


func _licht(titel: String, ort: Vector3, reichweite: float, staerke: float) -> void:
	var teil := OmniLight3D.new()
	teil.name = titel
	teil.position = ort
	teil.light_color = Color("fff3dc")
	teil.light_energy = staerke
	teil.omni_range = reichweite
	teil.omni_attenuation = 0.81
	teil.distance_fade_enabled = true
	teil.distance_fade_begin = 20.0
	teil.distance_fade_length = 9.0
	add_child(teil)


func _hof() -> void:
	# Unterkante der Stützen bis unter das Bestandsniveau, damit das
	# Quergefälle des Hofs weder Tageslicht noch eine Stufe erzeugt.
	for s in [-1,1]:
		var x: float = 0.025+s*2.625
		_q(x,1.13,2.06,0.32,2.60,0.34,STEIN,true)
		_q(x,0.09,2.06,0.44,0.55,0.46,"887965",true)
		_q(x,0.39,2.06,0.38,0.065,0.39,"dfccae")
		_q(x,2.29,2.06,0.44,0.14,0.46,"dfccae")
		_q(x,2.39,2.06,0.55,0.1,0.51,"7b624a")
		_q(x,1.43,2.244,0.17,0.40,0.042,TINTE)
		_netz(self,Vector3(x,1.43,2.287),Vector3(0.13,0.32,0.06),_lampen)
		_q(x,1.61,2.28,0.19,0.045,0.13,TINTE)
		_q(x,1.25,2.28,0.19,0.045,0.13,TINTE)
		_q(x,2.49,1.09,0.17,0.2,2.34,"5d3b2b")
	_q(0,2.43,2.06,8.85,0.13,0.17,"64452f")
	_q(0,2.334,2.239,4.36,0.41,0.13,TINTE)
	_q(0,2.14,2.31,4.37,0.02,0.02,MESSING)
	_schrift("Katharinenschule",Vector3(0,2.346,2.313),0.302)
	var neigung := Basis(Vector3.RIGHT,0.40)
	for i in 40:
		_q(-4.39+i*0.225,2.991,1.139,0.027,0.024,2.41,["ad543a","9c4938","b3563a"][i%3],false,neigung)
	for i in 8:
		_q(0,2.988-0.117*(i-3.5),1.139+0.277*(i-3.5),8.96,0.011,0.020,"7b3423",false,neigung)
	for i in 12:
		_q(-4.18+i*0.76,2.819,1.12,0.095,0.14,2.46,"70452b",false,Basis(Vector3.RIGHT,0.40))
	_licht("Hoflicht",Vector3(0,2.15,1.20),4.45,0.94)


func _fenster(eltern: Node3D, x: float, z: float, b: float) -> void:
	_netz(eltern,Vector3(x,1.22,z),Vector3(b-0.045,2.38,0.015),_glas)
	for s in [-1,1]:
		_q(x+s*(b/2-0.025),1.22,z,0.05,2.44,0.068,TINTE)
		_q(x+s*(b/2-0.056),1.22,z,0.012,2.28,0.031,MESSING)
	_q(x,0.105,z,b,0.21,0.07,TINTE)
	_q(x,2.40,z,b,0.08,0.07,TINTE)
	_q(x,0.96,z,b-0.10,0.032,0.019,"fff1ca")
	_q(x,1.035,z,b-0.10,0.064,0.019,TINTE)
	for i in 7:
		_q(x+(i-3)*(b-0.2)/7,1.14,z,0.055,0.055,0.019,MESSING if i%2==0 else PUTZ,false,Basis(Vector3.BACK,PI/4))


func _eingang() -> void:
	for s in [-1,1]:
		_fenster(self,s*1.98,0.064,1.56)
		_form(Vector3(s*1.98,1.22,0.064),Vector3(1.56,2.44,0.083))
	_q(0,2.57,0.112,5.61,0.26,0.28,TINTE,true)
	_q(0,2.51,0.26,5.6,0.016,0.017,MESSING)
	_q(0,0.006,0.18,2.42,0.012,0.16,"9f876b")
	_buendeln(self,"Eingangsrahmen")
	for s in [-1,1]:
		var fluegel := AnimatableBody3D.new()
		fluegel.name = "Rechter Flügel" if s > 0 else "Linker Flügel"
		fluegel.position = Vector3(s*0.60,0,SCHWELLE)
		fluegel.sync_to_physics = false
		add_child(fluegel)
		_fenster(fluegel,0,0,1.20)
		_form(Vector3(0,1.22,0),Vector3(1.20,2.44,0.07),Basis.IDENTITY,fluegel)
		_buendeln(fluegel,"Rahmen")
		_fluegel.append(fluegel)


func _ausbau() -> void:
	# Garderobe links im Flur, die untere Reihe ist offen für Schuhe.
	_q(-3.52,1.10,-4.05,3.83,2.18,0.44,EICHE,true)
	_q(-3.52,1.21,-3.82,3.68,1.70,0.038,"76533c")
	for i in 9:
		var x := -5.36+0.46*i
		_q(x,1.06,-3.68,0.041,2.10,0.37,"ce9359")
		if i == 8:
			break
		_q(x+0.23,1.67,-3.75,0.032,0.11,0.13,MESSING)
		_q(x+0.23,0.23,-3.73,0.41,0.20,0.18,["274951","ae6339","d68a36","417e72"][i%4])
		_q(x+0.23,0.25,-3.63,0.12,0.04,0.015,PUTZ)
		if i in [1,3,4,7]:
			var ton: String = ["385886","af4634","418177","d59a2c"][i%4]
			_q(x+0.23,1.21,-3.69,0.299,0.84,0.135,ton)
			_q(x+0.23,1.21,-3.615,0.012,0.84,0.021,"f0d7b5")
			for s in [-1,1]:
				_q(x+0.23+0.15*s,1.30,-3.67,0.084,0.61,0.12,ton,false,Basis(Vector3.BACK,0.08*s))
				_q(x+0.23+0.063*s,1.57,-3.596,0.086,0.16,0.03,ton,false,Basis(Vector3.BACK,-0.47*s))
	_q(-3.52,0.43,-3.58,3.89,0.085,0.65,"dbab75",true)
	_q(-3.52,2.12,-3.66,3.89,0.08,0.49,"dca366")
	_q(-3.52,2.40,-4.16,2.41,0.34,0.11,TINTE)
	_schrift("Garderoben",Vector3(-3.52,2.4,-4.09),0.205)
	# Die Ausstellung zur Klasse zeigt am Brett handgefertigte Ortsansichten.
	_q(3.54,1.89,-4.23,3.59,1.36,0.105,"754630")
	_q(3.54,1.89,-4.17,3.46,1.22,0.023,"b1845a")
	_q(3.54,2.32,-4.139,3.40,0.29,0.053,TINTE)
	_schrift("Landsberg am Lech",Vector3(3.54,2.32,-4.102),0.174)
	for i in 5:
		var x := 2.26+0.64*i
		_q(x,1.74,-4.143,0.544,0.70,0.012,"f4ebd0")
		_q(x,1.81,-4.13,0.49,0.46,0.01,["9bcad2","ffda84","86bba6","dd8657","82bcc9"][i])
		_q(x,1.62,-4.115,0.49,0.085,0.01,"4484a3")
		for j in 3:
			var h := 0.110+0.06*((i+j)%3)
			var dx := x+0.142*(j-1)
			_q(dx,1.66+h/2,-4.108,0.126,h,0.016,["ebce85","d8997f","edf0d8"][j])
			_q(dx,1.66+h,-4.096,0.095,0.095,0.013,"9d4534",false,Basis(Vector3.BACK,PI/4))
			_q(dx,1.71,-4.094,0.03,0.06,0.014,TINTE)
		_q(x,2.057,-4.105,0.04,0.04,0.053,"a3381e")
		_q(x,1.50,-4.131,0.25,0.016,0.012,"866347")
	_q(3.55,0.45,-3.925,3.3,0.084,0.50,EICHE,true)
	for x in [2.14,3.55,4.96]:
		_q(x,0.205,-3.925,0.09,0.41,0.49,TINTE,true)


# Terrazzo mit abgesetzter Bordüre, Eingangsmatte und diagonalem Fliesenband.
const BELAG := """
shader_type spatial;
uniform sampler2D korn : filter_linear_mipmap,repeat_enable;
instance uniform float mitte;
instance uniform float seite;
varying vec2 ort;
void vertex() {
	ort = VERTEX.xz+vec2(seite,mitte);
}
void fragment() {
	bool hofweg = ort.y>3.539;
	vec2 feld = hofweg ? ort*vec2(4.,8.) : ort*2.0;
	if (hofweg) feld.x+=0.5*mod(floor(feld.y),2.0);
	vec2 rand = abs(fract(feld)-0.5);
	vec2 naht = smoothstep(vec2(0.494)-fwidth(feld)*0.45,vec2(0.495)+fwidth(feld)*0.45,rand);
	float muster = texture(korn,ort*1.5).r;
	float kornwert = texture(korn,ort*4.8).g;
	vec3 ton = ort.y>0.3 ? vec3(0.435,0.375,0.306) : vec3(0.62,0.51,0.37);
	if (hofweg) {
		float geflammt = fract(sin(dot(floor(feld),vec2(142.14,361.26)))*512.456);
		ton = abs(ort.x)>1.42 ? vec3(0.202,0.173,0.142) : vec3(0.394,0.267,0.177);
		ton *= 0.82+0.32*geflammt;
	}
	float band = abs(abs(ort.x)-1.75);
	if (band<0.25 && ort.y<0.0) {
		ton = vec3(0.055,0.191,0.174);
		if (rand.x+rand.y<0.36) ton = vec3(0.74,0.448,0.133);
	}
	float kante = abs(abs(ort.x)-1.43);
	if (kante<0.031 && ort.y<0.) ton=vec3(0.20,0.071,0.044);
	ton *= (0.67+0.30*muster+0.42*kornwert)*(1.0-0.56*max(naht.x,naht.y));
	vec2 matte = abs(ort - vec2(0.0,-0.96)) - vec2(1.36,0.885);
	float dist = max(matte.x,matte.y);
	float weich = max(fwidth(dist)*0.65,0.002);
	float rillen = cos(ort.y*280.0)*(1.0-smoothstep(0.003,0.014,fwidth(ort.y)));
	ton = mix(vec3(0.37,0.31,0.23),ton,smoothstep(0.025-weich,0.025+weich,dist));
	ALBEDO = mix(vec3(0.064,0.078,0.075)*(0.79+0.27*rillen+0.36*muster),ton,smoothstep(-weich,weich,dist));
	ROUGHNESS = mix(0.86,0.50+0.24*muster,smoothstep(0.0,0.05,dist));
	SPECULAR = 0.28;
}
"""
