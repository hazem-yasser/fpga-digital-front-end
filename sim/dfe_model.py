"""Bit-exact integer model of the DFE RTL (rtl/dfe_top.sv).

Every function takes and returns lists of signed 16-bit samples. The model
reproduces the truncation, wrapping and saturation of the RTL, so its output
can be compared with the RTL sample by sample.
"""
from pathlib import Path

COEFF_DIR = Path(__file__).resolve().parent.parent / "rtl" / "coeffs"

# Notch coefficients, Q2.14 (rtl/notch_filter.sv)
B0, B1, B2 = 15725, 25443, 15725
A1, A2 = 25443, 15066

CIC_STAGES = 5
CIC_WIDTH = 36
CIC_SHIFT = {2: 5, 4: 10, 8: 15, 16: 20}


def wrap(value, bits):
    """Two's complement wrap to the given width."""
    value &= (1 << bits) - 1
    return value - (1 << bits) if value >> (bits - 1) else value


def saturate16(value):
    return max(-32768, min(32767, value))


def load_coeffs(name):
    words = (COEFF_DIR / name).read_text().split()
    return [wrap(int(w, 16), 16) for w in words]


def upsample2(x, coeffs=None):
    """Polyphase interpolate by 2: 9 MSPS in, 18 MSPS out."""
    c = coeffs or load_coeffs("interp_l2_128.mem")
    taps = len(c) // 2
    history = [0] * taps
    out = []
    for sample in x:
        history = [sample] + history[:-1]
        for phase in (0, 1):
            acc = sum(history[t] * c[2 * t + phase] for t in range(taps))
            out.append(wrap(acc >> 14, 16))
    return out


def decimate3(x, offset=0):
    """Keep one sample in three, scaled by the 0x7FFF pass coefficient."""
    return [wrap((s * 32767) >> 15, 16) for s in x[offset::3]]


def notch(x):
    """2nd-order IIR notch at 2.4 MHz (6 MSPS), Direct Form II transposed."""
    s1 = s2 = 0
    out = []
    for sample in x:
        y = wrap(sample * B0 + s1, 32)
        y14 = y >> 14
        s1 = wrap(sample * B1 - y14 * A1 + s2, 32)
        s2 = wrap(sample * B2 - y14 * A2, 32)
        out.append(saturate16(y14))
    return out


def cic(x, rate):
    """5-stage CIC decimator with pipelined integrators and combs."""
    if rate == 1:
        return list(x)
    integ = [0] * CIC_STAGES
    comb = [0] * CIC_STAGES
    delay = [0] * CIC_STAGES
    out = []
    for n, sample in enumerate(x, start=1):
        integ = [wrap(integ[i] + (sample if i == 0 else integ[i - 1]), CIC_WIDTH)
                 for i in range(CIC_STAGES)]
        if n % rate == 0:
            stage_in = [integ[-1]] + comb[:-1]
            comb = [wrap(stage_in[i] - delay[i], CIC_WIDTH) for i in range(CIC_STAGES)]
            delay = stage_in
            out.append(saturate16(comb[-1] >> CIC_SHIFT[rate]))
    return out


def dfe(x, rate, offset=0):
    return cic(notch(decimate3(upsample2(x), offset)), rate)
