class_name Waffe
extends Node3D
const Badegast := preload("res://scripts/badegast.gd")
const Autoglas := preload("res://scripts/autoglas.gd")
enum Art { PISTOLE, MASCHINE, SCHROTFLINTE, RAKETENWERFER, PRAEZISION, KARABINER, REVOLVER, SCHNELLPISTOLE, FAUST, MESSER }

const NAMEN := ["Pistole","Maschinenpistole","Schrotflinte","Raketenwerfer","Präzisionsgewehr","Karabiner","Revolver","Schnellfeuerpistole"]
# Nur die ersten acht Plätze haben Magazine, Hülsen und Mündungen.
const RAD := NAMEN + ["Faust","Messer"]
const KENNZAHLEN := [
	{"feuerrate":0.28,"kugeln":1,"streuung":0.0,"muendung":0.35},
	{"feuerrate":0.09,"kugeln":1,"streuung":2.2,"muendung":0.5},
	{"feuerrate":0.75,"kugeln":7,"streuung":8.5,"muendung":0.55},
	{"feuerrate":1.4,"kugeln":1,"streuung":0.0,"muendung":0.5},
	{"feuerrate":1.15,"kugeln":1,"streuung":0.0,"muendung":0.96},
	{"feuerrate":0.15,"kugeln":1,"streuung":0.95,"muendung":0.71},
	{"feuerrate":0.54,"kugeln":1,"streuung":0.0,"muendung":0.38},
	{"feuerrate":0.105,"kugeln":1,"streuung":1.55,"muendung":0.22}
]
const Form = preload("res://scripts/waffenmodell.gd")

const SCHUSSKLANG := {
	Art.SCHNELLPISTOLE: "SFX_Schuss_Pistole",
	Art.PRAEZISION:"SFX_Schuss_Schrot",Art.KARABINER:"SFX_Schuss_Maschine",Art.REVOLVER:"SFX_Schuss_Pistole",
	Art.PISTOLE: "SFX_Schuss_Pistole", Art.MASCHINE: "SFX_Schuss_Maschine",
	Art.SCHROTFLINTE: "SFX_Schuss_Schrot", Art.RAKETENWERFER: "SFX_Schuss_Rakete",
}

static var _blitz_mat: StandardMaterial3D
const Effekte := preload("res://scripts/effekte.gd")
var art := Art.PISTOLE
var schuesse := 0
var huelsen
var _trommel := 0
var _traeger: WeakRef

var _letzter_schuss := -10.0
var _modell := Node3D.new()
# Derselbe Bezug zum Handgelenk bleibt auch am Gürtel der Streife erhalten.
const _griff := Vector3(0,-.045,.028)
var _lauf := Vector3.ZERO
var _ansicht := MeshInstance3D.new()


func _ready() -> void:
	for i in magazin.size():
		magazin[i] = kapazitaet(i)
	add_child(_modell)
	_modell.add_child(_ansicht)
	_ansicht.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ansicht.position = _griff
	_baue_modell()


func art_name() -> String:
	if nahkampf(): return RAD[art]
	return NAMEN[art]+"  "+("Lädt …" if ladeende>0 else "%d/%d"%[magazin[art],kapazitaet()])

func nahkampf() -> bool:
	return art == Art.FAUST or art == Art.MESSER

## Auch das Rad liest die Ausbaustufe, ohne die Waffe zu wechseln.
func kapazitaet(typ: int = -1) -> int:
	if typ == -1:
		typ = art
	if typ >= KAPAZITAET.size(): return 0
	if typ == Art.MASCHINE and Konto.hat_waffe(typ): return 45
	if typ == Art.SCHROTFLINTE and Konto.hat_waffe(typ): return 9
	return KAPAZITAET[typ]

func setze_art(neu: int) -> void:
	if neu < 0 or neu >= RAD.size() or art == neu:
		return
	if neu == Art.MESSER and not Konto.hat_waffe(neu):
		return
	ladeende=0.0
	art = neu as Art
	_baue_modell()


