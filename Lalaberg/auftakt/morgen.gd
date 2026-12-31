extends Node3D

# Der Eingang der 102, die Straße und der Bus liegen im selben Weltkoordinatensystem.
const Kurs := preload("res://linie/kurs.gd")
const Haus := preload("res://linie/kosthaus.gd")
const Freifahrt := preload("res://linie/freifahrt.gd")
const STADT := preload("res://linie/stadt.gd")
const LAND := preload("res://linie/land.gd")
const Begegnung := preload("res://linie/begegnung.gd")
const Alltag := preload("res://linie/alltag.gd")
const Berufsverkehr := preload("res://linie/berufsverkehr.gd")
var alltag:Alltag
var tageslicht:=preload("res://linie/tageslicht.gd").new()
var autos:Berufsverkehr
var leerprobe:=false
var linie: Kurs
var haus: Haus
var frei: Freifahrt
var verkehr: Begegnung
var winkel := 0.0
var tritt := 0.0
var von_innen := false
var laufstart := Vector3.ZERO
const Tiere := preload("res://auftakt/tiere.gd")
const Kueche := preload("res://auftakt/kueche.gd")
const Requisiten := preload("res://auftakt/requisiten.gd")
const Stiege := preload("res://auftakt/stiege.gd")
const Haltestelle := preload("res://auftakt/haltestelle.gd")
const Anzeige := preload("res://auftakt/anzeige.gd")
const NAMEN := ["Tobi","Basti","Bini","Susn"]
const START := [Vector3(-1.88,0,1.42),Vector3(-2.87,0,-0.83),Vector3(0.52,0,-1.4),Vector3(2.62,0,0.17)]
const PIA := Vector3(-3.55,0,0.32)
const ZENTA := Vector3(-0.34,0,-0.87)
const LIFT := Vector3(3.21,0,-2.36)
const TREPPE := Vector3(4.47,0,0.68)
const AUSGANG := Vector3(-4.52,0,0.77)
const BUSTUER := Vector3(-2.4,0,-12.05)
const TISCH := Vector3(0.52,0,0.57)
const BUCH := Vector3(-0.27,0,0.42)
const SITZ := Vector3(1.61,0,0.10)

enum { EG, GANG, OG, BUS }
enum S { BOGEN, STIFT, PFANNE, AUF, WARTEN, AB, WIDERSPRUCH, SCHLUESSEL, WAHL, TRAGEN, TEILEN, FAHRT, HEIMKEHR, ENDE, TOR, RUECKWEG, VERPASST }
var phase := S.BOGEN
var aktiv := 0
var uhr := 732.0
var geld := 38
var weg := ""
var stock := 0.0
var zeit := 0.0
var automatisch := false
var buch := false
var neustart := false
var gespeichert := false
var bereit := false
var redezeit := 0.0
var stimme := ""
var satz := ""
var hinweis := false
var konto := "user://besenrein_102.json"
var figuren: Array[Node3D]=[]
var raeume: Array[int]=[EG,EG,EG,EG]
var strecke: Array[float]=[0.0,0.0,0.0,0.0]
var tempo := Vector2.ZERO
var umgebungen: Array[Node3D]=[]
var kuechen: Array[Node3D]=[]
var unten: Requisiten
var oben: Requisiten
var gang: Stiege
var aussen: Haltestelle
var hud: Anzeige
var kamera: Camera3D
var schnitt := true
var oda: Node3D
var pia: Node3D
var zenta: Node3D
var schritte := 0.0
var effekte := {}
var schatten: Array[MeshInstance3D]=[]
var speicheruhr := 0.0
var _aktion := false
var _auto := false
var _wechsel := -1

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var stadtprobe: bool="--stadtprobe" in args and "--testkonto" in args and "--kein-mausfang" in args
	var tagprobe: bool="--tagprobe" in args and "--testkonto" in args and "--kein-mausfang" in args
	leerprobe=stadtprobe and "--leer" in args
	if "--werkring" in args or "--fahrprobe" in args or ("--fpsmessung" in args and not stadtprobe):
		get_tree().change_scene_to_file.call_deferred("res://werkring.tscn")
		return
	unten=Requisiten.new()
	oben=Requisiten.new()
	gang=Stiege.new()
	aussen=Haltestelle.new()
	hud=Anzeige.new()
	kamera=Camera3D.new()
	if "--testkonto" in args:
		konto="user://besenrein_102_test.json"
		if "--morgenprobe" in args: konto="user://besenrein_102_probe.json"
		if stadtprobe: konto="user://besenrein_freifahrt_probe.json"
		if tagprobe: konto="user://besenrein_tag_probe.json"
	_inputmap()
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	_licht()
	add_child(kamera)
	kamera.current=true
	kamera.fov=39
	kamera.near=0.07
	for i in 4:
		var raum:=Node3D.new()
		add_child(raum)
		umgebungen.append(raum)
		if i==EG or i==OG:
			var k:=Kueche.new()
			raum.add_child(k)
			k.baue(i==OG)
			kuechen.append(k)
			var r = unten if i==EG else oben
			raum.add_child(r)
			r.baue(i==OG)
		elif i==GANG:
			raum.add_child(gang)
			gang.errichte()
		else:
			raum.add_child(aussen)
			aussen.baue()
			var stadt:=STADT.new()
			raum.add_child(stadt)
			stadt.baue()
			var land:=LAND.new()
			raum.add_child(land)
			land.baue()
			haus=Haus.new()
			raum.add_child(haus)
			haus.baue()
			linie=Kurs.new()
			raum.add_child(linie)
			linie.baue(aussen)
			frei=Freifahrt.new()
			raum.add_child(frei)
			frei.baue()
			frei.wagen.collision_mask|=2
			alltag=Alltag.new()
			raum.add_child(alltag)
			autos=Berufsverkehr.new()
			raum.add_child(autos)
			if not leerprobe:
				alltag.aufbauen()
				autos.aufbauen()
				autos.radwege=alltag
			verkehr=Begegnung.new()
			raum.add_child(verkehr)
			verkehr.baue(linie)
	umgebungen[EG].transform=Haus.KUECHE
	for i in 4:
		var tier:=_figur(self,NAMEN[i],START[i],0.0)
		figuren.append(tier)
		schatten.append(_schatten(tier))
	pia=_figur(umgebungen[EG],"Pia",PIA,0.52)
	_schatten(pia)
	oda=_figur(umgebungen[EG],"Oda",Vector3(-3.46,0,1.41),0.94)
	_schatten(oda)
	zenta=_figur(umgebungen[OG],"Zenta",ZENTA,0.05)
	var ebene:=CanvasLayer.new()
	add_child(ebene)
	ebene.add_child(hud)
	hud.welt=self
	_klangvorrat()
	if not "--morgenprobe" in args and not stadtprobe and not tagprobe: laden()
	_bild()
	_kamera(0)
	bereit=true
	if phase==S.BOGEN:
		sagen("Zenta","Tobi. Du hast die Pfanne zu heiß.",6.0)
	if tagprobe:
		var tag=load("res://pruefung/tag.gd").new()
		add_child(tag)
		tag.start.call_deferred(self)
	elif stadtprobe:
		var fahrt=load("res://pruefung/freifahrt.gd").new()
		add_child(fahrt)
		fahrt.start.call_deferred(self)
	elif "--morgenprobe" in args and "--testkonto" in args:
		var pruefung=load("res://pruefung/morgen.gd").new()
		add_child(pruefung)
		pruefung.start.call_deferred(self)

