class_name Passant
extends AnimatableBody3D
## Ein Fußgänger auf einer festen Route. Nach einem Anprall kann er sich erholen.
## Tödliche Treffer beenden den Weg. Die Stadt besetzt frei gewordene Routen neu.
signal weg_frei(alt: Passant)

const KLEIDER := [
	Color("#a45049"), Color("#465c7b"), Color("#3f664e"), Color("#bd9a53"),
	Color("#53545e"), Color("#806288"), Color("#6e7f77"), Color("#ad7053"),
	Color("#435f66"), Color("#b69286"), Color("#5c5844"), Color("#7f504e"),
]
const HOSEN := [Color("#3c424a"), Color("#53566a"), Color("#665d50"), Color("#3f5759")]
const HAAR := [Color("#473527"), Color("#332a29"), Color("#795d40"), Color("#9a8070")]
## Wie viele Passanten gleichzeitig eine ausmodellierte, animierte Figur tragen (nahe
## am Betrachter); alle anderen bleiben eine Silhouette in einem Zeichenaufruf.
const FIGUR_NAH := 55.0
const FIGUR_FERN := 80.0
const FIGUR_MAX := 30

static var _figuren_zahl := 0
static var _mit_figur: Array[Passant] = []
static var _letzter_aufbau := -1
static var _mesh: ArrayMesh
static var _materialien: Array[StandardMaterial3D] = []

var weg := Wegfolger.new()
var tempo_ms := 1.3
var begleitung: Passant
const Tagesplan = preload("res://scripts/stadtalltag.gd")
var tagesplan: Tagesplan
var halt_am_ziel := Vector2.ZERO
var farbe := 0
var modellwunsch := -1  ## Optionaler Index in Figur.MENSCHEN für feste Rollen.
## Grundmodelle (Figur.GRUNDMODELLE) nach Haeufigkeit: Mann, Frau, Kind ... Arbeiter selten.
const MISCHUNG := [0, 2, 0, 2, 3, 4, 5, 6, 7, 8, 9, 2, 0, 9, 8, 1, 2, 4, 6, 5]
var leben := 100.0
var tot := false

var _gier := 0.0
## Wegenetz aus fusswege.gd. Ist keins da, läuft die Flucht wie früher auf der eigenen Route.
static var wegenetz: Node
var _fluchtweg: Wegfolger
var _flucht_sucht := false
var _flucht_heim := false
var _panik_bis := 0.0       ## bis dahin rennt die Figur vor Schuessen davon
var _pause_bis := 0.0       ## bis dahin bleibt sie stehen (schaut, telefoniert ...)
var _naechste_pause := randf_range(15.0, 50.0)
var _versatz := Vector3.ZERO   ## seitliches Ausweichen vor Autos
var _takt_versatz := 0
var _fern_takt := 1
var _tempo_jetzt := 0.0   ## m/s, fuer Schritte (stadtklang.gd)
var _fern_rest := 0.0   ## gesammelte Zeit fuer weit entfernte Passanten
## Ferne Gehende warten hier auf ihren nächsten Schritt, statt in jedem Takt aufgerufen zu werden
## und sofort wieder auszusteigen. Fach = _uhr % 48. Die Uhr steht in der Pause.
static var _faecher := {}
static var _zeitgeber: Node
static var _uhr := 0
var _faellig := -1      ## Uhrstand, zu dem sie geweckt wird; ältere Einträge im Fach gelten nicht mehr
var _wartet_seit := -1  ## Uhrstand, seit dem die eigene Schleife ruht; -1 = sie läuft
const AUSWEICHRADIUS := 9.0
var _versatz_ziel := Vector3.ZERO
var _reaktion: Tween
var _sturz := false
var _aufprall_bis := 0.0
var _stolpert_bis := 0.0
var _liegt_bis := 0.0
var _instanz := MeshInstance3D.new()
var _figur: Figur
var _lod_takt := randf() * 0.6
var _gespraechspartner: Node3D
var _gespraech_bis := 0.0
var _naechstes_gespraech := 0.0
var _gespraech_geste := "Idle"
var _gespraech_text: Label3D
const Stadtstimme := preload("res://scripts/stadtstimme.gd")
var _stimme: Stadtstimme
# Reaktionen auf den Spieler (Paket 5, reaktionen.gd und koerpersprache.gd)
var _bedroher: Node3D          ## zielt gerade auf diese Figur
var _bedroht_bis := 0.0
var _bedroht_seit := 0.0
var _rempel_ruhe := 0.0
var _sagt_bis := 0.0
var _blick_ziel: Node3D
var _blick_bis := 0.0
const Koerpersprache := preload("res://scripts/koerpersprache.gd")
var _koerper: Koerpersprache
var _flucht_von := Vector3.INF  ## davor flieht die Figur (Schuss, Waffe, Gewalt)
var _kauert := false            ## in die Enge getrieben: duckt sich statt zurueckzurennen


enum Platzphase {WEG, HIN, HALT, RUECK}
var platzphase := Platzphase.WEG
var platzstation := -1
var _platz_ort := Vector3.ZERO
var _platz_zugang := Vector3.ZERO
var _platz_blick := Vector3.ZERO
var _platz_bank := false
var _sitzrichtung := Vector3.ZERO
var _platz_bis := 0.0
var _platz_dauer := 0.0


func platzbesuch(id: int, zugang: Vector3, blick: Vector3, bank: bool, dauer: float, sitzrichtung := Vector3.ZERO) -> bool:
	if not ist_gespraechsbereit() or platzphase != Platzphase.WEG or bank and not kann_bank_nutzen():
		return false
	platzstation = id
	_platz_ort = global_position
	_platz_zugang = zugang
	_platz_blick = blick
	_platz_bank = bank
	_sitzrichtung = sitzrichtung
	_platz_dauer = dauer
	platzphase = Platzphase.HIN
	return true


func kann_bank_nutzen() -> bool:
	return _figur != null and _figur.kann_bank_nutzen()


