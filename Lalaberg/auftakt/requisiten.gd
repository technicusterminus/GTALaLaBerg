extends "res://auftakt/formen.gd"

# Alle Maße sind Meter. Die Requisiten bleiben Teil der jeweiligen Zimmer.
var korb: Node3D
var plombe: Node3D
var schacht: Node3D
var papier: Node3D
var stift: Node3D
var handrad: Node3D
var lampe: Array[MeshInstance3D] = []
var dose: Label3D
var teller := Node3D.new()
var schluessel: Node3D
var stuhl: Node3D
var tasse := Node3D.new()
var zweiter_teller: Node3D

func _sessel(n: Node3D,p: Vector3,richtung: float) -> Node3D:
	var s := Node3D.new()
	n.add_child(s)
	s.position = p
	s.rotation.y = richtung
	for x: float in [-0.24,0.24]:
		for z: float in [-0.22,0.22]:
			_rund(s,Vector3(x,0.22,z),0.032,0.44,"704027")
		_rund(s,Vector3(x,0.70,-0.22),0.029,0.62,"915833")
	for i in 4:
		_rund(s,Vector3(-0.15+i*0.1,0.70,-0.22),0.015,0.43,"915833")
	_box(s,Vector3(0,0.427,0),Vector3(0.58,0.055,0.55),"89532d")
	_box(s,Vector3(0,0.46,0),Vector3(0.54,0.04,0.5),"a6563a")
	_box(s,Vector3(0,0.955,-0.22),Vector3(0.55,0.105,0.05),"814628")
	return s

func _kaffee(n: Node3D,p: Vector3,c: String) -> void:
	_rund(n,p+Vector3.UP*0.01,0.102,0.016,"f3e7d0")
	_rund(n,p+Vector3.UP*0.076,0.063,0.116,c)
	_rund(n,p+Vector3.UP*0.133,0.056,0.005,"4b2d1f")
	_henkel(n,p+Vector3(0.068,0.079,0),0.04,c)

func _gedeck() -> void:
	_box(teller,Vector3.ZERO,Vector3(0.74,0.035,0.44),"754125")
	for x: float in [-0.355,0.355]:
		_box(teller,Vector3(x,0.046,0),Vector3(0.025,0.07,0.44),"ac7244")
	_box(teller,Vector3.ZERO+Vector3.UP*0.021,Vector3(0.67,0.008,0.39),"c78852")
	_rund(teller,Vector3(-0.11,0.04,0),0.18,0.028,"32796c")
	_rund(teller,Vector3(-0.11,0.055,0),0.17,0.018,"f0e2d4")
	for i in 6:
		_rund(teller,Vector3(-0.11+0.045*cos(i),0.073,sin(i)*0.065),0.083,0.018,"fff8e6")
	_rund(teller,Vector3(-0.103,0.098,0),0.057,0.038,"ffa619")
	_rund(teller,Vector3(0.217,0.062,0.048),0.063,0.07,"718d91")
	_rund(teller,Vector3(0.217,0.099,0.048),0.054,0.008,"ffffff")
	_box(teller,Vector3(0.145,0.033,-0.05),Vector3(0.215,0.01,0.2),"fff7c0").rotation.y = -0.18