func _figur(parent: Node3D,wer: String,p: Vector3,winkel: float) -> Node3D:
	var figur:=Tiere.new()
	parent.add_child(figur)
	figur.name=wer
	figur.baue(wer)
	figur.position=p
	figur.rotation.y=winkel
	return figur

func _schatten(f: Node3D) -> MeshInstance3D:
	var s:=MeshInstance3D.new()
	var kreis:=PlaneMesh.new()
	kreis.size=Vector2(1.34,0.97)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://auftakt/schatten.gdshader")
	kreis.material=mat
	s.mesh=kreis
	s.position.y=0.009
	s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(s)
	return s

func _licht() -> void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var himmel:=ShaderMaterial.new()
	himmel.shader=preload("res://ort/wolken.gdshader")
	env.sky.sky_material=himmel
	env.fog_light_color=Color("dfded4")
	env.fog_density=0.0025
	env.fog_sky_affect=0.07
	env.background_color=Color("243338")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ffefdd")
	env.ambient_light_energy=0.30
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=0.76
	var weltlicht:=WorldEnvironment.new()
	weltlicht.name="WorldEnvironment"
	weltlicht.environment=env
	add_child(weltlicht)
	var licht:=DirectionalLight3D.new()
	licht.name="Morgensonne"
	licht.light_color=Color("ffe1b9")
	licht.light_energy=0.39
	licht.shadow_enabled=true
	licht.directional_shadow_max_distance=34.0
	licht.directional_shadow_fade_start=0.74
	licht.rotation_degrees=Vector3(-43,-32,0)
	add_child(licht)
	var reflex:=DirectionalLight3D.new()
	reflex.rotation_degrees=Vector3(-27,134,0)
	reflex.light_color=Color("c4dfff")
	reflex.light_energy=0.17
	add_child(reflex)
	tageslicht.einrichten(env,licht,reflex)

func _inputmap() -> void:
	var tasten:={"li":[KEY_A,KEY_LEFT],"re":[KEY_D,KEY_RIGHT],"vor":[KEY_W,KEY_UP],"zur":[KEY_S,KEY_DOWN],
		"tun":[KEY_E,KEY_SPACE],"hoch":[KEY_E,KEY_SPACE],"runter":[KEY_E,KEY_SPACE]}
	for ak in tasten:
		var aktion: String="haus_"+ak
		if InputMap.has_action(aktion): continue
		InputMap.add_action(aktion,0.22)
		for code in tasten[ak]:
			var taste:=InputEventKey.new()
			taste.physical_keycode=code
			InputMap.action_add_event(aktion,taste)
		if ak in ["li","re","vor","zur","hoch","runter"]:
			var achse:=InputEventJoypadMotion.new()
			if ak=="hoch": achse.axis=JOY_AXIS_TRIGGER_RIGHT
			elif ak=="runter": achse.axis=JOY_AXIS_TRIGGER_LEFT
			else: achse.axis=JOY_AXIS_LEFT_X if ak in ["li","re"] else JOY_AXIS_LEFT_Y
			achse.axis_value=-1 if ak in ["li","vor"] else 1
			InputMap.action_add_event(aktion,achse)
		else:
			var knopf:=InputEventJoypadButton.new()
			knopf.button_index=JOY_BUTTON_A
			InputMap.action_add_event(aktion,knopf)

func _unhandled_input(e: InputEvent) -> void:
	if not bereit: return
	if e is InputEventJoypadMotion and absf(e.axis_value)>0.3: hud.pad=true
	if not e.is_pressed() or e.is_echo(): return
	var k: int=-1
	var j: int=-1
	if e is InputEventKey:
		k=e.keycode if e.keycode!=0 else e.physical_keycode
		hud.pad=false
	elif e is InputEventJoypadButton:
		j=e.button_index
		hud.pad=true
	else: return
	if neustart:
		if k==KEY_ENTER or j==JOY_BUTTON_A: neu()
		elif k in [KEY_ESCAPE,KEY_N] or j in [JOY_BUTTON_B,JOY_BUTTON_START]: neustart=false
		return
	if k==KEY_N or j==JOY_BUTTON_START:
		buch=false
		neustart=true
		return
	if k in [KEY_B,KEY_ESCAPE] or j==JOY_BUTTON_Y or (buch and j==JOY_BUTTON_B):
		buch=not buch
		if buch: speichern()
		return
	if buch or tritt>0: return
	if freie_stadt() and (k==KEY_H or j==JOY_BUTTON_DPAD_LEFT):
		hud.nachbarn=not hud.nachbarn
		return
	if frei.aktiv:
		if k==KEY_E or j==JOY_BUTTON_A: _aktion=true
		return
	if phase==S.FAHRT and (k==KEY_V or j==JOY_BUTTON_DPAD_UP):
		linie.sicht=(linie.sicht+1)%4
		schnitt=true
	if k>=KEY_1 and k<=KEY_4: _wechsel=k-KEY_1
	if k==KEY_TAB or j==JOY_BUTTON_RIGHT_SHOULDER: _wechsel=(aktiv+1)%4
	if j==JOY_BUTTON_LEFT_SHOULDER: _wechsel=(aktiv+3)%4
	if k in [KEY_E,KEY_SPACE] or j==JOY_BUTTON_A: _aktion=true
	if k==KEY_F or j==JOY_BUTTON_X: _auto=true

