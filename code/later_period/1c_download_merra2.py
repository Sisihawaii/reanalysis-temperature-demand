#!/usr/bin/env python3
"""
1c_download_merra2.py — MERRA-2 hourly 2 m temperature, later period.

Collection M2I1NXASM (inst1_2d_asm_Nx, hourly instantaneous), version 5.12.4, variable T2M:
the collection of the original preprocessing (see data/README.md). One subset per day over the
grid points that hold the paper's 2,779 population-weighted cells (latitudes 24.5-49 N,
longitudes 124.375-68.125 W: global indices lat 229-278, lon 89-179), through NASA's Earthdata
Cloud OPeNDAP service. (The GES DISC OPeNDAP server of the original request,
goldsmr4.gesdisc.eosdis.nasa.gov/opendap, has been retired.)

The list of daily files comes from NASA's Common Metadata Repository, which is public, because
the file prefix is not the same in every month (MERRA2_400, but MERRA2_401 in months that NASA
reprocessed, such as September 2020).

Needs a NASA Earthdata login (https://urs.earthdata.nasa.gov) with the application
"NASA GESDISC DATA ARCHIVE" approved, and the credentials in ~/.netrc:
    machine urs.earthdata.nasa.gov login <user> password <password>

Usage: python3 code/later_period/1c_download_merra2.py 2019-01-01 2020-12-31 [workers]
       python3 code/later_period/1c_download_merra2.py validation
The first form writes data/later_period_raw/merra2/merra2_t2m_YYYYMMDD.nc4. The second
downloads twelve days of 2016-2018 into merra2_validation/, which 3_build_weather.R compares
with the analysis sample.
"""

import datetime as dt
import os
import re
import sys
import threading
from concurrent.futures import ThreadPoolExecutor

import requests

_HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.environ.get(
    "CH3_LATER_RAW_DIR",
    os.path.normpath(os.path.join(_HERE, "..", "..", "data", "later_period_raw")))

COLLECTION = "C1276812820-GES_DISC"   # M2I1NXASM 5.12.4 in NASA's Common Metadata Repository
CMR = "https://cmr.earthdata.nasa.gov/search/granules.json"
SUBSET = "/T2M[0:1:23][229:1:278][89:1:179];/time;/lat[229:1:278];/lon[89:1:179]"
VALIDATION_DAYS = [dt.date(y, m, 15) for y in (2016, 2017, 2018) for m in (1, 4, 7, 10)]

if len(sys.argv) < 2:
    sys.exit(__doc__)
if sys.argv[1] == "validation":
    out_dir, days, workers = os.path.join(RAW, "merra2_validation"), VALIDATION_DAYS, 4
else:
    first, last = dt.date.fromisoformat(sys.argv[1]), dt.date.fromisoformat(sys.argv[2])
    out_dir = os.path.join(RAW, "merra2")
    days = [first + dt.timedelta(d) for d in range((last - first).days + 1)]
    workers = int(sys.argv[3]) if len(sys.argv) > 3 else 4
os.makedirs(out_dir, exist_ok=True)


def granule_urls(first_day, last_day):
    """OPeNDAP address of every daily file between two days, from the public catalogue."""
    urls, page = {}, 1
    while True:
        r = requests.get(CMR, timeout=120, params={
            "collection_concept_id": COLLECTION, "page_size": 2000, "page_num": page,
            "temporal": f"{first_day}T00:00:00Z,{last_day}T23:59:59Z"})
        r.raise_for_status()
        entries = r.json()["feed"]["entry"]
        for e in entries:
            day = re.search(r"\.(\d{8})\.nc4$", e["title"])
            link = [l["href"] for l in e["links"] if "opendap.earthdata.nasa.gov" in l["href"]]
            if day and link:
                urls[dt.datetime.strptime(day.group(1), "%Y%m%d").date()] = link[0]
        if len(entries) < 2000:
            return urls
        page += 1


URLS = granule_urls(min(days), max(days))
missing = [d for d in days if d not in URLS]
if missing:
    sys.exit(f"No catalogue entry for {len(missing)} day(s), e.g. {missing[0]}")

_local = threading.local()


def session():   # one login per worker; the Earthdata credentials are read from ~/.netrc on the redirect
    if not hasattr(_local, "s"):
        _local.s = requests.Session()
    return _local.s


def fetch(day):
    out = os.path.join(out_dir, f"merra2_t2m_{day:%Y%m%d}.nc4")
    if os.path.exists(out) and os.path.getsize(out) > 50e3:
        return True
    error = "not tried"
    for _ in range(3):
        try:
            r = session().get(URLS[day] + ".dap.nc4", params={"dap4.ce": SUBSET}, timeout=600)
        except requests.RequestException as e:
            error = str(e)
            continue
        if r.status_code == 200 and r.content[:4] == b"\x89HDF":
            with open(out + ".part", "wb") as f:
                f.write(r.content)
            os.replace(out + ".part", out)
            return True
        login = "urs.earthdata.nasa.gov" in r.url or b"Earthdata Login" in r.content[:5000]
        error = f"HTTP {r.status_code}" + (" (login required or refused)" if login else "")
        if login or r.status_code in (401, 403):
            break   # a credentials problem; retrying would not help
    print(f"ERROR {day}: {error}", flush=True)
    return False


with ThreadPoolExecutor(max_workers=workers) as pool:
    ok = list(pool.map(fetch, days))
print(f"Finished: {sum(ok)} of {len(days)} days in {out_dir}", flush=True)
if not any(ok):
    print("Every day failed. Check ~/.netrc and that the application 'NASA GESDISC DATA ARCHIVE' "
          "is approved in the Earthdata profile.", flush=True)
sys.exit(0 if all(ok) else 1)
