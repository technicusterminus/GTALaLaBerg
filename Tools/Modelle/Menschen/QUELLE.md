# Menschen

Gebaut mit `Tools/baue_menschen.py` in Blender 5.1 mit MPFB 2.0.18 (MakeHuman Plugin for
Blender, Code GPLv3 - nur als Werkzeug benutzt, nicht im Spiel enthalten).

- Koerper, Haut, Augen, Brauen, Wimpern, Frisuren, Kleidung, Schuhe: **MakeHuman System Assets**,
  CC0 1.0 (makehuman_system_assets_cc0.zip, https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html)
- Bewegungen (`Menschen_Animationen.glb`): **Universal Animation Library (Standard)** von Quaternius,
  CC0 1.0 (https://quaternius.com/packs/universalanimationlibrary.html), uebertragen auf das
  MPFB-Spiel-Rig mit `Tools/uebertrage_animationen.py`.

Neu bauen:

    "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/baue_menschen.py
    "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/uebertrage_animationen.py

## Köpfe für Godot erzeugen

Der Sektorkonverter ruft `Tools/menschenform.py` beim Übertragen nach
`Godot/daten/modelle/Menschen` auf. Das Werkzeug formt die Gesichter und
Frisuren der MPFB-Exporte und unterteilt die Augenkugeln. Die GLB-Dateien
in diesem Quellordner bleiben unverändert.

Nur die Figuren neu erzeugen und die Modellstruktur prüfen (Python mit NumPy,
im Projektverzeichnis, nach dem Abruf der GLB-Dateien mit Git LFS)

    python Tools/menschenform.py
    python Tools/test_menschenform.py

Danach die geänderten GLB-Dateien in Godot importieren. Bei Änderungen am
Blender-Export insbesondere die Namen der Körperteile, die Augenbindung
und die Anordnung der Vertexdaten prüfen.
