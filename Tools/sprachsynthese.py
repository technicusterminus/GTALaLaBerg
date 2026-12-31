"""Gemeinsame lokale Spracherzeugung und Ogg-Prüfung beider Stadtfassungen."""
import hashlib
import io
import json

import numpy as np
import soundfile as sf

HZ = 22050
MODELLE = {
    "thorsten_cc0": (
        "3fb6d89734bba7b995e398955722a1aae8ccd237bf64ed67f5256f79300fb62f",
        "d5909431612ff35daa899ed89c26fffa0de037a64559a9e4aecd80c7fddb9c41",
    ),
    "thorsten_emotional": (
        "ac8452dff937ed5f796618f1752f808c725af386962248ad1f15413a4ffb09fc",
        "2f5517a5f92c5b6493851a75179cab8ecd3dd8b20e691a4f7fddfe7299fff9ac",
    ),
}

# Resonanz, mittlere Tonhöhe (Hz), Sprechdauer für wiederkehrende Nebenrollen.
NACHBARN = [
    (1.0, 0, 1.03), (1.13, 172, 1.01), (0.945, 101, 1.065),
    (1.18, 194, 0.99), (1.045, 139, 0.98), (1.09, 157, 1.05),
]


def lade_modell(pfad, name):
    import onnxruntime as ort
    from piper_tts import PiperConfig, PiperVoice

    netz = pfad / f"de_DE-{name}-medium.onnx"
    config = netz.with_suffix(".onnx.json")
    for datei, erwartet in zip((netz, config), MODELLE[name]):
        with datei.open("rb") as f:
            if hashlib.file_digest(f, "sha256").hexdigest() != erwartet:
                raise ValueError(f"Unerwartete Version von {datei.name}. Bitte Quellen prüfen.")
    optionen = ort.SessionOptions()
    optionen.intra_op_num_threads = 3
    return PiperVoice(
        config=PiperConfig.from_dict(json.loads(config.read_text("utf-8"))),
        session=ort.InferenceSession(str(netz), optionen, providers=["CPUExecutionProvider"]),
    )


def spreche(stimmen, text, klang, ton, grenze):
    import parselmouth
    from parselmouth.praat import call
    from piper_tts import SynthesisConfig

    resonanz, hoehe, dauer = klang
    stimme = stimmen["thorsten_emotional" if ton else "thorsten_cc0"]
    aussprache = text.replace("102", "einhundertzwei").replace("’s", "s")
    einstellung = SynthesisConfig(
        speaker_id=stimme.config.speaker_id_map[ton] if ton else None,
        length_scale=dauer, noise_scale=0.52, noise_w_scale=0.33, normalize_audio=False,
    )
    teile = []
    for satz in stimme.synthesize(aussprache, einstellung):
        if teile:
            teile.append(np.zeros(round(HZ * 0.115)))
        teile.append(satz.audio_float_array)
    signal = np.concatenate(teile)
    # Nur die Sprechdauer anpassen. Auch bei langen Sätzen bleibt jedes
    # Wort stehen. Praat verschiebt die Resonanzen getrennt von der Tonhöhe.
    sek = len(signal) / HZ
    faktor = min((grenze - 0.055) / sek, max(1.0, min(1.17, 1.48 / sek)))
    if hoehe or faktor != 1.0:
        quelle = parselmouth.Sound(signal, sampling_frequency=HZ)
        signal = call(quelle, "Change gender", 70, 330, resonanz, hoehe, 1.0, faktor).values[0]
    signal = signal - signal.mean()
    # Gleiche Gesprächslautstärke, Reserven für dicht beieinander stehende
    # Personen. Kurze weiche Ränder verhindern Knacken beim Sprecherwechsel.
    signal = 0.83 * np.tanh(signal * (0.135 / max(signal.std(), 0.001)))
    rampe = np.linspace(0, 1, round(HZ * 0.005))
    signal[:len(rampe)] *= rampe
    signal[-len(rampe):] *= rampe[::-1]
    ziel = io.BytesIO()
    sf.write(ziel, np.pad(signal, (220, 660)), HZ, format="OGG", subtype="VORBIS")
    return ziel.getvalue()


def pruefe(daten, grenze, text):
    with sf.SoundFile(io.BytesIO(daten)) as datei:
        if (datei.subtype, datei.channels, datei.samplerate) != ("VORBIS", 1, HZ):
            raise ValueError(f"Falsches Format für {text}")
        signal = datei.read()
    dauer = len(signal) / HZ
    if not (0.8 <= dauer <= grenze and 0.055 < signal.std() < 0.16 and np.max(np.abs(signal)) < 1):
        raise ValueError(f"Ungültige Aufnahme für {text} ({dauer:.3f} s, Spitze {np.max(np.abs(signal)):.3f})")
    return dauer
