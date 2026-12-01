class_name HauptplatzLeben
extends Node3D
## Kreuzende Wege zwischen Rathaus, Läden, Brunnen und den Gassen.

const RUFWEITE := 3.2
const WEGE := [
	[Vector2(-33.4, 41.0), Vector2(-30.2, 13.2), Vector2(-32.1, -9.7), Vector2(-34.5, -22.4)],
	[Vector2(-33.5, -45.1), Vector2(-32.9, -27.7), Vector2(-30.4, -15.4), Vector2(-29.4, -9.2)],
	[Vector2(-29.3, -14.8), Vector2(-29.6, -25.1), Vector2(-26.8, -35.7), Vector2(-21.6, -48.5)],
	[Vector2(-29.0, -38.7), Vector2(-14.4, -32.5), Vector2(-4.9, -17.4), Vector2(-5.1, -11.1)],
	[Vector2(-7.8, -14.9), Vector2(0.9, -13.9), Vector2(14.6, -12.6), Vector2(32.6, -17.2)],
	[Vector2(33.6, -19.5), Vector2(18.1, -18.0), Vector2(6.8, -17.1), Vector2(-2.8, -19.1)],
	[Vector2(-10.7, 24.2), Vector2(-12.6, 14.6), Vector2(-10.9, -2.6), Vector2(-4.4, -13.0)],
	[Vector2(25.5, -8.5), Vector2(12.2, -7.6), Vector2(4.8, -11.2), Vector2(-15.8, -24.2)],
	[Vector2(-15.2, -48.8), Vector2(-4.6, -45.3), Vector2(10.2, -39.2), Vector2(21.8, -33.5)],
	[Vector2(19.1, -31.8), Vector2(25.2, -27.0), Vector2(30.6, -22.3), Vector2(38.3, -19.4)],
	[Vector2(-24.0, -2.8), Vector2(-25.5, -4.8), Vector2(-25.3, -9.5), Vector2(-23.6, -14.1)],
	[Vector2(-23.3, -13.8), Vector2(-22.5, -10.7), Vector2(-21.8, -7.1), Vector2(-22.1, -3.4)],
]
const PLAUDEREIEN := [
	["Servus! Hast du den Brunnen schon gesehen?", "Ja. Von hier sieht man die Figur oben am besten."],
	["Draußen ist noch ein Tisch frei.", "Gut, dann trinken wir hier noch einen Kaffee."],
	["Wartest du auch auf jemanden?", "Ja, wir treffen uns gleich beim Rathaus."],
	["Gehen wir noch zum Lech runter?", "Gerne, am Wasser ist es jetzt angenehm."],
	["Schau mal, der Laden da hat wieder offen.", "Komm, wir schauen kurz ins Schaufenster."],
	["Hab ich dich gestern am Markt gesehen?", "Ja, ich war mit dem Rad unterwegs."],
]

var platz: Platz
var spieler: Spieler
var karte: Karte
var laeden: Laeden
var fokus: Node3D
var _hinweis := Label3D.new()
var _gestellt := false
var _takt := 0.0
var _ruhe := 0.0
var _auswahl := 0
var _ansprache := 0


func _ready() -> void:
	_hinweis.text = "E  Ansprechen"
	_hinweis.name = "Ansprechen"
	_hinweis.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hinweis.font_size = 40
	_hinweis.pixel_size = 0.0038
	_hinweis.outline_size = 9
	_hinweis.modulate = Color("#f7e9b9")
	_hinweis.hide()
	add_child(_hinweis)


func _physics_process(delta: float) -> void:
	_takt -= delta
	_ruhe -= delta
	var kamera := get_viewport().get_camera_3d()
	if kamera == null or not _am_platz(kamera.global_position, 28.0):
		_hinweis.hide()
		return
	if _takt > 0.0 or not platz._fertig:
		return
	_takt = 0.32
	if not _gestellt:
		_stelle_gassenbesucher()
	var nahe := _nahe_passanten(kamera.global_position, 30.0)
	var ziel := _ansprechziel(nahe)
	_hinweis.visible = ziel != null
	if ziel != null:
		_hinweis.global_position = ziel.global_position + Vector3.UP * 2.15
	if _ruhe <= 0.0:
		_ruhe = 2.1
		if _paar(nahe):
			_ruhe = 5.7


func spreche_an() -> bool:
	if not is_instance_valid(spieler) or not _am_platz(spieler.global_position, 1.0):
		return false
	var ziel := _ansprechziel(_nahe_passanten(spieler.global_position, RUFWEITE))
	if ziel == null:
		return false
	_hinweis.hide()
	var antwort := _lokale_antwort(ziel.global_position)
	ziel.begegne(spieler, "Servus!", 5.0, "Wave")
	get_tree().create_timer(0.95, false).timeout.connect(_spielantwort.bind(ziel, antwort))
	return true