func _klangvorrat() -> void:
	# Kurze synthetische Alltagsgeräusche ohne externe Tondateien.
	var rng:=RandomNumberGenerator.new()
	rng.seed=102
	for art in ["klopf","papier","klick","motor","schritt"]:
		var laenge:float={"klopf":0.14,"papier":0.27,"klick":0.08,"motor":2.4,"schritt":0.1}[art]
		var daten:=PackedByteArray()
		var anzahl:=int(22050*laenge)
		daten.resize(2*anzahl)
		var rauschen:=0.0
		for i in anzahl:
			var t:=float(i)/22050.0
			rauschen=lerpf(rauschen,rng.randf_range(-1,1),0.48)
			var v:=0.0
			match art:
				"klopf": v=(sin(TAU*490*t)+0.4*sin(TAU*1241*t)+rauschen*0.8)*exp(-t*36)
				"papier": v=rauschen*sin(t*49)*sin(PI*t/laenge)
				"klick": v=(sin(TAU*1297*t)+2*rauschen)*exp(-t*70)
				"motor": v=(0.45*sin(TAU*t*(61.0+10.0*t))+0.27*sin(TAU*t*(122+20*t))+rauschen*0.26)*sin(PI*t/laenge)
				"schritt": v=(rauschen+0.38*sin(TAU*89*t))*exp(-t*46)
			daten.encode_s16(i*2,clampi(int(v*9900),-32000,32000))
		var ton:=AudioStreamWAV.new()
		ton.mix_rate=22050
		ton.format=AudioStreamWAV.FORMAT_16_BITS
		ton.data=daten
		var spieler:=AudioStreamPlayer.new()
		spieler.stream=ton
		spieler.volume_db=-13.0 if art=="schritt" else -7.0
		add_child(spieler)
		effekte[art]=spieler

func _ton(art: String) -> void:
	effekte[art].play()

func sagen(wer: String,text: String,dauer:=4.6) -> void:
	stimme=wer
	satz=text
	redezeit=dauer

func _raum() -> int:
	return raeume[aktiv]

func freie_stadt() -> bool:
	return _raum()==BUS and phase in [S.BOGEN,S.ENDE] and tritt<=0

func raumname() -> String:
	if _raum()==BUS:
		var p:=frei.wagen.global_position if frei.aktiv else (linie.position_bus() if phase==S.FAHRT else figuren[aktiv].position)
		if p.z< -4380: return "Eisenried"
		if p.z< -406: return "Auen · Landstraße"
		if p.x< -1500: return "Torberg"
		if p.x< -700: return "Westwerk"
		return "Moosrain · 102"
	return ["Gemeinschaftsküche","Treppe · %d. Lauf" % mini(3,1+int(strecke[aktiv]/6.0)),"Bei Zenta · 3. links","Werkbus · Eisenried"][_raum()]

func _figur_nr() -> int:
	match phase:
		S.STIFT: return 2
		S.PFANNE: return 3
		S.SCHLUESSEL: return 1
		S.ENDE: return aktiv
		S.BOGEN: return aktiv if _raum()==BUS else 0
	return 0

func aktiv_passt() -> bool:
	return aktiv==_figur_nr()

func _nah(p: Vector3,d:=1.52) -> bool:
	var a:=figuren[aktiv].position
	if (p==TISCH or p==BUCH) and _raum() in [EG,OG]:
		return absf(a.x)<2.06 and absf(a.z-0.1)<1.9
	return Vector2(a.x,a.z).distance_to(Vector2(p.x,p.z))<=d

func _tipport() -> Vector3:
	if _raum()==BUS:
		if phase==S.TOR: return Kurs.TOR
		if phase==S.RUECKWEG: return linie.tuer()
		if phase==S.WAHL: return BUSTUER
		return Haus.SCHWELLE
	match phase:
		S.VERPASST: return TISCH
		S.BOGEN,S.WIDERSPRUCH: return PIA
		S.STIFT,S.HEIMKEHR: return BUCH
		S.PFANNE: return Vector3(-2.7,0,-2.61)
		S.AUF,S.AB,S.WARTEN: return LIFT
		S.SCHLUESSEL,S.TRAGEN: return TREPPE if _raum()==EG else TISCH
		S.TEILEN: return Vector3(1.57,0,0.12)
		S.WAHL:
			if _raum()==BUS: return BUSTUER
			if _nah(TISCH): return TISCH
			if figuren[aktiv].position.x< -1.65: return AUSGANG
			return TISCH
		S.ENDE:
			if _raum()==OG: return TREPPE
			elif _raum()==BUS: return Vector3(4,0,0.76)
			return BUCH
	return Vector3.INF

func ziel() -> Vector3:
	if _raum()==GANG or phase==S.FAHRT or frei.aktiv or tritt>0: return Vector3.INF
	if not aktiv_passt():
		var nr:=_figur_nr()
		return figuren[nr].global_position+Vector3.UP*2.03 if raeume[nr]==_raum() else Vector3.INF
	var p:=_tipport()
	return umgebungen[_raum()].to_global(p)+Vector3.UP*(2.15 if p in [PIA,LIFT,AUSGANG,TREPPE,BUSTUER] else 1.26)

func aktion() -> String:
	if tritt>0: return "Aus der 102 ins Freie" if von_innen else "Zurück in die Küche"
	if frei.aktiv: return "Riedl 26    ·    %d km/h    ·    %s" % [frei.kmh(),raumname()]
	if phase==S.FAHRT:
		return "Linie 26   ·   "+Kurs.HALTE[linie.teil]+"   ·   %d km/h" % roundi(linie.tempo*3.6)
	if _raum()==BUS:
		match phase:
			S.VERPASST: return "Der Werkbus ist weg. Geh zur 102 zurück."
			S.WAHL: return "Geh über die Straße zur vorderen Bustür oder zurück zur 102."
			S.TOR: return "Am Schichttor rechts zur Zeituhr  ·  %d m" % roundi(figuren[aktiv].position.distance_to(Kurs.TOR))
			S.RUECKWEG: return "Wieder einsteigen  ·  Rückfahrt zur 102"
			S.HEIMKEHR: return "Trag die 12 € in die Küche der 102."
		return "Freie Fahrt   ·   %d m zum Riedl   ·   %d m zur 102" % [roundi(figuren[aktiv].position.distance_to(frei.wagen.position)),roundi(figuren[aktiv].position.distance_to(Haus.SCHWELLE))]
	if not aktiv_passt():
		return "Wechsle zu "+NAMEN[_figur_nr()]+"  ·  "+["Frühdienst","Hofschlüssel","Widerspruch","Am Herd"][_figur_nr()]
	if _raum()==GANG:
		return "Das Tablett zu Zenta bringen" if phase==S.TRAGEN else ("Zum Erdgeschoss" if phase==S.ENDE else "Den Hofschlüssel in den dritten Stock bringen")
	match phase:
		S.VERPASST: return "Die Vertretung fährt. Nimm das Tablett für Zenta."
		S.BOGEN: return "Geh zu Pia für die Geschichte oder links zur freien Fahrt."
		S.STIFT: return "Bini  ·  Notiere die Nummer des Bogens am Tisch."
		S.PFANNE: return "Susn  ·  Nimm die Pfanne vom heißen Herd."
		S.AUF: return "Schick Blatt und Stift hoch.   EG → 3   ·   %.1f" % stock
		S.WARTEN: return "Zenta unterschreibt  ·  Warte auf drei Klopfzeichen."
		S.AB: return "Hol den Widerspruch herunter.   3 → EG   ·   %.1f" % stock
		S.WIDERSPRUCH: return "Gib Pia den Widerspruch und hol den neuen Schlüssel."
		S.SCHLUESSEL:
			return "Basti  ·  Rechts ins Treppenhaus zu Zenta." if _raum()==EG else "Gib Zenta am Tisch den Hofschlüssel."
		S.WAHL: return "Steig vorn ein oder geh rechts zurück zum Haus." if _raum()==BUS else "Frühstück zu Zenta   ·   links zum Werkbus (+12 €)"
		S.TRAGEN: return "Bring Zenta das Tablett an den Tisch." if _raum()==OG else "Mit dem Frühstück rechts ins Treppenhaus."
		S.TEILEN: return "Zieh den zweiten Stuhl an den Tisch."
		S.HEIMKEHR: return "Dienstschluss  ·  Leg die 12 € in die Hauskasse."
		S.ENDE:
			if _raum()==OG: return "Bei Zenta  ·  Rechts zurück zur Küche."
			if _raum()==BUS: return "Rechts geht’s zurück zur 102."
			return "Der erste Morgen  ·  Lies Zentas Zettel am Tisch."
	return ""

