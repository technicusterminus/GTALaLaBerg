extends Node3D
## Spielfiguren in Platzkoordinaten. Die MPFB-Körper und die Laufbibliothek
## stammen aus dem Projekt. Auf den Spieltakt folgt die Armhaltung zum Ball.
const MODELLE := [0, 12, 9, 1]
const MASS := [1.035, 0.96, 1.14, 1.13]
const NUMMERN := [7, 3, 8, 5]
const TEAM := [Color("14b5b4"), Color("ff792b")]
var figur: Figur
var _sk: Skeleton3D
var _arme: Array[PackedInt32Array] = []
var _fuesse := PackedInt32Array()
var _becken := -1
var _brust := -1
var _seite := 0.0
var _griff: Array[Vector3] = []
var _gewicht := Vector2.ZERO
var _ist_da := false


func baue(i: int) -> void:
	if figur != null or i < 0 or i >= MODELLE.size():
		return
	figur = Figur.mensch(MODELLE[i])
	if figur == null:
		push_error("Das Spielermodell für Streetball fehlt.")
		return
	add_child(figur)
	figur.statur = Vector3.ONE * float(MASS[i])
	figur.passe_an()
	_trikot(i)
	# Die Uhr des Matches bewegt das Skelett, auch wenn die Stadt pausiert.
	if figur._anim != null:
		figur._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		figur._anim.advance(0)
	if not figur.echt:
		return
	var skelette := figur.find_children("*", "Skeleton3D", true, false)
	if skelette.is_empty():
		return
	_sk = skelette[0] as Skeleton3D
	_becken = _sk.find_bone("pelvis")
	_brust = _sk.find_bone("spine_03")
	for seite: String in ["_l", "_r"]:
		var arm := PackedInt32Array()
		for knochen: String in ["upperarm", "lowerarm", "hand"]:
			arm.append(_sk.find_bone(knochen + seite))
		_arme.append(arm)
		_griff.append(Vector3.ZERO)
		for teil: String in ["foot", "ball"]:
			var n := _sk.find_bone(teil + seite)
			if n >= 0:
				_fuesse.append(n)


func stelle(a, ball: Vector3, hat_ball: bool, delta: float) -> void:
	position = a.ort
	var blick: Vector3 = a.blick
	if blick.length_squared() > 0.0001:
		rotation.y = atan2(-blick.x, -blick.z)
	if figur == null or figur._anim == null or (delta <= 0.0 and _ist_da):
		return
	var zustand: String = a.aktion
	var v: Vector3 = a.tempo
	var tempo := v.length()
	var phase := clampf(a.zeit / a.dauer, 0.0, 1.0) if a.dauer > 0.0 else 0.0
	var sprung := zustand in ["sprung", "block", "wurf", "rebound"]
	if sprung and figur.echt:
		figur.spiele("Jump", 1.0)
	elif tempo > 2.05:
		figur.spiele("Run", clampf(tempo/3.65, 0.76, 1.5))
	elif tempo > 0.24:
		figur.spiele("Walk", clampf(tempo/1.49, 0.43, 1.35))
	else:
		figur.spiele("Idle")
	figur._anim.advance(maxf(delta, 0.0))
	if _sk == null:
		return
	# Nur die lokale Körpergröße korrigieren. Der Sprung liegt bereits
	# in a.ort. So schweben die kleineren Modelle nicht über der Linie.
	_sohle()
	var spieler_zu_rig := _sk.global_transform.affine_inverse() * global_transform
	var lokal: Vector3 = basis.inverse() * (ball-position)
	var schwenk := 0.0
	if zustand in ["crossover", "dribbling", "irritiert"]:
		schwenk = sin(PI*phase) * (-0.23 if zustand == "irritiert" else 0.16) * signf(a.hand)
	_seite = lerpf(_seite, schwenk, 1.0-exp(-17.0*delta))
	if _brust >= 0:
		var brust := _sk.get_bone_global_pose(_brust)
		var neigung := -0.13 if zustand in ["steal", "crossover", "dribbling"] else -0.045
		var schulter := spieler_zu_rig.basis.orthonormalized()
		brust.basis = schulter * Basis.from_euler(Vector3(neigung,0,_seite)) * schulter.transposed() * brust.basis
		_drehe(_brust,brust.basis)
	for i in 2:
		var seite := -1.0 if i == 0 else 1.0
		var ziel := Vector3(seite*0.52, 1.21, -0.29)
		var anteil := clampf(1.0-tempo*0.23, 0.08, 0.95)
		if zustand in ["block", "rebound", "sprung"]:
			ziel = Vector3(seite*0.33, 1.43+0.69*sin(PI*phase), -0.26)
			anteil = 1.0
		elif zustand == "steal":
			var sucht := (lokal.x >= 0.0) == (i == 1)
			if sucht:
				ziel = Vector3(clampf(lokal.x,-0.36,0.36), clampf(lokal.y,0.81,1.56), -0.7)
				anteil = sin(PI*clampf(phase*1.4,0.0,1.0))
		elif zustand == "irritiert":
			ziel = Vector3(seite*0.62, 1.27+0.16*sin(phase*TAU), 0.12)
			anteil = 0.93
		elif zustand in ["pass", "passen"]:
			ziel = Vector3(seite*0.14, 1.31, -0.33-0.44*sin(PI*phase))
			anteil = 1.0
		elif zustand == "wurf":
			ziel = Vector3(seite*0.14, 2.07-0.42*phase*phase, -0.40)
			anteil = 1.0-smoothstep(0.59,1.0,phase)
		elif hat_ball:
			if zustand in ["laden", "finte"]:
				ziel = lokal + Vector3(seite*0.149,-0.052,0.068)
				anteil = 1.0
			else:
				# Sobald der Ball bei einer Finte die Körpermitte passiert,
				# löst sich die abgebende Hand. Die andere nimmt ihn auf.
				var aktiv := smoothstep(-0.15,0.12,lokal.x*seite)
				var hand := Vector3(lokal.x, maxf(0.77,lokal.y+0.155), lokal.z+0.046)
				ziel = Vector3(seite*0.42, 1.07, -0.26).lerp(hand, aktiv)
				anteil = lerpf(0.49,1.0,aktiv)
		var ausgleich := 1.0-exp(-32.0*delta) if _ist_da else 1.0
		_griff[i] = _griff[i].lerp(ziel,ausgleich)
		_gewicht[i] = lerpf(_gewicht[i],anteil,ausgleich)
		_arm(_arme[i], spieler_zu_rig, _griff[i], seite, _gewicht[i], zustand)
	_ist_da = true


