"""Render the original campaign score with FluidR3 orchestral instruments.

Run with Python, numpy, scipy, tinysoundfont, and ffmpeg installed:
  python tools/compose_journeys.py /path/to/FluidR3_GM.sf2
The SoundFont is a build input, not a game dependency. Its license is in docs/licenses.
"""
import argparse
import math
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from scipy.signal import lfilter
import tinysoundfont

RATE = 44100
BEAT = 0.625  # Eight bars at 96 BPM give every passage twenty seconds.
ROOT = Path(__file__).resolve().parents[1]
SCORES = [
    ("amber-ring", 50, [0, 2, 4, 5, 7, 9, 11], [0, 3, 4, 0, 5, 3, 4, 0], [0, 2, 4, 3, 2, 1, 4, 0], 60),
    ("iron-court", 50, [0, 2, 3, 5, 7, 8, 10], [0, 0, 5, 3, 0, 5, 4, 0], [0, 4, 3, 2, 1, 0, 6, 4], 60),
    ("glass-crucible", 52, [0, 2, 3, 6, 7, 9, 10], [0, 3, 5, 0, 2, 5, 4, 0], [0, 1, 4, 5, 3, 2, 6, 4], 73),
    ("suncrest-bastion", 53, [0, 2, 4, 5, 7, 9, 11], [0, 4, 5, 3, 0, 3, 4, 0], [0, 2, 4, 6, 5, 4, 2, 0], 60),
    ("crimson-reliquary", 48, [0, 1, 3, 5, 7, 8, 10], [0, 1, 5, 0, 3, 1, 4, 0], [0, 1, 4, 3, 1, 0, 6, 0], 61),
    ("hollowroot-vault", 50, [0, 2, 3, 5, 7, 9, 10], [0, 3, 5, 0, 3, 5, 4, 0], [4, 2, 1, 0, 6, 4, 1, 0], 68),
    ("ending", 50, [0, 2, 4, 5, 7, 9, 11], [0, 3, 5, 4, 0, 3, 4, 0], [0, 2, 4, 6, 4, 5, 2, 0], 60),
]


def compose(spec, part):
    name, root, scale, harmony, melody, lead = spec
    events = []

    def pitch(degree):
        octave, degree = divmod(degree, 7)
        return root + scale[degree] + 12 * octave

    def note(beat, length, channel, key, velocity):
        events.append((round(beat * BEAT * RATE), True, channel, key, velocity))
        events.append((round((beat + length) * BEAT * RATE), False, channel, key, 0))

    # Strings, cellos, horn/woodwind melody, harp, choir, timpani, glockenspiel.
    programs = [48, 42, lead, 46, 52, 47, 9]
    intensity = [0.80, 1.0, 0.88][part]
    for bar, chord in enumerate(harmony):
        beat = bar * 4
        swell = 0.78 + 0.22 * math.sin((bar + 1) / 9 * math.pi)
        for degree in [chord, chord + 2, chord + 4]:
            note(beat, 3.85, 0, pitch(degree), round(52 * swell * intensity))
            if part == 2 or name in ["suncrest-bastion", "ending"]:
                note(beat, 3.8, 4, pitch(degree) + 12, round(30 * swell))
        note(beat, 3.7, 1, pitch(chord) - 12, 58)
        # A recurring rising phrase connects all journeys; orchestration and harmony differ.
        for step in range(8):
            arp = [0, 2, 4, 7, 4, 2, 4, 2][step]
            note(beat + step * .5, .65, 3, pitch(chord + arp) + 12, 37 + (step % 3) * 5)
        degree = melody[(bar + part * 2) % len(melody)]
        note(beat + .10, 1.6, 2, pitch(degree) + 12, round(67 * swell))
        note(beat + 2, 1.8, 2, pitch(degree + (1 if bar % 2 == 0 else -1)) + 12, round(58 * swell))
        if name in ["glass-crucible", "hollowroot-vault", "suncrest-bastion"]:
            note(beat + 1, 1.0, 6, pitch(chord + 4) + 24, 33)
        if name != "hollowroot-vault" or part == 1:
            note(beat, .8, 5, pitch(chord) - 12, round(65 * intensity))
            note(beat + 2.5, .45, 5, pitch(chord + 4) - 12, 38)
        if part == 1:
            for hit in [0, 1.5, 2, 3.5]:
                note(beat + hit, .18, 9, 36 if hit in [0, 2] else 38, 45 if hit in [0, 2] else 28)
        if bar in [0, 4]:
            note(beat, 1.5, 9, 49, 40)
    return sorted(events), programs


