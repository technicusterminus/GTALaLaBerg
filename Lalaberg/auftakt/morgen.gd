extends Node3D

# Räume teilen sich ein Koordinatensystem. Nur das aktive Zimmer wird gezeichnet.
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
const BUSTUER := Vector3(-2.4,0,-0.74)
const TISCH := Vector3(0.52,0,0.57)
const BUCH := Vector3(-0.27,0,0.42)
const SITZ := Vector3(1.61,0,0.10)

enum { EG, GANG, OG, BUS }
enum S { BOGEN, STIFT, PFANNE, AUF, WARTEN, AB, WIDERSPRUCH, SCHLUESSEL, WAHL, TRAGEN, TEILEN, FAHRT, HEIMKEHR, ENDE }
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
var bus_start := Vector3.ZERO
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
	if "--werkring" in args or "--fahrprobe" in args or "--fpsmessung" in args:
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
			bus_start=aussen.bus.position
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
	if not "--morgenprobe" in args: laden()
	_bild()
	_kamera(0)
	bereit=true
	if phase==S.BOGEN:
		sagen("Zenta","Tobi. Du hast die Pfanne zu heiß.",6.0)
	if "--morgenprobe" in args and "--testkonto" in args:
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
	env.background_mode=Environment.BG_COLOR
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
	if buch: return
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
	# Kurzer Gegenschnitt zur Nachtschicht. Tobis eigener Standort bleibt im Bus.
	if phase==S.FAHRT and zeit>=4.8 and zeit<8.3: return OG
	return raeume[aktiv]

func raumname() -> String:
	return ["Gemeinschaftsküche","Treppe · %d. Lauf" % mini(3,1+int(strecke[aktiv]/6.0)),"Bei Zenta · 3. links","Werkbus · Eisenried"][_raum()]

func _figur_nr() -> int:
	match phase:
		S.STIFT: return 2
		S.PFANNE: return 3
		S.SCHLUESSEL: return 1
		S.ENDE: return aktiv
	return 0

func aktiv_passt() -> bool:
	return aktiv==_figur_nr()

func _nah(p: Vector3,d:=1.52) -> bool:
	var a:=figuren[aktiv].position
	if (p==TISCH or p==BUCH) and _raum() in [EG,OG]:
		return absf(a.x)<2.06 and absf(a.z-0.1)<1.9
	return Vector2(a.x,a.z).distance_to(Vector2(p.x,p.z))<=d

func _tipport() -> Vector3:
	match phase:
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
	if _raum()==GANG or phase==S.FAHRT: return Vector3.INF
	if not aktiv_passt():
		var nr:=_figur_nr()
		return figuren[nr].position+Vector3.UP*2.03 if raeume[nr]==_raum() else Vector3.INF
	var p:=_tipport()
	return p+Vector3.UP*(2.15 if p in [PIA,LIFT,AUSGANG,TREPPE,BUSTUER] else 1.26)

func aktion() -> String:
	if not aktiv_passt():
		return "Wechsle zu "+NAMEN[_figur_nr()]+"  ·  "+["Frühdienst","Hofschlüssel","Widerspruch","Am Herd"][_figur_nr()]
	if _raum()==GANG:
		return "Das Tablett zu Zenta bringen" if phase==S.TRAGEN else ("Zum Erdgeschoss" if phase==S.ENDE else "Den Hofschlüssel in den dritten Stock bringen")
	match phase:
		S.BOGEN: return "Lies mit Pia den Übergabebogen."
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
		S.FAHRT: return "Nach der Nachtschicht  ·  Bei Zenta" if _raum()==OG else "Frühfahrt  ·  Mit Fritzi zum Schichttor"
		S.HEIMKEHR: return "Dienstschluss  ·  Leg die 12 € in die Hauskasse."
		S.ENDE:
			if _raum()==OG: return "Bei Zenta  ·  Rechts zurück zur Küche."
			if _raum()==BUS: return "Rechts geht’s zurück zur 102."
			return "Der erste Morgen  ·  Lies Zentas Zettel am Tisch."
	return ""

