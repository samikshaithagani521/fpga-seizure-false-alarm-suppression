"""Download the CHB-MIT recording used in this project (about 40 MB) from PhysioNet."""
import os
import urllib.request

BASE = 'https://physionet.org/files/chbmit/1.0.0/chb01/'
FILES = ['chb01_03.edf', 'chb01-summary.txt']
DATA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'data')

os.makedirs(DATA, exist_ok=True)
for name in FILES:
    dest = os.path.join(DATA, name)
    if os.path.exists(dest):
        print(f"already have {name}")
        continue
    print(f"downloading {name} ...")
    urllib.request.urlretrieve(BASE + name, dest)
print("done")
