extends SceneTree
## Die Eingaben gehen ausschließlich an das Testobjekt. Die Stadt erhält
## weder Tastendrücke noch künstliche Controller oder getrennte Geräte.
const Geraete := preload("res://scripts/minispiele/geraete.gd")


func _initialize() -> void:
	_lauf.call_deferred()


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	await process_frame
	var ok := pruefe()
	await process_frame
	quit(0 if ok and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED else 1)


## Auch aus dem gemeinsamen Rauchtest aufrufbar.
static func pruefe() -> bool:
	return Probe.new().lauf()


class Probe:
	var g := Geraete.new()
	var pads := PackedInt32Array([3, 7])
	var meldungen := []
	var verloren := []
	var anzahl := 0
	var fehler := 0

	func _probe(name: String, ok: bool) -> void:
		anzahl += 1
		if not ok:
			fehler += 1
		print("MINISPIELGERAETE ", name, " ok=", ok)

	func _taste(code: Key, an := true, echo := false) -> InputEventKey:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = an
		e.echo = echo
		return e

	func _maus(code: MouseButton, an := true) -> InputEventMouseButton:
		var e := InputEventMouseButton.new()
		e.button_index = code
		e.position = Vector2(700,300)
		e.pressed = an
		return e

	func _pad(id: int, code: JoyButton, an := true) -> InputEventJoypadButton:
		var e := InputEventJoypadButton.new()
		e.device = id
		e.button_index = code
		e.pressed = an
		return e

	func _achse(id: int, achse: JoyAxis, wert: float) -> InputEventJoypadMotion:
		var e := InputEventJoypadMotion.new()
		e.device = id
		e.axis = achse
		e.axis_value = wert
		return e

	func _aktion(i: int, name: String, an: InputEvent, aus: InputEvent) -> void:
		meldungen.clear()
		g.ereignis(an)
		g.ereignis(an)
		var gehalten := g.haelt(i,name) and not g.haelt(1-i,name)
		g.ereignis(aus)
		g.ereignis(aus)
		_probe("%d_%s" % [i,name], gehalten and not g.haelt(i,name) and meldungen == [[i,name,true],[i,name,false]])

	func lauf() -> bool:
		var vorher := InputMap.get_actions()
		g.aktion.connect(func(i: int, name: String, an: bool): meldungen.append([i,name,an]))
		g.getrennt.connect(func(i: int): verloren.append(i))
		_probe("allein",g.zuordnen([-1],pads) and not g.ereignis(_pad(3,JOY_BUTTON_A)))
		_probe("allein_pad",g.zuordnen([7],pads) and not g.ereignis(_taste(KEY_W)))
		_probe("gemischt",g.zuordnen([-1,3],pads))
		_probe("ungueltig",not g.zuordnen([7,7],pads) and not g.zuordnen([-1,-1],pads)
				and not g.zuordnen([-1,2],pads) and not g.zuordnen([],pads)
				and not g.zuordnen([-1,3,7],pads) and not g.zuordnen([-2],pads))
		_bewegen()
		_aktionen()
		_zwei_pads()
		_trennung()
		_probe("eingabekarte",vorher == InputMap.get_actions())
		print("MINISPIELGERAETE Ende Proben=",anzahl," Fehler=",fehler)
		return fehler == 0

	func _bewegen() -> void:
		var kuenstlich := _taste(KEY_W)
		kuenstlich.device = 77
		_probe("stadttasten",not g.ereignis(kuenstlich) and g.bewegung(0) == Vector2.ZERO)
		_probe("ziel_neutral",g.ziel(0,Vector2(350,480)) == Vector2.ZERO)
		g.ereignis(_taste(KEY_W))
		g.ereignis(_taste(KEY_D))
		g.ereignis(_achse(3,JOY_AXIS_LEFT_X,-0.12))
		_probe("diagonale_totzone",g.bewegung(0).is_equal_approx(Vector2(1,-1).normalized()) and g.bewegung(1) == Vector2.ZERO)
		g.ereignis(_achse(3,JOY_AXIS_LEFT_X,-0.5))
		_probe("halber_stick",is_equal_approx(g.bewegung(1).x,-0.32 / 0.82))
		g.ereignis(_achse(3,JOY_AXIS_RIGHT_Y,1.0))
		var e := InputEventMouseMotion.new()
		e.position = Vector2(500,400)
		g.ereignis(e)
		_probe("ziele",g.ziel(0,Vector2(200,400)) == Vector2.RIGHT and g.ziel(1) == Vector2.DOWN)
		g.ereignis(_taste(KEY_W,false))
		g.ereignis(_taste(KEY_D,false))
		_probe("loslassen",g.bewegung(0) == Vector2.ZERO and g.bewegung(1).x < 0)
		g.leeren()
		_probe("pause",g.bewegung(1) == Vector2.ZERO and g.ziel(0) == Vector2.ZERO and g.ziel(1) == Vector2.ZERO)

	func _aktionen() -> void:
		_aktion(0,"wurf",_maus(MOUSE_BUTTON_LEFT),_maus(MOUSE_BUTTON_LEFT,false))
		_aktion(0,"finte",_maus(MOUSE_BUTTON_RIGHT),_maus(MOUSE_BUTTON_RIGHT,false))
		var tasten := {"pass":KEY_E,"sprung":KEY_SPACE,"block":KEY_Q,"steal":KEY_F,"crossover":KEY_C,"dribbling":KEY_R}
		for name in tasten:
			_aktion(0,name,_taste(tasten[name]),_taste(tasten[name],false))
		_aktion(1,"wurf",_achse(3,JOY_AXIS_TRIGGER_RIGHT,1.0),_achse(3,JOY_AXIS_TRIGGER_RIGHT,0.0))
		_aktion(1,"finte",_achse(3,JOY_AXIS_TRIGGER_LEFT,1.0),_achse(3,JOY_AXIS_TRIGGER_LEFT,0.0))
		var knoepfe := {"pass":JOY_BUTTON_A,"sprung":JOY_BUTTON_Y,"block":JOY_BUTTON_RIGHT_SHOULDER,
				"steal":JOY_BUTTON_X,"crossover":JOY_BUTTON_B,"dribbling":JOY_BUTTON_LEFT_SHOULDER}
		for name in knoepfe:
			_aktion(1,name,_pad(3,knoepfe[name]),_pad(3,knoepfe[name],false))
		_probe("echo",not g.ereignis(_taste(KEY_E,true,true)) and not g.haelt(0,"pass"))
		meldungen.clear()
		for wert in [0.0,0.39,0.65,0.52,0.58,0.9,0.4,0.1]:
			g.ereignis(_achse(3,JOY_AXIS_TRIGGER_RIGHT,wert))
		_probe("wurftiming",meldungen == [[1,"wurf",true],[1,"wurf",false]])
		_probe("reserviert",not g.umbelegen(0,"pass",_taste(KEY_A)) and not g.umbelegen(1,"pass",_pad(3,JOY_BUTTON_START)))
		_probe("tauschen",g.umbelegen(0,"pass",_taste(KEY_R)) and g.belegung(0).contains("R   Pass"))
		_aktion(0,"pass",_taste(KEY_R),_taste(KEY_R,false))
		_aktion(0,"dribbling",_taste(KEY_E),_taste(KEY_E,false))

	func _zwei_pads() -> void:
		_probe("zwei_pads",g.zuordnen([7,3],pads))
		_probe("fremde",not g.ereignis(_maus(MOUSE_BUTTON_LEFT)) and not g.ereignis(_taste(KEY_E)) and not g.ereignis(_pad(4,JOY_BUTTON_A)))
		g.ereignis(_achse(7,JOY_AXIS_LEFT_X,-1.0))
		g.ereignis(_achse(3,JOY_AXIS_LEFT_X,1.0))
		_probe("gegenlauf",g.bewegung(0) == Vector2.LEFT and g.bewegung(1) == Vector2.RIGHT)
		_probe("falscher_platz",not g.umbelegen(0,"pass",_pad(3,JOY_BUTTON_X)))
		_probe("eigene_taste",g.umbelegen(0,"pass",_pad(7,JOY_BUTTON_X)) and g.belegung(0) != g.belegung(1))
		meldungen.clear()
		g.ereignis(_pad(7,JOY_BUTTON_X))
		g.ereignis(_pad(3,JOY_BUTTON_A))
		g.ereignis(_pad(7,JOY_BUTTON_X,false))
		_probe("beide_paesse",meldungen == [[0,"pass",true],[1,"pass",true],[0,"pass",false]] and g.haelt(1,"pass"))

	func _trennung() -> void:
		g.verbindung(6,false)
		_probe("fremde_trennung",verloren.is_empty() and g.haelt(1,"pass"))
		g.ereignis(_achse(7,JOY_AXIS_TRIGGER_RIGHT,1.0))
		meldungen.clear()
		g.verbindung(3,false)
		g.verbindung(3,false)
		_probe("meldung",verloren == [1] and g.hinweis().contains("Spieler 2"))
		_probe("kein_fehlwurf",not g.haelt(0,"wurf") and not g.haelt(1,"pass") and meldungen.is_empty())
		g.verbindung(3,true)
		_probe("keine_uebernahme",not g.ereignis(_pad(3,JOY_BUTTON_A)) and not g.ereignis(_pad(7,JOY_BUTTON_X)) and g.bewegung(0) == Vector2.ZERO)
		_probe("neuwahl",g.zuordnen([7,3],pads) and g.hinweis().is_empty())
		_aktion(0,"pass",_pad(7,JOY_BUTTON_X),_pad(7,JOY_BUTTON_X,false))
