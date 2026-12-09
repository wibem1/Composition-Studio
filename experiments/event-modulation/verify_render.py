"""Measure the actual gain of the native JSFX render at three points."""
import sys
import wave

with wave.open(sys.argv[1], "rb") as audio:
    width = audio.getsampwidth()
    assert width in (2, 3, 4) and audio.getnchannels() == 2
    assert audio.getframerate() == 48000

    def amplitude_at(time):
        audio.setpos(round(time * audio.getframerate()))
        samples = audio.readframes(128)
        left = [
            int.from_bytes(samples[i:i + width], "little", signed=True)
            for i in range(0, len(samples), width * 2)
        ]
        return sum(left) / (len(left) * (1 << (8 * width - 1)))

    start, peak, end = map(amplitude_at, (.125, .45, 1.375))
    assert abs(start - .25) < .02 and abs(end - .25) < .02, (start, peak, end)
    assert abs(peak - (.25 + .3 * 100 / 127)) < .04, (start, peak, end)
    print(f"Native FX render verified: baseline {start:.4f}, peak {peak:.4f}, baseline {end:.4f}")
