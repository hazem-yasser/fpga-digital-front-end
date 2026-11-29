#!/usr/bin/env python3
"""
Interactive & Colorful FPGA Signal Tap Waveform Viewer with FFT Spectrum
Project: Digital Front-End (DFE) on DE10-Standard
"""

import os
import sys
import glob
import numpy as np

# Auto-configure Display & Environment for Ubuntu Wayland / X11
if "XDG_RUNTIME_DIR" not in os.environ and os.path.exists("/run/user/1000"):
    os.environ["XDG_RUNTIME_DIR"] = "/run/user/1000"
if "WAYLAND_DISPLAY" not in os.environ and os.path.exists("/run/user/1000/wayland-0"):
    os.environ["WAYLAND_DISPLAY"] = "wayland-0"
if "DISPLAY" not in os.environ:
    os.environ["DISPLAY"] = ":0"
if "XAUTHORITY" not in os.environ:
    auths = glob.glob("/run/user/1000/.mutter-Xwaylandauth*") + [os.path.expanduser("~/.Xauthority")]
    for a in auths:
        if os.path.exists(a):
            os.environ["XAUTHORITY"] = a
            break

import matplotlib
try:
    matplotlib.use("QtAgg")
except Exception:
    pass

import matplotlib.pyplot as plt
from matplotlib.widgets import Slider, Button

# Robust search for exported Signal Tap data file
def find_data_file():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    cwd = os.getcwd()
    candidates = [
        os.path.join(cwd, "stp3_auto_signaltap_0.txt"),
        os.path.join(script_dir, "stp3_auto_signaltap_0.txt"),
        os.path.join(cwd, "FPGA_ILA", "stp3_auto_signaltap_0.txt"),
        os.path.join(script_dir, "FPGA_ILA", "stp3_auto_signaltap_0.txt"),
        "/home/hazem/ITI_INTAKE47/QUARTUS/FPGA_ILA/stp3_auto_signaltap_0.txt",
    ]
    candidates.extend(glob.glob(os.path.join(cwd, "*signaltap*.txt")))
    candidates.extend(glob.glob(os.path.join(script_dir, "*signaltap*.txt")))
    candidates.extend(glob.glob(os.path.join(cwd, "*.txt")))
    candidates.extend(glob.glob(os.path.join(script_dir, "*.txt")))
    
    for c in candidates:
        if os.path.exists(c) and os.path.getsize(c) > 1000:
            return c
    return None

data_file = find_data_file()
if not data_file:
    print("Error: Could not locate exported Signal Tap data file (*.txt).")
    print("Please export the waveform from Signal Tap: File -> Export... (Table File *.txt)")
    sys.exit(1)

print(f"Loading Signal Tap capture from: {os.path.abspath(data_file)}")

def load_data(filepath):
    with open(filepath, "r") as f:
        lines = f.readlines()
    
    data_started = False
    samples = []
    for line in lines:
        s = line.strip()
        if s.startswith("Signals->"):
            data_started = True
            continue
        if data_started and not s.startswith("sample") and s:
            parts = s.split()
            if len(parts) >= 12:
                samples.append([int(p) for p in parts[:12]])
    
    if not samples:
        print("Error: No data rows found in exported file.")
        sys.exit(1)
        
    arr = np.array(samples)
    clock_idx = arr[:, 0]
    
    def to_signed(col):
        v = arr[:, col].copy()
        v[v > 32767] -= 65536
        return v
    
    signals = {
        "clock_tick": clock_idx,
        "time_us": (clock_idx - clock_idx[0]) * 0.020, # 20ns per clock (50 MHz)
        "data_i": to_signed(1),
        "valid_i": arr[:, 2],
        "sample_data_o": arr[:, 3], # Clean DDS output register
        "upsample_data": to_signed(4),
        "resamp_valid": arr[:, 5],
        "resamp_data": to_signed(6),
        "notch_valid": arr[:, 7],
        "notch_data": to_signed(8),
        "output_valid": arr[:, 9],
        "output_data": to_signed(10),
        "cic_rate": arr[:, 11],
    }
    return signals

data = load_data(data_file)
t = data["time_us"]
N_TOTAL = len(t)

# Vibrant Dark Theme
plt.style.use("dark_background")
fig = plt.figure(figsize=(16, 11), facecolor="#0e1117")
fig.canvas.manager.set_window_title("FPGA DFE Hardware Logic Analyzer (Interactive)")

# 7 Subplots for pipeline stages
gs = fig.add_gridspec(7, 1, height_ratios=[1.8, 0.8, 1.8, 1.8, 1.8, 1.8, 0.8], hspace=0.35,
                       left=0.08, right=0.92, top=0.94, bottom=0.10)

ax_in   = fig.add_subplot(gs[0])
ax_val  = fig.add_subplot(gs[1], sharex=ax_in)
ax_up   = fig.add_subplot(gs[2], sharex=ax_in)
ax_res  = fig.add_subplot(gs[3], sharex=ax_in)
ax_not  = fig.add_subplot(gs[4], sharex=ax_in)
ax_out  = fig.add_subplot(gs[5], sharex=ax_in)
ax_stb  = fig.add_subplot(gs[6], sharex=ax_in)

