import matplotlib.pyplot as plt
import numpy as np
import csv
import sys

# Configuration matches TB
FILENAME = "cic_io.txt"
FS_IN = 6.0e6
R = 4
FS_OUT = FS_IN / R
NORM_FACTOR = 32768.0

def analyze_cic():
    inputs = []
    outputs = []
    
    print(f"Reading {FILENAME}...")
    try:
        with open(FILENAME, 'r') as f:
            reader = csv.reader(f, skipinitialspace=True)
            for row in reader:
                if len(row) < 4: continue
                # valid_i, data_i, valid_o, data_o
                v_in  = int(row[0])
                d_in  = int(row[1])
                v_out = int(row[2])
                d_out = int(row[3])
                
                if v_in: inputs.append(d_in)
                if v_out: outputs.append(d_out)
    except FileNotFoundError:
        print(f"Error: {FILENAME} not found. Run 'make run' first.")
        sys.exit(1)

    # Normalize to -1.0 to 1.0 range
    s_in = np.array(inputs) / NORM_FACTOR
    s_out = np.array(outputs) / NORM_FACTOR
    
    print(f"Samples: In={len(s_in)}, Out={len(s_out)}")

    # --- Plotting ---
    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(10, 8), constrained_layout=True)
    
    # Time Domain
    ax1.plot(s_in[:300], label=f'Input ({FS_IN/1e6} MHz)', alpha=0.6)
    # Output is decimated, so we plot fewer samples to roughly match time scale if needed,
    # or just plot index. Since R=4, 1 output sample corresponds to 4 input samples.
    # To overlay visually, we can stretch x-axis for output, but simple index plot is safer.
    ax1.plot(np.arange(len(s_out[:75]))*R, s_out[:75], '.-', label=f'Output ({FS_OUT/1e6} MHz)', color='green')
    ax1.set_title("Time Domain Response")
    ax1.set_xlabel("Input Sample Index")
    ax1.set_ylabel("Amplitude")
    ax1.legend()
    ax1.grid(True, alpha=0.3)
    
    # Frequency Domain
    def get_fft(sig, fs):
        n = len(sig)
        freqs = np.fft.fftfreq(n, 1/fs)
        # Hamming window to reduce leakage
        window = np.hamming(n)
        fft_val = np.fft.fft(sig * window)
        mag = 20*np.log10(np.abs(fft_val)/n + 1e-12)
        return np.fft.fftshift(freqs), np.fft.fftshift(mag)
        
    f_in, m_in = get_fft(s_in, FS_IN)
    f_out, m_out = get_fft(s_out, FS_OUT)
    
    ax2.plot(f_in/1e6, m_in, label='Input', alpha=0.5)
    ax2.plot(f_out/1e6, m_out, label='Output', color='red')
    ax2.set_title("Frequency Spectrum")
    ax2.set_xlabel("Frequency (MHz)")
    ax2.set_ylabel("Magnitude (dB)")
    ax2.set_xlim(0, 3.0) # Show up to input Nyquist
    ax2.set_ylim(bottom=-100)
    ax2.legend()
    ax2.grid(True, alpha=0.3)
    
    plt.savefig("cic_analysis.png")
    print("Plot saved to cic_analysis.png")

if __name__ == "__main__":
    analyze_cic()


