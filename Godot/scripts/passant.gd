class_name Passant
extends AnimatableBody3D
## Ein Fussgaenger auf einer festen Route, hin und zurueck. Nahe der Kamera
## läuft eine animierte Figur, in der Ferne eine einfachere Darstellung. Treffer lassen ihn
## stolpern, zehn Paintballs oder ein Anprall legen ihn um, nach einer Weile
## steht er wieder auf. Gemeldet wird jede Tat an die Polizei.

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
static var _letzter_aufbau := -1
static var _mesh: ArrayMesh
static var _materialien: Array[StandardMaterial3D] = []

var weg := Wegfolger.new()
var tempo_ms := 1.3
var begleitung: Passant
var halt_am_ziel := Vector2.ZERO
var farbe := 0
var modellwunsch := -1  ## Optionaler Index in Figur.MENSCHEN für feste Rollen.
## Grundmodelle (Figur.GRUNDMODELLE) nach Haeufigkeit: Mann, Frau, Kind ... Arbeiter selten.
const MISCHUNG := [0, 2, 0, 2, 3, 4, 5, 6, 7, 8, 9, 2, 0, 9, 8, 1, 2, 4, 6, 5]
var leben := 100.0

var _gier := 0.0
var _panik_bis := 0.0       ## bis dahin rennt die Figur vor Schuessen davon
var _pause_bis := 0.0       ## bis dahin bleibt sie stehen (schaut, telefoniert ...)
var _naechste_pause := randf_range(15.0, 50.0)
var _versatz := Vector3.ZERO   ## seitliches Ausweichen vor Autos
var _takt_versatz := 0
var _fern_takt := 1
var _tempo_jetzt := 0.0   ## m/s, fuer Schritte (stadtklang.gd)
var _fern_rest := 0.0   ## gesammelte Zeit fuer weit entfernte Passanten
const AUSWEICHRADIUS := 9.0
static var _fahrbare_wagen: Array = []
static var _autos_schritt := -1
var _versatz_ziel := Vector3.ZERO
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
	_gespraech_text.text = text
	_gespraech_text.position.y = 1.64 if _platz_bank and platzphase == Platzphase.HALT else 2.12
	_gespraech_text.visible = not text.is_empty()


func gespraech_beenden() -> void:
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
	if _figur == null and abstand < FIGUR_NAH and _figuren_zahl < FIGUR_MAX and Figur.verfuegbar():
		# Wer auf der Strasse geht: alle zehn Grundmodelle, Arbeiter seltener, Kinder mit dabei.
		# Mehrere Physiktakte können in dasselbe Bild fallen. Große Skelette
		# einzeln einstellen; der übrige Verkehr läuft währenddessen weiter.
		var bild := Engine.get_process_frames()
		if bild == _letzter_aufbau:
			_lod_takt = 0.0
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
		_instanz.visible = false
	elif _figur != null and abstand > FIGUR_FERN:
		set_process(false)
		_figur.queue_free()
		_figur = null
		_figuren_zahl -= 1
		_instanz.visible = true


func _exit_tree() -> void:
	if _figur != null:
		_figuren_zahl -= 1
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
	elif in_panik():
		_figur.spiele("Run", 1.1)
	elif _figur.mensch_name == "Rollstuhlfahrer":
		_figur.spiele("Sitzen_Reden" if jetzt < _pause_bis else "Sitzen")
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
	gespraech_beenden()
	_platz_abbrechen()
	_pause_bis = 0.0
	# Auf der Route in die Richtung laufen, die vom Knall wegfuehrt.
	if weg.blick != Vector3.ZERO and weg.blick.dot(weg_vom_knall) < 0.0:
		weg.richtung = -weg.richtung


func in_panik() -> bool:
	return _jetzt() < _panik_bis


## Naht ein Auto schnell, tritt die Figur zur Seite (weg von seiner Fahrlinie).
func _weiche_aus() -> void:
	if (Engine.get_physics_frames() + _takt_versatz) % 4 != 0:
		return
	if Engine.get_physics_frames() != _autos_schritt:
		_autos_schritt = Engine.get_physics_frames()
		_fahrbare_wagen = get_tree().get_nodes_in_group("auto")
	_versatz_ziel = Vector3.ZERO
	var hier := global_position
	# Die zusätzliche Wagenlänge deckt die Differenz zwischen Routenstand
	# und der vom Physikserver zuletzt übernommenen Lage ab.
	var wagen := Verkehrsauto.umgebung(hier, AUSWEICHRADIUS + 6.0)
	wagen.append_array(_fahrbare_wagen)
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


## Paintball-Treffer: kurz stolpern, die Polizei erfaehrt davon. Ein Paintball
## tut weh, mehr nicht; erst der zehnte legt jemanden um.
func erhalte_farbe(_farbe: Color, richtung: Vector3) -> void:
	_stolpert_bis = _jetzt() + 1.6
	Schaden.melde(get_tree(), Schaden.Tat.PASSANT_BESCHOSSEN)
	verletze(11.0, richtung, Schaden.Art.BESCHUSS)


