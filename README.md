# Runtime-Reconfigurable False-Alarm Suppression for an FPGA Epileptic Seizure Detector

Mini project for **EC1211 – Digital Circuit Design Laboratory**, NIT Warangal (2026–27).

Wearable EEG seizure detectors raise too many false alarms: a single misclassified 2-second window is enough to trigger an alert. This project adds a small hardware stage after the seizure classifier that checks a detection before raising the alarm:

1. **Persistence filter**: an N-out-of-M vote (3 of the last 5 windows must be positive).
2. **Cross-validation gate**: a second feature, the Simple Square Integral (SSI), must also be above a threshold. The threshold sits in a register and can be changed while the design runs, without re-synthesis.
3. **Alarm decision FSM**: `IDLE → CANDIDATE → CONFIRMED_ALARM → COOLDOWN`. It needs two gated windows in a row and then holds off for 10 windows, so one seizure doesn't raise a stream of repeated alarms.
4. **UART reporter**: sends `SEIZURE ALERT!` over UART; the alarm also drives an LED.

The design is written in Verilog and targets the Artix-7 (`xc7a100tcsg324-1`) in Xilinx Vivado. It builds on the SVM/QDA seizure detector of [Alam et al., 2024](https://onlinelibrary.wiley.com/doi/10.1002/eng2.12812) and uses EEG data from the [CHB-MIT Scalp EEG Database](https://physionet.org/content/chbmit/1.0.0/).

<p align="center"><img src="docs/flowchart.png" alt="Implementation flowchart" width="480"></p>

## Hardware architecture

| Persistence filter | Cross-validation gate |
|---|---|
| ![Persistence filter](docs/persistence_filter.png) | ![Cross-validation gate](docs/cross_validation_gate.png) |

![Alarm decision FSM](docs/alarm_fsm.png)

The classifier works on two features per 2 s window: **Hjorth mobility**, `sqrt(Var(x[i] − x[i−1]) / Var(x))`, and **SSI**, `Σ x²`. Seizure windows (green) have much higher SSI, which is why SSI also works as the second check in the gate:

<p align="center"><img src="docs/feature_space.png" alt="Feature space" width="520"></p>

## Results

Recording **chb01_03** (1 hour, one seizure from 2996 s to 3036 s), channel FP1-F7, 2 s windows with a 1 s step (3599 windows). The features are Hjorth mobility and SSI, and the classifier is a linear SVM.

| Metric | Classifier alone | Classifier + persistence + SSI gate (threshold 2000) |
|---|---|---|
| Window accuracy | 95.78% | **98.83%** |
| Window specificity | 95.90% | **99.07%** |
| Window precision | 19.34% | **49.23%** |
| Window sensitivity | 85.37% | 78.05% |
| False positive windows | 146 | **33** |
| Alarm events (false) | 69 (68) | **7 (4)** |
| False alarms per hour | 68 | **4** |
| Seizure detected | 1 of 1 | 1 of 1 |
| Detection latency after onset | 7 s | 11 s |

The stage cuts false alarms from 68 to 4 per hour and still catches the seizure. The cost is lower window sensitivity and 4 s more latency. Lowering the SSI threshold at run time moves the balance back toward sensitivity.

**FPGA implementation** (Vivado, xc7a100t, from [`reports/`](reports)):

| Block | LUTs | Registers | DSP | BRAM |
|---|---|---|---|---|
| Persistence filter (3-of-5) | 4 | 5 | 0 | 0 |
| Cross-validation gate (runtime threshold) | 18 | 36 | 0 | 0 |
| Alarm FSM (with cooldown) | 6 | 6 | 0 | 0 |
| UART alarm reporter | 41 | 40 | 0 | 0 |
| Top-level alignment stage | 0 | 34 | 0 | 0 |
| **Total** | **68** | **121** | **0** | **0** |

- Timing: meets 100 MHz with **+5.511 ns** setup slack (about 223 MHz max).
- Latency: the stage adds 3 clock cycles.
- Power: 95 mW total on-chip. This is a vectorless estimate with Low confidence, dominated by static power.

**Limits:** these results come from one recording with one seizure, and the classifier is trained and tested on the same recording (in-sample). They show how the suppression stage behaves, not how well it generalizes. Testing across patients is future work.

## Repository layout

| Folder | Contents |
|---|---|
| [`rtl/`](rtl) | `persistence_filter`, `cross_validation_gate`, `alarm_decision_fsm`, `alarm_uart_reporter`, `uart_tx`, `seizure_alarm_top` |
| [`tb/`](tb) | Unit testbenches, plus `tb_system`, which streams all 3599 windows from `stream.txt` |
| [`constraints/`](constraints) | `timing.xdc` (100 MHz clock) |
| [`python/`](python) | EEG features, LSVM, `stream.txt` generator, reference model, RTL check |
| [`data/`](data) | `stream.txt` and `expected_alarms.txt` (the EEG file is downloaded, not stored) |
| [`reports/`](reports) | Vivado utilization, timing and power reports |
| [`docs/`](docs) | Block diagrams, feature plot, simulation waveform |

## How to run

### 1. Software side (features, classifier, reference model)

```
pip install -r requirements.txt
python python/download_data.py         # chb01_03.edf, ~40 MB
python python/run_pipeline.py --plots  # writes data/stream.txt
```

`stream.txt` has one line per window: `<classifier prediction> <ssi_scaled>`, where `ssi_scaled = round(SSI × 10⁹)`. The gate's default threshold of 2000 therefore means SSI ≥ 2 × 10⁻⁶ V². Use `--threshold` to try other values in the reference model.

### 2. Hardware simulation

**Vivado:** add `rtl/*.v` as design sources, `tb/*.v` as simulation sources and `constraints/timing.xdc`. Run any unit testbench (`tb_persistence_filter`, `tb_cross_validation_gate`, `tb_alarm_decision_fsm`, `tb_uart_interface`). For `tb_system`, copy `data/stream.txt` into the simulation run folder, or pass `-testplusarg STREAM=<full path to stream.txt>`. Then run for all windows (`run all`).

**Icarus Verilog:**

```
iverilog -g2012 -o build/tb_system.vvp tb/tb_system.v rtl/*.v
vvp build/tb_system.vvp +STREAM=data/stream.txt +ALARMLOG=data/alarm_live.txt
python python/compare_with_rtl.py data/alarm_live.txt
```

`compare_with_rtl.py` checks that the Verilog raises alarms at the same windows as the Python reference model. For chb01_03 both give alarms at windows 1655, 1723, 3005, 3018, 3031, 3044 and 3074. The 3 alarms inside the seizure start at 3005, 11 s after onset.

![tb_system waveform](docs/tb_system_waveform.png)

## Design notes

- **Persistence filter:** keeps the last M−1 classifier outputs in a shift register and adds the current one. The output is high when the count is at least N. `history_clear` empties the history.
- **Cross-validation gate:** passes a window only when the classifier, the persistence filter and `ssi_scaled >= ssi_threshold` all agree. `threshold_write` / `threshold_data` load a new threshold at run time.
- **Top level:** delays the classifier and SSI inputs by one cycle so they line up with the registered persistence output.
- **Alarm FSM:** `alarm` is high only in `CONFIRMED_ALARM`, for one window per confirmed event. That window's rising edge also starts the UART message.

## Team

- Samiksha Ithagani
- Akshith Dakshnamurthy
- Nithilan Poonkundran

Guide: Prof. P. Prithvi, Department of ECE, NIT Warangal.

## References

1. M. S. Alam, M. Hasan, O. Farooq, M. Hasan, "Field programmable gate array-based energy-efficient and fast epileptic seizure detection using support vector machine and quadratic discriminant analysis classifier," *Engineering Reports*, Wiley, 2024. doi:10.1002/eng2.12812
2. A. L. Goldberger et al., "PhysioBank, PhysioToolkit, and PhysioNet," *Circulation*, 2000. CHB-MIT Scalp EEG Database.
3. A. H. Shoeb, "Application of Machine Learning to Epileptic Seizure Onset Detection and Treatment," PhD thesis, MIT, 2009.
4. B. Hjorth, "EEG analysis based on time domain properties," *Electroencephalography and Clinical Neurophysiology*, 1970.