func hilfe(pad: bool) -> String:
	var e:="A" if pad else "E"
	var bewege:="Linker Stick" if pad else "WASD / Pfeile"
	if not aktiv_passt(): return ("LB / RB" if pad else "Taste "+str(_figur_nr()+1))+"   ·   "+NAMEN[_figur_nr()]+" übernehmen"
	if _raum()==GANG: return "↑  Hinauf    ↓  Hinunter    ·    Oben und unten gehst du direkt in die Küche."
	if phase in [S.WARTEN,S.FAHRT]: return "Die Uhr läuft erst bei der Entscheidung." if phase==S.WARTEN else "Oda übernimmt das Frühstück."
	var p:=_tipport()
	if phase in [S.AUF,S.AB] and _nah(LIFT):
		return ("RT" if phase==S.AUF else "LT")+" halten   ·   X  Einrasten" if pad else "E halten   ·   loslassen zum Bremsen   ·   F  Einrasten"
	if phase==S.WAHL:
		if _raum()==BUS and _nah(BUSTUER): return e+"   Schicht bei Fritzi übernehmen"
		if _raum()==BUS and _nah(Vector3(4,0,0.76)): return e+"   Zurück zur Küche"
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
	if phase==S.HEIMKEHR: return ["12 € für das Haus.","Noch einzuzahlen.","","– Tobi"]
	return ["Werkbus  06:18 Uhr","Ersatz ist schon da.","","Oben  3. links","Zenta Krug"]

func wechseln(nr: int) -> void:
	if nr<0 or nr>3 or nr==aktiv or phase in [S.FAHRT,S.WARTEN]: return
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

func _tueren() -> bool:
	if phase==S.WAHL or phase==S.ENDE:
		if _raum()==EG and _nah(AUSGANG):
			_ort(BUS,Vector3(3.43,0,0.92),-PI/2)
			return true
		if _raum()==BUS and _nah(Vector3(4,0,0.76)):
			_ort(EG,Vector3(-3.59,0,0.84),PI/2)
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
	if phase==S.WAHL:
		if _raum()==BUS and _nah(BUSTUER):
			weg="bus"
			uhr=1080
			figuren[0].rotation.y=PI
			_phase(S.FAHRT)
			_ton("motor")
			sagen("Fritzi","Morgen, Tobi. Steig ein. Die Oda geht rauf.")
		elif _raum()==EG and _nah(TISCH): _fruehstueck()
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
			uhr=1170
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
	uhr=1080
	aktiv=0
	if _raum()==BUS: _ort(EG,Vector3(-3.78,0,0.87),PI/2)
	figuren[0].rotation.y=0
	_ton("motor")
	sagen("Tobi","Fritzi, nimm die Vertretung mit. Ich trag’s heut rauf.",5.5)
	_phase(S.TRAGEN)

func _bild() -> void:
	for i in 4:
		umgebungen[i].visible=i==_raum()
		figuren[i].visible=raeume[i]==_raum()
		schatten[i].visible=raeume[i]!=GANG
	pia.visible=phase<=S.SCHLUESSEL
	var besuch:=weg=="bus" and phase in [S.FAHRT,S.HEIMKEHR,S.ENDE]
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
	unten.teller.visible=phase==S.WAHL or phase==S.TRAGEN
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
	aussen.bus.visible=phase in [S.WAHL,S.FAHRT]
	if phase==S.WAHL:
		aussen.bus.position=bus_start
		aussen.tuer(true)
	if phase==S.FAHRT and _raum()==BUS: aussen.tuer(true)

func _binde(k: Node3D,p: Node3D,pos: Vector3) -> void:
	if k.get_parent()!=p: k.reparent(p,false)
	k.position=pos

func _sitzt() -> bool:
	return phase==S.ENDE and weg=="ei" and raeume[0]==OG and figuren[0].position.is_equal_approx(SITZ)

func _gehen(dt: float,richtung: Vector2) -> void:
	var figur:=figuren[aktiv]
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
			if _raum()==BUS:
				q.x=clampf(q.x,-4.48,3.8)
				q.z=clampf(q.z,-0.41,2.77)
			else:
				q.x=clampf(q.x,-4.24,4.24)
				q.z=clampf(q.z,-2.16,2.81)
				var sperre: bool=absf(q.x)<1.53 and q.z> -0.83 and q.z<1.01
				sperre=sperre or (absf(q.x+0.34)<0.56 and q.z> -1.42 and q.z<0.16)
				if _raum()==OG and absf(q.x-1.6)<0.56 and absf(q.z-0.1)<0.61: sperre=true
				if sperre: continue
			p=q
		figur.position=p
	if tempo.length()>0.05:
		figur.rotation.y=lerp_angle(figur.rotation.y,atan2(tempo.x,tempo.y),1-exp(-dt*17.0))
		schritte+=dt*tempo.length()
		if schritte>=1.08:
			_ton("schritt")
			schritte=0.0

