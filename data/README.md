# `data/` — input data for the replication package

Only this README is tracked by git. Every analysis script reads its inputs
through the paths defined in `code/00_setup.R`, which default to the layout
below. Override the root with the environment variable `CH3_DATA_DIR`, or keep
the large components elsewhere with `CH3_ERA5LAND_DIR`, `CH3_COARSEN3X_DIR`,
`CH3_COARSEN5X_DIR` and `CH3_CELL_DIR`. Running `Rscript code/00_setup.R` from
the project root prints an `[OK]` / `[MISSING]` line for every BA-level input.

## Layout

| Path | Contents | Size | Needed by | How to obtain |
|------|----------|------|-----------|---------------|
| `ba_inputs/` | BA-level inputs listed below | 110 MB | 00b, 01, 01b, 10, 10b, 10c (all other scripts use their outputs) | Zenodo archive *[DOI to be added]* |
| `shapefiles/` | `east_15`, `west_15`, `ercot` polygons (ESRI Shapefile; lon/lat WGS84; `ID` = BA number, ERCOT polygon ID 5723) | 32 MB | 07b, 10, 10b, 10c, 11 | Zenodo archive |
| `population/uspop10.tif` | U.S. Census Grids 2010 population count, ~1 km (NASA SEDAC, DOI 10.7927/H40Z716C, CC BY 4.0) | 83 MB | 10, 10b, 10c, 11 | Zenodo archive, or download from SEDAC |
| `era5land/era5land_t2m_YYYY_MM.nc` | 36 monthly files of ERA5-Land hourly 2 m temperature, CONUS, 2016–2018 | 4.6 GB | 10c, 11 | `code/preprocessing/6_era5land_python/download_era5land.py` (needs a Copernicus CDS account) |
| `era5land/coarsened_3x/`, `era5land/coarsened_5x/` | Block-averaged copies at 0.3° and 0.5° | 0.7 GB, 0.3 GB | 10, 10b | `coarsen_era5land.py 3` and `coarsen_era5land.py 5` |
| `cells/narr_temp_by_cell.RDS`, `cells/narr_popweight.RDS` | NARR 2 m temperature spline-interpolated to hourly at the 8,067 population-weighted cells (2015–2018), and cell → BA weights on the same grid | 4.3 GB, 0.3 MB | 11 only | Built by `code/preprocessing/3_weather_to_ba/2_temp_pop.R`; not publicly archived, available from the author on request |
| `cells/merra2_temp_by_cell.RDS`, `cells/merra2_popweight.RDS` | MERRA2 hourly 2 m temperature at the 2,779 population-weighted cells (2016–2018), and cell → BA weights | 0.8 GB, 40 KB | 11 only | Built by `code/preprocessing/3_weather_to_ba/2_temp_pop_merra2.R`; same as above |

The ERA5-Land population weights are **not** an input: scripts 10c and 11 rebuild
them on the monthly NetCDF template from `population/uspop10.tif` and
`shapefiles/`, because integer raster cell numbers only identify positions
within the raster they were built on.

## `ba_inputs/`

| File | Contents |
|------|----------|
| `DWe15_era5.RDS`, `DWw15_era5.RDS` | Hourly demand + ERA5-Land weather, Eastern / Western Interconnect (15 consolidated BAs each) |
| `DWe15_narr.RDS`, `DWw15_narr.RDS` | Hourly demand + NARR weather |
| `DWe15_merra2.RDS`, `DWw15_merra2.RDS` | Hourly demand + MERRA2 weather |
| `DWercot_era5.RDS`, `DWercot_narr.RDS`, `DWercot_merra2.RDS` | ERCOT (single BA), one file per product |
| `demand15e_new.RDS`, `demand15w_new.RDS` | Hourly demand only, with local-time calendar fields; scripts 10–10c merge it with re-derived weather |
| `splines_opt_e.RDS`, `splines_opt_w.RDS`, `splines_east_opt.RDS` | BA-specific optimal spline degrees of freedom from Roberts et al. (2022) for the East and West (`splines_east_opt.RDS` is an earlier version of the East set and is not used) |
| `eia_sf_match.tsv` | Crosswalk between EIA-930 balancing-authority codes and HIFLD control-area polygons |
| `ids/east_15.RDS`, `ids/west_15.RDS`, `ids/east_all.RDS`, `ids/west_all.RDS` | Polygon-aggregation IDs mapping HIFLD polygons to the 15 consolidated BAs |

Each `DW*.RDS` file is a `data.table` with one row per BA-hour and the columns
`sf_id` (BA, 1–15), `date_time` (UTC), `date_time_ntz` / `datentz` (local time
and date), `demand` (MW), `year`, `month`, `day`, `yday`, `hour`, `weekdaynum`,
`trend` (year − 2015), `trend1` (running hour index per BA), `yhour` (hour of
year), `temp` (population-weighted 2 m temperature, °C), `cdh_18` and `hdh_18`
(population-weighted cooling and heating degree hours at 18 °C), and `climH`,
`climC` (population-weighted interactions of each cell's 2016–2018 mean
degree hours with the current-hour degree hours).