axes = [ax_in, ax_val, ax_up, ax_res, ax_not, ax_out, ax_stb]

# Colors
C_IN   = "#00e5ff" # Electric Cyan
C_VAL  = "#ffd600" # Bright Amber
C_UP   = "#ff007f" # Neon Pink
C_RES  = "#00e676" # Neon Emerald Green
C_NOT  = "#d500f9" # Vivid Violet
C_OUT  = "#ff9100" # Radiant Orange
C_CIC  = "#76ff03" # Lime Accent

line_in,  = ax_in.plot(t, data["sample_data_o"], color=C_IN, lw=2.0, label="DDS Input Tone (1.0 MHz)")
line_val, = ax_val.step(t, data["valid_i"], color=C_VAL, where="mid", lw=1.8, label="Input Valid (9 MSPS)")
line_up,  = ax_up.plot(t, data["upsample_data"], color=C_UP, lw=2.2, label="Polyphase Upsampler Output")
line_res, = ax_res.step(t, data["resamp_data"], color=C_RES, where="post", lw=2.0, label="Resampler Output")
line_not, = ax_not.step(t, data["notch_data"], color=C_NOT, where="post", lw=2.0, label="Notch Filter Output")
line_out, = ax_out.step(t, data["output_data"], color=C_OUT, where="post", lw=2.5, label="Final DFE Output")
line_stb, = ax_stb.step(t, data["output_valid"], color=C_CIC, where="mid", lw=1.8, label="Output Valid Strobe")

titles = [
    ("Stage 1: DDS Stimulus Generator [sample_data_o]", C_IN),
    ("Stage 1 Strobe [valid_i] (9.0 MHz)", C_VAL),
    ("Stage 2: Polyphase Upsampler / Interpolator [upsampler|data_o]", C_UP),
    ("Stage 3: Polyphase Resampler Output [resampler|o_data]", C_RES),
    ("Stage 4: Notch Filter Output [notch_filter|data_o]", C_NOT),
    ("Stage 5: Final DFE Core Output [dfe_top|data_o]", C_OUT),
    ("DFE Output Strobe [valid_o] (Decimated Rate)", C_CIC)
]

for ax, (title, col) in zip(axes, titles):
    ax.set_facecolor("#161b22")
    ax.grid(True, color="#30363d", linestyle="--", alpha=0.7)
    ax.legend(loc="upper right", framealpha=0.6, facecolor="#21262d", edgecolor="#484f58", fontsize=9)
    ax.tick_params(colors="#8b949e", labelsize=9)
    for spine in ax.spines.values():
        spine.set_color("#30363d")
    ax.set_title(title, loc="left", color=col, fontsize=10, fontweight="bold", pad=4)

ax_in.set_ylabel("Amplitude", color="#c9d1d9", fontsize=9)
ax_up.set_ylabel("Amplitude", color="#c9d1d9", fontsize=9)
ax_res.set_ylabel("Amplitude", color="#c9d1d9", fontsize=9)
ax_not.set_ylabel("Amplitude", color="#c9d1d9", fontsize=9)
ax_out.set_ylabel("Amplitude", color="#c9d1d9", fontsize=9)
ax_stb.set_xlabel(r"Time (microseconds, $\mu$s)", color="#c9d1d9", fontsize=11, fontweight="bold")

# Default 10 us window
DEFAULT_WINDOW_US = 10.0
ax_in.set_xlim(0, DEFAULT_WINDOW_US)

# Bottom Controls: Sliders and 3 Buttons
# Sliders: Time Pan & Window Zoom
ax_pan = fig.add_axes([0.08, 0.04, 0.40, 0.025], facecolor="#21262d")
ax_zoom = fig.add_axes([0.08, 0.01, 0.40, 0.025], facecolor="#21262d")

s_pan = Slider(ax_pan, "Time Pan (μs)", 0.0, max(0.1, t[-1] - DEFAULT_WINDOW_US), valinit=0.0, color="#58a6ff")
s_zoom = Slider(ax_zoom, "Window Size (μs)", 1.0, 50.0, valinit=DEFAULT_WINDOW_US, color="#bc8cff")

for s in [s_pan, s_zoom]:
    s.label.set_color("#c9d1d9")
    s.valtext.set_color("#c9d1d9")

def update(val):
    start = s_pan.val
    width = s_zoom.val
    s_pan.valmax = max(0.1, t[-1] - width)
    ax_in.set_xlim(start, start + width)
    fig.canvas.draw_idle()

s_pan.on_changed(update)
s_zoom.on_changed(update)

# Button 1: Reset View
ax_reset = fig.add_axes([0.53, 0.018, 0.10, 0.045], facecolor="#21262d")
btn_reset = Button(ax_reset, "Reset View", color="#238636", hovercolor="#2ea043")
btn_reset.label.set_color("white")
btn_reset.label.set_fontweight("bold")
btn_reset.label.set_fontsize(10)
btn_reset.on_clicked(lambda e: [s_zoom.reset(), s_pan.reset()])

