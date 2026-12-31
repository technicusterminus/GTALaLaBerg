extends Node
## Kaufbare Häuser und Geschäfte (strecke/besitz.json). Vor jedem Objekt steht ein Aufsteller;
## E kauft, startet den nächsten Auftrag des Geschäfts oder leert die Kasse. Die Kasse füllt
## sich über die Spielzeit bis zu einer Grenze, jeder erledigte Auftrag steigert den Ertrag.
## In der eigenen Wohnung ruht man sich aus, und dort beginnt das nächste Spiel.
## Die Aufträge führt das Drehbuch aus, der Stand liegt im Konto.

const DATEN: JSON = preload("res://strecke/besitz.json")
const REICHWEITE := 2.4
const RUHE_STUNDEN := 8.0

var drehbuch: Drehbuch
var polizei: Polizei
var stadt: Stadt
var wetter: Wetter
var objekte: Array = []
var gestellt := {}   ## id -> Aufsteller, solange der Sektor steht

var _sichern := 30.0
var _voll := {}
var _takt := 0.0


func _ready() -> void:
	objekte = (DATEN.data as Dictionary)["objekte"].duplicate(true)
	for o: Dictionary in objekte:
		for m: Dictionary in o["auftraege"]:
			m["art_der_mission"] = "besitz"


func ort_von(o: Dictionary) -> Vector3:
	return Vector3(o["ort"][0], o["hoehe"], o["ort"][1])


func objekt(id: String) -> Dictionary:
	for o: Dictionary in objekte:
		if o["id"] == id:
			return o
	return {}


# --- Ertrag -------------------------------------------------------------------

func erledigt(o: Dictionary) -> int:
	return o["auftraege"].filter(func(m: Dictionary) -> bool: return Konto.hat_mission(m["id"])).size()


func naechster_auftrag(o: Dictionary) -> Dictionary:
	for m: Dictionary in o["auftraege"]:
		if not Konto.hat_mission(m["id"]):
			return m
	return {}


## Euro je Spielminute: ein Viertel ab Kauf, mit jedem der drei Aufträge ein Viertel mehr.
func ertrag(o: Dictionary) -> float:
	return float(o["rate"]) * (erledigt(o) + 1) / (o["auftraege"].size() + 1)


func kassenstand(o: Dictionary) -> int:
	return floori(Konto.kasse(o["id"]))


func _process(delta: float) -> void:
	_takt += delta
	if _takt < 1.0:
		return
	_wirtschafte(_takt)
	_sichern -= _takt
	_takt = 0.0
	if _sichern <= 0.0:
		_sichern = 30.0
		if objekte.any(func(o: Dictionary) -> bool: return Konto.hat_besitz(o["id"])):
			Konto.speichere()
	_pflege_schilder()


func _wirtschafte(sekunden: float) -> void:
	for o: Dictionary in objekte:
		if o["rate"] <= 0 or not Konto.hat_besitz(o["id"]):
			continue
		var stand := minf(Konto.kasse(o["id"]) + ertrag(o) * sekunden / 60.0, float(o["grenze"]))
		Konto.setze_kasse(o["id"], stand)
		if stand >= o["grenze"] and not _voll.has(o["id"]):
			_voll[o["id"]] = true
			_melde("%s: Die Kasse ist voll – %d € abholen" % [o["name"], kassenstand(o)])


# --- Bedienung ----------------------------------------------------------------

func bei(p: Vector3) -> Dictionary:
	for o: Dictionary in objekte:
		var ort := ort_von(o)
		if Vector2(p.x - ort.x, p.z - ort.z).length() < REICHWEITE and absf(p.y - ort.y) < 3.0:
			return o
	return {}


## Zeile fürs HUD. Beginnt sie mit "E  ", führt bediene() genau das aus.
func angebot(p: Vector3) -> String:
	var o := bei(p)
	if o.is_empty() or drehbuch.laeuft() or drehbuch.kino.laeuft():
		return ""
	if polizei.hole_sterne() > 0:
		return "%s · Erst die Polizei abschütteln" % o["name"]
	if not Konto.hat_besitz(o["id"]):
		if Konto.geld() < o["preis"]:
			return "%s · Zu verkaufen für %s (dir fehlen %s)" % [
					o["name"], euro(o["preis"]), euro(int(o["preis"]) - Konto.geld())]
		return "E  %s kaufen · %s" % [o["name"], euro(o["preis"])]
	if o["art"] == "wohnung":
		return "E  Ausruhen und speichern"
	var m := naechster_auftrag(o)
	if kassenstand(o) >= 50 or (m.is_empty() and kassenstand(o) > 0):
		return "E  Kasse leeren · %s" % euro(kassenstand(o))
	if not m.is_empty():
		return "E  Auftrag: %s · %s" % [m["name"], euro(m["lohn"])]
	return "%s · Läuft von selbst, %s je Minute" % [o["name"], euro(roundi(ertrag(o)))]


