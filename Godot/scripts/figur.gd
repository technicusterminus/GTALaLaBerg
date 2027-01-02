class_name Figur
extends Node3D
## Eine animierte Menschenfigur aus den Quaternius-Modellen (Casual, Worker; CC0, siehe
## Content/SourceData/People/LIZENZ.md). Die Modelle blicken nach +Z; hier dreht ein
## Innenknoten sie so, dass die Figur wie alles in Godot nach -Z schaut. Fehlt die
## Modelldatei (Converter nicht gelaufen), liefert neu() null und der Aufrufer nimmt
## seine Kapsel.

const ARTEN := ["Casual", "Worker"]
const HOEHE := 1.78
## Clips, die einmal laufen und dann stehen bleiben.
const EINMAL := ["Death", "Roll", "Gun_Shoot", "HitRecieve", "HitRecieve_2"]

static var _szenen := {}
static var _grundmodell_vorhanden := ResourceLoader.exists("res://daten/modelle/Casual.fbx")

var _anim: AnimationPlayer
var _aktuell := ""
var _innen := Node3D.new()
var _skelett: Skeleton3D   ## gesetzt von fahrhaltung (fuer tritt)
var _pedalgelenke: Array[Vector4i] = []
var statur := Vector3.ONE   ## Breite, Hoehe, Tiefe je Person (ausstatten)
var frau := false
var echt := false   ## MPFB-Mensch (mensch()) statt Quaternius-Modell
var mensch_name := ""
var _rollstuhl: Node3D
var _raeder: Array[Node3D] = []
var grundmodell := 0   ## Index in GRUNDMODELLE
static var _stoffe := {}
static var _haarmaterialien := {}
## Lage am Kopf in Kopflaengen und die Blickrichtung im Skelettraum (aus dem Rig ermittelt).
const KOPF_MITTE := 0.5
const KOPF_RADIUS := 0.52
const VORNE_IM_SKELETT := Vector3(0, 0, -1)


static func verfuegbar() -> bool:
	return _grundmodell_vorhanden


## art: eines der zehn Grundmodelle (GRUNDMODELLE, umlaufend): 0 Mann, 1 Arbeiter, 2 Frau,
## 3 Frau kraeftig, 4 Mann kraeftig, 5 Mann schlank, 6 Seniorin, 7 Senior, 8 Kind, 9 Jugendliche.
static func neu(art: int) -> Figur:
	var nummer := posmod(art, GRUNDMODELLE.size())
	var name: String = ARTEN[int(GRUNDMODELLE[nummer]["basis"])]
	if not _szenen.has(name):
		var pfad := "res://daten/modelle/%s.fbx" % name
		_szenen[name] = load(pfad) if ResourceLoader.exists(pfad) else null
	var szene: PackedScene = _szenen[name]
	if szene == null:
		return null
	var f := Figur.new()
	f.name = "Figur"
	f._innen.rotation.y = PI
	f.add_child(f._innen)
	var modell := szene.instantiate()
	f.grundmodell = nummer
	_forme(modell, nummer)
	f._innen.add_child(modell)
	f._anim = modell.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if f._anim != null:
		for n in f._anim.get_animation_list():
			var a := f._anim.get_animation(n)
			var k := String(n).get_slice("|", 1)
			a.loop_mode = Animation.LOOP_NONE if k in EINMAL else Animation.LOOP_LINEAR
	f.spiele("Idle")
	return f


## Spielt "Idle", "Walk", "Run", "Death", "Wave" ... (ohne das Praefix des Rigs).
## tempo skaliert die Abspielgeschwindigkeit; ein schon laufender Clip bleibt.
func spiele(clip: String, tempo := 1.0) -> void:
	if _anim == null:
		return
	# Auch Bedrohung, Flucht und Erholung dürfen das Becken nicht über
	# einen Standclip vom Stuhl lösen. Gesten bleiben im Oberkörper.
	if _rollstuhl != null and clip not in ["Sitzen", "Sitzen_Reden"]:
		clip = "Sitzen"
		tempo = 1.0
	if haltung!=null:
		if clip=="Walk":
			if haltung.formal and _anim.has_animation("Walk_Formal"):
				clip="Walk_Formal"
			tempo *= clampf(1.0/statur.y,0.94,1.07)
			if mensch_name=="Kind": tempo *= 1.22
		elif clip in ["Idle","Reden","Sitzen_Reden"]:
			tempo *= haltung.takt
	_anim.speed_scale = tempo
	if clip == _aktuell:
		return
	var voll := "CharacterArmature|" + clip
	if echt:
		voll = String(CLIPS.get(clip, clip))
	if not _anim.has_animation(voll):
		return
	var schritt := clip in ["Walk","Walk_Formal","Run","Sprint"]
	var lief := _aktuell in ["Walk","Walk_Formal","Run","Sprint"]
	var anteil := _schrittphase
	if lief and _anim.is_playing() and _anim.current_animation_length > 0.0:
		anteil = fposmod(_anim.current_animation_position/_anim.current_animation_length,1.0)
		_schrittphase = anteil
	var wechsel := uebergang(_aktuell,clip)
	_aktuell = clip
	_anim.play(voll,wechsel)
	if schritt and (lief or haltung!=null):
		_anim.seek(anteil*_anim.get_animation(voll).length)
	elif haltung!=null and clip in ["Reden","Sitzen_Reden","Idle"]:
		_anim.seek(fposmod(haltung.phase/TAU,1.0)*_anim.get_animation(voll).length)


static func uebergang(von: String, nach: String) -> float:
	var gang := ["Walk","Walk_Formal","Run","Sprint"]
	if nach in gang and (von=="Idle" or von in gang):
		return 0.16
	if nach=="Idle" and von in gang:
		return 0.22
	return 0.25



var _oberkoerper: Oberkoerper


## Zielen im Gehen: Oberkoerper im Anschlag, die Beine laufen mit dem gespielten Clip weiter.
func ziele_im_gehen(an: bool) -> void:
	if not echt:
		return
	if _oberkoerper == null:
		if not an:
			return
		var sk: Skeleton3D = null
		for k in _innen.find_children("*", "Skeleton3D", true, false):
			sk = k
		var lib := _hole_bibliothek()
		if sk == null or not lib.has_animation("Pistol_Aim_Neutral"):
			return
		_oberkoerper = Oberkoerper.new()
		_oberkoerper.name = "Oberkoerper"
		sk.add_child(_oberkoerper)
		_oberkoerper.richte_ein(sk, lib.get_animation("Pistol_Aim_Neutral"), 0.3)
		if _griff != null and _griff.get_parent() == sk:
			sk.move_child(_griff, -1)
	_oberkoerper.ziel = 1.0 if an else 0.0


## Sitzhaltung auf einem Zweirad: Animation aus, Oberschenkel nach vorn, Knie gebeugt, Arme
## nach vorn und unten zum Lenker, Oberkoerper vorgebeugt. Winkel in Grad (siehe HALTUNG).
## Die Achsen sind aus dem Rig ermittelt: Oberschenkel und Arme drehen um ihre lokale Z-Achse
## (rechts gespiegelt), Knie, Armsenken und Oberkoerper um X. Die Fuesse haengen im Rig an der
## Wurzel und werden an die Enden der Unterschenkel gesetzt.
const HALTUNG := {
	"fahrrad": {"bein": 62.0, "knie": 75.0, "arm": 62.0, "senken": 28.0, "unterarm": 12.0, "vor": 16.0},
	"motorrad": {"bein": 72.0, "knie": 95.0, "arm": 66.0, "senken": 34.0, "unterarm": 22.0, "vor": 30.0},
}


func fahrhaltung(art: String) -> void:
	var h: Dictionary = HALTUNG.get(art, HALTUNG["fahrrad"])
	if _anim != null:
		_anim.stop()
		_anim.active = false
	var sk: Skeleton3D = null
	for k in _innen.find_children("*", "Skeleton3D", true, false):
		sk = k
	if sk == null:
		return
	var setze := func(knochen: String, q: Quaternion) -> void:
		var i := sk.find_bone(knochen)
		if i >= 0:
			sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * q)
	for seite in [[".L", 1.0], [".R", -1.0]]:
		var n: String = seite[0]
		var v: float = seite[1]
		setze.call("UpperLeg" + n, Quaternion(Vector3.BACK, deg_to_rad(v * float(h["bein"]))))
		setze.call("LowerLeg" + n, Quaternion(Vector3.RIGHT, deg_to_rad(float(h["knie"]))))
		setze.call("UpperArm" + n, Quaternion(Vector3.BACK, deg_to_rad(-v * float(h["arm"])))
				* Quaternion(Vector3.RIGHT, deg_to_rad(-float(h["senken"]))))
		setze.call("LowerArm" + n, Quaternion(Vector3.BACK, deg_to_rad(-v * float(h["unterarm"]))))
	setze.call("Torso", Quaternion(Vector3.RIGHT, deg_to_rad(float(h["vor"]))))
	_skelett = sk
	_pedalgelenke.clear()
	for n in [".L", ".R"]:
		_pedalgelenke.append(Vector4i(sk.find_bone("UpperLeg"+n),sk.find_bone("LowerLeg"+n),
			sk.find_bone("LowerLeg"+n+"_end"),sk.find_bone("Foot"+n)))
	_fuesse_setzen(sk)


## Treten: jedes Bein mit zwei Gelenken auf sein Pedal (Weltkoordinaten, erst links, dann
## rechts) gestellt. Hueftpunkt und Beinlaengen aus der Ruhelage des Rigs; in der Ebene aus
## vorwaerts und oben ergeben sich Oberschenkelwinkel und Kniebeugung (Kosinussatz).
func tritt(pedale: Array, vorwaerts: Vector3, oben: Vector3) -> void:
	var sk := _skelett
	if sk == null or not sk.is_inside_tree():
		return
	var g := sk.global_transform
	for k in 2:
		var v := 1.0 if k==0 else -1.0
		var ober := _pedalgelenke[k].x
		var knie := _pedalgelenke[k].y
		var ende := _pedalgelenke[k].z
		if ober < 0 or knie < 0 or ende < 0:
			continue
		var huefte := g * sk.get_bone_global_rest(ober).origin
		var gelenk := g * sk.get_bone_global_rest(knie).origin
		var l1 := huefte.distance_to(gelenk)
		var l2 := gelenk.distance_to(g * sk.get_bone_global_rest(ende).origin)
		var t: Vector3 = (pedale[k] as Vector3) - huefte
		var vor := t.dot(vorwaerts)
		var hoch := t.dot(oben)
		var d := clampf(sqrt(vor * vor + hoch * hoch), absf(l1 - l2) + 0.01, (l1 + l2) * 0.995)
		var beuge := PI - acos(clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0))
		var winkel := atan2(vor, -hoch) + acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
		sk.set_bone_pose_rotation(ober, sk.get_bone_rest(ober).basis.get_rotation_quaternion()
				* Quaternion(Vector3.BACK, v * winkel))
		sk.set_bone_pose_rotation(knie, sk.get_bone_rest(knie).basis.get_rotation_quaternion()
				* Quaternion(Vector3.RIGHT, beuge))
	_fuesse_setzen(sk)


