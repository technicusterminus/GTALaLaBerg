extends Node
## Während des Spielens tippen. N bleibt außerhalb der Folge die Wettertaste.
const FOLGE := [KEY_B, KEY_I, KEY_N, KEY_I]
const BONUS := 10_000_000
const PAUSE_MS := 5000

var _stelle := 0
var _bis := 0
@onready var _hud := get_parent() as Hud
@onready var _welt := get_parent().get_parent()


func _ready() -> void:
	set_process(false)


func _frei() -> bool:
	if not _hud.visible or not is_instance_valid(_hud.ziel) or get_tree().paused:
		return false
	if _welt.auto == null or _welt.spieler.gesperrt or _welt.spieler.leben <= 0.0:
		return false
	if _welt.karte.voll or _welt.karte.menue_offen or Waffenrad.offen:
		return false
	var fokus := get_viewport().gui_get_focus_owner()
	return not (fokus is LineEdit or fokus is TextEdit)


func _abbruch() -> void:
	_stelle = 0
	set_process(false)


func _notification(was: int) -> void:
	if was == NOTIFICATION_PAUSED or was == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_abbruch()


# Nur während einer angefangenen Eingabe auch Menüwechsel am Pad erkennen.
func _process(_delta: float) -> void:
	if Time.get_ticks_msec() > _bis or not _frei():
		_abbruch()


func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	var taste: Key = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
	if taste == KEY_SHIFT:
		return
	if _stelle == 0 and taste != KEY_B:
		return
	if e.ctrl_pressed or e.alt_pressed or e.meta_pressed or not _frei():
		_abbruch()
		return
	var jetzt := Time.get_ticks_msec()
	if jetzt > _bis or taste == KEY_B:
		_stelle = 0
	if taste != FOLGE[_stelle]:
		_abbruch()
		return
	_stelle += 1
	_bis = jetzt + PAUSE_MS
	if _stelle == 1:
		# B kurz tippen oder für die Kasse halten. Nur die Folge ab I übernehmen.
		set_process(true)
		return
	get_viewport().set_input_as_handled()
	if _stelle == FOLGE.size():
		_abbruch()
		Konto.gutschrift(BONUS)
		_hud.zeige_rueckmeldung("BINI   ·   +10.000.000 €")
