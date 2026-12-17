extends Passant
## Ziel, erfasster Gehweg, Index am Ziel, Tätigkeit und Modell.
## Die Wege bleiben auch beim Rückweg auf derselben Gehwegseite.
const ZIELE := [
	[Vector2(-1469.57,-0.72),92,145,"Einkauf",3],
	[Vector2(-412.72,410.03),131,79,"Einkauf",2],
	[Vector2(-1694.22,110.68),200,6,"Besuch",7],
	[Vector2(-1379.2,161.8),92,114,"Schulweg",10],
	[Vector2(-1101.21,659.41),92,19,"Feierabend",11],
	[Vector2(-495.19,536.39),130,54,"Besuch",4],
	[Vector2(-236.28,256.83),168,54,"Laufrunde",9],
	[Vector2(331.06,106.92),13,0,"Laufrunde",0],
	[Vector2(125.66,-384.28),57,5,"Feierabend",8],
	[Vector2(-5.31,-310.55),35,19,"Laufrunde",12],
	[Vector2(-729.27,756.29),131,0,"Schulweg",10],
	[Vector2(-1365.96,-542.37),98,64,"Feierabend",11],
	[Vector2(-1200.05,451.62),108,31,"Laufrunde",9],
	[Vector2(-1283.69,-133.19),91,193,"Besuch",5],
]

var aufgabe := ""
var tasche: Node3D

func einrichten(nr: int, pfad: PackedVector3Array) -> bool:
	var plan: Array = ZIELE[nr]
	var ende: int = plan[2]
	if ende>=pfad.size() or Vector2(pfad[ende].x,pfad[ende].z).distance_to(plan[0])>1.0:
		return false
	aufgabe = plan[3]
	modellwunsch = plan[4]
	farbe = 521+nr
	var schritt := -1 if ende>pfad.size()/2 else 1
	var r := PackedVector3Array([pfad[ende]])
	var laenge := 0.0
	while ende+schritt>=0 and ende+schritt<pfad.size() and laenge<(160 if aufgabe=="Laufrunde" else 68):
		ende += schritt
		laenge += r[-1].distance_to(pfad[ende])
		r.append(pfad[ende])
	if laenge<12:
		return false
	r.reverse()
	weg.setze(r,false)
	tempo_ms = 2.65 if aufgabe=="Laufrunde" else (1.05 if modellwunsch in [4,5] else 1.42)
	halt_am_ziel = Vector2(4+nr%5,12+nr%7) if aufgabe!="Laufrunde" else Vector2(6,3)
	_naechste_pause = 150
	# Nicht alle am selben Ende ihres Weges beginnen lassen.
	for i in range(0,int(laenge*(0.82 if aufgabe=="Einkauf" else 0.17+0.1*(nr%6)))):
		weg.bewege(1.0)
	add_to_group("stadtspaziergang")
	add_to_group("tagesweg")
	return true


func _animiere(jetzt: float) -> void:
	if _figur==null:
		return
	var bereit := not ist_ausgeschaltet() and not in_panik() and jetzt>=_stolpert_bis and not _figur.liegt()
	if aufgabe=="Einkauf":
		if not is_instance_valid(tasche):
			tasche = Node3D.new()
			_figur.add_child(tasche)
			const Teile = preload("res://scripts/besorgungen.gd")
			var ton := Color("aa603a") if farbe%2 else Color("497960")
			Teile._box(tasche,Vector3(0,-0.26,0),Vector3(0.15,0.30,0.34),ton)
			for seite in [-1,1]:
				Teile._box(tasche,Vector3(0,-0.065,seite*0.07),Vector3(0.018,0.14,0.018),Color.BEIGE)
			Teile._box(tasche,Vector3.ZERO,Vector3(0.018,0.018,0.16),Color.BEIGE)
		var hand := _figur.hand_ort()
		tasche.visible = bereit and weg.richtung<0 and hand.is_finite() and jetzt>_pause_bis-halt_am_ziel.y+3
		if tasche.visible:
			tasche.global_position = hand
	if not bereit or im_gespraech() or platzphase!=Platzphase.WEG:
		super(jetzt)
		return
	if aufgabe=="Laufrunde" and _tempo_jetzt>1.9 and jetzt>=_pause_bis:
		_figur.spiele("Run",0.93)
	elif aufgabe in ["Besuch","Schulweg"] and weg.richtung<0 and jetzt<_pause_bis and jetzt>_pause_bis-1.4:
		_figur.spiele("Wave")
	else:
		super(jetzt)


func antwort() -> String:
	match aufgabe:
		"Einkauf": return "Jetzt hab ich alles. Ab nach Hause!" if weg.richtung<0 else "Ich hol noch schnell was fürs Abendessen."
		"Schulweg": return "Nach der Schule treffen wir uns am Lech!"
		"Besuch": return "Meine Schwester wartet schon auf mich."
		"Laufrunde": return "Eine Runde schaff ich noch!"
	return "Endlich Feierabend. Jetzt geht’s heim."