func _platzbewegung(delta: float, jetzt: float) -> bool:
	if platzphase == Platzphase.WEG:
		return false
	if in_panik() or jetzt < _stolpert_bis or _versatz_ziel.length_squared() > 0.08:
		_platz_abbrechen()
		return false
	var ziel := _platz_zugang
	if platzphase == Platzphase.RUECK:
		ziel = _platz_ort
	elif platzphase == Platzphase.HALT:
		ziel = _platz_blick if _platz_bank else _platz_zugang
		if jetzt >= _platz_bis and not im_gespraech():
			platzphase = Platzphase.RUECK
			ziel = _platz_zugang if _platz_bank else _platz_ort
	var richtung := ziel - global_position
	var blick := richtung
	if platzphase == Platzphase.HALT:
		blick = _platz_zugang - _platz_blick if _platz_bank else _platz_blick - global_position
		if _platz_bank and not _sitzrichtung.is_zero_approx():
			blick = _sitzrichtung
		if not _platz_bank and im_gespraech():
			blick = _gespraechspartner.global_position - global_position
	elif platzphase == Platzphase.RUECK and _platz_bank:
		ziel = _platz_zugang
		richtung = ziel - global_position
		if richtung.length() < 0.09 and jetzt >= _platz_bis + 0.97:
			_platz_bank = false
			ziel = _platz_ort
			richtung = ziel - global_position
			blick = richtung
	if Vector2(blick.x, blick.z).length_squared() > 0.001:
		_gier = lerp_angle(_gier, atan2(-blick.x, -blick.z), 1.0 - exp(-9.0 * delta))
	_tempo_jetzt = minf(tempo_ms, 1.15) if platzphase != Platzphase.HALT else 0.0
	var fortschritt := 2.5 * delta if platzphase == Platzphase.HALT else _tempo_jetzt * delta
	_setze_lage(global_position.move_toward(ziel, fortschritt))
	if richtung.length() < 0.083:
		if platzphase == Platzphase.HIN:
			platzphase = Platzphase.HALT
			_platz_bis = jetzt + _platz_dauer
		elif platzphase == Platzphase.RUECK and not _platz_bank:
			_platz_abbrechen()
	return true


func _platz_abbrechen() -> void:
	if platzphase != Platzphase.WEG:
		_versatz = global_position - weg.ort
	platzphase = Platzphase.WEG
	platzstation = -1
	_platz_bank = false
	if _figur != null:
		_figur.bankhaltung(false)



func _ready() -> void:
	sync_to_physics = true
	set_process(false)
	_takt_versatz = int(get_instance_id() % 48)
	add_to_group("verletzbar")
	add_to_group("passanten")
	if not is_instance_valid(_zeitgeber):
		_zeitgeber = Node.new()
		_zeitgeber.name = "Passantentakt"
		_zeitgeber.set_script(load("res://scripts/passantentakt.gd"))
		get_tree().root.add_child.call_deferred(_zeitgeber)
	if _mesh == null:
		_mesh = _baue_silhouette()
		for c: Color in KLEIDER:
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			_materialien.append(m)
	var form := CollisionShape3D.new()
	var kapsel := CapsuleShape3D.new()
	kapsel.height = 1.75
	kapsel.radius = 0.3
	form.shape = kapsel
	form.position.y = 0.875
	add_child(form)
	_instanz.mesh = _mesh
	_instanz.material_override = _materialien[farbe % _materialien.size()]
	_instanz.position.y = 0.875
	_instanz.visibility_range_end = 250.0
	add_child(_instanz)
	if weg.gueltig():
		_setze_lage(weg.ort)


func hat_figur() -> bool:
	return _figur != null


func ist_gespraechsbereit() -> bool:
	var jetzt := _jetzt()
	return platzphase in [Platzphase.WEG, Platzphase.HALT] and weg.gueltig() and not ist_ausgeschaltet() and not in_panik() and jetzt >= _stolpert_bis \
			and jetzt >= _naechstes_gespraech and _versatz_ziel.length_squared() < 0.05


func im_gespraech() -> bool:
	return is_instance_valid(_gespraechspartner) and _jetzt() < _gespraech_bis


func redet_mit(partner: Node3D) -> bool:
	return im_gespraech() and _gespraechspartner == partner


func begegne(partner: Node3D, text: String, dauer: float, geste: String) -> void:
	_gespraechspartner = partner
	_gespraech_bis = _jetzt() + dauer
	_naechstes_gespraech = _gespraech_bis + 13.0 + farbe % 9
	_gespraech_geste = geste
	if _gespraech_text == null:
		_untertitel()
	_gespraech_text.text = text
	_gespraech_text.position.y = 1.64 if _platz_bank and platzphase == Platzphase.HALT else 2.12
	_gespraech_text.visible = not text.is_empty()
	_sprechen(text, partner is Spieler)


func _sprechen(text: String, direkt: bool) -> void:
	if _stimme == null:
		if text.is_empty() or not Stadtstimme.nah(self):
			return
		_stimme = Stadtstimme.new()
		add_child(_stimme)
	_stimme.sprich(text, direkt, minf(_gespraech_text.position.y - 0.39, _augenhoehe() - 0.09))


func _untertitel() -> void:
	if _gespraech_text == null:
		_gespraech_text = Label3D.new()
		_gespraech_text.name = "Untertitel"
		_gespraech_text.position.y = 2.12
		_gespraech_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_gespraech_text.font_size = 43
		_gespraech_text.pixel_size = 0.0037
		_gespraech_text.outline_size = 12
		_gespraech_text.outline_modulate = Color("#151917")
		_gespraech_text.modulate = Color("#fff4d9")
		_gespraech_text.width = 620
		_gespraech_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_gespraech_text.visibility_range_end = 13.0
		add_child(_gespraech_text)


## Ein kurzer Satz ueber dem Kopf, mit bewegtem Mund; verschwindet nach dauer Sekunden.
func sage(text: String, dauer: float) -> void:
	if text.is_empty():
		return
	_untertitel()
	_gespraech_text.text = text
	_gespraech_text.position.y = 2.12
	_gespraech_text.visible = true
	_sagt_bis = _jetzt() + dauer
	_sprechen(text, false)
	if _figur != null:
		_figur.spreche(minf(dauer, 1.4))


## Der Spieler zielt auf diese Figur: stehen bleiben, Haende hoch, bitten. Laesst er die Waffe
## sinken (oder nach 7 s), rennt sie davon und ruft die Polizei.
func bedrohe(von: Node3D) -> void:
	if ist_ausgeschaltet() or in_panik() or (_figur != null and _figur.liegt()):
		return
	var jetzt := _jetzt()
	if _bedroher == null:
		gespraech_beenden()
		_platz_abbrechen()
		_pause_bis = 0.0
		_bedroht_seit = jetzt
		sage(_reaktionen_spruch("bedroht"), 2.6)
	_bedroher = von
	_bedroht_bis = jetzt + 0.5


func ist_bedroht() -> bool:
	return _bedroher != null


func _fliehe_vor_bedrohung() -> void:
	var ort := _bedroher.global_position if is_instance_valid(_bedroher) else global_position
	_bedroher = null
	hoere_schuss(ort)
	_weg_von(ort)
	Schaden.melde(get_tree(), Schaden.Tat.PASSANT_BEDROHT)


## Auf der Route vom Ort weg: wer stand (Haende hoch), hat keine Laufrichtung mehr, die
## hoere_schuss pruefen koennte; massgeblich ist, wohin der naechste Wegpunkt fuehrt.
func _weg_von(ort: Vector3) -> void:
	if not weg.gueltig():
		return
	var hin := weg.route[clampi(weg.index, 0, weg.route.size() - 1)] - weg.ort
	hin.y = 0.0
	var weg_vom := weg.ort - ort
	weg_vom.y = 0.0
	if hin.length_squared() > 0.0001 and hin.dot(weg_vom) < 0.0:
		weg.index = clampi(weg.index - weg.richtung, 0, weg.route.size() - 1)
		weg.richtung = -weg.richtung


