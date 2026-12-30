extends SceneTree
# Sammelt alle Saetze, die Passanten sagen koennen, aus den Konstanten der Skripte
# (Dialoge, Sprueche) fuer Tools/erzeuge_passantensprache.py:
#   godot --headless --path Godot -s res://werkzeuge/sammle_saetze.gd -- <ziel.json>

var gefunden := {}
func _sammle(wert, quelle: String) -> void:
	if wert is String:
		var s: String = wert
		if s.length() >= 2 and s.length() <= 140 and not s.begins_with("#") and not s.begins_with("res://") \
				and (s.contains(" ") or s.ends_with("!") or s.ends_with("?") or s.ends_with(".") or s.ends_with("…")):
			gefunden[s] = quelle
	elif wert is Array:
		for x in wert: _sammle(x, quelle)
	elif wert is Dictionary:
		for k in wert: _sammle(wert[k], quelle)
func _init() -> void:
	var re := RegEx.create_from_string("GESPRAECH|SPRUECH|DIALOG|THEMEN|SZENEN|PLAUSCH|ZUSATZ|ANTWORT|SAETZE|RUFE")
	for n in DirAccess.get_files_at("res://scripts"):
		if not n.ends_with(".gd"): continue
		var sk = load("res://scripts/" + n)
		if sk == null: continue
		var m: Dictionary = sk.get_script_constant_map()
		for k in m:
			if re.search(k) != null:
				_sammle(m[k], n.get_basename() + "." + k)
	# Dazu Saetze, die direkt im Code stehen: begegne(x, "...", ...) und sage("...", ...).
	var wort := RegEx.create_from_string("(?:begegne\\([^,]+,\\s*|sage\\()\"([^\"]+)\"")
	for n in DirAccess.get_files_at("res://scripts"):
		if n.ends_with(".gd"):
			for m in wort.search_all(FileAccess.get_file_as_string("res://scripts/" + n)):
				_sammle(m.get_string(1), n.get_basename() + ".code")
	var aus := []
	for s in gefunden: aus.append({"text": s, "quelle": gefunden[s]})
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(aus, " "))
	print("SAETZE ", aus.size())
	quit()