func _sohle() -> void:
	if _becken < 0 or _fuesse.is_empty():
		return
	var hoehe := INF
	for n in _fuesse:
		hoehe = minf(hoehe, _sk.get_bone_global_pose(n).origin.y - _sk.get_bone_global_rest(n).origin.y)
	var huefte := _sk.get_bone_pose_position(_becken)
	huefte.y += clampf(0.008-hoehe,-0.35,0.30)
	_sk.set_bone_pose_position(_becken,huefte)


## Die Animation liefert Drehungen, aber keine neuen Skalierungen der Arme.
## Eine globale Pose zurückzuschreiben würde Rundungsfehler der Eltern auf die
## Kinder übertragen und im nächsten Bild als neue Knochengröße übernehmen.
func _drehe(nr: int, ausrichtung: Basis) -> void:
	var eltern := _sk.get_bone_parent(nr)
	var lokal := _sk.get_bone_global_pose(eltern).basis.orthonormalized().transposed() * ausrichtung
	_sk.set_bone_pose_rotation(nr,lokal.orthonormalized().get_rotation_quaternion().normalized())


## Zwei feste Glieder pro Arm. Der Ellbogen folgt einer seitlichen
## Führung, die Knochenlängen und der Schulteransatz bleiben erhalten.
func _arm(k: PackedInt32Array, rig: Transform3D, griff: Vector3, seite: float, gewicht: float, aktion: String) -> void:
	if k.has(-1) or gewicht <= 0.001:
		return
	var oben := _sk.get_bone_global_pose(k[0])
	var mitte := _sk.get_bone_global_pose(k[1])
	var hand := _sk.get_bone_global_pose(k[2])
	var laenge := oben.origin.distance_to(mitte.origin)
	var kurz := mitte.origin.distance_to(hand.origin)
	var abstand: Vector3 = (rig*griff) - oben.origin
	if abstand.length_squared() < 0.0001 or minf(laenge,kurz) < 0.005:
		return
	var vor := abstand.normalized()
	var dist := clampf(abstand.length(), absf(laenge-kurz)+0.01, laenge+kurz-0.002)
	var projektion := (dist*dist + laenge*laenge - kurz*kurz)/(2.0*dist)
	var neben := sqrt(maxf(0,laenge*laenge-projektion*projektion))
	var fuehrung := (rig.basis*Vector3(seite*0.58,-0.86,0.53)).slide(vor)
	if fuehrung.length_squared() < 0.001:
		fuehrung = Vector3.RIGHT.slide(vor)
	var ellbogen := vor*projektion + fuehrung.normalized()*neben
	var unterarm := vor*dist - ellbogen
	var drehen := Quaternion((mitte.origin-oben.origin).normalized(),ellbogen.normalized())
	oben.basis = Basis(Quaternion.IDENTITY.slerp(drehen,gewicht))*oben.basis
	_drehe(k[0],oben.basis)
	mitte = _sk.get_bone_global_pose(k[1])
	hand = _sk.get_bone_global_pose(k[2])
	drehen = Quaternion((hand.origin-mitte.origin).normalized(),unterarm.normalized())
	mitte.basis = Basis(Quaternion.IDENTITY.slerp(drehen,gewicht))*mitte.basis
	_drehe(k[1],mitte.basis)
	hand = _sk.get_bone_global_pose(k[2])
	var finger := Vector3(0, -0.34, -1.0)
	if aktion in ["block","rebound","laden","finte"]:
		finger = Vector3(-seite*0.28, 1.0, -0.38)
	drehen = Quaternion(hand.basis.y.normalized(), (rig.basis*finger).normalized())
	hand.basis = Basis(Quaternion.IDENTITY.slerp(drehen,gewicht*0.84))*hand.basis
	_drehe(k[2],hand.basis)


