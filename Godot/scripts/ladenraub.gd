extends Node
## Kurze Nebenaktion an den drei Spielkassen. Nur ein neuer Tastendruck
## am Tresen zählt. Der übrige Stadtbetrieb bleibt aktiv.
const PREISE := {1:95, 4:220, 5:145}
const TITEL := {1:"MARKT", 4:"WAFFENHANDEL", 5:"LECH & LEINEN"}
const HALTEN := 2.0
const DAUER := 100.0
var wert := 0.0
var sperren := {}
var lade
var verkauf: Figur
var _innen
var _welt
var _aktion := 0
var _meldung: PanelContainer
var _zeile: Label
var _balken: ProgressBar
var _zuletzt := -1

func _ready() -> void:
	_innen = get_parent()
	_welt = _innen.get_parent()
	if not InputMap.has_action("kassenaktion"):
		InputMap.add_action("kassenaktion")
		var taste := InputEventKey.new()
		taste.physical_keycode = KEY_B
		InputMap.action_add_event("kassenaktion", taste)
		var knopf := InputEventJoypadButton.new()
		knopf.button_index = JOY_BUTTON_Y
		knopf.device = -1
		InputMap.action_add_event("kassenaktion", knopf)
	set_physics_process(false)
	set_process_unhandled_input(false)


func aufstellen(ort: int, raum: Node3D, personal: Figur = null) -> void:
	if ort == 5:
		lade = raum.get("ladentheke")
	else:
		lade = preload("res://scripts/kassenlade.gd").new()
		raum.add_child(lade)
		lade.position = Vector3(-2.2,1.06,5.2) if ort == 1 else Vector3(-0.65,1.13,-5.48)
		lade.baue(ort)
	verkauf = personal
	if _meldung == null:
		_anzeige()
	_stelle()
	set_physics_process(true)
	set_process_unhandled_input(true)


func verlassen() -> void:
	_aktion = 0
	wert = 0.0
	verkauf = null
	lade = null
	if _meldung != null:
		_meldung.hide()
	set_process_unhandled_input(false)
	set_physics_process(not sperren.is_empty())


func blockiert(ort: int) -> bool:
	return ort in PREISE and (_aktion == ort or sperren.has(ort))


func _am_tresen() -> bool:
	if not is_instance_valid(lade) or not _innen.ort in PREISE:
		return false
	var s: Spieler = _welt.spieler
	if not s.kann_interagieren() or _welt.kamera.ziel != s or _welt.karte.voll or _welt.karte.menue_offen or Waffenrad.offen:
		return false
	var abstand: Vector3 = lade.to_local(s.global_position)
	if _innen.ort == 5 and not _innen.raum.innen(s.global_position):
		return false
	return absf(abstand.x) < 1.65 and abstand.z > 0.35 and abstand.z < 2.25 and absf(abstand.y) < 1.65


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("kassenaktion") or e.is_echo() or not _am_tresen():
		return
	get_viewport().set_input_as_handled()
	if not blockiert(_innen.ort):
		_aktion = _innen.ort
		wert = 0.0


func _physics_process(dt: float) -> void:
	for ort in sperren.keys():
		sperren[ort] -= dt
		if sperren[ort] <= 0.0:
			sperren.erase(ort)
			if _innen.ort == ort:
				_stelle()
	if not is_instance_valid(lade):
		set_physics_process(not sperren.is_empty())
		return
	var hier: int = _innen.ort
	var nah := _am_tresen()
	if _aktion != 0:
		if not nah or _aktion != hier or not Input.is_action_pressed("kassenaktion"):
			_aktion = 0
			wert = 0.0
		else:
			wert = minf(1.0, wert + dt / HALTEN)
			if wert >= 0.99999:
				wert = 0.0
				_aktion = 0
				sperren[hier] = DAUER
				Konto.gutschrift(PREISE[hier])
				_welt.polizei.ladenalarm(_innen.rueckweg)
				Schaden.rueckmeldung(get_tree(), "Alarm ausgelöst · +%d €" % PREISE[hier])
				print("LALABERG_KASSE ort=%d betrag=%d" % [hier,PREISE[hier]])
		_stelle()
	_meldung.visible = nah
	if not nah:
		return
	var sekunden := ceili(sperren.get(hier,0.0))
	_balken.visible = _aktion != 0
	_balken.value = wert
	if sekunden > 0:
		if sekunden != _zuletzt:
			_zeile.text = "%s     ·     Kasse gesperrt    %d s" % [TITEL[hier],sekunden]
	elif _aktion != 0:
		_zeile.text = "ÜBERFALL    ·    Loslassen zum Abbrechen"
	else:
		var taste := ("△" if Gamepad.playstation else "Y") if Gamepad.aktiv else "B"
		_zeile.text = "%s      %s halten    ·    Überfall" % [TITEL[hier],taste]
	_zuletzt = sekunden


func _stelle() -> void:
	var gesperrt: bool = sperren.has(_innen.ort)
	lade.stelle(wert, gesperrt)
	if is_instance_valid(verkauf):
		verkauf.spiele("Crouch_Idle" if gesperrt or wert > 0.22 else "Idle")
	_zuletzt = -1


func _anzeige() -> void:
	var ebene := CanvasLayer.new()
	ebene.layer = 3
	add_child(ebene)
	_meldung = PanelContainer.new()
	ebene.add_child(_meldung)
	_meldung.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meldung.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_meldung.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_meldung.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_meldung.offset_left = -192
	_meldung.offset_right = 192
	_meldung.offset_top = -170
	_meldung.offset_bottom = -112
	var rand := StyleBoxFlat.new()
	rand.bg_color = Color("101e2bf3")
	rand.border_color = Color("f6ae66")
	rand.border_width_left = 4
	rand.set_content_margin_all(12)
	_meldung.add_theme_stylebox_override("panel",rand)
	var spalte := VBoxContainer.new()
	_meldung.add_child(spalte)
	_zeile = Label.new()
	_zeile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zeile.add_theme_font_size_override("font_size",18)
	spalte.add_child(_zeile)
	_balken = ProgressBar.new()
	_balken.max_value = 1.0
	_balken.step = 0.001
	_balken.show_percentage = false
	_balken.custom_minimum_size = Vector2(0,7)
	var fuellung := StyleBoxFlat.new()
	fuellung.bg_color = Color("f6ae66")
	_balken.add_theme_stylebox_override("fill",fuellung)
	spalte.add_child(_balken)
	_meldung.hide()
