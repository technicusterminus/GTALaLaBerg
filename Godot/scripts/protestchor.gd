extends Node3D
## Drei Mitglieder der Bürgerinitiative. Blickrichtung im Gruppenraum ist +Z.
## Der Stiel folgt der rechten Hand, die freie Hand dirigiert die Rufe.
const MODELLE := [5, 8, 14]
const FARBEN := ["a53324", "154669", "15564c"]
const SPRUECHE := {
	"warten": ["RUHE!", "HUPEN", "PSST!"],
	"treffer": ["BRAVO!", "LAUTER!", "NOCH MAL!"],
	"fehler": ["OHA!", "VERHUPT!", "NOCH MAL!"],
	"sieg": ["ZU LAUT!", "ANZEIGE!", "SCHANDE!"]
}
const ZUSATZ := {
	"warten": ["ABER SOFORT", "FÜR STILLE", "ICH HÖR MICH KAUM"],
	"treffer": ["SO GEHT STILLE", "FÜR DIE RUHE", "ALLE ZUSAMMEN"],
	"fehler": ["TAKTGEFÜHL?", "EINSPRUCH!", "WIR WARTEN"],
	"sieg": ["ZEUGE NR. 1", "WEGEN LÄRMS", "ICH HAB'S GEHÖRT"]
}

var leute: Array[Figur] = []
var plakate: Array[Node3D] = []
var _titel: Array[Label3D] = []
var _zeile: Array[Label3D] = []
var _haltungen: Array = []
var _stoffe := {}
var _zeit := 0.0
var _seit := 0.0
var _modus := "warten"


class Plakathaltung extends "res://scripts/koerpersprache.gd":
	var stiel: Node3D
	var schwung := 0.0
	var winken := 0.0

	func _arm(sk: Skeleton3D, s: String, oben: Vector3, vor: Vector3, w: float) -> void:
		var arm: int = _k["upperarm_" + s]
		var brust: int = _k["spine_03"]
		if arm < 0 or brust < 0:
			return
		var quer := (_global(sk, arm).origin - _global(sk, brust).origin).slide(oben).slide(vor).normalized()
		if s == "l":
			if winken > 0.0:
				super._arm(sk, s, oben, vor, winken)
			return
		_richte(sk, arm, quer * 0.48 + vor * 0.67 + oben * schwung, w)
		_richte(sk, _k["lowerarm_r"], oben + vor * 0.30 - quer * 0.08, w)
		_richte(sk, _k["hand_r"], -quer + vor * 0.32, w)
		var hand: int = _k["hand_r"]
		if hand >= 0:
			var griff := sk.global_transform * _global(sk, hand)
			stiel.global_position = griff.origin + griff.basis.y.normalized() * 0.061


func _holz(ort: Node3D, p: Vector3, d: Vector3, farbe: String) -> MeshInstance3D:
	if not _stoffe.has(farbe):
		var stoff := StandardMaterial3D.new()
		stoff.albedo_color = Color(farbe)
		stoff.roughness = 0.88
		_stoffe[farbe] = stoff
	var k := BoxMesh.new()
	k.size = d
	k.material = _stoffe[farbe]
	var m := MeshInstance3D.new()
	m.mesh = k
	m.position = p
	ort.add_child(m)
	return m


func _schrift(brett: Node3D, y: float, ton: String) -> Label3D:
	var text := Label3D.new()
	text.position = Vector3(0, y, 0.027)
	text.font_size = 84
	text.outline_size = 0
	text.modulate = Color(ton)
	text.double_sided = false
	text.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brett.add_child(text)
	return text


