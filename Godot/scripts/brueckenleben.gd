extends Node3D
## Die Fußwege laufen auf beiden Seiten des Überbaus. Alle Wegpunkte gehen
## als Weltkoordinaten an denselben Wegfolger wie die übrigen Stadtpassanten.

const GESPRAECHE := [
	["Hörst du das Wehr heute?", "Ja, sogar hier oben."],
	["Gehen wir noch rüber zum Markt?", "Gerne. Am Brunnen ist Sonne."],
	["Schau mal, da unten am Ufer!", "Jetzt seh ich's auch."],
]
var _leute: Array[Passant] = []
var _laenge: float
var _hoehen: Array
var _thema := 0
var _blickgast := 0
var _takt := 0.7


func bevoelkere(laenge: float,hoehen: Array) -> void:
	_laenge=laenge
	_hoehen=hoehen
	# Gehwegbreiten aus dem Brückenquerschnitt. Zwei Gesprächspartner
	# kommen sich nahe am Westufer entgegen, die anderen queren unabhängig.
	var spuren := [-5.92,-5.02,5.26,-4.56,5.86,-5.65,5.48]
	var starts := [0.28,0.29,0.47,0.76,0.86,0.59,0.13]
	for i in spuren.size():
		var weg := PackedVector3Array()
		for j in 6:
			var s := lerpf(1.3,_laenge-1.3,j/5.0)
			weg.append(_ort(s,spuren[i]))
		var start := float(starts[i])
		if i%2==1:
			weg.reverse()
			start=1.0-start
		if i<2:
			# Am Aussichtspunkt endet der kurze Zubringer, damit beide warten,
			# selbst wenn sie den Brückenkopf zu verschiedenen Zeiten erreichen.
			var treff := _laenge*0.31+float(i)*0.7
			var richtung := 1.0 if i==0 else -1.0
			weg=PackedVector3Array([_ort(treff-richtung*19.0,spuren[i]),_ort(treff,spuren[i])])
		var p := Passant.new()
		p.name="Brueckengast%d" % i
		p.farbe=117+i*7
		p.tempo_ms=[1.08,1.16,1.38,1.55,0.94,1.28,1.43][i]
		p.halt_am_ziel=Vector2(2.0,13.0) if i<2 else Vector2(1.5,3.5)
		p.weg.setze(weg,false)
		p.weg.bewege(14.5 if i<2 else start*(_laenge-2.6))
		p.add_to_group("brueckengaeste")
		add_child(p)
		_leute.append(p)


func _ort(s: float,q: float) -> Vector3:
	var index := clampf(s/_laenge,0.0,1.0)*(_hoehen.size()-1)
	var i := mini(floori(index),_hoehen.size()-2)
	var y := lerpf(_hoehen[i],_hoehen[i+1],index-i)
	return to_global(Vector3(s,y+0.102,q))


func _physics_process(delta: float) -> void:
	_takt-=delta
	if _takt>0.0 or _leute.is_empty():
		return
	_takt=2.0
	var kamera := get_viewport().get_camera_3d()
	if kamera==null or kamera.global_position.distance_to(_ort(_laenge*0.5,0))>100:
		return
	for i in _leute.size():
		var a := _leute[i]
		if a.im_gespraech() or not a.ist_gespraechsbereit() or a.platzphase!=Passant.Platzphase.WEG:
			continue
		for j in range(i+1,_leute.size()):
			var b := _leute[j]
			if b.im_gespraech() or not b.ist_gespraechsbereit() or b.platzphase!=Passant.Platzphase.WEG:
				continue
			if a.global_position.distance_squared_to(b.global_position)<2.0**2:
				var satz: Array = GESPRAECHE[_thema%GESPRAECHE.size()]
				_thema+=1
				a.begegne(b,satz[0],5.5,"Reden")
				b.begegne(a,"",5.5,"Idle")
				get_tree().create_timer(2.35,false).timeout.connect(_antwort.bind(a,b,satz[1]))
				return
	var gast := _leute[2+_blickgast % (_leute.size()-2)]
	_blickgast+=1
	var p := to_local(gast.global_position)
	if p.x>_laenge*0.32 and p.x<_laenge*0.70 and not gast.im_gespraech():
		var seite := signf(p.z)
		if gast.platzbesuch(800+_blickgast,_ort(p.x,seite*6.12),_ort(p.x+2.3,seite*18),false,5.0+_blickgast%5):
			_takt=7.0


func _antwort(a: Passant,b: Passant,text: String) -> void:
	if is_instance_valid(a) and is_instance_valid(b) and a.redet_mit(b) and b.redet_mit(a):
		a.begegne(b,"",3.0,"Idle")
		b.begegne(a,text,3.0,"Reden")
