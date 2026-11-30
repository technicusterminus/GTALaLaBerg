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
