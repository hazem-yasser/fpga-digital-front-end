import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
import csv
import sys

# Config
FILENAME = "dfe_io.txt"
FS_IN = 9.0e6
NORM_FACTOR = 32768.0

def analyze_dfe():
    inputs = []
    outputs = []
    
    print(f"Reading {FILENAME}...")
    try:
        with open(FILENAME, 'r') as f:
            reader = csv.reader(f, skipinitialspace=True)
            for row in reader:
                if len(row) < 4: continue
                
                # Filter out undefined simulation values ('x')
                if 'x' in row[0] or 'x' in row[1] or 'x' in row[2] or 'x' in row[3]:
                    continue
                    
                v_in  = int(row[0])
                d_in  = int(row[1])
                v_out = int(row[2])
                d_out = int(row[3])
                
                if v_in: inputs.append(d_in)
                if v_out: outputs.append(d_out)
                
    except FileNotFoundError:
        print(f"Error: {FILENAME} not found.")
        sys.exit(1)

    if not inputs or not outputs:
        print("Error: No valid data found in output file.")
        sys.exit(1)

    s_in = np.array(inputs) / NORM_FACTOR
    s_out = np.array(outputs) / NORM_FACTOR
    
    # --------------------------------------------------------------------------
    # DYNAMIC RATE CALCULATION
    # --------------------------------------------------------------------------
    # We calculate the effective decimation ratio based on sample counts.
    # Total Ratio = (Input Samples) / (Output Samples)
    # FS_OUT = FS_IN / Total Ratio
    total_ratio = len(s_in) / len(s_out)
    fs_out = FS_IN / total_ratio
    
    print(f"Input Samples:  {len(s_in)}")
    print(f"Output Samples: {len(s_out)}")
    print(f"Calculated Ratio: {total_ratio:.2f}")
    print(f"Effective Output Rate: {fs_out/1e6:.2f} MHz")

    # --- Plotting ---
    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(10, 8), constrained_layout=True)
    
    # 1. Time Domain
    # We scale the x-axis of the output to align it physically with the input
    t_in = np.arange(len(s_in)) / FS_IN * 1e6 # microseconds
    t_out = np.arange(len(s_out)) / fs_out * 1e6 # microseconds

    # Plot a zoomed window (first 20 us)
    zoom_us = 100.0
    
    # Find indices for zoom window
    idx_in_end = int(zoom_us * FS_IN / 1e6)
    idx_out_end = int(zoom_us * fs_out / 1e6)

    ax1.plot(t_in[:idx_in_end], s_in[:idx_in_end], '.-', label='Input', alpha=0.5)
    ax1.plot(t_out[:idx_out_end], s_out[:idx_out_end], '.-', label='Output', color='green')
    
    ax1.set_title(f"Time Domain Response (First {zoom_us} us)")
    ax1.set_xlabel("Time (us)")
    ax1.set_ylabel("Amplitude")
    ax1.legend()
    ax1.grid(True, alpha=0.3)

    # 2. Frequency Domain
    def get_fft(sig, fs):
        n = len(sig)
        freqs = np.fft.fftfreq(n, 1/fs)
        window = np.hamming(n)
        fft_val = np.fft.fft(sig * window)
        mag = 20*np.log10(np.abs(fft_val)/n + 1e-12)
        return np.fft.fftshift(freqs), np.fft.fftshift(mag)
        
    f_in, m_in = get_fft(s_in, FS_IN)
    f_out, m_out = get_fft(s_out, fs_out)
    
    ax2.plot(f_in/1e6, m_in, label='Input', alpha=0.5)
    ax2.plot(f_out/1e6, m_out, label=f'Output ({fs_out/1e6:.2f} MHz)', color='red')
    
    # Frequency Markers
    ax2.axvline(2.4, color='orange', linestyle='--', label='2.4 MHz (Notch)')
    ax2.axvline(0.2, color='green', linestyle=':', label='0.2 MHz')
    ax2.axvline(1.0, color='green', linestyle=':', label='1.0 MHz')
    
    ax2.set_title("Frequency Spectrum")
    ax2.set_xlabel("Frequency (MHz)")
    ax2.set_ylabel("Magnitude (dB)")
    
    # Set X-Limit to the Input Nyquist (4.5 MHz) to see everything
    ax2.set_xlim(0, 4.5) 
    ax2.set_ylim(bottom=-100)
    ax2.legend()
    ax2.grid(True, alpha=0.3)
    
    plt.savefig("dfe_analysis.png")
    print("Plot saved to dfe_analysis.png")

if __name__ == "__main__":
    analyze_dfe()


