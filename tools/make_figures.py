#!/usr/bin/env python3
"""Draw the README figures from the bit-exact model and the ZedBoard capture."""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "sim"))
import dfe_model as model  # noqa: E402
from check_capture import read_ila  # noqa: E402

OUT = ROOT / "docs" / "images"
BLUE, ORANGE, AQUA, YELLOW = "#257de0", "#f47230", "#00b894", "#f2a600"
INK, MUTED, GRID = "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({
    "font.size": 11, "text.color": INK, "axes.labelcolor": MUTED,
    "xtick.color": MUTED, "ytick.color": MUTED, "axes.edgecolor": GRID,
    "axes.grid": True, "grid.color": GRID, "axes.axisbelow": True,
    "axes.spines.top": False, "axes.spines.right": False,
    "axes.titlelocation": "left", "axes.titlesize": 12, "figure.facecolor": "white",
})


def gain_db(samples, freq, fs, skip, amplitude):
    y = np.array(samples[skip:], float)
    n = np.arange(len(y))
    basis = np.column_stack([np.sin(2 * np.pi * freq * n / fs),
                             np.cos(2 * np.pi * freq * n / fs), np.ones(len(y))])
    c = np.linalg.lstsq(basis, y, rcond=None)[0]
    return 20 * np.log10(max(np.hypot(c[0], c[1]), 0.3) / amplitude)


def sweep_point(freq):
    amplitude = 16000
    x = [round(amplitude * np.sin(2 * np.pi * freq * n / 9)) for n in range(2600)]
    resampled = model.decimate3(model.upsample2(x))
    alias = abs((freq + 3) % 6 - 3)
    return (gain_db(resampled, alias, 6, 400, amplitude),
            gain_db(model.notch(resampled), alias, 6, 400, amplitude))


def cic_gain(freq, rate):
    """Ideal 5-stage CIC response at 6 MSPS; the RTL implements this filter."""
    f = np.maximum(freq, 1e-6) / 6
    h = np.abs(np.sin(np.pi * f * rate) / (rate * np.sin(np.pi * f))) ** 5
    return 20 * np.log10(np.maximum(h, 1e-6))


def response_figure():
    freqs = np.unique(np.concatenate([np.linspace(0.05, 4.45, 111), np.linspace(2.2, 2.6, 41)]))
    freqs = freqs[np.abs(freqs - 3) > 0.004]
    with ProcessPoolExecutor() as pool:
        gains = np.array(list(pool.map(sweep_point, freqs, chunksize=8)))
    fig, (left, right) = plt.subplots(1, 2, figsize=(11, 4), constrained_layout=True)
    left.plot(freqs, gains[:, 0], color=BLUE, lw=2, label="after resampler")
    left.plot(freqs, gains[:, 1], color=ORANGE, lw=2, label="after notch")
    left.annotate("2.4 MHz interferer\n−62 dB", (2.4, -62), (0.55, -66), color=INK,
                  arrowprops={"arrowstyle": "-", "color": MUTED})
    left.set(title="Resampler and notch, measured with tones", xlabel="Input frequency (MHz)",
             ylabel="Gain (dB)", ylim=(-95, 5), xlim=(0, 4.5))
    left.legend(frameon=False, loc="lower left", bbox_to_anchor=(0.0, 0.42))
    f = np.linspace(0, 3, 1500)
    for rate, color in ((2, BLUE), (4, ORANGE), (8, AQUA), (16, YELLOW)):
        right.plot(f, cic_gain(f, rate), color=color, lw=2, label=f"R = {rate}")
    right.set(title="CIC decimator, theoretical", xlabel="Frequency at 6 MSPS (MHz)",
              ylim=(-120, 5), xlim=(0, 3))
    right.legend(frameon=False, loc="upper right", ncols=2)
    fig.savefig(OUT / "filter_response.png", dpi=150)


def board_figure():
    stimulus, _, _, output = read_ila(ROOT / "boards/zedboard/capture/ila_three_tones.csv")
    fig, axes = plt.subplots(2, 2, figsize=(11, 5), constrained_layout=True,
                             width_ratios=(3, 2))
    for row, (samples, fs, color, name) in enumerate((
            (stimulus[:720], 9, BLUE, "Input to the DFE, 9 MSPS"),
            (output[:480], 6, ORANGE, "Output of the DFE, 6 MSPS"))):
        y = np.array(samples, float)
        t = np.arange(len(y)) / fs
        axes[row][0].plot(t[t < 15], y[t < 15], color=color, lw=2)
        axes[row][0].set(title=name, ylim=(-24000, 24000), xlim=(0, 15), ylabel="Sample value")
        spectrum = np.abs(np.fft.rfft(y)) * 2 / len(y)
        level = 20 * np.log10(np.maximum(spectrum, 0.3) / 32768)
        axes[row][1].plot(np.arange(len(level)) * fs / len(y), level, color=color, lw=2)
        axes[row][1].set(title="Spectrum", ylim=(-105, 5), xlim=(0, 4.5), ylabel="dBFS")
    axes[0][1].annotate("4 MHz tone", (4, -18), (2.35, -30), color=INK,
                        arrowprops={"arrowstyle": "-", "color": MUTED})
    axes[1][1].annotate("4 MHz tone removed,\nresidue folds to 2 MHz", (2, -74), (2.2, -48),
                        color=INK, arrowprops={"arrowstyle": "-", "color": MUTED})
    axes[1][0].set_xlabel("Time (µs)")
    axes[1][1].set_xlabel("Frequency (MHz)")
    fig.savefig(OUT / "zedboard_capture.png", dpi=150)
    residue = np.abs(np.fft.rfft(np.array(output[:480], float)))[160] * 2 / 480
    print(f"4 MHz tone on the board: {20 * np.log10(residue / 4095):.1f} dB")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    response_figure()
    board_figure()
