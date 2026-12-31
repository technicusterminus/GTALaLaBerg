extends CanvasLayer
var _flaeche := Control.new()
var _font := ThemeDB.fallback_font
var tempo := 0
var stufe := 1
var drehzahl := 810
var bremse := false
const KREIDE := Color("fbf6e8")
const GRAU := Color("b8c5c6")
const GELB := Color("f5bd57")
const NACHT := Color("101b21e5")


func _ready() -> void:
	add_child(_flaeche)
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flaeche.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flaeche.draw.connect(_malen)


func anzeigen(kmh: float, gang: int, motor: float, hand: bool) -> void:
	var neu := roundi(kmh)
	var touren := roundi(motor/40.0)*40
	if neu!=tempo or gang!=stufe or hand!=bremse or touren!=drehzahl:
		tempo = neu
		stufe = gang
		bremse = hand
		drehzahl = touren
		_flaeche.queue_redraw()


func _text(p:Vector2,s:String,g:int,col:=KREIDE,breite:float=-1) -> void:
	_flaeche.draw_string(_font,p,s,HORIZONTAL_ALIGNMENT_RIGHT if breite>0 else HORIZONTAL_ALIGNMENT_LEFT,breite,g,col)


func _malen() -> void:
	var rand := _flaeche.size
	var y := rand.y-44
	_flaeche.draw_rect(Rect2(41,y-72,288,76),NACHT)
	_flaeche.draw_rect(Rect2(41,y-72,5,76),GELB)
	_text(Vector2(65,y-43),"L A L A B E R G    /    0 1",15,GELB)
	_text(Vector2(64,y-12),"Westwerk · Werkring",23)
	var x := rand.x-289
	_flaeche.draw_rect(Rect2(x,y-102,248,106),NACHT)
	_text(Vector2(x+19,y-73),"R I E D L    2 6",15,GRAU)
	_text(Vector2(x+12,y-19),str(tempo),54,KREIDE,100)
	_text(Vector2(x+120,y-21),"km/h",18,GRAU)
	_flaeche.draw_rect(Rect2(x+188,y-61,39,43),GELB)
	_text(Vector2(x+192,y-30),"R" if stufe<0 else str(stufe),25,NACHT,23)
	if bremse:
		_text(Vector2(x+124,y-73),"HANDBREMSE",15,GELB)
	for i in 26:
		_flaeche.draw_rect(Rect2(x+20+i*8,y-9,6,4),(GELB if i<22 else Color("ef7654")) if i*250<drehzahl else Color("48545a"))
	if tempo<3:
		var p := Vector2(0.5*rand.x-366,y-31)
		_flaeche.draw_rect(Rect2(p,Vector2(732,35)),NACHT)
		_text(p+Vector2(13,24),"W/S   Gas · Bremse      A/D   Lenken      Leertaste   Handbremse      V   Sicht      R   Zurück",17)
