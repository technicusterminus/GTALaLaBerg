extends RefCounted
## Wege in Metern ab Routenanfang. Auch ein Zeitsprung ändert nur das Ziel.
const PLAENE := [
	[330, 605, 655, 840, 980, 1160],
	[445, 720, 780, 1000, 1100, 1230],
	[530, 805, 860, 1140, 1200, 1300],
	[705, 920, 980, 1250, 1330, 1410]
]
const VORHABEN := [
	["Ich muss zur Frühschicht.", "Endlich Frühstückspause.", "Zurück in die Backstube.", "Ich bring noch Semmeln vorbei."],
	["Ich muss ins Büro.", "Mittags geh ich gern ein Stück zu Fuß.", "Gleich ist die Besprechung.", "Ich brauch noch was zum Kochen."],
	["Ich sperr gleich den Laden auf.", "Zeit für einen Kaffee.", "Die Lieferung kommt gleich.", "Ich hol noch ein Paket ab."],
	["Heute hab ich Spätschicht.", "Kurz frische Luft schnappen.", "Ich löse meine Kollegin ab.", "Ich schau noch bei Freunden vorbei."]
]
const ANTWORTEN := ["Die erste Lieferung ist fast fertig.", "Ich prüfe noch den Lieferschein.",
	"Ich zähle gerade die Ware.", "Ich muss die Übergabe noch eintragen."]
var wetter: Wetter
var profil: int
var versatz: int
var meter := PackedFloat32Array([0.0])
var ziele := PackedFloat32Array()
var phase := -1
var rest := INF
var _minute := -1

func _init(w: Wegfolger, nr: int, uhr: Wetter) -> void:
	wetter = uhr
	profil = nr % 4
	versatz = (nr * 17) % 41 - 20
	for i in range(1, w.route.size()):
		meter.append(meter[-1] + w.route[i].distance_to(w.route[i-1]))
	var strecke := minf(215.0, meter[-1] * 0.88)
	var haus := clampf(position_auf_weg(w) - strecke * 0.35, 0.0, meter[-1] - strecke)
	haus += strecke * (0.03 + 0.01 * (nr % 9))
	var arbeit := haus + strecke * 0.86
	if nr % 3 == 0:
		var tausch := arbeit
		arbeit = haus
		haus = tausch
	var pause := lerpf(haus, arbeit, 0.71)
	var laden := lerpf(haus, arbeit, 0.26 + 0.04 * (nr % 6))
	ziele = PackedFloat32Array([arbeit, pause, arbeit, laden, haus, lerpf(haus, arbeit, 0.38), haus])

func position_auf_weg(w: Wegfolger) -> float:
	return meter[w.index] - w.richtung * w.ort.distance_to(w.route[w.index])

func zielphase(stunde: float) -> int:
	var zeit := floori(stunde * 60) - versatz
	var plan: Array = PLAENE[profil]
	if zeit < plan[0]:
		return 6
	for i in range(1, plan.size()):
		if zeit < plan[i]:
			return i-1
	return 5 if zeit < plan[5]+45 and zeit < 1435 else 6

func antwort() -> String:
	if phase < 0 or phase == 6:
		return "Psst, die Nachbarn schlafen schon."
	if phase == 5:
		return "Nur noch eine kleine Abendrunde."
	if phase == 4:
		return "Jetzt geht’s heim."
	if im_dienst():
		return ANTWORTEN[profil]
	return VORHABEN[profil][phase]


func im_dienst() -> bool:
	return phase in [0,2] and rest < 0.1

func plane(w: Wegfolger) -> void:
	var minute := floori(wetter.stunde * 60)
	if minute != _minute:
		_minute = minute
		phase = zielphase(wetter.stunde)
	var delta := ziele[phase] - position_auf_weg(w)
	rest = absf(delta)
	if rest > 0.01 and delta * w.richtung < 0:
		w.index = clampi(w.index - w.richtung, 0, w.route.size()-1)
		w.richtung *= -1

func eilfaktor() -> float:
	return (1.08 if phase in [0,2] else (0.90 if phase == 5 else 1.0)) + wetter.regen * 0.19
