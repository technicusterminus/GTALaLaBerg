extends Node3D
## Eine Demo für absolute Stille. Am Fliederweg verlangt die Bürgerinitiative
## drei Hupfolgen und erstattet danach pflichtbewusst Anzeige gegen sich selbst.
const ORT:=Vector3(-1171.18,20.36,-550.05)
const FOLGE:=[1,3,2]
const PREIS:=73
const STEMPEL:="fliederweg_ruhepraemie"
const AUFRUF:=["Einmal für die Stille.","Dreimal gegen den Lärm!","Zweimal für den letzten Ton."]
const LOB:=["Das war uns noch zu leise.","So klingt eine ruhige Wohngegend!"]
var welt
var chor
var phase:="warten"
var runde:=0
var anzahl:=0
var frist:=0.0
var sperre:=0.0
var hupen:=0
var bezahlt:=false
var _takt:=0.0
var _karte:PanelContainer
var _kopf:Label
var _text:Label
var _verlauf:ProgressBar
var _laut:AudioStreamWAV

func _ready() -> void:
	welt=get_parent().get_parent()

func _fahrer() -> bool:
	var a=welt.aktuelles_auto
	return is_instance_valid(a) and not a.gesperrt and not a.ist_ausgeschaltet() and a.fahrer==welt.spieler and not welt._tuer_fahrt and not welt.karte.menue_offen and not welt.karte.voll and not get_tree().paused and a.modell!="fahrrad"

func _vor_ort() -> bool:
	return _fahrer() and welt.aktuelles_auto.tempo_ms<2.8 and welt.aktuelles_auto.global_position.distance_squared_to(ORT)<19.0*19.0

func _unhandled_input(e:InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or sperre>0 or not _fahrer():return
	var taste:bool=e is InputEventKey and (e.keycode==KEY_H or e.physical_keycode==KEY_H)
	var knopf:bool=e is InputEventJoypadButton and e.button_index==JOY_BUTTON_LEFT_STICK
	if not taste and not knopf:return
	sperre=0.14
	hupen+=1
	Ton.einmal(get_tree(),"SFX_Hupe",welt.aktuelles_auto.global_position,1.0,1.0)
	if is_instance_valid(chor) and _vor_ort():_antwort()
	get_viewport().set_input_as_handled()

func _stellen() -> void:
	var boden:=PackedFloat32Array()
	for i in 3:
		var p:=ORT+Vector3.BACK*(i-1)*1.65
		var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.6,p-Vector3.UP*2.0,1)
		var treffer:=get_world_3d().direct_space_state.intersect_ray(q)
		if treffer.is_empty() or absf(treffer.position.y-ORT.y)>0.84:return
		boden.append(treffer.position.y-ORT.y)
	chor=preload("res://scripts/protestchor.gd").new()
	add_child(chor)
	chor.global_position=ORT
	chor.rotation.y=-PI/2
	chor.baue(boden)
	if not _karte:_hinweistafel()
	_phase("warten",0)

func _process(dt:float) -> void:
	sperre=maxf(0.0,sperre-dt)
	_takt-=dt
	if _takt<=0:
		_takt=0.23
		var ziel=welt.kamera.ziel
		if not is_instance_valid(ziel):return
		var d:float=ziel.global_position.distance_squared_to(ORT)
		if not is_instance_valid(chor):
			if d<58.0*58.0:_stellen()
		elif d>68.0*68.0:
			_karte.hide()
			chor.queue_free()
			chor=null
			phase="warten"
			return
	if not is_instance_valid(chor):return
	if not _vor_ort():
		if phase!="warten":_phase("warten",0)
		_karte.hide()
		return
	if not _karte.visible:
		_karte.show()
		_beschriften()
	if phase=="warten":return
	frist-=dt
	if phase=="ansage":_verlauf.value=frist
	if frist>0:return
	_frist_abgelaufen()

func _frist_abgelaufen() -> void:
	match phase:
		"ansage":
			_phase("fehler",2.5)
		"pruefen":
			if anzahl!=FOLGE[runde]:_phase("fehler",2.5)
			elif runde==FOLGE.size()-1:_phase("sieg",7.5)
			else:_phase("treffer",1.55)
		"treffer":
			runde+=1
			_phase("ansage",6.0)
		"fehler":
			_phase("ansage",6.0)
		"sieg":
			_phase("warten",0)

func _antwort() -> void:
	if phase=="warten":
		_phase("ansage",6.0)
	elif phase in ["ansage","pruefen"]:
		anzahl+=1
		if anzahl>FOLGE[runde]:
			_phase("fehler",2.5)
		elif anzahl==FOLGE[runde]:
			phase="pruefen"
			frist=0.70
		_beschriften()