# Button 2: Show FFT Spectrum (Prominent Purple)
ax_fft = fig.add_axes([0.66, 0.018, 0.15, 0.045], facecolor="#21262d")
btn_fft = Button(ax_fft, "Show FFT Spectrum", color="#8957e5", hovercolor="#a371f7")
btn_fft.label.set_color("white")
btn_fft.label.set_fontweight("bold")
btn_fft.label.set_fontsize(10)

fft_window_ref = [] # Keep reference to avoid garbage collection

def show_fft(event):
    fig_fft, (f_ax1, f_ax2) = plt.subplots(2, 1, figsize=(13, 8), facecolor="#0e1117")
    fig_fft.canvas.manager.set_window_title("FPGA Hardware FFT Spectrum Analysis")
    fft_window_ref.append(fig_fft)
    
    # 1. Valid Input Samples (Fs = 9 MSPS)
    in_mask = data["valid_i"] == 1
    in_pts = data["sample_data_o"][in_mask]
    if len(in_pts) > 0:
        w_in = np.hanning(len(in_pts))
        f_in = np.fft.rfft(in_pts * w_in)
        freqs_in = np.fft.rfftfreq(len(in_pts), 1/9.0e6) / 1e6
        mag_in = 20 * np.log10(np.abs(f_in) / (len(in_pts)/2) + 1e-6)
        mag_in -= np.max(mag_in)
        
        f_ax1.set_facecolor("#161b22")
        f_ax1.plot(freqs_in, mag_in, color=C_IN, lw=2.0)
        f_ax1.axvline(1.0, color="#ff007f", linestyle="--", lw=1.8, label="1.0 MHz Test Tone")
        f_ax1.set_title("Input Spectrum (Fs = 9.0 MSPS) — Pure 1.0 MHz Input Tone", color=C_IN, fontsize=11, fontweight="bold")
        f_ax1.set_ylabel("Magnitude (dBFS)", color="#c9d1d9")
        f_ax1.set_ylim(-70, 5)
        f_ax1.grid(True, color="#30363d", linestyle="--")
        f_ax1.legend(loc="upper right", facecolor="#21262d", edgecolor="#484f58")
        f_ax1.tick_params(colors="#8b949e")
        for sp in f_ax1.spines.values():
            sp.set_color("#30363d")
    
    # 2. Valid Output Samples (Decimated rate)
    out_mask = data["output_valid"] == 1
    out_pts = data["output_data"][out_mask]
    if len(out_pts) > 0:
        Fs_out = 6.0e6 # Bypass rate=1 is 6 MSPS (or scaled by cic_rate)
        w_out = np.hanning(len(out_pts))
        f_out = np.fft.rfft(out_pts * w_out)
        freqs_out = np.fft.rfftfreq(len(out_pts), 1/Fs_out) / 1e6
        mag_out = 20 * np.log10(np.abs(f_out) / (len(out_pts)/2) + 1e-6)
        mag_out -= np.max(mag_out)
        
        f_ax2.set_facecolor("#161b22")
        f_ax2.plot(freqs_out, mag_out, color=C_OUT, lw=2.0)
        f_ax2.axvline(1.0, color="#00e676", linestyle="--", lw=1.8, label="1.0 MHz Filtered Tone")
        f_ax2.set_title("Output Spectrum (After Polyphase + Notch + CIC Filter Chain)", color=C_OUT, fontsize=11, fontweight="bold")
        f_ax2.set_xlabel("Frequency (MHz)", color="#c9d1d9", fontweight="bold")
        f_ax2.set_ylabel("Magnitude (dBFS)", color="#c9d1d9")
        f_ax2.set_ylim(-70, 5)
        f_ax2.grid(True, color="#30363d", linestyle="--")
        f_ax2.legend(loc="upper right", facecolor="#21262d", edgecolor="#484f58")
        f_ax2.tick_params(colors="#8b949e")
        for sp in f_ax2.spines.values():
            sp.set_color("#30363d")
            
    fig_fft.tight_layout()
    fig_fft.show()

btn_fft.on_clicked(show_fft)

# Button 3: Save PNG
ax_save = fig.add_axes([0.84, 0.018, 0.10, 0.045], facecolor="#21262d")
btn_save = Button(ax_save, "Save PNG", color="#1f6feb", hovercolor="#388bfd")
btn_save.label.set_color("white")
btn_save.label.set_fontweight("bold")
btn_save.label.set_fontsize(10)

def save_img(event):
    out_file = os.path.join(os.path.dirname(data_file), "dfe_interactive_capture.png")
    fig.savefig(out_file, dpi=300, facecolor=fig.get_facecolor(), edgecolor="none")
    print(f"Exported high-res capture to {out_file}!")

btn_save.on_clicked(save_img)

# Save default static plot
out_preview = os.path.join(os.path.dirname(data_file), "dfe_all_signals_colorful.png")
fig.savefig(out_preview, dpi=200, facecolor=fig.get_facecolor(), edgecolor="none")
print(f"Saved waveform capture to {out_preview}")

if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--no-show":
        sys.exit(0)
    plt.show()
