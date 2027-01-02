# Alle Partikeleffekte neu bauen: Bilder rechnen, Effekte schreiben, umwandeln, als Godot-Ressource ablegen.
#   bash Tools/Effekte/baue.sh ORDNER_MIT_EFFEKSEER_EXE GODOT_CONSOLE_EXE [nur_effekte]
# Effekseer 1.80.5 (MIT): https://github.com/effekseer/Effekseer/releases - Ordner Tool/bin der entpackten Windows-Fassung.
# Alles läuft ohne Fenster. Im Projekt bleiben nur die Bilder und die .res.
set -e
cd "$(dirname "$0")/../.."
E="$1"; G="$2"; Z=Godot/effekte
[ -x "$E/Effekseer.exe" ] && [ -x "$G" ] || { echo "Aufruf: bash Tools/Effekte/baue.sh EFFEKSEER_ORDNER GODOT_EXE [nur_effekte]"; exit 1; }
if [ "$3" != nur_effekte ]; then
  python -X utf8 Tools/Effekte/baue_texturen.py "$Z"
  "$G" --headless --audio-driver Dummy --path Godot --import >/dev/null 2>&1
fi
python -X utf8 Tools/Effekte/baue_effekte.py "$Z"
python -X utf8 Tools/Effekte/wandle.py "$E" "$Z"
"$G" --headless --audio-driver Dummy --path Godot -s "$(pwd -W 2>/dev/null || pwd)/Tools/Effekte/packe.gd" 2>&1 | grep "^EFFEKT\|ERROR"
rm -f "$Z"/*.efkproj "$Z"/*.efkefc