func _spielantwort(ziel: Passant, antwort: String) -> void:
	if is_instance_valid(ziel) and ziel.im_gespraech():
		if _kann_ansprechen():
			ziel.begegne(spieler, antwort, 3.3, "Reden")
		else:
			ziel.gespraech_beenden()


func _kann_ansprechen() -> bool:
	return fokus == spieler and is_instance_valid(spieler) and spieler.kann_interagieren() \
			and not karte.menue_offen and not karte.voll and laeden.offen < 0


func _ansprechziel(nahe: Array[Passant]) -> Passant:
	if not _kann_ansprechen():
		return null
	var kamera := get_viewport().get_camera_3d()
	if kamera == null:
		return null
	var blick := -kamera.global_basis.z
	blick.y = 0.0
	blick = blick.normalized()
	var beste := 0.0
	var ziel: Passant
	for p in nahe:
		var d := p.global_position - spieler.global_position
		if d.length() > RUFWEITE or d.length() < 0.45 or absf(d.y) > 0.92:
			continue
		var winkel := blick.dot(d.normalized())
		var wert := winkel - d.length() * 0.13
		if winkel > 0.40 and wert > beste and _in_sicht(spieler, p):
			beste = wert
			ziel = p
	return ziel


func _paar(nahe: Array[Passant]) -> bool:
	for i in nahe.size():
		var a := nahe[i]
		for j in range(i + 1, nahe.size()):
			var b := nahe[j]
			var d := b.global_position - a.global_position
			if absf(d.y) > 0.66 or d.length_squared() < 1.15 or d.length_squared() > 2.52 ** 2:
				continue
			if a.weg.richtung == b.weg.richtung and a.weg.blick.dot(b.weg.blick) > 0.78:
				continue
			if not _in_sicht(a, b):
				continue
			var satz: Array = PLAUDEREIEN[_auswahl % PLAUDEREIEN.size()]
			_auswahl += 1
			a.begegne(b, satz[0], 5.0, "Reden")
			b.begegne(a, "", 5.0, "Idle")
			get_tree().create_timer(2.05, false).timeout.connect(_antwort.bind(a, b, satz[1]))
			return true
	return false


func _antwort(a: Passant, b: Passant, satz: String) -> void:
	if is_instance_valid(a) and is_instance_valid(b) and a.im_gespraech() and b.im_gespraech():
		a.begegne(b, "", 2.55, "Idle")
		b.begegne(a, satz, 2.55, "Reden")


func _in_sicht(a: PhysicsBody3D, b: PhysicsBody3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a.global_position + Vector3.UP * 1.40,
			b.global_position + Vector3.UP * 1.36, 1, [a.get_rid(), b.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _nahe_passanten(ort: Vector3, umkreis: float) -> Array[Passant]:
	var nahe: Array[Passant] = []
	for p: Passant in get_tree().get_nodes_in_group("passanten"):
		if p.global_position.distance_squared_to(ort) <= umkreis * umkreis \
				and _am_platz(p.global_position) and p.ist_gespraechsbereit():
			nahe.append(p)
	return nahe


func _am_platz(p: Vector3, saum := 0.0) -> bool:
	return p.x >= -42.0 - saum and p.x <= 47.0 + saum and p.z >= -57.0 - saum and p.z <= 56.0 + saum \
			and p.z <= 20.5 - p.x * 0.91 + saum and p.z >= -48.5 + p.x * 0.41 - saum


func _lokale_antwort(ort: Vector3) -> String:
	var tipps := [
		"Die Tourist-Information findest du unten im Rathaus, unter den großen Bögen.",
		"Das ist der Marienbrunnen. Am Brunnenrand trifft man sich hier.",
		"Der Schmalzturm steht am oberen Ende vom Hauptplatz.",
	]
	var i := 0 if ort.x < -26.0 else (2 if ort.x > 18.0 else 1)
	_ansprache += 1
	if _ansprache % 3 == 2:
		return "Schön, dass du da bist. Ich geh gleich noch zu den Läden rüber."
	if _ansprache % 3 == 0:
		return "Am Rand vom Platz findest du meistens noch einen Platz für einen Kaffee."
	return tipps[i]


func _stelle_gassenbesucher() -> void:
	_gestellt = true
	for i in WEGE.size():
		var route := PackedVector3Array()
		for p: Vector2 in WEGE[i]:
			var y := platz.boden(p)
			if not is_nan(y):
				route.append(Vector3(p.x, y + 0.035, p.y))
		if route.size() < 2:
			continue
		var passant := Passant.new()
		passant.name = "HauptplatzPassant%02d" % i
		passant.tempo_ms = 0.97 + (i * 3 % 7) * 0.087
		passant.halt_am_ziel = Vector2(2.0 + i % 4, 4.0 + i % 5)
		passant.farbe = 120 + i
		passant.weg.setze(route, false)
		passant.weg.bewege(float(i % 4) * 1.25)
		add_child(passant)
