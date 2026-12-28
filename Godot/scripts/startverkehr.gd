extends RefCounted
## Bestehende Rundkurse versetzt beginnen lassen. Die Nummern verweisen wie
## bei den Besorgungen auf verkehr.json. Keine Route wird gekürzt oder gedreht.
const ORTE := {
	"Klinikum": Vector2(-1672.1, 145.3),
	"Danziger Platz": Vector2(-1010, 801),
	"Karolinenbrücke": Vector2(-151.7, 232),
	"Hauptplatz": Vector2(-6, -12),
}
# Linie, erster Wegpunkt des Abschnitts, Anteil der Strecke bis zum nächsten.
const ANFAHRTEN := {
	"Klinikum": [[31, 319, 0.5], [9, 240, 0.0], [58, 265, 0.0]],
	"Danziger Platz": [[24, 267, 0.0], [48, 182, 0.0]],
	"Karolinenbrücke": [[54, 310, 0.0], [63, 21, 0.0]],
	"Hauptplatz": [[1, 213, 0.0], [6, 229, 0.0]],
}


static func _eben(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func _frei(verkehr, ort: Vector3, start: Vector2, wagen: Vector2) -> bool:
	var p := _eben(ort)
	if p.distance_to(start) < 13.0 or p.distance_to(wagen) < 13.0:
		return false
	if not verkehr.parkplatz(ort, 8.0).is_empty():
		return false
	for ampel in verkehr.ampeln:
		if p.distance_to(_eben(ampel.global_position)) < 16.0:
			return false
	for kreuzung: Vector2 in Verkehrsauto.kreuzung_orte:
		if p.distance_squared_to(kreuzung) < 100.0:
			return false
	# Hier sind auch die Lieferwagen und die bereits besetzten Starts erfasst.
	for a in verkehr.autos:
		if p.distance_to(_eben(a.position_jetzt())) < 15.0:
			return false
	return true


static func _stelle(verkehr, ziel: Vector2, plan: Array, start: Vector2, wagen: Vector2) -> Dictionary:
	var nr: int = plan[0]
	var i: int = plan[1]
	if nr >= verkehr.autos.size():
		return {}
	var a = verkehr.autos[nr]
	var w = a.weg
	if not w.rund or w.index != 0 or i + 1 >= a.breiten.size() or i + 1 >= w.route.size():
		return {}
	var breite: float = a.breiten[i + 1]
	var von: Vector3 = w.route[i]
	var bis: Vector3 = w.route[i + 1]
	var delta := (bis - von).slide(Vector3.UP)
	if breite < 5.0 or delta.length() < 1.0 or absf(bis.y - von.y) > 0.15 * delta.length():
		return {}
	var blick := delta.normalized()
	var mitte := von.lerp(bis, plan[2])
	# Wie in Verkehrsauto._physics_process gilt der jeweils nächste Spurwert.
	var spur := breite * 0.25
	var rand := breite * 0.5 - Verkehrsauto.HALBE_WAGENBREITE
	if i + 1 < a.spurversatz.size():
		spur = a.spurversatz[i + 1]
		rand = maxf(spur, a.spurrand[i + 1])
	rand -= a.mehrbreite
	var seitlich := maxf(rand - 0.4, spur) if a.modell == "fahrrad" else minf(spur, rand)
	if seitlich < 0.8 or seitlich > rand + 0.001:
		return {}
	var ort := mitte + Vector3(-blick.z, 0, blick.x) * seitlich
	if _eben(ort).distance_to(ziel) > 65.0 or not _frei(verkehr, ort, start, wagen):
		return {}
	# setze_lage richtet Modell, Kollision und Umfeldzelle aus. Der Wegfolger
	# folgt weiterhin der Mittellinie, sonst würde die Spur doppelt versetzt.
	a.setze_lage(ort, blick)
	a._seitversatz = seitlich
	w.ort = mitte
	w.index = i + 1
	w.blick = blick
	a.reset_physics_interpolation()
	return {"nr": nr, "ort": ort, "mitte": mitte, "blick": blick, "spur": seitlich}


static func verteile(verkehr) -> Dictionary:
	var welt: Node = verkehr.get_parent()
	if not "stadt" in welt or not "auto" in welt:
		return {}
	var s: Dictionary = welt.stadt.spawn
	if s.is_empty():
		return {}
	var start := Vector2(s.x, s.z)
	var gier := deg_to_rad(float(s.blick))
	var wagen := start - Vector2(sin(gier), cos(gier)) * 7.0
	var verteilung := {}
	for name: String in ANFAHRTEN:
		var gruppe := []
		for plan: Array in ANFAHRTEN[name]:
			var eintrag := _stelle(verkehr, ORTE[name], plan, start, wagen)
			if not eintrag.is_empty():
				gruppe.append(eintrag)
		verteilung[name] = gruppe
	_losfahren(verkehr, verteilung)
	return verteilung


# Der Startaufbau kann bei kaltem Cache bis zu 45 s dauern. Nur diese Wagen
# warten bis zur Freigabe der Figur, damit sie dann noch am Ort sind.
static func _losfahren(verkehr, verteilung: Dictionary) -> void:
	var welt: Node = verkehr.get_parent()
	if welt.auto != null:
		return
	for gruppe: Array in verteilung.values():
		for eintrag: Dictionary in gruppe:
			verkehr.autos[eintrag.nr].set_physics_process(false)
	while welt.auto == null:
		await welt.get_tree().physics_frame
		if not is_instance_valid(verkehr) or not verkehr.is_inside_tree():
			return
	for gruppe: Array in verteilung.values():
		for eintrag: Dictionary in gruppe:
			verkehr.autos[eintrag.nr].set_physics_process(true)


## Nach dem Anfahren sowohl die sichtbaren Knoten als auch die Routen prüfen.
static func pruefe(verkehr) -> Dictionary:
	var bericht := {"ok": true}
	var benutzt := {}
	for name: String in ANFAHRTEN:
		var gruppe: Array = verkehr.startverkehr.get(name, [])
		var bewegt := 0
		var autos := 0
		for e: Dictionary in gruppe:
			if benutzt.has(e.nr) or e.nr >= verkehr.autos.size():
				bericht.ok = false
				continue
			benutzt[e.nr] = true
			var a = verkehr.autos[e.nr]
			if a.visible and not a.geparkt and a.global_position.distance_to(e.ort) > 1.0 and a.weg.ort.distance_to(e.mitte) > 1.0:
				bewegt += 1
				if not a.modell in ["fahrrad", "motorrad"]:
					autos += 1
		var passt: bool = gruppe.size() == ANFAHRTEN[name].size() and bewegt >= 2 and autos >= 1
		if passt and name in ["Klinikum", "Karolinenbrücke"]:
			passt = gruppe[0].blick.dot(gruppe[1].blick) < -0.9
		bericht[name] = {"Starts": gruppe.size(), "bewegt": bewegt, "Autos": autos}
		bericht.ok = bericht.ok and passt
	return bericht
