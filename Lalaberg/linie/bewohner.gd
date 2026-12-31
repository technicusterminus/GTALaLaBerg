extends RefCounted
## Die Route gehört zur Person. Eine Minute Stadtzeit entspricht draußen
## einer Sekunde Fußweg. Die Tagespläne werden erst im eigenen Viertel gebaut.
const VORNAMEN:=["Resi","Lenz","Fini","Emil","Anni","Rudi","Mira","Gustl","Ada","Xaver","Feli","Kurt",
	"Hedi","Veit","Nelli","Willi","Loni","Karl","Vroni","Franz","Rike","Max","Else","Hannes",
	"Rosi","Theo","Paula","Quirin","Ida","Sepp","Greta","Otto","Lisl","Felix","Hanni","Lorenz",
	"Sissi","Ferdl","Rita","Anderl","Lotte","Korbi","Jule","Niko","Eva","Valle","Klara","Edi"]
const ARBEIT:={
	"Moosrain":["Kantine","Blumenstand","Briefdienst","Hausmeisterei"],
	"Westwerk":["Gleisbau","Fahrkarten","Gepäckdienst","Stellwerk"],
	"Torberg":["Obststand","Backstube","Marktaufsicht","Stadttor"],
	"Auen":["Hofladen","Gärtnerei","Weide","Molkerei"],
	"Eisenried":["Dorfladen","Landpost","Hausbesuche","Pflegedienst"],
	"Schichttor":["Gießerei","Lohnausgabe","Werkstatt","Nachtwache"]
}
const DAHEIM:=0
const DIENST:=1
const PAUSE:=2
const BESORGUNG:=3
const FEIERABEND:=4
const ZIELE:=["Heimweg","Arbeitsweg","Auf dem Weg zur Pause","Besorgung","Feierabendrunde"]
const RAST:=["Zu Hause","Im Dienst","Brotzeit","Einkauf","Feierabend"]
var nr:int
var name:String
var ort:String
var beruf:String
var variante:int
var laenge:float
var bild:int
var wartet_bis:=0.0
var verzug:=0.0
var treffen:=0
var richtung:=1.0
var anteil:=0.0
var tempo:=0.0
var restweg:=0.0
var geste:=0
var ziel:=0
var _zeiten:=PackedFloat32Array()
var _orte:=PackedFloat32Array()
var _zwecke:=PackedInt32Array()
var _aufstehen:float
var _spiegeln:bool
var _schlaf:float
var _zielorte:PackedFloat32Array
var _gang:float
var _takt:float

func _init(id:int,p:Vector3,meter:float) -> void:
	nr=id
	laenge=meter
	ort="Moosrain"
	if p.z< -4920: ort="Schichttor"
	elif p.z< -4380: ort="Eisenried"
	elif p.z< -406: ort="Auen"
	elif p.x< -1500: ort="Torberg"
	elif p.x< -700: ort="Westwerk"
	name=VORNAMEN[(id*17+7)%VORNAMEN.size()]
	# Gleichnamige im selben Block sind durch Initiale und Beruf unterscheidbar.
	name+=" "+String.chr(65+(id/VORNAMEN.size()+id*11)%26)+"."
	variante=(id*7+id/9)%4
	beruf=ARBEIT[ort][variante]
	bild=(id*47+id/8*13)%1144
	_spiegeln=(id%2)==1
	_aufstehen=[265,302,323,1035][variante]+((id*23)%65)
	_schlaf=[1010,1030,1070,747][variante]+(id*31)%45
	_gang=1.17+float(id*17%39)*0.01
	_takt=0.82+float(id*13%36)*0.01
	_zielorte=PackedFloat32Array([0.025,0.98,0.35+0.01*(id%19),0.66+0.01*(id%21),0.185+0.01*(id%15)])

func wach(minute:float) -> bool:
	return fposmod(minute-verzug-_aufstehen,1440.0)<_schlaf

func taetigkeit() -> String:
	return ZIELE[ziel] if tempo>0.0 else RAST[ziel]

func _punkt(t:float,f:float,aufgabe:int) -> void:
	_zeiten.append(t)
	_orte.append(1.0-f if _spiegeln else f)
	_zwecke.append(aufgabe)

func _planen() -> void:
	# Bis zum Mittag unterschiedliche Schichten, anschließend Brotzeit,
	# Besorgungen und Heimweg. Alle Wege liegen auf demselben sicheren Gehstreifen.
	var folgen:Array=[
		[DIENST,BESORGUNG,DIENST,PAUSE,DIENST,FEIERABEND],
		[BESORGUNG,DIENST,PAUSE,DIENST,BESORGUNG,FEIERABEND],
		[PAUSE,DIENST,BESORGUNG,DIENST,PAUSE,BESORGUNG],
		[DIENST,PAUSE,DIENST,FEIERABEND,BESORGUNG,DIENST]]
	var t:=0.0
	var f:=0.025
	_punkt(t,f,DAHEIM)
	var k:=0
	while t<_schlaf:
		var zweck:int=folgen[variante][k%6]
		if t>_schlaf-145: zweck=FEIERABEND if k%2==0 else BESORGUNG
		elif t>495 and variante!=3 and k%3==1: zweck=PAUSE
		if _zielorte[zweck]==f: zweck=DIENST if zweck!=DIENST else PAUSE
		var neu:float=_zielorte[zweck]
		var dauer:=absf(neu-f)*laenge/(_gang*(1.12 if zweck==DIENST else 0.94))
		var rast:float=[0,5,14,7,10][zweck]*_takt+((nr+k*5)%6)
		if t+dauer+rast+neu*laenge/_gang>_schlaf: break
		t+=dauer
		_punkt(t,neu,zweck)
		t+=rast
		_punkt(t,neu,zweck)
		f=neu
		k+=1
	var heim:=absf(f-0.025)*laenge/_gang
	if t<_schlaf-heim: _punkt(_schlaf-heim,f,_zwecke[-1])
	_punkt(_schlaf,0.025,DAHEIM)

func aktualisiere(minute:float) -> void:
	if _zeiten.is_empty(): _planen()
	var t:=minf(_schlaf,fposmod(minute-verzug-_aufstehen,1440.0))
	var j:=clampi(_zeiten.bsearch(t),1,_zeiten.size()-1)
	var dauer:=maxf(0.001,_zeiten[j]-_zeiten[j-1])
	var delta:=_orte[j]-_orte[j-1]
	anteil=lerpf(_orte[j-1],_orte[j],clampf((t-_zeiten[j-1])/dauer,0,1))
	ziel=_zwecke[j]
	tempo=absf(delta)*laenge/dauer
	restweg=absf(_orte[j]-anteil)*laenge
	geste=0
	if tempo>0:
		richtung=signf(delta)
	else:
		richtung=signf(_orte[j-1]-_orte[maxi(0,j-2)])
		if richtung==0: richtung=1
		var seit:=t-_zeiten[j-1]
		if ziel==PAUSE: geste=5
		elif ziel==BESORGUNG: geste=5 if seit<5.0 else 0
		elif ziel==DIENST: geste=2 if seit<3.6 else 0
		else: geste=1 if seit<1.6 else 0