func bediene(spieler: Spieler) -> bool:
	var p := spieler.global_position
	if not angebot(p).begins_with("E  "):
		return false
	var o := bei(p)
	if not Konto.hat_besitz(o["id"]):
		kaufe(o)
	elif o["art"] == "wohnung":
		_ruhe_aus(spieler)
	elif kassenstand(o) >= 50 or naechster_auftrag(o).is_empty():
		leere_kasse(o)
	else:
		drehbuch.starte_auftrag(naechster_auftrag(o))
	return true


func kaufe(o: Dictionary) -> bool:
	if Konto.hat_besitz(o["id"]) or not Konto.bezahle(int(o["preis"])):
		return false
	Konto.nimm_besitz(o["id"])
	_beschrifte(o)
	print("LALABERG_BESITZ gekauft %s preis=%d geld=%d" % [o["id"], o["preis"], Konto.geld()])
	if o["art"] == "wohnung":
		_melde("%s gehört dir. Hier wachst du ab jetzt auf" % o["name"])
	else:
		_melde("%s gehört dir – %s je Minute, Aufträge bringen mehr" % [o["name"], euro(roundi(ertrag(o)))])
	return true


func leere_kasse(o: Dictionary) -> int:
	var betrag := kassenstand(o)
	Konto.setze_kasse(o["id"], Konto.kasse(o["id"]) - betrag)
	_voll.erase(o["id"])
	Konto.gutschrift(betrag)
	_melde("%s: %s kassiert" % [o["name"], euro(betrag)])
	return betrag


func _ruhe_aus(spieler: Spieler) -> void:
	spieler.leben = 100.0
	for i in spieler.waffe.magazin.size():
		spieler.waffe.magazin[i] = spieler.waffe.kapazitaet(i)
	wetter.stunde = fposmod(wetter.stunde + RUHE_STUNDEN, 24.0)
	Konto.speichere()
	_melde("Ausgeruht – es ist %d Uhr, Spielstand gespeichert" % floori(wetter.stunde))


## Beim Spielstart: Wem die Wohnung gehört, der wacht dort auf. Auto, Säulen und
## Sonderfahrzeuge bleiben, wo sie sind. Ein schwarzes Bild deckt das Nachladen.
func heimkehr(welt: Node) -> void:
	var o := objekt("wohnung")
	if o.is_empty() or not Konto.hat_besitz("wohnung"):
		return
	var ziel := ort_von(o) + Vector3(o["blick"][0], 0, o["blick"][1]) * 1.6
	var tafel := CanvasLayer.new()
	tafel.layer = 20
	var schwarz := ColorRect.new()
	schwarz.color = Color.BLACK
	schwarz.set_anchors_preset(Control.PRESET_FULL_RECT)
	tafel.add_child(schwarz)
	add_child(tafel)
	var vertreter := Node3D.new()
	add_child(vertreter)
	vertreter.global_position = ziel
	welt.spieler.aktiv(false)
	stadt.fokus = vertreter
	var frist := Time.get_ticks_msec() + 25000
	while not stadt.ist_geladen(stadt.eintrag_fuer(ziel).get("id", "")) and Time.get_ticks_msec() < frist:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	welt.versetze_spieler(ziel)
	welt.spieler.aktiv(true)
	welt.kamera.yaw = atan2(-float(o["blick"][0]), -float(o["blick"][1]))
	stadt.fokus = welt.spieler
	vertreter.queue_free()
	var blende := create_tween()
	blende.tween_property(schwarz, "modulate:a", 0.0, 0.8)
	blende.tween_callback(tafel.queue_free)
	print("LALABERG_HEIMKEHR ", welt.spieler.global_position)


