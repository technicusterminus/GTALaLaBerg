extends SceneTree
## Der Aufbau stellt Figuren und Wurfpositionen auf. Es werden weder
## Punkte gesetzt noch die Auswertung oder der Seitenwechsel simuliert.
const Geraete := preload("res://scripts/minispiele/geraete.gd")
const Spiel := preload("res://scripts/minispiele/ballspiel.gd")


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


static func pruefe() -> bool:
	return Probe.new().lauf()


class Probe:
	var spiel := Spiel.new()
	var fehler := 0
	var proben := 0
	var klang := []
	var koerbe := []

	func _probe(name: String, ok: bool, wert: Variant = "") -> void:
		proben += 1
		if not ok:
			fehler += 1
		print("BALLSPIEL ",name," ok=",ok," ",wert)

	func lauf() -> bool:
		spiel.ton.connect(func(name: String, _ort: Vector3): klang.append(name))
		spiel.korb.connect(func(team: int, wert: int): koerbe.append([team,wert]))
		_start()
		_koerbe()
		_kontakt()
		_tricks()
		_abwehr()
		_partien()
		kooperation()
		_teamspiel()
		_kooppartie()
		print("BALLSPIEL Ende Proben=",proben," Fehler=",fehler)
		return fehler == 0

	func _start() -> void:
		_probe("Start",spiel.neu([0,1]) and spiel.feld.size()==2 and spiel.besitz==0)
		var tief := INF
		var hoch := 0.0
		for i in 120:
			spiel.schritt(Spiel.TAKT)
			tief = minf(tief,spiel.ball.y)
			hoch = maxf(hoch,spiel.ball.y)
		_probe("Dribbeln",tief < 0.16 and hoch > 1.0 and "ball" in klang,[tief,hoch])
		var b := Spiel.new()
		b.neu([0,1])
		spiel.neu([0,1])
		for f in [spiel,b]:
			f.lenken(0,Vector3.LEFT,Vector3.RIGHT)
		for i in 30:
			spiel.schritt(1.0/30)
			b.schritt(1.0/60)
			b.schritt(1.0/60)
		_probe("Takt",spiel.feld[0].ort.is_equal_approx(b.feld[0].ort) and spiel.ball.is_equal_approx(b.ball),spiel.feld[0].ort)
		_probe("NurPlatz0",spiel.feld[1].tempo.is_zero_approx() and spiel.feld[0].blick.x > 0.99)
		spiel.aktion(0,"wurf",true)
		spiel.schritt(0.45)
		_probe("Halten",spiel.besitz == 0 and spiel.feld[0].wurfzeit > 0.44)
		spiel.abbrechen()
		spiel.aktion(0,"wurf",false)
		_probe("Pause",spiel.besitz == 0 and spiel.feld[0].wurfzeit == 0.0)

	func _aufstellen(i: int, abstand := 2.4) -> void:
		spiel.neu([0,1])
		var richtung := Vector3.FORWARD if i == 0 else Vector3.BACK
		spiel.feld[i].ort = richtung*(8.6-abstand)
		spiel.feld[1-i].ort = -richtung*3
		spiel._nehmen(i)

	func _werfen(i: int, zeit := 0.68) -> void:
		spiel.aktion(i,"wurf",true)
		spiel.schritt(zeit)
		spiel.aktion(i,"wurf",false)

	func _koerbe() -> void:
		for i in 2:
			koerbe.clear()
			_aufstellen(i)
			_werfen(i)
			spiel.schritt(0.43)
			_probe("Parabel%d"%i,spiel.besitz < 0 and spiel.ball.y > 3.05,spiel.ball)
			spiel.schritt(2.1)
			_probe("Korb%d"%i,spiel.punkte[i] == 1 and koerbe == [[i,1]] and "netz" in klang,spiel.punkte)
			_probe("Seitenwechsel%d"%i,spiel.besitz == 1-i,spiel.besitz)
		for distanz in [4.42,4.44]:
			_aufstellen(0,distanz)
			_werfen(0)
			spiel.schritt(1.3)
			_probe("Distanz_%.2f"%distanz,spiel.punkte[0] == (1 if distanz < 4.43 else 2),spiel.punkte)
		_aufstellen(0)
		_werfen(0)
		var gut := spiel.streuung
		_aufstellen(0)
		_werfen(0,0.12)
		_probe("Timing",spiel.streuung > gut+0.5,spiel.streuung)
		_aufstellen(0,6.6)
		_werfen(0)
		_probe("Weite",spiel.streuung > gut+0.04,spiel.streuung)
		_aufstellen(0)
		spiel.lenken(0,Vector3.RIGHT,Vector3.ZERO)
		_werfen(0)
		_probe("Bewegung",spiel.streuung > gut+0.02,spiel.streuung)
		_aufstellen(0)
		spiel.feld[1].ort = spiel.feld[0].ort + Vector3.RIGHT
		_werfen(0)
		_probe("Druck",spiel.streuung > gut+0.07,spiel.streuung)

	func _kontakt() -> void:
		_aufstellen(0)
		spiel.ball = spiel.zielkorb(0) + Vector3.DOWN*0.2
		spiel._los(Vector3.UP*3.0,true)
		spiel.schritt(0.18)
		_probe("VonUnten",spiel.ball.y > 3.05 and spiel.punkte == [0,0])
		spiel.schritt(0.7)
		_probe("VonUntenZurueck",spiel.ball.y < 3.05 and spiel.punkte == [0,0])
		_aufstellen(1)
		spiel.ball = spiel.zielkorb(1) + Vector3(0.234,0.18,0)
		spiel._los(Vector3.DOWN*2.0,true)
		spiel.schritt(0.05)
		_probe("Ring","ring" in klang and spiel._flug.y > 0,spiel._flug)
		_aufstellen(0)
		spiel.ball = Vector3(0.51,3.55,-8.70)
		spiel._los(Vector3.FORWARD*4.0,true)
		spiel.schritt(0.08)
		_probe("Brett","brett" in klang and spiel._flug.z > 0,spiel._flug)
		_aufstellen(0)
		spiel.ball = Vector3(0,0.22,0)
		spiel._los(Vector3.DOWN*2.0,false)
		spiel.schritt(0.08)
		_probe("Boden",spiel.ball.y > 0.12 and spiel._flug.y > 0,spiel._flug)
		spiel.lenken(1,Vector3.FORWARD,Vector3.ZERO)
		spiel.schritt(0.7)
		_probe("Rebound",spiel.besitz == 1,spiel.besitz)

	func _tricks() -> void:
		for name in ["dribbling","finte","crossover","sprung"]:
			_aufstellen(0)
			spiel.aktion(0,name,true)
			spiel.schritt(0.19)
			_probe(name,spiel.feld[0].aktion == name and spiel.feld[0].zeit > 0.18 and spiel.besitz == 0)
		var reaktion := false
		for i in 10:
			spiel.neu([0],1,0,45+i)
			spiel.feld[1].ort = spiel.feld[0].ort + Vector3.FORWARD
			spiel.aktion(0,"finte",true)
			if spiel.feld[1].aktion == "irritiert":
				reaktion = true
				break
		_probe("FinteKI",reaktion)

	func _abwehr() -> void:
		_aufstellen(0)
		spiel.feld[1].ort = spiel.feld[0].ort + Vector3.FORWARD
		spiel.aktion(1,"steal",true)
		spiel.schritt(0.15)
		_probe("StealFrei",spiel.besitz == -1,spiel.besitz)
		spiel.schritt(0.13)
		_probe("StealBesitz",spiel.besitz == 1,spiel.besitz)
		_aufstellen(0)
		spiel.feld[1].ort = spiel.feld[0].ort + Vector3.FORWARD
		spiel.aktion(0,"wurf",true)
		spiel.schritt(0.42)
		spiel.aktion(1,"block",true)
		spiel.schritt(0.26)
		spiel.aktion(0,"wurf",false)
		spiel.schritt(0.04)
		_probe("AbfaelschenOhneKameraschwenk",spiel.angriff() == 0 and spiel.besitz == -1,spiel.angriff())
		_probe("Block",spiel.feld[1].ort.y > 0.45 and spiel._flug.z > 0 and not spiel._wurf,spiel._flug)

	func _partien() -> void:
		for stufe in 3:
			spiel.neu([],1,stufe)
			spiel.lenken(1,Vector3.RIGHT,Vector3.RIGHT)
			spiel.aktion(0,"wurf",true)
			_probe("KI_Eingabe%d"%stufe,spiel.feld[1].absicht.is_zero_approx() and spiel.feld[0].aktion != "laden")
			for i in 3600:
				spiel.schritt(0.10)
				if spiel.sieger >= 0: break
			_probe("Sieg%d"%stufe,spiel.sieger >= 0 and spiel.punkte.max() >= 11,[spiel.punkte,spiel.spielzeit,spiel.besitz,spiel.ball])
			var ende := spiel.spielzeit
			spiel.schritt(1.0)
			_probe("Ende%d"%stufe,spiel.spielzeit == ende)
		spiel.neu()
		_probe("Neustart",spiel.punkte == [0,0] and spiel.besitz == 0 and spiel.sieger == -1 and spiel.spielzeit == 0.0)


	func _pass(g: RefCounted, pad: bool) -> void:
		for an in [true,false]:
			if pad:
				var p := InputEventJoypadButton.new()
				p.device = 5
				p.button_index = JOY_BUTTON_A
				p.pressed = an
				g.ereignis(p)
			else:
				var t := InputEventKey.new()
				t.physical_keycode = KEY_E
				t.pressed = an
				g.ereignis(t)


	func kooperation() -> void:
		var g := Geraete.new()
		g.zuordnen([-1,5],PackedInt32Array([5]))
		g.aktion.connect(func(i: int, name: String, an: bool):
			spiel.aktion([0,2][i],name,an))
		spiel.neu([0,2],2)
		_probe("BruderKoop",spiel.feld[0].mensch and spiel.feld[2].mensch and not spiel.feld[1].mensch and not spiel.feld[3].mensch)
		_pass(g,false)
		spiel.schritt(0.13)
		_probe("PassFliegt",spiel.besitz == -1 and spiel._passziel == 2 and spiel.feld[0].aktion == "pass",spiel.ball)
		spiel.schritt(0.29)
		_probe("TastaturAnPad",spiel.besitz == 2,spiel.besitz)
		_pass(g,true)
		spiel.schritt(0.41)
		_probe("PadAnTastatur",spiel.besitz == 0,spiel.besitz)
		spiel.neu([0,2],2)
		spiel.feld[1].ort = Vector3(0,0,1.9)
		_pass(g,false)
		spiel.schritt(0.16)
		_probe("Abgefangen",spiel.besitz == 1,spiel.besitz)
		spiel.neu([0,2],2)
		g.zuordnen([8,5],PackedInt32Array([5,8]))
		_pass(g,true)
		_probe("ZweitesPadHatKeinenBall",spiel.besitz == 0)
		for an in [true,false]:
			var p := InputEventJoypadButton.new()
			p.device = 8
			p.button_index = JOY_BUTTON_A
			p.pressed = an
			g.ereignis(p)
		spiel.schritt(0.41)
		_probe("PadAnPad",spiel.besitz == 2,spiel.besitz)
		spiel.neu([0],2)
		spiel.schritt(0.06)
		_probe("KI_Position",spiel.feld[2].auftrag == "Freilaufen" and spiel.feld[1].auftrag == "Verteidigen" and spiel.feld[3].auftrag == "Passweg")
		spiel.neu([],2)
		spiel.feld[2].ort = Vector3(1.65,0,-6.0)
		spiel.feld[1].ort = Vector3(-4.2,0,-2.0)
		spiel.feld[3].ort = Vector3(4.2,0,-2.0)
		spiel.schritt(0.29)
		_probe("KI_Pass",spiel._passziel == 2 and spiel.besitz == -1,spiel._passziel)


	func _teamspiel() -> void:
		spiel.neu([],2)
		for i in 4800:
			spiel.schritt(0.1)
			if spiel.sieger >= 0: break
		_probe("Teamsieg",spiel.sieger >= 0 and spiel.punkte.max() >= 11,[spiel.punkte,spiel.spielzeit,spiel.besitz,spiel.ball])


	## Zwei simulierte menschliche Plätze steuern die Partie ausschließlich
	## über Bewegungsvektoren und Aktionstasten. Die anderen beiden sind KI.
	func _kooppartie() -> void:
		spiel.neu([0,2],2)
		spiel.aktion(0,"pass",true)
		spiel.aktion(0,"pass",false)
		spiel.schritt(0.41)
		var startpass := spiel.besitz == 2
		for n in 9600:
			for i in [0,2]:
				var s := spiel.feld[i]
				var ziel := spiel.zielkorb(s.team)
				var weg := ziel - s.ort
				weg.y = 0.0
				if spiel.besitz == i:
					spiel.lenken(i,weg if weg.length() > 3.8 else Vector3.ZERO,weg)
					if weg.length() < 4.0 and s.aktion != "laden":
						spiel.aktion(i,"wurf",true)
					elif s.wurfzeit >= 0.66:
						spiel.aktion(i,"wurf",false)
				elif spiel.besitz < 0:
					spiel.lenken(i,spiel.ball-s.ort,spiel.ball-s.ort)
				elif spiel.feld[spiel.besitz].team == s.team:
					var punkt := Vector3(-2.2 if i == 0 else 2.2,0,-6.1)
					spiel.lenken(i,punkt-s.ort,spiel.ball-s.ort)
				else:
					var gegner := spiel.feld[i+1].ort
					spiel.lenken(i,gegner-s.ort,gegner-s.ort)
					if gegner.distance_to(s.ort) < 1.24:
						spiel.aktion(i,"steal",true)
			spiel.schritt(0.05)
			if spiel.sieger >= 0: break
		_probe("Koopende",startpass and spiel.sieger >= 0 and spiel.punkte.max() >= 11,[spiel.punkte,spiel.spielzeit])
