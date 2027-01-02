extends RefCounted
## Leben in Unterdießen: parkende Wagen, Gehrouten und Wagen auf Rundkursen durch den Ort.
## Daten: Tools/unterdiessen_leben.py. Parker laufen über verkehr.gd, Fußgänger über belebung.gd.
const DATEN := preload("res://strecke/unterdiessen_leben.json")
const ARTEN := ["kombi","klein","limousine","city","transporter","kombi","klein","limousine"]


static func parker() -> Array:
	var liste: Array = DATEN.data.geparkt
	for g: Dictionary in liste:
		g["strasse"] = true
	return liste


static func gehrouten() -> Array:
	return DATEN.data.gehrouten


## Je Kurs zwei Wagen mit und einer gegen den Uhrzeigersinn, alle rechts der Mitte mit Tempo 30.
static func stelle_wagen(v: Verkehr) -> void:
	var nr := 0
	for kurs: Dictionary in DATEN.data.kurse:
		var hin := PackedVector3Array()
		for i in range(0,kurs.p.size(),3):
			hin.append(Vector3(kurs.p[i],kurs.p[i+2],kurs.p[i+1])*0.01)
		var her := hin.duplicate()
		her.reverse()
		for k in 3:
			var route := her if k==1 else hin
			var n := route.size()
			var breite := PackedFloat32Array()
			var spur := PackedFloat32Array()
			var rand := PackedFloat32Array()
			var klassen := PackedInt32Array()
			breite.resize(n)
			spur.resize(n)
			rand.resize(n)
			klassen.resize(n)
			breite.fill(5.4)
			spur.fill(1.3)
			rand.fill(5.4*0.5-Verkehrsauto.HALBE_WAGENBREITE)
			klassen.fill(3)
			var a := Verkehrsauto.new()
			a.modell = ARTEN[nr%ARTEN.size()] if Wagenmesh.hat_modell(ARTEN[nr%ARTEN.size()]) else "klein"
			a.lack = Verkehr.LACKE[(nr*4+1)%Verkehr.LACKE.size()]
			a.tempo_ms = 7.4+0.35*(nr%4)
			a.breiten = breite
			a.klassen = klassen
			a.spurversatz = spur
			a.spurversatz_gegen = spur
			a.spurrand = rand
			a.spurrand_gegen = rand
			a.set_meta("dorf",true)
			a.weg.setze(route,true)
			var i := (k*n/3+7)%n
			a.weg.index = i
			a.weg.ort = route[i-1]
			v.autos.append(a)
			v.add_child(a)
			var blick := (route[i]-route[i-1]).slide(Vector3.UP).normalized()
			a.setze_lage(route[i-1]+Vector3(-blick.z,0,blick.x)*spur[i],blick)
			a.weg.ort = route[i-1]
			a._seitversatz = spur[i]
			nr += 1
