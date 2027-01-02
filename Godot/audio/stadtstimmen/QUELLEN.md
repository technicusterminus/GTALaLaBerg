# Stimmen für die klassische Stadt

Die Gespräche stammen aus den Passantenskripten im Ordner `Godot/scripts`.
Erfasst sind `hauptplatz_leben`, `brueckenleben`, `frieda_weber`, `klinikleben`,
`nachbarn`, `stadtalltag`, `tagesweg` und `reaktionen`. Für die
gesprochenen Dialoge wurden zwei deutsche Piper-Modelle desselben Sprechers
verwendet. Stimmen der Rollen unterscheiden sich durch Sprechtempo,
Grundton, Resonanz und zum Teil die emotionale Färbung. Es handelt sich
um synthetische Stimmen.

- [Piper-Thorsten-CC0 von Thorsten Müller](https://huggingface.co/Thorsten-Voice/Piper-Thorsten-CC0/tree/f452178c9105bdcbd662c219756dc3a177b4f6d5/onnx).
  Modell und Aufnahmen stehen unter [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
- [Thorsten Emotional aus dem Piper-Projekt](https://huggingface.co/rhasspy/piper-voices/tree/8d2c956a41f53fda9e69322732b123196795ab29/de/de_DE/thorsten_emotional/medium).
  Die [Modellkarte](https://huggingface.co/rhasspy/piper-voices/blob/8d2c956a41f53fda9e69322732b123196795ab29/de/de_DE/thorsten_emotional/medium/MODEL_CARD)
  nennt die [deutschen Aufnahmen](https://github.com/thorstenMueller/Thorsten-Voice)
  und die flämische Trainingsbasis `rdh`, jeweils unter CC0.

## Abgleich und Neuerzeugung

Die Dialoge liegen direkt im Spielordner. Die Werkzeuge und
Trainingsmodelle werden weder mitgeliefert noch beim Spielen benötigt.

Zum Abgleich der vorhandenen Dateien im Projektordner genügt Python 3.11
mit NumPy und SoundFile sowie das gemeinsame Modul `Tools/sprachsynthese.py`. Der Test spielt keinen Ton ab.

```console
python Tools/baue_stadtstimmen.py --pruefen
```

Zum Neuerzeugen in einer separaten Python-Umgebung aus beiden oben
verlinkten Modellordnern jeweils die Datei mit der Endung `.onnx` und
die zugehörige `.onnx.json` in einen gemeinsamen externen Ordner legen.
Der Generator prüft die Dateiversionen vor der Verarbeitung und ersetzt
die Aufnahmen erst nach dem vollständigen Dekodiertest.

```console
python -m pip install piper-tts==1.9.3 praat-parselmouth==0.4.7 soundfile==0.14.0 numpy==2.4.6 onnxruntime==1.32.0
python Tools/baue_stadtstimmen.py --modelle PFAD_ZUM_MODELLORDNER
```

Die Dateien sind mono mit 22.050 Hz in Ogg Vorbis kodiert. `katalog.json`
ordnet jedem unveränderten Bildschirmtext die zugehörige Aufnahme zu.
Bei benannten Nachbarn enthält der Schlüssel den Namen, gesprochen wird nur
der Satz hinter dem Punkttrenner. Die Synthese kann bei einem neuen Durchlauf geringfügig anders klingen.