ERA5-Land is a land-only product. In the ERA5-Land files, the original
preprocessing dropped grid cells without an ERA5-Land value (water, mostly
along coasts and large lakes) without rescaling the remaining population
weights, so `temp`, `cdh_18`, `hdh_18`, `climH` and `climC` equal m times the
population-weighted mean over the cells with data, where m, the retained weight
mass, is constant within a BA and ranges from 0.952 to 1. `code/01_load_data.R`
recovers m exactly from the identity `cdh_18 - hdh_18 = temp - 18 m` and
divides it out, so that the weights sum to one as for NARR and MERRA2 (which
cover every cell, m = 1); the per-BA values are written to
`output/tables/era5land_weight_mass.csv`. The archived files are left as
produced.

Two further properties of the archived files are corrected in
`code/01_load_data.R`, and the files themselves are left unchanged:

- **NARR time stamps are one hour late.** NARR's 3-hourly analyses are valid
  at 00, 03, …, 21 UTC, but in the NARR files, and in
  `cells/narr_temp_by_cell.RDS`, the hourly series passes exactly through
  them at 01, 04, …, 22 UTC and ends at 22:00 UTC on 2018-12-31. The weather
  columns are therefore moved one hour earlier. A timing check confirms that
  afterwards all three products' hour-to-hour temperature changes line up at
  lag 0. The evidence is written to `output/tables/narr_timing_audit.csv`;
  `code/audit/narr_timing_rawcheck.R` compares archived cell values with a raw
  NARR file (`output/tables/narr_timing_rawcheck.csv`).
- **West BA 1 (El Paso Electric) has its local-time columns in Central time.**
  This comes from the time zone of its polygon centroid, in this file and in
  `demand15w_new.RDS`. El Paso observes Mountain time, so the columns are
  recomputed from `date_time` (UTC) in Mountain time, also in scripts 10–10c.

## Cell-level files (`cells/`)

Not publicly archived; available from the author on request. Without them,
script 11 (the perturbation analysis) cannot be rerun; every other script can.
SHA-256 checksums of the files used for the reported results, so that a copy
obtained from the author (or rebuilt) can be verified:

```
55b44223cdfa3a9f97aa6b903836b3629bd706fc4b9cc25256a63e7898b5a2fd  narr_temp_by_cell.RDS
1739be77c66ffd6eada2c8a34557dfe544f53ad294fd3beb8a69eba82242e5a8  narr_popweight.RDS
50fea3f193c79d0f9e003df9505b9f4f82ef11b9b1ecc5828f1d394d4c2126a2  merra2_temp_by_cell.RDS
e110da30216f3200bd3ed04a708b76f154566e52437c0a1e1bff3e1f26f1533f  merra2_popweight.RDS
```

NARR: `air.2m.YYYY.nc` from NOAA PSL (`ftp://ftp.cdc.noaa.gov/Datasets/NARR/monolevel/`,
see `code/preprocessing/1_downloads_and_shapefiles/1_Download.R`). MERRA2:
collection `M2I1NXASM` (inst1_2d_asm_Nx, 1-hourly instantaneous single-level
diagnostics), version 5.12.4, DOI 10.5067/3Z173KIE2TPD, variable `T2M`; one
file per day, `MERRA2_400.inst1_2d_asm_Nx.YYYYMMDD.nc4`, subset through the
NASA GES DISC OPeNDAP server. The download script was not preserved (see
`code/preprocessing/README.md`, *Known gaps*), but the surviving file for
2016-01-01 records the request, made on 2022-04-28:

```
https://goldsmr4.gesdisc.eosdis.nasa.gov/opendap/MERRA2/M2I1NXASM.5.12.4/2016/01/MERRA2_400.inst1_2d_asm_Nx.20160101.nc4.nc4?T2M[0:23][166:360][13:212],TQI[0:23][166:360][13:212],TQL[0:23][166:360][13:212],TQV[0:23][166:360][13:212],time,lat[166:360],lon[13:212]
```

that is, all 24 hours, latitudes 7°S–90°N and longitudes 171.875°W–47.5°W
(only `T2M` is used).

## Provenance

- **Demand:** EIA Form 930 hourly demand as screened and imputed in the
  *EIA_Cleaned_Hourly_Electricity_Demand_Data* release v1.1 (Ruggles et al.,
  2020), summed over the constituent balancing authorities of each consolidated
  region and converted to local time (`code/preprocessing/2_demand/`).
- **Weather:** ERA5-Land (Copernicus Climate Data Store), NARR (NOAA Physical
  Sciences Laboratory) and MERRA2 (NASA GES DISC, collection `M2I1NXASM`
  v5.12.4) 2 m temperature,
  population-weighted per BA with the SEDAC grid
  (`code/preprocessing/3_weather_to_ba/`).
- **BA polygons:** HIFLD Control Areas, consolidated into 15 regions per
  interconnect by the overlap-based procedure of Roberts et al. (2022)
  (`code/preprocessing/1_downloads_and_shapefiles/`).

See `code/preprocessing/README.md` for the full chain.
