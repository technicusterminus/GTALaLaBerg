extends Node3D
var feuer := false
var wagen:Verkehrsauto
var sirene:AudioStreamPlayer3D
var uhr:=0.0
var licht:OmniLight3D
var still := 0.0

func los(brand:bool,weg:PackedVector3Array) -> void:
	feuer=brand
	wagen=Verkehrsauto.new()
	wagen.modell="lkw" if feuer else "transporter"
	wagen.lack=Color("c41018") if feuer else Color("faf8f2")
	add_child(wagen)
	wagen.setze_lage(weg[0],weg[1]-weg[0])
	wagen.folge_weg(weg,54 if feuer else 61)
	const Teile=preload("res://scripts/besorgungen.gd")
	var h:=3.12 if feuer else 2.28
	var z:=1.15 if feuer else 1.01
	for s in [-1,1]:
		var label:=Label3D.new()
		label.text="FEUERWEHR   112" if feuer else "RETTUNGSDIENST"
		label.font_size=57
		label.pixel_size=0.005
		label.position=Vector3(-0.74,h-0.47,s*(z+0.03))
		label.rotation.y=PI if s<0 else 0
		wagen._aufbau.add_child(label)
		Teile._box(wagen._aufbau,Vector3(-0.61,1.22,s*z),Vector3(3.55,0.28,0.044),Color("eae738") if feuer else Color("ef341b"))
		if feuer:
			Teile._box(wagen._aufbau,Vector3(-0.64,h+0.085,s*0.32),Vector3(4.44,0.125,0.062),Color("aaaeb1"))
		else:
			for mass in [Vector3(0.13,0.48,0.04),Vector3(0.48,0.13,0.04)]:
				Teile._box(wagen._aufbau,Vector3(0.92,1.78,s*z),mass,Color("d82016"))
		Teile._box(wagen._aufbau,Vector3(0.65,h+0.11,0.55*s),Vector3(0.33,0.18,0.43),Color("114ee9"))
	if feuer:
		for i in 12:
			Teile._box(wagen._aufbau,Vector3(-2.67+i*0.37,h+0.08,0),Vector3(0.065,0.06,0.66),Color("a7acb1"))
	licht=OmniLight3D.new()
	wagen.add_child(licht)
	licht.light_color=Color("1677ff")
	licht.position=Vector3(0.65,h+0.21,0)
	licht.omni_range=10
	sirene=Ton.schleife(wagen,"SFX_Sirene",-8)
	if sirene!=null:
		sirene.pitch_scale=0.86 if feuer else 1.06
		sirene.play()
	print("EINSATZ ",wagen.modell," Punkte ",weg.size())

func _process(dt:float) -> void:
	if not is_instance_valid(wagen):
		queue_free()
		return
	uhr+=dt
	licht.light_energy=0.0 if wagen.ist_ausgeschaltet() else (6.0 if fmod(uhr,0.62)<0.14 else 0.0)
	if wagen.am_ziel() or wagen.ist_ausgeschaltet() or uhr>90:
		if sirene!=null: sirene.stop()
		still+=dt
		if still>28: queue_free()