# Die Nummern laufen über einen zweiten UV-Satz auf der bestehenden
# Kleidung. So bleibt der Aufdruck beim Drehen und Springen am Stoff.
func _trikot(i: int) -> void:
	var basis: Color = TEAM[i%2]
	var hoehe: float = [1.315,1.44,1.14,1.13][i]
	for teil: MeshInstance3D in figur.find_children("*","MeshInstance3D",true,false):
		var alt := teil.mesh as ArrayMesh
		if alt == null or alt.get_surface_count() != 1 or alt.get_blend_shape_count() != 0:
			continue
		var stoff := teil.get_active_material(0) as BaseMaterial3D
		if stoff == null or not stoff.resource_name.contains("suit"):
			continue
		var daten := alt.surface_get_arrays(0)
		var punkte: PackedVector3Array = daten[Mesh.ARRAY_VERTEX]
		var uv := PackedVector2Array()
		var farben := PackedColorArray()
		uv.resize(punkte.size())
		farben.resize(punkte.size())
		for j in punkte.size():
			var v := punkte[j]
			uv[j] = Vector2(v.x,v.y-hoehe)
			farben[j] = Color(1.0 if v.z > 0.02 else 0.0,0.0,0.0)
		daten[Mesh.ARRAY_TEX_UV2] = uv
		daten[Mesh.ARRAY_COLOR] = farben
		var flags := alt.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var neu := ArrayMesh.new()
		neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten,[],{},flags)
		var aufdruck := ShaderMaterial.new()
		aufdruck.shader = Shader.new()
		aufdruck.shader.code = STOFF
		aufdruck.set_shader_parameter("team",basis)
		aufdruck.set_shader_parameter("nummer",NUMMERN[i])
		aufdruck.set_shader_parameter("faser",stoff.albedo_texture)
		neu.surface_set_material(0,aufdruck)
		teil.mesh = neu
		teil.set_surface_override_material(0,aufdruck)


const STOFF := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 team : source_color;
uniform int nummer;
uniform sampler2D faser : source_color, filter_linear_mipmap;

float balken(vec2 p, vec2 mitte, vec2 halb) {
	vec2 d = abs(p-mitte)-halb;
	float b = max(d.x,d.y);
	float weich = max(0.0015, fwidth(b)*0.63);
	return 1.0-smoothstep(-weich,weich,b);
}

void fragment() {
	vec2 p = UV2;
	p.x *= COLOR.r>0.5 ? 1.0 : -1.0;
	float gewebe = dot(texture(faser,UV).rgb,vec3(0.25,0.60,0.15));
	vec3 farbe = mix(vec3(0.022,0.043,0.072), team.rgb, smoothstep(-0.334,-0.318,p.y));
	float naht = 1.0 - smoothstep(0.002,0.007,abs(p.y+0.29));
	float seite = smoothstep(0.125,0.178,abs(p.x))*(1.0-smoothstep(0.18,0.205,abs(p.x)));
	farbe = mix(farbe,vec3(0.92),0.58*naht+0.27*seite);
	// Einfarbige, kantige Sportziffern auf Brust und Rücken.
	float strich = balken(p,vec2(0,0.081),vec2(0.055,0.014));
	if (nummer!=7) {
		strich = max(strich,balken(p,vec2(0,0),vec2(0.055,0.013)));
		strich = max(strich,balken(p,vec2(0,-0.081),vec2(0.055,0.014)));
	}
	if (nummer!=5) strich = max(strich,balken(p,vec2(0.041,0.04),vec2(0.014,0.044)));
	if (nummer==8 || nummer==5) strich = max(strich,balken(p,vec2(-0.041,0.04),vec2(0.014,0.044)));
	if (nummer==8) strich = max(strich,balken(p,vec2(-0.041,-0.04),vec2(0.014,0.044)));
	strich = max(strich,balken(p,vec2(0.041,-0.04),vec2(0.014,0.044)));
	ALBEDO = mix(farbe,vec3(0.96,0.94,0.86),strich)*(0.78+gewebe*0.37);
	ROUGHNESS = 0.91;
}
"""