## Die Fuesse haengen im Rig an der Wurzel: an die Enden der Unterschenkel setzen.
func _fuesse_setzen(sk: Skeleton3D) -> void:
	for bein in _pedalgelenke:
		var fuss := bein.w
		var ende := bein.z
		if fuss < 0 or ende < 0:
			continue
		var ziel := _knochen_global(sk, ende).origin
		var eltern := sk.get_bone_parent(fuss)
		var basis := _knochen_global(sk, eltern) if eltern >= 0 else Transform3D()
		sk.set_bone_pose_position(fuss, basis.affine_inverse() * ziel)


## Die Engine aktualisiert bei Bedarf auch die übergeordneten Gelenke.
func _knochen_global(sk: Skeleton3D, i: int) -> Transform3D:
	return sk.get_bone_global_pose(i)


func clip() -> String:
	return _aktuell


## Stellt das Modell so, dass die Figur HOEHE Meter hoch ist und mit den Fuessen auf y = 0
## steht. Wird einmal nach dem Einhaengen gerufen, wenn die Groesse bekannt ist.
func passe_an() -> void:
	if echt:
		_innen.scale = statur   # MPFB-Menschen sind in echter Groesse gebaut (Kind 1,2 m)
		return
	if not is_inside_tree():
		return   # noch nicht im Baum: ohne Weltlage laesst sich nichts messen
	_innen.scale = Vector3.ONE
	_innen.position = Vector3.ZERO
	var box := _huelle(_innen)
	if box.size.y < 0.01:
		# Skinned: die Netze liegen in Rohmass vor, erst die Bindungen des Skeletts bringen sie
		# auf Lebensgroesse (die Quaternius-Figuren sind schon 1,8 m). Dann zaehlt nur die Statur,
		# um den Fusspunkt.
		_innen.scale = statur
		return
	var s := HOEHE / box.size.y
	_innen.scale = statur * s
	_innen.position.y = -box.position.y * s * statur.y


func _huelle(wurzel: Node) -> AABB:
	var summe := AABB()
	var erste := true
	for m: MeshInstance3D in wurzel.find_children("*", "MeshInstance3D", true, false):
		var b := _welt_box(m)
		summe = b if erste else summe.merge(b)
		erste = false
	return summe


func _welt_box(m: MeshInstance3D) -> AABB:
	# Relativ zu diesem Knoten messen, damit die Lage der Figur keine Rolle spielt.
	var zu_mir := global_transform.affine_inverse() * m.global_transform
	return zu_mir * m.get_aabb()


## Polizeiuniform aus dem Arbeiter-Modell: Helm und Weste werden Marineblau, die Hose dunkel,
## das Hemd hellblau. Greift ueber die Materialnamen des Modells.
func uniformiere() -> void:
	faerbe({
		"Worker_Yellow": Color(0.05, 0.08, 0.20), "Worker_Vest": Color(0.06, 0.10, 0.28),
		"Brown": Color(0.04, 0.06, 0.14), "Brown2": Color(0.04, 0.06, 0.14),
		"LightBrown": Color(0.45, 0.58, 0.78), "Grey": Color(0.05, 0.05, 0.06),
	})


func faerbe(farben: Dictionary) -> void:
	for m: MeshInstance3D in _innen.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and farben.has(mat.resource_name):
				var neu := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				neu.albedo_color = farben[mat.resource_name]
				m.set_surface_override_material(i, neu)


## Abwechslungsreiche Kleidung fuer Passanten (Oberteil, Hose, Schuhe, Haare) je nach samen;
## greift ueber die Materialnamen der Quaternius-Modelle.
const Strassenhaltung := preload("res://scripts/strassenhaltung.gd")
var haltung: Strassenhaltung
var _spielerprofil := -1
var _spielergesicht: Strassenhaltung
var _schrittphase := 0.0

func einkleiden(samen: int) -> void:
	if echt:
		if strassenanimation and haltung==null:
			var sk := _innen.find_children("*","Skeleton3D",true,false)
			if not sk.is_empty():
				haltung = Strassenhaltung.new()
				haltung.einrichten(sk[0],samen,mensch_name,_anim.get_animation("Idle"),_anim)
				haltung.augenniveau *= statur.y
				_schrittphase = fposmod(haltung.phase/TAU,1.0)
				_anim.seek(_schrittphase*_anim.current_animation_length,true)
		return
	var oben := [Color(0.80, 0.20, 0.18), Color(0.18, 0.32, 0.62), Color(0.92, 0.90, 0.84),
			Color(0.24, 0.48, 0.30), Color(0.86, 0.68, 0.22), Color(0.50, 0.30, 0.56),
			Color(0.20, 0.20, 0.22), Color(0.88, 0.58, 0.62)]
	var unten := [Color(0.16, 0.22, 0.36), Color(0.12, 0.12, 0.13), Color(0.52, 0.44, 0.32),
			Color(0.30, 0.32, 0.36), Color(0.62, 0.58, 0.50)]
	var haare := [Color(0.18, 0.11, 0.06), Color(0.55, 0.40, 0.20), Color(0.08, 0.07, 0.06),
			Color(0.70, 0.58, 0.36), Color(0.45, 0.45, 0.45)]
	var rng := RandomNumberGenerator.new()
	rng.seed = samen * 7919 + 13
	var wahl := {
		"LightBrown": oben[rng.randi() % oben.size()],
		"Worker_Yellow": oben[rng.randi() % oben.size()],
		"Worker_Vest": oben[rng.randi() % oben.size()],
		"LightBlue": unten[rng.randi() % unten.size()],
		"Brown": unten[rng.randi() % unten.size()],
		"Brown2": unten[rng.randi() % unten.size()],
		"Red_Dark": unten[rng.randi() % unten.size()].darkened(0.3),
		"Grey": unten[rng.randi() % unten.size()].darkened(0.3),
		"Hair": haare[rng.randi() % haare.size()],
		"Moustache": haare[rng.randi() % haare.size()],
	}
	# Hautton: von hell bis dunkel, die meisten mitteleuropaeisch.
	var haut: Color = [Color(0.96, 0.80, 0.69), Color(0.92, 0.74, 0.62), Color(0.86, 0.66, 0.52),
			Color(0.98, 0.84, 0.75), Color(0.76, 0.55, 0.40), Color(0.55, 0.38, 0.26),
			Color(0.90, 0.71, 0.58), Color(0.38, 0.25, 0.17)][rng.randi() % 8]
	wahl["Skin"] = haut
	var gm: Dictionary = GRUNDMODELLE[grundmodell]
	if gm.get("grau", false) or (grundmodell < 6 and rng.randf() < 0.08):   # aeltere Leute: grau
		wahl["Hair"] = Color(0.66, 0.66, 0.64)
		wahl["Moustache"] = Color(0.66, 0.66, 0.64)
	wahl["Skin_Darker"] = haut.darkened(0.12)
	frau = rng.randf() < 0.5 if typeof(gm["frau"]) == TYPE_STRING else bool(gm["frau"])
	if frau:
		wahl.erase("Moustache")
		# Unter dem Rock: Beine in Strumpfhose oder Haut statt Hosenstoff.
		wahl["LightBlue"] = [haut.darkened(0.05), Color(0.10, 0.10, 0.11), Color(0.25, 0.20, 0.18)][rng.randi() % 3]
	for m: MeshInstance3D in _innen.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and wahl.has(mat.resource_name):
				var neu := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				neu.albedo_color = wahl[mat.resource_name]
				m.set_surface_override_material(i, neu)
	ausstatten(rng, wahl["Hair"])