func _phase(neu:String,dauer:float) -> void:
	phase=neu
	frist=dauer
	if phase=="warten":runde=0
	if phase in ["warten","ansage"]:anzahl=0
	bezahlt=phase=="sieg" and Konto.hole_flag(STEMPEL,false)!=true
	if bezahlt:
		Konto.setze_flag(STEMPEL,true)
		Konto.gutschrift(PREIS)
	chor.rufen(FOLGE[runde],phase)
	if phase in ["fehler","sieg"]:_psst()
	_beschriften()

func _beschriften() -> void:
	var taste:="L3" if Gamepad.aktiv else "H"
	_kopf.text="FLIEDERWEG    /    BÜRGERINITIATIVE RUHE JETZT"
	_verlauf.visible=phase=="ansage"
	match phase:
		"warten":
			_text.text=taste+"   Für die Stille hupen"
		"ansage","pruefen":
			_kopf.text="RUHEPROBE    %d / 3      ·      %s    Hupen     %d / %d"%[runde+1,taste,anzahl,FOLGE[runde]]
			_text.text=AUFRUF[runde] if phase=="ansage" else "Und jetzt alle ganz still …"
		"fehler":
			_text.text="Kein Mucks? Wir zählen noch mal." if anzahl==0 else "Verhupt! Die Runde zählt nicht."
		"treffer":
			_text.text=LOB[runde]
		"sieg":
			_kopf.text="RUHEPREIS    /    ANZEIGE WEGEN RUHESTÖRUNG"
			_text.text="75 € Preisgeld. 2 € Bußgeld.  +73 €" if bezahlt else "Zugabe! Die Nachbarn klagen noch."

func _hinweistafel() -> void:
	var ebene:=CanvasLayer.new()
	ebene.layer=4
	add_child(ebene)
	_karte=PanelContainer.new()
	ebene.add_child(_karte)
	_karte.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_karte.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_karte.grow_horizontal=Control.GROW_DIRECTION_BOTH
	_karte.grow_vertical=Control.GROW_DIRECTION_BEGIN
	_karte.offset_left=-217
	_karte.offset_right=217
	_karte.offset_top=-212
	_karte.offset_bottom=-122
	var rand:=StyleBoxFlat.new()
	rand.bg_color=Color("102e35f0")
	rand.border_color=Color("efb752")
	rand.border_width_left=5
	rand.set_content_margin_all(12)
	rand.content_margin_left=20
	rand.content_margin_right=20
	_karte.add_theme_stylebox_override("panel",rand)
	var spalte:=VBoxContainer.new()
	_karte.add_child(spalte)
	_kopf=Label.new()
	_kopf.add_theme_font_size_override("font_size",15)
	_kopf.modulate=Color("ffcc72")
	spalte.add_child(_kopf)
	_text=Label.new()
	_text.add_theme_font_size_override("font_size",22)
	spalte.add_child(_text)
	_verlauf=ProgressBar.new()
	_verlauf.show_percentage=false
	_verlauf.max_value=6.0
	_verlauf.custom_minimum_size=Vector2(0,6)
	_verlauf.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	var balken:=StyleBoxFlat.new()
	balken.bg_color=Color("f1b859")
	_verlauf.add_theme_stylebox_override("fill",balken)
	spalte.add_child(_verlauf)
	_karte.hide()

func _psst() -> void:
	# Drei zeitversetzte Zischlaute aus gefiltertem Rauschen.
	if _laut==null:
		var daten:=PackedByteArray()
		var rng:=RandomNumberGenerator.new()
		rng.seed=1608
		daten.resize(16000*2)
		for j in 3:
			var vorher:=0.0
			for i in 9300:
				var p:float=i/9300.0
				var x:=rng.randf_range(-1.0,1.0)
				var laut:float=(x-vorher)*smoothstep(0.0,0.06,p)*pow(1.0-p,1.3)
				var index:=2*(i+2700*j)
				daten.encode_s16(index,clampi(daten.decode_s16(index)+roundi(laut*8400),-32000,32000))
				vorher=x
		_laut=AudioStreamWAV.new()
		_laut.format=AudioStreamWAV.FORMAT_16_BITS
		_laut.mix_rate=22050
		_laut.data=daten
	var ruf:=AudioStreamPlayer3D.new()
	ruf.stream=_laut
	ruf.unit_size=8.0
	chor.add_child(ruf)
	ruf.position.y=1.6
	ruf.finished.connect(ruf.queue_free)
	ruf.play()
