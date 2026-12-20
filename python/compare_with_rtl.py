"""Check the Verilog simulation against the Python reference model.

tb_system.v writes one line per alarm to alarm_live.txt:
    ALARM at window <i>  -> ...
run_pipeline.py writes the same lines for the reference model to
data/expected_alarms.txt. This script compares the two.

Usage:  python python/compare_with_rtl.py <path/to/alarm_live.txt>
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def alarm_windows(path):
    with open(path) as f:
        return [int(m.group(1)) for m in re.finditer(r'ALARM at window (\d+)', f.read())]


rtl_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'data', 'alarm_live.txt')
rtl = alarm_windows(rtl_path)
ref = alarm_windows(os.path.join(ROOT, 'data', 'expected_alarms.txt'))
print(f"RTL alarms      : {rtl}")
print(f"Reference alarms: {ref}")
if rtl == ref:
    print("MATCH: Verilog and Python reference model raise the same alarms")
else:
    print(f"MISMATCH: only in RTL {sorted(set(rtl) - set(ref))}, only in reference {sorted(set(ref) - set(rtl))}")
    sys.exit(1)