func verletze(schaden: float, richtung: Vector3, art: Schaden.Art) -> void:
	if ist_ausgeschaltet():
		return
	gespraech_beenden()
	_platz_abbrechen()
	leben -= schaden
	var dauer := 2.5 if art == Schaden.Art.ANPRALL else 1.6
	# Angefahren oder umgeworfen: mit echtem Koerper fliegt, faellt und rollt die Figur.
	var wucht := art == Schaden.Art.ANPRALL or art == Schaden.Art.SPRENGUNG or leben <= 0.0
	if wucht and _figur != null and _figur.echt:
		var r := Vector3(richtung.x, 0.0, richtung.z)
		r = r.normalized() if r.length_squared() > 0.0001 else Vector3.FORWARD
		var tempo := remap(clampf(schaden, 10.0, 110.0), 10.0, 110.0, 2.5, 11.0)
		_figur.ragdoll(r * tempo + Vector3.UP * tempo * 0.35)
		dauer = maxf(dauer, 4.0)
	_stolpert_bis = maxf(_stolpert_bis, _jetzt() + dauer)
	if leben > 0.0:
		return
	# Umfallen: zur Seite legen, in Stossrichtung ein Stueck rutschen und eine
	# Weile liegen bleiben. Kein Ragdoll, die Figur haengt an einer Route.
	leben = 0.0
	_liegt_bis = _jetzt() + 14.0
	if _figur != null and _figur.liegt():
		print("LALABERG_PASSANT ragdoll art=%d" % art)
		return
	var stoss := Vector3(richtung.x, 0.0, richtung.z)
	stoss = stoss.normalized() if stoss.length_squared() > 0.0001 else Vector3.FORWARD
	_gier = atan2(-stoss.x, -stoss.z)
	_instanz.rotation = Vector3(0, 0, deg_to_rad(86.0))
	_instanz.position.y = 0.3
	weg.ort += stoss * 0.7
	_setze_lage(weg.ort)
	print("LALABERG_PASSANT umgefallen art=%d" % art)


## Bei einem AnimatableBody3D mit sync_to_physics die ganze Transformation auf
## einmal setzen (siehe Verkehrsauto._setze_transform).
func _setze_lage(ort: Vector3) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, _gier), ort)


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


func _physics_process(delta_ein: float) -> void:
	# Die Silhouette endet bei 250 m. Außerhalb davon läuft die Route mit
	# derselben zurückgelegten Zeit weiter. Nah bleiben Gestik und Schritte flüssig.
	_fern_rest += delta_ein
	# Entfernung erst beim fälligen Schritt prüfen, auch nach einem Kamerawechsel
	# bleibt die verstrichene Simulationszeit erhalten.
	if _figur == null and _fern_takt > 1 and (Engine.get_physics_frames()+_takt_versatz)%_fern_takt != 0:
		return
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
	var delta := _fern_rest
	_fern_rest = 0.0
	var jetzt := _jetzt()
	_pruefe_figur(delta)
	_pruefe_anprall(jetzt)
	if _figur != null and _figur.liegt() and jetzt >= _stolpert_bis and (not ist_ausgeschaltet() or jetzt >= _liegt_bis):
		var wo := _figur.aufstehen()
		if not is_nan(wo.x):
			weg.ort = Vector3(wo.x, weg.ort.y, wo.z) if Vector2(wo.x - weg.ort.x, wo.z - weg.ort.z).length() < 12.0 else weg.ort
	if ist_ausgeschaltet():
		if jetzt < _liegt_bis:
			return
		leben = 100.0
		_instanz.rotation = Vector3.ZERO
		_instanz.position.y = 0.875
	if not weg.gueltig():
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
	var tempo := tempo_ms*faktor
	if not rollt and not in_panik() and jetzt>=_stolpert_bis:
		tempo = move_toward(_tempo_jetzt,tempo,delta*(4.0 if tempo>_tempo_jetzt else 5.6))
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


## Angefahren: der Spieler sitzt in einem Wagen und ist schneller als Schritttempo
## bis auf Stossstangenbreite heran. Schaden nach Tempo: ab 30 km/h wird es
## ernst, ab 70 legt es jeden um.
static var _spieler_tick := -1
static var _spielerwagen: Array[Node] = []
static var _kam_ort := Vector3.ZERO
static var _kam_schritt := -1


func _kameraabstand_quadrat() -> float:
	if Engine.get_physics_frames() != _kam_schritt:
		_kam_schritt = Engine.get_physics_frames()
		var kam := get_viewport().get_camera_3d()
		if kam != null:
			_kam_ort = kam.global_position
	return global_position.distance_squared_to(_kam_ort)


func _pruefe_anprall(jetzt: float) -> void:
	if jetzt < _stolpert_bis:
		return
	if _spieler_tick != Engine.get_physics_frames():
		_spieler_tick = Engine.get_physics_frames()
		_spielerwagen = get_tree().get_nodes_in_group("spielerauto")
	for a: Node3D in _spielerwagen:
		if not is_instance_valid(a) or global_position.distance_squared_to(a.global_position)>14.0:
			continue
		var v: Vector3 = a.geschwindigkeit_ms()
		var weg_zum := global_position - a.global_position
		if v.length() <= 4.0 or Vector2(weg_zum.x, weg_zum.z).length() >= 2.6 \
				or absf(weg_zum.y) >= 2.5:
			continue
		Schaden.melde(get_tree(), Schaden.Tat.PASSANT_ANGEFAHREN)
		var kmh := v.length() * 3.6
		verletze(remap(clampf(kmh, 15.0, 70.0), 15.0, 70.0, 12.0, 110.0),
				Vector3(weg_zum.x, 0, weg_zum.z).normalized(), Schaden.Art.ANPRALL)
		return


func tempo_jetzt() -> float:
	return _tempo_jetzt if not ist_ausgeschaltet() else 0.0
