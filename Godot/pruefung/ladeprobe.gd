extends SceneTree
## Skripte mit den Autoloads dieses Projekts prüfen, bevor die Stadt sie einbindet.
func _initialize() -> void:
	_pruefen.call_deferred()

func _pruefen() -> void:
	var argumente := OS.get_cmdline_user_args()
	if not ("--testkonto" in argumente and "--kein-mausfang" in argumente):
		quit(1)
		return
	var anzahl := 0
	for arg in argumente:
		if not arg.begins_with("--pruefen="): continue
		var pfad := arg.trim_prefix("--pruefen=")
		if not (pfad.begins_with("res://") and pfad.ends_with(".gd") and not pfad.contains("..")):
			quit(1)
			return
		var skript = load(pfad)
		if not skript is GDScript or not skript.can_instantiate():
			print("LADEPROBE ok=false ",pfad)
			quit(1)
			return
		print("LADEPROBE ok=true ",pfad)
		anzahl += 1
	quit(0 if anzahl > 0 else 1)