## Vom Spieler angerempelt: im Lauf umgerannt (stolpert, schimpft), im Gehen gestreift (tritt
## zur Seite, sagt etwas). Danach 2,5 s Ruhe, damit ein Gedraenge nicht dauernd schimpft.
func angerempelt(stoss: Vector3, stark: bool) -> void:
	var jetzt := _jetzt()
	if jetzt < _rempel_ruhe or ist_ausgeschaltet() or in_panik() or _bedroher != null:
		return
	if _figur != null and _figur.liegt():
		return
	_rempel_ruhe = jetzt + 2.5
	gespraech_beenden()
	var flach := Vector3(stoss.x, 0, stoss.z).normalized()
	if stark:
		_stolpert_bis = jetzt + 0.9
		_versatz += flach * 0.45
		sage(_reaktionen_spruch("rempeln"), 2.2)
	else:
		var quer := Vector3(-flach.z, 0, flach.x)
		_versatz += quer * (0.35 if quer.dot(global_position - weg.ort) >= 0.0 else -0.35)
		sage(_reaktionen_spruch("rempeln_leicht"), 1.6)


## Der Spieler steht nah daneben: kurz zu ihm schauen (wird je Takt erneuert).
func schaue_an(wer: Node3D) -> void:
	_blick_ziel = wer
	_blick_bis = _jetzt() + 0.4


## Gewalt in der Naehe gesehen: wegrennen, einer ruft um Hilfe.
func wird_zeuge(ort: Vector3, ruf: String) -> void:
	if ist_ausgeschaltet():
		return
	_bedroher = null
	hoere_schuss(ort)
	_weg_von(ort)
	if not ruf.is_empty():
		sage(ruf, 2.0)


func _reaktionen_spruch(art: String) -> String:
	var r := get_node_or_null("/root/Reaktionen")
	return r.spruch(art) if r != null else ""


## Kopf und Arme ueber die Animation legen (koerpersprache.gd), erst wenn es noetig ist.
func _koerpersprache(jetzt: float, frei: bool) -> void:
	var bedroht := frei and _bedroher != null
	var dienst := frei and not bedroht and tagesplan != null and tagesplan.im_dienst() \
			and not im_gespraech() and platzphase == Platzphase.WEG and not in_panik() \
			and jetzt >= _stolpert_bis and _tempo_jetzt < 0.08 and _figur.mensch_name not in ["Kind","Rollstuhlfahrer"]
	var ziel: Node3D = null
	if frei:
		ziel = _bedroher if bedroht else (_blick_ziel if jetzt < _blick_bis and is_instance_valid(_blick_ziel) else null)
	if _koerper != null and not is_instance_valid(_koerper):
		_koerper = null
	if _koerper == null:
		if (ziel == null and not dienst) or not _figur.echt:
			return
		for k in _figur.find_children("*", "Skeleton3D", true, false):
			_koerper = Koerpersprache.new()
			_koerper.name = "Koerpersprache"
			k.add_child(_koerper)
			break
		if _koerper == null:
			return
	_koerper.haende = 1.0 if bedroht else 0.0
	_koerper.arbeit = tagesplan.profil if dienst else -1
	_koerper.blick_ort = ziel.global_position + Vector3(0, 1.55, 0) if ziel != null else Vector3.INF
	_koerper.vorn = Basis(Vector3.UP, _gier) * Vector3.FORWARD
	if dienst and ziel == null and sin(jetzt * 0.87 + farbe) > -0.65:
		_koerper.blick_ort = global_position + Vector3.UP*1.12 + _koerper.vorn*0.48
	# Erst abschalten, wenn auch die letzte Geste vollständig ausgeblendet ist.
	# Neue Blickziele und Arbeit aktivieren den Modifikator im selben Bild.
	var bewegt := not _koerper.ruht()
	if bewegt != _koerper.active:
		_koerper.active = bewegt


func gespraech_beenden() -> void:
	if _stimme != null:
		_stimme.stop()
	_gespraechspartner = null
	_gespraech_bis = 0.0
	if _gespraech_text != null:
		_gespraech_text.hide()


func _baue_silhouette() -> ArrayMesh:
	var kugel := SphereMesh.new()
	kugel.radial_segments = 6
	kugel.rings = 2
	kugel.radius = 0.5
	kugel.height = 1.0
	var teile := [
		[Vector3(0, 0.676, 0), Vector3(0.25, 0.295, 0.25)],
		[Vector3(0, 0.24, 0), Vector3(0.45, 0.65, 0.27)],
		[Vector3(-0.24, 0.13, 0.015), Vector3(0.18, 0.59, 0.17)],
		[Vector3(0.24, 0.13, -0.015), Vector3(0.18, 0.59, 0.17)],
		[Vector3(-0.103, -0.41, -0.042), Vector3(0.197, 0.94, 0.21)],
		[Vector3(0.103, -0.41, 0.042), Vector3(0.197, 0.94, 0.21)],
	]
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	for teil: Array in teile:
		netz.append_from(kugel, 0, Transform3D(Basis.from_scale(teil[1]), teil[0]))
	netz.set_material(StandardMaterial3D.new())
	return netz.commit()


## Nahe an der Kamera tritt die Silhouette zugunsten der animierten Figur zurueck.
func _pruefe_figur(delta: float) -> void:
	_lod_takt -= delta
	if _lod_takt > 0.0:
		return
	_lod_takt = 0.6
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var abstand := global_position.distance_to(kam.global_position)
	var modellnummer := modellwunsch if modellwunsch >= 0 else farbe * 7 + 3
	if _figur == null and abstand < 135.0 and not Figur.mensch_bereit(modellnummer):
		return
	if _figur == null and abstand < FIGUR_NAH and (_figuren_zahl < FIGUR_MAX or abstand < 32.0) and Figur.verfuegbar():
		# Wer auf der Strasse geht: alle zehn Grundmodelle, Arbeiter seltener, Kinder mit dabei.
		# Mehrere Physiktakte können in dasselbe Bild fallen. Große Skelette
		# einzeln einstellen; der übrige Verkehr läuft währenddessen weiter.
		var bild := Engine.get_process_frames()
		if bild == _letzter_aufbau:
			_lod_takt = 0.0
			return
		# Eine entfernte Figur erst abgeben, wenn ihr Ersatz im selben
		# Bild entstehen kann. Zwei Physiktakte teilen denselben Platz.
		if _figuren_zahl >= FIGUR_MAX and not _loese_ferne_figur(kam.global_position, abstand):
			return
		_letzter_aufbau = bild
		_figur = Figur.mensch(modellnummer)
		if _figur == null:
			return
		set_process(true)
		_figur.strassenanimation = true
		add_child(_figur)
		_figur.passe_an()
		if not _figur.echt:
			_figur.scale = Vector3.ONE * (0.92 + float(farbe * 13 % 17) * 0.011)
		_figur.einkleiden(farbe*127+modellnummer)
		if _figur.mensch_name == "Rollstuhlfahrer":
			_figur.setze_in_rollstuhl()
			tempo_ms = 0.9
		_figuren_zahl += 1
		_mit_figur.append(self)
		_instanz.visible = false
	elif _figur != null and abstand > FIGUR_FERN:
		_lege_figur_ab()


