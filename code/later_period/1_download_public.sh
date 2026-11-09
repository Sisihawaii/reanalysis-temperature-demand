#!/usr/bin/env bash
# 1_download_public.sh — later-period inputs that need no account.
#
#   NARR    2 m air temperature, air.2m.YYYY.nc, from NOAA PSL. 2018-2020 feed the later-period
#           series (2018 so that the spline is in its interior at the start of 2019); 2015-2018
#           are needed only by the validation step of 3_build_weather.R.
#   Demand  cleaned EIA-930 hourly demand of Ruggles et al. (2020), Zenodo:
#             v1.2 (10.5281/zenodo.4116327): release_2019_Oct, the paper's data, and
#                  release_2020_Oct, the same method extended to 2020-07-01
#             v1.4 (10.5281/zenodo.14768167): release_2025_Jan_include_subregions, 2020-2024
#           Each archive is checked against Zenodo's MD5 and unpacked into its own folder.
#
# Usage: bash code/later_period/1_download_public.sh
# Files go to data/later_period_raw/ (or CH3_LATER_RAW_DIR); existing files are kept.

set -eu
RAW="${CH3_LATER_RAW_DIR:-$(cd "$(dirname "$0")/../.." && pwd)/data/later_period_raw}"
mkdir -p "$RAW/narr" "$RAW/demand"

for y in 2015 2016 2017 2018 2019 2020; do
  f="$RAW/narr/air.2m.$y.nc"
  if [ -s "$f" ]; then echo "exists  $f"; continue; fi
  curl -L --fail --retry 5 --retry-delay 30 -o "$f.part" \
    "https://downloads.psl.noaa.gov/Datasets/NARR/monolevel/air.2m.$y.nc"
  mv "$f.part" "$f"
done

md5_of() { if command -v md5sum > /dev/null; then md5sum "$1" | cut -d' ' -f1; else md5 -q "$1"; fi; }

fetch_release() {   # version, Zenodo record, MD5 of the archive
  zip="$RAW/demand/EIA_Cleaned_$1.zip"
  if [ ! -s "$zip" ]; then
    curl -L --fail --retry 5 --retry-delay 30 -o "$zip.part" \
      "https://zenodo.org/api/records/$2/files/truggles/EIA_Cleaned_Hourly_Electricity_Demand_Data-$1.zip/content"
    mv "$zip.part" "$zip"
  fi
  if [ "$(md5_of "$zip")" != "$3" ]; then echo "MD5 mismatch: $zip" >&2; exit 1; fi
  if [ ! -d "$RAW/demand/$1" ]; then
    mkdir "$RAW/demand/$1"
    unzip -q "$zip" -d "$RAW/demand/$1"
  fi
  echo "ok      $RAW/demand/$1"
}
fetch_release v1.2 4116327  6291a07d121710f360a4d8fe67f47f22
fetch_release v1.4 14768167 eb38c2afba513a1b3c9b031c38e727d4
