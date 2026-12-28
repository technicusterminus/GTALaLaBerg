extends Node3D
## Gemeinsame Matchkamera auf der Längsseite. Welt und Platz bleiben geladen.
const Spiel := preload("res://scripts/minispiele/ballspiel.gd")
const Farben := [Color("31e1cd"),Color("ff894c")]
const MODI := ["Du gegen die KI", "Lokales Duell", "Mit KI im Team", "Zu zweit gegen die KI"]
const MENSCHEN := [[0],[0,1],[0],[0,2]]
const STUFEN := ["Leicht","Mittel","Schwer"]
var spiel := Spiel.new()
var kamera := Camera3D.new()
var ball := Node3D.new()
var menschen: Array
var figuren := []
var anzeige
var geraete
var platz
var _ball_alt := Vector3.ZERO
var _blick := Vector3.ZERO
var _abstand := 14.0
var _jubel := 0.0
signal fertig(team: int)


func aufbauen(ort, eingaben, ebene: CanvasLayer, modus: int, schwierig: int) -> bool:
	platz = ort
	global_transform = platz.global_transform
	geraete = eingaben
	menschen = MENSCHEN[modus]
	if not spiel.neu(menschen, 2 if modus >= 2 else 1, schwierig, randi()):
		return false
	var ton := preload("res://scripts/minispiele/platzklang.gd").new()
	add_child(ton)
	spiel.ton.connect(ton.spiele)
	spiel.korb.connect(_punkt)
	for i in spiel.feld.size():
		var person := preload("res://scripts/minispiele/spielerfigur.gd").new()
		add_child(person)
		person.baue(i)
		figuren.append(person)
	_ball_bauen()
	kamera.fov = 43
	kamera.near = 0.12
	kamera.far = 1100
	add_child(kamera)
	_bild(0.0)
	kamera.make_current()
	anzeige = preload("res://scripts/minispiele/anzeige.gd").new()
	ebene.add_child(anzeige)
	anzeige.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anzeige.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anzeige.richte_ein(spiel, kamera, platz, menschen)
	return true


func _punkt(team: int, wert: int) -> void:
	platz.netz(-1 if team == 0 else 1)
	anzeige.punkt(team, wert)
	_jubel = 0.40


func taste(i: int, aktion: String, an: bool) -> void:
	if i < menschen.size():
		spiel.aktion(menschen[i],aktion,an)


func _process(dt: float) -> void:
	if spiel.sieger >= 0:
		return
	for i in menschen.size():
		var nr: int = menschen[i]
		var xy := kamera.unproject_position(to_global(spiel.feld[nr].ort + Vector3.UP))
		var v: Vector2 = geraete.bewegung(i)
		var z: Vector2 = geraete.ziel(i,xy)
		# Aus Blickrichtung der Kamera in die geneigten Platzachsen umrechnen.
		spiel.lenken(nr, _richtung(v), _richtung(z))
	spiel.schritt(minf(dt,0.10))
	_bild(dt)
	if spiel.sieger >= 0:
		fertig.emit(spiel.sieger)


func _richtung(v: Vector2) -> Vector3:
	var quer := kamera.basis.x
	var tief := kamera.basis.z.slide(Vector3.UP).normalized()
	return quer * v.x + tief * v.y


func _bild(dt: float) -> void:
	for i in figuren.size():
		figuren[i].stelle(spiel.feld[i],spiel.ball,spiel.besitz == i,dt)
	_rolle(dt)
	_kamera(dt)


func _rolle(dt: float) -> void:
	var weg := spiel.ball - _ball_alt
	if dt > 0.0 and weg.length_squared() > 0.00001:
		var achse := Vector3.UP.cross(weg)
		if achse.length_squared() > 0.000001:
			ball.quaternion = (Quaternion(achse.normalized(), minf(weg.length() / 0.12,0.52)) * ball.quaternion).normalized()
	_ball_alt = spiel.ball
	ball.position = spiel.ball


