#!/usr/bin/env python3
"""
Coarsen ERA5-Land from 0.1° to 0.3° to approximate NARR's ~32 km resolution.

Reads monthly NetCDF files from download_era5land.py, block-averages NxN grid cells
(unweighted block mean via xarray .coarsen().mean()), saves coarsened files. The
coarsened temperature is then processed through the same CDH/HDH →
population-weighting pipeline as the native-resolution data.

Usage:
  python3 coarsen_era5land.py          # Coarsen all available files
  python3 coarsen_era5land.py 3        # Coarsen by factor 3 (default, → 0.3°)
  python3 coarsen_era5land.py 4        # Coarsen by factor 4 (→ 0.4°, coarser than NARR)
"""

import xarray as xr
import numpy as np
import os
import sys
import glob

# Input directory: CH3_ERA5LAND_DIR if set, else data/era5land/ in the replication package
# (this file lives in code/preprocessing/6_era5land_python/)
_HERE = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.environ.get(
    "CH3_ERA5LAND_DIR",
    os.path.normpath(os.path.join(_HERE, "..", "..", "..", "data", "era5land")))
COARSEN_FACTOR = int(sys.argv[1]) if len(sys.argv) > 1 else 3

out_dir = os.path.join(DATA_DIR, f"coarsened_{COARSEN_FACTOR}x")
os.makedirs(out_dir, exist_ok=True)

# Find all downloaded monthly files
files = sorted(glob.glob(os.path.join(DATA_DIR, "era5land_t2m_*.nc")))
if not files:
    print("No ERA5-Land files found. Run download_era5land.py first.")
    sys.exit(1)

print(f"Coarsening ERA5-Land by factor {COARSEN_FACTOR} (0.1° → {0.1*COARSEN_FACTOR}°)")
print(f"Found {len(files)} monthly files")
print(f"Output directory: {out_dir}\n")

for f in files:
    basename = os.path.basename(f)
    outfile = os.path.join(out_dir, basename.replace(".nc", f"_coarse{COARSEN_FACTOR}x.nc"))

    if os.path.exists(outfile):
        size_mb = os.path.getsize(outfile) / 1e6
        if size_mb > 1 and os.path.getmtime(outfile) >= os.path.getmtime(f):
            print(f"  SKIP {basename} (already coarsened from this input)")
            continue

    print(f"  Coarsening {basename} ...", end=" ", flush=True)

    ds = xr.open_dataset(f)

    # ERA5-Land variable name for 2m temperature
    # Could be 't2m', 'skt', or have 'expver' dimension — handle flexibly
    var_name = None
    for v in ["t2m", "2t", "T2M"]:
        if v in ds.data_vars:
            var_name = v
            break
    if var_name is None:
        # Take the first non-coordinate variable
        data_vars = list(ds.data_vars)
        if data_vars:
            var_name = data_vars[0]
            print(f"(using variable '{var_name}')", end=" ", flush=True)
        else:
            print(f"ERROR: no data variables in {basename}")
            ds.close()
            continue

    # If there's an 'expver' dimension (experimental version), select the first
    if "expver" in ds[var_name].dims:
        ds = ds.sel(expver=ds.expver[0])

    # Identify lat/lon dimension names
    lat_dim = None
    lon_dim = None
    for d in ds[var_name].dims:
        if d in ("latitude", "lat"):
            lat_dim = d
        elif d in ("longitude", "lon"):
            lon_dim = d

    if lat_dim is None or lon_dim is None:
        print(f"ERROR: cannot identify lat/lon dims in {basename}")
        ds.close()
        continue

    # Coarsen: average 3x3 (or NxN) blocks
    # boundary="trim" drops edge cells if grid size not divisible by factor
    ds_coarse = ds.coarsen(
        {lat_dim: COARSEN_FACTOR, lon_dim: COARSEN_FACTOR},
        boundary="trim"
    ).mean()

    # Save
    ds_coarse.to_netcdf(outfile)
    size_mb = os.path.getsize(outfile) / 1e6
    print(f"→ {size_mb:.1f} MB")

    ds.close()
    ds_coarse.close()

print(f"\nCoarsening complete. Files in: {out_dir}")

# Print summary of resolution change
sample = xr.open_dataset(sorted(glob.glob(os.path.join(out_dir, "*.nc")))[0])
for d in sample.dims:
    if d in ("latitude", "lat"):
        lats = sample[d].values
        print(f"Coarsened latitude: {lats.min():.2f} to {lats.max():.2f}, "
              f"spacing ~{np.mean(np.diff(lats)):.3f}°, n={len(lats)}")
    elif d in ("longitude", "lon"):
        lons = sample[d].values
        print(f"Coarsened longitude: {lons.min():.2f} to {lons.max():.2f}, "
              f"spacing ~{np.mean(np.diff(lons)):.3f}°, n={len(lons)}")
sample.close()