func _kamera(dt: float) -> void:
	var p:=figuren[aktiv].position
	var fokus:=Vector3(clampf(p.x*0.55,-2.3,2.3),0.93,p.z*0.64-0.10)
	var auge:=fokus+Vector3(-0.54,2.72,6.32)
	$WorldEnvironment.environment.background_color=Color("a7cee3") if _raum()==BUS else Color("243338")
	if _raum()==BUS:
		fokus=Vector3(p.x*0.33,1.27,-1.15)
		auge=fokus+Vector3(-3.14,2.25,8.35)
		if phase==S.FAHRT:
			fokus.x=maxf(-5.4,aussen.bus.position.x*0.53-0.8)
			auge=fokus+Vector3(-2.87,2.5,8.87)
	elif _raum()==GANG:
		fokus=Vector3(p.x,p.y+0.88,0)
		auge=fokus+Vector3(1.05,1.72,5.75)
	elif phase in [S.AUF,S.WARTEN,S.AB] and aktiv==0 and _nah(LIFT,2.05):
		fokus=Vector3(2.84,1.47,-2.45)
		auge=Vector3(1.05,2.17,2.88)
	elif _raum()==OG and phase==S.FAHRT:
		fokus=Vector3(0.52,0.95,-0.15)
		auge=Vector3(-1.08+0.1*(zeit-4.8),2.02,4.35)
	elif _raum()==OG and _sitzt() and aktiv==0:
		fokus=Vector3(0.38,1.0,0.0)
		auge=Vector3(-1.28,2.1,4.68)
	elif _raum()==OG and phase in [S.TEILEN,S.ENDE] and _nah(TISCH):
		fokus=Vector3(0.4,1.0,0.05)
		auge=Vector3(-1.3,2.58,5.63)
	var zielblick:=Transform3D(Basis.IDENTITY,auge).looking_at(fokus)
	kamera.transform=zielblick if schnitt else kamera.transform.interpolate_with(zielblick,1-exp(-dt*5.7))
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
	if zeit<=1.05:
		f.position=f.position.move_toward(Vector3(-2.4,0.51,-1.84),dt*3.1)
	if zeit>=1.05 and zeit-dt<1.05:
		aussen.tuer(false)
		f.visible=false
	if zeit>1.82:
		var d:=minf(8.7,(zeit-1.82)*3.95)*dt
		aussen.bus.position.x-=d
		aussen.rollen(d)
	if zeit>=4.8 and zeit-dt<4.8:
		schnitt=true
		_bild()
		sagen("Zenta","Lass den Kaffee stehen, Basti. Sie schläft grad so schön.",3.5)
	if zeit>=8.3:
		uhr=8760
		_ort(EG,Vector3(-3.94,0,0.71),PI/2)
		sagen("Tobi","Dienstschluss. Zwölf Euro für unsere Reparatur.",6)
		_phase(S.HEIMKEHR)

func _physics_process(dt: float) -> void:
	if not bereit: return
	hud.queue_redraw()
	if neustart or buch:
		_aktion=false
		_wechsel=-1
		_auto=false
		return
	zeit+=dt
	redezeit-=dt
	if phase in [S.BOGEN,S.WAHL] and zeit<1.17 and floori(zeit*3)!=floori((zeit-dt)*3):
		_ton("klopf")
	if phase==S.WAHL:
		uhr=minf(1080,uhr+dt)
		if uhr>=1065 and not hinweis:
			hinweis=true
			sagen("Fritzi","Noch fünfzehn Sekunden, Tobi!",5)
			_ton("klopf")
		if uhr>=1080:
			_fruehstueck()
			_aktion=false
	if _wechsel>=0: wechseln(_wechsel)
	_wechsel=-1
	var dir:=Input.get_vector("haus_li","haus_re","haus_vor","haus_zur")
	if phase==S.FAHRT:
		_fahrt(dt)
	else:
		_gehen(dt,dir)
		if phase in [S.AUF,S.WARTEN,S.AB]:
			_aufzug(dt)
			if _aktion and not aktiv_passt(): wechseln(0)
		elif _aktion: benutzen()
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
	_kamera(dt)
	if phase==S.WAHL:
		speicheruhr+=dt
		if speicheruhr>=4:
			speicheruhr=0
			speichern()

func _notification(was: int) -> void:
	if was==NOTIFICATION_WM_CLOSE_REQUEST and bereit: speichern()

func speichern() -> void:
	var orte: Array=[]
	for i in 4:
		var p:=figuren[i].position
		orte.append([raeume[i],p.x,p.z,figuren[i].rotation.y,strecke[i]])
	var daten:={"fassung":1,"phase":phase,"aktiv":aktiv,"weg":weg,"stock":stock,"uhr":uhr,"orte":orte}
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
	if phase==S.FAHRT:
		aussen.bus.position=bus_start
		figuren[0].position=Vector3(-2.4,0,-0.36)
	_bild()

func neu() -> void:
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
