#!/usr/bin/env python3
"""
plot_de10_top.py - DFE Hardware Emulation Time & Frequency Response Visualizer

Generates high-resolution time-domain and frequency-domain plots matching
the hardware verification specification:
  - Top Plot: Time-Domain Response (First 100.0 us) of Input and Decimated Output
  - Bottom Plot: Frequency Spectrum (0 to 4.5 MHz) showing Notch Filter Attenuation
    at 2.4 MHz and Passband Tones at 0.2 MHz and 1.0 MHz.

Usage:
  /opt/anaconda3/bin/python plot_de10_top.py [input_file] [output_image]
"""

import sys
import os
import csv
import numpy as np
import matplotlib
matplotlib.use('Agg') # Headless backend for artifact rendering
import matplotlib.pyplot as plt

# Default configuration
DEFAULT_INPUT = "de10_top_io.txt"
DEFAULT_OUTPUT = "de10_top_analysis.png"
FS_IN = 9.0e6           # DFE Master Input Rate: 9.000 MSPS
NORM_FACTOR = 32768.0   # Q1.15 normalization factor (signed 16-bit)

def load_data(filename):
    inputs = []
    outputs = []
    
    if not os.path.isfile(filename):
        # Check parent or alternate paths
        alt_paths = [
            os.path.join("Quartus", filename),
            os.path.join("Design", filename),
            "dfe_io.txt",
            os.path.join("Design", "dfe_io.txt")
        ]
        found = False
        for p in alt_paths:
            if os.path.isfile(p):
                filename = p
                found = True
                break
        if not found:
            print(f"Error: Could not locate data file '{filename}'.")
            sys.exit(1)

    print(f"Loading simulation data from: {filename}")
    with open(filename, 'r') as f:
        reader = csv.reader(f, skipinitialspace=True)
        for row in reader:
            if len(row) < 4:
                continue
            if any('x' in str(c).lower() or 'z' in str(c).lower() for c in row):
                continue
            try:
                v_in  = int(row[0])
                d_in  = int(row[1])
                v_out = int(row[2])
                d_out = int(row[3])
                
                if v_in:
                    inputs.append(d_in)
                if v_out:
                    outputs.append(d_out)
            except ValueError:
                continue

    if len(inputs) == 0 or len(outputs) == 0:
        print("Error: No valid sample points parsed from file.")
        sys.exit(1)

    s_in  = np.array(inputs, dtype=np.float64) / NORM_FACTOR
    s_out = np.array(outputs, dtype=np.float64) / NORM_FACTOR
    return s_in, s_out

def compute_fft(sig, fs):
    n = len(sig)
    freqs = np.fft.fftfreq(n, 1.0 / fs)
    window = np.hamming(n)
    fft_val = np.fft.fft(sig * window)
    mag = 20.0 * np.log10(np.abs(fft_val) / n + 1e-12)
    return np.fft.fftshift(freqs), np.fft.fftshift(mag)

def generate_plots(s_in, s_out, output_png):
    # Dynamic Decimation Ratio & Effective Output Rate
    total_ratio = len(s_in) / len(s_out)
    fs_out = FS_IN / total_ratio
    
    print("---------------------------------------------------------")
    print(f"Input Samples Captured : {len(s_in)}")
    print(f"Output Samples Captured: {len(s_out)}")
    print(f"Measured Ratio         : {total_ratio:.4f}")
    print(f"Effective Output Rate  : {fs_out/1e6:.2f} MHz")
    print("---------------------------------------------------------")

    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(10, 8), constrained_layout=True)

    # =========================================================================
    # 1. TIME DOMAIN RESPONSE (First 100.0 us)
    # =========================================================================
    t_in  = np.arange(len(s_in))  / FS_IN  * 1e6 # microseconds
    t_out = np.arange(len(s_out)) / fs_out * 1e6 # microseconds

    zoom_us = 100.0
    idx_in_end  = int(zoom_us * FS_IN / 1e6)
    idx_out_end = int(zoom_us * fs_out / 1e6)

    ax1.plot(t_in[:idx_in_end],  s_in[:idx_in_end],  '.-', label='Input',  alpha=0.5, color='#1f77b4', markersize=5)
    ax1.plot(t_out[:idx_out_end], s_out[:idx_out_end], '.-', label='Output', color='green',   markersize=5)

    ax1.set_title(f"Time Domain Response (First {zoom_us} us)", fontsize=13)
    ax1.set_xlabel("Time (us)", fontsize=11)
    ax1.set_ylabel("Amplitude", fontsize=11)
    ax1.set_xlim(-2, zoom_us + 2)
    ax1.set_ylim(-0.85, 0.85)
    ax1.legend(loc='upper right', framealpha=0.9)
    ax1.grid(True, alpha=0.3)

    # =========================================================================
    # 2. FREQUENCY SPECTRUM (FFT with Hamming Window)
    # =========================================================================
    f_in,  m_in  = compute_fft(s_in,  FS_IN)
    f_out, m_out = compute_fft(s_out, fs_out)

    # Filter to positive frequencies only for clean display
    pos_in  = f_in >= 0
    pos_out = f_out >= 0

    ax2.plot(f_in[pos_in] / 1e6,  m_in[pos_in],  label='Input', alpha=0.5, color='#1f77b4', linewidth=1.5)
    ax2.plot(f_out[pos_out] / 1e6, m_out[pos_out], label=f'Output ({fs_out/1e6:.2f} MHz)', color='#b22222', linewidth=1.8)

    # Reference Frequency Markers
    ax2.axvline(2.4, color='orange', linestyle='--', linewidth=1.5, label='2.4 MHz (Notch)')
    ax2.axvline(0.2, color='green',  linestyle=':',  linewidth=1.5, label='0.2 MHz')
    ax2.axvline(1.0, color='green',  linestyle=':',  linewidth=1.5, label='1.0 MHz')

    ax2.set_title("Frequency Spectrum", fontsize=13)
    ax2.set_xlabel("Frequency (MHz)", fontsize=11)
    ax2.set_ylabel("Magnitude (dB)", fontsize=11)
    ax2.set_xlim(0.0, 4.5)
    ax2.set_ylim(-100, -17)
    ax2.legend(loc='upper right', framealpha=0.9)
    ax2.grid(True, alpha=0.3)

    # Save Figure
    plt.savefig(output_png, dpi=300)
    plt.close()
    print(f"High-resolution plot generated successfully: {output_png}")

def main():
    infile  = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_INPUT
    outfile = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_OUTPUT

    s_in, s_out = load_data(infile)
    generate_plots(s_in, s_out, outfile)

if __name__ == "__main__":
    main()