func _lift() -> void:
	add_child(schacht)
	schacht.position = Vector3(3.35,0,-2.89)
	_box(schacht,Vector3(0,1.66,0),Vector3(1.76,3.32,0.48),"4f3026")
	_box(schacht,Vector3(-0.12,1.54,0.25),Vector3(1.18,1.64,0.03),"201c19")
	for x: float in [-0.84,0.84,-0.71,0.47]:
		_box(schacht,Vector3(x,1.62,0.33),Vector3(0.075,3.22,0.16),"935836")
	for y: float in [0.72,2.4,3.19]:
		_box(schacht,Vector3(0,y,0.33),Vector3(1.81,0.077,0.16),"b17547")
	_box(schacht,Vector3(-0.12,0.35,0.36),Vector3(1.09,0.57,0.09),"2b514b")
	for i in 8:
		_box(schacht,Vector3(-0.57+0.13*i,0.36,0.415),Vector3(0.017,0.44,0.02),"507865")
	for x: float in [-0.566,0.326]:
		_rund(schacht,Vector3(x,1.56,0.327),0.017,1.58,"cc984e")
	schacht.add_child(korb)
	_box(korb,Vector3.ZERO,Vector3(1.03,0.06,0.49),"b58155")
	_box(korb,Vector3(0,0.23,-0.137),Vector3(1.02,0.48,0.04),"5c836f")
	for x: float in [-0.49,0.49]:
		_box(korb,Vector3(x,0.115,0.01),Vector3(0.044,0.23,0.44),"955638")
	_box(korb,Vector3(0,0.011,0.241),Vector3(1.04,0.055,0.027),"cc984e")
	_box(schacht,Vector3(-0.12,2.74,0.30),Vector3(1.15,0.40,0.07),"1e3936")
	_text(schacht,Vector3(-0.12,2.74,0.345),"SPEISEN",0.147,"ffe8b4")
	for i in 4:
		var y := 1.31+0.275*i
		lampe.append(_rund(schacht,Vector3(0.647,y,0.41),0.103,0.036,"cc984e"))
		lampe.back().rotation.x = PI/2
		_text(schacht,Vector3(0.647,y,0.434),"E" if i==0 else str(i),0.109,"24190f")
	schacht.add_child(handrad)
	handrad.position = Vector3(0.651,0.916,0.485)
	_henkel(handrad,Vector3.ZERO,0.139,"cc984e")
	_box(handrad,Vector3.ZERO,Vector3(0.24,0.035,0.031),"68402a")
	_rund(handrad,Vector3(0.095,0,0.05),0.025,0.12,"d3ae6d").rotation.x=PI/2
	schacht.add_child(plombe)
	plombe.position = Vector3(-0.12,1.42,0.748)
	plombe.rotation.z = -0.35
	_box(plombe,Vector3.ZERO,Vector3(1.44,0.205,0.022),"a33125")
	_text(plombe,Vector3(0,0,0.017),"VERSIEGELT",0.111,"ffedc5")
	korb.add_child(papier)
	_box(papier,Vector3(0,0.05,0.013),Vector3(0.41,0.024,0.32),"fff5dc")
	korb.add_child(stift)
	_box(stift,Vector3(0.23,0.08,0),Vector3(0.027,0.027,0.34),"c0462b").rotation.y=0.16
	fahre(0)

func fahre(stock: float) -> void:
	korb.position=Vector3(-0.12,0.912+minf(1,stock*0.71),0.52)
	korb.visible=stock<1.38
	handrad.rotation.z=stock*PI*2
	for i in 4:
		lampe[i].material_override=_mat("ffe288" if i==roundi(stock) else "90734e")

func baue(oben: bool) -> void:
	# Die beweglichen Teile hängen nur in der Küche, die sie braucht.
	if oben:
		zweiter_teller=Node3D.new()
	else:
		korb=Node3D.new()
		plombe=Node3D.new()
		schacht=Node3D.new()
		papier=Node3D.new()
		stift=Node3D.new()
		handrad=Node3D.new()
		schluessel=Node3D.new()
	add_child(teller)
	_gedeck()
	teller.position=Vector3(0.65,0.816,0.122)
	teller.visible=false
	_sessel(self,Vector3(-0.34,0,-0.87),0)
	_kaffee(self,Vector3(-0.53,0.782,-0.18),"f6f2e3")
	add_child(tasse)
	_kaffee(tasse,Vector3(-0.82,0.782,0.418),"b35131")
	tasse.visible=false
	if oben:
		stuhl=_sessel(self,Vector3(1.55,0,0.1),-PI/2)
		add_child(zweiter_teller)
		_rund(zweiter_teller,Vector3(-0.02,0.802,-0.20),0.152,0.02,"fcf0dc")
		for i in 4:
			_rund(zweiter_teller,Vector3(-0.02+cos(i)*0.043,0.821,-0.2+sin(i)*0.05),0.065,0.016,"fff8e6")
		_rund(zweiter_teller,Vector3(-0.035,0.842,-0.20),0.041,0.028,"ffa619")
		zweiter_teller.visible=false
	else:
		_lift()
		add_child(schluessel)
		_henkel(schluessel,Vector3(-0.061,0,0),0.053,"d3ae6d")
		_box(schluessel,Vector3(0.036,0,0),Vector3(0.13,0.026,0.024),"d3ae6d")
		_box(schluessel,Vector3(0.086,-0.014,0),Vector3(0.026,0.052,0.029),"d3ae6d")
		schluessel.rotation.x=PI/2
		_rund(self,Vector3(-0.85,0.871,-0.17),0.184,0.181,"27544a")
		_rund(self,Vector3(-0.85,0.97,-0.17),0.192,0.029,"cc984e")
		dose=_text(self,Vector3(-0.85,0.886,0.021),"38 €",0.069,"ffe8ba")
		_box(self,Vector3(-0.195,0.807,0.16),Vector3(0.525,0.054,0.61),"793621").rotation.y=-0.08
		_box(self,Vector3(-0.195,0.841,0.16),Vector3(0.48,0.016,0.57),"ffefc2").rotation.y=-0.08
		_text(self,Vector3(-0.19,0.854,0.143),"Zenta\n3. links\nWeich\nSalz extra",0.068,"3d3127").rotation=Vector3(-PI/2,-0.08,0)
		_text(self,Vector3(4.42,1.87,-0.33),"3. OG",0.14,"fff0c7").rotation.y=-PI/2
