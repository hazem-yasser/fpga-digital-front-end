#!/usr/bin/env python3
"""Compare the RTL with the bit-exact model, then measure the filter response.

Run from the Makefile (`make test`), which builds build/dfe_stream.vvp first.
"""
import math
import random
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import dfe_model as model

BUILD = Path(__file__).resolve().parent.parent / "build"
RATES = (1, 2, 4, 8, 16)
SAMPLES = 1500


def random_input():
    rng = random.Random(47)
    return [rng.randint(-32768, 32767) for _ in range(SAMPLES)]


def tone_input():
    tones = ((0.2, 1), (1.0, 1), (2.4, 1), (4.0, 0.5))
    return [int(sum(a * math.sin(2 * math.pi * f * n / 9) for f, a in tones) * 8191)
            for n in range(SAMPLES)]


def full_scale_input():
    return [32767 if (n // 40) % 2 else -32768 for n in range(SAMPLES)]


def dc_input():
    """Constant large value: the only input that needs all 36 CIC bits at R=16."""
    return [-30000] * SAMPLES


INPUTS = {"random": random_input, "tones": tone_input, "full-scale": full_scale_input,
          "dc": dc_input}


def compare(name, rtl, expected, min_length):
    """The RTL may emit a few start-up samples first, then must match exactly."""
    for startup in range(5):
        if rtl[startup:] == expected[:len(rtl) - startup] and len(rtl) - startup >= min_length:
            return True, f"{name} {len(rtl) - startup}"
    return False, f"{name} MISMATCH"


def run_case(case):
    kind, rate = case
    x = INPUTS[kind]()
    stem = f"{kind}_r{rate}"
    (BUILD / f"{stem}.hex").write_text("\n".join(f"{v & 0xFFFF:04x}" for v in x))
    subprocess.run(["vvp", "-n", "dfe_stream.vvp", f"+IN={stem}.hex", f"+N={len(x)}",
                    f"+RATE={rate}", f"+OUT={stem}.log"],
                   cwd=BUILD, check=True, stdout=subprocess.DEVNULL)
    log = {k: [] for k in "URNO"}
    for line in (BUILD / f"{stem}.log").read_text().splitlines():
        key, value = line.split()
        log[key].append(int(value))
    n6 = SAMPLES * 2 // 3
    results = [
        compare("upsampler", log["U"], model.upsample2(x), 2 * SAMPLES - 5),
        compare("resampler", log["R"], model.decimate3(log["U"]), n6 - 5),
        compare("notch", log["N"], model.notch(log["R"]), n6),
        compare("output", log["O"], model.cic(log["N"], rate), n6 // rate),
    ]
    return kind, rate, all(ok for ok, _ in results), ", ".join(t for _, t in results)


def tone_gain_db(samples, freq, fs, skip, amplitude):
    """Gain of one tone by correlation over a whole number of periods."""
    y = samples[skip:]
    y = y[:len(y) // 300 * 300]
    mean = sum(y) / len(y)
    re = sum((v - mean) * math.cos(2 * math.pi * freq * n / fs) for n, v in enumerate(y))
    im = sum((v - mean) * math.sin(2 * math.pi * freq * n / fs) for n, v in enumerate(y))
    return 20 * math.log10(max(2 * math.hypot(re, im) / len(y), 0.3) / amplitude)


def response(freq):
    """Gain in dB after the resampler and after the notch for one input tone (MHz)."""
    amplitude = 16000
    x = [round(amplitude * math.sin(2 * math.pi * freq * n / 9)) for n in range(2600)]
    resampled = model.decimate3(model.upsample2(x))
    alias = abs((freq + 3) % 6 - 3)  # where the tone lands at 6 MSPS
    return [tone_gain_db(y, alias, 6, 500, amplitude)
            for y in (resampled, model.notch(resampled))]


# input tone in MHz, stage (0 resampler, 1 notch), lower and upper limit in dB
LIMITS = [
    (0.2, 1, -0.1, 0.1), (1.0, 1, -0.1, 0.1), (1.4, 1, -0.1, 0.1), (2.0, 1, -0.1, 0.1),
    (2.4, 0, -0.1, 0.1), (2.4, 1, -200, -60),
    (3.5, 0, -200, -50), (4.0, 0, -200, -50),
]


def main():
    failed = False
    cases = [(kind, rate) for kind in INPUTS for rate in RATES]
    with ProcessPoolExecutor() as pool:
        print("RTL against bit-exact model (samples compared per stage)")
        for kind, rate, ok, text in pool.map(run_case, cases):
            failed |= not ok
            print(f"  {'PASS' if ok else 'FAIL'}  {kind:<10} R={rate:<2}  {text}")
        print("Frequency response")
        gains = pool.map(response, [limit[0] for limit in LIMITS])
        for (freq, stage, low, high), gain in zip(LIMITS, gains):
            ok = low <= gain[stage] <= high
            failed |= not ok
            print(f"  {'PASS' if ok else 'FAIL'}  {freq} MHz after "
                  f"{('resampler', 'notch')[stage]}: {gain[stage]:.2f} dB")
    sys.exit(failed)


if __name__ == "__main__":
    main()
