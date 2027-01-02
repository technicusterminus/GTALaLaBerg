extends "res://scripts/kampfheli_modell.gd"
## Weihe, eigener Entwurf. Netzaufbau und Farbraum sind mit
## dem Milan geteilt. Die beiden Schubdüsen drehen um ihre Querachsen.
const SCHIEFER := Color("45566a")
const NEBEL := Color("83949f")
const HELL := Color("b0bfc2")
const BLAU := Color("20374c")
const ORANGE := Color("ef9438")
const HAUBE := Color("264658")
const DREHPUNKT := Vector3(-3.33,1.22,0.87)
static var _bauteile: Array[ArrayMesh] = []


func montiere(rumpf: Node3D, links: Node3D, rechts: Node3D, raeder: Node3D, modelle: Array[Node3D]) -> void:
	if _bauteile.is_empty():
		_rumpf()
		for s: float in [-1,1]:
			_flaechen(s)
			_einlass(s)
		_bauteile.append(_netz())
		_auslass()
		_bauteile.append(_netz())
		_fahrwerksrad(Vector3(2.46,0.21,0),0.21)
		for s: float in [-1,1]:
			_fahrwerksrad(Vector3(-1.06,0.25,1.06*s),0.25)
		_bauteile.append(_netz())
	links.position = DREHPUNKT * Vector3(1,1,-1)
	rechts.position = DREHPUNKT
	for i in 4:
		var teil := MeshInstance3D.new()
		teil.mesh = _bauteile[[0,1,1,2][i]]
		teil.name = ["Weihe_Zelle","Weihe_DueseL","Weihe_DueseR","Weihe_Fahrwerk"][i]
		var knoten: Node3D = [rumpf,links,rechts,raeder][i]
		knoten.add_child(teil)
		modelle.append(teil)


## Von hinten nach vorne angegebene Spanten. Die im Seitenriss
## abfallende Nase verjüngt sich gleichzeitig in der Draufsicht.
func _rumpf() -> void:
	var spanten: Array[Vector4] = [
		Vector4(-4.42,1.49,0.09,0.09),Vector4(-3.18,1.40,0.36,0.48),
		Vector4(-2.10,1.37,0.56,0.65),Vector4(-0.54,1.31,0.71,0.76),
		Vector4(0.64,1.28,0.72,0.78),Vector4(1.47,1.27,0.68,0.68),
		Vector4(2.62,1.24,0.54,0.53),Vector4(3.42,1.26,0.42,0.46),
		Vector4(3.53,1.26,0.40,0.44),Vector4(4.62,1.26,0.26,0.27),
		Vector4(5.41,1.23,0.046,0.042)]
	var zuvor := PackedVector3Array()
	for spant in spanten:
		var ring := PackedVector3Array()
		var mitte := Vector3(spant.x,spant.y,0)
		for j in 20:
			var a := TAU*j/20.0
			ring.append(mitte+Vector3(0,cos(a)*spant.z,sin(a)*spant.w))
		for j in 20:
			var k := (j+1)%20
			if zuvor.is_empty() or spant == spanten[-1]:
				_dreieck(_st(SCHIEFER,Stoff.LACK),mitte,ring[j],ring[k],Vector3.LEFT if zuvor.is_empty() else Vector3.RIGHT)
			if zuvor.is_empty(): continue
			var h := mini(j,19-j)
			var ton := HELL if h>5 else (SCHIEFER if h<2 else NEBEL)
			if spant.x>3.5: ton = ORANGE if spant.x<3.6 else BLAU
			_feld(_st(ton,Stoff.LACK),zuvor[j],zuvor[k],ring[k],ring[j],ring[j]+ring[k]-mitte*2)
		zuvor = ring
	_rohr(Vector3(5.40,1.23,0),Vector3(5.81,1.23,0),0.027,STAHL,Stoff.METALL,8,0.009)
	# Die Haube sitzt auf einem geschlossenen, lackierten Rücken.
	zuvor.clear()
	for spant: Vector4 in [Vector4(-0.82,1.75,0.22,0.38),Vector4(0.23,1.8,0.53,0.49),
			Vector4(1.01,1.73,0.76,0.55),Vector4(1.73,1.64,0.77,0.52),
			Vector4(2.17,1.57,0.65,0.49),Vector4(2.82,1.51,0.23,0.34),Vector4(3.03,1.46,0.08,0.22)]:
		var rand := PackedVector3Array()
		var mitte := Vector3(spant.x,spant.y,0)
		for j in 13:
			var w := PI*(j/12.0-0.5)
			rand.append(mitte+Vector3(0,spant.z*cos(w),spant.w*sin(w)))
		if not zuvor.is_empty():
			var glas := spant.x > 0.3
			for i in 12:
				_feld(_st(HAUBE if glas else SCHIEFER,Stoff.SCHEIBE if glas else Stoff.LACK),zuvor[i],zuvor[i+1],rand[i+1],rand[i],rand[i]+rand[i+1]-mitte*2)
			for i: int in [0,12]: _rohr(zuvor[i],rand[i],0.042,BLAU)
		if is_equal_approx(spant.x,0.23) or is_equal_approx(spant.x,2.17) or is_equal_approx(spant.x,2.82):
			for i in 12: _rohr(rand[i],rand[i+1],0.022,BLAU,Stoff.LACK,6)
		zuvor = rand