func _lege_figur_ab() -> void:
	set_process(false)
	_koerper = null
	_figur.queue_free()
	_figur = null
	_figuren_zahl -= 1
	_mit_figur.erase(self)
	_instanz.visible = true


## Wer spricht, liegt, sitzt, flieht oder von einer Szene geführt wird, behält sein Modell:
## Diese Abläufe greifen fest auf die Figur zu.
func _darf_figur_abgeben() -> bool:
	if _figur == null or not is_physics_processing() or not is_in_group("passanten"):
		return false
	if im_gespraech() or ist_ausgeschaltet() or _bedroher != null or in_panik() or platzstation >= 0:
		return false
	return not (_figur.liegt() or _figur._auf_bank or _figur.mensch_name == "Rollstuhlfahrer")


## Sind alle Figuren vergeben, tritt die fernste ihren Platz ab: Vor der Kamera
## darf niemand als bloße Silhouette stehen.
static func _loese_ferne_figur(auge: Vector3, abstand: float) -> bool:
	var fernste: Passant = null
	var weit := maxf(abstand + 14.0, 30.0)
	for p in _mit_figur:
		if not p._darf_figur_abgeben():
			continue
		var d := p.global_position.distance_to(auge)
		if d > weit:
			weit = d
			fernste = p
	if fernste == null:
		return false
	fernste._lege_figur_ab()
	return true


func _exit_tree() -> void:
	_flucht_ende()
	if _figur != null:
		_figuren_zahl -= 1
		_mit_figur.erase(self)
		_figur = null


func _augenhoehe() -> float:
	if _figur==null: return 1.59
	if _figur._auf_bank or _figur.mensch_name=="Rollstuhlfahrer": return 1.12
	return _figur.haltung.augenniveau if _figur.haltung!=null else 1.59


# Pose nach dem letzten Bewegungsschritt des Bildes und vor Figur._process setzen.
# Die Kollision, Wegwahl und Gespraeche laufen weiter im Physiktakt.
func _process(_delta: float) -> void:
	_animiere(_jetzt())


func _animiere(jetzt: float) -> void:
	if _figur == null:
		return
	if _sagt_bis > 0.0 and jetzt >= _sagt_bis:
		_sagt_bis = 0.0
		if not im_gespraech() and _gespraech_text != null:
			_gespraech_text.hide()
	var frei := not _figur.liegt() and not ist_ausgeschaltet() and jetzt >= _aufprall_bis
	_koerpersprache(jetzt, frei)
	if _figur.liegt():
		return
	if ist_ausgeschaltet() or (_sturz and jetzt < _aufprall_bis):
		_figur.augen_zu(true)
		_figur.spiele("Death",1.58 if _sturz else 1.14)
		return
	if jetzt < _aufprall_bis:
		_figur.spiele("HitRecieve",1.35)
		return
	if _bedroher != null:
		_figur.augen_zu(false)
		_figur.setze_gefuehl("Angst")
		_figur.spiele("Idle")
		return
	if _figur.haltung!=null:
		var h := _figur.haltung
		h.partner = _gespraechspartner if im_gespraech() else null
		if h.partner!=null:
			var gegen := (h.partner as Passant)._augenhoehe() if h.partner is Passant else 1.59
			h.augendifferenz = _augenhoehe()-gegen
	var sitzt := _platz_bank and platzphase == Platzphase.HALT
	_figur.bankhaltung(sitzt, im_gespraech() and _gespraech_geste != "Idle", jetzt - (_platz_bis - _platz_dauer))
	if _platz_bank and platzphase == Platzphase.RUECK:
		_figur.spiele("Sitting_Exit")
		return
	if sitzt:
		_figur.augen_zu(false)
		_figur.setze_gefuehl("Laecheln", 0.3 if im_gespraech() else 0.1)
		if im_gespraech() and _gespraech_geste != "Idle":
			_figur.spreche(0.18)
		return
	if im_gespraech():
		var spricht := _gespraech_geste != "Idle"
		_figur.augen_zu(false)
		_figur.setze_gefuehl("Laecheln", 0.56 if spricht else 0.24)
		var clip_name := _gespraech_geste
		if _figur.mensch_name == "Rollstuhlfahrer":
			clip_name = "Sitzen_Reden" if spricht else "Sitzen"
		_figur.spiele(clip_name)
		if spricht:
			_figur.spreche(0.18)
		return
	if platzphase == Platzphase.HALT:
		_figur.setze_gefuehl("Staunen", 0.25)
		if _figur.mensch_name == "Rollstuhlfahrer":
			_figur.spiele("Sitzen")
		else:
			_figur.spiele("Idle")
		return
	# Mimik: bewusstlos die Augen zu, nach einem Treffer Schmerz, in Panik Angst; im Stehen
	# laechelt manch einer, die Frauen am Strassenrand und Rollstuhlfahrer im Gespraech reden.
	_figur.augen_zu(ist_ausgeschaltet())
	if jetzt < _stolpert_bis:
		_figur.setze_gefuehl("Wut", 0.8)
	elif in_panik():
		_figur.setze_gefuehl("Angst")
	elif jetzt < _pause_bis and farbe % 3 == 0:
		_figur.setze_gefuehl("Laecheln", 0.7)
	else:
		_figur.setze_gefuehl("")
	if jetzt < _pause_bis and (_figur.mensch_name.begins_with("Frau_strasse") or _figur.mensch_name == "Rollstuhlfahrer"):
		_figur.spreche(0.3)
	if ist_ausgeschaltet():
		_figur.spiele("Death")
	elif jetzt < _stolpert_bis:
		_figur.spiele("HitRecieve")
	elif in_panik() and _kauert:
		_figur.spiele("Crouch_Idle")
	elif in_panik():
		_figur.spiele("Run", 1.1)
	elif _figur.mensch_name == "Rollstuhlfahrer":
		_figur.spiele("Sitzen_Reden" if jetzt < _pause_bis else "Sitzen")
	elif _koerper != null and _koerper.arbeit >= 0:
		_figur.spiele("Idle")
	elif jetzt < _pause_bis and _figur.mensch_name.begins_with("Frau_strasse"):
		_figur.spiele("Reden")
	elif weg.halten and weg.am_ende:
		_figur.spiele("Idle")
	else:
		if _tempo_jetzt>0.08:
			_figur.spiele("Walk",clampf(_tempo_jetzt/1.3,0.6,1.3))
		else:
			_figur.spiele("Idle")


