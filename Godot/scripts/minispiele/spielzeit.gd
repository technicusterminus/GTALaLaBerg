extends RefCounted
## Die Echtzeitfristen der Stadt sollen während einer Partie nicht ablaufen.
static var _seit := -1
static var _auszeit := 0

static func jetzt() -> float:
	return ((_seit if _seit >= 0 else Time.get_ticks_msec()) - _auszeit) / 1000.0

static func anhalten() -> void:
	if _seit < 0: _seit = Time.get_ticks_msec()

static func fortsetzen() -> void:
	if _seit < 0: return
	_auszeit += Time.get_ticks_msec() - _seit
	_seit = -1