func _flaechen(s: float) -> void:
	var wurzel := Vector3(1.53,1.35,0.54*s)
	var ende := Vector3(-2.85,1.33,0.62*s)
	var spitze := Vector3(-1.16,1.39,3.8*s)
	var hinten := Vector3(-2.31,1.38,3.8*s)
	_platte(wurzel,spitze,hinten,ende,Vector3.UP*0.095,NEBEL)
	_platte(wurzel,spitze,spitze.lerp(hinten,0.14),wurzel.lerp(ende,0.08),Vector3.UP*0.102,SCHIEFER)
	_platte(ende.lerp(hinten,0.28),ende.lerp(hinten,0.91),Vector3(-1.99,1.38,3.51*s),Vector3(-2.27,1.34,1.51*s),Vector3.UP*0.102,SCHIEFER)
	for i in 2:
		var a := 0.83+0.07*i
		_platte(wurzel.lerp(spitze,a),spitze,hinten,ende.lerp(hinten,a),Vector3.UP*(0.11+0.01*i),ORANGE if i==0 else BLAU)
	_rohr(spitze-Vector3.RIGHT*0.06,spitze+Vector3.RIGHT*0.12,0.057,Color("f9433e") if s<0 else Color("4cfaa2"),Stoff.LICHT)
	# Doppelleitwerk mit nach außen geneigten Finnen und Kennstreifen.
	var a := Vector3(-1.63,1.56,0.79*s)
	var b := Vector3(-3.49,3.22,1.31*s)
	var c := Vector3(-4.27,3.22,1.31*s)
	var d := Vector3(-3.72,1.55,0.79*s)
	_platte(a,b,c,d,Vector3.BACK*0.12,BLAU)
	_platte(a.lerp(b,0.67),a.lerp(b,0.81),d.lerp(c,0.81),d.lerp(c,0.67),Vector3.BACK*0.127,ORANGE)
	_platte(a.lerp(b,0.85),b,c,d.lerp(c,0.85),Vector3.BACK*0.13,HELL)
	_platte(Vector3(-2.08,1.68,0.69*s),Vector3(-3.95,1.65,2.1*s),Vector3(-4.71,1.65,2.1*s),Vector3(-4.06,1.68,0.61*s),Vector3.UP*0.081,SCHIEFER)
	_rohr(Vector3(-4.14,3.238,1.32*s),Vector3(-4.24,3.238,1.32*s),0.032,SILBER,Stoff.LICHT)


func _einlass(s: float) -> void:
	var bug := Vector3(1.18,1.21,0.865*s)
	var heck := Vector3(-2.96,1.22,0.87*s)
	_rohr(heck,bug,0.48,NEBEL,Stoff.LACK,20,0.46)
	_rohr(heck,heck-Vector3.RIGHT*0.40,0.49,SCHIEFER,Stoff.LACK,20,0.40)
	_rohr(bug,bug+Vector3.RIGHT*0.082,0.462,SILBER,Stoff.METALL,20,0.419)
	var rand := bug+Vector3.RIGHT*0.094
	_rohr(rand-Vector3.RIGHT*0.015,rand,0.379,SCHACHT,Stoff.LACK,20)
	for i in 14:
		var w := TAU*i/14.0
		_rohr(rand+Vector3(0,0.09*cos(w),0.09*sin(w)),rand+Vector3(0.006,0.36*cos(w+0.3),0.36*sin(w+0.3)),0.013,STAHL,Stoff.METALL,5)
	_rohr(rand,rand+Vector3.RIGHT*0.16,0.12,STAHL,Stoff.METALL,12,0.012)
	for i in 4:
		var ort := bug+Vector3(-0.32-0.092*i,0.017,0.46*s)
		_rohr(ort,ort+Vector3(0.06,-0.16,-0.02*s),0.02,BLAU,Stoff.LACK,6)


func _auslass() -> void:
	_rohr(Vector3.RIGHT*0.16,Vector3.LEFT*0.42,0.415,STAHL,Stoff.METALL,20,0.395)
	_rohr(Vector3.LEFT*0.4,Vector3.LEFT*0.79,0.407,GUMMI,Stoff.METALL,20,0.335)
	for i in 16:
		var a := TAU*i/16.0
		var steg := Vector3(0,cos(a),sin(a))
		_rohr(Vector3.LEFT*0.40+steg*0.406,Vector3.LEFT*0.78+steg*0.335,0.018,STAHL,Stoff.METALL,6)
	_rohr(Vector3.LEFT*0.784,Vector3.LEFT*0.797,0.298,SCHACHT,Stoff.LACK,20)
	_rohr(Vector3.LEFT*0.797,Vector3.LEFT*0.806,0.215,Color("8b5638"),Stoff.METALL,20)
	_rohr(Vector3.LEFT*0.806,Vector3.LEFT*0.831,0.158,GUMMI,Stoff.METALL,16,0.116)


func _fahrwerksrad(m: Vector3,r: float) -> void:
	_rohr(m,m+Vector3.UP*0.85,0.058,SILBER,Stoff.METALL)
	_rohr(m+Vector3.UP*0.23,m+Vector3(-0.35,0.69,0),0.041,STAHL,Stoff.METALL)
	_rohr(m-Vector3.BACK*0.085,m+Vector3.BACK*0.085,r,GUMMI,Stoff.LACK,20)
	_rohr(m-Vector3.BACK*0.092,m+Vector3.BACK*0.092,r*0.64,STAHL,Stoff.METALL,20)
	_rohr(m-Vector3.BACK*0.10,m+Vector3.BACK*0.10,r*0.29,SILBER,Stoff.METALL,14)
