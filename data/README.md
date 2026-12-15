# `data/` — input data for the replication package

Only this README is tracked by git. Every analysis script reads its inputs
through the paths defined in `code/00_setup.R`, which default to the layout
below. Override the root with the environment variable `CH3_DATA_DIR`, or keep
the large components elsewhere with `CH3_ERA5LAND_DIR`, `CH3_COARSEN3X_DIR`,
`CH3_COARSEN5X_DIR`, `CH3_CELL_DIR` and `CH3_LATER_RAW_DIR`. Running
`Rscript code/00_setup.R` from the project root prints an `[OK]` / `[MISSING]`
line for every BA-level input.

## Layout

| Path | Contents | Size | Needed by | How to obtain |
|------|----------|------|-----------|---------------|
| `ba_inputs/` | BA-level inputs listed below | 128 MB | 00b, 01, 01b, 10, 10b, 10c, 10d, 12 (all other scripts use their outputs) | Zenodo archive, DOI [10.5281/zenodo.24982859](https://doi.org/10.5281/zenodo.24982859) |
| `shapefiles/` | `east_15`, `west_15`, `ercot` polygons (ESRI Shapefile; lon/lat WGS84; `ID` = BA number, ERCOT polygon ID 5723) | 32 MB | 07b, 10, 10b, 10c, 11 | Zenodo archive |
| `population/uspop10.tif` | U.S. Census Grids 2010 population count, ~1 km (NASA SEDAC, DOI 10.7927/H40Z716C, CC BY 4.0) | 83 MB | 10, 10b, 10c, 11 | Zenodo archive, or download from SEDAC |
| `later_period/` | BA-level demand and weather for 2019–2020, the inputs of the out-of-period validation, listed below | 39 MB | 12 | Zenodo archive; rebuilt from public sources by `code/later_period/` |
| `perturbation/perturbation_ba_degree_hours.RDS` | BA-level intermediate of the perturbation analysis: baseline and perturbed degree hours for every BA-hour and product, built by stage 1 of script 11 from the cell-level files (see below) | 88 MB | 11 (stage 2), 11b, 11c, 11d | Zenodo archive; or rebuilt by stage 1 of script 11 from `cells/` |
| `terrain/etopo2022_60s_conus.tif` | ETOPO 2022 one-arc-minute surface elevation (NOAA NCEI, DOI 10.25921/fd45-gt74), cropped to 24–50°N, 125–66°W | 19 MB | 08d | Zenodo archive; or saved with terra from NOAA's GeoTIFF: `writeRaster(crop(rast("/vsicurl/https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2022/data/60s/60s_surface_elev_gtif/ETOPO_2022_v1_60s_N90W180_surface.tif"), ext(-125, -66, 24, 50)), "data/terrain/etopo2022_60s_conus.tif")` |
| `era5_0p25/era5_t2m_YYYY_MM.nc` | 36 monthly files of ERA5 (single levels) hourly 2 m temperature on the 0.25° grid, CONUS, 2016–2018 | 1.0 GB | 10d (optional: without them 10d reads the archived BA series `ba_inputs/weather_era5_0p25.RDS`) | `code/10d_download_era5_0p25.py` (needs a Copernicus CDS account) |
| `later_period_raw/` | Raw downloads from which `later_period/` is rebuilt: NARR `narr/air.2m.YYYY.nc` (2015–2020), the cleaned EIA-930 releases `demand/v1.2/` and `demand/v1.4/`, ERA5-Land `era5land/` (24 monthly files, 2019–2020), MERRA2 `merra2/` and `merra2_validation/` | 5 GB | `code/later_period/`; 08c (`demand/v1.2/` only; without it 08c writes a note and exits) | `code/later_period/1_download_public.sh`, `1b_download_era5land.py` (Copernicus CDS account), `1c_download_merra2.py` (NASA Earthdata login) |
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
| `weather_era5_0p25.RDS` | ERA5 (0.25°) population-weighted temperature and degree hours per BA-hour, 2016–2018, built by script 10d from `era5_0p25/` with weights on the 0.25° grid; columns `region`, `sf_id`, `date_time` (UTC), `temp`, `cdh_18`, `hdh_18`. Script 10d rebuilds it when the monthly files are present and checks that the rebuild equals this file |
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

## `later_period/`

Inputs of the out-of-period validation (`code/12_later_period.R`): the same 31
consolidated regions for 2019–2020, which the main analysis does not use.

| File | Contents |
|------|----------|
| `demand_later.RDS` | Hourly demand, 2019-01-01 00:00 to 2021-01-01 23:00 UTC. Columns: `region` (`east`, `west`, `ercot`), `sf_id`, `date_time` (UTC), `demand` (MW), `n_ba` (constituent balancing authorities summed), `source` (the release the hour comes from) |
| `weather_later_era5.RDS` | ERA5-Land, hourly to 2020-12-31 23:00 UTC. Columns: `region`, `sf_id`, `date_time` (UTC), `temp` (°C), `cdh_18`, `hdh_18` (population-weighted, as in `ba_inputs/`) |
| `weather_later_narr.RDS` | NARR, hourly to 2020-12-31 21:00 UTC (its last analysis); same columns |
| `weather_later_merra2.RDS` | MERRA2, hourly to 2020-12-31 23:00 UTC; same columns |

The files hold no local-time columns; script 12 builds them, and checks that
the same code reproduces the calendar columns of the 2016–2018 sample.
`code/later_period/` builds the four files from public sources:

- **Demand** (`2_build_demand.R`): the cleaned EIA-930 demand of Ruggles et
  al. (2020), summed over the constituent balancing authorities of each region
  as for 2016–2018. Hours to 2020-07-01 23:00 UTC come from `release_2020_Oct`
  (Zenodo version 1.2, DOI 10.5281/zenodo.4116327), which uses the cleaning
  method of the main analysis's release. Later hours come from
  `release_2025_Jan_include_subregions` (version 1.4, DOI
  10.5281/zenodo.14768167), which cleans seven large balancing authorities by
  subregion; script 12 uses them only in a sensitivity check. Both releases
  are CC BY 4.0. Applied to `release_2019_Oct`, the same code reproduces the
  demand of the analysis sample exactly (all 815,165 BA-hours), and the script
  stops otherwise. `output/tables/later_demand_release_checks.csv` compares
  the releases where they overlap.
- **NARR** (`3_build_weather.R`): rebuilt from NOAA PSL's raw `air.2m.YYYY.nc`
  files with the cells and population weights of the original preprocessing
  (`cells/narr_popweight.RDS`), spline-interpolated to hourly per cell and
  anchored at the analysis times 00, 03, …, 21 UTC. No time shift is needed,
  unlike for the archived 2016–2018 files. Applied to the raw files for
  2015–2018, the same code reproduces the time-corrected NARR degree hours of
  the analysis sample for every BA-hour to 2e-14.
- **ERA5-Land** (`3_build_weather.R`): from monthly NetCDFs requested as for
  2016–2018, with population weights built on the NetCDF grid from
  `population/uspop10.tif` and `shapefiles/` as in scripts 10c and 11, and
  rescaled to sum to one over the cells with data. Four months of 2016–2018
  rebuilt this way match the analysis sample within the tolerance of script 11.
- **MERRA2** (`3_build_weather.R`): from daily subsets of collection
  `M2I1NXASM` v5.12.4 (variable `T2M`, the grid points holding the 2,779
  population-weighted cells) retrieved through NASA's Earthdata Cloud OPeNDAP
  service by `1c_download_merra2.py`, with the cells and weights of the
  original preprocessing (`cells/merra2_popweight.RDS`). Twelve days of
  2016–2018 retrieved the same way, and the one surviving file of the original
  download, reproduce the analysis sample exactly (9,475 BA-hours, to 2e-14).

The validation results are in `output/tables/later_weather_rebuild_validation.csv`.
Rebuilding the NARR and MERRA2 files needs the weight files
`cells/narr_popweight.RDS` and `cells/merra2_popweight.RDS`, which are
available on request (next section); the demand and ERA5-Land files can be
rebuilt from public data alone.

The SHA-256 checksums of the four files are in the archive's
`MANIFEST_sha256.txt`, with those of the other archived inputs.

## `perturbation/`

`perturbation_ba_degree_hours.RDS` is the intermediate that stage 1 of
`code/11_perturbation_analysis.R` builds from the cell-level files: for every
product, BA and hour of 2016–2018, the population-weighted cooling and heating
degree hours at thresholds 18, 17 and 16 °C (`cdh_18`, `hdh_18`, `cdh_17`,
`hdh_17`, `cdh_16`, `hdh_16`), which give the unperturbed series and the +1 and
+2 °C perturbations; `wsum`, the retained weight mass (below one where
ERA5-Land has no value over water; the degree hours are already divided by it);
`dataset` (`era5`, `narr`, `merra2`); `sf` (`e.15`, `w.15`, `m.t` for East,
West, ERCOT); `ID` (BA number); and `date_time` (UTC). 2,446,210 rows, one per
product, BA and hour of the 2016–2018 reconstruction (slightly more hours than
the aligned sample; the extra hours are not used). Built on 2026-11-02; SHA-256
`351cb353c7a8474ac3d0a7eb8a7baf7241a5c2e17c9a7496de94cc81ff92597d`.

With this file in place, `CH3_PERTURB_STAGE2_ONLY=1 Rscript code/11_perturbation_analysis.R`
reruns the validation gate and every warming result without the cell-level
files, and scripts 11b–11d run from it as well. The gate checks the file
against the aligned inputs every time (`output/tables/perturbation_validation.csv`).
Rerunning from this file reproduces the model results; it does not reproduce
the construction of the file from the original cells, which needs `cells/`.

## Cell-level files (`cells/`)

Not publicly archived; available from the author on request. Without them,
stage 1 of script 11 (the construction of the perturbation intermediate)
cannot be rerun; every other script can, stage 2 of script 11 and scripts
11b–11d from the archived intermediate in `perturbation/`.
The two weight files are also needed to rebuild the NARR and MERRA2 series of
`later_period/` from the raw files; the archived copies of those series need
no rebuilding.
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
- **2019–2020 (`later_period/`):** demand from versions 1.2 and 1.4 of the
  same cleaned EIA-930 data set, NARR from NOAA PSL's raw files, ERA5-Land
  from the Copernicus Climate Data Store and MERRA2 from NASA GES DISC through
  the Earthdata Cloud OPeNDAP service, built by `code/later_period/` with the
  regions, cells and population weights of the main analysis.

See `code/preprocessing/README.md` for the full chain of the 2016–2018 inputs.

## Licences and attribution

- The derived files of this archive are released under the Creative Commons
  Attribution 4.0 International licence (CC BY 4.0).
- **ERA5-Land and ERA5** hourly data, Copernicus Climate Change Service, CC BY
  4.0 (Climate Data Store entries doi:10.24381/cds.e2161bac and
  doi:10.24381/cds.adbb2d47). The BA-level series in this archive contain
  modified Copernicus Climate Change Service information 2026. Neither the
  European Commission nor ECMWF is responsible for any use that may be made
  of the Copernicus information or data it contains.
- **MERRA-2**, NASA Global Modeling and Assimilation Office, collection
  `M2I1NXASM` v5.12.4 (doi:10.5067/3Z173KIE2TPD), distributed by NASA GES DISC.
- **NARR** data provided by the NOAA Physical Sciences Laboratory, Boulder,
  Colorado, USA, from their website at <https://psl.noaa.gov>.
- **Population:** NASA SEDAC U.S. Census Grids 2010, CC BY 4.0
  (doi:10.7927/H40Z716C).
- **Demand:** cleaned EIA Form 930 data of Ruggles et al. (2020), CC BY 4.0
  (doi:10.5281/zenodo.3690240 and the later versions listed above).
- **Elevation:** ETOPO 2022, NOAA National Centers for Environmental
  Information (doi:10.25921/fd45-gt74).
