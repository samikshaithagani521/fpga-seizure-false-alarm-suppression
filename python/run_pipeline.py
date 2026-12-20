"""End-to-end software side of the project.

1. Read CHB-MIT recording chb01_03 (one channel, FP1-F7).
2. Cut it into 2 s windows with a 1 s step (3599 windows).
3. Extract Hjorth mobility and SSI for each window.
4. Train a linear SVM (LSVM) on [mobility, SSI] and predict every window.
5. Write data/stream.txt ("<pred> <ssi_scaled>" per line) for tb_system.v.
6. Run the Python reference model of the suppression stage and print the
   classifier-alone vs. classifier + persistence + SSI gate comparison.
7. Write data/expected_alarms.txt in the same format tb_system.v prints, so
   the Verilog result can be checked with compare_with_rtl.py.

Usage:  python python/run_pipeline.py [--threshold 2000] [--plots]
"""
import argparse
import os
import sys

import numpy as np
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import MinMaxScaler
from sklearn.svm import LinearSVC

sys.path.insert(0, os.path.dirname(__file__))
from features import read_edf, extract, seizure_labels, SSI_SCALE, WIN_SEC   # noqa: E402
from reference_model import run, rising_edges                               # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, 'data')
EDF = os.path.join(DATA, 'chb01_03.edf')
CHANNEL = 'FP1-F7'
SEIZURES = [(2996, 3036)]        # chb01_03 seizure, seconds (chb01-summary.txt)


def window_metrics(pred, y):
    pred, y = np.asarray(pred), np.asarray(y)
    tp = int(((pred == 1) & (y == 1)).sum()); fp = int(((pred == 1) & (y == 0)).sum())
    tn = int(((pred == 0) & (y == 0)).sum()); fn = int(((pred == 0) & (y == 1)).sum())
    return {
        'Window accuracy': f"{100 * (tp + tn) / len(y):.2f}%",
        'Window specificity': f"{100 * tn / (tn + fp):.2f}%",
        'Window precision': f"{100 * tp / max(tp + fp, 1):.2f}%",
        'Window sensitivity': f"{100 * tp / (tp + fn):.2f}%",
        'False positive windows': str(fp),
    }


def event_metrics(events, y, hours):
    false = [i for i in events if not y[i]]
    true = [i for i in events if y[i]]
    first = true[0] if true else None
    onset = SEIZURES[0][0]
    return {
        'Alarm events (false)': f"{len(events)} ({len(false)})",
        'False alarms per hour': f"{len(false) / hours:.0f}",
        'Event precision': f"{100 * len(true) / max(len(events), 1):.1f}%",
        'Seizure detected': '1 of 1' if true else '0 of 1',
        'Detection latency after onset': f"{first + WIN_SEC - onset} s" if first is not None else '-',
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--threshold', type=int, default=2000, help='SSI gate threshold (scaled units)')
    ap.add_argument('--plots', action='store_true', help='save figures to docs/')
    args = ap.parse_args()

    if not os.path.exists(EDF):
        sys.exit(f"Missing {EDF}. Download it first: python python/download_data.py")

    labels, fs, signals = read_edf(EDF)
    x = signals[labels.index(CHANNEL)]
    X, _ = extract(x, remove_dc=False)
    y = seizure_labels(len(X), SEIZURES)
    print(f"{CHANNEL}: {len(x) / fs[0]:.0f} s, {len(X)} windows, {y.sum()} seizure windows")

    # Linear SVM on min-max scaled [mobility, SSI]; seizure windows are rare, so balance the classes
    clf = make_pipeline(MinMaxScaler(), LinearSVC(class_weight='balanced', C=1.0, max_iter=50000))
    clf.fit(X, y)
    pred = clf.predict(X)

    # Weights in original feature units: f(x) = w1*mobility + w2*SSI + b
    scaler, svm = clf[0], clf[1]
    w = svm.coef_[0] * scaler.scale_
    b = svm.intercept_[0] + np.dot(svm.coef_[0], scaler.min_)
    print(f"LSVM: f(x) = {w[0]:.6g}*mobility + {w[1]:.6g}*SSI + ({b:.6g});  seizure if f(x) >= 0")

    ssi_scaled = np.round(X[:, 1] * SSI_SCALE).astype(np.int64)
    stream = os.path.join(DATA, 'stream.txt')
    with open(stream, 'w', newline='\n') as f:
        for p, s in zip(pred, ssi_scaled):
            f.write(f"{int(p)} {int(s)}\n")
    print(f"Wrote {stream}")

    persist, gate, alarm = run(pred, ssi_scaled, threshold=args.threshold)
    hours = len(x) / fs[0] / 3600
    cls_events = rising_edges(pred)
    sys_events = rising_edges(alarm)

    before = {**window_metrics(pred, y), **event_metrics(cls_events, y, hours)}
    after = {**window_metrics(gate, y), **event_metrics(sys_events, y, hours)}
    print(f"\n{'Metric':32s}{'Classifier alone':>20s}{'+ persistence + SSI gate':>28s}")
    for k in before:
        print(f"{k:32s}{before[k]:>20s}{after[k]:>28s}")

    expected = os.path.join(DATA, 'expected_alarms.txt')
    lo, hi = min(np.where(y)[0]), max(np.where(y)[0])
    with open(expected, 'w', newline='\n') as f:
        for i in sys_events:
            where = 'INSIDE seizure (true detection)' if lo <= i <= hi else 'outside seizure (false alarm)'
            f.write(f"ALARM at window {i}  -> {where}\n")
    print(f"\nReference model alarms: {sys_events}\nWrote {expected}")

    if args.plots:
        save_plots(x, fs[0], X, y)


def save_plots(x, fs, X, y):
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    docs = os.path.join(ROOT, 'docs')
    os.makedirs(docs, exist_ok=True)

    fig, ax = plt.subplots(figsize=(8, 6))
    ax.scatter(X[y == 0, 0], X[y == 0, 1], s=30, alpha=0.5, label='Non-seizure', color='#1f3b63')
    ax.scatter(X[y == 1, 0], X[y == 1, 1], s=40, label='Seizure', color='#1b7a2a')
    ax.set_xlabel('Hjorth Mobility'); ax.set_ylabel('SSI'); ax.set_title('EEG Feature Space')
    ax.legend(); ax.grid(alpha=0.3); fig.tight_layout()
    fig.savefig(os.path.join(docs, 'feature_space.png'), dpi=120); plt.close(fig)

    s, e = SEIZURES[0]
    t = np.arange(len(x)) / fs
    m = (t >= s - 10) & (t <= e + 10)
    fig, ax = plt.subplots(figsize=(14, 5))
    ax.plot(t[m], x[m], lw=0.6)
    ax.axvspan(s - 1, e + 1, alpha=0.15)
    ax.axvline(s, ls='--', label='Seizure Start'); ax.axvline(e, ls='--', label='Seizure End')
    ax.set_xlabel('Time (seconds)'); ax.set_ylabel('EEG Amplitude (V)')
    ax.set_title(f'{CHANNEL} around the seizure in chb01_03'); ax.legend(); ax.grid(alpha=0.3)
    fig.tight_layout(); fig.savefig(os.path.join(docs, 'seizure_eeg.png'), dpi=120); plt.close(fig)
    print(f"Saved plots to {docs}")


if __name__ == '__main__':
    main()