func hilfe(pad: bool) -> String:
	var e:="A" if pad else "E"
	var bewege:="Linker Stick" if pad else "WASD / Pfeile"
	if tritt>0: return "Kosthaus  ·  Bürgermeister-Dr.-Hartmann-Straße"
	if frei.aktiv:
		return "RT / LT  Gas und Bremse    X  Handbremse    A  Aussteigen" if pad else "WASD   Leertaste  Handbremse   V  Blick   R  Zurücksetzen   E  Aussteigen"
	if phase==S.FAHRT:
		match linie.modus:
			Kurs.EINSTIEG: return "Einsteigen bei Fritzi"
			Kurs.BEREIT:
				if uhr<1080:
					var zeichen: String="Abfahrt bestätigt" if linie.vorgemerkt else e+"  Abfahrt vormerken"
					return "Noch %d s bis 06:18    ·    " % ceili(1080-uhr)+zeichen+("    ·    ↑  Blick" if pad else "    ·    V  Perspektive")
				return e+"   Abfahrt freigeben"
			Kurs.HALT: return e+("   Tür öffnen und aussteigen" if linie.teil in [5,10] else "   Tür öffnen und Fahrgäste zusteigen lassen")
			Kurs.EINLASS: return "Einstieg  ·  Warte, bis die Tür frei ist."
			Kurs.ZU: return "Tür schließt  ·  Fritzi fährt gleich los."
			Kurs.AUSSTIEG: return "Ausstieg  ·  "+Kurs.HALTE[linie.teil]
		var steuerung:="Stick vor/zurück" if pad else "W / S  Gas und Bremse"
		return (steuerung if linie.selbst else "Fritzi fährt  ·  "+("Stick zurück" if pad else "S")+" bremst")+("     X  Tempo    ↑  Blick" if pad else "     F  Tempowahl    V  Perspektive")
	if _raum()==BUS:
		if _nah(Haus.SCHWELLE): return e+"   In die Küche gehen"
		if phase==S.TOR and _nah(Kurs.TOR,2.1): return e+"   Schicht quittieren   ·   12 €"
		if phase in [S.RUECKWEG,S.WAHL] and _nah(_tipport(),2.0): return e+"   Bei Fritzi einsteigen"
		if phase in [S.BOGEN,S.ENDE] and frei.nah(figuren[aktiv].position): return e+"   Riedl 26 fahren"
		return bewege+"   Gehen    ·    "+("Rechter Stick" if pad else "J / L")+"   Umsehen"
	if _raum()==EG and phase in [S.BOGEN,S.ENDE] and _nah(AUSGANG,0.84):
		return e+"   Zur Straße und zum Riedl"

	if not aktiv_passt(): return ("LB / RB" if pad else "Taste "+str(_figur_nr()+1))+"   ·   "+NAMEN[_figur_nr()]+" übernehmen"
	if _raum()==GANG: return "↑  Hinauf    ↓  Hinunter    ·    Oben und unten gehst du direkt in die Küche."
	if phase==S.WARTEN: return "Die Uhr läuft erst bei der Entscheidung."
	var p:=_tipport()
	if phase in [S.AUF,S.AB] and _nah(LIFT):
		return ("RT" if phase==S.AUF else "LT")+" halten   ·   X  Einrasten" if pad else "E halten   ·   loslassen zum Bremsen   ·   F  Einrasten"
	if phase==S.WAHL:
		if _raum()==EG and _nah(AUSGANG): return e+"   Vor die Haustür   ·   Abfahrt 06:18 Uhr"
		if _raum()==EG and _nah(TISCH): return e+"   Tablett nehmen   ·   Fritzi fährt mit der Vertretung"
	if phase==S.ENDE:
		if _sitzt(): return bewege+"   Aufstehen      ·      "+("Y" if pad else "B")+"   Zentas Zettel lesen"
		if _raum()==EG and _nah(AUSGANG): return e+"   Vor das Haus gehen"
		if _raum()==EG and _nah(TREPPE): return e+"   Zu Zenta gehen"
	if _nah(p): return e+"   "+("Durch die Tür gehen" if p==TREPPE or _raum()==BUS else "Interagieren")
	return bewege+"   Gehen      ·      "+e+"   Am Ziel interagieren"

func rueckseite() -> Array:
	if phase in [S.STIFT,S.PFANNE,S.AUF,S.WARTEN]:
		return ["Übergabe  ·  Nr. 102","Haus seit Montag unbewohnt.","Kantinenwohnung","Endreinigung (4 Personen)","","Widerspruch fehlt."]
	if phase in [S.AB,S.WIDERSPRUCH]:
		return ["Hier wohne ich noch.","Mittwoch, Nr. 102","Zenta Krug, 3. links","","Den neuen Schlüssel.","Hab ich doch gesagt."]
	if phase==S.SCHLUESSEL:
		return ["06:15 Uhr  ·  Pia Streif","Übergabe ausgesetzt.","Der Abrissantrag läuft weiter.","","Hofschlüssel für Zenta."]
	if phase==S.ENDE:
		return ["Morgen zwei Eier.","Der Bär isst mit.","","– Zenta"] if weg=="ei" else ["Oda ist beim Kaffee","eingeschlafen.","Hab sie schlafen lassen.","","– Zenta"]
	if phase in [S.HEIMKEHR,S.RUECKWEG]: return ["12 € für das Haus.","Noch einzuzahlen.","","– Tobi"]
	return ["Werkbus  06:18 Uhr","Ersatz ist schon da.","","Oben  3. links","Zenta Krug"]

