"""Check that the native renders contain signal and measure changes for fixed MIDI."""
import math
import sys
import wave
from pathlib import Path


def measure(path):
    with wave.open(str(path), "rb") as wav:
        rate, channels, width = wav.getframerate(), wav.getnchannels(), wav.getsampwidth()
        assert (rate, channels, width) == (48000, 2, 3), (path, rate, channels, width)
        wav.setpos(int(.55 * rate))
        data = wav.readframes(int(.8 * rate))
    assert len(data) == int(.8 * rate) * channels * width, path
    scale = 2 ** (8 * width - 1)
    samples = [int.from_bytes(data[i:i + width], "little", signed=True) / scale
               for i in range(0, len(data), width * channels)]
    rms = math.sqrt(sum(x * x for x in samples) / len(samples))
    derivative_rms = math.sqrt(sum((a - b) ** 2 for a, b in zip(samples, samples[1:]))
                               / (len(samples) - 1))
    brightness = derivative_rms / rms if rms else 0
    return rms, brightness


def compare(root, stem, low, high):
    a = measure(root / f"{stem}-{low}.wav")
    b = measure(root / f"{stem}-{high}.wav")
    print(f"{stem} {low}: rms={a[0]:.6f} brightness={a[1]:.6f}; "
          f"{high}: rms={b[0]:.6f} brightness={b[1]:.6f}")
    assert max(a[0], b[0]) > .0001, f"{stem} produced silence"
    return abs(a[1] - b[1]) > .003 or abs(a[0] - b[0]) > .003


root = Path(sys.argv[1])
if len(sys.argv)>2 and sys.argv[2]=="linked":
    for instrument in ("Bazille", "Surge-XT", "ReaSynth"):
        assert compare(root,instrument+"-linked","base","modulated"), instrument+" linked render is unchanged"
    raise SystemExit(0)

for instrument in ("bazille-vst3", "surge-vst3", "reasynth"):
    changed = compare(root, instrument + "-direct", 1, 3)
    if instrument != "reasynth":
        compare(root, instrument + "-comparison", 1, 2)
    print(f"{instrument}: target acoustic effect {'measured' if changed else 'unconfirmed'}")