func _kamera(dt: float) -> void:
	# Die Projektion aller Füße, Köpfe, des Balles und des Angriffskorbs
	# begrenzt die Vergrößerung. Beim Umschalten nie die Achse wechseln.
	var punkte := PackedVector3Array([spiel.ball])
	var korb := spiel.zielkorb(spiel.angriff())
	punkte.append(korb)
	# Die obere Außenkante des Bretts bleibt bei einem hohen Wurf im Bild.
	punkte.append(Vector3(-0.9,3.98,signf(korb.z)*9.1))
	punkte.append(Vector3(0.9,3.98,signf(korb.z)*9.1))
	for f in spiel.feld:
		punkte.append(f.ort)
		punkte.append(f.ort + Vector3.UP * 2.2)
	var kasten := AABB(punkte[0],Vector3.ZERO)
	for p in punkte: kasten = kasten.expand(p)
	var mitte := kasten.get_center()
	mitte.y = maxf(1.25,mitte.y)
	_blick = _blick.lerp(mitte,1.0 - exp(-dt*5)) if dt > 0.0 else mitte
	# Beim Herauszoomen steiler auf den nahen Rand schauen. Die Sichtlinie
	# bleibt über den Kronen, ohne außerhalb des Spiels Bäume auszublenden.
	var steigung := 0.96 + 0.36 * smoothstep(11.0,18.0,_abstand) + 0.19 * smoothstep(0.0,3.5,-_blick.x)
	var achsen := Basis.looking_at(Vector3(1,-steigung,0.055).normalized())
	var fenster := get_viewport().get_visible_rect().size
	var quer := tan(deg_to_rad(kamera.fov * 0.5))
	var minimum := 9.0
	for p in punkte:
		var lokal := achsen.inverse() * (p - _blick)
		minimum = maxf(minimum, lokal.z + maxf((absf(lokal.x)+0.75) / (quer * fenster.aspect() * 0.91),
				(absf(lokal.y)+0.65) / (quer * 0.72)))
	_jubel = maxf(0.0,_jubel - dt)
	var soll := minimum + 1.45 - sin(PI * _jubel / 0.4) * 0.30
	_abstand = maxf(minimum,lerpf(_abstand,soll,1.0 - exp(-dt * 3.2))) if dt > 0.0 else soll
	kamera.transform = Transform3D(achsen,_blick + achsen.z * _abstand)


func _ball_bauen() -> void:
	add_child(ball)
	var kugel := SphereMesh.new()
	kugel.radius = Spiel.RADIUS
	kugel.height = 2.0 * Spiel.RADIUS
	kugel.radial_segments = 36
	kugel.rings = 18
	var leder := ShaderMaterial.new()
	leder.shader = Shader.new()
	leder.shader.code = LEDER
	kugel.material = leder
	var aussen := MeshInstance3D.new()
	aussen.mesh = kugel
	ball.add_child(aussen)


# Eine einzige Oberfläche vermeidet Flackern zwischen zwei dicht
# übereinanderliegenden Kugeln. Die Fugen folgen der lokalen Drehung.
const LEDER := """
shader_type spatial;
varying vec3 richtung;

void vertex() {
	richtung = VERTEX;
}

void fragment() {
	vec3 n = normalize(richtung);
	float r = max(0.001,dot(n.xz,n.xz));
	float winkel = 0.63+0.19*(n.z*n.z-n.x*n.x)/r;
	float d = min(min(abs(n.x),abs(n.y)),abs(abs(n.y)-sin(winkel)));
	float pixel = max(0.001,length(fwidth(n))*0.36);
	float fuge = (1.0-smoothstep(0.024-pixel,0.024+pixel,d))*min(1.0,0.052/pixel);
	float narbe = sin(n.x*184.0)*sin(n.z*160.0)*sin(n.y*174.0);
	vec3 orange = vec3(0.86,0.173,0.023)*(1.0+0.11*narbe*(1.0-smoothstep(0.008,0.035,pixel)));
	ALBEDO = mix(orange,vec3(0.023,0.011,0.006),fuge);
	ROUGHNESS = mix(0.69,0.92,fuge);
}
"""