func wechseln(nr: int) -> void:
	if nr<0 or nr>3 or nr==aktiv or phase in [S.FAHRT,S.WARTEN,S.TOR,S.RUECKWEG,S.HEIMKEHR] or frei.aktiv or tritt>0: return
	if phase in [S.AUF,S.AB] and automatisch: return
	if raeume[nr]!=_raum(): schnitt=true
	aktiv=nr
	tempo=Vector2.ZERO
	_ton("klick")
	_bild()

func _ort(r: int, p: Vector3, dreh:=0.0) -> void:
	raeume[aktiv]=r
	figuren[aktiv].position=p
	figuren[aktiv].rotation.y=dreh
	schnitt=true
	tempo=Vector2.ZERO
	_bild()

func _phase(neu_phase: int) -> void:
	phase=neu_phase
	zeit=0.0
	automatisch=false
	_bild()
	speichern()

func _hausweg(hinaus: bool) -> void:
	von_innen=hinaus
	laufstart=figuren[aktiv].global_position
	tritt=0.001
	tempo=Vector2.ZERO
	winkel=0
	_bild()

func _uebergang(dt: float) -> void:
	tritt=minf(1,tritt+dt/1.26)
	var zielort:=Haus.SCHWELLE+Vector3.FORWARD*(1.72 if von_innen else -1.26)
	var p:=laufstart.lerp(Haus.SCHWELLE,tritt*2) if tritt<=0.5 else Haus.SCHWELLE.lerp(zielort,(tritt-0.5)*2)
	figuren[aktiv].global_position=p
	figuren[aktiv].global_rotation.y=PI if von_innen else 0
	tempo=Vector2(0,2.4)
	if tritt>=1:
		tritt=0
		var r:=BUS if von_innen else EG
		raeume[aktiv]=r
		figuren[aktiv].reparent(umgebungen[r],true)
		tempo=Vector2.ZERO
		_bild()

func _tueren() -> bool:
	if _raum()==EG and phase in [S.BOGEN,S.WAHL,S.ENDE] and _nah(AUSGANG,(0.84 if phase==S.BOGEN else 1.52)):
		_hausweg(true)
		return true
	if _raum()==BUS:
		if frei.aktiv:
			var zielort:=frei.aussteigen()
			if zielort.is_finite():
				_ort(BUS,zielort)
				speichern()
			else: sagen("Riedl","Erst anhalten und Platz an einer Tür lassen.")
		elif _nah(Haus.SCHWELLE) and phase not in [S.TOR,S.RUECKWEG]:
			_hausweg(false)
		elif phase==S.TOR and _nah(Kurs.TOR,2.1):
			_ton("klick")
			sagen("Vroni","Zwölf Euro für die Frühfahrt. Grüß mir die Zenta.")
			_phase(S.RUECKWEG)
		elif phase in [S.WAHL,S.RUECKWEG] and _nah(_tipport(),2.0):
			weg="bus"
			linie.starte(phase==S.RUECKWEG)
			laufstart=figuren[0].position
			tempo=Vector2.ZERO
			_phase(S.FAHRT)
			sagen("Fritzi","Du hast die Türen. Ich nehm die Kurven.")
		elif phase in [S.BOGEN,S.ENDE] and frei.nah(figuren[aktiv].position):
			frei.einsteigen()
			tempo=Vector2.ZERO
			_bild()
		return true
	if phase in [S.SCHLUESSEL,S.TRAGEN,S.ENDE] and _raum() in [EG,OG] and _nah(TREPPE):
		strecke[aktiv]=0.0 if _raum()==EG else 18.0
		_ort(GANG,gang.ort(strecke[aktiv]),PI/2)
		return true
	return false

func benutzen() -> void:
	if not aktiv_passt():
		wechseln(_figur_nr())
		return
	if _tueren() or _raum()==GANG: return
	if phase in [S.WAHL,S.VERPASST]:
		if _raum()==EG and _nah(TISCH): _fruehstueck()
		return
	if not _nah(_tipport()): return
	_ton("papier")
	match phase:
		S.BOGEN:
			uhr=766
			sagen("Basti","Endreinigung? Und was zahlen die mir? Pia braucht Zentas Widerspruch.",7)
			_phase(S.STIFT)
		S.STIFT:
			uhr=775
			sagen("Bini","Nummer 102. Datum, Unterschrift. Susn, das Ei!",5)
			_phase(S.PFANNE)
		S.PFANNE:
			uhr=780
			sagen("Pia","Wenn der Aufzug fährt, muss ich ihn versiegeln.",6)
			_phase(S.AUF)
		S.WIDERSPRUCH:
			uhr=900
			sagen("Pia","Übergabe gestoppt. Hier ist der neue Hofschlüssel für Zenta.",6)
			_phase(S.SCHLUESSEL)
		S.SCHLUESSEL:
			if _raum()!=OG: return
			uhr=960
			_ort(OG,Vector3(-1.96,0,-0.83),0.94)
			sagen("Zenta","Der passt! Sag dem Tobi, der Bus steht schon da.",4.5)
			_phase(S.WAHL)
		S.TRAGEN:
			if _raum()!=OG: return
			_ort(OG,Vector3(1.67,0,1.22),-2.6)
			sagen("Zenta","Du bist ja noch da. Holst den zweiten Stuhl?",6)
			_phase(S.TEILEN)
		S.TEILEN:
			figuren[0].position=SITZ
			figuren[0].rotation.y=-1.52
			tempo=Vector2.ZERO
			geld=38
			uhr=maxf(uhr,1170)
			sagen("Zenta","Morgen zwei Eier. Der Bär isst mit.",6)
			_phase(S.ENDE)
		S.HEIMKEHR:
			geld=50
			sagen("Tobi","Zwölf Euro für die Hauskasse. Jetzt sind’s fünfzig.",6)
			_phase(S.ENDE)
		S.ENDE:
			buch=true
			speichern()

func _fruehstueck() -> void:
	weg="ei"
	uhr=maxf(uhr,1080)
	aktiv=0
	figuren[0].rotation.y=0
	_ton("motor")
	sagen("Tobi","Fritzi, nimm die Vertretung mit. Ich trag’s heut rauf.",5.5)
	_phase(S.TRAGEN)