## Ein Schuss bei ort: wer naeher als 32 m steht, rennt davon, weg vom Knall.
func hoere_schuss(ort: Vector3) -> void:
	if ist_ausgeschaltet():
		return
	var weg_vom_knall := global_position - ort
	if weg_vom_knall.length() > 32.0:
		return
	_panik_bis = _jetzt() + randf_range(6.0, 10.0)
	_flucht_von = ort
	_flucht_heim = false
	_flucht_sucht = true
	gespraech_beenden()
	_platz_abbrechen()
	_pause_bis = 0.0
	# Auf der Route in die Richtung laufen, die vom Knall wegfuehrt.
	if weg.blick != Vector3.ZERO and weg.blick.dot(weg_vom_knall) < 0.0:
		weg.index = clampi(weg.index - weg.richtung, 0, weg.route.size()-1)
		weg.richtung = -weg.richtung


## Flucht quer durch die Stadt statt auf der eigenen Route: um die nächste Ecke, dort geduckt warten und danach
## zurück zu der Stelle, an der die Route verlassen wurde. Liefert true, solange sie den Schritt selbst macht.
func _flucht(delta: float) -> bool:
	if _flucht_sucht and in_panik() and is_instance_valid(wegenetz):
		var p: Variant = wegenetz.fluchtweg(global_position, _flucht_von)
		if p != null:
			_flucht_sucht = false
			if not p.is_empty() and (not _rollt() or _rollbar(p)):
				if _fluchtweg == null:
					_fluchtweg = Wegfolger.new()
					_fluchtweg.halten = true
					Verkehrsbremse.laeufer.append(self)
				var hier := global_position
				_fluchtweg.setze(p, false)
				_fluchtweg.ort = hier
				_fluchtweg.index = 1
	if _fluchtweg == null:
		return false
	if not in_panik() and not _flucht_heim:
		# Nach Hause auf die Route, im Gehen.
		var p: PackedVector3Array = wegenetz.weg(global_position, weg.ort) if is_instance_valid(wegenetz) else PackedVector3Array()
		if p.is_empty() or p[-1].distance_to(weg.ort) > 3.0:
			p = PackedVector3Array([global_position, weg.ort])
		p.append(weg.ort)
		var hier := global_position
		_fluchtweg.setze(p, false)
		_fluchtweg.ort = hier
		_fluchtweg.index = 1
		_flucht_heim = true
	_versatz = Vector3.ZERO
	var tempo := tempo_ms*(1.1 if _flucht_heim else (2.0 if _rollt() else 3.2))*(0.15 if _jetzt() < _stolpert_bis else 1.0)
	var hoehe := global_position.y
	_fluchtweg.bewege(tempo*delta)
	_tempo_jetzt = 0.0 if _fluchtweg.am_ende or _rollt() else tempo
	if _rollt() and not _fluchtweg.am_ende: _figur.rolle(tempo*delta)
	var ort := _fluchtweg.ort
	# Das Netz liegt bis zu 20 cm über dem Pflaster.
	if _fern_takt == 1:
		var q := PhysicsRayQueryParameters3D.create(Vector3(ort.x,maxf(hoehe,ort.y)+0.9,ort.z),Vector3(ort.x,minf(hoehe,ort.y)-1.2,ort.z),1,[get_rid()])
		var boden := get_world_3d().direct_space_state.intersect_ray(q)
		if not boden.is_empty() and boden.collider is StaticBody3D and not boden.collider is AnimatableBody3D:
			ort.y = lerpf(hoehe,boden.position.y,1.0-exp(-14.0*delta))
	if _fluchtweg.blick != Vector3.ZERO:
		_gier = lerp_angle(_gier, atan2(-_fluchtweg.blick.x, -_fluchtweg.blick.z), 1.0-exp(-9.0*delta))
	if _fluchtweg.am_ende:
		if _flucht_heim:
			_flucht_ende()
			return false
		_kauert = not _rollt()
		var zu := _flucht_von-global_position
		_gier = lerp_angle(_gier, atan2(-zu.x, -zu.z), 1.0-exp(-6.0*delta))
	_setze_lage(ort)
	return true


## Nach einem Sturz. Auf der Flucht geht es von dort weiter, die eigene Route wartet unverändert.
func _stehe_bei(ort: Vector3) -> void:
	if _fluchtweg == null:
		weg.ort = ort
		return
	_fluchtweg.ort = ort
	_flucht_sucht = not _flucht_heim
	_flucht_heim = false


func _rollt() -> bool:
	return _figur != null and _figur.mensch_name == "Rollstuhlfahrer"


## Mit dem Rollstuhl nur, wo es keine Treppe und keine steile Rampe gibt.
func _rollbar(p: PackedVector3Array) -> bool:
	for i in range(1,p.size()):
		var d := p[i]-p[i-1]
		if absf(d.y) > 0.16+0.14*Vector2(d.x,d.z).length(): return false
	return true


func _flucht_ende() -> void:
	_flucht_heim = false
	_fluchtweg = null
	Verkehrsbremse.laeufer.erase(self)


func in_panik() -> bool:
	return _jetzt() < _panik_bis


## Nur gegenüber dem geregelten Verkehr auf die Seite treten. Beim Spielwagen
## bestimmt der Kontakt mit der Karosserie den Ausgang.
func _weiche_aus() -> void:
	if (_uhr + _takt_versatz) % 4 != 0:
		return
	_versatz_ziel = Vector3.ZERO
	var hier := global_position
	# Die zusätzliche Wagenlänge deckt die Differenz zwischen Routenstand
	# und der vom Physikserver zuletzt übernommenen Lage ab.
	var wagen := Verkehrsauto.umgebung(hier, AUSWEICHRADIUS + 6.0)
	for a: Node3D in wagen:
		if not is_instance_valid(a):
			continue
		var zu_mir := hier - a.global_position
		if absf(zu_mir.y) > 3.0:
			continue
		var flach := Vector3(zu_mir.x, 0, zu_mir.z)
		if flach.length_squared() > AUSWEICHRADIUS * AUSWEICHRADIUS:
			continue
		var v: Vector3 = a.geschwindigkeit_ms()
		if v.length_squared() < 9.0:
			continue
		var fahrt := Vector3(v.x, 0, v.z).normalized()
		if fahrt.dot(flach.normalized()) < 0.3:
			continue
		var quer := Vector3(-fahrt.z, 0, fahrt.x)
		_versatz_ziel = quer * (1.8 if quer.dot(flach) >= 0.0 else -1.8)
		return


func ist_ausgeschaltet() -> bool:
	return leben <= 0.0


func lebensanteil() -> float:
	return clampf(leben / 100.0, 0.0, 1.0)


func erhalte_farbe(_farbe: Color, richtung: Vector3) -> void:
	if ist_ausgeschaltet():
		return
	get_tree().call_group("hud","trefferzeichen")
	Schaden.melde(get_tree(), Schaden.Tat.PASSANT_BESCHOSSEN)
	verletze(50.0, richtung, Schaden.Art.BESCHUSS)


