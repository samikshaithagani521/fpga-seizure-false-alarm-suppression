"""EEG loading, windowing and feature extraction (Hjorth mobility, SSI, NLE).

The CHB-MIT recordings are EDF files sampled at 256 Hz. Each 2 s window
(512 samples) moves forward by 1 s, so a one-hour file gives 3599 windows.
Window i covers seconds [i, i+2).
"""
import numpy as np

FS = 256          # CHB-MIT sampling rate (Hz)
WIN_SEC = 2       # window length (s)
HOP_SEC = 1       # step between windows (s)

# SSI is sent to the FPGA as an integer: ssi_scaled = round(SSI * SSI_SCALE).
# SSI is in V^2, so 1e9 turns typical values (1e-6 ... 1e-5) into 1000 ... 10000.
# The gate's default threshold of 2000 therefore means SSI >= 2e-6 V^2.
SSI_SCALE = 1e9


def read_edf(path):
    """Minimal EDF reader. Returns (labels, fs_list, signals in volts)."""
    with open(path, 'rb') as f:
        head = f.read(256)
        n_records = int(head[236:244])
        rec_dur = float(head[244:252])
        ns = int(head[252:256])
        h = f.read(ns * 256)

        def field(start, width):
            off = start * ns
            return [h[off + i * width: off + (i + 1) * width].decode('ascii').strip()
                    for i in range(ns)]

        labels = field(0, 16)
        pmin = np.array(field(104, 8), float)
        pmax = np.array(field(112, 8), float)
        dmin = np.array(field(120, 8), float)
        dmax = np.array(field(128, 8), float)
        nsamp = np.array(field(216, 8), int)
        units = field(96, 8)
        raw = np.frombuffer(f.read(), dtype='<i2')

    rec_len = nsamp.sum()
    raw = raw[: n_records * rec_len].reshape(n_records, rec_len)
    gain = (pmax - pmin) / (dmax - dmin)
    signals, start = [], 0
    for k in range(ns):
        x = raw[:, start:start + nsamp[k]].reshape(-1).astype(np.float64)
        x = (x - dmin[k]) * gain[k] + pmin[k]
        if units[k].lower() == 'uv':
            x *= 1e-6                      # microvolts -> volts
        signals.append(x)
        start += nsamp[k]
    fs = [n / rec_dur for n in nsamp]
    return labels, fs, signals


def windows(x, fs=FS, win_sec=WIN_SEC, hop_sec=HOP_SEC):
    win, hop = int(win_sec * fs), int(hop_sec * fs)
    n = (len(x) - win) // hop + 1
    idx = np.arange(win)[None, :] + hop * np.arange(n)[:, None]
    return x[idx]


def hjorth_mobility(w):
    """Mobility = sqrt(Var(x[i] - x[i-1]) / Var(x)), per window."""
    d = np.diff(w, axis=1)
    return np.sqrt(np.var(d, axis=1) / np.var(w, axis=1))


def ssi(w):
    """Simple Square Integral = sum of x^2 over the window (V^2)."""
    return np.sum(w ** 2, axis=1)


def nonlinear_energy(w):
    """NLE = sum over i of x[i]^2 - x[i+1]*x[i-1]."""
    return np.sum(w[:, 1:-1] ** 2 - w[:, 2:] * w[:, :-2], axis=1)


def extract(x, remove_dc=True):
    """Feature matrix for one channel: columns = [mobility, SSI]."""
    w = windows(x)
    if remove_dc:
        w = w - w.mean(axis=1, keepdims=True)
    return np.column_stack([hjorth_mobility(w), ssi(w)]), w


def seizure_labels(n_windows, seizures):
    """Window i is a seizure window if [i, i+2) overlaps any (start, end) in seconds."""
    y = np.zeros(n_windows, dtype=int)
    for s, e in seizures:
        for i in range(n_windows):
            if i + WIN_SEC > s and i < e:
                y[i] = 1
    return y