func _bild() -> void:
	for i in 4: umgebungen[i].visible=i==_raum()
	umgebungen[BUS].visible=_raum() in [EG,BUS]
	umgebungen[EG].visible=_raum() in [EG,BUS]
	for i in 4:
		if figuren[i].get_parent()!=umgebungen[raeume[i]]: figuren[i].reparent(umgebungen[raeume[i]],false)
		figuren[i].visible=raeume[i]==_raum() or (raeume[i] in [BUS,EG] and _raum() in [BUS,EG])
		schatten[i].visible=raeume[i]!=GANG
	if frei.aktiv: figuren[aktiv].visible=false
	verkehr.visible=phase==S.FAHRT
	# Während der Linienfahrt hat nur die eigene Gegenrichtung des
	# Werkbusses Fahrzeuge. Der Geh- und Radverkehr bleibt derselbe.
	alltag.visible=not leerprobe and (_raum()==BUS or tritt>0)
	autos.visible=alltag.visible and phase!=S.FAHRT
	if not autos.visible: autos.parken()
	pia.visible=phase<=S.SCHLUESSEL
	var besuch:=weg=="bus" and phase in [S.FAHRT,S.HEIMKEHR,S.ENDE,S.TOR,S.RUECKWEG]
	oda.visible=phase==S.WAHL or besuch
	if besuch:
		_binde(oda,umgebungen[OG],Vector3(1.54,0.105,0.10))
		oda.rotation.y=-1.24
	else:
		_binde(oda,umgebungen[EG],Vector3(-3.46,0,1.41))
		oda.rotation.y=0.94
	unten.plombe.visible=phase>=S.SCHLUESSEL
	unten.papier.visible=phase>=S.AUF and phase<=S.WIDERSPRUCH
	unten.stift.visible=phase==S.AUF
	unten.fahre(stock)
	unten.dose.text=str(geld)+" €"
	unten.schluessel.visible=phase in [S.AB,S.WIDERSPRUCH,S.SCHLUESSEL]
	if phase==S.SCHLUESSEL:
		_binde(unten.schluessel,figuren[1],Vector3(-0.19,0.65,0.29))
	else:
		_binde(unten.schluessel,unten.korb,Vector3(0,0.096,0))
	unten.teller.visible=phase in [S.WAHL,S.TRAGEN,S.VERPASST]
	if phase==S.TRAGEN:
		_binde(unten.teller,figuren[0],Vector3(0,1.04,0.506))
	else:
		_binde(unten.teller,unten,Vector3(0.65,0.816,0.122))
	kuechen[0].fruehstueck(phase>=S.AUF,phase<S.WAHL)
	oben.teller.visible=phase in [S.TEILEN,S.ENDE,S.HEIMKEHR] or besuch
	oben.zweiter_teller.visible=phase==S.ENDE and weg=="ei"
	oben.tasse.visible=besuch
	unten.tasse.visible=phase==S.ENDE and weg=="bus"
	oben.stuhl.position.x=1.54 if besuch else (SITZ.x if phase==S.ENDE and weg=="ei" else 1.81)
	aussen.bus.visible=phase in [S.BOGEN,S.WAHL,S.FAHRT,S.TOR,S.RUECKWEG,S.HEIMKEHR] or weg=="bus"
	haus.buskasten.disabled=not aussen.bus.visible or phase==S.FAHRT

func _binde(k: Node3D,p: Node3D,pos: Vector3) -> void:
	if k.get_parent()!=p: k.reparent(p,false)
	k.position=pos

func _sitzt() -> bool:
	return phase==S.ENDE and weg=="ei" and raeume[0]==OG and figuren[0].position.is_equal_approx(SITZ)

func _gehen(dt: float,richtung: Vector2) -> void:
	var figur:=figuren[aktiv]
	if _raum()==BUS:
		if frei.aktiv: return
		winkel+=Input.get_axis("blick_rechts","blick_links")*dt*2.35
		var schritt:=richtung.rotated(-winkel)
		tempo=tempo.move_toward(schritt*4.45,dt*22)
		figur.position=haus.schritt(figur.position,tempo*dt)
		if phase not in [S.TOR,S.RUECKWEG] and absf(figur.position.x-Haus.SCHWELLE.x)<0.80 and figur.position.z>=4.37 and figur.position.z<5.4 and tempo.y>0.1:
			_hausweg(false)
		if tempo.length()>0.05: figur.rotation.y=lerp_angle(figur.rotation.y,atan2(tempo.x,tempo.y),1-exp(-dt*17.0))
		return
	if aktiv==0 and _sitzt():
		if richtung.is_zero_approx(): return
		figur.position=Vector3(1.68,0,0.94)
	if _raum()==GANG:
		var richtung_y:=clampf(-richtung.y+richtung.x,-1,1)
		var m:=strecke[aktiv]+richtung_y*dt*(2.25 if phase==S.TRAGEN else 3.35)
		if m<0 or m>18:
			_ort(EG if m<0 else OG,Vector3(3.62,0,0.83),-PI/2)
			return
		strecke[aktiv]=m
		figur.position=gang.ort(m)
		tempo.x=richtung_y*3.0
		tempo.y=0
	else:
		var traegt: bool=aktiv==0 and phase==S.TRAGEN
		var vmax:=2.05 if traegt else 3.45
		tempo=tempo.move_toward(richtung*vmax,dt*22)
		var p:=figur.position
		# Horizontale Bewegung getrennt auflösen. Das Schieben entlang der
		# Tischkante bleibt auch bei schrägem Anlauf ohne Sprung möglich.
		for achse in [0,2]:
			var q:=p
			q[achse]+=tempo.x*dt if achse==0 else tempo.y*dt
			q.x=clampf(q.x,-4.24,4.24)
			q.z=clampf(q.z,-2.16,2.81)
			var sperre: bool=absf(q.x)<1.53 and q.z> -0.83 and q.z<1.01
			sperre=sperre or (absf(q.x+0.34)<0.56 and q.z> -1.42 and q.z<0.16)
			if _raum()==OG and absf(q.x-1.6)<0.56 and absf(q.z-0.1)<0.61: sperre=true
			if sperre: continue
			p=q
		figur.position=p
		if _raum()==EG and phase in [S.BOGEN,S.WAHL,S.ENDE] and p.x< -4.21 and absf(p.z-AUSGANG.z)<0.68 and tempo.x< -0.1:
			_hausweg(true)
	if tempo.length()>0.05:
		figur.rotation.y=lerp_angle(figur.rotation.y,atan2(tempo.x,tempo.y),1-exp(-dt*17.0))
		schritte+=dt*tempo.length()
		if schritte>=1.08:
			_ton("schritt")
			schritte=0.0