## Nur beim Auslösen den Zielpunkt im Glas oder dahinter suchen. Bei
## gehaltenem Abzug zwischen zwei Schüssen reicht der normale Blickstrahl.
func zielpunkt(raum: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, abzug: bool) -> Vector3:
	var bereit: bool = abzug and not nahkampf() and art != Art.RAKETENWERFER and ladeende <= 0.0 and magazin[art] > 0
	var treffer: Dictionary
	if bereit and Time.get_ticks_msec()*0.001-_letzter_schuss >= KENNZAHLEN[art].feuerrate:
		treffer = Autoglas.strahl(raum,q)
	else:
		treffer = raum.intersect_ray(q)
	return treffer.get("position",q.to)


## Loest einen Schuss aus, wenn die Feuerrate es zulaesst; true bei Schuss.
## ort: Muendung in Weltkoordinaten, richtung: Zielrichtung.
func feuern(ort: Vector3, richtung: Vector3, halter: Node3D) -> bool:
	if nahkampf(): return false
	var k: Dictionary = KENNZAHLEN[art]
	var jetzt := Time.get_ticks_msec() / 1000.0
	if jetzt - _letzter_schuss < k["feuerrate"]:
		return false
	if ladeende>0: return false
	if magazin[art]<=0:
		nachladen()
		return false
	magazin[art]-=1
	_letzter_schuss = jetzt
	var klang := 1.22 if art == Art.SCHNELLPISTOLE else 1.0
	Ton.einmal(get_tree(), SCHUSSKLANG[art], ort, -3.0, klang * randf_range(0.96, 1.04))
	_blitz(ort, richtung.normalized())
	if art == Art.REVOLVER:
		_trommel += 1
		_traeger = weakref(halter)
	elif art != Art.RAKETENWERFER:
		_auswerfen(halter, richtung.normalized())
	get_tree().call_group("passanten", "hoere_schuss", ort)
	get_tree().call_group("verkehrsauto", "hoere_schuss", ort)
	for i in int(k["kugeln"]):
		# Zielsicherheit halbiert die Streuung, wenn sie ausgebaut ist.
		var streuung: float = k["streuung"] * (1.0 - 0.5 * Konto.anteil(Konto.Wert.ZIELSICHERHEIT))
		var kegel := _kegel(richtung, deg_to_rad(streuung)) if streuung > 0.0 else richtung
		if art==Art.RAKETENWERFER:
			var rakete := preload("res://scripts/geschoss.gd").new()
			rakete.halter=halter
			rakete.wucht=175.0
			rakete.wucht_radius=8.0
			rakete.rauchspur=true
			get_tree().current_scene.add_child(rakete)
			rakete.global_position=ort
			rakete.abschiessen(richtung,52.0)
		else:
			_direkt(ort,richtung if i==0 and art not in [Art.MASCHINE,Art.KARABINER,Art.SCHNELLPISTOLE] else kegel,halter)
	if magazin[art]==0: nachladen()
	schuesse += 1
	return true


func _auswerfen(halter: Node3D, blick: Vector3) -> void:
	if not is_instance_valid(huelsen):
		huelsen = preload("res://scripts/huelsen.gd").new()
		get_tree().current_scene.add_child(huelsen)
	var ort := global_position + global_basis.x * 0.04 + blick * minf(0.18, muendung_abstand() * 0.32)
	huelsen.auswurf(art, ort, blick, halter)


func muendung_abstand() -> float:
	if nahkampf(): return 0.0
	return KENNZAHLEN[art]["muendung"]


## Weltlage der Endpunkte, auch bei einer verkleinerten Darstellung.
func muendung() -> Vector3:
	return global_transform * _lauf


func griffmitte() -> Vector3:
	return global_transform * _griff


## Der Drehpunkt bleibt in der geschlossenen Faust. Die Handgröße beeinflusst
## nur das sichtbare Modell, die Zielrichtung bleibt davon unabhängig.
func anlegen(faust: Transform3D, richtung: Vector3, mass: float) -> void:
	var basis := faust.basis
	if richtung.length_squared()>0.001:
		var oben := Vector3.UP if absf(richtung.y)<0.998 else faust.basis.y
		if absf(oben.dot(richtung))>0.998: oben = Vector3.RIGHT
		basis = Basis.looking_at(richtung,oben)
	basis = basis.scaled(Vector3.ONE*mass)
	global_transform = Transform3D(basis,faust.origin-basis*_griff)