func verletze(schaden: float, richtung: Vector3, art: Schaden.Art, aufprall := 0.0) -> void:
	if ist_ausgeschaltet():
		return
	gespraech_beenden()
	_platz_abbrechen()
	_bedroher = null
	var reaktionen := get_node_or_null("/root/Reaktionen")
	if reaktionen != null:
		reaktionen.gewalt(global_position, self)
	leben -= schaden
	if leben<=0: get_tree().call_group("welt","alarm",false,global_position)
	var stoss := richtung.slide(Vector3.UP).normalized()
	if stoss.is_zero_approx():
		stoss = Vector3.FORWARD
	var anprall := art == Schaden.Art.ANPRALL or art == Schaden.Art.SPRENGUNG
	_sturz = anprall
	if anprall: preload("res://scripts/klaenge.gd").spiele(get_tree(),"Koerper",global_position,-3.0,6.0,60.0)
	_tempo_jetzt = 0.0
	var jetzt := _jetzt()
	_aufprall_bis = jetzt + (0.18 if anprall else 0.46)
	_stolpert_bis = jetzt + (4.0 if anprall else 0.6)
	if leben <= 0.0:
		leben = 0.0
		tot = aufprall > 0.0 or art in [Schaden.Art.BESCHUSS, Schaden.Art.SPRENGUNG]
		if tot:
			wecke_sofort()
			set_deferred("collision_mask", 0)
		_liegt_bis = jetzt + 14.0
		set_deferred("collision_layer",0)
	if _reaktion != null:
		_reaktion.kill()
	if aufprall > 0.0 and _wagensturz(stoss,aufprall):
		return
	if _figur == null:
		_reaktion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_silhouettensturz(stoss,anprall)
		return
	if _figur.liegt():
		return
	_figur.augen_zu(ist_ausgeschaltet())
	_figur.setze_gefuehl("Wut",0.9)
	if _figur._rollstuhl != null:
		# Der letzte Schlag der Kombination verwendet ebenfalls ANPRALL.
		# Weder die Flugbahn noch die Fallbewegung passen zur Sitzhaltung.
		_sturz = false
		_aufprall_bis = jetzt + (0.65 if anprall else 0.46)
		_stolpert_bis = _aufprall_bis + 0.14
		_figur.sitztreffer(stoss, anprall, ist_ausgeschaltet())
		return
	if not anprall:
		# Der Trefferclip nimmt die Schultern zurück, der Fallclip führt
		# Becken und Knie bis zum Boden. Keine laufende Route darunter.
		_figur.spiele("Death" if ist_ausgeschaltet() else "HitRecieve",1.14 if ist_ausgeschaltet() else 1.35)
		return
	# Das Skelett behält seine festen Knochenlängen. Die Fallpose bewegt
	# Arme und Beine, die Flugbahn versetzt den ganzen Körper.
	var seitlich := Vector3.UP.cross(stoss)
	if is_instance_valid(_kontaktwagen):
		if seitlich.dot(global_position-_kontaktwagen.global_position)<0.0:
			seitlich = -seitlich
	var wucht := clampf(schaden/110.0,0.12,1.0)
	var versatz := stoss*(0.43+1.85*wucht)+seitlich*(0.36+1.44*wucht)
	var ende := global_position+versatz
	var probe := PhysicsRayQueryParameters3D.create(ende+Vector3.UP*1.1,ende-Vector3.UP*1.8,1,[get_rid()])
	if is_instance_valid(_kontaktwagen):
		probe.exclude = [get_rid(),_kontaktwagen.get_rid()]
	var boden := get_world_3d().direct_space_state.intersect_ray(probe)
	if not boden.is_empty() and boden.normal.y>0.67 and boden.collider is StaticBody3D:
		versatz.y = boden.position.y-global_position.y
	var flugzeit := 0.48+0.46*wucht
	_aufprall_bis = jetzt+flugzeit+0.45
	_figur.spiele("Death",1.58)
	_reaktion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_reaktion.tween_method(_flug.bind(versatz,0.12+wucht*0.68),0.0,1.0,flugzeit)
	if not ist_ausgeschaltet():
		_reaktion.tween_interval(0.32)
		_reaktion.tween_callback(_wieder_aufstehen)


func _flug(t: float, versatz: Vector3, hub: float) -> void:
	if _figur != null:
		_figur.position = global_basis.inverse()*(versatz*t*(2.0-t)+Vector3.UP*4.0*hub*t*(1.0-t))


func _wieder_aufstehen() -> void:
	if _figur == null or ist_ausgeschaltet():
		return
	var ort := _figur.global_position
	_figur.position = Vector3.ZERO
	_stehe_bei(ort)
	_versatz = Vector3.ZERO
	_setze_lage(ort)
	_figur.spiele("Idle")


func _silhouettensturz(stoss: Vector3, anprall: bool) -> void:
	var lokal := global_basis.inverse()*stoss
	var achse := Vector3.UP.cross(lokal).normalized()
	var mitte := Vector3.UP*0.875
	var ende := ist_ausgeschaltet() or anprall
	if anprall: _aufprall_bis = _jetzt()+1.8
	var dauer := 0.29 if anprall else 0.51
	_reaktion.tween_property(_instanz,"position",mitte+lokal*0.14+Vector3.UP*(0.21 if anprall else -0.035),0.12)
	_reaktion.parallel().tween_property(_instanz,"quaternion",Quaternion(achse,0.29),0.12)
	if ende:
		_reaktion.tween_property(_instanz,"quaternion",Quaternion(achse,PI*0.5),dauer).set_trans(Tween.TRANS_SINE)
		_reaktion.parallel().tween_property(_instanz,"position",lokal*(1.55 if anprall else 0.78)+Vector3.UP*0.22,dauer).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if ist_ausgeschaltet():
			return
		_reaktion.tween_interval(1.0)
	_reaktion.tween_property(_instanz,"position",mitte,0.36)
	_reaktion.parallel().tween_property(_instanz,"quaternion",Quaternion.IDENTITY,0.36)


var _letzter_auftrag := Transform3D.IDENTITY


## Bei sync_to_physics zeigt global_transform bis zum nächsten Physiktakt
## noch die alte Lage. Auch der letzte Auftrag muss daher identisch sein.
func _setze_lage(ort: Vector3) -> void:
	var ziel := Transform3D(Basis(Vector3.UP, _gier), ort)
	if ziel == _letzter_auftrag and global_transform == ziel:
		return
	_letzter_auftrag = ziel
	global_transform = ziel


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


## Auch ein ausgestreckter Körper am Bildrand soll sichtbar bleiben.
static func ausser_sicht(kamera: Camera3D, ort: Vector3) -> bool:
	if kamera == null or kamera.global_position.distance_squared_to(ort) < 28.0 * 28.0:
		return false
	for ebene: Plane in kamera.get_frustum():
		if ebene.distance_to(ort) > 2.5:
			return true
	return false


func _weg_freigeben() -> void:
	var jetzt := _jetzt()
	if jetzt < _liegt_bis:
		return
	_liegt_bis = jetzt + 0.6
	var ort := _figur.global_position if _figur != null else global_position
	if _figur != null and is_instance_valid(_figur._becken):
		ort = _figur._becken.global_position
	if not ausser_sicht(get_viewport().get_camera_3d(), ort):
		return
	if weg_frei.has_connections():
		weg_frei.emit(self)
		return
	# Szenenfiguren bleiben für ihre Besitzer gültig, auch ohne sichtbares Modell.
	hide()
	if _figur != null:
		_lege_figur_ab()
	set_physics_process(false)