# --- Aufsteller ---------------------------------------------------------------

func _pflege_schilder() -> void:
	for o: Dictionary in objekte:
		if is_instance_valid(gestellt.get(o["id"])):
			continue
		gestellt.erase(o["id"])
		var id: String = stadt.eintrag_fuer(ort_von(o)).get("id", "")
		if stadt.ist_geladen(id):
			_stelle_schild(o, stadt.wurzel_von(id))


func _stelle_schild(o: Dictionary, wurzel: Node3D) -> void:
	var ort := ort_von(o)
	var strahl := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 2.5, ort + Vector3.DOWN * 2.5, 1)
	var boden := stadt.get_world_3d().direct_space_state.intersect_ray(strahl)
	if boden.is_empty() or boden["normal"].y < 0.7:
		return   # Kollision steht noch nicht: nächster Takt
	var schild := StaticBody3D.new()
	schild.name = "Aufsteller_" + String(o["id"])
	schild.collision_layer = Verkehr.PARK_EBENE
	schild.collision_mask = 0
	wurzel.add_child(schild)
	schild.global_transform = Transform3D(Basis(Vector3.UP, atan2(o["blick"][0], o["blick"][1])), boden["position"])
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(0.62, 1.05, 0.5)
	form.shape = kasten
	form.position.y = 0.53
	schild.add_child(form)
	var holz := StandardMaterial3D.new()
	holz.albedo_color = Color("#6b4a30")
	holz.roughness = 0.75
	var tafel := StandardMaterial3D.new()
	tafel.albedo_color = Color("#1d2622")
	tafel.roughness = 0.92
	for seite: float in [1.0, -1.0]:
		var platte := Node3D.new()
		platte.name = "Vorn" if seite > 0.0 else "Hinten"
		platte.position = Vector3(0, 0.53, 0.115 * seite)
		platte.rotation = Vector3(-0.19 * seite, 0, 0)
		schild.add_child(platte)
		# Rahmen aus vier Leisten, die unteren Enden laufen als Füße weiter.
		_leiste(platte, Vector3(0.05, 1.08, 0.03), Vector3(-0.285, -0.01, 0), holz)
		_leiste(platte, Vector3(0.05, 1.08, 0.03), Vector3(0.285, -0.01, 0), holz)
		_leiste(platte, Vector3(0.52, 0.05, 0.03), Vector3(0, 0.505, 0), holz)
		_leiste(platte, Vector3(0.52, 0.05, 0.03), Vector3(0, -0.40, 0), holz)
		_leiste(platte, Vector3(0.52, 0.86, 0.012), Vector3(0, 0.05, 0), tafel)
		var text := Label3D.new()
		text.name = "Text"
		text.position = Vector3(0, 0.05, 0.012 * seite)
		text.rotation.y = 0.0 if seite > 0.0 else PI
		text.pixel_size = 0.00125
		text.font_size = 72
		text.outline_size = 0
		text.width = 400.0
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.shaded = true
		text.modulate = Color("#efe9d8")
		text.visibility_range_end = 30.0
		platte.add_child(text)
	gestellt[o["id"]] = schild
	_beschrifte(o)


func _leiste(an: Node3D, masse: Vector3, ort: Vector3, stoff: Material) -> void:
	var teil := MeshInstance3D.new()
	var netz := BoxMesh.new()
	netz.size = masse
	teil.mesh = netz
	teil.position = ort
	teil.material_override = stoff
	teil.visibility_range_end = 70.0
	an.add_child(teil)


func _beschrifte(o: Dictionary) -> void:
	var schild: Node3D = gestellt.get(o["id"])
	if not is_instance_valid(schild):
		return
	var text := "%s\n\nzu verkaufen\n%s" % [o["name"], euro(o["preis"])]
	if Konto.hat_besitz(o["id"]):
		text = "%s\n\n%s" % [o["name"], "Privat" if o["art"] == "wohnung" else "Heute geöffnet"]
	for seite: String in ["Vorn", "Hinten"]:
		(schild.get_node(seite + "/Text") as Label3D).text = text


static func euro(betrag: float) -> String:
	var n := str(int(betrag))
	return (n.left(-3) + "." + n.right(3) if n.length() > 3 else n) + " €"


func _melde(text: String) -> void:
	Schaden.rueckmeldung(get_tree(), text)