## Muendungsblitz: kurzes Licht und ein heller Stern an der Muendung, ein Bild lang.
func _blitz(ort: Vector3, richtung: Vector3) -> void:
	if Effekte.spiele(get_tree(),"muendung",ort,richtung,[1.0,0.9,1.5,2.0,1.4,1.15,1.3,0.8][art]):
		Effekte.blitz(get_tree(),ort+richtung*0.1,Color(1.0,0.78,0.45),4.5,2.5,0.06)
		return
	var licht := OmniLight3D.new()
	licht.light_color = Color(1.0, 0.78, 0.45)
	licht.light_energy = 2.5
	licht.omni_range = 4.0
	licht.shadow_enabled = false
	var stern := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	if _blitz_mat == null:
		_blitz_mat = StandardMaterial3D.new()
		_blitz_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blitz_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_blitz_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blitz_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var bild := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var v := Vector2(x - 15.5, y - 15.5) / 16.0
				var a := clampf(1.0 - v.length() * 1.6, 0.0, 1.0) + clampf(1.0 - absf(v.x) * 12.0, 0.0, 1.0) * clampf(1.0 - absf(v.y), 0, 1) * 0.6 						+ clampf(1.0 - absf(v.y) * 12.0, 0.0, 1.0) * clampf(1.0 - absf(v.x), 0, 1) * 0.6
				bild.set_pixel(x, y, Color(1.0, 0.85, 0.5, clampf(a, 0.0, 1.0)))
		_blitz_mat.albedo_texture = ImageTexture.create_from_image(bild)
	q.material = _blitz_mat
	stern.mesh = q
	var baum := get_tree()
	baum.current_scene.add_child(licht)
	baum.current_scene.add_child(stern)
	licht.global_position = ort + richtung * 0.1
	stern.global_position = ort + richtung * 0.06
	baum.create_timer(0.05).timeout.connect(func():
		licht.queue_free()
		stern.queue_free())


## Zufaellige Richtung in einem Kegel um "richtung".
func _kegel(richtung: Vector3, halbwinkel: float) -> Vector3:
	var r := richtung.normalized()
	var hoch := Vector3.UP if absf(r.y) < 0.99 else Vector3.RIGHT
	var basis := Basis.looking_at(r, hoch)
	var winkel := acos(lerpf(1.0, cos(halbwinkel), randf()))
	var phi := randf() * TAU
	return basis * Vector3(sin(winkel) * cos(phi), sin(winkel) * sin(phi), -cos(winkel))


func _baue_modell() -> void:
	_ansicht.visible = art != Art.FAUST
	if nahkampf():
		_ansicht.name = RAD[art]
		_ansicht.mesh = preload("res://scripts/messermodell.gd").netz() if art == Art.MESSER else null
		_lauf = _griff
		return
	_ansicht.name = "Schnellpistole" if art==Art.SCHNELLPISTOLE else NAMEN[art]
	_ansicht.mesh = Form.netz(art)
	_lauf = _griff + Form.muendung(art)


const KAPAZITAET := [12,30,6,1,5,24,6,20]
var magazin := KAPAZITAET.duplicate()
var ladeende := 0.0

func nachladen() -> void:
	if nahkampf() or ladeende>0 or magazin[art]>=kapazitaet(): return
	if art == Art.REVOLVER and _trommel > 0:
		var halter = _traeger.get_ref()
		if is_instance_valid(halter):
			for i in _trommel:
				_auswerfen(halter, -global_basis.z.normalized())
		_trommel = 0
	ladeende = Time.get_ticks_msec()*0.001+[1.1,1.55,1.9,2.4,2.2,1.8,1.7,1.25][art]
	Schaden.rueckmeldung(get_tree(),"Nachladen …")

func _process(_delta: float) -> void:
	if ladeende>0 and Time.get_ticks_msec()*0.001>=ladeende:
		magazin[art]=kapazitaet()
		ladeende=0.0

