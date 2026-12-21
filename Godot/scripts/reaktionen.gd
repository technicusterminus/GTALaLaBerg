extends Node
## Reaktionen der Passanten auf den Spieler (Paket 5), Autoload "Reaktionen".
## Je Takt nur die Passanten in der Naehe des Spielers (die Liste wird ueber acht Takte verteilt
## erneuert): wer im Visier steht, hebt die Haende; wer im Lauf angerempelt wird, stolpert und
## schimpft, im Gehen weicht er aus und sagt etwas; wer nah daneben steht, schaut hin.
## Gewalt (gewalt()) laesst Zeugen in der Naehe fliehen.

const NAH := 30.0              ## nur so weit um den Spieler wird ueberhaupt gerechnet
const DICHT := 10.5            ## so nah wird jeden Takt auf Rempler und Blick geprueft
const SCHEIBEN := 32           ## die Umkreissuche verteilt sich auf so viele Takte (gut 0,5 s)
const VISIER := 25.0           ## so weit wirkt eine vorgehaltene Waffe
const VISIER_WINKEL := 6.0     ## Grad um die Bildmitte, dazu die halbe Koerperbreite
const REMPEL := 0.85           ## Abstand Spieler-Passant, ab dem es ein Rempler ist
const REMPEL_LAUF := 6.0       ## m/s: im Rennen umgerannt (Stolpern), im Gehen (4,5 m/s) gestreift
const BLICK := 4.0             ## so nah schaut man den Spieler an
const ZEUGE := 15.0            ## so weit sieht man eine Schlaegerei und flieht

const SPRUECHE := {
	"bedroht": ["Nicht schießen!", "Bitte, ich hab Familie!", "Ganz ruhig, ganz ruhig …",
		"Nehmen Sie, was Sie wollen!", "Ich tu doch nichts!", "Hilfe! Der hat 'ne Waffe!",
		"Nein, nein, nein …", "Um Himmels willen!"],
	"rempeln": ["Pass doch auf, du Depp!", "Spinnst du?", "Hey! Geht's noch?",
		"Mann, schau halt, wo du hinläufst!", "Au! Rüpel!", "Hast du keine Augen im Kopf?",
		"Bist du narrisch?", "Ja, sauber …"],
	"rempeln_leicht": ["Hoppla.", "Vorsicht!", "Tschuldigung …", "Na hallo?",
		"Langsam, langsam.", "Darf ich mal?", "Oha.", "Jetzt aber."],
	"zeuge": ["Hilfe! Polizei!", "Der schlägt den tot!", "Weg hier!", "Ruft doch wer die Polizei!",
		"Oh Gott!", "Lass ihn in Ruhe!", "Da wird einer verprügelt!", "Schnell weg!"],
}

var _alle: Array = []          ## alle Passanten, alle 2 s neu aus der Gruppe
var _alle_takt := 0
var _naehe: Array = []         ## Passanten im Umkreis NAH, ueber acht Takte erneuert
var _neu: Array = []
var _dicht: Array = []         ## Passanten im Umkreis DICHT
var _neu_dicht: Array = []
var _scheibe := 0
var _letzter := {}             ## Spruchart -> zuletzt gesagter Index
var _kosten := 0.0
var _spitze := 0.0


func spruch(art: String, samen: int = -1) -> String:
	var liste: Array = SPRUECHE.get(art, [""])
	var i := posmod(samen, liste.size()) if samen >= 0 else randi() % liste.size()
	# Nie zweimal hintereinander derselbe Satz.
	if liste.size() > 1 and i == int(_letzter.get(art, -1)):
		i = (i + 1) % liste.size()
	_letzter[art] = i
	return liste[i]


func kosten_us() -> float:
	return _kosten


func spitze_us() -> float:
	return _spitze


var _welt: Node


func _spieler() -> Node3D:
	# Die Welt einmal suchen; "in"/get() je Takt gehen ueber die ganze Eigenschaftsliste.
	if _welt == null or not is_instance_valid(_welt) or not _welt.is_inside_tree():
		_welt = null
		var w := get_tree().current_scene
		if w == null or not w.has_method("_aussteigen"):
			return null
		_welt = w
	var s = _welt.spieler
	if s == null or not is_instance_valid(s):
		return null
	# Im Wagen reagiert niemand auf den Fussgaenger.
	if _welt.aktuelles_auto != null:
		return null
	return s


func _ist_passant(n: Node) -> bool:
	return n.has_method("bedrohe")