# The towns follow the local arena's bass, pulse and melodic intervals.
# Each gets a new tune with a quieter middle strain and a varied return.
# Root, tempo, metre, lead, accompaniment, answering voice, bass degrees, tune.
TOWNS = {
    # E pedal and descending fifth-to-second call over the watch's march.
    "iron-court": (52, 78, 4, 60, 45, 70, [0, 0, 5, 0, 0, 2, 3, 4], [4, 1, 4, 2, 5, 3, 2, 1]),
    # F minor, two groups of three. Harp and celesta trade the glassworkers' call.
    "glass-crucible": (53, 86, 3, 11, 46, 8, [0, 5, 2, 3, 0, 2, 6, 4], [0, 2, 4, 5, 4, 7, 6, 1]),
    # The Dawn Gate's D minor, B-flat, G minor and A cadence in triple time.
    "suncrest-bastion": (50, 89, 3, 73, 46, 52, [0, 5, 3, 4, 0, 6, 5, 4], [4, 2, 0, 3, 1, 2, 7, 4]),
    # The Reliquary's E, C, D, B descent at half the fighting pace.
    "crimson-reliquary": (52, 88, 4, 69, 24, 42, [0, 5, 6, 4, 0, 5, 6, 4], [4, 1, 2, 4, 0, 5, 3, 1]),
    # Hollowroot's low D and A, with the high B-flat answered from across the water.
    "hollowroot-vault": (50, 58, 3, 75, 45, 12, [0, 4, 5, 0, 3, 0, 5, 4], [0, 2, 5, 4, 7, 3, 2, 1]),
}


def compose_town(name):
    root, bpm, meter, lead, pluck, colour, harmony, tune = TOWNS[name]
    beat = RATE * 60 / bpm
    events = []

    def play(at, length, channel, degree, velocity, raise_seventh=False):
        octave, step = divmod(degree, 7)
        key = root + 12 * octave + [0, 2, 3, 5, 7, 8, 10][step]
        if raise_seventh and step == 6:
            key += 1
        events.append((round(at * beat), True, channel, key, velocity))
        events.append((round((at + length) * beat), False, channel, key, 0))

    for bar in range(24):
        phrase, i = divmod(bar, 8)
        at = bar * meter
        chord = harmony[i] if phrase != 1 else harmony[(i + 4) % 8]
        cadence = chord == 4 and i in (3, 7)
        # Hold common tones close together above the walking bass.
        for degree in (chord, chord + 2, chord + 4):
            play(at, meter - .08, 0, degree if degree <= 6 else degree - 7, 35 + i % 4, cadence)
        bass = 0 if name == "iron-court" and i < 7 else chord
        play(at, meter * .83, 1, bass - 7, 53)
        melody = tune[i] if phrase != 1 else tune[7 - i] - 2
        if i != 7:
            play(at + .04, 1.4 if i % 2 else 1.85, 2, melody + 7, 55 + i % 3 * 3, cadence)
            if i % 2 or phrase == 2:
                play(at + 1.95, .82, 2, 7 + tune[(i + 1) % 8], 46, cadence)
        if name == "iron-court":
            for off in (0, 1.5, 2, 3):
                play(at + off, .42, 3, 0 if not off else chord + 4, 53)
            if i in (0, 4):
                play(at, 1.9, 4, 4 if i else 0, 43)
            play(at, .7, 5, -7, 42)
            play(at + 2.5, .35, 5, -3, 30)
        elif name == "glass-crucible":
            for j, step in enumerate((0, 4, 7, 9, 7, 4)):
                play(at + j / 2, .46, 3, chord + step, 47 - j, cadence)
            play(at + 1.5, .8, 4, chord + 11, 33)
        elif name == "suncrest-bastion":
            for j, step in enumerate((0, 2, 4, 7)):
                play(at + j * .38, 1.3, 3, chord + step, 56 - j * 3, cadence)
            if phrase:
                play(at, 2.95, 4, chord + 4, 38)
            if i in (2, 6):
                play(at + 1, 1.85, 6, 7, 38)
        elif name == "crimson-reliquary":
            for j, step in enumerate((0, 4, 2, 7, 4, 2)):
                play(at + (0, .5, 1.5, 2, 2.5, 3.5)[j], .49, 3, chord + step, 59 - j * 2, cadence)
            play(at + 2, 1.9, 4, chord, 41)
            for off in (0, 1.5, 3):
                play(at + off, .38, 5, -7 if off == 0 else -3, 54 if off == 0 else 35)
        else:
            for j in range(3):
                play(at + j + .12, .5, 3, chord + (0, 4, 7)[j], 37)
            if i % 2 == 0:
                play(at + 1.5, 1.2, 4, 11 + chord, 40)
            if phrase != 1:
                play(at, 2.85, 6, -3, 27)
    return sorted(events), [49, 42, lead, pluck, colour, 47, 60], round(24 * meter * beat)