func _kamera(dt: float) -> void:
	var p:=figuren[aktiv].position
	var weltort:=figuren[aktiv].global_position
	var aussenraum:=_raum()==BUS
	var dist:=weltort.distance_to(Haus.SCHWELLE)
	haus.einblick(not aussenraum or tritt>0,dist)
	var blick:=Transform3D.IDENTITY
	var env: Environment=$WorldEnvironment.environment
	env.fog_enabled=aussenraum
	var draussen:=freie_stadt()
	tageslicht.stellen(alltag.minute/60.0,draussen)
	if not draussen:
		$Morgensonne.light_energy=0.30 if aussenraum else 0.39
		env.ambient_light_energy=0.25 if aussenraum else 0.30
	env.background_mode=Environment.BG_SKY if aussenraum or _raum()==EG else Environment.BG_COLOR
	var fov:=39.0
	var fokus:=Vector3(clampf(p.x*0.55,-2.3,2.3),0.93,p.z*0.64-0.10)
	var auge:=fokus+Vector3(-0.54,2.72,6.32)
	if tritt>0:
		fokus=weltort+Vector3.UP*0.97
		auge=fokus+Vector3(-5.65,1.43,0.69)
		fov=49.0
	elif frei.aktiv:
		kamera.fov=55
		kamera.global_transform=frei.kamera(dt)
		return
	elif phase==S.FAHRT:
		kamera.fov=65 if linie.sicht in [1,2] and linie.modus in [Kurs.ROLLT,Kurs.BEREIT] else 54
		kamera.global_transform=linie.kamera()
		return
	elif aussenraum:
		fov=53.0
		fokus=p+Vector3.UP*1.03
		var zurueck:=Vector3(0,1.31,4.52).rotated(Vector3.UP,winkel)
		if phase in [S.TOR,S.RUECKWEG] and p.distance_to(Kurs.TOR)<23 and absf(winkel)<0.02:
			zurueck=Vector3(-4.05,1.96,2.1)
		elif dist<6.0 and absf(winkel)<0.02 and p.z<4.8:
			# Erst an der Fassade entlang, dann hinter die Figur schwenken.
			# Der Türrahmen liegt vor der Kollisionsfläche des Hauses.
			var bogen:=smoothstep(2.0,5.9,dist)
			zurueck=Vector3(-5.38,1.64,0.17).lerp(zurueck,bogen)
			zurueck.z=minf(zurueck.z,maxf(0.17,4.12-p.z))
		else:
			var strahl:=PhysicsRayQueryParameters3D.create(fokus,fokus+zurueck,1)
			var hit:=get_world_3d().direct_space_state.intersect_ray(strahl)
			if not hit.is_empty():
				zurueck=zurueck.normalized()*maxf(0.45,fokus.distance_to(hit.position)-0.25)
		auge=fokus+zurueck
	elif _raum()==GANG:
		fokus=Vector3(p.x,p.y+0.88,0)
		auge=fokus+Vector3(1.05,1.72,5.75)
	elif _raum()==EG and phase in [S.AUF,S.WARTEN,S.AB] and aktiv==0 and _nah(LIFT,2.05):
		fokus=Vector3(2.84,1.47,-2.45)
		auge=Vector3(1.05,2.17,2.88)
	elif _raum()==OG and _sitzt() and aktiv==0:
		fokus=Vector3(0.38,1.0,0.0)
		auge=Vector3(-1.28,2.1,4.68)
	elif _raum()==OG and phase in [S.TEILEN,S.ENDE] and _nah(TISCH):
		fokus=Vector3(0.4,1.0,0.05)
		auge=Vector3(-1.3,2.58,5.63)
	blick=Transform3D(Basis.IDENTITY,auge).looking_at(fokus)
	if _raum()==EG and tritt<=0: blick=Haus.KUECHE*blick
	kamera.fov=lerpf(kamera.fov,fov,1-exp(-dt*6))
	kamera.transform=blick if schnitt else kamera.transform.interpolate_with(blick,1-exp(-dt*8.0))
	schnitt=false

func _aufzug(dt: float) -> void:
	if phase==S.WARTEN:
		if zeit>=1.65:
			_phase(S.AB)
			sagen("Zenta","Der alte Schlüssel liegt drauf. Ich brauch den neuen!",5)
		elif floori(zeit*3)!=floori((zeit-dt)*3) and zeit<1.18: _ton("klopf")
		return
	if aktiv!=0 or (not automatisch and not _nah(LIFT)): return
	if _auto: automatisch=true
	var hoch: bool=phase==S.AUF
	if automatisch or Input.is_action_pressed("haus_hoch" if hoch else "haus_runter"):
		var alt:=stock
		stock=clampf(stock+(dt if hoch else -dt)*1.13,0,3)
		if roundi(alt)!=roundi(stock): _ton("klick")
		unten.fahre(stock)
		if (hoch and stock>=3) or (not hoch and stock<=0):
			if hoch: _phase(S.WARTEN)
			else:
				sagen("Pia","Die Unterschrift ist da. Bring mir den Widerspruch.",6)
				_phase(S.WIDERSPRUCH)

func _fahrt(dt: float) -> void:
	var f:=figuren[0]
	if _auto: linie.selbst=not linie.selbst
	var vorher:=linie.modus
	linie.tick(dt,uhr,_aktion)
	var innen:=aussen.bus.to_global(Vector3(-2.39,0.54,-2.16))
	var aus:=linie.tuer()
	f.rotation.y=atan2(linie.richtung.x,linie.richtung.z)
	if linie.modus==Kurs.EINSTIEG:
		f.position=laufstart.lerp(innen,smoothstep(0,1.14,linie.dauer))
		tempo=Vector2(2.2,0)
	elif linie.modus==Kurs.AUSSTIEG:
		f.visible=true
		f.position=innen.lerp(aus,smoothstep(0.55,1.77,linie.dauer))
		tempo=Vector2(2.2,0)
	elif linie.modus==Kurs.PAUSE:
		f.visible=true
		winkel=0
		_ort(BUS,aus,0)
		_phase(S.TOR if linie.teil==Kurs.ANKUNFT else S.HEIMKEHR)
		sagen("Fritzi","Stempel am Tor ab. Ich warte hier." if phase==S.TOR else "Grüß die Leut in der 102!")
		return
	else:
		f.visible=false
		f.position=linie.position_bus()
		tempo=Vector2.ZERO
	if vorher!=linie.modus:
		speichern()
		if linie.modus==Kurs.HALT: _ton("klick")
		if linie.abfahrt:
			var saetze:=["","Die Oda trägt das Frühstück rauf. Die kommt grad aus der Nacht.","Nächster Halt Westwerk. Rechts geht’s zum Bahnhof.","Da drüben standen früher die Milchwagen.","Hinter der Brücke fangen die Auen an.","Am Tor brauchst deine Karte. Sonst warst auf dem Papier nie da.","Rückfahrt. Tür frei? Dann drehen wir eine Runde.","Die mit den Thermoskannen steigen beim Güterbahnhof aus.","Gleich kommt der Bahnhof.","Schau, die Gärtnerei hat schon auf.","Letzter Halt für heut. Daheim ist der Kaffee noch warm."]
			sagen("Fritzi",saetze[linie.teil],7)
	verkehr.tick(dt)