func _physics_process(_delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var s := _spieler()
	if s == null:
		_naehe.clear()
		_dicht.clear()
		_messe(t0)
		return
	var ort := s.global_position
	# Liste aller Passanten selten holen (alle 10 s), die Naehe in acht Scheiben erneuern:
	# _naehe bis NAH (fuer das Visier), _dicht bis DICHT (Rempeln, Blick) - nur diese jeden Takt.
	_alle_takt -= 1
	if _alle_takt <= 0 or _alle.is_empty():
		_alle_takt = 600
		_alle = get_tree().get_nodes_in_group("passanten")
	if not _alle.is_empty():
		var n := _alle.size()
		var von := _scheibe * n / SCHEIBEN
		var bis := (_scheibe + 1) * n / SCHEIBEN
		var nah2 := NAH * NAH
		var dicht2 := DICHT * DICHT
		for k in range(von, bis):
			var p = _alle[k]
			if not is_instance_valid(p):
				continue
			var d2: float = p.global_position.distance_squared_to(ort)
			if d2 < nah2 and p.has_method("bedrohe"):
				_neu.append(p)
				if d2 < dicht2:
					_neu_dicht.append(p)
		_scheibe += 1
		if _scheibe >= SCHEIBEN:
			_scheibe = 0
			_naehe = _neu
			_dicht = _neu_dicht
			_neu = []
			_neu_dicht = []
	var v: Vector3 = s.velocity
	var tempo := Vector2(v.x, v.z).length()
	var naechster = null
	var naechst := BLICK
	# Visier: Bildmitte der Kamera, nur wenn der Spieler im Anschlag ist.
	if s._zielt() and not _naehe.is_empty():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var auge := cam.global_position
			var blick := -cam.global_basis.z
			for p in _naehe:
				if not is_instance_valid(p) or p.ist_ausgeschaltet():
					continue
				var d: Vector3 = p.global_position - ort
				if absf(d.y) > 2.0 or Vector2(d.x, d.z).length_squared() > VISIER * VISIER:
					continue
				var brust: Vector3 = p.global_position + Vector3(0, 1.3, 0) - auge
				var l := brust.length()
				if l > 0.5 and rad_to_deg(blick.angle_to(brust)) < VISIER_WINKEL + rad_to_deg(atan2(0.3, l)) and _frei(auge, p, s):
					p.bedrohe(s)
	for p in _dicht:
		if not is_instance_valid(p) or p.ist_ausgeschaltet() or p.ist_bedroht():
			continue
		var d: Vector3 = p.global_position - ort
		if absf(d.y) > 2.0:
			continue
		var flach := Vector2(d.x, d.z).length()
		if flach < REMPEL and tempo > 0.6 and v.dot(Vector3(d.x, 0, d.z)) > 0.0:
			p.angerempelt(v, tempo >= REMPEL_LAUF)
		if flach < naechst and not p.in_panik():
			naechst = flach
			naechster = p
	if naechster != null:
		naechster.schaue_an(s)
	_messe(t0)


## Sichtlinie von der Kamera zum Passanten (Waende verdecken die Bedrohung).
func _frei(auge: Vector3, p: Node3D, s: Node3D) -> bool:
	var raum := p.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(auge, p.global_position + Vector3(0, 1.3, 0), 1)
	q.exclude = [s.get_rid(), p.get_rid()]
	return raum.intersect_ray(q).is_empty()


## Gewalt am Ort ort (Schlag, Sturz): wer es in ZEUGE m sieht, rennt davon und ruft um Hilfe.
func gewalt(ort: Vector3, opfer: Node = null) -> void:
	var quelle: Array = _alle if not _alle.is_empty() else get_tree().get_nodes_in_group("passanten")
	var z2 := ZEUGE * ZEUGE
	var gerufen := false
	for p in quelle:
		if p == opfer or not is_instance_valid(p) or not _ist_passant(p) or p.ist_ausgeschaltet():
			continue
		if p.global_position.distance_squared_to(ort) > z2 or absf(p.global_position.y - ort.y) > 3.0:
			continue
		p.wird_zeuge(ort, "" if gerufen else spruch("zeuge"))
		gerufen = true


func _messe(t0: int) -> void:
	var dt := float(Time.get_ticks_usec() - t0)
	_kosten = lerpf(_kosten, dt, 0.02)
	_spitze = maxf(_spitze * 0.999, dt)