# --- Ausstattung ----------------------------------------------------------------
## Die zwei Grundmodelle sind beide Maenner gleicher Statur. Damit nicht jeder Passant gleich
## aussieht, bekommt jede Person ihre eigene Statur und Dinge am Skelett: Frauen lange Haare,
## Zopf oder Dutt und einen Rock; Kopfbedeckungen (Trachtenhut mit Gamsbart, Kappe, Muetze,
## Sonnenhut), Brille, Rucksack oder Handtasche. Alles haengt an Knochen (BoneAttachment3D)
## und bewegt sich mit. Masse in Kopflaengen (Knochen Head bis Head_end), im Skelettraum der
## Ruhelage - so passt es zu jeder Modellgroesse.
func ausstatten(rng: RandomNumberGenerator, haarfarbe: Color) -> void:
	var sk: Skeleton3D = null
	for k in _innen.find_children("*", "Skeleton3D", true, false):
		sk = k
	if sk == null:
		return
	var kopf := sk.find_bone("Head")
	var kopf_ende := sk.find_bone("Head_end")
	var huefte := sk.find_bone("Hips")
	var brust := sk.find_bone("Chest")
	if kopf < 0 or kopf_ende < 0 or huefte < 0 or brust < 0:
		return
	var k0 := sk.get_bone_global_rest(kopf).origin
	var k1 := sk.get_bone_global_rest(kopf_ende).origin
	var oben := (k1 - k0).normalized()
	var L := k0.distance_to(k1)
	var vorne := VORNE_IM_SKELETT
	vorne = (vorne - oben * vorne.dot(oben)).normalized()
	var rechts := oben.cross(vorne).normalized()
	# Statur: die Form steckt im Grundmodell, hier nur noch die Groesse und ein wenig Streuung.
	var gm: Dictionary = GRUNDMODELLE[grundmodell]
	var groesse := float(gm["groesse"]) * rng.randf_range(0.96, 1.04)
	var breite := rng.randf_range(0.96, 1.05)
	statur = Vector3(breite, 1.0, breite) * groesse
	passe_an()
	var kopf_f := float(gm["kopf"])

	var am_kopf := _halter(sk, "Head", kopf)
	var mitte := k0 + oben * L * KOPF_MITTE          # Kopfmitte
	var r := L * KOPF_RADIUS * kopf_f                 # Kopfhalbmesser
	var grau := haarfarbe.s < 0.1 and haarfarbe.v > 0.5
	var haar := haarfarbe
	if frau:
		var frisur := rng.randi() % 4
		# Haarschale ueber Hinterkopf und Seiten
		_teil(am_kopf, _kugel(r * 1.0), mitte - vorne * r * 0.16 + oben * r * 0.2, Vector3(1.06, 0.98, 0.96), haar, oben, vorne)
		match frisur:
			0:   # lang offen bis auf die Schultern, Straehnen seitlich am Gesicht
				_teil(am_kopf, _kapsel(r * 0.95, L * 1.6), mitte - vorne * r * 0.55 - oben * L * 0.45,
						Vector3(1.05, 1.0, 0.55), haar, oben, vorne)
				for seite: float in [-1.0, 1.0]:
					_teil(am_kopf, _kapsel(r * 0.26, L * 1.25), mitte + rechts * seite * r * 0.92 - vorne * r * 0.05 - oben * L * 0.38,
							Vector3(1.0, 1.0, 1.4), haar, oben, vorne)
			1:   # Pferdeschwanz
				_teil(am_kopf, _kapsel(r * 0.28, L * 1.0), mitte - vorne * r * 1.05 - oben * L * 0.25,
						Vector3.ONE, haar, oben, vorne)
			2:   # Dutt
				_teil(am_kopf, _kugel(r * 0.42), mitte - vorne * r * 0.95 + oben * r * 0.45,
						Vector3.ONE, haar, oben, vorne)
			3:   # Bob, kinnlang, mit Pony
				_teil(am_kopf, _kapsel(r * 1.08, L * 0.9), mitte - vorne * r * 0.18 - oben * L * 0.22,
						Vector3(1.0, 1.0, 0.92), haar, oben, vorne)
				_teil(am_kopf, _kugel(r * 0.6), mitte + vorne * r * 0.62 + oben * r * 0.55,
						Vector3(1.5, 0.45, 0.6), haar, oben, vorne)
		# Rock an der Huefte, ausgestellt bis zum Knie
		var am_becken := _halter(sk, "Hips", huefte)
		var b0 := sk.get_bone_global_rest(huefte).origin
		var knie_i := sk.find_bone("LowerLeg.L")
		var knie := sk.get_bone_global_rest(knie_i).origin if knie_i >= 0 else b0 - oben * L * 2.0
		var lang := absf((b0 - knie).dot(oben)) * rng.randf_range(0.95, 1.25) + L * 0.3
		var bein_l := sk.find_bone("UpperLeg.L")
		var weite := L * 0.75
		if bein_l >= 0:
			weite = sk.get_bone_global_rest(bein_l).origin.distance_to(b0) * 1.9
		var rock := _zylinder(weite * 0.80, weite * rng.randf_range(1.05, 1.25), lang)
		var rockfarbe: Color = [Color(0.12, 0.14, 0.25), Color(0.45, 0.10, 0.12), Color(0.15, 0.15, 0.16),
				Color(0.62, 0.55, 0.42), Color(0.18, 0.32, 0.25), Color(0.70, 0.42, 0.50)][rng.randi() % 6]
		_teil(am_becken, rock, b0 + oben * L * 0.45 - oben * lang * 0.5, Vector3(1.0, 1.0, 0.78), rockfarbe, oben, vorne)
		if rng.randf() < 0.45:   # Handtasche an der Seite
			var tasche := BoxMesh.new()
			tasche.size = Vector3(L * 0.75, L * 0.6, L * 0.25)
			_teil(am_becken, tasche, b0 + rechts * weite * 1.75 - oben * L * 0.2, Vector3.ONE,
					[Color(0.30, 0.17, 0.09), Color(0.08, 0.08, 0.08), Color(0.60, 0.48, 0.36)][rng.randi() % 3], oben, vorne)
	else:
		var hut := rng.randf()
		if hut < 0.12:
			# Trachtenhut: Filz, schmale Krempe, Kordel, Gamsbart hinten.
			var filz: Color = [Color(0.18, 0.24, 0.16), Color(0.24, 0.24, 0.22), Color(0.12, 0.12, 0.12)][rng.randi() % 3]
			_teil(am_kopf, _zylinder(r * 1.38, r * 1.38, r * 0.06), mitte + oben * r * 0.62, Vector3.ONE, filz, oben, vorne)
			_teil(am_kopf, _zylinder(r * 0.78, r * 0.95, r * 0.75), mitte + oben * r * 0.98, Vector3(1.0, 1.0, 0.9), filz, oben, vorne)
			_teil(am_kopf, _zylinder(r * 0.96, r * 0.97, r * 0.12), mitte + oben * r * 0.7, Vector3(1.0, 1.0, 0.9), Color(0.08, 0.06, 0.04), oben, vorne)
			_teil(am_kopf, _kapsel(r * 0.12, r * 0.7), mitte + oben * r * 1.15 - vorne * r * 0.85, Vector3.ONE, Color(0.35, 0.30, 0.25), oben, vorne)
		elif hut < 0.30:
			# Schirmkappe
			var stoff: Color = [Color(0.10, 0.12, 0.25), Color(0.75, 0.10, 0.10), Color(0.10, 0.10, 0.10), Color(0.85, 0.85, 0.82)][rng.randi() % 4]
			_teil(am_kopf, _kugel(r * 1.04), mitte + oben * r * 0.32, Vector3(1.0, 0.62, 1.0), stoff, oben, vorne)
			var schirm := BoxMesh.new()
			schirm.size = Vector3(r * 1.3, r * 0.05, r * 0.85)
			_teil(am_kopf, schirm, mitte + oben * r * 0.38 + vorne * r * 1.15, Vector3.ONE, stoff, oben, vorne)
		elif hut < 0.40:
			# Strickmuetze
			_teil(am_kopf, _kugel(r * 1.06), mitte + oben * r * 0.3, Vector3(1.0, 0.85, 1.0),
					[Color(0.55, 0.12, 0.10), Color(0.15, 0.20, 0.35), Color(0.35, 0.35, 0.33)][rng.randi() % 3], oben, vorne)
		elif hut < 0.46:
			# Sonnenhut, Stroh
			_teil(am_kopf, _zylinder(r * 1.75, r * 1.75, r * 0.05), mitte + oben * r * 0.6, Vector3.ONE, Color(0.82, 0.72, 0.50), oben, vorne)
			_teil(am_kopf, _zylinder(r * 0.85, r * 0.98, r * 0.6), mitte + oben * r * 0.9, Vector3.ONE, Color(0.82, 0.72, 0.50), oben, vorne)
		elif grau or rng.randf() < 0.25:
			# Eigene Frisur in der Haarfarbe (grau, blond, schwarz ...) statt der Modellfrisur.
			_teil(am_kopf, _kugel(r * 1.02), mitte - vorne * r * 0.2 + oben * r * 0.1, Vector3(1.0, 0.9, 0.9), haar, oben, vorne)
		if rng.randf() < 0.16:   # Rucksack
			var am_ruecken := _halter(sk, "Chest", brust)
			var c0 := sk.get_bone_global_rest(brust).origin
			var sack := BoxMesh.new()
			sack.size = Vector3(L * 1.5, L * 1.7, L * 0.7)
			_teil(am_ruecken, sack, c0 - vorne * L * 0.85 - oben * L * 0.3, Vector3.ONE,
					[Color(0.12, 0.25, 0.40), Color(0.20, 0.20, 0.20), Color(0.55, 0.20, 0.10), Color(0.25, 0.35, 0.20)][rng.randi() % 4], oben, vorne)
	if rng.randf() < 0.22:   # Brille: zwei Glaeser vor den Augen
		var glas := BoxMesh.new()
		glas.size = Vector3(r * 0.42, r * 0.28, r * 0.04)
		for seite: float in [-1.0, 1.0]:
			_teil(am_kopf, glas, mitte + rechts * seite * r * 0.33 + vorne * r * 0.98 - oben * r * 0.02,
					Vector3.ONE, Color(0.05, 0.05, 0.06), oben, vorne)


## Ein Knotenpaar am Knochen: BoneAttachment3D folgt dem Knochen, der Halter darunter
## setzt den Skelettraum der Ruhelage zurueck - die Teile liegen in Skelettkoordinaten.
func _halter(sk: Skeleton3D, knochen: String, i: int) -> Node3D:
	var b := BoneAttachment3D.new()
	b.bone_name = knochen
	sk.add_child(b)
	var h := Node3D.new()
	h.transform = sk.get_bone_global_rest(i).affine_inverse()
	b.add_child(h)
	return h