func _physics_process(dt: float) -> void:
	if not bereit: return
	hud.queue_redraw()
	frei.pausieren(neustart or buch)
	linie.pausieren(neustart or buch)
	if neustart or buch:
		_aktion=false
		_wechsel=-1
		_auto=false
		return
	zeit+=dt
	redezeit-=dt
	if phase in [S.BOGEN,S.WAHL] and zeit<1.17 and floori(zeit*3)!=floori((zeit-dt)*3):
		_ton("klopf")
	if phase in [S.FAHRT,S.TOR,S.RUECKWEG,S.HEIMKEHR,S.ENDE,S.VERPASST]:
		uhr+=dt
	if phase==S.WAHL:
		uhr=minf(1080,uhr+dt)
		if uhr>=1065 and not hinweis:
			hinweis=true
			sagen("Fritzi","Noch fünfzehn Sekunden, Tobi!",5)
			_ton("klopf")
		if uhr>=1080 and tritt<=0:
			if raeume[0]==BUS:
				aktiv=0
				_phase(S.VERPASST)
				_ton("motor")
				sagen("Fritzi","Ich fahr mit der Vertretung. Bis morgen, Tobi.")
			else: _fruehstueck()
			_aktion=false
	if _wechsel>=0: wechseln(_wechsel)
	_wechsel=-1
	var dir:=Input.get_vector("haus_li","haus_re","haus_vor","haus_zur")
	if tritt>0:
		_uebergang(dt)
	elif phase==S.FAHRT:
		_fahrt(dt)
	else:
		_gehen(dt,dir)
		if phase in [S.AUF,S.WARTEN,S.AB]:
			_aufzug(dt)
			if _aktion and not aktiv_passt(): wechseln(0)
		elif _aktion and tritt<=0: benutzen()
	_aktion=false
	_auto=false
	for i in 4:
		if figuren[i].visible:
			figuren[i].belebe(dt,tempo.length() if aktiv==i else 0,phase==S.TRAGEN and i==0)
	if _sitzt(): figuren[0].sitzen(false)
	if _raum()==OG: zenta.belebe(dt,0,false)
	if pia.is_visible_in_tree(): pia.belebe(dt,0,false)
	if oda.is_visible_in_tree():
		oda.belebe(dt,0,false)
		if _raum()==OG: oda.sitzen(true)
	for k in kuechen: k.uhr(uhr)
	if alltag.visible:
		var ort:=frei.wagen.global_position if frei.aktiv else figuren[aktiv].global_position
		alltag.laufen(dt,ort,frei.wagen.global_position,freie_stadt(),uhr)
		if autos.visible:
			autos.fahren(dt,ort,frei.wagen.global_position,linie.position_bus() if aussen.bus.visible else Vector3.INF)
	_kamera(dt)
	if _raum()==BUS:
		haus.busform.global_transform=Transform3D(Basis(Vector3.UP,atan2(linie.richtung.z,-linie.richtung.x)),linie.position_bus()+linie.richtung*(-1.32)+Vector3.UP*1.25)
	if (phase==S.WAHL or _raum()==BUS) and tritt<=0:
		speicheruhr+=dt
		if speicheruhr>=5:
			speicheruhr=0
			speichern()

func _notification(was: int) -> void:
	if was==NOTIFICATION_WM_CLOSE_REQUEST and bereit: speichern()

func speichern() -> void:
	var orte: Array=[]
	for i in 4:
		var p:=figuren[i].position
		orte.append([raeume[i],p.x,p.z,figuren[i].rotation.y,strecke[i]])
	var auto:=frei.wagen.global_position
	var daten:={"kurs":linie.daten(),"wagen":[auto.x,auto.y,auto.z,frei.wagen.global_rotation.y,frei.aktiv],"fassung":1,"phase":phase,"aktiv":aktiv,"weg":weg,"stock":stock,"uhr":uhr,"orte":orte}
	daten["stadt"]=alltag.daten()
	var datei:=FileAccess.open(konto+".neu",FileAccess.WRITE)
	gespeichert=false
	if not datei: return
	datei.store_string(JSON.stringify(daten))
	datei.flush()
	if datei.get_error()!=OK: return
	datei.close()
	gespeichert=DirAccess.rename_absolute(konto+".neu",konto)==OK

func laden() -> void:
	if not FileAccess.file_exists(konto): return
	var d=JSON.parse_string(FileAccess.get_file_as_string(konto))
	if not d is Dictionary or d.get("fassung")!=1 or not d.get("orte") is Array or d.orte.size()!=4: return
	if not d.get("phase") is float or int(d.phase) not in S.values(): return
	if not d.get("aktiv") is float or int(d.aktiv) not in range(4): return
	if not d.get("uhr") is float or not d.get("stock") is float or d.get("weg") not in ["","ei","bus"]: return
	for o in d.orte:
		if not o is Array or o.size()!=5: return
		for zahl in o:
			if not zahl is float or not is_finite(zahl): return
		if int(o[0]) not in range(4): return
	for i in 4:
		var o: Array=d.orte[i]
		raeume[i]=int(o[0])
		strecke[i]=clampf(o[4],0,18)
		figuren[i].position=gang.ort(strecke[i]) if raeume[i]==GANG else Vector3(o[1],0,o[2])
		figuren[i].rotation.y=o[3]
	aktiv=int(d.aktiv)
	phase=int(d.phase)
	uhr=d.uhr
	stock=d.stock
	weg=d.weg
	buch=false
	neustart=false
	hinweis=uhr>=1065
	redezeit=0
	automatisch=false
	geld=50 if weg=="bus" and phase==S.ENDE else 38
	zeit=0
	gespeichert=true
	schnitt=true
	tempo=Vector2.ZERO
	tritt=0.0
	winkel=0
	linie.laden(d.get("kurs",[]))
	alltag.laden(d.get("stadt",{}))
	if phase==S.FAHRT and not d.has("kurs"): linie.starte(false)
	laufstart=figuren[0].position
	frei.neu()
	var auto: Array=d.get("wagen",[])
	if auto.size()==5 and auto[0] is float and auto[1] is float and auto[2] is float and auto[3] is float:
		frei.wagen.global_transform=Transform3D(Basis(Vector3.UP,auto[3]),Vector3(auto[0],auto[1],auto[2]))
		if auto[4] and _raum()==BUS: frei.einsteigen()
	_bild()

func neu() -> void:
	alltag.laden({})
	hud.nachbarn=false
	tritt=0
	winkel=0
	linie.neu()
	frei.neu()
	for i in 4:
		raeume[i]=EG
		strecke[i]=0
		figuren[i].position=START[i]
		figuren[i].rotation.y=0
	aktiv=0
	neustart=false
	buch=false
	hinweis=false
	geld=38
	uhr=732
	stock=0
	weg=""
	schnitt=true
	tempo=Vector2.ZERO
	_phase(S.BOGEN)
	sagen("Zenta","Tobi. Du hast die Pfanne zu heiß.",6)