func _physics_process(delta_ein: float) -> void:
	if _wurfrest > 0.0:
		_wurfrest = maxf(0.0, _wurfrest - delta_ein)
		if _wurfrest == 0.0 and not ist_ausgeschaltet():
			_nach_wurf()
		return
	if tot:
		_weg_freigeben()
		return
	# Die Silhouette endet bei 250 m. Außerhalb davon läuft die Route mit
	# derselben zurückgelegten Zeit weiter. Nah bleiben Gestik und Schritte flüssig.
	_fern_rest += delta_ein
	# Entfernung erst beim fälligen Schritt prüfen, auch nach einem Kamerawechsel
	# bleibt die verstrichene Simulationszeit erhalten.
	_fern_takt = 1
	if _figur == null:
		var distanz := _kameraabstand_quadrat()
		if distanz > 500.0*500.0:
			_fern_takt = 48
		elif distanz > 270.0*270.0:
			_fern_takt = 24
		elif distanz > 120.0*120.0:
			_fern_takt = 8
		elif distanz > 80.0*80.0:
			_fern_takt = 4
	if _fern_takt > 1:
		_ruhe()
	var delta := _fern_rest
	_fern_rest = 0.0
	var jetzt := _jetzt()
	if not ist_ausgeschaltet() and jetzt >= _aufprall_bis and (_reaktion == null or not _reaktion.is_running()):
		_pruefe_figur(delta)
	_loese_kontakt()
	if _figur != null and _figur.liegt() and jetzt >= _stolpert_bis and (not ist_ausgeschaltet() or jetzt >= _liegt_bis):
		var wo := _figur.aufstehen()
		if not is_nan(wo.x):
			var stand := weg.ort if _fluchtweg == null else _fluchtweg.ort
			if Vector2(wo.x - stand.x, wo.z - stand.z).length() < 12.0: _stehe_bei(Vector3(wo.x, stand.y, wo.z))
	if ist_ausgeschaltet():
		if jetzt < _liegt_bis:
			return
		set_deferred("collision_layer",1)
		leben = 100.0
		_instanz.rotation = Vector3.ZERO
		_instanz.position = Vector3.UP*0.875
		if _figur != null:
			_figur.position = Vector3.ZERO
			_figur.augen_zu(false)
			if _figur._rollstuhl != null:
				_figur.sitztreffer(Vector3.ZERO, false, false)
			else:
				_figur.spiele("Idle")
	if jetzt < _aufprall_bis or (_figur != null and _figur.liegt()):
		return
	if not weg.gueltig():
		return
	if _bedroher != null:
		if not is_instance_valid(_bedroher) or jetzt >= _bedroht_bis or jetzt - _bedroht_seit > 7.0:
			_fliehe_vor_bedrohung()
		else:
			var zu := _bedroher.global_position - global_position
			_gier = lerp_angle(_gier, atan2(-zu.x, -zu.z), 1.0 - exp(-8.0 * delta))
			_tempo_jetzt = 0.0
			_setze_lage(weg.ort + _versatz)
			return
	# Fuehrt der Weg in der Flucht zurueck zur Gefahr (Ende der Route, Sackgasse), rennt niemand
	# dem Taeter in die Arme: die Figur duckt sich und wartet, bis die Panik vorbei ist.
	_kauert = false
	if _flucht(delta):
		return
	if in_panik() and _flucht_von.is_finite():
		var hin := weg.route[clampi(weg.index, 0, weg.route.size() - 1)] - weg.ort
		var zu := _flucht_von - weg.ort
		hin.y = 0.0
		zu.y = 0.0
		if zu.length_squared() < 625.0 and hin.length_squared() > 0.0001 and hin.normalized().dot(zu.normalized()) > 0.3:
			_kauert = true
			_tempo_jetzt = 0.0
			_gier = lerp_angle(_gier, atan2(zu.x, zu.z), 1.0 - exp(-6.0 * delta))
			_setze_lage(weg.ort + _versatz)
			return
	if _fern_takt <= 4:
		_weiche_aus()
	else:
		_versatz_ziel = Vector3.ZERO
	if _gespraechspartner != null:
		if not im_gespraech() or _versatz_ziel.length_squared() > 0.08 \
				or global_position.distance_squared_to(_gespraechspartner.global_position) > 22.0:
			gespraech_beenden()
		elif _gespraechspartner is Passant and not (_gespraechspartner as Passant).im_gespraech():
			gespraech_beenden()
		elif platzphase != Platzphase.HALT:
			var blick := _gespraechspartner.global_position - global_position
			_gier = lerp_angle(_gier, atan2(-blick.x, -blick.z), 1.0 - exp(-10.0 * delta))
			_tempo_jetzt = 0.0
			_setze_lage(weg.ort + _versatz)
			return
	if _platzbewegung(delta, jetzt):
		return
	var faktor := 0.15 if jetzt < _stolpert_bis else 1.0
	if in_panik():
		faktor = 3.2   # rennen
	elif jetzt < _pause_bis:
		faktor = 0.0
	else:
		_naechste_pause -= delta
		if _naechste_pause <= 0.0:
			if _figur != null and _figur.mensch_name.begins_with("Frau_strasse"):
				# Steht am Strassenrand, geht nur ein paar Schritte auf und ab.
				_naechste_pause = randf_range(4.0, 9.0)
				_pause_bis = jetzt + randf_range(25.0, 70.0)
			else:
				_naechste_pause = randf_range(20.0, 60.0)
				_pause_bis = jetzt + randf_range(2.5, 7.0)
	_versatz = _versatz.lerp(_versatz_ziel, minf(4.0 * delta, 1.0))
	# Auf die Begleitung warten und nach einer kurzen Pause wieder aufschließen.
	if is_instance_valid(begleitung) and not in_panik() and faktor==1.0:
		var abstand := begleitung.weg.ort-weg.ort
		if abstand.length_squared()>100.0 or begleitung.in_panik() or begleitung.ist_ausgeschaltet():
			begleitung = null
		elif begleitung.weg.richtung==weg.richtung:
			var voraus := abstand.dot(weg.blick)
			if voraus< -1.9:
				faktor *= 1.0-smoothstep(1.9,2.7,-voraus)
			elif voraus>0.0:
				faktor *= clampf((voraus-0.88)/0.61,0.0,1.18)
	var wenden := weg.wenden
	# Anfahren und Abbremsen nur auf dem freien Gehweg. Beim Wenden
	# und an festen Haltepunkten darf niemand über das Ziel rutschen.
	var rollt := _figur!=null and _figur.mensch_name=="Rollstuhlfahrer"
	var folgt_plan := tagesplan != null and not in_panik() and jetzt >= _stolpert_bis
	if folgt_plan:
		tagesplan.plane(weg)
		faktor *= tagesplan.eilfaktor()
	var tempo := tempo_ms*faktor
	if not rollt and not in_panik() and jetzt>=_stolpert_bis:
		tempo = move_toward(_tempo_jetzt,tempo,delta*(4.0 if tempo>_tempo_jetzt else 5.6))
	if folgt_plan:
		tempo = minf(tempo, tagesplan.rest / maxf(delta, 0.0001))
	weg.bewege(tempo * delta)
	if weg.wenden != wenden and not in_panik():
		_pause_bis = maxf(_pause_bis, jetzt + (halt_am_ziel.x if weg.richtung > 0 else halt_am_ziel.y))
		if jetzt < _pause_bis: tempo = 0.0
	_tempo_jetzt = 0.0 if rollt else tempo
	if rollt:
		_figur.rolle(tempo * delta)
	if weg.blick.length_squared() > 0.0:
		var richtung := atan2(-weg.blick.x, -weg.blick.z)
		_gier = lerp_angle(_gier, richtung, 1.0 - exp(-9.0 * delta))
	_setze_lage(weg.ort + _versatz)