def render_track(synth, font, destination, events, programs, frames, loop=False):
    synth.sounds_off()
    for channel, program in enumerate(programs):
        synth.program_select(channel, font, 0, program)
        synth.control_change(channel, 10, [35, 57, 76, 92, 64, 48, 81][channel])
    synth.program_select(9, font, 128, 0, is_drums=True)
    chunks = []
    cursor = 0
    for frame, on, channel, key, velocity in events:
        if frame > cursor:
            chunks.append(np.frombuffer(synth.generate(frame - cursor), dtype=np.float32).copy().reshape(-1, 2))
            cursor = frame
        if on:
            synth.noteon(channel, key, velocity)
        else:
            synth.noteoff(channel, key)
    end = frames + (2 * RATE if loop else 0)
    if cursor < end:
        chunks.append(np.frombuffer(synth.generate(end - cursor), dtype=np.float32).copy().reshape(-1, 2))
    dry = np.concatenate(chunks)[:end]
    # Modest stereo hall reflections, preserving the melody's attack and reading space.
    wet = np.zeros_like(dry)
    for delay, gain in [(0.079, .19), (.137, .15), (.211, .11), (.337, .08), (.491, .045)]:
        offset = round(delay * RATE)
        wet[offset:] += dry[:-offset, ::-1] * gain
    mix = dry + lfilter([.18], [1, -.82], wet, axis=0)
    if loop:
        # Fold the final decay over the start so the town can play continuously.
        mix[:2 * RATE] += mix[frames:]
        mix = mix[:frames]
        mix *= min(.082 / np.sqrt(np.mean(mix**2)), .79 / np.max(np.abs(mix)))
    else:
        mix *= .78 / max(.01, np.max(np.abs(mix)))
        ramp = round(.6 * RATE)
        mix[:ramp] *= np.linspace(0, 1, ramp)[:, None]
        mix[-RATE:] *= np.linspace(1, 0, RATE)[:, None]
    with tempfile.TemporaryDirectory(prefix="cinder-score-") as tmp:
        raw = Path(tmp) / "mix.f32"
        mix.astype("<f4").tofile(raw)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", str(raw),
                        "-c:a", "libvorbis", "-q:a", "5", str(destination)], check=True)


def render(soundfont, towns_only):
    synth = tinysoundfont.Synth(gain=-9, samplerate=RATE)
    font = synth.sfload(str(soundfont))
    for spec in SCORES:
        name = spec[0]
        if name in TOWNS:
            dest = ROOT / "content" / "arenas" / name / "town" / "theme.ogg"
            render_track(synth, font, dest, *compose_town(name), loop=True)
            print(f"Rendered {name} town", flush=True)
        if not towns_only:
            for part in range(3):
                dest = ROOT / "content" / "journeys" / name / f"part-{part+1}.ogg"
                render_track(synth, font, dest, *compose(spec, part), 21 * RATE)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("soundfont", type=Path)
    parser.add_argument("--towns-only", action="store_true")
    args = parser.parse_args()
    render(args.soundfont, args.towns_only)
