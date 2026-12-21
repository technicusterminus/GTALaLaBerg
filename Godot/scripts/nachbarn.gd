extends "res://scripts/tagesweg.gd"

const LEUTE := [
	["Mira",3,1.30,"Einkauf","Die Semmeln sind noch warm. Willst du eine?","Ich muss noch Milch für den Pfannkuchenteig holen."],
	["Toni",7,1.52,"Paket","Die letzte Lieferung, dann ist Feierabend.","Gestern hat der Nachbar das Paket angenommen."],
	["Elif",4,1.03,"Blumen","Die hier sind für meine Schwester im Klinikum.","Hoffentlich haben die noch ihre Lieblingsfarbe."],
	["Ben",10,1.72,"Schulweg","Die anderen sind schon am Sportplatz.","Ich hab heute früher aus."],
	["Rosa",5,0.94,"Einkauf","Am Markt gibt’s heute Zwetschgen.","Ich backe nachher einen ganzen Blechkuchen."],
	["Niko",9,2.77,"Laufrunde","Noch bis zum Wehr und zurück!","Bergauf ist die Strecke ganz schön gemein."],
	["Samira",2,1.17,"Blumen","Die Sonnenblumen kommen ans Küchenfenster.","Am Lech ist es heute schön kühl."],
	["Max",0,2.48,"Laufrunde","Ich laufe immer vor der Arbeit.","Meine Bestzeit ist heute wohl nicht drin."],
	["Anni",12,1.46,"Paket","Für den Laden an der Ecke. Wo ist der Eingang?","Zustellung geschafft. Zeit für einen Kaffee."],
	["Luis",6,1.11,"Besuch","Mein Opa wartet am Brunnen.","Das Glockenspiel hört man bis hierher."],
	["Nora",8,1.39,"Einkauf","Ich suche frischen Schnittlauch.","Der Salat ist fürs Grillen heute Abend."],
	["Piet",11,1.61,"Paket","Kannst du mir kurz die Tür aufhalten?","Ich muss noch zur Post, bevor sie schließt."]
]
var nr_person := 0
var wechsel := 0
var prop:Node3D

func starte(nr:int,route:PackedVector3Array) -> void:
	nr_person=nr
	var d:Array=LEUTE[nr]
	name=d[0]
	modellwunsch=d[1]
	tempo_ms=d[2]
	aufgabe=d[3]
	farbe=836+nr
	halt_am_ziel=Vector2(3+nr%6,8+nr%8)
	weg.setze(route,false)
	add_to_group("tagesweg")
	add_to_group("stadtspaziergang")
	add_to_group("nachbarschaft")

func antwort() -> String:
	wechsel=1-wechsel
	var d:Array=LEUTE[nr_person]
	return d[0]+" · "+d[4+wechsel]

func _animiere(jetzt:float) -> void:
	super(jetzt)
	if _figur==null or aufgabe not in ["Paket","Blumen"]: return
	if not is_instance_valid(prop):
		prop=Node3D.new()
		_figur.add_child(prop)
		const B=preload("res://scripts/besorgungen.gd")
		if aufgabe=="Paket":
			B._box(prop,Vector3(0,-0.13,0),Vector3(0.25,0.24,0.31),Color("ad794c"))
			B._box(prop,Vector3(0,-0.13,0),Vector3(0.055,0.245,0.315),Color("d4b68f"))
			B._box(prop,Vector3(0.07,-0.006,0.02),Vector3(0.062,0.005,0.113),Color.WHITE)
		else:
			for i in 7:
				var p := Vector3(sin(i*2.4)*0.07,0.15+0.035*(i%3),cos(i*2.4)*0.07)
				B._box(prop,p*0.4,Vector3(0.012,0.32,0.012),Color("478446"))
				B._box(prop,p,Vector3(0.065,0.056,0.066),Color("f4b833") if i%2 else Color("ea555a"))
	var hand := _figur.hand_ort()
	prop.visible=hand.is_finite() and not ist_ausgeschaltet() and not in_panik()
	if prop.visible: prop.global_position=hand
