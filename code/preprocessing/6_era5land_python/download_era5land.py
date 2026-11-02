#!/usr/bin/env python3
"""
Download ERA5-Land hourly 2m temperature for CONUS, 2016-2018.
Used for the coarsening experiment: regrid ERA5-Land to NARR resolution.

Only 3 years needed: the original ERA5-Land pipeline computed climate norms
(climH, climC) as 3-year averages (2016-2018), not 12-year.

Prerequisites:
  1. Register at https://cds.climate.copernicus.eu
  2. Get your API key from your profile page
  3. Create ~/.cdsapirc with:
       url: https://cds.climate.copernicus.eu/api
       key: YOUR-API-KEY
  4. pip3 install cdsapi

Usage:
  python3 download_era5land.py          # Download 2016-2018 (default)
  python3 download_era5land.py 2016     # Download single year
  python3 download_era5land.py 2016 2018  # Download year range

Data: ERA5-Land hourly 2m temperature, ~0.1° x 0.1° resolution
Domain: CONUS (24N-50N, 125W-66W)
Output: One NetCDF file per month: era5land_t2m_YYYY_MM.nc
"""

import cdsapi
import os
import sys

# Output directory: CH3_ERA5LAND_DIR if set, else data/era5land/ in the replication package
# (this file lives in code/preprocessing/6_era5land_python/)
_HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get(
    "CH3_ERA5LAND_DIR",
    os.path.normpath(os.path.join(_HERE, "..", "..", "..", "data", "era5land")))
os.makedirs(OUT_DIR, exist_ok=True)

# CONUS bounding box [North, West, South, East]
# ERA5-Land uses [lat_max, lon_min, lat_min, lon_max] order
AREA = [50, -125, 24, -66]

# Parse command line args for year range
if len(sys.argv) == 2:
    years = [int(sys.argv[1])]
elif len(sys.argv) == 3:
    years = list(range(int(sys.argv[1]), int(sys.argv[2]) + 1))
else:
    years = list(range(2016, 2019))  # 2016-2018: matches original pipeline

months = [f"{m:02d}" for m in range(1, 13)]
days = [f"{d:02d}" for d in range(1, 32)]
hours = [f"{h:02d}:00" for h in range(0, 24)]

client = cdsapi.Client()

for year in years:
    for month in months:
        outfile = os.path.join(OUT_DIR, f"era5land_t2m_{year}_{month}.nc")

        if os.path.exists(outfile):
            size_mb = os.path.getsize(outfile) / 1e6
            if size_mb > 10:  # Skip if file exists and is reasonable size
                print(f"  SKIP {outfile} ({size_mb:.0f} MB already exists)")
                continue
            else:
                print(f"  RE-DOWNLOAD {outfile} (only {size_mb:.1f} MB, likely incomplete)")

        print(f"Downloading ERA5-Land 2m temp: {year}-{month} ...")

        try:
            client.retrieve(
                "reanalysis-era5-land",
                {
                    "variable": "2m_temperature",
                    "year": str(year),
                    "month": month,
                    "day": days,
                    "time": hours,
                    "area": AREA,
                    "data_format": "netcdf",
                },
                outfile,
            )
            size_mb = os.path.getsize(outfile) / 1e6
            print(f"  Saved: {outfile} ({size_mb:.0f} MB)")
        except Exception as e:
            print(f"  ERROR downloading {year}-{month}: {e}")
            continue

print("\nDownload complete!")
print(f"Files saved to: {OUT_DIR}")
