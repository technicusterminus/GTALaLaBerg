extends Node
## Weckt in jedem Physiktakt nur die fernen Gehenden, deren Schritt fällig ist (passant.gd, _ruhe).


func _physics_process(delta: float) -> void:
	Passant._uhr += 1
	var nr := Passant._uhr % 48
	var fach: Array = Passant._faecher.get(nr, [])
	if fach.is_empty():
		return
	Passant._faecher[nr] = []
	for p: Variant in fach:
		if is_instance_valid(p):
			p._wecke(delta)