func _plakat(i: int, tief: bool) -> Node3D:
	var stiel := Node3D.new()
	add_child(stiel)
	# Die ältere Spielfigur trägt den Stock an der Hüfte.
	var zugabe := 0.73 if tief else 0.0
	_holz(stiel, Vector3(0, 0.15 + zugabe * 0.5, 0), Vector3(0.045, 1.48 + zugabe, 0.037), "96613a")
	var brett := Node3D.new()
	stiel.add_child(brett)
	brett.position = Vector3(0.20, 0.77 + zugabe, 0.04)
	_holz(brett, Vector3.ZERO, Vector3(1.34, 0.74, 0.037), "ae8051")
	_holz(brett, Vector3(0, 0, 0.020), Vector3(1.32, 0.72, 0.004), "fff0cc")
	_holz(brett, Vector3(0, -0.21, 0.023), Vector3(1.286, 0.24, 0.003), FARBEN[i])
	for rand in [-1, 1]:
		_holz(brett, Vector3(0.565 * rand, 0.315, 0.024), Vector3(0.19, 0.059, 0.003), "d9bf85").rotation.z = 0.27 * rand
	_titel.append(_schrift(brett, 0.106, FARBEN[i]))
	_zeile.append(_schrift(brett, -0.21, "fff6da"))
	return stiel


func baue(hoehen: PackedFloat32Array) -> void:
	if not leute.is_empty():
		return
	for i in 3:
		var figur := Figur.mensch(MODELLE[i])
		# Bei den älteren Grundmodellen gehört Nummer 8 zu einer Kinderfigur.
		if figur != null and not figur.echt and figur.grundmodell == 8:
			figur.free()
			figur = Figur.neu(1)
		if figur == null:
			continue
		add_child(figur)
		figur.position = Vector3((i - 1) * 1.65, hoehen[i], 0)
		figur.rotation.y = PI + (1 - i) * 0.094
		figur.passe_an()
		figur.einkleiden(41 + i * 19)
		leute.append(figur)
		var stiel := _plakat(i, not figur.echt)
		stiel.position = figur.position + Vector3(-0.25, 1.61, 0.28)
		plakate.append(stiel)
		var skelette := figur.find_children("*", "Skeleton3D", true, false)
		var h: Plakathaltung
		if figur.echt and not skelette.is_empty():
			h = Plakathaltung.new()
			h.stiel = stiel
			h.haende = 1.0
			h._hoch = 1.0
			skelette[0].add_child(h)
		_haltungen.append(h)
	rufen(0, "warten")


func _druck(schild: Label3D, wort: String, maximal: float) -> void:
	schild.text = wort
	var breite := ThemeDB.fallback_font.get_string_size(wort, HORIZONTAL_ALIGNMENT_LEFT, -1, schild.font_size).x
	schild.pixel_size = minf(maximal, 1.185 / maxf(1.0, breite))


func rufen(anzahl: int, modus: String) -> void:
	_modus = modus
	_seit = 0.0
	for i in leute.size():
		var ansage := modus == "ansage"
		var gross: String = "%d ×" % anzahl if ansage else SPRUECHE[modus][i]
		var klein: String = "JETZT HUPEN" if ansage else ZUSATZ[modus][i]
		_druck(_titel[i], gross, 0.0051)
		_druck(_zeile[i], klein, 0.0026)
		leute[i].spiele("Idle" if modus == "warten" and i != 1 else "Reden", 0.88 + i * 0.11)
		if modus != "warten":
			leute[i].spreche(1.2 + i * 0.23)


func _process(delta: float) -> void:
	_zeit += delta
	_seit += delta
	for i in leute.size():
		var takt := _zeit * (2.1 + i * 0.25) + i * 2.4
		var ruf := maxf(0.0, _seit - 0.105 * i)
		var elan := 0.0 if _modus == "warten" else maxf(0.0, sin(ruf * 6.7)) * exp(-ruf * 0.8)
		plakate[i].rotation.z = 0.075 * (1 - i) + sin(takt) * 0.028 + elan * 0.068
		var h: Plakathaltung = _haltungen[i]
		if h != null:
			h.vorn = -leute[i].global_basis.z
			h.schwung = -0.20 + 0.13 * cos(takt) + elan * 1.05
			h.winken = move_toward(h.winken, elan, delta * 6.0)
		else:
			var hand := leute[i].hand_ort()
			if hand.is_finite():
				plakate[i].global_position = hand
