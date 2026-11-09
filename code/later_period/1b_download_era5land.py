#!/usr/bin/env python3
"""
1b_download_era5land.py — ERA5-Land hourly 2 m temperature for CONUS, later period.

Same request as code/preprocessing/6_era5land_python/download_era5land.py (variable, area,
format), for other years, into data/later_period_raw/era5land/ so that the 2016-2018 files
used by scripts 10c and 11 are left alone. Several months are requested at a time, and the
zip archive the CDS delivers is unpacked to era5land_t2m_YYYY_MM.nc.

Usage: python3 code/later_period/1b_download_era5land.py 2019 2020 [workers]
Needs cdsapi and a Copernicus CDS key in ~/.cdsapirc.
"""

import os
import sys
import zipfile
from concurrent.futures import ThreadPoolExecutor

import cdsapi

_HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.environ.get(
    "CH3_LATER_RAW_DIR",
    os.path.normpath(os.path.join(_HERE, "..", "..", "data", "later_period_raw")))
OUT_DIR = os.path.join(RAW, "era5land")
os.makedirs(OUT_DIR, exist_ok=True)

AREA = [50, -125, 24, -66]   # CONUS [North, West, South, East], as for 2016-2018
first, last = int(sys.argv[1]), int(sys.argv[2])
workers = int(sys.argv[3]) if len(sys.argv) > 3 else 4
jobs = [(y, f"{m:02d}") for y in range(first, last + 1) for m in range(1, 13)]


def fetch(job):
    year, month = job
    outfile = os.path.join(OUT_DIR, f"era5land_t2m_{year}_{month}.nc")
    if os.path.exists(outfile) and os.path.getsize(outfile) > 10e6:
        print(f"SKIP {year}-{month} (exists)", flush=True)
        return True
    tmp = outfile + ".part"
    try:
        cdsapi.Client(quiet=True, progress=False).retrieve(
            "reanalysis-era5-land",
            {
                "variable": "2m_temperature",
                "year": str(year),
                "month": month,
                "day": [f"{d:02d}" for d in range(1, 32)],
                "time": [f"{h:02d}:00" for h in range(24)],
                "area": AREA,
                "data_format": "netcdf",
            },
            tmp,
        )
        if zipfile.is_zipfile(tmp):   # the CDS wraps the NetCDF in a zip archive
            with zipfile.ZipFile(tmp) as z:
                members = [n for n in z.namelist() if n.endswith(".nc")]
                if len(members) != 1:
                    raise RuntimeError(f"unexpected archive contents: {z.namelist()}")
                with z.open(members[0]) as src, open(outfile + ".unz", "wb") as dst:
                    while chunk := src.read(1 << 24):
                        dst.write(chunk)
            os.replace(outfile + ".unz", outfile)
            os.remove(tmp)
        else:
            os.replace(tmp, outfile)
        print(f"DONE {year}-{month} ({os.path.getsize(outfile) / 1e6:.0f} MB)", flush=True)
        return True
    except Exception as e:
        print(f"ERROR {year}-{month}: {e}", flush=True)
        return False


with ThreadPoolExecutor(max_workers=workers) as pool:
    ok = list(pool.map(fetch, jobs))
print(f"Finished: {sum(ok)} of {len(jobs)} months in {OUT_DIR}", flush=True)
sys.exit(0 if all(ok) else 1)
