class_name Polizist
extends CharacterBody3D
## Ein Beamter zu Fuss: ab drei Sternen steigen zwei aus einer Streife, die in der Naehe
## des Gesuchten steht, und laufen auf ihn zu. Wer erreicht wird, ist festgenommen. Mit dem
## Wagen davonfahren geht (sie laufen nur 5,5 m/s), Paintball-Treffer werfen sie kurz aus
## dem Tritt. Nach einer halben Minute geben sie auf.

const TEMPO := 5.5
const KONTAKT_M := 1.7
const LEBENSDAUER := 30.0
const UNIFORM := Color(0.10, 0.18, 0.42)

var polizei: Polizei
var kontakte := 0

var _figur: Figur
var _schwerkraft: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _stolpert_bis := 0.0
var _bis := 0.0


func _ready() -> void:
	add_to_group("verletzbar")
	add_to_group("fusspolizei")
	_bis = _jetzt() + LEBENSDAUER
	var kapsel := CollisionShape3D.new()
	var form := CapsuleShape3D.new()
	form.height = 1.8
	form.radius = 0.35
	kapsel.shape = form
	kapsel.position.y = 0.9
	add_child(kapsel)
	if Figur.verfuegbar():
		_figur = Figur.neu(1)
		add_child(_figur)
		_figur.passe_an()
		_figur.uniformiere()
		_uniform()
	else:
		var m := MeshInstance3D.new()
		var k := CapsuleMesh.new()
		k.height = 1.75
		k.radius = 0.32
		m.mesh = k
		m.position.y = 0.875
		var mat := StandardMaterial3D.new()
		mat.albedo_color = UNIFORM
		m.material_override = mat
		add_child(m)


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


var leben := 100.0

func ist_ausgeschaltet() -> bool:
	return leben<=0

func verletze(schaden:float,richtung:Vector3,art:Schaden.Art) -> void:
	if ist_ausgeschaltet(): return
	if art==Schaden.Art.BESCHUSS:
		Schaden.melde(get_tree(),Schaden.Tat.POLIZEI_BESCHOSSEN)
	leben=maxf(0,leben-schaden)
	_stolpert_bis=_jetzt()+0.68
	if leben>0: return
	remove_from_group("fusspolizei")
	remove_from_group("verletzbar")
	set_deferred("collision_layer",0)
	set_deferred("collision_mask",0)
	set_physics_process(false)
	if _figur!=null:
		_figur.spiele("Death")
		if _figur.echt: _figur.ragdoll(richtung*3.0)
	get_tree().create_timer(19).timeout.connect(queue_free)

func _uniform() -> void:
	var schwer := polizei!=null and polizei.sterne>=4
	if schwer: leben=140
	var dunkel := Color("162235") if not schwer else Color("202729")
	_figur.faerbe({"Worker_Vest":dunkel,"Worker_Yellow":Color("274267"),"Brown2":Color("151f30")})
	var weste:=Node3D.new()
	weste.position.y=1.27
	var skelette:=_figur.find_children("*","Skeleton3D",true,false)
	if skelette.is_empty(): return
	var sk:Skeleton3D=skelette[0]
	var brust:=sk.find_bone("Chest")
	if brust<0: return
	var lokal:=sk.global_transform.affine_inverse()*_figur.global_transform
	var halter:=_figur._halter(sk,"Chest",brust)
	halter.add_child(weste)
	weste.transform=lokal*weste.transform
	const B=preload("res://scripts/besorgungen.gd")
	B._box(weste,Vector3.ZERO,Vector3(0.425,0.44,0.275),dunkel)
	B._box(weste,Vector3(0,-0.25,0),Vector3(0.46,0.088,0.30),Color("0d111a"))
	for s in [-1,1]:
		B._box(weste,Vector3(0,0.12,s*0.14),Vector3(0.385,0.027,0.012),Color("dbef89") if not schwer else Color("acbfc8"))
		B._box(weste,Vector3(0.21*s,-0.28,0),Vector3(0.091,0.155,0.12),Color("121823"))
		var schrift:=Label3D.new()
		schrift.text="POLIZEI"
		schrift.font_size=42
		schrift.pixel_size=0.00185
		schrift.position=Vector3(0,0.044,0.149*s)
		schrift.rotation.y=PI if s<0 else 0
		weste.add_child(schrift)
	B._box(weste,Vector3(-0.129,-0.092,-0.162),Vector3(0.08,0.13,0.05),Color("111821"))
	B._box(weste,Vector3(-0.145,0.016,-0.169),Vector3(0.009,0.12,0.009),Color.BLACK)
	B._box(weste,Vector3(0.127,-0.064,-0.151),Vector3(0.046,0.065,0.015),Color("e1bf62"))

func _physics_process(delta: float) -> void:
	var jetzt := _jetzt()
	if jetzt > _bis or polizei == null or polizei.fokus == null:
		queue_free()
		return
	var ziel := polizei.fokus.global_position
	var weg := ziel - global_position
	var flach := Vector3(weg.x, 0, weg.z)
	var strauchelt := jetzt < _stolpert_bis
	var richtung := flach.normalized() if flach.length() > 0.2 and not strauchelt else Vector3.ZERO
	velocity.x = richtung.x * TEMPO
	velocity.z = richtung.z * TEMPO
	velocity.y = 0.0 if is_on_floor() else velocity.y - _schwerkraft * delta
	move_and_slide()
	if richtung != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(-richtung.x, -richtung.z), minf(10.0 * delta, 1.0))
	if _figur != null:
		_figur.spiele("Run" if richtung != Vector3.ZERO else "HitRecieve")
	if flach.length() < KONTAKT_M and absf(weg.y) < 2.5 and not strauchelt:
		kontakte += 1
		polizei.kontakt()