## Legt den nächsten Schritt in das passende Fach und hält die eigene Schleife bis dahin an.
func _ruhe() -> void:
	var bis := _uhr + _fern_takt - (_uhr + _takt_versatz) % _fern_takt
	_wartet_seit = _uhr
	_faellig = bis
	if is_physics_processing(): set_physics_process(false)
	var fach: int = bis % 48
	if not _faecher.has(fach):
		_faecher[fach] = []
	_faecher[fach].append(self)


## Nimmt am Leben teil: Die eigene Schleife läuft oder ruht nur bis zum nächsten Fernschritt.
func ist_unterwegs() -> bool:
	return _wartet_seit >= 0 or is_physics_processing()


## Nach einem Umzug sofort weitermachen, ohne die gewartete Zeit nachzuholen.
func wecke_sofort() -> void:
	if _wartet_seit >= 0:
		_wartet_seit = -1
		_fern_rest = 0.0
		set_physics_process(true)


## Der eigene Takt ist gekommen: Die Schleife läuft wieder und holt die gewartete Zeit nach.
func _wecke(dt: float) -> void:
	if _wartet_seit < 0 or _faellig != _uhr:
		return
	_fern_rest += (_uhr - _wartet_seit - 1) * dt
	_wartet_seit = -1
	# Der direkte Fernschritt kann sich sofort erneut in ein Fach legen.
	# Nur bei der Rückkehr in den Nahbereich wieder dauerhaft anmelden.
	if is_inside_tree() and can_process():
		_physics_process(dt)
	if _wartet_seit<0:
		set_physics_process(true)


## Fahrzeugkontakt vor dem Physikschritt, auch im Rückwärtsgang.
var _kontaktwagen: VehicleBody3D
static var _kam_ort := Vector3.ZERO
static var _kam_schritt := -1


func _kameraabstand_quadrat() -> float:
	if Engine.get_physics_frames() != _kam_schritt:
		_kam_schritt = Engine.get_physics_frames()
		var kam := get_viewport().get_camera_3d()
		if kam != null:
			_kam_ort = kam.global_position
	return global_position.distance_squared_to(_kam_ort)


func _loese_kontakt() -> void:
	if is_instance_valid(_kontaktwagen):
		if global_position.distance_squared_to(_kontaktwagen.global_position) < 81.0:
			return
		remove_collision_exception_with(_kontaktwagen)
		_kontaktwagen = null


## Bei einem Wurf übernimmt das Gelenkskelett die Bewegung. Die aufrechte
## Kapsel wird vorübergehend aus der Welt genommen, damit sie niemanden blockiert.
var _wurfrest := 0.0
var _alte_schicht := 1
var _alte_maske := 1


func _wagensturz(stoss: Vector3, tempo: float) -> bool:
	if _figur == null or _figur._rollstuhl != null or not _figur.echt or _figur.liegt():
		return false
	var wurf := Spieler.wurftempo(tempo)
	var quer := stoss.cross(Vector3.UP)
	var seite := quer.dot(global_position-_kontaktwagen.global_position)
	var impuls := stoss*wurf.x + Vector3.UP*wurf.y
	impuls += quer * clampf(seite, -1.0, 1.0) * minf(tempo*0.32, 4.8)
	_figur.augen_zu(ist_ausgeschaltet())
	_figur.ragdoll(impuls)
	if not _figur.liegt():
		return false
	wecke_sofort()
	_alte_schicht = collision_layer
	_alte_maske = collision_mask
	collision_layer = 0
	collision_mask = 0
	_wurfrest = clampf(1.3+tempo*0.095,1.65,3.8)
	return true


func _nach_wurf() -> void:
	var ort := _figur.aufstehen()
	if ort.is_finite():
		var probe := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*0.35,ort-Vector3.UP*2.6,1,[get_rid()])
		var grund := get_world_3d().direct_space_state.intersect_ray(probe)
		if not grund.is_empty() and grund.normal.y > 0.58:
			_stehe_bei(grund.position)
			_versatz = Vector3.ZERO
			_versatz_ziel = Vector3.ZERO
			_setze_lage(grund.position)
	collision_layer = _alte_schicht
	collision_mask = _alte_maske
	_sturz = false
	_figur.augen_zu(false)


func pruefe_anprall(a: VehicleBody3D) -> void:
	if ist_ausgeschaltet() or is_instance_valid(_kontaktwagen) or _wurfrest>0.0 or not is_visible_in_tree():
		return
	var impuls := stoss(a,global_position)
	if impuls.is_zero_approx():
		return
	Schaden.melde(get_tree(), Schaden.Tat.PASSANT_ANGEFAHREN)
	_angefahren(a,impuls)


static func stoss(a: VehicleBody3D, ort: Vector3) -> Vector3:
	var v := a.linear_velocity.slide(Vector3.UP)
	if v.length_squared()<9.0: return Vector3.ZERO
	var h: Vector3 = a.halbe_huelle
	var lokal := a.to_local(ort)-Vector3.UP*h.y
	var schritt := a.global_basis.inverse()*v/Engine.physics_ticks_per_second
	if not Spieler.stosskontakt(lokal,h,schritt,0.34,1.75): return Vector3.ZERO
	var rand := lokal-lokal.clamp(-h,h)
	var normal := (a.global_basis*rand.slide(Vector3.UP)).slide(Vector3.UP).normalized()
	var tempo := v.dot(normal)
	return normal*tempo if tempo>=0.8 else Vector3.ZERO


func _angefahren(a: VehicleBody3D, impuls: Vector3) -> void:
	_kontaktwagen = a
	add_collision_exception_with(a)
	var tempo := impuls.length()
	var normal := impuls.normalized()
	# Die senkrechte Komponente am Kontakt entscheidet. Ein Streifen an
	# der Seite wirkt schwächer als ein frontaler Treffer bei gleichem Tacho.
	verletze(clampf(0.62*tempo*tempo,4.0,130.0),normal,Schaden.Art.ANPRALL,tempo)


func tempo_jetzt() -> float:
	return _tempo_jetzt if not ist_ausgeschaltet() else 0.0
