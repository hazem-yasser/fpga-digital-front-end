#!/usr/bin/env python3
"""Compare logic analyzer captures from the two boards with the bit-exact model.

The captures were taken while the design ran on hardware: Signal Tap on the
DE10-Standard and the Vivado ILA on the ZedBoard. Both were taken with the CIC
in bypass, so they cover the resampler, the notch filter and the output stage.
"""
import csv
import sys
from pathlib import Path

import dfe_model as model

BOARDS = Path(__file__).resolve().parent.parent / "boards"
RESAMPLER_MEMORY = 64  # input samples held in the resampler delay line


def read_signaltap(path):
    """Quartus Signal Tap text export, one row per 50 MHz clock."""
    rows, in_table = [], False
    for line in path.read_text().splitlines():
        if line.startswith("Signals->"):
            in_table = True
        elif in_table and len(line.split()) == 12:
            rows.append([int(v) for v in line.split()])

    def pick(data, valid):
        return [r[data] for r in rows if r[valid]]
    return pick(3, 2), pick(6, 5), pick(8, 7), pick(10, 9)


def read_ila(path):
    """Vivado ILA waveform.csv, one row per 50 MHz clock."""
    with open(path) as f:
        rows = list(csv.DictReader(f))

    def pick(data, valid):
        return [int(r[data + "[15:0]"]) for r in rows if r[valid] == "1"]
    return (pick("stimulus_data", "sample_ce"),
            pick("u_dfe/w_resamp_data", "u_dfe/w_resamp_valid"),
            pick("u_dfe/w_notch_data", "u_dfe/w_notch_valid"),
            pick("dfe_data_o", "dfe_valid_o"))


def best_alignment(captured, expected, max_shift=8):
    """Try small shifts (pipeline delay is unknown) and return (matches, compared)."""
    best = (0, 1)
    for shift in range(-max_shift, max_shift + 1):
        a = captured[max(shift, 0):]
        b = expected[max(-shift, 0):]
        n = min(len(a), len(b))
        best = max(best, (sum(p == q for p, q in zip(a, b)), n),
                   key=lambda r: r[0] / r[1])
    return best


def check_resampler(stimulus, resampled):
    upsampled = model.upsample2(stimulus)[2 * RESAMPLER_MEMORY:]
    skip = 2 * RESAMPLER_MEMORY // 3
    return max((best_alignment(resampled[skip:], model.decimate3(upsampled, o))
                for o in range(3)), key=lambda r: r[0] / r[1])


def notch_from_capture(x, y):
    """Run the notch from the filter state implied by its first two captured outputs."""
    s2 = x[0] * model.B2 - y[0] * model.A2
    s1 = x[1] * model.B1 - y[1] * model.A1 + s2
    s2 = x[1] * model.B2 - y[1] * model.A2
    out = []
    for sample in x[2:]:
        y14 = model.wrap(sample * model.B0 + s1, 32) >> 14
        s1 = model.wrap(sample * model.B1 - y14 * model.A1 + s2, 32)
        s2 = model.wrap(sample * model.B2 - y14 * model.A2, 32)
        out.append(model.saturate16(y14))
    return out


def check_notch(resampled, notched):
    best = (0, 1)
    for shift in (0, 1):  # the capture can start between a sample and its result
        x, y = resampled, notched[shift:]
        n = min(len(x), len(y))
        expected = notch_from_capture(x[:n], y[:n])
        result = (sum(p == q for p, q in zip(y[2:n], expected)), n - 2)
        best = max(best, result, key=lambda r: r[0] / r[1])
    return best


def main():
    captures = {
        "DE10-Standard, Signal Tap, 1 MHz tone":
            read_signaltap(BOARDS / "de10_standard/capture/signaltap_1MHz_tone.txt"),
        "ZedBoard, Vivado ILA, 0.2 + 1 + 4 MHz tones":
            read_ila(BOARDS / "zedboard/capture/ila_three_tones.csv"),
    }
    failed = False
    for name, (stimulus, resampled, notched, output) in captures.items():
        print(name)
        for stage, (match, total) in {
            "resampler": check_resampler(stimulus, resampled),
            "notch": check_notch(resampled, notched),
            "output": best_alignment(output, notched),
        }.items():
            ok = match == total and total > 400
            failed |= not ok
            print(f"  {'PASS' if ok else 'FAIL'}  {stage:<10} {match}/{total} samples identical")
    sys.exit(failed)


if __name__ == "__main__":
    main()