func _teil(halter: Node3D, mesh: Mesh, ort: Vector3, dehnung: Vector3, farbe: Color,
		oben: Vector3, vorne: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var x := oben.cross(vorne).normalized()
	m.transform = Transform3D(Basis(x * dehnung.x, oben * dehnung.y, vorne * dehnung.z), ort)
	m.material_override = _stoff(farbe)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halter.add_child(m)


static func _stoff(farbe: Color) -> StandardMaterial3D:
	var schluessel := farbe.to_html()
	if not _stoffe.has(schluessel):
		var m := StandardMaterial3D.new()
		m.albedo_color = farbe
		m.roughness = 0.85
		_stoffe[schluessel] = m
	return _stoffe[schluessel]


static func _kugel(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m


static func _kapsel(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = 10
	m.rings = 3
	return m


static func _zylinder(oben_r: float, unten_r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = oben_r
	m.bottom_radius = unten_r
	m.height = h
	m.radial_segments = 14
	m.rings = 1
	return m


# --- Zehn Grundmodelle ------------------------------------------------------------
## Aus den zwei Quaternius-Modellen werden zehn Koerper: das Netz wird in der Ruhelage am
## Skelett umgeformt - Umfang je Knochen (Hueften, Taille, Bauch, Schultern, Arme, Beine),
## eine Brust, ein groesserer oder kleinerer Kopf. Rig und Animationen bleiben unberuehrt,
## jede Form wird einmal gerechnet und von allen Figuren dieses Modells geteilt.
##   basis: Index in ARTEN; frau: Frisur, Rock (siehe ausstatten), "zufall" = halb und halb
##   groesse: Koerperhoehe (1 = HOEHE); umfang: Knochen -> Faktor quer zur Knochenachse
##   kopf: Kopf rundum (um die Kopfmitte); brust: Brust nach vorn in Kopflaengen
const GRUNDMODELLE := [
	{"name": "Mann", "basis": 0, "frau": false, "groesse": 1.0, "kopf": 1.0, "brust": 0.0, "umfang": {}},
	{"name": "Arbeiter", "basis": 1, "frau": false, "groesse": 1.0, "kopf": 1.0, "brust": 0.0, "umfang": {}},
	{"name": "Frau", "basis": 0, "frau": true, "groesse": 0.94, "kopf": 0.92, "brust": 0.30,
		"umfang": {"Hips": 1.45, "UpperLeg": 1.22, "Abdomen": 0.78, "Torso": 0.84, "Chest": 0.86,
			"Neck": 0.72, "Shoulder": 0.62, "UpperArm": 0.70, "LowerArm": 0.72, "LowerLeg": 0.88}},
	{"name": "Frau kraeftig", "basis": 0, "frau": true, "groesse": 0.93, "kopf": 0.95, "brust": 0.42,
		"umfang": {"Hips": 1.75, "UpperLeg": 1.50, "Abdomen": 1.55, "Torso": 1.30, "Chest": 1.10,
			"Neck": 1.0, "Shoulder": 0.85, "UpperArm": 1.20, "LowerArm": 1.0, "LowerLeg": 1.15}},
	{"name": "Mann kraeftig", "basis": 0, "frau": false, "groesse": 1.0, "kopf": 1.02, "brust": 0.0,
		"umfang": {"Hips": 1.45, "UpperLeg": 1.35, "Abdomen": 2.10, "Torso": 1.75, "Chest": 1.30,
			"Neck": 1.40, "Shoulder": 1.20, "UpperArm": 1.35, "LowerArm": 1.20, "LowerLeg": 1.15}},
	{"name": "Mann schlank", "basis": 0, "frau": false, "groesse": 1.06, "kopf": 0.97, "brust": 0.0,
		"umfang": {"Hips": 0.80, "UpperLeg": 0.76, "Abdomen": 0.70, "Torso": 0.76, "Chest": 0.84,
			"Neck": 0.80, "Shoulder": 0.88, "UpperArm": 0.72, "LowerArm": 0.76, "LowerLeg": 0.78}},
	{"name": "Seniorin", "basis": 0, "frau": true, "groesse": 0.91, "kopf": 0.95, "brust": 0.18, "grau": true,
		"umfang": {"Hips": 1.50, "UpperLeg": 1.20, "Abdomen": 1.45, "Torso": 1.15, "Chest": 0.95,
			"Neck": 0.85, "Shoulder": 0.70, "UpperArm": 0.85, "LowerArm": 0.80, "LowerLeg": 0.90}},
	{"name": "Senior", "basis": 0, "frau": false, "groesse": 0.96, "kopf": 1.0, "brust": 0.0, "grau": true,
		"umfang": {"Hips": 1.15, "UpperLeg": 0.90, "Abdomen": 1.70, "Torso": 1.35, "Chest": 0.95,
			"Neck": 1.05, "Shoulder": 0.85, "UpperArm": 0.85, "LowerArm": 0.85, "LowerLeg": 0.82}},
	{"name": "Kind", "basis": 0, "frau": "zufall", "groesse": 0.64, "kopf": 1.35, "brust": 0.0,
		"umfang": {"Hips": 0.95, "UpperLeg": 0.85, "Abdomen": 1.05, "Torso": 0.85, "Chest": 0.80,
			"Neck": 0.70, "Shoulder": 0.70, "UpperArm": 0.72, "LowerArm": 0.75, "LowerLeg": 0.80}},
	{"name": "Jugendliche", "basis": 0, "frau": "zufall", "groesse": 0.88, "kopf": 1.06, "brust": 0.0,
		"umfang": {"Hips": 0.92, "UpperLeg": 0.88, "Abdomen": 0.84, "Torso": 0.86, "Chest": 0.88,
			"Neck": 0.84, "Shoulder": 0.86, "UpperArm": 0.82, "LowerArm": 0.84, "LowerLeg": 0.88}},
]
static var _formen := {}   ## "modell|netz" -> umgeformtes ArrayMesh


## Formt die Netze unter modell nach dem Grundmodell um (Ergebnis je Modell zwischengespeichert).
static func _forme(modell: Node, nummer: int) -> void:
	var g: Dictionary = GRUNDMODELLE[nummer]
	var umfang: Dictionary = g["umfang"]
	if umfang.is_empty() and float(g["kopf"]) == 1.0 and float(g["brust"]) == 0.0:
		return
	var sk: Skeleton3D = null
	for k in modell.find_children("*", "Skeleton3D", true, false):
		sk = k
	if sk == null:
		return
	for mi: MeshInstance3D in modell.find_children("*", "MeshInstance3D", true, false):
		var schluessel := "%d|%s" % [nummer, mi.name]
		if not _formen.has(schluessel):
			_formen[schluessel] = _forme_netz(mi, sk, g)
		if _formen[schluessel] != null:
			mi.mesh = _formen[schluessel]


static func _forme_netz(mi: MeshInstance3D, sk: Skeleton3D, g: Dictionary) -> ArrayMesh:
	var alt := mi.mesh as ArrayMesh
	if alt == null or mi.skin == null:
		return null
	var umfang: Dictionary = g["umfang"]
	var kopf_f := float(g["kopf"])
	var brust := float(g["brust"])
	# Knochen der Bindungen: Name ohne .L/.R -> Faktor; Achse vom Knochen zum ersten Kind.
	var skin := mi.skin
	var faktor := PackedFloat32Array()
	var achse_a := PackedVector3Array()
	var achse_b := PackedVector3Array()
	var ist_kopf := PackedByteArray()
	var ist_brust := PackedByteArray()
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(skin.get_bind_name(i))
		var name := sk.get_bone_name(b) if b >= 0 else ""
		var kurz := name.trim_suffix(".L").trim_suffix(".R")
		faktor.append(float(umfang.get(kurz, 1.0)))
		var a := sk.get_bone_global_rest(b).origin if b >= 0 else Vector3.ZERO
		var e := a
		if b >= 0:
			var kinder := sk.get_bone_children(b)
			if kinder.size() > 0:
				e = sk.get_bone_global_rest(kinder[0]).origin
		achse_a.append(a)
		achse_b.append(e)
		ist_kopf.append(1 if name == "Head" else 0)
		ist_brust.append(1 if name == "Chest" else 0)
	var k0 := sk.get_bone_global_rest(sk.find_bone("Head")).origin
	var k1 := sk.get_bone_global_rest(sk.find_bone("Head_end")).origin
	var oben := (k1 - k0).normalized()
	var L := k0.distance_to(k1)
	var kopfmitte := k0 + oben * L * KOPF_MITTE
	var vorne := (VORNE_IM_SKELETT - oben * VORNE_IM_SKELETT.dot(oben)).normalized()
	var brust_mitte := sk.get_bone_global_rest(sk.find_bone("Chest")).origin + oben * L * 0.35 + vorne * L * 0.3

	var neu := ArrayMesh.new()
	for s in alt.get_surface_count():
		var felder := alt.surface_get_arrays(s)
		var ecken: PackedVector3Array = felder[Mesh.ARRAY_VERTEX]
		var knochen: PackedInt32Array = felder[Mesh.ARRAY_BONES]
		var gewichte: PackedFloat32Array = felder[Mesh.ARRAY_WEIGHTS]
		var je := knochen.size() / maxi(1, ecken.size())
		for v in ecken.size():
			var p := ecken[v]
			var d := Vector3.ZERO
			var kopfanteil := 0.0
			var brustanteil := 0.0
			for j in je:
				var w := gewichte[v * je + j]
				if w <= 0.0:
					continue
				var bi := knochen[v * je + j]
				if bi < 0 or bi >= faktor.size():
					continue
				if ist_kopf[bi] == 1:
					kopfanteil += w
					continue
				if ist_brust[bi] == 1:
					brustanteil += w
				var f := faktor[bi]
				if f == 1.0:
					continue
				var a := achse_a[bi]
				var ab := achse_b[bi] - a
				var t := 0.0
				if ab.length_squared() > 1e-12:
					t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				d += (p - (a + ab * t)) * (f - 1.0) * w
			# Kopf rundum um seine Mitte (Kind: grosser Kopf).
			if kopfanteil > 0.0 and kopf_f != 1.0:
				d += (p - kopfmitte) * (kopf_f - 1.0) * kopfanteil
			# Brust: vorn auf Brusthoehe sanft nach vorn gewoelbt, links und rechts je ein Bogen.
			if brust > 0.0 and brustanteil > 0.0:
				var q := p - brust_mitte
				var vor := q.dot(vorne)
				if vor > -L * 0.4:
					var hoch := q.dot(oben)
					var quer := absf(q.dot(oben.cross(vorne)))
					var glocke := exp(-pow(hoch / (L * 0.42), 2.0)) * exp(-pow((quer - L * 0.32) / (L * 0.34), 2.0))
					d += vorne * brust * L * glocke * brustanteil * clampf((vor + L * 0.4) / (L * 0.5), 0.0, 1.0)
			ecken[v] = p + d
		felder[Mesh.ARRAY_VERTEX] = ecken
		var flaggen := alt.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder, [], {}, flaggen)
		neu.surface_set_material(s, alt.surface_get_material(s))
		neu.surface_set_name(s, alt.surface_get_name(s))
	return neu


# --- Echte Menschen (MPFB) ---------------------------------------------------------
## Gebaut mit Tools/baue_menschen.py (MakeHuman-Assets, CC0), bewegt mit der Quaternius
## Universal Animation Library (CC0), uebertragen von Tools/uebertrage_animationen.py.
const MENSCHEN := ["Mann_jung", "Frau_jung", "Mann_mittel", "Frau_mittel", "Senior", "Seniorin",
		"Mann_kraeftig", "Frau_elegant", "Mann_anzug", "Frau_sport", "Kind", "Arbeiter", "Mann_afrikanisch",
		"Punk", "Punkerin", "Frau_strasse", "Frau_strasse2", "Rollstuhlfahrer"]
## Clipnamen der alten Figuren -> Bibliothek (Godot nimmt das "_Loop" ab und setzt Schleife).
const CLIPS := {
	"Idle": "Idle", "Idle_Neutral": "Idle_Talking", "Idle_Gun": "Pistol_Idle", "Walk": "Walk",
	"Run": "Jog_Fwd", "Sprint": "Sprint", "Death": "Death01", "HitRecieve": "Hit_Chest",
	"HitRecieve_2": "Hit_Head", "Roll": "Roll", "Wave": "Interact", "Gun_Shoot": "Pistol_Shoot",
	"Punch": "Punch_Jab", "Zielen": "Pistol_Aim_Neutral", "Sitzen": "Sitting_Idle", "Sitzen_Reden": "Sitting_Talking", "Reden": "Idle_Talking", "Tanzen": "Dance",
}
static var _bibliothek: AnimationLibrary
static var _menschen_szenen := {}


static var _menschen_verfuegbar := not "--altfiguren" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://daten/modelle/Menschen/Menschen_Animationen.glb")
static var _angefordert := {}
static var _ladeschritt := -1
static var _rollstuhl_szene: PackedScene
static var _vorbereitet := 0


## Ein Zubehörtyp je Ladebild. Der Spieler kann den Vorlauf weiterhin
## abbrechen. Die normalen Aufrufe laden dann nur noch fehlendes Zubehör.
static func zubehoer_vorladen() -> void:
	if not _menschen_verfuegbar or _vorbereitet >= 3:
		return
	if _vorbereitet == 0:
		_rollstuhl_laden()
	else:
		var typ := "Punk" if _vorbereitet == 1 else "Punkerin"
		if not mensch_bereit(MENSCHEN.find(typ)):
			return
		if _menschen_szenen[typ] != null:
			preload("res://scripts/haarkamm.gd").vorbereiten(_menschen_szenen[typ],typ)
	_vorbereitet += 1


static func _rollstuhl_laden() -> PackedScene:
	if _rollstuhl_szene == null and ResourceLoader.exists("res://daten/modelle/Rollstuhl.glb"):
		_rollstuhl_szene = load("res://daten/modelle/Rollstuhl.glb")
	return _rollstuhl_szene


# Auch die letzten Vorladungen abholen, wenn keine weitere Figur mehr
# in Sicht kommt. Erst beim Verlassen der Welt darf das blockieren.
static func ladeauftraege_abschliessen() -> void:
	for pfad: String in _angefordert.values():
		if ResourceLoader.load_threaded_get_status(pfad)!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(pfad)
	_angefordert.clear()


static func mensch_verfuegbar() -> bool:
	return _menschen_verfuegbar


## Die Straßenfigur wird erst in 55 m Entfernung detailliert. Die mehrere MB
## großen Modelle schon davor einlesen, ohne den Physikschritt zu blockieren.
static func mensch_bereit(nummer: int) -> bool:
	if not _menschen_verfuegbar:
		return true
	var name: String = MENSCHEN[posmod(nummer, MENSCHEN.size())]
	if _menschen_szenen.has(name):
		return true
	if Engine.get_physics_frames() != _ladeschritt:
		_ladeschritt = Engine.get_physics_frames()
		for angefragt: String in _angefordert.keys():
			var pfad: String = _angefordert[angefragt]
			match ResourceLoader.load_threaded_get_status(pfad):
				ResourceLoader.THREAD_LOAD_LOADED:
					_menschen_szenen[angefragt] = ResourceLoader.load_threaded_get(pfad)
					_angefordert.erase(angefragt)
				ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					_menschen_szenen[angefragt] = null
					_angefordert.erase(angefragt)
	if _menschen_szenen.has(name):
		return true
	if not _angefordert.has(name) and _angefordert.size() < 2:
		var pfad := "res://daten/modelle/Menschen/%s.glb" % name
		if ResourceLoader.exists(pfad) and ResourceLoader.load_threaded_request(pfad, "PackedScene") == OK:
			_angefordert[name] = pfad
		else:
			_menschen_szenen[name] = null
	return false


## Ein echter Mensch: nummer waehlt umlaufend aus MENSCHEN.
static func mensch(nummer: int, spielerprofil := -1) -> Figur:
	if not mensch_verfuegbar():
		return neu(nummer)
	var name: String = MENSCHEN[posmod(nummer, MENSCHEN.size())]
	if not _menschen_szenen.has(name):
		var pfad := "res://daten/modelle/Menschen/%s.glb" % name
		_menschen_szenen[name] = load(pfad) if ResourceLoader.exists(pfad) else null
	var szene: PackedScene = _menschen_szenen[name]
	if szene == null:
		return neu(nummer)
	var f := Figur.new()
	f.name = "Mensch"
	f.echt = true
	f.mensch_name = name
	f._spielerprofil = spielerprofil
	f.frau = name.begins_with("Frau") or name == "Seniorin"
	f._innen.rotation.y = PI
	f.add_child(f._innen)
	var modell := szene.instantiate()
	f._innen.add_child(modell)
	_haare_schneiden(modell)
	f._mimik_einrichten.call_deferred()
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	modell.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", _hole_bibliothek())
	f._anim = ap
	var rng := RandomNumberGenerator.new()
	rng.seed = nummer * 7919 + 17
	var b := rng.randf_range(0.97, 1.04)
	f.statur = Vector3(b, rng.randf_range(0.97, 1.03), b)
	f._innen.scale = f.statur
	f.spiele("Idle")
	return f


## Die gemeinsame Bibliothek: nur Drehungen und die Beckenhoehe. Die Laengen der Knochen sind
## je Mensch verschieden (Kind!) - Positionsspuren der uebrigen Knochen wuerden sie verbiegen.
static func _hole_bibliothek() -> AnimationLibrary:
	if _bibliothek != null:
		return _bibliothek
	_bibliothek = AnimationLibrary.new()
	var quelle := (load("res://daten/modelle/Menschen/Menschen_Animationen.glb") as PackedScene).instantiate()
	var ap := quelle.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		for n in ap.get_animation_list():
			var a := ap.get_animation(n).duplicate() as Animation
			for t in range(a.get_track_count() - 1, -1, -1):
				var art := a.track_get_type(t)
				var pfad := String(a.track_get_path(t))
				if art == Animation.TYPE_SCALE_3D or (art == Animation.TYPE_POSITION_3D and not pfad.ends_with(":pelvis")):
					a.remove_track(t)
			if not String(n) in ["Pistol_Aim_Neutral", "Pistol_Aim_Up", "Pistol_Aim_Down", "Death01", "Hit_Chest", "Hit_Head", "Roll", "Interact", "Pistol_Shoot",
					"Punch_Jab", "Jump_Start", "Jump_Land", "Sitting_Enter", "Sitting_Exit", "PickUp_Table"]:
				a.loop_mode = Animation.LOOP_LINEAR
			_bibliothek.add_animation(n, a)
	quelle.free()
	return _bibliothek


## Haare, Brauen und Wimpern sind Karten mit Alpha: als Alpha-Schnitt zeichnen (sortiert nicht,
## wirft Schatten), beidseitig.
static func _haare_schneiden(modell: Node) -> void:
	for mi: MeshInstance3D in modell.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null:
				continue
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				if not _haarmaterialien.has(mat):
					var neu := mat.duplicate() as BaseMaterial3D
					neu.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					neu.alpha_scissor_threshold = 0.42
					neu.cull_mode = BaseMaterial3D.CULL_DISABLED
					_haarmaterialien[mat] = neu
				mi.set_surface_override_material(i,_haarmaterialien[mat])


var _hand_sk: Skeleton3D
var _hand_i := -2
var _griff: Waffenhand


# Die rechte Hand führt. Die zweite Hand liegt je nach Modell am Griff
# oder unter dem Vorderschaft. Die Armbewegung des Gangs bleibt erhalten.
class Waffenhand extends SkeletonModifier3D:
	# Kalibriert am Handgelenk der Zielanimation, im Koordinatensystem der Waffe.
	# Die leichte Rollung bringt auch den kleinen Finger außen um den Griff.
	const HANDLAGE := Quaternion(-.595505, -.233806, .248010, .727461)
	const STUETZLAGE := Quaternion(-.583075, .263277, -.284058, .714157)
	const LOCKER := Vector3(-.26,.83,.018)
	const ANGELEGT := Vector3(-.32787,.84265,.14723)
	# Seitliche Öffnung am Knöchel und Korrektur der drei Beugewinkel zum Clip.
	const GRIFF := {
		"index": Vector4(.12, .22, .01, -.05),
		"middle": Vector4(-.07, -.44, -.13, .14),
		"ring": Vector4(-.02, -1.13, .14, .29),
		"pinky": Vector4(.13, -1.82, .33, .32),
		"thumb": Vector4(-.67, -.10, .06, .02)
	}
	const STUETZE := {
		"index": Vector4(-.14, -.11, -.49, -.25),
		"middle": Vector4(.42, -.15, -.14, .02),
		"ring": Vector4(.44, -.44, -.15, .02),
		"pinky": Vector4(.60, -.38, -.28, -.01),
		"thumb": Vector4(-.35, -.41, .13, -.28)
	}
	# Auf dem Vorderschaft liegen die Finger nebeneinander, der Daumen
	# bleibt seitlich. Die kurze Waffe stützen sie an der anderen Hand.
	const SCHAFT := {
		"index": Vector4(-.08, .56, .87, .42),
		"middle": Vector4(-.02, .68, 1.01, .53),
		"ring": Vector4(.02, .74, 1.05, .55),
		"pinky": Vector4(.08, .81, 1.10, .59)
	}
	var griffpunkt := LOCKER
	var am_abzug: Array[Quaternion] = []
	var geschlossen: Array[Quaternion] = []
	var mittelglied := -1
	var waffe: Waffe
	var richtung := Vector3.ZERO
	var hand := -1
	var laenge := .1
	var finger := PackedInt32Array()
	var drehungen: Array[Quaternion] = []
	var stuetzfinger := PackedInt32Array()
	var umfassen: Array[Quaternion] = []
	var schale: Array[Quaternion] = []
	var abzug := PackedInt32Array()
	var druck: Array[Quaternion] = []
	var impuls := 0.0
	var schuesse := 0
	var beugung := 0.0
	var abzugwinkel := 0.0
	var schaft := 0.0
	var faust := Vector3.INF
	var links := PackedInt32Array()
	var rechts := PackedInt32Array()
	var anschlag := 0.0
	var rueckweg := 0.0

	func vorbereiten(sk: Skeleton3D, index: int, modell: Waffe, clip: Animation) -> void:
		waffe = modell
		schuesse = modell.schuesse
		hand = index
		for teil in ["upperarm", "lowerarm", "hand"]:
			links.append(sk.find_bone(teil + "_l"))
			rechts.append(sk.find_bone(teil + "_r"))
		var mitte := sk.find_bone("middle_01_r")
		if mitte>=0:
			laenge = sk.get_bone_rest(mitte).origin.length()
		if clip!=null:
			for spur in clip.get_track_count():
				if clip.track_get_type(spur)!=Animation.TYPE_ROTATION_3D: continue
				var knochen := String(clip.track_get_path(spur).get_concatenated_subnames())
				if knochen.get_slice("_",0) not in ["index","middle","ring","pinky","thumb"] or not knochen.ends_with("_r"): continue
				var i := sk.find_bone(knochen)
				if i>=0:
					var pose := clip.rotation_track_interpolate(spur,minf(.25,clip.length))
					var glied := knochen.get_slice("_",1).to_int()-1
					if glied<0 or glied>2: continue
					var name_finger := knochen.get_slice("_",0)
					var winkel: Vector4 = GRIFF[name_finger]
					var korrigiert := pose * Quaternion(Vector3.BACK, winkel.x if glied==0 else 0.0) * Quaternion(Vector3.RIGHT, winkel[glied+1])
					if name_finger=="index":
						if glied==1: mittelglied = finger.size()
						abzug.append(finger.size())
						druck.append(korrigiert * Quaternion(Vector3.RIGHT, [.03,.30,.105][glied]))
						pose = sk.get_bone_rest(i).basis.get_rotation_quaternion()
					finger.append(i)
					var krumm := sk.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,[1.05,1.30,.76][glied])
					geschlossen.append(krumm if name_finger=="index" else korrigiert)
					drehungen.append(pose)
					am_abzug.append(korrigiert)
					# Im gespiegelten Rig wechselt das Vorzeichen um Y und Z.
					var j := sk.find_bone(knochen.trim_suffix("_r")+"_l")
					if j<0: continue
					var gespiegelt := Quaternion(pose.x,-pose.y,-pose.z,pose.w)
					var offen := sk.get_bone_rest(j).basis.get_rotation_quaternion()
					if name_finger=="index":
						gespiegelt = offen*Quaternion(Vector3.RIGHT,[.97,1.10,.66][glied])
					stuetzfinger.append(j)
					var kurz := offen.slerp(gespiegelt,.88 if name_finger!="thumb" else .62)
					var linkswinkel: Vector4 = STUETZE[name_finger]
					umfassen.append(kurz * Quaternion(Vector3.BACK,linkswinkel.x if glied==0 else 0.0) * Quaternion(Vector3.RIGHT,linkswinkel[glied+1]))
					if name_finger=="thumb":
						schale.append(offen.slerp(gespiegelt,.40)*Quaternion(Vector3.BACK, [.18,.04,0.0][glied]))
					else:
						var bogen: Vector4 = SCHAFT[name_finger]
						schale.append(offen * Quaternion(Vector3.BACK, bogen.x if glied==0 else 0.0) * Quaternion(Vector3.RIGHT, bogen[glied+1]))
		sk.add_child(self)
		# Erst nach dem Oberkörper und allen anderen Modifikatoren ablesen.
		sk.skeleton_updated.connect(anlegen)

	func _fingerpose(sk: Skeleton3D, delta: float, gewicht: float) -> void:
		if schuesse!=waffe.schuesse:
			impuls = 1.0
			schuesse = waffe.schuesse
		else:
			impuls = move_toward(impuls,0.0,delta*6.0)
		# Erst kurz halten, dann weich lösen. Der Bewegungsweg hängt nicht
		# davon ab, ob der nächste Bildwechsel nach 16 oder 50 ms kommt.
		var zug := smoothstep(.0,.65,impuls)
		griffpunkt = LOCKER.lerp(ANGELEGT,gewicht)
		for i in finger.size():
			var pose := drehungen[i].slerp(am_abzug[i],gewicht)
			if zug>0.0:
				var k := abzug.find(i)
				if k>=0: pose = pose.slerp(druck[k],zug)
			sk.set_bone_pose_rotation(finger[i],pose)
			if i==mittelglied: abzugwinkel = pose.angle_to(am_abzug[i])
		beugung = 0.0
		if gewicht<=0.0: return
		for i in stuetzfinger.size():
			var j := stuetzfinger[i]
			var pose := umfassen[i].slerp(schale[i],schaft)
			var ausgang := sk.get_bone_pose_rotation(j)
			sk.set_bone_pose_rotation(j,ausgang.slerp(pose,gewicht))
			beugung = maxf(beugung,ausgang.angle_to(pose)*gewicht)

	func _process_modification_with_delta(delta: float) -> void:
		if not is_instance_valid(waffe) or not waffe.is_visible_in_tree():
			anschlag = 0.0
			return
		var sk := get_skeleton()
		if finger.is_empty() or -1 in links or -1 in rechts: return
		if waffe.nahkampf():
			anschlag = 0.0
			impuls = 0.0
			schuesse = waffe.schuesse
			griffpunkt = ANGELEGT
			for i in finger.size():
				sk.set_bone_pose_rotation(finger[i],geschlossen[i])
			return
		anschlag = move_toward(anschlag, 1.0 if richtung.length_squared()>.01 else 0.0, delta*7.0)
		var gewicht := smoothstep(.2,1.0,anschlag)
		schaft = move_toward(schaft,0.0 if waffe.art in Waffe.Form.KURZ else 1.0,delta*8.0)
		_fingerpose(sk,delta,gewicht)
		if gewicht<=0.0: return
		var vor := richtung if richtung.length_squared()>.01 else -waffe.global_basis.z.normalized()
		if absf(vor.y)>.98: return
		var quer := vor.cross(Vector3.UP).normalized()
		var hoch := quer.cross(vor)
		# Bei langen Modellen die rechte Hand zum Körper zurücknehmen. So
		# erreicht die Stützhand den Vorderschaft ohne gedehnte Knochen.
		var lang := waffe.art in [Waffe.Art.SCHROTFLINTE,Waffe.Art.RAKETENWERFER,Waffe.Art.PRAEZISION,Waffe.Art.KARABINER]
		var mass := clampf(laenge*(sk.global_transform*sk.get_bone_global_pose(hand)).basis.y.length()/.103,.62,1.10)
		var rueck := .155 if lang else (.095 if waffe.art==Waffe.Art.MASCHINE else 0.0)
		rueckweg = move_toward(rueckweg,rueck,delta*1.6)
		var inv := sk.global_transform.affine_inverse()
		var auflage := vor*.01381-quer*.03614-hoch*.02513
		var unterseite := .001 if waffe.art==Waffe.Art.RAKETENWERFER else .011
		var weg := .176 if waffe.art==Waffe.Art.MASCHINE else .202
		auflage = auflage.lerp(vor*weg+quer*.031+hoch*unterseite, schaft)
		var visier := inv.basis*Basis.looking_at(vor,Vector3.UP)
		var kurz := (visier*Basis(STUETZLAGE.normalized())).orthonormalized()
		var innen := hoch
		var quergriff := (quer*.79+vor*.61).normalized()
		var zielbasis := (inv.basis*Basis(innen,quergriff,innen.cross(quergriff))).orthonormalized()
		var lage := kurz.slerp(zielbasis,schaft)
		var auflagepunkt := inv.basis*(auflage*mass) - lage.y*lerpf(.72,.99, schaft)*laenge
		# Die Zielrichtung ändert sich auch beim Gehen. Das Handgelenk folgt
		# ihr im Raum des Unterarms, dessen eigene Animation erhalten bleibt.
		var greifbasis := (visier*Basis(HANDLAGE.normalized())).orthonormalized()
		var unterarm := sk.get_bone_global_pose(sk.get_bone_parent(hand)).basis.orthonormalized()
		var zielhand := (unterarm.transposed()*greifbasis).get_rotation_quaternion()
		sk.set_bone_pose_rotation(hand,sk.get_bone_pose_rotation(hand).slerp(zielhand,gewicht))
		var mitte := griffpunkt*laenge
		if rueckweg>.001:
			# Wenn der linke Arm zu kurz wäre, beide Hände gemeinsam zurückführen.
			# Sonst klafft am ausgestreckten Arm unter dem Schaft ein Luftspalt.
			var rechte := sk.get_bone_global_pose(hand)
			var ziel := rechte.origin + inv.basis*((-vor+quer*.47-hoch*.27)*rueckweg*mass)
			var schulter := sk.get_bone_global_pose(links[0]).origin
			var elle := sk.get_bone_global_pose(links[1]).origin
			var radius := schulter.distance_to(elle)+elle.distance_to(sk.get_bone_global_pose(links[2]).origin)
			var griffweg := ziel+rechte.basis*mitte+auflagepunkt-schulter
			ziel += (griffweg.limit_length(radius*.99)-griffweg)*schaft
			_arm(sk,rechts,ziel,inv.basis*(quer*.65-hoch),gewicht)
		var handziel := sk.get_bone_global_pose(hand)*mitte + auflagepunkt
		_arm(sk,links,handziel,inv.basis*(-quer*.53-hoch),gewicht,lage)

	# Die zwei Armlängen bestimmen den Ellenbogen. Nur Drehungen anpassen,
	# ohne das Handgelenk zu verdrehen oder die Unterarme zu skalieren.
	func _arm(sk: Skeleton3D, kette: PackedInt32Array, ziel: Vector3, seite: Vector3, gewicht: float, lage := Basis.IDENTITY) -> void:
		var a := sk.get_bone_global_pose(kette[0]).origin
		var b := sk.get_bone_global_pose(kette[1]).origin
		var c := sk.get_bone_global_pose(kette[2])
		var l := a.distance_to(b)
		var r := b.distance_to(c.origin)
		var achse := (ziel-a).normalized()
		if minf(l,r)<.001 or achse.is_zero_approx(): return
		var d := clampf(a.distance_to(ziel),absf(l-r)+.0001,l+r-.0001)
		var x := (l*l-r*r+d*d)/(2.0*d)
		var knick := seite.slide(achse).normalized()
		if knick.is_zero_approx(): return
		var e := a+achse*x+knick*sqrt(maxf(0,l*l-x*x))
		var oben := Quaternion((b-a).normalized(),(e-a).normalized())
		var unten := Quaternion((c.origin-b).normalized(),(a+achse*d-e).normalized())
		var eltern := sk.get_bone_global_pose(sk.get_bone_parent(kette[0])).basis.orthonormalized()
		var ziele := [Basis(oben)*sk.get_bone_global_pose(kette[0]).basis.orthonormalized(),
			Basis(unten)*sk.get_bone_global_pose(kette[1]).basis.orthonormalized(),lage if kette==links else c.basis.orthonormalized()]
		for i in 3:
			var lokal: Basis = eltern.transposed()*ziele[i]
			var q := sk.get_bone_pose_rotation(kette[i]).slerp(lokal.get_rotation_quaternion(),gewicht)
			sk.set_bone_pose_rotation(kette[i],q)
			eltern = ziele[i]

	func anlegen() -> void:
		if not is_instance_valid(waffe) or not waffe.visible: return
		var sk := get_skeleton()
		if sk==null or not sk.is_visible_in_tree(): return
		var t := sk.global_transform * sk.get_bone_global_pose(hand)
		# Griffmitte innerhalb der gekrümmten Finger, nicht auf dem Handrücken.
		# Rechter Handknochen des MPFB-Rigs, Maß vom Gelenk bis zum Mittelfinger.
		var mass := clampf(laenge*t.basis.y.length()/.103,.62,1.10)
		var lokal := griffpunkt if not finger.is_empty() else Vector3(0,.70,0)
		faust = t*(lokal*laenge)
		var vorn := t.basis*Vector3(-.04,.982,-.18)
		var oben := t.basis*Vector3(.35,.17,.92)
		var lage := Transform3D(Basis.looking_at(vorn,oben),faust)
		waffe.anlegen(lage,richtung,mass*.82)


func halte_waffe(waffe: Waffe, richtung: Vector3) -> bool:
	if _griff==null:
		if not hand_ort().is_finite(): return false
		var pose: Animation
		if echt and _anim!=null and _anim.has_animation("Pistol_Aim_Neutral"):
			pose = _anim.get_animation("Pistol_Aim_Neutral")
		_griff = Waffenhand.new()
		_griff.vorbereiten(_hand_sk,_hand_i,waffe,pose)
	_griff.richtung = richtung
	_griff.anlegen()
	return _griff.faust.is_finite()


func griff_sitzt(waffe: Waffe) -> bool:
	return _griff!=null and _griff.waffe==waffe and _griff.faust.is_finite() \
		and (not echt or _griff.finger.size()>=12) and _griff.faust.distance_to(waffe.griffmitte())<.001 \
		and waffe.muendung().is_finite() and waffe.muendung().distance_to(_griff.faust)>.07


## Weltlage der rechten Handflaeche (fuer die Waffe), oder NAN-Vektor ohne Skelett.
func hand_ort() -> Vector3:
	if _hand_i == -2:
		_hand_i = -1
		for k in _innen.find_children("*", "Skeleton3D", true, false):
			_hand_sk = k
		if _hand_sk != null:
			for n in ["hand_r", "Wrist.R"]:
				_hand_i = _hand_sk.find_bone(n)
				if _hand_i >= 0:
					break
	if _hand_sk == null or _hand_i < 0:
		return Vector3(NAN, NAN, NAN)
	var t := _hand_sk.global_transform * _hand_sk.get_bone_global_pose(_hand_i)
	# Vom Handgelenk ein Stueck in die Handflaeche (der Knochen zeigt zu den Fingern).
	return t.origin + t.basis.y.normalized() * 0.07


# --- Ragdoll -----------------------------------------------------------------------
## Angefahren, umgeworfen, von einer Explosion getroffen: die Physik uebernimmt den Koerper.
## Elf Teile mit Massen wie bei einem Erwachsenen (zusammen gut 70 kg), Kegelgelenke.
## Knochen: MPFB-Spiel-Rig. impuls: Geschwindigkeit in m/s, die der Koerper mitbekommt.
const RAGDOLL := {
	# Knochen: [Kind fuer die Laenge, Halbmesser m, Masse kg]
	"pelvis": ["spine_01", 0.13, 11.0], "spine_02": ["neck_01", 0.15, 16.0], "head": ["", 0.11, 5.0],
	"upperarm_l": ["lowerarm_l", 0.05, 2.2], "upperarm_r": ["lowerarm_r", 0.05, 2.2],
	"lowerarm_l": ["hand_l", 0.04, 1.6], "lowerarm_r": ["hand_r", 0.04, 1.6],
	"thigh_l": ["calf_l", 0.08, 8.5], "thigh_r": ["calf_r", 0.08, 8.5],
	"calf_l": ["foot_l", 0.055, 4.0], "calf_r": ["foot_r", 0.055, 4.0],
}
var _sim: PhysicalBoneSimulator3D
var _becken: PhysicalBone3D


func liegt() -> bool:
	return _sim != null


func ragdoll(impuls: Vector3) -> void:
	if not echt or _rollstuhl != null or _sim != null or not is_inside_tree():
		return
	var sk: Skeleton3D = null
	for k in _innen.find_children("*", "Skeleton3D", true, false):
		sk = k
	if sk == null:
		return
	if _anim != null:
		_anim.stop()
	_aktuell = ""
	var eigner: PhysicsBody3D = null
	var n := get_parent()
	while n != null and eigner == null:
		eigner = n as PhysicsBody3D
		n = n.get_parent()
	_sim = PhysicalBoneSimulator3D.new()
	sk.add_child(_sim)
	var teile: Array[PhysicalBone3D] = []
	for name: String in RAGDOLL:
		var i := sk.find_bone(name)
		if i < 0:
			continue
		var d: Array = RAGDOLL[name]
		var laenge := 0.24
		var kind := sk.find_bone(String(d[0])) if String(d[0]) != "" else -1
		if kind >= 0:
			laenge = sk.get_bone_global_rest(i).origin.distance_to(sk.get_bone_global_rest(kind).origin) * statur.y
		var pb := PhysicalBone3D.new()
		pb.name = "Phys_" + name
		pb.bone_name = name
		pb.mass = float(d[2])
		pb.friction = 0.9
		pb.bounce = 0.05
		pb.linear_damp = 0.40
		pb.angular_damp = 4.0
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		pb.collision_layer = 8
		pb.collision_mask = 1
		var form := CapsuleShape3D.new()
		form.radius = float(d[1]) * statur.x
		form.height = maxf(laenge, form.radius * 2.0 + 0.01)
		var cs := CollisionShape3D.new()
		cs.shape = form
		cs.position = Vector3(0, laenge * 0.5, 0)   # Knochen zeigen entlang +Y
		pb.add_child(cs)
		_sim.add_child(pb)
		pb.global_transform = sk.global_transform * sk.get_bone_global_pose(i)
		if eigner != null:
			pb.add_collision_exception_with(eigner)
		teile.append(pb)
		if name == "pelvis":
			_becken = pb
	for a in teile:
		for b in teile:
			if a != b:
				a.add_collision_exception_with(b)
	_sim.physical_bones_start_simulation()
	# Der Stoß unterhalb des Schwerpunkts dreht den Körper als Ganzes.
	# Gegeneinander verdrehte Gelenke würden am Boden neue Energie eintragen.
	var drall := impuls.cross(Vector3.UP).limit_length(10.0)*0.20
	var schwerpunkt := _becken.global_position if _becken != null else global_position
	for pb in teile:
		pb.linear_velocity = impuls + drall.cross(pb.global_position-schwerpunkt)
		pb.angular_velocity = drall
	if impuls.y > 1.0: _heben(teile, impuls.y)


## Der Wagen ist schneller als der Geworfene und schiebt nach. Die schräge Haube hebt ihn dabei an, die
## Kollisionsbox mit ihrer senkrechten Front würde ihn nur vor sich herdrücken. Solange der Kontakt
## dauert, behält der Körper deshalb den Steigflug, mit dem er abgeworfen wurde.
func _heben(teile: Array[PhysicalBone3D], steigen: float) -> void:
	var start := _sim
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in roundi(0.16 / dt):
		await get_tree().physics_frame
		if _sim == null or _sim != start or not is_inside_tree(): return
		steigen -= 9.8 * dt
		for pb in teile:
			if pb.linear_velocity.y < steigen: pb.linear_velocity.y = steigen


## Steht wieder auf: Physik aus, Animation an. Liefert die Weltlage des Beckens auf dem
## Boden (dort soll der Halter hin) oder NAN, wenn nichts lag.
func aufstehen() -> Vector3:
	if _sim == null:
		return Vector3(NAN, NAN, NAN)
	var ort := _becken.global_position if _becken != null else global_position
	_sim.physical_bones_stop_simulation()
	_sim.queue_free()
	_sim = null
	_becken = null
	spiele("Idle")
	return ort


# --- Rollstuhl -----------------------------------------------------------------
## Setzt die Figur in einen Rollstuhl (Tools/baue_rollstuhl.py): Sitzanimation, das Becken
## auf die Sitzflaeche. rolle(strecke) dreht die Raeder nach der gefahrenen Strecke.
const SITZHOEHE := 0.52
var _sitzreflex: Sitzreflex


## Die Sitzanimation führt Becken und Beine. Der Stoß bewegt nur die
## Wirbelsäule darüber. Die kurze Rücklage endet an der Rückenlehne.
class Sitzreflex extends SkeletonModifier3D:
	const GEWICHT := [0.20, 0.24, 0.24, 0.18, 0.14]
	var wirbel := PackedInt32Array()
	var achsen := Basis.IDENTITY
	var neigung := Vector3.ZERO
	var impuls := Vector3.ZERO
	var bewusstlos := false
	var zeit := 1.0

	func _process_modification_with_delta(delta: float) -> void:
		if zeit >= 0.55 and not bewusstlos and neigung == Vector3.ZERO:
			return
		# Bei einem langen Ladebild die erste Reaktion nicht überspringen.
		zeit += minf(delta, 0.08)
		var ziel := impuls * (1.0 - smoothstep(0.09, 0.48, zeit))
		if bewusstlos:
			ziel += Vector3(-0.49, 0.035, 0.08) * smoothstep(0.06, 0.45, zeit)
		neigung = neigung.lerp(ziel, 1.0 - exp(-22.0 * delta))
		if zeit >= 0.55 and not bewusstlos and neigung.length_squared() < 0.000001:
			neigung = Vector3.ZERO
			return
		var sk := get_skeleton()
		var drehung := achsen * neigung
		for i in wirbel.size():
			var k := wirbel[i]
			if k < 0:
				continue
			var pose := sk.get_bone_global_pose(k)
			pose.basis = Basis.from_euler(drehung * GEWICHT[i]) * pose.basis
			sk.set_bone_global_pose(k, pose)


func sitztreffer(richtung: Vector3, hart: bool, bewusstlos: bool) -> void:
	if _sitzreflex == null:
		return
	spiele("Sitzen")
	var lokal := global_basis.inverse() * richtung
	var kraft := 0.24 if hart else 0.16
	_sitzreflex.impuls = Vector3(minf(0.075, lokal.z * kraft), lokal.x * 0.06, -lokal.x * kraft)
	_sitzreflex.zeit = 0.0
	_sitzreflex.bewusstlos = bewusstlos


func setze_in_rollstuhl() -> void:
	if _rollstuhl != null or _rollstuhl_laden() == null:
		return
	_rollstuhl = _rollstuhl_szene.instantiate()
	# Modell vorn +Y in Blender = -Z in Godot, wie die Figur.
	add_child(_rollstuhl)
	for n in ["Rad_L", "Rad_R", "Rolle_L", "Rolle_R"]:
		var r := _rollstuhl.find_child(n, true, false) as Node3D
		if r != null:
			_raeder.append(r)
	if _anim != null:
		# Schon das erste Bild vollständig sitzend, ohne Blende aus dem Stand.
		_aktuell = "Sitzen"
		_anim.play(CLIPS.Sitzen, 0.0)
		_anim.mixer_applied.connect(_sitz_ausrichten)
		_anim.advance(0.0)
		if _sitzskelett == null:
			_sitz_ausrichten()
		if _sitzskelett != null:
			_sitzreflex = Sitzreflex.new()
			_sitzreflex.achsen = (_sitzskelett.global_basis.inverse() * global_basis).orthonormalized()
			for knochen in ["spine_01", "spine_02", "spine_03", "neck_01", "head"]:
				_sitzreflex.wirbel.append(_sitzskelett.find_bone(knochen))
			_sitzskelett.add_child(_sitzreflex)
			# Die Gesichtszüge folgen der bereits korrigierten Kopfhaltung.
			if haltung != null and haltung.get_parent() == _sitzskelett:
				_sitzskelett.move_child(_sitzreflex, haltung.get_index())


var _bank_basis := Vector3.ZERO
var _auf_bank := false
var _sitzskelett: Skeleton3D
var _sitzbecken := -1


func kann_bank_nutzen() -> bool:
	return echt and _rollstuhl == null and _anim != null and _anim.has_animation("Sitting_Idle")


func bankhaltung(sitzen: bool, spricht := false, seit := 2.0) -> void:
	if not sitzen:
		if _auf_bank:
			_innen.position = _bank_basis
			_auf_bank = false
		return
	if not _auf_bank:
		_bank_basis = _innen.position
		_auf_bank = true
	if seit < 1.29:
		spiele("Sitting_Enter")
		_sitz_ausrichten(0.468, smoothstep(0.67, 1.26, seit))
	else:
		spiele("Sitzen_Reden" if spricht else "Sitzen")
		_sitz_ausrichten(0.468)

func _sitz_ausrichten(sitzhoehe := SITZHOEHE, gewicht := 1.0) -> void:
	if _sitzskelett == null:
		for k in _innen.find_children("*", "Skeleton3D", true, false):
			_sitzskelett = k
		if _sitzskelett != null:
			_sitzbecken = _sitzskelett.find_bone("pelvis")
	if _sitzbecken < 0:
		return
	var becken := _sitzskelett.to_global(_sitzskelett.get_bone_global_pose(_sitzbecken).origin)
	var ziel := global_transform * Vector3(0, sitzhoehe + 0.08, 0.02)
	_innen.global_position += (ziel - becken) * gewicht


func rolle(strecke: float) -> void:
	for r in _raeder:
		var halbmesser := 0.3 if String(r.name).begins_with("Rad") else 0.075
		r.rotate_object_local(Vector3.RIGHT, strecke / halbmesser)


# --- Mimik ---------------------------------------------------------------------------
## Gesichtsformen aus Tools/baue_menschen.py (Morph-Targets "Mimik_*" auf Koerper, Brauen,
## Wimpern): Blinzeln von selbst, Gefuehle weich ueberblendet, beim Sprechen Silben.
const MIMIK_FORMEN := ["Blinzeln", "MundAuf", "Laecheln", "Lachen", "Angst", "Wut", "Traurig",
		"Staunen", "LippenO", "LippenE", "LippenM"]
const MIMIK_NAH := 30.0          ## weiter weg sieht niemand ein Gesicht: dann nicht rechnen
## Bei kleinen Passanten genügt ein gröberer Takt für die Skelettpose.
## Bewegung, Wegfindung und Kontakt mit dem Spieler laufen weiterhin in der Physik.
var strassenanimation := false
var _posenrest := 0.0
var _posentakt := false
var _mimik: Array = []           ## [MeshInstance3D, {Form: Index}]
var _gefuehl_ziel := {}
var _gefuehl_jetzt := {}
var _blinzel_uhr := 2.0
var _lidrand := 0.0
var _blinzel := 0.0
var _sprechen_bis := 0.0
var _silbe_uhr := 0.0
var _mund_ziel := {}
var _mund_jetzt := {}
var _augen_zu := false


func _mimik_einrichten() -> void:
	# Anpassungen von Susn und den Kindern sind erst nach der Wahl vollständig.
	if _spielerprofil in [0,1,2,3] and _spielergesicht==null and not is_queued_for_deletion():
		var skelette := _innen.find_children("*","Skeleton3D",true,false)
		if not skelette.is_empty():
			var sk := skelette[0] as Skeleton3D
			if sk.find_bone("head")>=0:
				_spielergesicht = Strassenhaltung.new()
				_spielergesicht.spielergesicht(sk,_spielerprofil,mensch_name)
	_mimik.clear()
	for mi: MeshInstance3D in _innen.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var d := {}
		for f: String in MIMIK_FORMEN:
			var i: int = mi.find_blend_shape_by_name("Mimik_" + f)
			if i >= 0:
				d[f] = i
		if not d.is_empty():
			_mimik.append([mi, d])
	_blinzel_uhr = randf_range(0.5, 4.0)


## Für die Prüfung aller vier Profile, auch im pausierten Auswahlfenster.
func spielergesicht_bereit() -> bool:
	if _spielergesicht==null or _spielergesicht.active or haltung!=null: return false
	var augen := _spielergesicht.augen
	if augen==null: return false
	var linse := augen.get_active_material(0) as ShaderMaterial
	if linse==null or linse.shader!=preload("res://shader/strassenaugen.gdshader"): return false
	if linse.get_shader_parameter("atlas")==null: return false
	var haare := false
	var haut := false
	for teil in _spielergesicht.kopfteile:
		var stoff := teil.get_active_material(0) as ShaderMaterial
		if stoff==null or stoff.get_shader_parameter("atlas")==null: return false
		if stoff.shader==preload("res://shader/strassenhaar.gdshader"): haare = true
		if stoff.shader==preload("res://shader/strassenhaut.gdshader"): haut = true
	return haare and (haut or _spielerprofil==0) and not _mimik.is_empty()


## Gefuehl: "Angst", "Wut", "Traurig", "Staunen", "Laecheln", "Lachen" oder "" (neutral).
func setze_gefuehl(name: String, staerke := 1.0) -> void:
	_gefuehl_ziel.clear()
	if name != "":
		_gefuehl_ziel[name] = staerke


## Spricht dauer Sekunden: der Mund bewegt sich in Silben.
func spreche(dauer: float) -> void:
	_sprechen_bis = maxf(_sprechen_bis, Time.get_ticks_msec() / 1000.0 + dauer)


func augen_zu(zu: bool) -> void:
	_augen_zu = zu


func _process(delta: float) -> void:
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var distanz := kam.global_position.distance_squared_to(global_position)
	# Hinter der Kamera benoetigen auch nahe Passanten keine Gesichts- und
	# Fusskorrektur. Im Randbereich den ganzen Koerper im Bild behalten.
	var ausser_sicht := false
	# Auch entfernte Zugfahrgäste und Helfer haben vollständige Skelette.
	# Nur außerhalb des Kamerabilds zusammenfassen. Kein Taktwechsel für
	# den Spieler, einmalige Aktionen oder bewegte Werkzeuge in der Nähe.
	var fern := echt and _spielerprofil<0 and _griff==null and distanz>80.0**2 \
		and _aktuell in ["Idle","Idle_Neutral","Walk","Sitzen","Sitzen_Reden","Reden"]
	if (strassenanimation or fern) and distanz > 2.5**2:
		var mitte := global_position + Vector3.UP
		if not kam.is_position_in_frustum(mitte):
			var sicher := mitte - kam.global_basis.z * 2.1
			ausser_sicht = not kam.is_position_in_frustum(sicher)
	if _anim != null and (strassenanimation or ausser_sicht or _posentakt):
		var takt := 0.0
		if strassenanimation:
			takt = 1.0/15.0 if distanz > 42.0**2 else (1.0/24.0 if distanz > 18.0**2 else 0.0)
		if ausser_sicht:
			takt = .35 if fern else .18
		if takt > 0.0:
			_posentakt = true
			if _anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
				_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			_posenrest += delta
			if _posenrest >= takt:
				_anim.advance(_posenrest)
				_posenrest = 0.0
		elif _posentakt:
			_posentakt = false
			_anim.advance(_posenrest)
			_posenrest = 0.0
			_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var nah := not ausser_sicht and distanz <= MIMIK_NAH*MIMIK_NAH
	var jetzt := Time.get_ticks_msec() / 1000.0
	if haltung!=null:
		haltung.nah = nah
		haltung.boden = _rollstuhl==null and _aktuell in ["Walk","Walk_Formal","Idle","Reden","Wave","Run"]
		var aktiv := not ausser_sicht and (nah or haltung.boden) and not liegt() and not _augen_zu and _aktuell not in ["Death","HitRecieve"]
		haltung.kopfdetails(aktiv and distanz<12.0**2)
		if aktiv!=haltung.active: haltung.active = aktiv
		if haltung.active and nah:
			haltung.aktualisiere(delta,jetzt,self,_aktuell,jetzt<_sprechen_bis)
	if not nah or _mimik.is_empty():
		return
	# Blinzeln: alle 2 bis 6 Sekunden, ein Lidschlag dauert gut eine Zehntelsekunde.
	_blinzel_uhr -= delta
	if _blinzel_uhr <= 0.0:
		_blinzel_uhr = randf_range(2.0, 6.0)
		_blinzel = 0.175
	_blinzel = maxf(0.0, _blinzel - delta)
	# Das Lid schließt zügig und öffnet sich etwas langsamer.
	var lid := smoothstep(0.0,0.099,_blinzel)*(1.0-smoothstep(0.114,0.175,_blinzel))
	if _augen_zu: lid = 1.0
	var kopfdetails := haltung if haltung!=null else _spielergesicht
	if kopfdetails!=null and kopfdetails.augen!=null:
		var rand := smoothstep(0.72,1.0,lid)
		if rand!=_lidrand:
			_lidrand=rand
			kopfdetails.augen.set_instance_shader_parameter("lidrand",rand)
	# Sprechen: je Silbe eine Mundstellung, weich verbunden.
	if jetzt < _sprechen_bis:
		_silbe_uhr -= delta
		if _silbe_uhr <= 0.0:
			_silbe_uhr = randf_range(0.08, 0.17)
			_mund_ziel.clear()
			match randi() % 5:
				0, 1:
					_mund_ziel["MundAuf"] = randf_range(0.25, 0.7)
				2:
					_mund_ziel["LippenO"] = randf_range(0.5, 1.0)
				3:
					_mund_ziel["LippenE"] = randf_range(0.5, 1.0)
				4:
					_mund_ziel["LippenM"] = randf_range(0.6, 1.0)
	else:
		_mund_ziel.clear()
	var k := minf(1.0, delta * 18.0)
	for f in ["MundAuf", "LippenO", "LippenE", "LippenM"]:
		_mund_jetzt[f] = lerpf(_mund_jetzt.get(f, 0.0), _mund_ziel.get(f, 0.0), k)
	var g := minf(1.0, delta * 4.0)
	for f in ["Laecheln", "Lachen", "Angst", "Wut", "Traurig", "Staunen"]:
		var ziel: float = _gefuehl_ziel.get(f,0.0)
		if haltung!=null and not _augen_zu:
			if f=="Laecheln":
				if _gefuehl_ziel.is_empty():
					ziel = haltung.grundlaecheln
				else:
					ziel *= haltung.betonung
			elif f=="Lachen" and _gefuehl_ziel.has("Laecheln") and jetzt<_sprechen_bis:
				ziel = 0.31*maxf(0.0,sin(jetzt*3.7+haltung.phase))**4
			elif f=="Staunen" and is_instance_valid(haltung.partner) and jetzt>=_sprechen_bis:
				ziel = maxf(ziel,0.24*maxf(0.0,sin(jetzt*2.1+haltung.phase))**5)
		_gefuehl_jetzt[f] = lerpf(_gefuehl_jetzt.get(f, 0.0),ziel,g)
	for paar: Array in _mimik:
		var mi: MeshInstance3D = paar[0]
		var d: Dictionary = paar[1]
		for f: String in d:
			var w := 0.0
			if f == "Blinzeln":
				w = lid
			elif _mund_jetzt.has(f):
				w = _mund_jetzt[f]
			else:
				w = _gefuehl_jetzt.get(f, 0.0)
			# Unveränderte Gesichtsformen benötigen keinen neuen Auftrag zum
			# Verformen des gesamten Kopfnetzes.
			if absf(mi.get_blend_shape_value(d[f]) - w) > 0.0001:
				mi.set_blend_shape_value(d[f], w)