func _direkt(ort: Vector3, dir: Vector3, halter: Node3D) -> void:
	# Das kurze Stück bis zur Mündung folgt auch in der Hocke dem Oberkörper.
	var hoehe := (halter as Spieler).augenhoehe * 0.9 if halter is Spieler else 1.35
	var brust := halter.global_position + Vector3.UP * hoehe
	var q := PhysicsRayQueryParameters3D.create(brust,ort,17,[halter.get_rid()])
	var raum := get_world_3d().direct_space_state
	# Auf Armlänge kann die Mündung schon hinter der sichtbaren Scheibe liegen.
	var hit := Autoglas.strahl(raum,q) if brust.distance_squared_to(ort)>0.00001 else {}
	if hit.is_empty():
		q.from=ort
		q.to=ort+dir*(520.0 if art==Art.PRAEZISION else 165.0)
		hit=Autoglas.strahl(raum,q)
	if hit.is_empty(): return
	var ziel: Node3D=hit.collider
	if ziel.has_meta("parkplatz"):
		var platz: Dictionary=ziel.get_meta("parkplatz")
		if platz.frei:
			ziel=platz.wagen
		else:
			ziel=ziel.get_parent().uebernehme_parker(platz,false)
	get_tree().call_group("welt","zaehle_farbtreffer")
	get_tree().call_group("revier","markiere",ziel,Color.ORANGE)
	get_tree().call_group("schiessbude","treffer",ziel)
	var schaden: float=[52.0,26.0,20.0,0.0,125.0,39.0,80.0,22.0][art]
	if hit.has("fahrerzone") and ziel is Verkehrsauto:
		if ziel.fahrertreffer(schaden*(2.0 if hit.fahrerzone=="Kopf" else 1.0),dir):
			Schaden.melde(get_tree(),Schaden.Tat.PASSANT_BESCHOSSEN)
			get_tree().call_group("hud","trefferzeichen")
			Konto.uebe(Konto.Wert.ZIELSICHERHEIT,1.0)
		return
	if ziel is Auto or ziel is Verkehrsauto:
		if ziel is Verkehrsauto and ziel.polizei: Schaden.melde(get_tree(),Schaden.Tat.POLIZEI_BESCHOSSEN)
		else: get_tree().call_group("polizei","schussmeldung",halter.global_position)
	if hit.get("scheibe",0) > 0 or hit.has("insasse"):
		if hit.has("insasse"):
			ziel.insassentreffer(hit.insasse,schaden)
			if not ziel.polizei: Schaden.melde(get_tree(),Schaden.Tat.PASSANT_BESCHOSSEN)
		else:
			Autoglas.zerbrich(ziel,hit,dir)
		get_tree().call_group("hud","trefferzeichen")
		Konto.uebe(Konto.Wert.ZIELSICHERHEIT,1.0)
		return
	if hit.has("reifen") and ziel is Verkehrsauto:
		ziel.loch[hit.reifen] = true
		get_tree().call_group("hud","trefferzeichen")
		return
	if not hit.has("rahmen") and (ziel is Auto or ziel is Verkehrsauto) and ziel.reifentreffer(hit.position,dir):
		get_tree().call_group("hud","trefferzeichen")
		return
	var gast := ziel is Passant or ziel is Badegast
	if gast:
		if ziel.ist_ausgeschaltet(): return
		Schaden.melde(get_tree(),Schaden.Tat.PASSANT_BESCHOSSEN)
	if ziel is Auto or ziel is Verkehrsauto or ziel is Sonderfahrzeug:
		Einschuss.setze(ziel,hit.position,hit.normal)
	elif not (gast or ziel is Polizist):
		Einschuss._funken(ziel,hit.position,hit.normal)
	if ziel.has_method("verletze") and (not ziel.has_method("ist_ausgeschaltet") or not ziel.ist_ausgeschaltet()):
		if ziel is Auto or ziel is Verkehrsauto:
			Auto.Technik.beschuss(ziel,hit.position,schaden,dir)
		else:
			ziel.verletze(schaden,dir,Schaden.Art.BESCHUSS)
		get_tree().call_group("hud","trefferzeichen")
		Konto.uebe(Konto.Wert.ZIELSICHERHEIT,1.0)
