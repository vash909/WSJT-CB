"""Offline noisy FT8 audio round-trip test for 9-character CB callsigns."""
from array import array
from pathlib import Path
import math
import random
import re
import subprocess
import sys
import tempfile
import wave

jt9, sim = sys.argv[1], sys.argv[2]

cases = [
    ("CQ 205PAT101", 1000),
    ("CQ 205PAT102", 1200),
    ("CQ 14PAT101", 1400),
    ("CQ 1ABC123", 1600),
    ("CQ D44AG", 1800),
    ("<205PAT101> 205PAT102", 1500),
    ("<205PAT101> <205PAT102> -07", 1500),
    ("<205PAT101> <205PAT102> R-07", 1500),
    ("<205PAT101> 205PAT102 RR73", 1500),
    ("<205PAT101> 205PAT102 73", 1500),
    ("<205PAT101> D44AG -07", 1700),
]

with tempfile.TemporaryDirectory(prefix="wsjtcb-9char-") as d:
    root = Path(d)
    files = []
    expected = {}
    for i, (msg, freq) in enumerate(cases):
        subprocess.run([sim, msg, str(freq), "0", "0", "0", "1", "99"],
                       cwd=root, check=True, capture_output=True)
        with wave.open(str(root / "000000_000001.wav"), "rb") as w:
            params = w.getparams()
            samples = array("h", w.readframes(w.getnframes()))
        rng = random.Random(2050 + i)
        amp = math.sqrt(2 * 2500 / 6000) * 10 ** (-12 / 20)
        samples = array("h", (round(1000 * (amp * x / 32767 + rng.gauss(0, 1)))
                              for x in samples))
        stamp = f"13{i // 4:02}{15 * (i % 4):02}"
        target = root / f"260101_{stamp}.wav"
        with wave.open(str(target), "wb") as w:
            w.setparams(params)
            w.writeframes(samples.tobytes())
        files.append(str(target))
        expected[stamp] = (msg, freq)

    out = subprocess.run(
        [jt9, "-8", "-M", "-N", "4", "-C", "2",
         "-c", "205PAT101", "-x", "205PAT102", "-Q", "3", *files],
        cwd=root, check=True, text=True, capture_output=True
    ).stdout
    print("=== 9-CHAR FT8 AUDIO DECODE OUTPUT (SNR -12 dB) ===")
    print(out)

    found = {}
    for line in out.splitlines():
        m = re.match(r"^(\d{6})\s+(-?\d+)\s+(-?[\d.]+)\s+(\d+) ~  (.*)$", line)
        if m:
            stamp, snr, dt, freq, msg = m.groups()
            found[stamp] = msg[:43].strip()

    missing = []
    for stamp, (want, _) in expected.items():
        got = found.get(stamp)
        if got != want:
            missing.append((stamp, want, got))

    if missing:
        print("MISMATCHES:", missing)
        sys.exit(1)
    print(f"PASS: all {len(expected)}/{len(expected)} 9-char CB & interop FT8 audio signals decoded accurately!")
